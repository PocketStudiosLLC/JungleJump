class_name Walls
extends Node2D
## Two tiled bark trunks that follow the camera. Only the inner edge is on screen.

const TILE_W := 48.0
const TILE_H := 96.0
const TILES_OUT := 4  # extra width so wide screens still see trunk
var _left: Sprite2D
var _right: Sprite2D


func _ready() -> void:
	z_index = 5
	_left = _make(false)
	_right = _make(true)


func _make(flip: bool) -> Sprite2D:
	var s := Art.sprite("bark_wall_tile", false)
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.flip_h = flip
	add_child(s)
	return s


func follow(cam_top: float, view_h: float) -> void:
	var top := floorf(cam_top / TILE_H) * TILE_H - TILE_H
	var region := Rect2(0, 0, TILE_W * TILES_OUT, view_h + TILE_H * 3.0)
	_left.region_rect = region
	_right.region_rect = region
	_left.position = Vector2(Tuning.WALL_L - TILE_W * TILES_OUT, top)
	_right.position = Vector2(Tuning.WALL_R, top)
