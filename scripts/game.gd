extends Node2D
## One run: camera, scrolling, spawning, biomes (spec §16), bosses, power-ups,
## scoring, fall/revive/game over.

enum Phase { PLAYING, REVIVE, OVER }

const MENU_SCENE := "res://scenes/main_menu.tscn"

var phase := Phase.PLAYING
var rng := RandomNumberGenerator.new()
var objects: Array[JJObject] = []

var camera: Camera2D
var cam_y := 0.0
var start_y := 0.0
var scroll_started := false
var scroll_timer := 0.0
var scroll_factor := 1.0
var shake := 0.0

var max_height_m := 0.0
var run_coins := 0
var bonus_coins := 0
var run_time := 0.0
var next_milestone_m := 250
var passed_best := false
var revive_used := false
var hint_stage := 0  # 0 = leap hint, 1 = waiting for first hang, 2 = aim hint, 3 = done

# Biomes / power-ups / boss
var biomes: Biomes
var zone_index := 0          # biome segment (500 m each)
var biome_id := "jungle"
var grip_mult := 1.0
var hazard_scale := 1.0
var slowmo_left := 0.0
var lantern_left := 0.0
var next_boss_seg := 0
var monkey_count := 0        # bosses met this run (they get faster)
var monkey: JJObject = null  # the current boss (Rival Monkey or BiomeBoss)
var gust := Vector2.ZERO     # sideways push on mid-air jumps (sandstorm, Moon Moth)
var _gust_left := 0.0
var _storm_timer := 12.0
var _danger_on := false

var world: Node2D
var player: Spider
var walls: Walls
var backdrop: Backdrop
var generator: LevelGenerator
var hud: Hud
var overlays: Overlays
var darkness: Darkness
var _bg_grad: Gradient
var _modulate: CanvasModulate
var _rain: CPUParticles2D
var _stars: CPUParticles2D
var _moon: Sprite2D
var _ambient: CPUParticles2D
var _ambient_id := ""
var _streaks: CPUParticles2D
var _flash: ColorRect
var _haze: ColorRect
var pause_on_focus_loss := true  # tools turn this off


func _ready() -> void:
	rng.randomize()
	print("SpiderJump run seed: ", rng.seed)
	biomes = Biomes.new(rng)
	_build_background()

	camera = Camera2D.new()
	camera.zoom = Vector2(Tuning.ZOOM, Tuning.ZOOM)
	add_child(camera)
	camera.make_current()
	_build_particles()

	_modulate = CanvasModulate.new()
	add_child(_modulate)
	backdrop = Backdrop.new()
	add_child(backdrop)
	walls = Walls.new(biomes, start_y)
	add_child(walls)
	add_child(Decor.new(Decor.Type.GROUND))
	if GameState.best_height_m > 0:
		var best := Decor.new(Decor.Type.BEST_LINE)
		best.position.y = start_y - GameState.best_height_m * Tuning.PX_PER_M
		add_child(best)

	world = Node2D.new()
	world.z_index = 6
	add_child(world)

	player = Spider.new()
	player.game = self
	add_child(player)
	player.place_on_wall(-1, start_y)
	player.leaped.connect(_on_leaped)
	player.landed.connect(func(): GameState.haptic(10))
	player.bounced.connect(func(): GameState.haptic(25))
	player.hit_taken.connect(_on_hit)
	player.hang_started.connect(_on_hang_started)
	player.taxi_finished.connect(func(): hud.set_power("taxi", 0.0))

	cam_y = start_y - view_size().y * Tuning.PLAYER_SCREEN_OFFSET
	camera.position = Vector2(Tuning.WORLD_W * 0.5, cam_y)
	generator = LevelGenerator.new(self, rng, start_y)
	generator.ensure_ahead(cam_top())
	walls.follow(cam_top(), view_size().y)

	hud = Hud.new()
	add_child(hud)
	hud.pause_pressed.connect(_pause)
	hud.show_hint("Tap to leap")

	darkness = Darkness.new()
	add_child(darkness)

	overlays = Overlays.new()
	add_child(overlays)
	overlays.resume_requested.connect(_resume)
	overlays.restart_requested.connect(_restart)
	overlays.home_requested.connect(_home)
	overlays.revive_accepted.connect(_on_revive_accepted)
	overlays.revive_declined.connect(_game_over)

	_apply_zone(0.0, true)
	Audio.play_music()
	Audio.set_intensity(0.0)


# ---------------------------------------------------------------- queries

func view_size() -> Vector2:
	return get_viewport_rect().size / Tuning.ZOOM


func cam_top() -> float:
	return cam_y - view_size().y * 0.5


func cam_bottom() -> float:
	return cam_y + view_size().y * 0.5


func height_at(y: float) -> float:
	return (start_y - y) / Tuning.PX_PER_M


func add_object(o: JJObject) -> void:
	o.game = self
	world.add_child(o)
	objects.append(o)
	o.tree_exiting.connect(func(): objects.erase(o))


func wall_effect_at(r: Rect2, wall_side: int, kind: JJObject.Kind) -> bool:
	for o: JJObject in objects:
		if is_instance_valid(o) and o.kind == kind and o.side == wall_side and o.overlaps(r):
			return true
	return false


func crumble_at(r: Rect2, wall_side: int) -> CrumbleBark:
	for o: JJObject in objects:
		if is_instance_valid(o) and o.kind == JJObject.Kind.CRUMBLE and o.side == wall_side and o.overlaps(r):
			return o as CrumbleBark
	return null


## The slick patch (moss, slime, honey...) the spider is on, if any.
func wall_patch_at(r: Rect2, wall_side: int) -> WallPatch:
	for o: JJObject in objects:
		if is_instance_valid(o) and o.kind == JJObject.Kind.MOSS and o.side == wall_side and o.overlaps(r):
			return o as WallPatch
	return null


## Extra acceleration on a mid-air spider: wind columns lift, gusts push sideways.
func air_force(p: Vector2, v: Vector2) -> Vector2:
	var f := gust
	for o: JJObject in objects:
		if is_instance_valid(o) and o.kind == JJObject.Kind.WIND and (o as WindColumn).contains(p):
			f += (o as WindColumn).lift(v)
	return f


func start_gust(dir: float, seconds: float, push: float) -> void:
	gust = Vector2(dir * push, 0)
	_gust_left = seconds
	_streaks.emitting = true
	_streaks.direction = Vector2(dir, 0.05)
	_streaks.position.x = -dir * 140.0


func flash(alpha: float) -> void:
	_flash.color.a = alpha
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35)


func wall_blocked(r: Rect2, wall_side: int) -> bool:
	for o: JJObject in objects:
		if is_instance_valid(o) and o.kind == JJObject.Kind.CRUMBLE and o.side == wall_side and (o as CrumbleBark).blocks(r):
			return true
	return false


# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	run_time += delta
	var vs := view_size()

	if player.started and not scroll_started:
		scroll_timer += delta
		scroll_started = scroll_timer >= Tuning.SCROLL_START_DELAY
	if player.aiming:
		scroll_factor = 0.0
	else:
		scroll_factor = move_toward(scroll_factor, 1.0, delta / Tuning.SCROLL_RESUME_EASE)
	if scroll_started:
		cam_y -= Tuning.scroll_speed(max_height_m) * scroll_factor * delta
	cam_y = minf(cam_y, player.position.y - vs.y * Tuning.PLAYER_SCREEN_OFFSET)

	shake = maxf(shake - delta * 20.0, 0.0)
	var offset := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	camera.position = Vector2(Tuning.WORLD_W * 0.5, cam_y) + offset

	var h := height_at(player.position.y)
	if h > max_height_m:
		max_height_m = h
		_on_new_height()

	_update_powerups(delta)
	_update_weather(delta)
	_apply_zone(max_height_m)

	var dist := cam_bottom() - player.position.y
	var danger := clampf(1.0 - dist / (vs.y * 0.3), 0.0, 1.0)
	hud.set_danger(danger)
	var want_beat := danger > 0.35
	if want_beat != _danger_on:
		_danger_on = want_beat
		Audio.loop("heartbeat", want_beat, -2.0)

	walls.follow(cam_top(), vs.y)
	generator.ensure_ahead(cam_top())
	_cleanup()
	_maybe_spawn_monkey()

	var screen_pos := (player.position - camera.get_screen_center_position()) * Tuning.ZOOM + get_viewport_rect().size * 0.5
	var radius := 260.0 if lantern_left <= 0.0 else 520.0
	darkness.update(screen_pos, _current_pal.get("dark", 0.0), radius)

	if player.position.y - Tuning.SPIDER_HALF.y > cam_bottom():
		_on_fell()


func _on_new_height() -> void:
	hud.set_height(int(max_height_m))
	var coins := int(max_height_m / Tuning.COIN_EVERY_M) + bonus_coins
	if coins > run_coins:
		run_coins = coins
		hud.set_coins(run_coins, true)
		Audio.sfx("coin")
	while max_height_m >= next_milestone_m:
		hud.show_banner("%d m!" % next_milestone_m)
		hud.confetti()
		Audio.sfx("milestone")
		GameState.haptic(30)
		next_milestone_m = Tuning.next_milestone(next_milestone_m)
	if not passed_best and GameState.best_height_m > 0 and max_height_m > GameState.best_height_m:
		passed_best = true
		hud.show_banner("NEW BEST!")
		hud.confetti()
		Audio.sfx("fanfare")
	Audio.set_intensity(clampf((max_height_m - 150.0) / 600.0, 0.0, 1.0))


func _cleanup() -> void:
	var limit := cam_bottom() + 140.0
	for o: JJObject in objects.duplicate():
		if not is_instance_valid(o):
			continue
		if o.kind in [JJObject.Kind.DROP, JJObject.Kind.MONKEY, JJObject.Kind.HORNBILL, JJObject.Kind.BOSS, JJObject.Kind.LIGHTNING]:
			continue
		if o.global_position.y > limit:
			o.queue_free()


# ---------------------------------------------------------------- biomes

var _current_pal: Dictionary = {}


## Name kept from the zone system: applies the biome palette, backdrop and ambience
## for a height, and announces a new biome.
func _apply_zone(h: float, force := false) -> void:
	var idx := biomes.segment(h)
	if idx != zone_index or force:
		biome_id = biomes.id_for_segment(idx)
		if not force:
			hud.show_banner(Biomes.display_name(biome_id))
			Audio.sfx("fanfare", -6.0)
		zone_index = idx
		_storm_timer = 12.0
	var pal := biomes.palette_at(h)
	_current_pal = pal
	_bg_grad.set_color(0, pal.bg_top)
	_bg_grad.set_color(1, pal.bg_bot)
	_modulate.color = pal.tint
	backdrop.apply(pal)
	backdrop.set_biomes(biomes.backdrop_at(h))
	grip_mult = lerpf(1.0, Tuning.STORM_GRIP_MULT, pal.rain)
	_rain.emitting = pal.rain > 0.3
	_stars.modulate.a = pal.stars
	_stars.emitting = pal.stars > 0.05
	_moon.modulate.a = pal.stars
	_moon.visible = pal.stars > 0.02
	_set_ambient(biome_id)


func _set_ambient(id: String) -> void:
	if id == _ambient_id:
		return
	_ambient_id = id
	var t := Biomes.tex(id, "fx_ambient")
	if t == null:
		return
	_ambient.texture = t
	var mat := _ambient.material as CanvasItemMaterial
	mat.particles_anim_h_frames = maxi(1, int(t.get_width() / maxf(t.get_height(), 1.0)))
	_streaks.texture = t
	(_streaks.material as CanvasItemMaterial).particles_anim_h_frames = mat.particles_anim_h_frames


## Desert sandstorm waves: every so often wind pushes mid-air jumps and sand haze
## rolls in (spec §16.4 #6). Gusts from bosses use the same push.
func _update_weather(delta: float) -> void:
	if _gust_left > 0.0:
		_gust_left -= delta
		if _gust_left <= 0.0:
			gust = Vector2.ZERO
			_streaks.emitting = false
	var storm: Dictionary = Biomes.STORMS.get(biome_id, {})
	var haze_target := 0.0
	if not storm.is_empty() and scroll_started:
		_storm_timer -= delta
		if _storm_timer <= 0.0:
			_storm_timer = float(storm.every)
			start_gust(-1.0 if rng.randf() < 0.5 else 1.0, float(storm.length), float(storm.push))
			hud.show_banner("Sandstorm!")
			Audio.sfx("buzz", -8.0)
		if _gust_left > 0.0:
			haze_target = 0.22
	_haze.color.a = move_toward(_haze.color.a, haze_target, delta * 0.3)


# ---------------------------------------------------------------- power-ups / boss

func collect_powerup(p: PowerUp) -> void:
	if not p.active:
		return
	p.collect()
	Audio.sfx("powerup")
	GameState.haptic(20)
	GameState.stat_add("powerups", 1)
	match p.ptype:
		"helmet":
			player.set_helmet(true)
			hud.set_power("helmet", -1.0)
		"taxi":
			player.start_taxi(Tuning.TAXI_M * Tuning.PX_PER_M, p.biome)
			hud.set_power("taxi", -1.0)
		"slowmo":
			slowmo_left = Tuning.SLOWMO_TIME
			Audio.sfx("slowmo")
		"lantern":
			lantern_left = Tuning.LANTERN_TIME
		"prism":
			bonus_coins += PowerUp.PRISM_COINS
			_on_new_height()
			hud.set_coins(run_coins, true)


func _update_powerups(delta: float) -> void:
	if slowmo_left > 0.0:
		slowmo_left = maxf(slowmo_left - delta, 0.0)
		hud.set_power("slowmo", slowmo_left / Tuning.SLOWMO_TIME)
	hazard_scale = move_toward(hazard_scale, Tuning.SLOWMO_SCALE if slowmo_left > 0.0 else 1.0, delta * 3.0)
	if lantern_left > 0.0:
		lantern_left = maxf(lantern_left - delta, 0.0)
		hud.set_power("lantern", lantern_left / Tuning.LANTERN_TIME)
	if not player.has_helmet:
		hud.set_power("helmet", 0.0)


## One boss per biome, BOSS_AT_M into it (spec §16.6). The jungle keeps the Rival
## Monkey; later laps bring bosses back faster (monkey_count).
func _maybe_spawn_monkey() -> void:
	if monkey != null:
		return
	var seg := biomes.segment(max_height_m)
	if seg < next_boss_seg or max_height_m - seg * Biomes.LEN_M < Biomes.BOSS_AT_M:
		return
	next_boss_seg = seg + 1
	var id := biomes.id_for_segment(seg)
	var title: String
	if id == "jungle":
		var m := RivalMonkey.new(monkey_count)
		m.finished.connect(_on_boss_finished.bind("Monkey fled!"))
		monkey = m
		title = "RIVAL MONKEY!"
	else:
		var bb := BiomeBoss.new(id, monkey_count)
		bb.finished.connect(_on_boss_finished.bind("%s fled!" % Biomes.cause_name(id, "boss")))
		monkey = bb
		title = Biomes.cause_name(id, "boss").to_upper() + "!"
	monkey.biome = id
	monkey.role = "boss"
	add_object(monkey)
	monkey_count += 1
	hud.show_banner(title)


func _on_boss_finished(msg: String) -> void:
	monkey = null
	hud.show_banner(msg)


# ---------------------------------------------------------------- events

func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.PLAYING or get_tree().paused:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			player.on_press(event.position)
		else:
			player.on_release(event.position)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		player.on_drag(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			player.on_press(Vector2.ZERO)
			if player.state == Spider.State.HANG:
				player.on_release(Vector2.ZERO)
		elif event.keycode == KEY_ESCAPE:
			_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not pause_on_focus_loss:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if phase == Phase.PLAYING and not get_tree().paused:
			_pause()


func _on_leaped() -> void:
	if hint_stage == 0:
		hint_stage = 1
		hud.hide_hint()
	elif hint_stage == 2:
		hint_stage = 3
		hud.hide_hint()


func _on_hang_started() -> void:
	if hint_stage <= 1:
		hint_stage = 2
		hud.show_hint("Hold, pull back, release")


func _on_hit() -> void:
	shake = 4.0
	GameState.haptic(60)


func death_cause() -> String:
	if player.last_hit_kind >= 0 and player.clock - player.last_hit_time < 4.0:
		if player.last_hit_name != "":
			return player.last_hit_name
		return JJObject.KIND_NAMES[player.last_hit_kind]
	if player.state == Spider.State.CLING:
		return "slipped"
	if player.state == Spider.State.AIR and player.velocity.x == 0.0:
		return "dropped"
	return "fell behind"


func _on_fell() -> void:
	Audio.stop_loops()
	_danger_on = false
	if not revive_used and AdService.is_rewarded_available():
		phase = Phase.REVIVE
		get_tree().paused = true
		overlays.show_revive()
	else:
		_game_over()


func _on_revive_accepted() -> void:
	overlays.close()
	AdService.show_rewarded(_revive, _game_over)


func _revive() -> void:
	revive_used = true
	var vs := view_size()
	var top := cam_top()
	for o: JJObject in objects.duplicate():
		if is_instance_valid(o) and o.is_hazard and o.kind != JJObject.Kind.MONKEY and o != monkey and o.global_position.y > top - vs.y * 0.2:
			o.queue_free()
	var wall_side := -1 if player.position.x < Tuning.WORLD_W * 0.5 else 1
	player.place_on_wall(wall_side, cam_y + vs.y * 0.17)
	player.grant_invuln(Tuning.REVIVE_INVULN)
	scroll_factor = 0.0
	phase = Phase.PLAYING
	get_tree().paused = false
	Audio.sfx("revive")
	GameState.stat_add("revives", 1)


func _game_over() -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	get_tree().paused = true
	Audio.stop_loops()
	Audio.sfx("gameover")
	var height := int(max_height_m)
	var cause := death_cause()
	var new_best := GameState.record_run(height, run_coins, cause, run_time)
	overlays.show_game_over(height, GameState.best_height_m, run_coins, new_best, cause)


func _pause() -> void:
	if phase != Phase.PLAYING:
		return
	get_tree().paused = true
	overlays.show_pause()


func _resume() -> void:
	overlays.close()
	get_tree().paused = false


func _restart() -> void:
	Audio.stop_loops()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _home() -> void:
	Audio.stop_loops()
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _exit_tree() -> void:
	Audio.stop_loops()


# ---------------------------------------------------------------- dressing

func _build_background() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var bg := TextureRect.new()
	_bg_grad = Gradient.new()
	_bg_grad.set_color(0, Color("070a18"))
	_bg_grad.set_color(1, Color("0f2329"))
	var gt := GradientTexture2D.new()
	gt.gradient = _bg_grad
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)


func _build_particles() -> void:
	var ff := CPUParticles2D.new()
	ff.texture = Art.tex("firefly")
	ff.local_coords = false
	ff.amount = 14
	ff.lifetime = 5.0
	ff.preprocess = 5.0
	ff.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ff.emission_rect_extents = Vector2(110, 240)
	ff.gravity = Vector2(0, -3)
	ff.direction = Vector2(0, -1)
	ff.spread = 180.0
	ff.initial_velocity_min = 2.0
	ff.initial_velocity_max = 8.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	ff.color_ramp = ramp
	ff.z_index = 1
	var mat := CanvasItemMaterial.new()
	mat.particles_animation = true
	mat.particles_anim_loop = true
	ff.material = mat
	ff.anim_speed_min = 4.0
	ff.anim_speed_max = 6.0
	camera.add_child(ff)
	_ambient = ff

	_streaks = CPUParticles2D.new()
	_streaks.emitting = false
	_streaks.local_coords = false
	_streaks.amount = 60
	_streaks.lifetime = 0.9
	_streaks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_streaks.emission_rect_extents = Vector2(10, 260)
	_streaks.spread = 4.0
	_streaks.gravity = Vector2.ZERO
	_streaks.initial_velocity_min = 260.0
	_streaks.initial_velocity_max = 380.0
	_streaks.z_index = 36
	var smat := CanvasItemMaterial.new()
	smat.particles_animation = true
	smat.particles_anim_loop = true
	_streaks.material = smat
	_streaks.anim_speed_min = 3.0
	_streaks.anim_speed_max = 3.0
	camera.add_child(_streaks)

	var fl := CanvasLayer.new()
	fl.layer = 6
	add_child(fl)
	_haze = ColorRect.new()
	_haze.color = Color(0.85, 0.62, 0.35, 0.0)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.add_child(_haze)
	_flash = ColorRect.new()
	_flash.color = Color(0.92, 0.95, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.add_child(_flash)

	_rain = CPUParticles2D.new()
	_rain.emitting = false
	_rain.local_coords = false
	_rain.amount = 90
	_rain.lifetime = 0.6
	_rain.position = Vector2(0, -260)
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(140, 10)
	_rain.direction = Vector2(-0.15, 1)
	_rain.spread = 2.0
	_rain.gravity = Vector2.ZERO
	_rain.initial_velocity_min = 700.0
	_rain.initial_velocity_max = 820.0
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 1.0
	_rain.color = Color(0.7, 0.8, 1.0, 0.45)
	_rain.z_index = 35
	var drop := Image.create(1, 6, false, Image.FORMAT_RGBA8)
	drop.fill(Color.WHITE)
	_rain.texture = ImageTexture.create_from_image(drop)
	camera.add_child(_rain)

	_stars = CPUParticles2D.new()
	_stars.emitting = false
	_stars.amount = 40
	_stars.lifetime = 6.0
	_stars.preprocess = 6.0
	_stars.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_stars.emission_rect_extents = Vector2(130, 240)
	_stars.gravity = Vector2.ZERO
	_stars.initial_velocity_max = 0.0
	_stars.scale_amount_min = 0.6
	_stars.scale_amount_max = 1.4
	var sramp := Gradient.new()
	sramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	sramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	_stars.color_ramp = sramp
	_stars.z_index = -40
	camera.add_child(_stars)
	_moon = Art.sprite("moon")
	_moon.position = Vector2(48, -150)
	_moon.z_index = -39
	_moon.visible = false
	_moon.add_child(Glow.make(Color("d8def2"), 0.5, 2.5))
	camera.add_child(_moon)
