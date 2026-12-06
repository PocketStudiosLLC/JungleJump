class_name Snake
extends JJObject
## Hides in a trunk pocket and lunges out on a timer, or early when the spider is close.
## Telegraph: eyes brighten, the pocket shakes, hiss (0.5 s).

enum P { IDLE, TELL, OUT, HOLD, BACK }

const REACH := 48.0
const TELL_TIME := 0.5
const OUT_TIME := 0.12
const HOLD_TIME := 0.35
const BACK_TIME := 0.25

var interval := 2.6
var _p := P.IDLE
var _timer := 0.0
var _reach := 0.0
var _pocket: Sprite2D
var _body: Sprite2D
var _body_w := 48.0


func _init(wall_side: int, mult: float) -> void:
	kind = Kind.SNAKE
	side = wall_side
	is_hazard = true
	active = false
	interval = 2.6 / mult
	_timer = randf_range(0.6, interval)


func _ready() -> void:
	_body = Sprite2D.new()
	_body.centered = false
	_body.texture = Biomes.first_frame(biome, "lurker_lunge")
	_body_w = _body.texture.get_width() if _body.texture else 48.0
	_body.region_enabled = true
	_body.position = Vector2(0, -11)
	_body.visible = false
	add_child(_body)
	_pocket = Sprite2D.new()
	_pocket.centered = false
	_pocket.texture = Biomes.tex(biome, "lurker_pocket")
	_pocket.position = Vector2(-14, -16)
	add_child(_pocket)
	_pocket.modulate = Color(0.6, 0.6, 0.7)


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_timer -= delta
	match _p:
		P.IDLE:
			if _player_near() and _timer > 0.15:
				_timer = 0.15
			if _timer <= 0.0:
				_p = P.TELL
				_timer = TELL_TIME
				_pocket.modulate = Color(1.3, 1.3, 1.0)
				if on_screen():
					Audio.sfx("hiss")
		P.TELL:
			_pocket.position.x = -14 + randf_range(-1, 1)
			if _timer <= 0.0:
				_pocket.position.x = -14
				_p = P.OUT
				_timer = OUT_TIME
				active = true
				_body.visible = true
		P.OUT:
			_set_reach(REACH * (1.0 - _timer / OUT_TIME))
			if _timer <= 0.0:
				_set_reach(REACH)
				_p = P.HOLD
				_timer = HOLD_TIME
		P.HOLD:
			if _timer <= 0.0:
				_p = P.BACK
				_timer = BACK_TIME
		P.BACK:
			_set_reach(REACH * _timer / BACK_TIME)
			if _timer <= 0.0:
				_set_reach(0.0)
				_body.visible = false
				active = false
				_p = P.IDLE
				_timer = interval
				_pocket.modulate = Color(0.6, 0.6, 0.7)


func _set_reach(r: float) -> void:
	_reach = clampf(r, 0.0, REACH)
	var w := clampf(_reach * _body_w / REACH, 1.0, _body_w)
	_body.region_rect = Rect2(_body_w - w, 0, w, 22)
	local_rect = Rect2(2, -6, maxf(_reach - 4.0, 0.0), 12)


func _player_near() -> bool:
	var sp: Node2D = game.player
	return absf(sp.position.y - global_position.y) < 34.0 and absf(sp.position.x - global_position.x) < 70.0
