class_name Glow
extends RefCounted
## Soft PointLight2D for bioluminescence (spec §6.3).

static var _tex: GradientTexture2D


static func texture() -> GradientTexture2D:
	if _tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_tex = GradientTexture2D.new()
		_tex.gradient = g
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(0.5, 0.0)
		_tex.width = 64
		_tex.height = 64
	return _tex


static func make(color: Color, energy: float, size_scale: float, offset := Vector2.ZERO) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = texture()
	l.color = color
	l.energy = energy
	l.texture_scale = size_scale
	l.position = offset
	l.blend_mode = Light2D.BLEND_MODE_ADD
	return l
