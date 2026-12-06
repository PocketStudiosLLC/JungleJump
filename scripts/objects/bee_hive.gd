class_name BeeHive
extends JJObject
## Touching the hive (or getting close) releases a swarm that chases for ~4 s.

const SWARM := 4
const HIVE_SWARM := 6  # Hive Hollow guard bees come in bigger swarms
var mult := 1.0
var released := false
var _sprite: Sprite2D
var _idle_bees: Array[AnimatedSprite2D] = []
var _t := 0.0
var _buzzing := false


func _init(wall_side: int, m: float) -> void:
	kind = Kind.HIVE
	side = wall_side
	mult = m
	local_rect = Rect2(-4, -22, 36, 44)  # generous trigger zone


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture = Biomes.tex(biome, "swarm_home")
	_sprite.position = Vector2(-2, -19)
	add_child(_sprite)
	for i in 2:
		var b := Biomes.anim_sprite(biome, "swarm_unit")
		add_child(b)
		_idle_bees.append(b)
	var glow := Color("f2c14e") if biome == "jungle" else Biomes.glow_color(biome)
	add_child(Glow.make(glow, 0.35, 0.7, Vector2(12, 0)))


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_t += delta
	for i in _idle_bees.size():
		var a := _t * 3.0 + i * PI
		_idle_bees[i].position = Vector2(14 + cos(a) * 16, sin(a * 1.3) * 10)
		_idle_bees[i].flip_h = sin(a) > 0
	if not _buzzing and on_screen() and not released:
		_buzzing = true


func trigger() -> void:
	if released:
		return
	released = true
	for b in _idle_bees:
		b.queue_free()
	_idle_bees.clear()
	_sprite.modulate = Color(0.7, 0.6, 0.5)
	var tw := create_tween()
	tw.tween_property(_sprite, "rotation", 0.15, 0.06)
	tw.tween_property(_sprite, "rotation", -0.15, 0.08)
	tw.tween_property(_sprite, "rotation", 0.0, 0.06)
	for i in (HIVE_SWARM if biome == "hive" else SWARM):
		var bee := Bee.new(mult, i)
		bee.biome = biome
		bee.role = "swarm"
		bee.position = to_world(Vector2(14, randf_range(-8, 8)))
		game.add_object(bee)
	Audio.sfx("buzz")
