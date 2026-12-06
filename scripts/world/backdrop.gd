class_name Backdrop
extends Node2D
## Parallax depth (spec §6.2): far, mid and near layers. Uses the art agent's grey
## bg_far/mid/near strips (240x640, tile vertically) tinted by the palette; each biome
## has its own set and they crossfade before a seam (spec §16.5). Falls back to
## procedural shapes if a strip is missing.

const REPEAT_H := 640.0

var _far: Parallax2D
var _mid: Parallax2D
var _near: Parallax2D
var _far_art: _Layer
var _mid_art: _Layer
var _near_art: _Layer


func _ready() -> void:
	_far = _make_layer(0.15, -30)
	_far_art = _Layer.new(0, 11)
	_far.add_child(_far_art)
	_mid = _make_layer(0.4, -20)
	_mid_art = _Layer.new(1, 23)
	_mid.add_child(_mid_art)
	_near = _make_layer(1.35, 40)
	_near_art = _Layer.new(2, 37)
	_near.add_child(_near_art)


func _make_layer(scroll: float, z: int) -> Parallax2D:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(1.0, scroll)
	p.repeat_size = Vector2(0, REPEAT_H)
	p.repeat_times = 3
	p.z_index = z
	add_child(p)
	return p


func apply(pal: Dictionary) -> void:
	_far_art.modulate = pal.far
	_mid_art.modulate = pal.mid
	_near_art.modulate = pal.near


## Biome art: [current id, next id, crossfade t] from Biomes.backdrop_at.
func set_biomes(blend: Array) -> void:
	for l: _Layer in [_far_art, _mid_art, _near_art]:
		l.set_pair(blend[0], blend[1], blend[2])


class _Layer extends Node2D:
	var kind := 0
	var seed_value := 0

	var tex: Texture2D
	var tex_b: Texture2D
	var mix := 0.0
	var _key := ""

	func _init(k: int, s: int) -> void:
		kind = k
		seed_value = s
		var path := "res://assets/pixel/%s.png" % ["bg_far", "bg_mid", "bg_near"][k]
		if ResourceLoader.exists(path):
			tex = load(path)

	func set_pair(a: String, b: String, t: float) -> void:
		var role: String = ["bg_far", "bg_mid", "bg_near"][kind]
		var key := "%s|%s|%.2f" % [a, b, t]
		if key == _key:
			return
		_key = key
		var ta := Biomes.tex(a, role)
		if ta:
			tex = ta
		tex_b = Biomes.tex(b, role) if t > 0.0 else null
		mix = t
		queue_redraw()

	func _draw() -> void:
		if tex:
			if tex_b and mix > 0.0 and tex_b != tex:
				draw_texture(tex, Vector2.ZERO, Color(1, 1, 1, minf(1.0, 2.0 * (1.0 - mix))))
				draw_texture(tex_b, Vector2.ZERO, Color(1, 1, 1, minf(1.0, 2.0 * mix)))
			else:
				draw_texture(tex, Vector2.ZERO)
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var w := Tuning.WORLD_W
		match kind:
			0:  # far: thin trunks + leaf clouds
				for i in 9:
					var x := rng.randf_range(-40, w + 40)
					var tw := rng.randf_range(6, 14)
					draw_rect(Rect2(x, 0, tw, Backdrop.REPEAT_H), Color(1, 1, 1, 0.55))
					draw_rect(Rect2(x, 0, 1, Backdrop.REPEAT_H), Color(1.6, 1.6, 1.8, 0.35))
				for i in 14:
					var c := Vector2(rng.randf_range(-20, w + 20), rng.randf_range(0, Backdrop.REPEAT_H))
					for j in 4:
						draw_circle(c + Vector2(rng.randf_range(-14, 14), rng.randf_range(-8, 8)), rng.randf_range(8, 16), Color(1, 1, 1, 0.45))
			1:  # mid: thicker trunks, branches and vines
				for i in 5:
					var x := rng.randf_range(10, w - 10)
					var tw := rng.randf_range(14, 24)
					draw_rect(Rect2(x, 0, tw, Backdrop.REPEAT_H), Color(1, 1, 1, 0.8))
					draw_rect(Rect2(x + tw - 2, 0, 2, Backdrop.REPEAT_H), Color(1.5, 1.6, 1.8, 0.5))
					for b in 3:
						var y := rng.randf_range(0, Backdrop.REPEAT_H)
						var dir := -1.0 if rng.randf() < 0.5 else 1.0
						var bx := x + (tw if dir > 0 else 0.0)
						draw_line(Vector2(bx, y), Vector2(bx + dir * rng.randf_range(18, 40), y - rng.randf_range(4, 16)), Color(1, 1, 1, 0.8), 3.0)
				for i in 7:
					var x := rng.randf_range(0, w)
					var y := rng.randf_range(0, Backdrop.REPEAT_H)
					var l := rng.randf_range(30, 90)
					draw_line(Vector2(x, y), Vector2(x + rng.randf_range(-4, 4), y + l), Color(1, 1, 1, 0.7), 1.5)
			2:  # near: fronds hugging the screen edges (don't cover the play gap)
				for i in 6:
					var left := i % 2 == 0
					var base := Vector2(-6.0 if left else w + 6.0, rng.randf_range(0, Backdrop.REPEAT_H))
					var dir := 1.0 if left else -1.0
					for leaf in 5:
						var a := deg_to_rad(rng.randf_range(-50, 40))
						var length := rng.randf_range(26, 46)
						var tip := base + Vector2(cos(a) * dir, sin(a)) * length
						var mid := base.lerp(tip, 0.5)
						var perp := (tip - base).orthogonal().normalized() * rng.randf_range(4, 7)
						draw_colored_polygon(PackedVector2Array([base, mid + perp, tip, mid - perp]), Color(1, 1, 1, 0.92))
