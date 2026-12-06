class_name MenuScenery
extends Node2D
## Slowly climbing trunks + parallax silhouettes behind the main menu.

var _t := 0.0
var _walls: Walls
var _layers: Array[Node2D] = []
var _speeds := [0.15, 0.4]


func _ready() -> void:
	var pal: Dictionary = Biomes.palette("jungle", "night")
	for i in 2:
		var holder := Node2D.new()
		var art := Backdrop._Layer.new(i, [11, 23][i])
		art.modulate = pal.far if i == 0 else pal.mid
		holder.add_child(art)
		var art2 := Backdrop._Layer.new(i, [11, 23][i])
		art2.modulate = art.modulate
		art2.position.y = -Backdrop.REPEAT_H
		holder.add_child(art2)
		add_child(holder)
		_layers.append(holder)
	_walls = Walls.new()
	add_child(_walls)
	var ff := CPUParticles2D.new()
	ff.texture = Art.tex("firefly")
	ff.amount = 12
	ff.lifetime = 5.0
	ff.preprocess = 5.0
	ff.position = Vector2(Tuning.WORLD_W * 0.5, 0)
	ff.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ff.emission_rect_extents = Vector2(110, 300)
	ff.gravity = Vector2(0, -3)
	ff.spread = 180.0
	ff.initial_velocity_max = 6.0
	add_child(ff)
	_fit()
	get_viewport().size_changed.connect(_fit)


func _fit() -> void:
	var vs := get_viewport_rect().size
	scale = Vector2.ONE * Tuning.ZOOM
	position = Vector2((vs.x - Tuning.WORLD_W * Tuning.ZOOM) * 0.5, vs.y * 0.5)


func _process(delta: float) -> void:
	_t += delta
	var climb := _t * 12.0
	var view_h := get_viewport_rect().size.y / Tuning.ZOOM
	_walls.position.y = 0.0
	_walls.follow(-climb - view_h * 0.5, view_h)
	_walls.position.y = climb
	for i in _layers.size():
		_layers[i].position.y = fmod(climb * _speeds[i], Backdrop.REPEAT_H) - view_h * 0.5 + Backdrop.REPEAT_H * 0.5
