class_name SporeShroom
extends JJObject
## Wall mushroom that fires a spore across the gap every few seconds.
## Telegraph: the cap puffs up and shakes for 0.5 s.

const TELL_TIME := 0.5
var interval := 2.5
var speed := 75.0
var _timer := 0.0
var _telling := false
var _sprite: Sprite2D


func _init(wall_side: int, mult: float) -> void:
	kind = Kind.SPORE_SHROOM
	side = wall_side
	interval = 2.5 / mult
	speed = 75.0 * mult
	_timer = randf_range(0.8, interval)
	local_rect = Rect2(0, -20, 20, 24)


func _ready() -> void:
	_sprite = Art.sprite("spore_mushroom", false)
	_sprite.position = Vector2(-4, -26)
	add_child(_sprite)
	add_child(Glow.make(Color("b05cff"), 0.5, 0.9, Vector2(14, -16)))


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_timer -= delta
	if not _telling and _timer <= TELL_TIME:
		_telling = true
	if _telling:
		var k := 1.0 - _timer / TELL_TIME
		_sprite.scale = Vector2(1.0 + 0.15 * k, 1.0 + 0.2 * k)
		_sprite.position = Vector2(-4 + randf_range(-0.7, 0.7) * k, -26 - 4.0 * k)
	if _timer <= 0.0:
		_fire()
		_telling = false
		_timer = interval
		_sprite.scale = Vector2.ONE
		_sprite.position = Vector2(-4, -26)


func _fire() -> void:
	var muzzle := to_world(Vector2(24, -14))
	var dir := -float(side)
	var s := Spore.new(Vector2(dir * speed, 0))
	s.position = muzzle
	game.add_object(s)
	Fx.spawn(game.world, "spore_puff", muzzle, 16, side == 1)
	if on_screen():
		Audio.sfx("spore")
