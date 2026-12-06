class_name DropHazard
extends JJObject
## Falling coconut / rock / branch. Shows a "!" at the top edge for 1 s, then drops.

enum Phase { WAIT, WARN, FALL }

const VARIANTS := {
	"coconut": Rect2(-8, -8, 16, 16),
	"rock": Rect2(-8, -8, 16, 16),
	"falling_branch": Rect2(-14, -5, 28, 10),
}

var drop_x := 120.0
var trigger_y := 0.0
var speed_mult := 1.0
var variant := "coconut"
var tex_override: Texture2D
var _phase := Phase.WAIT
var _timer := 0.0
var _vel := 0.0
var _spin := 0.0
var _warn: Sprite2D
var _obj: Sprite2D


func _init(x: float, trig_y: float, mult: float, which: String) -> void:
	kind = Kind.DROP
	is_hazard = true
	active = false
	drop_x = x
	trigger_y = trig_y
	speed_mult = mult
	variant = which
	local_rect = VARIANTS.get(variant, Rect2(-8, -8, 16, 16))
	_spin = randf_range(-6.0, 6.0) if variant != "falling_branch" else randf_range(-2.0, 2.0)


func _ready() -> void:
	position = Vector2(drop_x, trigger_y)
	_warn = Art.sprite("drop_warning")
	_warn.visible = false
	add_child(_warn)
	if VARIANTS.has(variant):
		_obj = Art.sprite(variant)
	else:
		# Biome drop (or a boss projectile): hit box from the art size.
		_obj = Sprite2D.new()
		_obj.texture = tex_override if tex_override else Biomes.tex(biome, "drop")
		var sz := _obj.texture.get_size() if _obj.texture else Vector2(16, 16)
		local_rect = Rect2(-sz * 0.5 + Vector2(2, 2), sz - Vector2(4, 4))
		if sz.y > sz.x * 1.3:
			_spin = 0.0  # icicles and shards fall point-down
	_obj.visible = false
	add_child(_obj)


## Skip the wait and start the warning now (used by the Rival Monkey).
func start_warn(warn_time: float) -> void:
	_phase = Phase.WARN
	_timer = warn_time
	if _warn:
		_warn.visible = true


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	match _phase:
		Phase.WAIT:
			if game.cam_top() < trigger_y:
				_phase = Phase.WARN
				_timer = Tuning.DROP_WARN_TIME
				_warn.visible = true
				Audio.sfx("warn")
		Phase.WARN:
			_timer -= delta
			position = Vector2(drop_x, game.cam_top() + 14.0)
			_warn.visible = fmod(_timer, 0.2) > 0.07
			if _timer <= 0.0:
				_phase = Phase.FALL
				_warn.visible = false
				_obj.visible = true
				active = true
				_vel = 40.0
				position.y = game.cam_top() - 16.0
		Phase.FALL:
			_vel += Tuning.DROP_GRAVITY * speed_mult * delta
			position.y += _vel * delta
			_obj.rotation += _spin * delta
			if position.y > game.cam_bottom() + 40.0:
				queue_free()
