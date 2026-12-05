class_name AimPreview
extends Node2D
## Dotted launch arc showing the first PREVIEW_FRACTION of the flight (spec §3.1B).

var _pts: PackedVector2Array = []
var _dot: Texture2D
var _head: Texture2D


func _ready() -> void:
	top_level = true
	z_index = 20
	_dot = Art.anim_tex("fx_aim_dot.png")
	_head = Art.anim_tex("fx_aim_head.png")


func show_arc(start: Vector2, v: Vector2) -> void:
	_pts.clear()
	var total := 0.9
	if v.y < 0.0:
		total = 2.0 * -v.y / Tuning.GRAVITY
	total = maxf(total, 0.4) * Tuning.PREVIEW_FRACTION
	var t := 0.0
	while t <= total:
		var p := start + v * t + Vector2(0, 0.5 * Tuning.GRAVITY * t * t)
		if p.x < Tuning.WALL_L or p.x > Tuning.WALL_R:
			break
		_pts.append(p)
		t += 0.03
	queue_redraw()


func clear() -> void:
	_pts.clear()
	queue_redraw()


func _draw() -> void:
	var n := _pts.size()
	if n < 2:
		return
	for i in range(2, n - 1, 2):
		var a := 1.0 - float(i) / float(n) * 0.7
		draw_texture(_dot, _pts[i] - _dot.get_size() * 0.5, Color(1, 1, 1, a))
	var tip := _pts[n - 1]
	var dir := (_pts[n - 1] - _pts[n - 2]).normalized()
	draw_set_transform(tip, dir.angle(), Vector2.ONE)
	draw_texture(_head, -_head.get_size() * 0.5, Color(1, 1, 1, 0.8))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
