extends Node
## Autoplay bot for difficulty tuning and soak testing (spec §13 M6).
## godot --headless --fixed-fps 60 res://tests/bot_sim.tscn -- [runs] [skill 0..1]
## Plays full runs with a simple "decent player" policy and prints height / cause.

var runs := 12
var skill := 0.7
var results: Array = []
var careless := false
var reason := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: runs = int(args[0])
	if args.size() > 1: skill = float(args[1])
	var backup := FileAccess.get_file_as_string("user://save.json") if FileAccess.file_exists("user://save.json") else ""
	for i in runs:
		results.append(await _play(i))
	if backup.is_empty():
		DirAccess.remove_absolute("user://save.json")
	else:
		FileAccess.open("user://save.json", FileAccess.WRITE).store_string(backup)
	var hs: Array = results.map(func(r): return r.h)
	hs.sort()
	var causes := {}
	for r in results:
		causes[r.cause] = int(causes.get(r.cause, 0)) + 1
	print("\nBOT skill=%.2f runs=%d  median=%d m  min=%d  max=%d" % [skill, runs, hs[hs.size() / 2], hs[0], hs[-1]])
	print("causes: ", causes)
	get_tree().quit()


func _play(index: int) -> Dictionary:
	get_tree().paused = false
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	game.revive_used = true  # no revives in the sim
	await get_tree().physics_frame
	var sp: Spider = game.player
	careless = false
	sp.hit_taken.connect(func():
		if OS.get_environment("BOT_DEBUG") != "":
			print("   hit @%dm prev_state=%d last_leap=%s pos=%s since_leap=%.2f room=%.0f" % [int(game.height_at(sp.position.y)), sp.debug_prev_state, reason, sp.position.round(), sp.clock - sp.leave_time, game.cam_bottom() - sp.position.y]))
	var wait := 0.0
	sp.landed.connect(_on_landed)
	var hang_t := 0.0
	var t := 0.0
	var cause := "timeout"
	while t < 300.0:
		await get_tree().physics_frame
		var dt := 1.0 / 60.0
		t += dt
		if game.phase != game.Phase.PLAYING:
			cause = game.death_cause()
			break
		match sp.state:
			Spider.State.CLING:
				wait -= dt
				# A decent player slips down to dodge, until the bottom of the screen gets close.
				var room: float = game.cam_bottom() - sp.position.y
				var ls := _landing_safe(game, sp)
				var safe := careless or ls or room < 70.0 or _spikes_below(game, sp)
				if wait <= 0.0 and safe:
					reason = "safe" if ls else ("careless" if careless else ("room" if room < 70.0 else "spikes_below"))
					if OS.get_environment("BOT_DEBUG") != "":
						var near := []
						for o in game.objects:
							if is_instance_valid(o) and o.kind == JJObject.Kind.SPIKES and o.side == -sp.side and absf(o.global_position.y - (sp.position.y - 50.0)) < 60.0:
								near.append(int(o.global_position.y))
						print("   leap from y=%d side=%d reason=%s target_y=%d spikes_on_target_wall=%s" % [int(sp.position.y), sp.side, reason, int(sp.position.y - 50), near])
					sp.on_press(Vector2.ZERO)
					wait = randf_range(0.1, 0.9) * (1.2 - skill)
			Spider.State.HANG:
				hang_t += dt
				if hang_t > randf_range(0.2, 0.6):
					hang_t = 0.0
					var dir := 1.0 if sp.position.x < Tuning.WORLD_W * 0.5 else -1.0
					var v := Vector2(dir * randf_range(200, 300), -randf_range(420, 520))
					var drag := v / Tuning.LAUNCH_K * Tuning.ZOOM
					sp.on_press(Vector2(360, 600))
					sp.on_drag(Vector2(360, 600) - drag)
					sp.on_release(Vector2(360, 600) - drag)
			Spider.State.AIR:
				if sp.tumbling and randf() < skill * 0.3:
					sp.on_press(Vector2.ZERO)
	var h := int(game.max_height_m)
	print("run %2d: %5d m  %-16s %.0fs" % [index, h, cause, t])
	get_tree().paused = false
	game.queue_free()
	await get_tree().process_frame
	return {"h": h, "cause": cause}


## Avoid leaping into a visible moving hazard near the landing spot.
func _spikes_below(game: Node, sp: Spider) -> bool:
	if not sp.is_slipping():
		return false
	for o in game.objects:
		if is_instance_valid(o) and o.kind == JJObject.Kind.SPIKES and o.side == sp.side:
			var dy: float = o.global_position.y - sp.position.y
			if dy > 0.0 and dy < 40.0:
				return true
	return false


func _landing_safe(game: Node, sp: Spider) -> bool:
	var land := Vector2(Tuning.cling_x(-sp.side), sp.position.y - 50.0)
	for o in game.objects:
		if not is_instance_valid(o) or not o.is_hazard:
			continue
		var d: float = o.global_position.distance_to(land)
		if o.active and d < 40.0:
			return false
		if o.kind == JJObject.Kind.SNAKE and absf(o.global_position.y - land.y) < 30.0 and o.side == -sp.side:
			return false
	return true


func _on_landed() -> void:
	careless = randf() > skill
