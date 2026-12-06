extends Node
## Headless smoke test: godot --headless res://tests/smoke_test.tscn
## Drives a run and checks the core mechanics. Exits 1 on failure.

var game: Node
var fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _new_game() -> Node:
	var g: Node = load("res://scenes/game.tscn").instantiate()
	add_child(g)
	return g


func _spawn_power(t: String) -> PowerUp:
	var p := PowerUp.new(t)
	p.position = game.player.position + Vector2(0, -200)
	game.add_object(p)
	return p


func check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	var backup := FileAccess.get_file_as_string("user://save.json") if FileAccess.file_exists("user://save.json") else ""
	var save := FileAccess.open("user://save.json", FileAccess.WRITE)
	save.store_string("{}")
	save = null
	get_node("/root/GameState").load_game()
	game = _new_game()
	await frames(5)
	var sp: Spider = game.player

	# Start state
	check(sp.state == Spider.State.CLING and sp.side == -1, "starts clinging to left wall")
	check(game.objects.size() > 3, "generator spawned objects (%d)" % game.objects.size())
	await frames(200)
	check(sp.position.y == game.start_y, "no grip fatigue before first tap")

	# Leap
	var y0: float = sp.position.y
	sp.on_press(Vector2.ZERO)
	check(sp.state == Spider.State.AIR, "tap leaps")
	sp.on_press(Vector2.ZERO)  # mid-air tap ignored (just buffered)
	var landed := false
	for i in 60:
		await get_tree().physics_frame
		if sp.state != Spider.State.AIR:
			landed = true
			break
	check(landed and sp.side == 1, "lands on right wall (state=%d)" % sp.state)
	var gain_m: float = (y0 - sp.position.y) / Tuning.PX_PER_M
	check(gain_m > 3.0 and gain_m < 8.0, "leap climbs %.1f m" % gain_m)

	# Quick tap (release while rising) = shorter hop
	var yq: float = sp.position.y
	sp.on_press(Vector2.ZERO)
	await frames(4)
	sp.on_release(Vector2.ZERO)
	for i in 60:
		await get_tree().physics_frame
		if sp.state != Spider.State.AIR:
			break
	var quick_m: float = (yq - sp.position.y) / Tuning.PX_PER_M
	check(sp.state == Spider.State.CLING and quick_m > 0.5 and quick_m < gain_m - 1.0,
		"quick tap hops %.1f m vs held %.1f m" % [quick_m, gain_m])

	# Grip fatigue
	var yc: float = sp.position.y
	await frames(int(Tuning.GRIP_TIME * 60) - 20)
	check(absf(sp.position.y - yc) < 0.01, "holds steady during grip time")
	await frames(60)
	check(sp.position.y > yc + 1.0, "slips after grip time (%.1f px)" % (sp.position.y - yc))

	# Hang + aim on a vine built right on the path
	var vine := Vine.new(70.0, 0.0)
	vine.position = Vector2(120, sp.position.y - 80)
	game.add_object(vine)
	sp.state = Spider.State.AIR
	sp.position = vine.point_at(40) + Vector2(-20, 0)
	sp.velocity = Vector2(300, 0)
	sp.ignore_obj = null
	var grabbed := false
	for i in 20:
		await get_tree().physics_frame
		if sp.state == Spider.State.HANG:
			grabbed = true
			break
	check(grabbed, "grabs vine on contact")
	var cam_before: float = game.cam_y
	sp.on_press(Vector2(360, 900))
	sp.on_drag(Vector2(420, 1060))
	await frames(30)
	check(sp.aiming and game.scroll_factor == 0.0, "aiming pauses auto-scroll")
	check(absf(game.cam_y - cam_before) < 0.5 or game.cam_y < cam_before, "camera did not move down")
	sp.on_release(Vector2(420, 1060))
	check(sp.state == Spider.State.AIR and sp.velocity.y < 0 and sp.velocity.x < 0, "slingshot launches up-left (v=%s)" % sp.velocity)
	await frames(60)
	check(sp.state == Spider.State.CLING, "launch reaches a wall")

	# Snap after 4.5 s
	var v2 := Vine.new(70.0, 0.0)
	v2.position = Vector2(120, sp.position.y - 60)
	game.add_object(v2)
	sp.state = Spider.State.AIR
	sp.ignore_obj = null
	sp.position = v2.point_at(40)
	sp.velocity = Vector2.ZERO
	await frames(2)
	check(sp.state == Spider.State.HANG, "grabbed second vine")
	await frames(int(Tuning.HANG_SNAP_TIME * 60) + 5)
	check(sp.state != Spider.State.HANG and not v2.active, "vine snaps after hanging too long")

	# Hit / knockback
	sp.place_on_wall(-1, game.cam_y)
	sp.invuln_timer = 0.0
	var spikes := WallPatch.new(JJObject.Kind.SPIKES, -1)
	spikes.position = Vector2(Tuning.WALL_L, sp.position.y)
	game.add_object(spikes)
	await frames(2)
	check(sp.state == Spider.State.STUN and sp.velocity.x > 0, "spikes stun and knock away from wall")
	spikes.queue_free()
	await frames(30)
	check(sp.tumbling or sp.state == Spider.State.CLING, "stun ends in tumble or recovery")

	# Fungus bounce
	sp.place_on_wall(1, game.cam_y)
	sp.invuln_timer = 0.0
	var f := Fungus.new(1)
	f.position = Vector2(Tuning.WALL_R, sp.position.y + 4)
	game.add_object(f)
	await frames(2)
	check(sp.state == Spider.State.AIR and sp.velocity.x < 0 and sp.velocity.y < 0, "fungus bounces up and away")

	# Height / coins
	check(game.max_height_m > 0.0, "height tracked (%.1f m)" % game.max_height_m)

	# Fall -> revive prompt -> game over
	sp.state = Spider.State.AIR
	sp.velocity = Vector2.ZERO
	sp.position = Vector2(120, game.cam_bottom() + 40)
	await frames(2)
	check(game.phase == game.Phase.REVIVE and get_tree().paused, "fall opens revive prompt")
	game.overlays.revive_declined.emit()
	await get_tree().process_frame
	check(game.phase == game.Phase.OVER, "declining revive ends the run")

	# ---------------- M2: hazards and power-ups
	get_tree().paused = false
	game.queue_free()
	game = _new_game()
	await frames(3)
	sp = game.player
	sp.started = true

	# Helmet blocks one hit
	sp.place_on_wall(-1, game.cam_y)
	sp.invuln_timer = 0.0
	var helm := PowerUp.new("helmet")
	helm.position = sp.position
	game.add_object(helm)
	await frames(2)
	check(sp.has_helmet, "helmet power-up collected")
	var spk := WallPatch.new(JJObject.Kind.SPIKES, -1)
	spk.position = Vector2(Tuning.WALL_L, sp.position.y)
	game.add_object(spk)
	await frames(2)
	check(not sp.has_helmet and sp.state == Spider.State.CLING, "helmet absorbs a hit without knockback")
	spk.queue_free()
	await frames(80)

	# Snake lunges at a nearby spider
	sp.place_on_wall(1, game.cam_y)
	sp.invuln_timer = 0.0
	sp.grip_timer = -100.0
	var snake := Snake.new(1, 1.0)
	snake.position = Vector2(Tuning.WALL_R, sp.position.y)
	game.add_object(snake)
	var bitten := false
	for i in 90:
		await get_tree().physics_frame
		if sp.state == Spider.State.STUN:
			bitten = true
			break
	check(bitten, "snake lunges and bites a spider next to its pocket")
	snake.queue_free()
	await frames(80)

	# Spore mushroom fires across the gap
	var shroom := SporeShroom.new(-1, 1.0)
	shroom.position = Vector2(Tuning.WALL_L, game.cam_y - 40)
	game.add_object(shroom)
	var spore_seen := false
	for i in 200:
		await get_tree().physics_frame
		for o in game.objects:
			if is_instance_valid(o) and o.kind == JJObject.Kind.SPORE:
				spore_seen = true
		if spore_seen:
			break
	check(spore_seen, "spore mushroom fires a spore")
	shroom.queue_free()

	# Bee hive releases a chasing swarm
	sp.place_on_wall(-1, game.cam_y)
	sp.invuln_timer = 10.0
	var hive := BeeHive.new(-1, 1.0)
	hive.position = Vector2(Tuning.WALL_L, sp.position.y)
	game.add_object(hive)
	await frames(3)
	var bees: Array = game.objects.filter(func(o): return is_instance_valid(o) and o.kind == JJObject.Kind.BEE)
	check(hive.released and bees.size() == BeeHive.SWARM, "touching the hive releases %d bees" % bees.size())
	await frames(30)
	var b0: Bee = bees[0]
	check(b0.position.distance_to(sp.position) < 40.0, "bees chase the spider")
	sp.invuln_timer = 0.0
	for o in bees:
		if is_instance_valid(o): o.queue_free()
	hive.queue_free()
	await frames(2)

	# Crumbling bark falls away and drops the spider
	sp.place_on_wall(1, game.cam_y)
	sp.grip_timer = -100.0
	var cb := CrumbleBark.new(1)
	cb.position = Vector2(Tuning.WALL_R, sp.position.y)
	game.add_object(cb)
	await frames(45)
	check(cb.state == CrumbleBark.S.GONE and sp.state != Spider.State.CLING, "crumbling bark gives way after 0.5 s")
	sp.position = Vector2(Tuning.WALL_L + 40, cb.global_position.y)
	sp.state = Spider.State.AIR
	sp.velocity = Vector2(300, 0)
	await frames(8)
	check(sp.state == Spider.State.AIR, "can't land on missing bark")
	cb.queue_free()

	# Slow-mo fruit slows hazards
	game.overlays.close()
	game.phase = game.Phase.PLAYING
	get_tree().paused = false
	sp.place_on_wall(-1, game.cam_y)
	sp.grip_timer = -100.0
	game.collect_powerup(_spawn_power("slowmo"))
	await frames(60)
	check(game.hazard_scale < 0.6, "slow-mo fruit slows hazard time (%.2f)" % game.hazard_scale)

	# Toucan taxi carries the spider up ~75 m
	var h0: float = game.height_at(sp.position.y)
	sp.place_on_wall(-1, sp.position.y)
	game.collect_powerup(_spawn_power("taxi"))
	check(sp.state == Spider.State.TAXI, "toucan taxi picks the spider up")
	await frames(int(Tuning.TAXI_M * Tuning.PX_PER_M / Tuning.TAXI_SPEED * 60) + 10)
	var gained: float = game.height_at(sp.position.y) - h0
	check(gained > 65.0 and sp.state != Spider.State.TAXI, "taxi climbs %.0f m then drops off" % gained)

	# Biomes (spec §16), bosses
	game.max_height_m = 1001.0
	game._apply_zone(1001.0)
	check(game.zone_index == 2 and game.biome_id == "ruins", "biome changes every 500 m (%s at 1001 m)" % game.biome_id)
	game.max_height_m = 1421.0
	game._maybe_spawn_monkey()
	check(game.monkey is BiomeBoss, "biome boss appears 420 m into a biome")
	var throws := 0
	for i in 240:
		await get_tree().physics_frame
		throws = game.objects.filter(func(o): return is_instance_valid(o) and o.kind == JJObject.Kind.DROP).size()
		if throws > 0:
			break
	check(throws > 0, "Stone Guardian drops blocks")
	var p_a: Dictionary = game.biomes.palette_at(430.0)
	var p_b: Dictionary = game.biomes.palette_at(470.0)
	check(p_a.bg_top == Biomes.palette("jungle", game.biomes.mode).bg_top and p_b.bg_top != p_a.bg_top, "palette crossfades over 60 m before a seam")
	check(Biomes.cast("crystal", "patrol") == ["crystal", "swarm"] and Biomes.cast("mushroom", "shooter") == ["jungle", "shooter"], "missing roles are recast")
	game._apply_zone(3600.0)
	check(game.grip_mult < 1.0, "storm rain shortens grip")

	# Every biome can build every chunk, and its objects wear that biome's art
	var errors_before: int = game.objects.size()
	var spawned_ok := true
	for seg in Biomes.ORDER.size():
		var id: String = game.biomes.id_for_segment(seg)
		var hh := seg * Biomes.LEN_M + 200.0
		var yy: float = game.start_y - hh * Tuning.PX_PER_M
		for c in ChunkLibrary.CHUNKS:
			game.generator._build(c, yy, hh)
		await frames(2)
		var mine: int = game.objects.filter(func(o): return is_instance_valid(o) and o.biome == id).size()
		if mine < 10:
			spawned_ok = false
			print("   biome %s only spawned %d objects" % [id, mine])
		for o in game.objects.duplicate():
			if is_instance_valid(o):
				o.queue_free()
		await frames(1)
	check(spawned_ok and errors_before >= 0, "all 10 biomes spawn every chunk")

		# Chunk data sanity: wall objects on the same side must not overlap
	var overlaps: Array = []
	for c in ChunkLibrary.CHUNKS + [ChunkLibrary.START]:
		var walls := []
		for e in c.entries:
			if e.has("s"):
				walls.append(e)
		for i in walls.size():
			for j in range(i + 1, walls.size()):
				var a = walls[i]
				var b = walls[j]
				if a.s == b.s and absf(float(a.y) - float(b.y)) * Tuning.chunk_px() < 44.0:
					overlaps.append("%s: %s@%.2f vs %s@%.2f" % [c.id, a.t, a.y, b.t, b.y])
	check(overlaps.is_empty(), "no overlapping wall objects in chunks %s" % [overlaps])

	# Generator stress: simulate a long climb
	get_tree().paused = false
	game.queue_free()
	game = _new_game()
	await frames(3)
	var chunks_seen := {}
	for i in 1100:
		game.cam_y -= 40.0
		game.generator.ensure_ahead(game.cam_top())
		game._cleanup()
		chunks_seen[game.generator._last_id] = true
	await frames(2)
	check(game.objects.size() < 120, "objects are freed below camera (%d alive)" % game.objects.size())
	check(chunks_seen.size() >= 24, "varied chunks over ~4000 m (%d kinds)" % chunks_seen.size())
	print("speed @0m %.1f, @1000m %.1f, @5000m %.1f world px/s" % [Tuning.scroll_speed(0), Tuning.scroll_speed(1000), Tuning.scroll_speed(5000)])

	if backup.is_empty():
		DirAccess.remove_absolute("user://save.json")
	else:
		FileAccess.open("user://save.json", FileAccess.WRITE).store_string(backup)
	get_node("/root/GameState").load_game()
	print("\n%s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)
