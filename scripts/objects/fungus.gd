class_name Fungus
extends JJObject
## Shelf mushroom (role "bounce"): touching it bounces the spider up and away from
## the wall. The Mushroom Forest puffball variant launches it nearly straight up.

const COOLDOWN := 0.3
const BOUNCE_MULT := {"mushroom": 1.08, "crystal": 1.12}
var puff := false
var _cooldown := 0.0
var _sprite: Node2D


func _init(wall_side: int, is_puffball := false) -> void:
	kind = Kind.FUNGUS
	side = wall_side
	puff = is_puffball
	local_rect = Rect2(0, -15, 28, 20) if puff else Rect2(0, -13, 34, 16)


func _ready() -> void:
	if puff:
		var a := Biomes.anim_sprite(biome, "new_puffball")
		a.centered = false
		a.position = Vector2(-4, -22)
		_sprite = a
	else:
		var s := Sprite2D.new()
		s.texture = Biomes.tex(biome, "bounce")
		s.centered = false
		s.position = Vector2(-6, -13)
		_sprite = s
	add_child(_sprite)
	var glow := Color("5ff2c8") if biome == "jungle" else Biomes.glow_color(biome)
	add_child(Glow.make(glow, 0.7, 1.1, Vector2(16, -4)))


func bounce_velocity() -> Vector2:
	if puff:
		return Vector2(-side * 180.0, -760.0)
	var v := Tuning.BOUNCE_V * float(BOUNCE_MULT.get(biome, 1.0))
	return Vector2(-side * v.x, v.y)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func try_bounce() -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = COOLDOWN
	if puff and _sprite is AnimatedSprite2D:
		var a := _sprite as AnimatedSprite2D
		if a.sprite_frames.has_animation("puff"):
			a.play("puff")
			a.animation_finished.connect(func(): a.play("idle"), CONNECT_ONE_SHOT)
	var tw := create_tween()
	tw.tween_property(self, "scale:y", 0.6, 0.06)
	tw.tween_property(self, "scale:y", 1.15, 0.08)
	tw.tween_property(self, "scale:y", 1.0, 0.08)
	return true
