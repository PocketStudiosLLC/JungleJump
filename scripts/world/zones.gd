class_name Zones
extends RefCounted
## Zone palettes by height (spec §6.2). Palettes crossfade over BLEND_M before each zone.

const BLEND_M := 50.0
const LIST := [
	{"name": "Moonlit Floor", "from": 0.0, "bg_top": Color("070a18"), "bg_bot": Color("0f2329"),
		"tint": Color("d4dcef"), "far": Color("12213a"), "mid": Color("1a2f4a"), "near": Color("05080f"),
		"dark": 0.0, "rain": 0.0, "stars": 0.15},
	{"name": "Mist Canopy", "from": 750.0, "bg_top": Color("05161b"), "bg_bot": Color("14403f"),
		"tint": Color("c4e6e0"), "far": Color("10333a"), "mid": Color("17474c"), "near": Color("03100f"),
		"dark": 0.0, "rain": 0.0, "stars": 0.0},
	{"name": "Spirit Canopy", "from": 1500.0, "bg_top": Color("0c0720"), "bg_bot": Color("2a1446"),
		"tint": Color("d6c6f4"), "far": Color("21153c"), "mid": Color("2f1d55"), "near": Color("0a0514"),
		"dark": 0.0, "rain": 0.0, "stars": 0.35},
	{"name": "Storm Crown", "from": 2500.0, "bg_top": Color("04060b"), "bg_bot": Color("141c28"),
		"tint": Color("a7b2c4"), "far": Color("0d131d"), "mid": Color("152030"), "near": Color("020306"),
		"dark": 0.6, "rain": 1.0, "stars": 0.0},
	{"name": "Above the Clouds", "from": 3000.0, "bg_top": Color("02030c"), "bg_bot": Color("1c2a5e"),
		"tint": Color("e6ebff"), "far": Color("27346a"), "mid": Color("33427c"), "near": Color("0b1030"),
		"dark": 0.0, "rain": 0.0, "stars": 1.0},
]


static func index_at(height_m: float) -> int:
	var idx := 0
	for i in LIST.size():
		if height_m >= LIST[i].from:
			idx = i
	return idx


## Blended palette at a height. Numeric and Color fields are lerped.
static func blend_at(height_m: float) -> Dictionary:
	var i := index_at(height_m)
	var cur: Dictionary = LIST[i]
	if i + 1 >= LIST.size():
		return cur
	var nxt: Dictionary = LIST[i + 1]
	var t := clampf((height_m - (nxt.from - BLEND_M)) / BLEND_M, 0.0, 1.0)
	if t <= 0.0:
		return cur
	var out := {"name": cur.name}
	for k in cur.keys():
		if k == "name" or k == "from":
			continue
		var a = cur[k]
		var b = nxt[k]
		out[k] = a.lerp(b, t) if a is Color else lerpf(a, b, t)
	return out
