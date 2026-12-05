class_name Decor
extends Node2D
## Simple world decorations: the forest floor and the personal-best line.

enum Type { GROUND, BEST_LINE }
var type: Type


func _init(t: Type) -> void:
	type = t
	z_index = 2 if t == Type.GROUND else 8


func _draw() -> void:
	match type:
		Type.GROUND:
			draw_rect(Rect2(-400, 12, 1040, 900), Color("0b1511"))
			draw_rect(Rect2(-400, 12, 1040, 2), Color("1f3b2c"))
			for i in 24:
				var x := Tuning.WALL_L + 6.0 + i * 8.0
				draw_line(Vector2(x, 12), Vector2(x + 2, 6 - (i * 7) % 5), Color("2f6b4a"), 1.0)
		Type.BEST_LINE:
			var x := Tuning.WALL_L
			while x < Tuning.WALL_R:
				draw_line(Vector2(x, 0), Vector2(minf(x + 6.0, Tuning.WALL_R), 0), Color(UIKit.GOLD, 0.8), 1.0)
				x += 10.0
			draw_string(ThemeDB.fallback_font, Vector2(Tuning.WALL_L + 4, -3), "BEST", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(UIKit.GOLD, 0.9))
