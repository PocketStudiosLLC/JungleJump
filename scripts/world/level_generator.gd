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
		if c.get("needs", "") == "special" and Biomes.specials(game.biomes.id_at(h)).is_empty():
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


## Chunk entry type -> biome role (spec §16.3). The biome at the entry's height
## decides which art, stats and class fill the role.
const TYPE_ROLE := {
	"spikes": "wall_spike", "moss": "slick", "fungus": "bounce", "branch": "fling", "vine": "swing",
	"drop": "drop", "robin": "patrol", "snake": "lurker", "spore": "shooter", "hive": "swarm",
	"crumble": "crumble", "hornbill": "diver", "special": "special",
}
const WALL_GAP := 46.0  # min px between two wall objects on the same side


func _build(chunk: Dictionary, bottom_y: float, h: float) -> void:
	var mult := Tuning.hazard_speed_mult(h)
	var gap := Tuning.WALL_R - Tuning.WALL_L
	var occupied: Array = []
	for e in chunk.entries:
		if e.has("s"):
			occupied.append([int(e.s), bottom_y - float(e.y) * Tuning.chunk_px()])
	for e in chunk.entries:
		var y: float = bottom_y - float(e.y) * Tuning.chunk_px()
		var b: String = game.biomes.spawn_id(_height_at(y), rng)
		if e.t == "power":
			if rng.randf() > float(e.get("chance", Tuning.POWERUP_CHANCE)):
				continue
			var p := PowerUp.new(String(e.get("p", Tuning.pick_powerup(h, rng, Biomes.has_taxi(b)))))
			p.biome = b
			p.position = Vector2(Tuning.WALL_L + gap * float(e.get("x", 0.5)), y)
			game.add_object(p)
			continue
		var r: String = TYPE_ROLE.get(e.t, "")
		if r == "special":
			var sp := Biomes.specials(b)
			if sp.is_empty():
				continue
			r = sp[rng.randi() % sp.size()]
		else:
			var res := Biomes.cast(b, r)
			b = res[0]
			r = res[1]
		if r == "":
			continue
		var o := _make(r, e, y, h, mult, gap, occupied, b)
		if o == null:
			continue
		o.biome = b
		o.role = r
		if o.side != 0:
			o.position = Vector2(Tuning.WALL_L if o.side < 0 else Tuning.WALL_R, y)
		game.add_object(o)


func _make(r: String, e: Dictionary, y: float, h: float, mult: float, gap: float, occupied: Array, b: String) -> JJObject:
	var x := Tuning.WALL_L + gap * float(e.get("x", rng.randf_range(0.3, 0.7)))
	if r in Biomes.WALL_ROLES:
		var s := _side_for(e, y, occupied)
		if s == 0:
			return null
		match r:
			"wall_spike": return WallPatch.new(JJObject.Kind.SPIKES, s)
			"slick": return WallPatch.new(JJObject.Kind.MOSS, s)
			"bounce": return Fungus.new(s)
			"puffball": return Fungus.new(s, true)
			"fling": return Branch.new(s)
			"crumble": return CrumbleBark.new(s)
			"lurker": return Snake.new(s, mult)
			"shooter": return SporeShroom.new(s, mult)
			"swarm": return BeeHive.new(s, mult)
			"grow_spike": return GrowSpike.new(s, mult)
		return null
	var o: JJObject = null
	match r:
		"swing":
			var sway := 0.18 + clampf(h / 3000.0, 0.0, 1.0) * 0.25
			o = Vine.new(float(e.get("len", 70)), sway)
			o.position = Vector2(x, y)
		"drop":
			var which: String = DROP_VARIANTS[rng.randi() % DROP_VARIANTS.size()] if b == "jungle" else "biome"
			o = DropHazard.new(x, y, mult, which)
		"patrol":
			o = Robin.new(String(e.get("mode", "h")) == "h", mult)
			o.position = Vector2(Tuning.WALL_L + gap * float(e.get("x", 0.5)), y)
		"diver":
			o = Hornbill.new(y, mult)
		"beam":
			o = LightBeam.new(mult)
			o.position = Vector2(Tuning.WALL_L, y)
		"lightning":
			o = Lightning.new(x, y, mult)
		"dust_devil", "wind":
			o = WindColumn.new()
			o.position = Vector2(clampf(x, Tuning.WALL_L + 40.0, Tuning.WALL_R - 40.0), y)
		"prism":
			o = PowerUp.new("prism")
			o.position = Vector2(x, y)
	return o


## Wall side for an entry: its own "s", or (for a free entry recast as a wall
## object) whichever wall has room. 0 = no room.
func _side_for(e: Dictionary, y: float, occupied: Array) -> int:
	if e.has("s"):
		return int(e.s)
	var first := -1 if rng.randf() < 0.5 else 1
	for s in [first, -first]:
		var free := true
		for o in occupied:
			if o[0] == s and absf(o[1] - y) < WALL_GAP:
				free = false
				break
		if free:
			occupied.append([s, y])
			return s
	return 0
