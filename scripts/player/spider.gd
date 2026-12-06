class_name Spider
extends Node2D
## The hero. States: CLING (wall), AIR (committed arc), HANG (vine/branch, aim),
## STUN (knocked loose), TAXI (carried by the Toucan). See spec §3.1, §3.5, §4.3.

signal leaped
signal landed
signal bounced
signal hit_taken
signal hang_started
signal aiming_changed(is_aiming: bool)
signal taxi_finished

enum State { CLING, AIR, HANG, STUN, TAXI }

var leap_held := false  # finger still down since a wall leap

var game: Node
var state: State = State.CLING
var side := -1
var velocity := Vector2.ZERO
var started := false        # becomes true on the first tap; grip fatigue waits for it
var tumbling := false       # knocked loose and stun is over: tap to recover

var grip_timer := 0.0
var slip_speed := 0.0
var on_moss := false
var on_honey := false
var stun_timer := 0.0
var invuln_timer := 0.0
var has_helmet := false
var last_hit_kind := -1
var last_hit_time := -100.0
var last_hit_name := ""

var hang_obj: JJObject = null
var hang_d := 0.0
var hang_timer := 0.0
var ignore_obj: JJObject = null
var ignore_timer := 0.0

var aiming := false
var press_pos := Vector2.ZERO
var drag := Vector2.ZERO
var buffered_tap := -1.0
var clock := 0.0

var taxi_left := 0.0

var sprite: AnimatedSprite2D
var trail: CPUParticles2D
var preview: AimPreview
var _helmet: Sprite2D
var _toucan: AnimatedSprite2D
var _taxi_y := -24.0
var _sweat: Fx
var _scrape: Fx
var _stars: Fx
var _anim_lock := ""
var _straining := false


func _ready() -> void:
	z_index = 10
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = Art.spider_frames()
	sprite.animation_finished.connect(func(): _anim_lock = "")
	add_child(sprite)
	_play("cling")

	_helmet = Art.sprite("coconut_helmet")
	_helmet.position = Vector2(0, -15)
	_helmet.visible = false
	add_child(_helmet)

	_toucan = AnimatedSprite2D.new()
	_toucan.position = Vector2(0, -24)
	_toucan.visible = false
	_toucan.z_index = 1
	add_child(_toucan)

	_sweat = Fx.spawn(self, "sweat_drop", Vector2(8, -18), 2)
	_scrape = Fx.spawn(self, "grip_scrape", Vector2(-12, 10), 1)
	_stars = Fx.spawn(self, "stun_stars", Vector2(0, -18), 2)
	for f in [_sweat, _scrape, _stars]:
		if f:
			f.visible = false

	if GameState.is_equipped("leaf_trail"):
		trail = CPUParticles2D.new()
		trail.texture = Art.tex("leaf_trail")
		trail.local_coords = false
		trail.emitting = false
		trail.amount = 24
		trail.lifetime = 0.7
		trail.gravity = Vector2(0, 30)
		trail.initial_velocity_max = 10.0
		trail.angular_velocity_min = -180.0
		trail.angular_velocity_max = 180.0
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 1))
		ramp.set_color(1, Color(1, 1, 1, 0))
		trail.color_ramp = ramp
		trail.z_index = -1
		add_child(trail)

	# Cold moon rim light that follows the spider (spec §6.1).
	add_child(Glow.make(Color("8ff4ff"), 0.35, 1.2))

	preview = AimPreview.new()
	add_child(preview)


func rect() -> Rect2:
	return Rect2(position - Tuning.SPIDER_HALF, Tuning.SPIDER_HALF * 2.0)


## Slightly smaller box for hazards so near-misses read as fair.
func hurt_rect() -> Rect2:
	var half := Tuning.SPIDER_HALF - Vector2(Tuning.HURTBOX_SHRINK, Tuning.HURTBOX_SHRINK)
	return Rect2(position - half, half * 2.0)


func place_on_wall(wall_side: int, y: float) -> void:
	position = Vector2(Tuning.cling_x(wall_side), y)
	_land(wall_side, false)


func is_invulnerable() -> bool:
	return invuln_timer > 0.0 or state == State.TAXI


# ---------------------------------------------------------------- input

func on_press(pos: Vector2) -> void:
	match state:
		State.CLING:
			_leap()
		State.HANG:
			aiming = true
			press_pos = pos
			drag = Vector2.ZERO
			aiming_changed.emit(true)
		State.AIR:
			if tumbling:
				_recover()
			else:
				buffered_tap = clock


func on_drag(pos: Vector2) -> void:
	if state == State.HANG and aiming:
		drag = (press_pos - pos) / Tuning.ZOOM


func on_release(pos: Vector2) -> void:
	if state == State.AIR and leap_held and clock - leave_time < 0.5:
		# Quick tap = short hop: let go while still rising and the leap is cut.
		leap_held = false
		if velocity.y < 0.0:
			velocity.y *= Tuning.LEAP_CUT
		return
	if state != State.HANG or not aiming:
		return
	drag = (press_pos - pos) / Tuning.ZOOM
	_launch(_aim_velocity())


func _aim_velocity() -> Vector2:
	if drag.length() < Tuning.TAP_MAX_DRAG:
		var dir := 1.0 if position.x < Tuning.WORLD_W * 0.5 else -1.0
		return Vector2(dir * Tuning.DEFAULT_LAUNCH.x, Tuning.DEFAULT_LAUNCH.y)
	var power := clampf(drag.length() * Tuning.LAUNCH_K, Tuning.LAUNCH_MIN, Tuning.LAUNCH_MAX)
	return drag.normalized() * power


# ---------------------------------------------------------------- update

func _physics_process(delta: float) -> void:
	clock += delta
	ignore_timer = maxf(ignore_timer - delta, 0.0)
	if ignore_timer == 0.0:
		ignore_obj = null
	invuln_timer = maxf(invuln_timer - delta, 0.0)
	match state:
		State.CLING: _update_cling(delta)
		State.AIR: _update_air(delta)
		State.STUN: _update_stun(delta)
		State.HANG: _update_hang(delta)
		State.TAXI: _update_taxi(delta)
	_check_objects()
	_update_visuals(delta)


func grip_limit() -> float:
	var base := Tuning.MOSS_GRIP_TIME if on_moss else Tuning.GRIP_TIME
	return base * game.grip_mult


func is_struggling() -> bool:
	return state == State.CLING and started and grip_timer >= grip_limit() - Tuning.STRUGGLE_LEAD


func is_slipping() -> bool:
	return state == State.CLING and started and grip_timer >= grip_limit()


func _update_cling(delta: float) -> void:
	var r := rect()
	var patch: WallPatch = game.wall_patch_at(r, side)
	on_moss = patch != null and not patch.sticky
	on_honey = patch != null and patch.sticky
	var crumble: CrumbleBark = game.crumble_at(r, side)
	if crumble:
		crumble.step_on()
	if game.wall_blocked(r, side):
		_fall_off_wall()
		return
	if not started:
		return
	grip_timer += delta
	if grip_timer >= grip_limit():
		var accel := Tuning.MOSS_SLIP_ACCEL if on_moss else Tuning.SLIP_ACCEL
		slip_speed = minf(slip_speed + accel * delta, Tuning.SLIP_MAX)
		position.y += slip_speed * delta


func _update_air(delta: float) -> void:
	velocity += game.air_force(position, velocity) * delta
	velocity.y += Tuning.GRAVITY * delta
	position += velocity * delta
	for s in [-1, 1]:
		var cx := Tuning.cling_x(s)
		if (s < 0 and position.x <= cx) or (s > 0 and position.x >= cx):
			position.x = cx
			if game.wall_blocked(rect(), s):
				velocity.x = 0.0  # slide down past the missing bark
			else:
				_land(s)
			return


func _update_stun(delta: float) -> void:
	stun_timer -= delta
	velocity.y += Tuning.GRAVITY * delta
	position += velocity * delta
	var lx := Tuning.cling_x(-1)
	var rx := Tuning.cling_x(1)
	if position.x < lx or position.x > rx:
		position.x = clampf(position.x, lx, rx)
		velocity.x *= -0.3
	if stun_timer <= 0.0:
		state = State.AIR
		tumbling = true
		invuln_timer = Tuning.INVULN_TIME


func _update_hang(delta: float) -> void:
	if not is_instance_valid(hang_obj) or not hang_obj.active:
		_drop_from_hang()
		return
	hang_timer += delta
	var stress := 0.0
	if hang_timer > Tuning.HANG_FRAY_TIME:
		stress = clampf((hang_timer - Tuning.HANG_FRAY_TIME) / (Tuning.HANG_SNAP_TIME - Tuning.HANG_FRAY_TIME), 0.0, 1.0)
	hang_obj.set_stress(stress)
	if hang_timer >= Tuning.HANG_SNAP_TIME:
		Fx.spawn(game.world, "vine_snap", hang_obj.hang_point(hang_d) + Vector2(0, -10), 16)
		Audio.sfx("snap")
		hang_obj.snap()
		_drop_from_hang()
		return
	var pull := Vector2.ZERO
	if aiming and drag.length() > 0.5:
		pull = -drag.normalized() * minf(drag.length() * 0.25, 10.0)
	hang_obj.set_pull(pull)
	position = hang_obj.hang_point(hang_d) + pull
	if aiming:
		preview.show_arc(position, _aim_velocity())


func _update_taxi(delta: float) -> void:
	var step := Tuning.TAXI_SPEED * delta
	position.y -= step
	taxi_left -= step
	position.x = move_toward(position.x, Tuning.WORLD_W * 0.5, 80.0 * delta)
	_toucan.position.y = _taxi_y + sin(clock * 12.0) * 1.5
	if taxi_left <= 0.0:
		_toucan.visible = false
		state = State.AIR
		var dir := -1.0 if randf() < 0.5 else 1.0
		velocity = Vector2(dir * 260.0, -220.0)
		invuln_timer = 0.8
		taxi_finished.emit()


func _check_objects() -> void:
	if state == State.TAXI:
		return
	var r := rect()
	var hr := hurt_rect()
	for o: JJObject in game.objects:
		if not is_instance_valid(o) or not o.active:
			continue
		if o.is_hazard:
			if o.overlaps(hr) and state != State.STUN and invuln_timer <= 0.0 and not _leaving_past(o):
				take_hit(o)
				return
			continue
		if not o.overlaps(r):
			continue
		match o.kind:
			JJObject.Kind.FUNGUS:
				if (state == State.AIR or state == State.CLING) and (o as Fungus).try_bounce():
					_bounce(o)
					return
			JJObject.Kind.BRANCH, JJObject.Kind.VINE:
				if state == State.AIR and o != ignore_obj:
					_grab(o)
					return
			JJObject.Kind.HIVE:
				(o as BeeHive).trigger()
			JJObject.Kind.POWERUP:
				game.collect_powerup(o as PowerUp)


# ---------------------------------------------------------------- transitions

## Just jumped off this wall: don't get snagged by spikes on it as we pull away.
func _leaving_past(o: JJObject) -> bool:
	return o.kind == JJObject.Kind.SPIKES and o.side == leave_side and clock - leave_time < Tuning.LEAVE_GRACE


func _leap() -> void:
	leap_held = true
	leave_side = side
	leave_time = clock
	started = true
	state = State.AIR
	var k := Tuning.HONEY_LEAP if on_honey else 1.0
	on_honey = false
	velocity = Vector2(-side * Tuning.LEAP_VX, -Tuning.LEAP_VY * k)
	Fx.spawn(game.world, "jump_dust", Vector2(Tuning.cling_x(side) + side * 6.0, position.y + 6), 16, side == 1)
	Audio.sfx("jump")
	_lock_anim("leap")
	leaped.emit()


func _land(wall_side: int, notify := true) -> void:
	leap_held = false
	state = State.CLING
	side = wall_side
	position.x = Tuning.cling_x(wall_side)
	velocity = Vector2.ZERO
	grip_timer = 0.0
	slip_speed = 0.0
	tumbling = false
	if notify:
		_squash(Vector2(0.8, 1.2))
		Fx.spawn(game.world, "land_impact", Vector2(Tuning.cling_x(wall_side) + wall_side * 8.0, position.y), 16, wall_side == 1)
		Audio.sfx("land", -4.0)
		_lock_anim("land")
		landed.emit()
		if buffered_tap >= 0.0 and clock - buffered_tap <= Tuning.TAP_BUFFER:
			buffered_tap = -1.0
			_leap()
	else:
		_anim_lock = ""


func _fall_off_wall() -> void:
	state = State.AIR
	velocity = Vector2(-side * 30.0, 0.0)


func _recover() -> void:
	tumbling = false
	# Keep going the way the knockback sent us (away from what hit us).
	var dir := signf(velocity.x)
	if dir == 0.0:
		dir = -1.0 if position.x < Tuning.WORLD_W * 0.5 else 1.0
	velocity = Vector2(dir * Tuning.RECOVER_V.x, Tuning.RECOVER_V.y)
	Audio.sfx("jump", 0.0, 0.15)


func _bounce(o: JJObject) -> void:
	started = true
	tumbling = false
	state = State.AIR
	velocity = (o as Fungus).bounce_velocity()
	_squash(Vector2(1.3, 0.7))
	Fx.spawn(game.world, "boing_ring", o.to_world(Vector2(16, -8)), 16)
	Audio.sfx("boing")
	bounced.emit()


func _grab(o: JJObject) -> void:
	started = true
	tumbling = false
	state = State.HANG
	hang_obj = o
	hang_d = o.grab_distance(position)
	hang_timer = 0.0
	velocity = Vector2.ZERO
	aiming = false
	o.on_grab()
	_squash(Vector2(1.2, 0.85))
	Audio.sfx("grab")
	hang_started.emit()


func _launch(v: Vector2) -> void:
	var was_branch := is_instance_valid(hang_obj) and hang_obj.kind == JJObject.Kind.BRANCH
	if is_instance_valid(hang_obj):
		hang_obj.on_release()
	ignore_obj = hang_obj
	ignore_timer = Tuning.REGRAB_COOLDOWN
	hang_obj = null
	_end_aim()
	state = State.AIR
	velocity = v
	Audio.sfx("twang" if was_branch else "launch")
	_lock_anim("leap")
	leaped.emit()


func _drop_from_hang() -> void:
	ignore_obj = hang_obj if is_instance_valid(hang_obj) else null
	ignore_timer = Tuning.REGRAB_COOLDOWN
	hang_obj = null
	_end_aim()
	state = State.AIR
	velocity = Vector2.ZERO


func _end_aim() -> void:
	if aiming:
		aiming = false
		aiming_changed.emit(false)
	drag = Vector2.ZERO
	preview.clear()


var debug_prev_state := -1
var leave_side := 0
var leave_time := -100.0


func take_hit(o: JJObject) -> void:
	debug_prev_state = state
	last_hit_kind = o.kind
	last_hit_time = clock
	last_hit_name = o.cause_name()
	Fx.spawn(game.world, "hit_spark", (position + o.global_position) * 0.5, 17)
	if has_helmet:
		set_helmet(false)
		invuln_timer = Tuning.INVULN_TIME
		Audio.sfx("helmet_break")
		hit_taken.emit()
		return
	var away: float
	if state == State.CLING:
		away = -side
	else:
		away = signf(position.x - o.global_position.x)
		if away == 0.0:
			away = 1.0 if position.x < Tuning.WORLD_W * 0.5 else -1.0
	if state == State.HANG:
		if is_instance_valid(hang_obj):
			hang_obj.on_release()
		ignore_obj = hang_obj
		ignore_timer = Tuning.REGRAB_COOLDOWN
		hang_obj = null
		_end_aim()
	state = State.STUN
	tumbling = false
	stun_timer = Tuning.STUN_TIME
	invuln_timer = Tuning.STUN_TIME + Tuning.INVULN_TIME
	velocity = Vector2(away * Tuning.KNOCKBACK.x, Tuning.KNOCKBACK.y)
	Audio.sfx("hit")
	_lock_anim("hit")
	hit_taken.emit()


func grant_invuln(seconds: float) -> void:
	invuln_timer = maxf(invuln_timer, seconds)


func set_helmet(on: bool) -> void:
	has_helmet = on
	_helmet.visible = on


func start_taxi(distance_px: float, biome_id := "jungle") -> void:
	_toucan.sprite_frames = Biomes.frames(biome_id, "taxi")
	_toucan.play("idle")
	var ft := _toucan.sprite_frames.get_frame_texture("idle", 0) if _toucan.sprite_frames.has_animation("idle") else null
	_taxi_y = -(ft.get_height() * 0.5 + 10.0) if ft else -24.0
	if state == State.HANG:
		_drop_from_hang()
	started = true
	tumbling = false
	state = State.TAXI
	taxi_left = distance_px
	velocity = Vector2.ZERO
	_toucan.visible = true
	Audio.sfx("flap")


# ---------------------------------------------------------------- visuals

func _play(anim: String) -> void:
	if sprite.sprite_frames.has_animation(anim):
		if sprite.animation != anim or not sprite.is_playing():
			sprite.play(anim)
	elif sprite.animation != "idle" and sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")


func _lock_anim(anim: String) -> void:
	if sprite.sprite_frames.has_animation(anim):
		_anim_lock = anim
		sprite.play(anim)
		sprite.frame = 0


func _squash(amount: Vector2) -> void:
	sprite.scale = amount
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pick_anim() -> String:
	match state:
		State.CLING:
			return "struggle" if is_struggling() else "cling"
		State.AIR:
			if tumbling or velocity.y > 160.0:
				return "fall"
			return "air"
		State.HANG:
			return "aim" if aiming else "hang"
		State.STUN:
			return "hit"
		State.TAXI:
			return "hang"
	return "idle"


func _update_visuals(delta: float) -> void:
	var anim := _pick_anim()
	var lock_ok := _anim_lock != "" and (
		(_anim_lock == "land" and state == State.CLING and not is_struggling())
		or (_anim_lock == "leap" and state == State.AIR and not tumbling)
		or (_anim_lock == "hit" and state == State.STUN))
	if not lock_ok:
		_anim_lock = ""
		_play(anim)
	sprite.flip_h = side == 1 and state == State.CLING

	var target_rot := 0.0
	sprite.position = Vector2.ZERO
	match state:
		State.CLING:
			if is_slipping():
				sprite.position = Vector2(randf_range(-0.6, 0.6), 0)
		State.AIR:
			target_rot = clampf(velocity.x / 900.0, -0.5, 0.5)
			if tumbling:
				sprite.rotation += 10.0 * delta
				target_rot = sprite.rotation
		State.STUN:
			sprite.rotation += 16.0 * delta
			target_rot = sprite.rotation
		State.HANG:
			target_rot = clampf(-drag.x * 0.01, -0.4, 0.4) if aiming else 0.0
	sprite.rotation = lerp_angle(sprite.rotation, target_rot, minf(delta * 14.0, 1.0))
	_helmet.rotation = sprite.rotation

	var struggling := is_struggling()
	if _sweat:
		_sweat.visible = struggling
		_sweat.position.x = -side * 8.0
	if _scrape:
		_scrape.visible = is_slipping()
		_scrape.position.x = side * 12.0
		_scrape.flip_h = side == 1
	if _stars:
		_stars.visible = state == State.STUN or tumbling
	if struggling != _straining:
		_straining = struggling
		Audio.loop("strain", struggling, -6.0)
	if trail:
		trail.emitting = state == State.AIR or state == State.TAXI
	var flashing := invuln_timer > 0.0 and state != State.STUN and fmod(clock, 0.12) < 0.06
	sprite.modulate.a = 0.35 if flashing else 1.0


func _exit_tree() -> void:
	if _straining:
		Audio.loop("strain", false)
