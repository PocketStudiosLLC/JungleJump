class_name Fungus
extends JJObject
## Shelf mushroom: touching it bounces the spider up and away from the wall.

const COOLDOWN := 0.3
var _cooldown := 0.0
var _sprite: Sprite2D


func _init(wall_side: int) -> void:
	kind = Kind.FUNGUS
	side = wall_side
	local_rect = Rect2(0, -13, 34, 16)


func _ready() -> void:
	_sprite = Art.sprite("bounce_fungus", false)
	_sprite.position = Vector2(-6, -13)
	add_child(_sprite)
	add_child(Glow.make(Color("5ff2c8"), 0.7, 1.1, Vector2(16, -4)))


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func try_bounce() -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = COOLDOWN
	var tw := create_tween()
	tw.tween_property(self, "scale:y", 0.6, 0.06)
	tw.tween_property(self, "scale:y", 1.15, 0.08)
	tw.tween_property(self, "scale:y", 1.0, 0.08)
	return true
