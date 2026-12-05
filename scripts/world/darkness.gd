class_name Darkness
extends CanvasLayer
## Night darkness with a light circle around the spider (Storm Crown).
## The Firefly Lantern widens the circle (spec §4.3).

const SHADER := """
shader_type canvas_item;
uniform vec2 center;
uniform float radius = 220.0;
uniform float strength = 0.0;
void fragment() {
	float d = distance(FRAGCOORD.xy, center);
	float a = smoothstep(radius * 0.55, radius, d) * strength;
	COLOR = vec4(0.0, 0.0, 0.02, a);
}
"""

var strength := 0.0
var radius := 220.0
var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = 5
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat
	add_child(_rect)


func update(screen_pos: Vector2, dark: float, light_radius: float) -> void:
	strength = move_toward(strength, dark, 0.02)
	radius = lerpf(radius, light_radius, 0.08)
	_rect.visible = strength > 0.01
	# FRAGCOORD is in window pixels; convert from viewport coords.
	var vp := get_viewport()
	var scale := Vector2(vp.get_window().size) / vp.get_visible_rect().size if vp.get_window() else Vector2.ONE
	_mat.set_shader_parameter("center", screen_pos * scale)
	_mat.set_shader_parameter("radius", radius * scale.y)
	_mat.set_shader_parameter("strength", strength)
