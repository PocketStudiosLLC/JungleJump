extends Node
## Dev helper: godot res://tests/biome_shots.tscn -- <out_dir> [day|night]
## Captures every biome mid-way (objects as the generator places them) and at its
## boss, for checking biome art in game.

var out := "user://"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	Biomes.test_mode = args[1] if args.size() > 1 else "night"
	var game: Node = load("res://scenes/game.tscn").instantiate()
	game.pause_on_focus_loss = false
	add_child(game)
	await _wait(10)
	for seg in Biomes.ORDER.size():
		var id: String = game.biomes.id_for_segment(seg)
		_teleport(game, seg * Biomes.LEN_M + 240.0)
		await _wait(90)
		await _snap("%02d_%s_%s" % [seg, id, Biomes.test_mode])
		_teleport(game, seg * Biomes.LEN_M + Biomes.BOSS_AT_M + 1.0)
		game.next_boss_seg = seg
		game._maybe_spawn_monkey()
		await _wait(150)
		await _snap("%02d_%s_%s_boss" % [seg, id, Biomes.test_mode])
	_teleport(game, 2 * Biomes.LEN_M - 10.0)
	await _wait(60)
	await _snap("seam_mushroom_ruins_%s" % Biomes.test_mode)
	get_tree().quit()


func _teleport(game: Node, h: float) -> void:
	game.overlays.close()
	game.phase = game.Phase.PLAYING
	get_tree().paused = false
	for o in game.objects.duplicate():
		if is_instance_valid(o):
			o.queue_free()
	game.monkey = null
	var y: float = game.start_y - h * Tuning.PX_PER_M
	game.max_height_m = h
	game.next_milestone_m = Tuning.next_milestone(int(h))
	game.next_boss_seg = 999
	game.cam_y = y - game.view_size().y * 0.1
	game.generator.next_bottom = y + game.view_size().y * 0.6
	game.generator.ensure_ahead(game.cam_top())
	game.player.place_on_wall(-1, y)
	game.player.started = false
	game.player.invuln_timer = 99.0
	game._apply_zone(h, true)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out + "/" + file_name + ".png"
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
