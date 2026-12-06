class_name Robin
extends JJObject
## Flies a fixed horizontal (wall to wall) or vertical (up/down) patrol (role "patrol").

var horizontal := true
var speed := 55.0
var _origin := Vector2.ZERO
var _dir := 1.0
var _sprite: AnimatedSprite2D
const SPEED_MULT := {"mushroom": 0.8, "storm": 1.3, "cave": 1.1}
var _t := 0.0
var _chirped := false


func _init(is_horizontal: bool, mult: float) -> void:
	kind = Kind.ROBIN
	is_hazard = true
	horizontal = is_horizontal
	speed = (55.0 if horizontal else 45.0) * mult
	local_rect = Rect2(-12, -9, 24, 18)
	_dir = 1.0 if randf() < 0.5 else -1.0


func _ready() -> void:
	_origin = position
	speed *= float(SPEED_MULT.get(biome, 1.0))
	_sprite = Biomes.anim_sprite(biome, "patrol")
	add_child(_sprite)



func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_t += delta
	if not _chirped and on_screen(-10.0):
		_chirped = true
		Audio.sfx("chirp")
	if horizontal:
		position.x += _dir * speed * delta
		if position.x > Tuning.WALL_R - 22.0:
			_dir = -1.0
		elif position.x < Tuning.WALL_L + 22.0:
			_dir = 1.0
		position.y = _origin.y + sin(_t * 6.0) * 2.0
		_sprite.flip_h = _dir < 0.0
	else:
		position.y += _dir * speed * delta
		if position.y > _origin.y + 50.0:
			_dir = -1.0
		elif position.y < _origin.y - 50.0:
			_dir = 1.0
		_sprite.flip_h = sin(_t * 0.7) < 0.0
