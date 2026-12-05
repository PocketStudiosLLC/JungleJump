class_name CountdownRing
extends Control

var progress := 1.0:
	set(v):
		progress = v
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 8.0
	draw_arc(c, r, 0.0, TAU, 64, Color(1, 1, 1, 0.15), 10.0, true)
	draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * progress, 64, UIKit.RIM, 10.0, true)
