extends Control
## Main menu: Play, with Shop directly below (spec §9). Best height and Fly Coins.

const GAME_SCENE := "res://scenes/game.tscn"

var _coins_row: HBoxContainer
var _shop_root: Control
var _best_label: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UIKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(MenuScenery.new())
	var shade := ColorRect.new()
	shade.color = Color(UIKit.BG, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UIKit.vbox(28)
	center.add_child(v)

	v.add_child(UIKit.label("SPIDER\nJUMP", 110, UIKit.RIM))

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(288, 288)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(holder)
	var spider := AnimatedSprite2D.new()
	spider.sprite_frames = Art.spider_frames()
	spider.scale = Vector2(6, 6)
	spider.position = Vector2(144, 144)
	spider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(spider)
	spider.play("idle")
	spider.animation_finished.connect(func(): spider.play("idle"))
	var blink := Timer.new()
	blink.wait_time = 3.0
	blink.autostart = true
	blink.timeout.connect(func():
		if spider.sprite_frames.has_animation("blink"):
			spider.play("blink")
		blink.wait_time = randf_range(2.0, 5.0))
	add_child(blink)
	var tw := create_tween().set_loops()
	tw.tween_property(spider, "position:y", 134.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(spider, "position:y", 154.0, 0.8).set_trans(Tween.TRANS_SINE)

	_best_label = UIKit.label("Best  %d m" % GameState.best_height_m, 40, UIKit.MUTED)
	v.add_child(_best_label)
	_coins_row = UIKit.coin_row(str(GameState.fly_coins), 44)
	v.add_child(_coins_row)

	var play := UIKit.button("PLAY", 64, Vector2(440, 140))
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(func():
		Audio.sfx("click")
		get_tree().change_scene_to_file(GAME_SCENE))
	v.add_child(play)

	var shop := UIKit.button("Shop", 44, Vector2(440, 100))
	shop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	shop.pressed.connect(_open_shop)
	v.add_child(shop)

	var settings := UIKit.button("Settings", 36, Vector2(440, 84))
	settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings.pressed.connect(func():
		Audio.sfx("click")
		SettingsPanel.open(self, _refresh))
	v.add_child(settings)

	# Playtest: start in any biome, force day or night (spec §16).
	var test_row := HBoxContainer.new()
	test_row.alignment = BoxContainer.ALIGNMENT_CENTER
	test_row.add_theme_constant_override("separation", 16)
	var biome_btn := UIKit.button("", 28, Vector2(300, 72))
	var mode_btn := UIKit.button("", 28, Vector2(200, 72))
	var refresh := func():
		var id := Biomes.test_start if Biomes.test_start != "" else "jungle"
		biome_btn.text = "Start: " + Biomes.display_name(id)
		mode_btn.text = Biomes.test_mode.capitalize() if Biomes.test_mode != "" else "Day/Night: ?"
	refresh.call()
	biome_btn.pressed.connect(func():
		Audio.sfx("click")
		var i := maxi(Biomes.ORDER.find(Biomes.test_start), 0)
		Biomes.test_start = Biomes.ORDER[(i + 1) % Biomes.ORDER.size()]
		refresh.call())
	mode_btn.pressed.connect(func():
		Audio.sfx("click")
		Biomes.test_mode = {"": "day", "day": "night", "night": ""}[Biomes.test_mode]
		refresh.call())
	test_row.add_child(biome_btn)
	test_row.add_child(mode_btn)
	v.add_child(test_row)

	if int(GameState.stats.runs) > 0:
		var sm := GameState.run_summary()
		v.add_child(UIKit.label("%d runs  -  median %d m" % [int(GameState.stats.runs), sm.median_m], 26, UIKit.MUTED))
	Audio.play_music()
	Audio.set_intensity(0.0)


func _refresh() -> void:
	_refresh_coins()
	_best_label.text = "Best  %d m" % GameState.best_height_m


func _refresh_coins() -> void:
	(_coins_row.get_node("Amount") as Label).text = str(GameState.fly_coins)


func _open_shop() -> void:
	Audio.sfx("click")
	if _shop_root:
		_shop_root.queue_free()
	var m := UIKit.modal(self, 0.75)
	_shop_root = m[0]
	var v: VBoxContainer = m[1]
	v.add_child(UIKit.label("Shop", 64))
	v.add_child(UIKit.coin_row(str(GameState.fly_coins), 40))
	for it in GameState.SHOP_ITEMS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := TextureRect.new()
		icon.texture = Art.tex(it.icon)
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		row.add_child(UIKit.label(it.name, 40))
		var b: Button
		if not GameState.is_owned(it.id):
			b = UIKit.button("%d" % it.price, 36, Vector2(170, 84))
			b.icon = Art.tex("fly_coin_small")
			b.expand_icon = false
			b.disabled = GameState.fly_coins < it.price
			b.pressed.connect(func():
				GameState.buy(it.id)
				_refresh_coins()
				_open_shop())
		else:
			b = UIKit.button("Unequip" if GameState.is_equipped(it.id) else "Equip", 36, Vector2(200, 84))
			b.pressed.connect(func():
				GameState.toggle_equip(it.id)
				_open_shop())
		row.add_child(b)
		v.add_child(row)
	var close := UIKit.button("Close", 40)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		_shop_root.queue_free()
		_shop_root = null)
	v.add_child(close)
