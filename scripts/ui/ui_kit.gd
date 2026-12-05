class_name UIKit
extends RefCounted
## Shared look for menus and overlays (moonlit velvet palette).

const BG := Color("070a18")
const PANEL := Color("121626")
const RIM := Color("8ff4ff")
const TEXT := Color("f4f6ff")
const MUTED := Color("9aa3c7")
const GOLD := Color("f2c14e")
const DANGER := Color("ff4d6d")


static func label(text: String, size := 40, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("07070c"))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _box(fill: Color, border: Color, width := 4, radius := 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(16)
	return sb


static func button(text: String, size := 44, min_size := Vector2(380, 104)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", RIM)
	b.add_theme_stylebox_override("normal", _box(Color("18213a"), RIM))
	b.add_theme_stylebox_override("hover", _box(Color("223056"), RIM))
	b.add_theme_stylebox_override("pressed", _box(Color("0e1426"), RIM))
	b.add_theme_stylebox_override("disabled", _box(Color("15192a"), MUTED))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	return b


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(PANEL, 0.96), RIM, 4, 24))
	return p


static func vbox(sep := 20) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", sep)
	return v


## Full-screen dimmed overlay with a centred panel. Returns [root, content_vbox].
static func modal(parent: Node, dim_alpha := 0.6) -> Array:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, dim_alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := panel()
	p.custom_minimum_size = Vector2(520, 0)
	center.add_child(p)
	var v := vbox(24)
	p.add_child(v)
	return [root, v]


static func coin_row(text: String, size := 40) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = Art.tex("fly_coin")
	icon.custom_minimum_size = Vector2(size, size) * 1.2
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.add_child(icon)
	var l := label(text, size, GOLD)
	l.name = "Amount"
	h.add_child(l)
	return h


## Top inset (in viewport px) for notches / punch-holes.
static func safe_top(viewport: Viewport) -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	return safe.position.y * viewport.get_visible_rect().size.y / float(win.y)
