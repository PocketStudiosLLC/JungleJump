class_name RivalMonkey
extends JJObject
## Mini-boss: hangs at the top of the screen for ~20 s and throws coconuts at the
## spider's current X (using the falling-object "!" marker). Faster each encounter.

signal finished

enum P { ENTER, ACTIVE, EXIT }

const DURATION := 20.0
const HANG_Y := 34.0
var encounter := 0
var interval := 2.2
var warn_time := 0.8
var _p := P.ENTER
var _t := 0.0
var _throw_timer := 1.5
var _offset_y := -60.0
var _sprite: Sprite2D
var _winding := false


func _init(encounter_index: int) -> void:
	kind = Kind.MONKEY
	is_hazard = true
	encounter = encounter_index
	interval = maxf(0.9, 2.2 * pow(0.85, encounter))
	warn_time = maxf(0.55, 0.8 * pow(0.92, encounter))
	local_rect = Rect2(-14, -18, 28, 38)


func _ready() -> void:
	z_index = 4
	_sprite = Art.sprite("rival_monkey")
	add_child(_sprite)
	position = Vector2(Tuning.WORLD_W * 0.5, game.cam_top() + _offset_y)
	Audio.sfx("hoot")


func _draw() -> void:
	# The vine it hangs from, up off the top of the screen.
	draw_line(Vector2(8, -20), Vector2(8, -400), Color("2f6b4a"), 3.0)
	draw_line(Vector2(9, -20), Vector2(9, -400), Color("1d4a36"), 1.0)


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_t += delta
	match _p:
		P.ENTER:
			_offset_y = move_toward(_offset_y, HANG_Y, 90.0 * delta)
			if _offset_y >= HANG_Y:
				_p = P.ACTIVE
				_t = 0.0
		P.ACTIVE:
			_throw_timer -= delta
			if not _winding and _throw_timer <= 0.4:
				_winding = true
				var tw := create_tween()
				tw.tween_property(_sprite, "rotation", -0.35, 0.3)
				tw.tween_property(_sprite, "rotation", 0.2, 0.08)
				tw.tween_property(_sprite, "rotation", 0.0, 0.15)
			if _throw_timer <= 0.0:
				_throw()
				_winding = false
				_throw_timer = interval
			if _t >= DURATION:
				_p = P.EXIT
				Audio.sfx("hoot")
		P.EXIT:
			_offset_y -= 120.0 * delta
			if _offset_y < -80.0:
				finished.emit()
				queue_free()
	var sway := sin(_t * 0.9) * (Tuning.WALL_R - Tuning.WALL_L) * 0.32
	position = Vector2(Tuning.WORLD_W * 0.5 + sway, game.cam_top() + _offset_y)
	_sprite.position.y = sin(_t * 3.0) * 1.5


func _throw() -> void:
	var sp: Node2D = game.player
	var x := clampf(sp.position.x, Tuning.WALL_L + 10.0, Tuning.WALL_R - 10.0)
	var d := DropHazard.new(x, game.cam_top(), 1.0 + encounter * 0.15, "coconut")
	game.add_object(d)
	d.start_warn(warn_time)
	Audio.sfx("throw")
