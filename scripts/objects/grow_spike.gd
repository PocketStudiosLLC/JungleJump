class_name GrowSpike
extends JJObject
## Crystal Cave NEW mechanic (spec §16.4 #5): crystal spikes that grow out of the wall
## on a timer. Frame 0 (sparkle) is the telegraph; frames 1-3 grow; then retract.

enum P { HIDDEN, TELL, GROW, OUT, SHRINK }

const TELL_TIME := 0.6
const GROW_TIME := 0.18
const OUT_TIME := 1.4
var off_time := 1.8
var _p := P.HIDDEN
var _timer := 0.0
var _sprite: AnimatedSprite2D


func _init(wall_side: int, mult: float) -> void:
	kind = Kind.SPIKES
	side = wall_side
	is_hazard = true
	active = false
	off_time = 1.8 / mult
	_timer = randf_range(0.3, off_time)
	local_rect = Rect2(0, -15, 14, 30)


func _ready() -> void:
	_sprite = Biomes.anim_sprite(biome, "new_grow_spike", "grow")
	_sprite.centered = false
	_sprite.position = Vector2(-4, -24)
	_sprite.stop()
	_sprite.frame = 0
	_sprite.visible = false
	add_child(_sprite)
	add_child(Glow.make(Biomes.glow_color(biome), 0.4, 0.6, Vector2(6, 0)))


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_timer -= delta
	match _p:
		P.HIDDEN:
			if _timer <= 0.0:
				_p = P.TELL
				_timer = TELL_TIME
				_sprite.visible = true
				_sprite.frame = 0
		P.TELL:
			_sprite.modulate.a = 0.5 + 0.5 * sin(_timer * 40.0)
			if _timer <= 0.0:
				_sprite.modulate.a = 1.0
				_p = P.GROW
				_timer = GROW_TIME
		P.GROW:
			_sprite.frame = clampi(1 + int((1.0 - _timer / GROW_TIME) * 3.0), 1, 3)
			active = _sprite.frame >= 2
			if _timer <= 0.0:
				_sprite.frame = 3
				active = true
				_p = P.OUT
				_timer = OUT_TIME
				if on_screen():
					Audio.sfx("crumble", -8.0, 0.6)
		P.OUT:
			if _timer <= 0.0:
				_p = P.SHRINK
				_timer = GROW_TIME
		P.SHRINK:
			_sprite.frame = clampi(3 - int((1.0 - _timer / GROW_TIME) * 3.0), 1, 3)
			active = _sprite.frame >= 2
			if _timer <= 0.0:
				active = false
				_sprite.visible = false
				_p = P.HIDDEN
				_timer = off_time
