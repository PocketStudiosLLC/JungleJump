class_name Vine
extends JJObject
## Hangs from an anchor and swings. Grab anywhere below the top 12 px.

var length := 80.0
var amp := 0.22
var omega := 1.7
var phase := 0.0
var angle := 0.0
var _t := 0.0
var _stress := 0.0
var _line: Sprite2D


func _init(vine_length: float, sway: float) -> void:
	kind = Kind.VINE
	length = vine_length
	amp = sway
	phase = randf() * TAU


func _ready() -> void:
	if biome == "ruins":
		omega = 1.3  # heavy chain swings slower
	elif biome == "storm":
		amp += 0.1  # storm vines sway a lot
	_line = Sprite2D.new()
	_line.centered = false
	_line.texture = Biomes.tex(biome, "swing_tile")
	_line.region_enabled = true
	_line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_line.region_rect = Rect2(0, 0, 16, length)
	_line.position = Vector2(-8, 0)
	add_child(_line)
	var anchor := Sprite2D.new()
	anchor.texture = Biomes.tex(biome, "swing_anchor")
	anchor.position = Vector2(0, -4)  # art: vine attaches 4 px below the sprite centre
	anchor.z_index = 1
	add_child(anchor)


func _process(delta: float) -> void:
	_t += delta
	angle = amp * sin(omega * _t + phase) + randf_range(-0.03, 0.03) * _stress
	rotation = -angle


func point_at(d: float) -> Vector2:
	return global_position + Vector2(sin(angle), cos(angle)) * d


func overlaps(r: Rect2) -> bool:
	if not active:
		return false
	var c := r.get_center()
	var a := global_position
	var closest := Geometry2D.get_closest_point_to_segment(c, a, point_at(length))
	return closest.distance_to(c) < r.size.x * 0.5 + 3.0 and closest.distance_to(a) > 12.0


func grab_distance(p: Vector2) -> float:
	var a := global_position
	var closest := Geometry2D.get_closest_point_to_segment(p, a, point_at(length))
	return clampf(closest.distance_to(a), 16.0, length)


func hang_point(d: float) -> Vector2:
	return point_at(d)


func on_grab() -> void:
	amp = minf(amp + 0.08, 0.5)


func set_stress(s: float) -> void:
	_stress = s
	_line.modulate = Color(1, 1 - 0.5 * s, 1 - 0.5 * s)


func on_release() -> void:
	set_stress(0.0)


func snap() -> void:
	active = false
	var tw := create_tween()
	tw.tween_property(_line, "position:y", 30.0, 0.4)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)
