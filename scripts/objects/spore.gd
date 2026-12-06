class_name Spore
extends JJObject
## Spore projectile: drifts across the gap with a slight wobble.

var velocity := Vector2.ZERO
var _t := 0.0
var _sprite: Sprite2D
var _dart := false


func _init(v: Vector2) -> void:
	kind = Kind.SPORE
	is_hazard = true
	velocity = v
	local_rect = Rect2(-4, -4, 8, 8)


func _ready() -> void:
	_dart = biome != "jungle" and Biomes.has_role(biome, "shot")
	_sprite = Sprite2D.new()
	_sprite.texture = Biomes.tex(biome, "shot") if _dart else Art.tex("spore")
	_sprite.flip_h = _dart and velocity.x < 0.0
	add_child(_sprite)
	if _dart:
		local_rect = Rect2(-6, -3, 12, 6)


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_t += delta
	position += velocity * delta
	if not _dart:
		position.y += sin(_t * 7.0) * 12.0 * delta
		_sprite.rotation += delta * 3.0
		_sprite.scale = Vector2.ONE * (1.0 + 0.12 * sin(_t * 10.0))
	if position.x < Tuning.WALL_L - 10 or position.x > Tuning.WALL_R + 10:
		queue_free()
