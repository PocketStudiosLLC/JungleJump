class_name SporeShroom
extends JJObject
## Wall mushroom (role "shooter") that fires a spore across the gap every few seconds.
## Telegraph: the cap puffs up and shakes for 0.5 s. The ruins dart trap plays its
## "warn" frame instead and fires a straight dart.

const TELL_TIME := 0.5
var interval := 2.5
var speed := 75.0
var _timer := 0.0
var _telling := false
var _sprite: AnimatedSprite2D
var _base := Vector2(-4, -26)
var _muzzle := Vector2(24, -14)


func _init(wall_side: int, mult: float) -> void:
	kind = Kind.SPORE_SHROOM
	side = wall_side
	interval = 2.5 / mult
	speed = 75.0 * mult
	_timer = randf_range(0.8, interval)
	local_rect = Rect2(0, -20, 20, 24)


func _ready() -> void:
	_sprite = Biomes.anim_sprite(biome, "shooter")
	_sprite.centered = false
	var size := Vector2(32, 32)
	var ft := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
	if ft:
		size = ft.get_size()
	_base = Vector2(-4, -10 - size.y * 0.5)
	_muzzle = Vector2(size.x - 8, -10 - size.y * 0.125)
	_sprite.position = _base
	add_child(_sprite)
	var glow := Color("b05cff") if biome == "jungle" else Biomes.glow_color(biome)
	add_child(Glow.make(glow, 0.5, 0.9, Vector2(size.x * 0.45, -16)))


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_timer -= delta
	if not _telling and _timer <= TELL_TIME:
		_telling = true
		if _sprite.sprite_frames.has_animation("warn"):
			_sprite.play("warn")
	if _telling and _sprite.animation == "warn":
		_sprite.position = _base + Vector2(randf_range(-0.5, 0.5), 0)
	elif _telling:
		var k := 1.0 - _timer / TELL_TIME
		_sprite.scale = Vector2(1.0 + 0.15 * k, 1.0 + 0.2 * k)
		_sprite.position = Vector2(-4 + randf_range(-0.7, 0.7) * k, -26 - 4.0 * k)
	if _timer <= 0.0:
		_fire()
		_telling = false
		_timer = interval
		_sprite.scale = Vector2.ONE
		_sprite.position = _base
		if _sprite.sprite_frames.has_animation("idle"):
			_sprite.play("idle")


func _fire() -> void:
	var muzzle := to_world(_muzzle)
	var dir := -float(side)
	var s := Spore.new(Vector2(dir * speed * (1.4 if biome != "jungle" else 1.0), 0))
	s.position = muzzle
	s.biome = biome
	s.role = "shot"
	game.add_object(s)
	Fx.spawn(game.world, "spore_puff", muzzle, 16, side == 1)
	if on_screen():
		Audio.sfx("spore")
