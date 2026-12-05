class_name LevelGenerator
extends RefCounted
## Spawns chunks ahead of the camera from ChunkLibrary (spec §5, §7).

const DROP_VARIANTS := ["coconut", "rock", "falling_branch"]

var game: Node
var rng: RandomNumberGenerator
var start_y := 0.0
var next_bottom := 0.0
var _placed_start := false
var _last_breather_m := 0.0
var _next_breather_gap := 200.0
var _last_id := ""


func _init(owner_game: Node, seeded_rng: RandomNumberGenerator, origin_y: float) -> void:
	game = owner_game
	rng = seeded_rng
	start_y = origin_y
	next_bottom = origin_y - 20.0
	_next_breather_gap = rng.randf_range(Tuning.BREATHER_MIN_M, Tuning.BREATHER_MAX_M)


func ensure_ahead(cam_top: float) -> void:
	while next_bottom > cam_top - Tuning.chunk_px() * 2.0:
		_spawn_next()


func _height_at(y: float) -> float:
	return (start_y - y) / Tuning.PX_PER_M


func _spawn_next() -> void:
	var h := _height_at(next_bottom)
	var chunk: Dictionary
	if not _placed_start:
		chunk = ChunkLibrary.START
		_placed_start = true
	else:
		chunk = _pick(h)
	_build(chunk, next_bottom, h)
	_last_id = chunk.id
	next_bottom -= Tuning.chunk_px()


func _pick(h: float) -> Dictionary:
	var want_breather := h - _last_breather_m >= _next_breather_gap
	var pool: Array = []
	var total := 0.0
	for c in ChunkLibrary.CHUNKS:
		if (c.type == "breather") != want_breather:
			continue
		if h < c.min_m or (c.max_m >= 0 and h > c.max_m):
			continue
		if c.id == _last_id:
			continue
		# Helpers get rarer up high: breathers keep weight, normals gain weight with height.
		var w: float = c.weight
		pool.append([c, w])
		total += w
	if pool.is_empty():
		return ChunkLibrary.CHUNKS[0]
	if want_breather:
		_last_breather_m = h
		_next_breather_gap = rng.randf_range(Tuning.BREATHER_MIN_M, Tuning.BREATHER_MAX_M)
	var roll := rng.randf() * total
	for pair in pool:
		roll -= pair[1]
		if roll <= 0.0:
			return pair[0]
	return pool[-1][0]


func _build(chunk: Dictionary, bottom_y: float, h: float) -> void:
	var mult := Tuning.hazard_speed_mult(h)
	var gap := Tuning.WALL_R - Tuning.WALL_L
	for e in chunk.entries:
		var y: float = bottom_y - float(e.y) * Tuning.chunk_px()
		var o: JJObject = null
		match e.t:
			"spikes":
				o = WallPatch.new(JJObject.Kind.SPIKES, e.s)
			"moss":
				o = WallPatch.new(JJObject.Kind.MOSS, e.s)
			"fungus":
				o = Fungus.new(e.s)
			"branch":
				o = Branch.new(e.s)
			"vine":
				var sway := 0.18 + clampf(h / 3000.0, 0.0, 1.0) * 0.25
				o = Vine.new(float(e.get("len", 70)), sway)
				o.position = Vector2(Tuning.WALL_L + gap * float(e.x), y)
			"drop":
				var which: String = DROP_VARIANTS[rng.randi() % DROP_VARIANTS.size()]
				o = DropHazard.new(Tuning.WALL_L + gap * float(e.x), y, mult, which)
			"robin":
				o = Robin.new(e.mode == "h", mult)
				o.position = Vector2(Tuning.WALL_L + gap * float(e.get("x", 0.5)), y)
			"snake":
				o = Snake.new(e.s, mult)
			"spore":
				o = SporeShroom.new(e.s, mult)
			"hive":
				o = BeeHive.new(e.s, mult)
			"crumble":
				o = CrumbleBark.new(e.s)
			"hornbill":
				o = Hornbill.new(y, mult)
			"power":
				if rng.randf() > float(e.get("chance", Tuning.POWERUP_CHANCE)):
					continue
				o = PowerUp.new(String(e.get("p", Tuning.pick_powerup(h, rng))))
				o.position = Vector2(Tuning.WALL_L + gap * float(e.get("x", 0.5)), y)
		if o == null:
			continue
		if o.side != 0:
			o.position = Vector2(Tuning.WALL_L if o.side < 0 else Tuning.WALL_R, y)
		game.add_object(o)
