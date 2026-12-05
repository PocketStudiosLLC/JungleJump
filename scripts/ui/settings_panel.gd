class_name SettingsPanel
extends RefCounted
## Settings modal (spec §9): music, SFX, haptics, privacy, reset progress.


static func open(parent: Node, on_close: Callable = Callable()) -> Control:
	var m := UIKit.modal(parent, 0.75)
	var root: Control = m[0]
	var v: VBoxContainer = m[1]
	v.add_child(UIKit.label("Settings", 64))
	for key in ["music", "sfx", "haptics"]:
		var label: String = {"music": "Music", "sfx": "Sound FX", "haptics": "Vibration"}[key]
		var b := UIKit.button("", 40)
		var refresh := func(): b.text = "%s:  %s" % [label, "On" if GameState.settings.get(key, true) else "Off"]
		refresh.call()
		b.pressed.connect(func():
			GameState.settings[key] = not GameState.settings.get(key, true)
			GameState.save_game()
			Audio.apply_settings()
			Audio.sfx("click")
			refresh.call())
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
	var priv := UIKit.label("Progress is stored only on this device. Optional reward ads are served by Google AdMob.", 26, UIKit.MUTED)
	priv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	priv.custom_minimum_size = Vector2(460, 0)
	v.add_child(priv)
	if AdService.privacy_options_required():
		var po := UIKit.button("Ad privacy options", 32, Vector2(380, 80))
		po.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		po.pressed.connect(func():
			Audio.sfx("click")
			AdService.show_privacy_options())
		v.add_child(po)
	var reset := UIKit.button("Reset progress", 32, Vector2(380, 80))
	reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var armed := [false]
	reset.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			reset.text = "Tap again to confirm"
			reset.add_theme_color_override("font_color", UIKit.DANGER)
		else:
			GameState.reset_progress()
			reset.text = "Progress reset"
			reset.disabled = true)
	v.add_child(reset)
	var close := UIKit.button("Close", 40)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		Audio.sfx("click")
		root.queue_free()
		if on_close.is_valid():
			on_close.call())
	v.add_child(close)
	return root
