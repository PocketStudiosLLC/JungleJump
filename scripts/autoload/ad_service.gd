extends Node
## AdService (spec §11.1). On Android with the Poing AdMob plugin it runs the
## UMP consent flow, initializes Mobile Ads and keeps one rewarded ad preloaded.
## Everywhere else (desktop, tests) it shows a fake 2 s ad and grants the reward.
##
## Ad unit IDs below are Google's public TEST IDs. Before release, replace
## REWARDED_UNIT_ID and project setting admob/general/android/app_id with the
## real values from the AdMob console.

const REWARDED_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"  # TEST
const FAKE_AD_SECONDS := 2.0
const RETRY_SECONDS := 20.0

var native := false
var _ready_to_load := false
var _ad: RewardedAd
var _loading := false
var _loader: RewardedAdLoader


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	native = OS.get_name() == "Android" and Engine.has_singleton("PoingGodotAdMob")
	if native:
		_request_consent()


# ---------------------------------------------------------------- public API

func is_rewarded_available() -> bool:
	if not native:
		return true
	if _ad == null:
		_load()
	return _ad != null


func show_rewarded(on_reward: Callable, on_fail: Callable) -> void:
	if not native:
		_show_fake(on_reward)
		return
	if _ad == null:
		on_fail.call()
		_load()
		return
	var ad := _ad
	_ad = null
	var earned := [false]
	var cb := FullScreenContentCallback.new()
	cb.on_ad_dismissed_full_screen_content = func() -> void:
		ad.destroy()
		AudioServer.set_bus_mute(0, false)
		if earned[0]:
			on_reward.call()
		else:
			on_fail.call()
		_load()
	cb.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void:
		ad.destroy()
		AudioServer.set_bus_mute(0, false)
		on_fail.call()
		_load()
	ad.full_screen_content_callback = cb
	var listener := OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		earned[0] = true
	AudioServer.set_bus_mute(0, true)
	ad.show(listener)


func privacy_options_required() -> bool:
	if not native:
		return false
	return (
		UserMessagingPlatform.consent_information.get_privacy_options_requirement_status()
		== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
	)


func show_privacy_options() -> void:
	if native:
		UserMessagingPlatform.show_privacy_options_form()


# ---------------------------------------------------------------- native flow

func _request_consent() -> void:
	var params := ConsentRequestParameters.new()
	UserMessagingPlatform.consent_information.update(
		params,
		func() -> void:
			if UserMessagingPlatform.consent_information.get_is_consent_form_available():
				_load_consent_form()
			else:
				_init_ads(),
		func(_e: FormError) -> void:
			_init_ads()
	)


func _load_consent_form() -> void:
	UserMessagingPlatform.load_consent_form(
		func(form: ConsentForm) -> void:
			var status := UserMessagingPlatform.consent_information.get_consent_status()
			if status == ConsentInformation.ConsentStatus.REQUIRED:
				form.show(func(_e: FormError) -> void: _init_ads())
			else:
				_init_ads(),
		func(_e: FormError) -> void:
			_init_ads()
	)


func _init_ads() -> void:
	if _ready_to_load:
		return
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_s: InitializationStatus) -> void:
		_ready_to_load = true
		print("AdService: Mobile Ads initialized")
		_load()
	MobileAds.initialize(listener)


func _load() -> void:
	if not native or not _ready_to_load or _loading or _ad != null:
		return
	_loading = true
	_loader = RewardedAdLoader.new()
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_loading = false
		_ad = ad
		print("AdService: rewarded ad loaded")
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_loading = false
		push_warning("AdService: rewarded load failed: %s" % e.message)
		get_tree().create_timer(RETRY_SECONDS, true).timeout.connect(_load)
	_loader.load(REWARDED_UNIT_ID, AdRequest.new(), cb)


# ---------------------------------------------------------------- desktop stub

func _show_fake(on_reward: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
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
