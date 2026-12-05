extends Node
## Dev helper: godot res://tests/screenshot.tscn -- <out_dir>
## Captures the menu, early climbing, aiming, and each zone.

var out := "user://"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await _wait(30)
	await _snap("menu")
	menu.queue_free()

	var game: Node = load("res://scenes/game.tscn").instantiate()
	game.pause_on_focus_loss = false
	add_child(game)
	await _wait(30)
	await _snap("game_start")
	var sp: Spider = game.player
	for i in 7:
		sp.on_press(Vector2.ZERO)
		await _wait(40)
	await _snap("game_climb")

	var vine := Vine.new(70.0, 0.1)
	vine.position = Vector2(120, game.cam_y - 60)
	game.add_object(vine)
	sp.state = Spider.State.AIR
	sp.ignore_obj = null
	sp.invuln_timer = 0.0
	sp.position = vine.point_at(45)
	sp.velocity = Vector2.ZERO
	await _wait(3)
	sp.on_press(Vector2(360, 700))
	sp.on_drag(Vector2(450, 880))
	await _wait(10)
	await _snap("game_aim")
	sp.on_release(Vector2(450, 880))

	_teleport(game, 1100)
	for o in game.objects.duplicate():
		if is_instance_valid(o): o.queue_free()
	await _wait(2)
	var y0: float = game.cam_y
	var items := [
		[Snake.new(-1, 1.0), Vector2(Tuning.WALL_L, y0 - 120)],
		[SporeShroom.new(1, 1.0), Vector2(Tuning.WALL_R, y0 - 120)],
		[BeeHive.new(1, 1.0), Vector2(Tuning.WALL_R, y0 - 40)],
		[CrumbleBark.new(-1), Vector2(Tuning.WALL_L, y0 - 40)],
		[Robin.new(true, 1.0), Vector2(120, y0 + 10)],
		[PowerUp.new("helmet"), Vector2(80, y0 + 60)],
		[PowerUp.new("taxi"), Vector2(120, y0 + 60)],
		[PowerUp.new("slowmo"), Vector2(160, y0 + 60)],
		[PowerUp.new("lantern"), Vector2(120, y0 - 70)],
		[WallPatch.new(JJObject.Kind.MOSS, 1), Vector2(Tuning.WALL_R, y0 + 110)],
	]
	for it in items:
		it[0].position = it[1]
		game.add_object(it[0])
	game.player.set_helmet(true)
	game.hud.set_power("helmet", -1.0)
	game.hud.set_power("slowmo", 0.6)
	var m := RivalMonkey.new(0)
	game.add_object(m)
	await _wait(100)
	await _snap("gallery")
	m.queue_free()

	for h in [900, 1700, 2650, 3200]:
		_teleport(game, h)
		await _wait(150)
		await _snap("zone_%d" % h)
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
	game.next_monkey_m = h + 5000.0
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
