class_name Bee
extends JJObject
## Chases the spider for CHASE_TIME, then flies off. Slower than a leaping spider.

const CHASE_TIME := 4.0
var speed := 70.0
var velocity := Vector2.ZERO
var _t := 0.0
var _seed := 0.0
var _sprite: AnimatedSprite2D


func _init(mult: float, index: int) -> void:
	kind = Kind.BEE
	is_hazard = true
	speed = 70.0 * mult
	_seed = index * 1.7
	local_rect = Rect2(-5, -5, 10, 10)


func _ready() -> void:
	_sprite = Biomes.anim_sprite(biome, "swarm_unit")
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_t += delta
	var target: Vector2
	if _t < CHASE_TIME:
		var sp: Node2D = game.player
		target = sp.position + Vector2(cos(_t * 4.0 + _seed) * 14.0, sin(_t * 5.0 + _seed) * 10.0)
		var desired := (target - position).normalized() * speed
		velocity = velocity.lerp(desired, minf(delta * 3.0, 1.0))
	else:
		velocity = velocity.lerp(Vector2(signf(position.x - Tuning.WORLD_W * 0.5) * 120.0, -90.0), minf(delta * 2.0, 1.0))
		if position.x < -30 or position.x > Tuning.WORLD_W + 30 or not on_screen(60.0):
			queue_free()
	position += velocity * delta
	_sprite.flip_h = velocity.x < 0.0
	_sprite.position.y = sin(_t * 30.0) * 0.8
