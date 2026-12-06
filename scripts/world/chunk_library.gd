class_name ChunkLibrary
extends RefCounted
## Hand-made chunks (spec §7). Each is CHUNK_M (40 m) tall. Entry "y" is a fraction of
## the chunk height (0 = bottom, 1 = top). Wall entries use "s": -1 left, 1 right.
## Free entries use "x" as a fraction of the gap between trunks.
##   t: spikes | moss | fungus | branch | vine(len) | drop | robin(mode h/v) | snake |
##      spore | hive | crumble | hornbill | power(chance, p) | special
## Each type is a biome role (LevelGenerator.TYPE_ROLE); the biome picks the art and
## class. "special" becomes one of the biome's NEW mechanics (Biomes.SPECIALS) and
## gives both "s" (wall specials) and "x" (free specials).
## Chunk tags: min_m, max_m (-1 = no cap), type (normal|breather|start), weight,
## needs ("special": only in biomes that have a NEW mechanic).
## Intro heights follow spec §4.2/§4.3: drops 100, robins 200, moss 300, snakes 400,
## spores 600, crumble 750, bees 800, hornbill 1500.

const START := {
	"id": "start", "type": "start", "min_m": 0, "max_m": -1, "weight": 0,
	"entries": [
		{"t": "fungus", "s": 1, "y": 0.45},
		{"t": "vine", "x": 0.5, "y": 0.98, "len": 64},
	],
}

const CHUNKS := [
	# ---------------------------------------------------------------- breathers
	{"id": "breather_vine", "type": "breather", "min_m": 0, "max_m": -1, "weight": 1, "entries": [
		{"t": "vine", "x": 0.45, "y": 0.62, "len": 70},
		{"t": "fungus", "s": 1, "y": 0.25},
		{"t": "branch", "s": -1, "y": 0.88},
		{"t": "power", "x": 0.5, "y": 0.35, "chance": 0.5},
	]},
	{"id": "breather_branches", "type": "breather", "min_m": 0, "max_m": -1, "weight": 1, "entries": [
		{"t": "branch", "s": 1, "y": 0.3},
		{"t": "branch", "s": -1, "y": 0.72},
		{"t": "fungus", "s": -1, "y": 0.12},
		{"t": "power", "x": 0.55, "y": 0.52, "chance": 0.5},
	]},
	{"id": "breather_double_vine", "type": "breather", "min_m": 300, "max_m": -1, "weight": 1, "entries": [
		{"t": "vine", "x": 0.3, "y": 0.5, "len": 60},
		{"t": "vine", "x": 0.7, "y": 0.98, "len": 70},
		{"t": "power", "x": 0.5, "y": 0.2, "chance": 0.5},
	]},
	{"id": "breather_fungus_ladder", "type": "breather", "min_m": 600, "max_m": -1, "weight": 1, "entries": [
		{"t": "fungus", "s": -1, "y": 0.15},
		{"t": "fungus", "s": 1, "y": 0.45},
		{"t": "fungus", "s": -1, "y": 0.75},
		{"t": "power", "x": 0.5, "y": 0.6, "chance": 0.5},
	]},

	# ---------------------------------------------------------------- forest floor (0-250)
	{"id": "spikes_easy", "type": "normal", "min_m": 0, "max_m": 600, "weight": 3, "entries": [
		{"t": "spikes", "s": -1, "y": 0.3},
		{"t": "spikes", "s": 1, "y": 0.68},
		{"t": "fungus", "s": 1, "y": 0.15},
	]},
	{"id": "spikes_right_stack", "type": "normal", "min_m": 0, "max_m": -1, "weight": 2, "entries": [
		{"t": "spikes", "s": 1, "y": 0.22},
		{"t": "spikes", "s": 1, "y": 0.45},
		{"t": "vine", "x": 0.4, "y": 0.92, "len": 64},
	]},
	{"id": "branch_hop", "type": "normal", "min_m": 0, "max_m": 900, "weight": 2, "entries": [
		{"t": "branch", "s": -1, "y": 0.2},
		{"t": "spikes", "s": 1, "y": 0.4},
		{"t": "branch", "s": 1, "y": 0.75},
		{"t": "power", "x": 0.5, "y": 0.55},
	]},
	{"id": "drops_intro", "type": "normal", "min_m": 100, "max_m": -1, "weight": 2, "entries": [
		{"t": "drop", "x": 0.3, "y": 0.35},
		{"t": "drop", "x": 0.7, "y": 0.8},
		{"t": "spikes", "s": -1, "y": 0.6},
	]},

	# ---------------------------------------------------------------- lower canopy (250-750)
	{"id": "robin_h", "type": "normal", "min_m": 200, "max_m": -1, "weight": 2, "entries": [
		{"t": "robin", "mode": "h", "y": 0.55},
		{"t": "spikes", "s": -1, "y": 0.2},
		{"t": "fungus", "s": 1, "y": 0.85},
	]},
	{"id": "robin_v", "type": "normal", "min_m": 200, "max_m": -1, "weight": 2, "entries": [
		{"t": "robin", "mode": "v", "x": 0.5, "y": 0.45},
		{"t": "fungus", "s": -1, "y": 0.75},
		{"t": "spikes", "s": 1, "y": 0.15},
	]},
	{"id": "moss_walls", "type": "normal", "min_m": 300, "max_m": -1, "weight": 2, "entries": [
		{"t": "moss", "s": -1, "y": 0.3},
		{"t": "moss", "s": 1, "y": 0.55},
		{"t": "branch", "s": -1, "y": 0.85},
	]},
	{"id": "snake_intro", "type": "normal", "min_m": 400, "max_m": -1, "weight": 2, "entries": [
		{"t": "snake", "s": 1, "y": 0.35},
		{"t": "fungus", "s": -1, "y": 0.2},
		{"t": "vine", "x": 0.5, "y": 0.95, "len": 66},
	]},
	{"id": "snake_pair", "type": "normal", "min_m": 550, "max_m": -1, "weight": 2, "entries": [
		{"t": "snake", "s": -1, "y": 0.28},
		{"t": "snake", "s": 1, "y": 0.62},
		{"t": "power", "x": 0.5, "y": 0.45},
	]},
	{"id": "combo_moss_drop", "type": "normal", "min_m": 500, "max_m": -1, "weight": 2, "entries": [
		{"t": "spikes", "s": -1, "y": 0.25},
		{"t": "moss", "s": 1, "y": 0.4},
		{"t": "drop", "x": 0.5, "y": 0.6},
		{"t": "vine", "x": 0.6, "y": 0.98, "len": 70},
	]},
	{"id": "robin_pair", "type": "normal", "min_m": 600, "max_m": -1, "weight": 2, "entries": [
		{"t": "robin", "mode": "h", "y": 0.3},
		{"t": "robin", "mode": "h", "y": 0.78},
		{"t": "spikes", "s": 1, "y": 0.52},
	]},
	{"id": "spore_intro", "type": "normal", "min_m": 600, "max_m": -1, "weight": 2, "entries": [
		{"t": "spore", "s": -1, "y": 0.4},
		{"t": "branch", "s": 1, "y": 0.7},
		{"t": "fungus", "s": 1, "y": 0.15},
	]},

	# ---------------------------------------------------------------- mid canopy (750-1500)
	{"id": "crumble_intro", "type": "normal", "min_m": 750, "max_m": -1, "weight": 2, "entries": [
		{"t": "crumble", "s": -1, "y": 0.3},
		{"t": "crumble", "s": 1, "y": 0.55},
		{"t": "branch", "s": -1, "y": 0.82},
	]},
	{"id": "hive_intro", "type": "normal", "min_m": 800, "max_m": -1, "weight": 2, "entries": [
		{"t": "hive", "s": 1, "y": 0.45},
		{"t": "fungus", "s": -1, "y": 0.3},
		{"t": "vine", "x": 0.35, "y": 0.95, "len": 64},
	]},
	{"id": "spore_crossfire", "type": "normal", "min_m": 900, "max_m": -1, "weight": 2, "entries": [
		{"t": "spore", "s": -1, "y": 0.3},
		{"t": "spore", "s": 1, "y": 0.65},
		{"t": "power", "x": 0.5, "y": 0.85},
	]},
	{"id": "gauntlet", "type": "normal", "min_m": 900, "max_m": -1, "weight": 2, "entries": [
		{"t": "spikes", "s": -1, "y": 0.18},
		{"t": "spikes", "s": 1, "y": 0.36},
		{"t": "spikes", "s": -1, "y": 0.56},
		{"t": "spikes", "s": 1, "y": 0.76},
		{"t": "fungus", "s": -1, "y": 0.92},
		{"t": "drop", "x": 0.5, "y": 0.5},
	]},
	{"id": "snake_crumble", "type": "normal", "min_m": 1000, "max_m": -1, "weight": 2, "entries": [
		{"t": "crumble", "s": -1, "y": 0.25},
		{"t": "snake", "s": 1, "y": 0.4},
		{"t": "moss", "s": -1, "y": 0.65},
		{"t": "branch", "s": 1, "y": 0.88},
	]},
	{"id": "drop_rain", "type": "normal", "min_m": 1200, "max_m": -1, "weight": 1, "entries": [
		{"t": "drop", "x": 0.2, "y": 0.2},
		{"t": "drop", "x": 0.5, "y": 0.45},
		{"t": "drop", "x": 0.8, "y": 0.7},
		{"t": "moss", "s": -1, "y": 0.5},
		{"t": "robin", "mode": "v", "x": 0.6, "y": 0.85},
	]},

	# ---------------------------------------------------------------- biome NEW mechanics (spec §16.4)
	{"id": "special_solo", "type": "normal", "min_m": 0, "max_m": -1, "weight": 3, "needs": "special", "entries": [
		{"t": "special", "s": -1, "x": 0.5, "y": 0.4},
		{"t": "fungus", "s": 1, "y": 0.15},
		{"t": "branch", "s": 1, "y": 0.7},
	]},
	{"id": "special_spikes", "type": "normal", "min_m": 0, "max_m": -1, "weight": 2, "needs": "special", "entries": [
		{"t": "spikes", "s": -1, "y": 0.22},
		{"t": "special", "s": 1, "x": 0.4, "y": 0.55},
		{"t": "vine", "x": 0.5, "y": 0.95, "len": 64},
	]},
	{"id": "special_pair", "type": "normal", "min_m": 300, "max_m": -1, "weight": 2, "needs": "special", "entries": [
		{"t": "special", "s": -1, "x": 0.35, "y": 0.25},
		{"t": "fungus", "s": 1, "y": 0.45},
		{"t": "special", "s": 1, "x": 0.65, "y": 0.75},
		{"t": "power", "x": 0.5, "y": 0.9},
	]},

	# ---------------------------------------------------------------- upper canopy and up (1500+)
	{"id": "hornbill_intro", "type": "normal", "min_m": 1500, "max_m": -1, "weight": 2, "entries": [
		{"t": "hornbill", "y": 0.5},
		{"t": "spikes", "s": -1, "y": 0.3},
		{"t": "fungus", "s": 1, "y": 0.7},
	]},
	{"id": "bees_and_spores", "type": "normal", "min_m": 1600, "max_m": -1, "weight": 2, "entries": [
		{"t": "hive", "s": -1, "y": 0.3},
		{"t": "spore", "s": 1, "y": 0.55},
		{"t": "vine", "x": 0.55, "y": 0.98, "len": 70},
	]},
	{"id": "crumble_tower", "type": "normal", "min_m": 1800, "max_m": -1, "weight": 2, "entries": [
		{"t": "crumble", "s": -1, "y": 0.15},
		{"t": "crumble", "s": 1, "y": 0.35},
		{"t": "crumble", "s": -1, "y": 0.55},
		{"t": "crumble", "s": 1, "y": 0.75},
		{"t": "robin", "mode": "h", "y": 0.5},
		{"t": "power", "x": 0.5, "y": 0.9},
	]},
	{"id": "hornbill_robins", "type": "normal", "min_m": 2000, "max_m": -1, "weight": 2, "entries": [
		{"t": "hornbill", "y": 0.35},
		{"t": "robin", "mode": "v", "x": 0.3, "y": 0.6},
		{"t": "snake", "s": 1, "y": 0.75},
		{"t": "moss", "s": -1, "y": 0.5},
	]},
	{"id": "storm_mix", "type": "normal", "min_m": 2500, "max_m": -1, "weight": 2, "entries": [
		{"t": "spore", "s": -1, "y": 0.2},
		{"t": "drop", "x": 0.6, "y": 0.4},
		{"t": "snake", "s": 1, "y": 0.5},
		{"t": "crumble", "s": -1, "y": 0.7},
		{"t": "hornbill", "y": 0.85},
		{"t": "power", "x": 0.45, "y": 0.6},
	]},
	{"id": "endless_combo", "type": "normal", "min_m": 3000, "max_m": -1, "weight": 3, "entries": [
		{"t": "hive", "s": 1, "y": 0.2},
		{"t": "spikes", "s": -1, "y": 0.35},
		{"t": "robin", "mode": "h", "y": 0.5},
		{"t": "spore", "s": 1, "y": 0.65},
		{"t": "drop", "x": 0.3, "y": 0.75},
		{"t": "fungus", "s": -1, "y": 0.9},
	]},
]
