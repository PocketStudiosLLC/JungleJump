class_name LightBeam
extends JJObject
## Crystal Cave NEW mechanic (spec §16.4 #5): two crystal emitters face each other
## across the gap. The warn tile shimmers ~0.8 s, then the beam fires for ~0.6 s.

enum P { OFF, WARN, FIRE }

const WARN_TIME := 0.8
const FIRE_TIME := 0.6
var off_time := 2.0
var _p := P.OFF
var _timer := 0.0
var _gap := 184.0
var _emitters: Array[AnimatedSprite2D] = []
var _beam: Texture2D
var _warn: Texture2D


func _init(mult: float) -> void:
	kind = Kind.BEAM
	is_hazard = true
	active = false
	off_time = 2.0 / mult
	_timer = randf_range(0.5, off_time)


func _ready() -> void:
	z_index = 3
	_gap = Tuning.WALL_R - Tuning.WALL_L
	position = Vector2(Tuning.WALL_L, position.y)
	local_rect = Rect2(10, -3, _gap - 20, 6)
	_beam = Biomes.tex(biome, "new_beam_tile")
	_warn = Biomes.tex(biome, "new_beam_warn_tile")
	for k in 2:
		var e := Biomes.anim_sprite(biome, "new_beam_emitter")
		e.position = Vector2(6 if k == 0 else _gap - 6, 0)
		e.flip_h = k == 1
		add_child(e)
		_emitters.append(e)
	add_child(Glow.make(Biomes.glow_color(biome), 0.4, 0.5, Vector2(6, 0)))
	add_child(Glow.make(Biomes.glow_color(biome), 0.4, 0.5, Vector2(_gap - 6, 0)))


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_timer -= delta
	match _p:
		P.OFF:
			if _timer <= 0.0:
				_p = P.WARN
				_timer = WARN_TIME
				if on_screen():
					Audio.sfx("warn", -8.0)
		P.WARN:
			if _timer <= 0.0:
				_p = P.FIRE
				_timer = FIRE_TIME
				active = true
				for e in _emitters:
					if e.sprite_frames.has_animation("fire"):
						e.play("fire")
				if on_screen():
					Audio.sfx("slowmo", -6.0)
		P.FIRE:
			if _timer <= 0.0:
				_p = P.OFF
				_timer = off_time
				active = false
				for e in _emitters:
					e.play("idle")
	queue_redraw()


func _draw() -> void:
	var r := Rect2(12, -4, _gap - 24, 8)
	if _p == P.WARN and _warn:
		var a := 0.35 + 0.35 * sin(_timer * 30.0)
		draw_texture_rect(_warn, r, true, Color(1, 1, 1, a))
	elif _p == P.FIRE and _beam:
		draw_texture_rect(_beam, r, true)
