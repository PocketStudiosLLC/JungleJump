class_name Branch
extends JJObject
## Sticks out of a wall. The spider hangs from the tip; the branch bends with the aim pull.

const TIP := Vector2(44, 8)
var _pivot: Node2D
var _stress := 0.0
var _bend := 0.0


func _init(wall_side: int) -> void:
	kind = Kind.BRANCH
	side = wall_side
	local_rect = Rect2(14, -10, 42, 20)


func _ready() -> void:
	_pivot = Node2D.new()
	_pivot.position = Vector2(-8, 0)
	add_child(_pivot)
	var s := Sprite2D.new()
	s.centered = false
	s.texture = Biomes.tex(biome, "fling")
	s.position = Vector2(0, -11)
	_pivot.add_child(s)


func _process(_delta: float) -> void:
	var jitter := randf_range(-0.03, 0.03) * _stress
	_pivot.rotation = _bend + jitter


func grab_distance(_p: Vector2) -> float:
	return 0.0


func hang_point(_d: float) -> Vector2:
	var local := _pivot.position + (TIP - _pivot.position).rotated(_pivot.rotation)
	return to_world(local)


func set_pull(v: Vector2) -> void:
	# Bend down when pulled down, mirrored on the right wall.
	_bend = clampf(v.y * 0.03, -0.35, 0.35)


func set_stress(s: float) -> void:
	_stress = s
	modulate = Color(1, 1 - 0.4 * s, 1 - 0.4 * s)


func on_release() -> void:
	set_stress(0.0)
	var start := _bend
	_bend = 0.0
	_pivot.rotation = -start * 0.6
	var tw := create_tween()
	tw.tween_property(_pivot, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func snap() -> void:
	active = false
	var tw := create_tween()
	tw.tween_property(_pivot, "rotation", 1.2, 0.25)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)
