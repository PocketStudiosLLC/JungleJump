extends Node
## AdService interface (spec §11.1). This stub shows a fake 2 s ad and always
## grants the reward. Swap in a real implementation (e.g. AdMob) later without
## touching game code.

const FAKE_AD_SECONDS := 2.0


func is_rewarded_available() -> bool:
	return true


func show_rewarded(on_reward: Callable, _on_fail: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var label := Label.new()
	label.text = "Ad placeholder"
	label.add_theme_font_size_override("font_size", 48)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dim.add_child(label)
	await get_tree().create_timer(FAKE_AD_SECONDS, true).timeout
	layer.queue_free()
	on_reward.call()
