class_name Overlays
extends CanvasLayer
## Pause menu, revive prompt, and game-over screen. Runs while the tree is paused.

signal resume_requested
signal restart_requested
signal home_requested
signal revive_accepted
signal revive_declined

const REVIVE_SECONDS := 5.0

var _current: Control
var _ring: CountdownRing
var _revive_left := 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func close() -> void:
	if _current:
		_current.queue_free()
		_current = null
	_ring = null


func show_pause() -> void:
	close()
	var m := UIKit.modal(self)
	_current = m[0]
	var v: VBoxContainer = m[1]
	v.add_child(UIKit.label("Paused", 64))
	_add_button(v, "Resume", resume_requested)
	_add_button(v, "Restart", restart_requested)
	var settings := UIKit.button("Settings")
	settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings.pressed.connect(func(): SettingsPanel.open(self))
	v.add_child(settings)
	_add_button(v, "Home", home_requested)


func show_revive() -> void:
	close()
	var m := UIKit.modal(self)
	_current = m[0]
	var v: VBoxContainer = m[1]
	v.add_child(UIKit.label("Revive?", 64))
	v.add_child(UIKit.label("Watch an ad to keep climbing", 32, UIKit.MUTED))
	_ring = CountdownRing.new()
	_ring.custom_minimum_size = Vector2(160, 160)
	_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_ring)
	_revive_left = REVIVE_SECONDS
	_add_button(v, "Revive", revive_accepted)
	var no := UIKit.button("No thanks", 32, Vector2(380, 80))
	no.pressed.connect(func(): revive_declined.emit())
	v.add_child(no)


func show_game_over(height_m: int, best_m: int, coins: int, new_best: bool, cause := "") -> void:
	close()
	var m := UIKit.modal(self)
	_current = m[0]
	var v: VBoxContainer = m[1]
	v.add_child(UIKit.label("Fell!", 72, UIKit.RIM))
	v.add_child(UIKit.label("%d m" % height_m, 96))
	if new_best:
		v.add_child(UIKit.label("NEW BEST!", 44, UIKit.GOLD))
	else:
		v.add_child(UIKit.label("Best  %d m" % best_m, 36, UIKit.MUTED))
	if cause != "":
		v.add_child(UIKit.label(cause_text(cause), 28, UIKit.MUTED))
	v.add_child(UIKit.coin_row("+%d" % coins, 44))
	_add_button(v, "Retry", restart_requested)
	_add_button(v, "Home", home_requested)


func _add_button(v: VBoxContainer, text: String, sig: Signal) -> void:
	var b := UIKit.button(text)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		Audio.sfx("click")
		sig.emit())
	v.add_child(b)


func _process(delta: float) -> void:
	if _ring == null:
		return
	_revive_left -= delta
	_ring.progress = maxf(_revive_left / REVIVE_SECONDS, 0.0)
	if _revive_left <= 0.0:
		_ring = null
		revive_declined.emit()


static func cause_text(cause: String) -> String:
	match cause:
		"slipped": return "Lost your grip"
		"dropped": return "Hung on too long"
		"fell behind": return "The jungle outpaced you"
		"": return ""
	return "Knocked off by the %s" % cause
