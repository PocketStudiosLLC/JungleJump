extends Node
## Persistent player data: best height, Fly Coins, shop items, settings.

const SAVE_PATH := "user://save.json"
const SHOP_ITEMS := [
	{"id": "leaf_trail", "name": "Leaf Trail", "price": 25, "slot": "trail", "icon": "leaf_trail"},
]

var best_height_m := 0
var fly_coins := 0
var owned: Array = []
var equipped := {"trail": ""}
var settings := {"music": true, "sfx": true, "haptics": true}
var stats := {"runs": 0, "total_m": 0, "powerups": 0, "revives": 0, "play_seconds": 0.0}
## Recent runs for difficulty tuning (spec §13 M6): [{h, cause, t, at}]
var history: Array = []
const HISTORY_MAX := 100


func _ready() -> void:
	load_game()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	if text.strip_edges().is_empty():
		return
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return
	best_height_m = int(data.get("best_height_m", 0))
	fly_coins = int(data.get("fly_coins", 0))
	owned = Array(data.get("owned", []))
	var eq = data.get("equipped", {})
	if typeof(eq) == TYPE_DICTIONARY:
		equipped.merge(eq, true)
	var st = data.get("settings", {})
	if typeof(st) == TYPE_DICTIONARY:
		settings.merge(st, true)
	var sts = data.get("stats", {})
	if typeof(sts) == TYPE_DICTIONARY:
		stats.merge(sts, true)
	var hist = data.get("history", [])
	if typeof(hist) == TYPE_ARRAY:
		history = hist


func save_game() -> void:
	# Write to a temp file and rename so a crash mid-write can't wipe the save.
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save file")
		return
	f.store_string(JSON.stringify({
		"best_height_m": best_height_m,
		"fly_coins": fly_coins,
		"owned": owned,
		"equipped": equipped,
		"settings": settings,
		"stats": stats,
		"history": history,
	}))
	f.close()
	DirAccess.rename_absolute(tmp, SAVE_PATH)


## Banks a finished run. Returns true when it is a new best.
func record_run(height_m: int, coins: int, cause := "", seconds := 0.0) -> bool:
	var is_best := height_m > best_height_m
	if is_best:
		best_height_m = height_m
	fly_coins += coins
	stats.runs = int(stats.runs) + 1
	stats.total_m = int(stats.total_m) + height_m
	stats.play_seconds = float(stats.play_seconds) + seconds
	history.append({"h": height_m, "cause": cause, "t": snappedf(seconds, 0.1), "at": int(Time.get_unix_time_from_system())})
	while history.size() > HISTORY_MAX:
		history.pop_front()
	save_game()
	return is_best


func stat_add(key: String, amount: int) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


## Median height and death-cause counts over recent runs.
func run_summary() -> Dictionary:
	var hs: Array = []
	var causes := {}
	for r in history:
		hs.append(int(r.h))
		causes[r.cause] = int(causes.get(r.cause, 0)) + 1
	hs.sort()
	var median := 0 if hs.is_empty() else int(hs[hs.size() / 2])
	return {"median_m": median, "causes": causes, "runs": hs.size()}


func reset_progress() -> void:
	best_height_m = 0
	fly_coins = 0
	owned = []
	equipped = {"trail": ""}
	stats = {"runs": 0, "total_m": 0, "powerups": 0, "revives": 0, "play_seconds": 0.0}
	history = []
	save_game()


func item(id: String) -> Dictionary:
	for it in SHOP_ITEMS:
		if it.id == id:
			return it
	return {}


func is_owned(id: String) -> bool:
	return owned.has(id)


func is_equipped(id: String) -> bool:
	var it := item(id)
	return not it.is_empty() and equipped.get(it.slot, "") == id


func buy(id: String) -> bool:
	var it := item(id)
	if it.is_empty() or is_owned(id) or fly_coins < it.price:
		return false
	fly_coins -= it.price
	owned.append(id)
	equipped[it.slot] = id
	save_game()
	return true


func toggle_equip(id: String) -> void:
	var it := item(id)
	if it.is_empty() or not is_owned(id):
		return
	equipped[it.slot] = "" if is_equipped(id) else id
	save_game()


func haptic(ms: int) -> void:
	if settings.get("haptics", true) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
