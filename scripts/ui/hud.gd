class_name Hud
extends CanvasLayer
## In-run HUD: height, Fly Coins, pause, banners, hints, danger vignette.

signal pause_pressed

var _height: Label
var _coins: HBoxContainer
var _banner: PanelContainer
var _banner_label: Label
var _hint: Label
var _vignette: TextureRect
var _danger := 0.0
var _t := 0.0
var _banner_tween: Tween
var _powers: HBoxContainer
var _power_nodes := {}


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var top := 24.0 + UIKit.safe_top(get_viewport())

	_vignette = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(UIKit.DANGER, 0.0))
	grad.set_color(1, Color(UIKit.DANGER, 0.75))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	_vignette.texture = gt
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.anchor_left = 0
	_vignette.anchor_right = 1
	_vignette.anchor_top = 1
	_vignette.anchor_bottom = 1
	_vignette.offset_top = -320
	_vignette.modulate.a = 0.0
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette)

	_height = UIKit.label("0 m", 64)
	_height.anchor_left = 0
	_height.anchor_right = 1
	_height.offset_top = top
	root.add_child(_height)

	_coins = UIKit.coin_row("0", 40)
	_coins.anchor_left = 1
	_coins.anchor_right = 1
	_coins.offset_left = -200
	_coins.offset_right = -24
	_coins.offset_top = top + 8
	_coins.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(_coins)

	var pause := UIKit.button("II", 36, Vector2(84, 84))
	pause.position = Vector2(24, top)
	pause.pressed.connect(func(): pause_pressed.emit())
	root.add_child(pause)

	_hint = UIKit.label("", 40, UIKit.RIM)
	_hint.anchor_left = 0
	_hint.anchor_right = 1
	_hint.anchor_top = 1
	_hint.anchor_bottom = 1
	_hint.offset_top = -260
	_hint.visible = false
	root.add_child(_hint)

	_powers = HBoxContainer.new()
	_powers.anchor_left = 0
	_powers.anchor_right = 1
	_powers.offset_top = top + 100
	_powers.alignment = BoxContainer.ALIGNMENT_CENTER
	_powers.add_theme_constant_override("separation", 24)
	_powers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_powers)

	_banner = UIKit.panel()
	_banner.anchor_left = 0
	_banner.anchor_right = 1
	_banner.offset_top = 300
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label = UIKit.label("", 64, UIKit.GOLD)
	_banner.add_child(_banner_label)
	root.add_child(_banner)


func _process(delta: float) -> void:
	_t += delta
	_vignette.modulate.a = _danger * (0.7 + 0.3 * sin(_t * 9.0))


func set_height(m: int) -> void:
	_height.text = "%d m" % m


func set_coins(n: int, pop: bool) -> void:
	(_coins.get_node("Amount") as Label).text = str(n)
	if not pop:
		return
	var fx_pop := Fx.spawn(self, "coin_pop", _coins.global_position + Vector2(30, 100), 0, false, 3.0)
	if fx_pop == null:
		var plus := UIKit.label("+1", 40, UIKit.GOLD)
		plus.position = _coins.global_position + Vector2(40, 60)
		add_child(plus)
		var tw := create_tween()
		tw.tween_property(plus, "position:y", plus.position.y + 50, 0.7)
		tw.parallel().tween_property(plus, "modulate:a", 0.0, 0.7)
		tw.tween_callback(plus.queue_free)
	var c := create_tween()
	_coins.pivot_offset = _coins.size * 0.5
	c.tween_property(_coins, "scale", Vector2(1.3, 1.3), 0.08)
	c.tween_property(_coins, "scale", Vector2.ONE, 0.15)


func show_banner(text: String) -> void:
	_banner_label.text = text
	_banner.visible = true
	var w := get_viewport().get_visible_rect().size.x
	if _banner_tween:
		_banner_tween.kill()
	_banner.position.x = w
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(1.2)
	_banner_tween.tween_property(_banner, "position:x", -w, 0.3).set_ease(Tween.EASE_IN)
	_banner_tween.tween_callback(func(): _banner.visible = false)


func set_danger(a: float) -> void:
	_danger = a


func show_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = true


func hide_hint() -> void:
	_hint.visible = false


## Burst of confetti leaves across the top of the screen (milestones).
func confetti() -> void:
	var w := get_viewport().get_visible_rect().size.x
	for i in 7:
		var f := Fx.spawn(self, "confetti_leaves", Vector2(randf_range(60, w - 60), randf_range(260, 460)), 0, randf() < 0.5, 4.0)
		if f == null:
			return
		var tw := f.create_tween()
		tw.tween_property(f, "position:y", f.position.y + randf_range(200, 380), 1.6).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(f, "modulate:a", 0.0, 1.6)
		tw.tween_callback(f.queue_free)


## Active power-up indicator. fraction: -1 = no timer, 0 = remove, (0..1] = time left.
func set_power(ptype: String, fraction: float) -> void:
	if fraction == 0.0:
		if _power_nodes.has(ptype):
			_power_nodes[ptype].queue_free()
			_power_nodes.erase(ptype)
		return
	if not _power_nodes.has(ptype):
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture = Art.tex(PowerUp.SPRITES[ptype])
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.add_child(icon)
		var bar := ProgressBar.new()
		bar.name = "Bar"
		bar.custom_minimum_size = Vector2(72, 8)
		bar.show_percentage = false
		bar.max_value = 1.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = PowerUp.COLORS[ptype]
		bar.add_theme_stylebox_override("fill", fill)
		var bgsb := StyleBoxFlat.new()
		bgsb.bg_color = Color(0, 0, 0, 0.5)
		bar.add_theme_stylebox_override("background", bgsb)
		box.add_child(bar)
		_powers.add_child(box)
		_power_nodes[ptype] = box
	var b: ProgressBar = _power_nodes[ptype].get_node("Bar")
	b.visible = fraction > 0.0
	b.value = fraction
