class_name WallPatch
extends JJObject
## Static wall-mounted patch: spikes (hazard) or slippery moss (effect).


func _init(patch_kind: Kind, wall_side: int) -> void:
	kind = patch_kind
	side = wall_side
	if kind == Kind.SPIKES:
		is_hazard = true
		local_rect = Rect2(0, -15, 14, 30)
	else:
		local_rect = Rect2(-2, -20, 16, 40)


func _ready() -> void:
	var s := Art.sprite("spikes" if kind == Kind.SPIKES else "moss_patch", false)
	s.position = Vector2(-4, -24 if kind == Kind.SPIKES else -22)
	add_child(s)
