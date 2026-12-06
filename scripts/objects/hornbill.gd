class_name Hornbill
extends JJObject
## Dives diagonally across the screen. Warning arrow at the edge ~1 s before.

enum P { WAIT, WARN, FLY }

var trigger_y := 0.0
var mult := 1.0
var from_side := 1.0
var velocity := Vector2.ZERO
var _p := P.WAIT
var _timer := 0.0
var _rel_y := 0.0
var _sprite: AnimatedSprite2D
var _arrow: Sprite2D


func _init(trig_y: float, m: float) -> void:
	kind = Kind.HORNBILL
	is_hazard = true
	active = false
	trigger_y = trig_y
	mult = m
	from_side = -1.0 if randf() < 0.5 else 1.0
	local_rect = Rect2(-16, -8, 32, 16)


func _ready() -> void:
	z_index = 4
	position = Vector2(Tuning.WORLD_W * 0.5, trigger_y)
	if biome == "sky":
		mult *= 1.15  # eagles are bigger, faster hornbills
	_sprite = Biomes.anim_sprite(biome, "diver")
	_sprite.visible = false
	_sprite.flip_h = from_side > 0.0  # art faces right; flip when flying left
	add_child(_sprite)
	_arrow = Sprite2D.new()
	_arrow.texture = Art.tex("hornbill_warning")
	_arrow.visible = false
	add_child(_arrow)


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	match _p:
		P.WAIT:
			if game.cam_top() < trigger_y:
				_p = P.WARN
				_timer = 1.0
				_rel_y = game.view_size().y * randf_range(0.15, 0.3)
				_arrow.visible = true
				_arrow.rotation = Vector2(-from_side, 0.6).angle()
				Audio.sfx("hornbill")
		P.WARN:
			_timer -= delta
			var edge_x := Tuning.WALL_L + 10.0 if from_side < 0.0 else Tuning.WALL_R - 10.0
			position = Vector2(edge_x, game.cam_top() + _rel_y)
			_arrow.visible = fmod(_timer, 0.2) > 0.07
			if _timer <= 0.0:
				_p = P.FLY
				_arrow.visible = false
				_sprite.visible = true
				active = true
				position.x = -24.0 if from_side < 0.0 else Tuning.WORLD_W + 24.0
				velocity = Vector2(-from_side * 170.0, 105.0) * mult
		P.FLY:
			position += velocity * delta
			_sprite.rotation = sin(Time.get_ticks_msec() * 0.02) * 0.05
			if position.x < -60 or position.x > Tuning.WORLD_W + 60 or position.y > game.cam_bottom() + 40:
				queue_free()
