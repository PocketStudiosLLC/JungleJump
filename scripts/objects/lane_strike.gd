class_name LaneStrike
extends JJObject
## Boss lane attack (tongue lash, light beam, tail sweep): a column at an X flashes
## for warn_time, then becomes a hazard from the boss down to the screen bottom.

const WIDTH := 12.0
const HIT_TIME := 0.45
var lane_x := 120.0
var top_offset := 60.0
var warn_time := 0.8
var tile: Texture2D
var rotate_tile := false
var color := Color(1, 1, 1)
var _t := 0.0
var _hit := false


func _init(x: float, offset_y: float, warn: float) -> void:
	kind = Kind.BOSS
	is_hazard = true
	active = false
	lane_x = x
	top_offset = offset_y
	warn_time = warn


func _ready() -> void:
	z_index = 3
	_follow()


func _follow() -> void:
	position = Vector2(lane_x, game.cam_top() + top_offset)
	local_rect = Rect2(-WIDTH * 0.5 + 2.0, 0, WIDTH - 4.0, game.view_size().y)


func _physics_process(delta: float) -> void:
	_t += hz(delta)
	_follow()
	if not _hit and _t >= warn_time:
		_hit = true
		active = true
		game.shake = maxf(game.shake, 2.0)
		Audio.sfx("snap")
	if _t >= warn_time + HIT_TIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var h: float = game.view_size().y
	if not _hit:
		var a := 0.1 + 0.12 * absf(sin(_t * 18.0))
		draw_rect(Rect2(-WIDTH * 0.5, 0, WIDTH, h), Color(color, a))
		draw_rect(Rect2(-WIDTH * 0.5, 0, 1, h), Color(color, 0.5))
		draw_rect(Rect2(WIDTH * 0.5 - 1, 0, 1, h), Color(color, 0.5))
		return
	var k := 1.0 - (_t - warn_time) / HIT_TIME
	var len := h * clampf((_t - warn_time) / 0.08, 0.0, 1.0)
	if tile == null:
		draw_rect(Rect2(-WIDTH * 0.5, 0, WIDTH, len), Color(color, 0.85 * k + 0.15))
		draw_rect(Rect2(-2, 0, 4, len), Color(1, 1, 1, k))
	elif rotate_tile:
		# Tile is drawn to repeat in x: rotate it to run down the lane.
		var th := tile.get_height()
		draw_set_transform(Vector2(th * 0.5, 0), PI * 0.5)
		draw_texture_rect(tile, Rect2(0, 0, len, th), true)
		draw_set_transform(Vector2.ZERO)
	else:
		var tw := tile.get_width()
		draw_texture_rect(tile, Rect2(-tw * 0.5, 0, tw, len), true)
