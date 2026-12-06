class_name JJObject
extends Node2D
## Base for everything the spider can touch. Wall-mounted objects are authored for
## the LEFT wall (origin = trunk inner face) and mirrored when side == 1.

enum Kind { SPIKES, MOSS, FUNGUS, BRANCH, VINE, DROP, ROBIN, SNAKE, SPORE_SHROOM, SPORE, HIVE, BEE,
	CRUMBLE, HORNBILL, MONKEY, POWERUP, BEAM, LIGHTNING, WIND, BOSS }

const KIND_NAMES := ["spikes", "moss", "fungus", "branch", "vine", "falling object", "robin", "snake",
	"spore mushroom", "spore", "bee hive", "bees", "crumbling bark", "hornbill", "rival monkey", "power-up", "light beam", "lightning", "wind", "boss"]

var kind: Kind
var active := true
var side := 0               # -1 left wall, 1 right wall, 0 free-floating
var is_hazard := false
var local_rect := Rect2()   # hit box in left-wall local space
var game: Node
var biome := "jungle"       # whose art this object wears (spec §16.3)
var role := ""              # biome role it fills, for the death-cause name


func _enter_tree() -> void:
	if side == 1:
		scale.x = -1.0


## Name shown as the death cause ("" = the generic kind name).
func cause_name() -> String:
	return Biomes.cause_name(biome, role) if role != "" else ""


## Hazard-time delta: Slow-Mo Fruit scales this down.
func hz(delta: float) -> float:
	return delta * game.hazard_scale if game else delta


func on_screen(margin := 0.0) -> bool:
	return game and global_position.y > game.cam_top() - margin and global_position.y < game.cam_bottom() + margin


func to_world(p: Vector2) -> Vector2:
	return global_position + Vector2(-p.x if side == 1 else p.x, p.y)


func hit_rect() -> Rect2:
	var r := local_rect
	if side == 1:
		r.position.x = -r.position.x - r.size.x
	return Rect2(global_position + r.position, r.size)


func overlaps(r: Rect2) -> bool:
	return active and hit_rect().intersects(r)


# Hooks for hang-able helpers.
func grab_distance(_p: Vector2) -> float: return 0.0
func hang_point(_d: float) -> Vector2: return global_position
func on_grab() -> void: pass
func on_release() -> void: pass
func set_stress(_s: float) -> void: pass
func set_pull(_v: Vector2) -> void: pass
func snap() -> void: pass
