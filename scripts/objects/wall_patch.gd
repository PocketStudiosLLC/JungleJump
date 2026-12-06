class_name WallPatch
extends JJObject
## Static wall-mounted patch: spikes (hazard, role "wall_spike") or slippery moss
## (effect, role "slick"). In Hive Hollow the slick is sticky honey instead (spec §16.4).

var sticky := false


func _init(patch_kind: Kind, wall_side: int) -> void:
	kind = patch_kind
	side = wall_side
	if kind == Kind.SPIKES:
		is_hazard = true
		local_rect = Rect2(0, -15, 14, 30)
	else:
		local_rect = Rect2(-2, -20, 16, 40)


func _ready() -> void:
	sticky = kind == Kind.MOSS and biome == "hive"
	var s := Sprite2D.new()
	s.centered = false
	s.texture = Biomes.tex(biome, "wall_spike" if kind == Kind.SPIKES else "slick")
	s.position = Vector2(-4, -24 if kind == Kind.SPIKES else -22)
	add_child(s)
