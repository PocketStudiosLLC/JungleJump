class_name Biomes
extends RefCounted
## Spec §16: ten biomes, 500 m each, reskinning object "roles". Biome art and palettes
## come from the art agent's assets/pixel/biomes/<id>/biome.json (§16.10).
## One instance per run (day/night roll, biome sequence); biome data is cached statically.

const DIR := "res://assets/pixel/biomes/"
const ORDER := ["jungle", "mushroom", "ruins", "cave", "crystal", "desert", "hive", "storm", "sky", "starfall"]
const LEN_M := 500.0
const BLEND_M := 60.0        # palette + backdrop crossfade before each seam
const MIX_M := 60.0          # object mixing band on both sides of a seam
const MIX_CHANCE := 0.3
const BOSS_AT_M := 420.0     # boss appears this far into each biome
const PAL_KEYS := ["bg_top", "bg_bot", "tint", "far", "mid", "near", "rim"]

## Roles a biome has no art for get recast (wall roles need "s", free roles "x").
## "jungle:shooter" borrows another biome's art; plain names are roles or specials.
const CAST := {
	"jungle": {},
	"mushroom": {"lurker": "wall_spike", "shooter": "jungle:shooter", "swarm": "patrol", "diver": "patrol"},
	"ruins": {"patrol": "shooter", "diver": "drop", "swarm": "lurker"},
	"cave": {"shooter": "lurker", "swarm": "patrol"},
	"crystal": {"patrol": "swarm", "diver": "swarm", "lurker": "grow_spike", "shooter": "beam", "slick": "grow_spike"},
	"desert": {"patrol": "diver", "shooter": "lurker", "swarm": "diver"},
	"hive": {"patrol": "diver", "lurker": "wall_spike", "shooter": "swarm"},
	"storm": {"diver": "patrol", "lurker": "wall_spike", "shooter": "lightning", "swarm": "patrol"},
	"sky": {"patrol": "diver", "lurker": "wall_spike", "shooter": "wind", "swarm": "diver", "slick": "crumble"},
	"starfall": {"patrol": "diver", "lurker": "wall_spike", "shooter": "swarm", "slick": "crumble"},
}
const WALL_ROLES := ["wall_spike", "slick", "bounce", "fling", "lurker", "shooter", "swarm", "crumble",
	"puffball", "grow_spike"]

## NEW mechanics a "special" chunk slot can become in each biome.
const SPECIALS := {
	"mushroom": ["puffball"],
	"crystal": ["grow_spike", "beam", "prism"],
	"desert": ["dust_devil"],
	"storm": ["lightning"],
	"sky": ["wind"],
}

## Death-cause names shown on the game-over screen.
const NAMES := {
	"jungle": {},
	"mushroom": {"wall_spike": "spore spines", "slick": "slime mold", "drop": "falling cap", "patrol": "rhino beetle", "boss": "Puffball Toad"},
	"ruins": {"wall_spike": "carved spikes", "slick": "wet moss", "drop": "falling stone", "lurker": "temple cobra", "shooter": "dart trap", "shot": "dart", "boss": "Stone Guardian"},
	"cave": {"wall_spike": "rock teeth", "slick": "wet rock", "drop": "stalactite", "patrol": "bat", "diver": "swooping bat", "lurker": "cave centipede", "boss": "Giant Bat"},
	"crystal": {"wall_spike": "crystal spikes", "drop": "falling shard", "swarm": "crystal mites", "grow_spike": "growing crystal", "beam": "light beam", "boss": "Crystal Golem"},
	"desert": {"wall_spike": "cactus spines", "slick": "sand slide", "drop": "boulder", "diver": "vulture", "lurker": "scorpion", "boss": "Sand Worm"},
	"hive": {"wall_spike": "stingers", "slick": "honey", "drop": "honey blob", "diver": "hornet", "swarm": "guard bees", "boss": "Hornet Queen"},
	"storm": {"wall_spike": "basalt shards", "slick": "wet basalt", "drop": "falling rock", "patrol": "storm petrel", "lightning": "lightning", "boss": "Thunderbird"},
	"sky": {"wall_spike": "broken spires", "drop": "falling debris", "diver": "eagle", "boss": "Cloud Serpent"},
	"starfall": {"wall_spike": "star thorns", "drop": "meteor", "diver": "shooting star", "swarm": "void wisps", "boss": "Moon Moth"},
}

## Boss behaviour per biome (jungle keeps the Rival Monkey class).
const BOSSES := {
	"mushroom": {"move": "sway", "attacks": ["spit", "lane"], "lane_tile": "boss_tongue_tile"},
	"ruins": {"move": "sway", "attacks": ["drop"], "proj": "boss_projectile"},
	"cave": {"move": "eight", "attacks": ["summon", "drop"]},
	"crystal": {"move": "sway", "attacks": ["lane"], "lane_tile": "new_beam_tile", "lane_rotate": true},
	"desert": {"move": "wall", "attacks": ["burst"]},
	"hive": {"move": "sway", "attacks": ["drop", "summon"]},
	"storm": {"move": "sway", "attacks": ["lightning"]},
	"sky": {"move": "weave", "attacks": ["lane"]},
	"starfall": {"move": "sway", "attacks": ["drop", "gust"]},
}

## Desert sandstorm waves (§16.4 #6) and Moon Moth gusts push mid-air jumps.
const STORMS := {"desert": {"every": 22.0, "length": 7.0, "push": 260.0}}

static var _data := {}
## Playtest options, set from the main menu.
static var test_start := ""      # biome id to start the run in ("" = jungle)
static var test_mode := ""       # "day", "night" or "" (coin flip)

var mode := "night"
var seq: Array = []
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng
	mode = test_mode if test_mode != "" else ("day" if rng.randf() < 0.5 else "night")
	var first := maxi(ORDER.find(test_start), 0)
	for i in ORDER.size():
		seq.append(ORDER[(first + i) % ORDER.size()])


# ---------------------------------------------------------------- data

static func data(id: String) -> Dictionary:
	if _data.has(id):
		return _data[id]
	var d := {}
	var path := DIR + id + "/biome.json"
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			d = parsed
	if d.is_empty():
		push_warning("Missing biome: %s" % id)
		d = {"name": id, "roles": {}, "anims": {}, "palettes": {}}
	for m in d.get("palettes", {}):
		var p: Dictionary = d.palettes[m]
		for k in p:
			if p[k] is String:
				p[k] = Color(p[k])
			else:
				p[k] = float(p[k])
	_data[id] = d
	return d


static func display_name(id: String) -> String:
	return String(data(id).get("name", id.capitalize()))


static func has_role(id: String, role: String) -> bool:
	return data(id).roles.has(role)


static func path(id: String, role: String) -> String:
	var roles: Dictionary = data(id).roles
	if not roles.has(role):
		return ""
	return (DIR + id + "/" + String(roles[role])).simplify_path()


static func tex(id: String, role: String) -> Texture2D:
	var p := path(id, role)
	if p == "" and id != "jungle":
		p = path("jungle", role)
	return Art.load_path(p) if p != "" else null


## SpriteFrames for a role: the anim JSON when the biome has one, else the PNG as "idle".
static func frames(id: String, role: String) -> SpriteFrames:
	var d := data(id)
	if d.get("anims", {}).has(role):
		return Art.sprite_frames_at(DIR + id + "/" + String(d.anims[role]))
	var key := "still:%s:%s" % [id, role]
	return Art.still_frames(key, tex(id, role))


static func anim_sprite(id: String, role: String, anim := "idle") -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(id, role)
	if s.sprite_frames.has_animation(anim):
		s.play(anim)
	elif s.sprite_frames.get_animation_names().size() > 0:
		s.play(s.sprite_frames.get_animation_names()[0])
	return s


## First frame of an animated role as its own texture (for region-reveal sprites).
static func first_frame(id: String, role: String) -> Texture2D:
	var sf := frames(id, role)
	for a in sf.get_animation_names():
		if sf.get_frame_count(a) > 0:
			return Art.flatten(sf.get_frame_texture(a, 0))
	return tex(id, role)


static func palette(id: String, m: String) -> Dictionary:
	var pals: Dictionary = data(id).get("palettes", {})
	if pals.has(m):
		return pals[m]
	if pals.has("night"):
		return pals.night
	return data("jungle").palettes.night


static func glow_color(id: String) -> Color:
	return palette(id, "night").get("rim", Color("8ff4ff"))


static func cause_name(id: String, role: String) -> String:
	return String(NAMES.get(id, {}).get(role, ""))


# ---------------------------------------------------------------- per run

func segment(h: float) -> int:
	return maxi(int(floorf(h / LEN_M)), 0)


func id_for_segment(s: int) -> String:
	while s >= seq.size():
		# Past 5,000 m: the biomes come back shuffled (spec §16.1), never the same twice in a row.
		var lap := ORDER.duplicate()
		for i in range(lap.size() - 1, 0, -1):
			var j := _rng.randi() % (i + 1)
			var t = lap[i]
			lap[i] = lap[j]
			lap[j] = t
		if lap[0] == seq[-1]:
			lap.append(lap.pop_front())
		seq.append_array(lap)
	return seq[s]


func id_at(h: float) -> String:
	return id_for_segment(segment(h))


## 0 on the first pass through the biomes, 1+ after 5,000 m.
func lap_at(h: float) -> int:
	return segment(h) / ORDER.size()


func seam_below(h: float) -> float:
	return segment(h) * LEN_M


## Palette at a height, crossfading into the next biome over BLEND_M.
func palette_at(h: float) -> Dictionary:
	var s := segment(h)
	var cur := palette(id_for_segment(s), mode)
	var t := clampf((h - ((s + 1) * LEN_M - BLEND_M)) / BLEND_M, 0.0, 1.0)
	if t <= 0.0:
		return cur
	var nxt := palette(id_for_segment(s + 1), mode)
	var out := {}
	for k in cur:
		var a = cur[k]
		var b = nxt.get(k, a)
		out[k] = a.lerp(b, t) if a is Color else lerpf(float(a), float(b), t)
	return out


## Backdrop blend: [current id, next id, t].
func backdrop_at(h: float) -> Array:
	var s := segment(h)
	var t := clampf((h - ((s + 1) * LEN_M - BLEND_M)) / BLEND_M, 0.0, 1.0)
	return [id_for_segment(s), id_for_segment(s + 1), t]


## Which biome an object spawned at this height belongs to: near a seam, 30% of
## objects come from the neighbouring biome (spec §16.5).
func spawn_id(h: float, rng: RandomNumberGenerator) -> String:
	var s := segment(h)
	var into := h - s * LEN_M
	if into > LEN_M - MIX_M and rng.randf() < MIX_CHANCE:
		return id_for_segment(s + 1)
	if s > 0 and into < MIX_M and rng.randf() < MIX_CHANCE:
		return id_for_segment(s - 1)
	return id_for_segment(s)


## Resolves a chunk role for a biome: [biome id to draw from, role or special].
static func cast(id: String, role: String) -> Array:
	if role == "special":
		return [id, ""]
	var seen := 0
	while not _can_fill(id, role) and seen < 4:
		var alt: String = CAST.get(id, {}).get(role, "")
		if alt == "":
			return [id, ""]
		if ":" in alt:
			var parts := alt.split(":")
			return [parts[0], parts[1]]
		role = alt
		seen += 1
	return [id, role]


static func _can_fill(id: String, role: String) -> bool:
	match role:
		"swing":
			return has_role(id, "swing_tile")
		"lurker":
			return has_role(id, "lurker_pocket")
		"swarm":
			return has_role(id, "swarm_home")
		"shooter":
			return has_role(id, "shooter")
		"puffball":
			return has_role(id, "new_puffball")
		"grow_spike":
			return has_role(id, "new_grow_spike")
		"beam":
			return has_role(id, "new_beam_tile")
		"prism":
			return has_role(id, "new_prism")
		"dust_devil":
			return has_role(id, "new_dust_devil")
		"lightning":
			return has_role(id, "new_lightning")
		"wind":
			return has_role(id, "new_wind")
	return has_role(id, role)


static func specials(id: String) -> Array:
	return SPECIALS.get(id, [])


static func has_taxi(id: String) -> bool:
	return has_role(id, "taxi")
