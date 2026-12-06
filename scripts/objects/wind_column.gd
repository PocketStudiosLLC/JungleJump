class_name WindColumn
extends JJObject
## Desert dust devil and Sky Ruins updraft (spec §16.4 #6, #9): a vertical wind
## column. While the spider is in the air inside it, it is lifted up (Spider asks
## game.air_force). No damage.

const HEIGHT := 150.0
const WIDTH := 30.0
const LIFT := 1900.0         # px/s², more than gravity
const MAX_RISE := 560.0

var _parts: Array[AnimatedSprite2D] = []
var _t := 0.0


func _init() -> void:
	kind = Kind.WIND
	local_rect = Rect2(-WIDTH * 0.5, -HEIGHT, WIDTH, HEIGHT + 6.0)


func _ready() -> void:
	z_index = 2
	var devil := Biomes.has_role(biome, "new_dust_devil")
	var role_name := "new_dust_devil" if devil else "new_wind"
	var step := 48.0 if devil else 32.0
	var n := int(ceil(HEIGHT / step))
	for i in n:
		var a := Biomes.anim_sprite(biome, role_name)
		if not devil:
			a.rotation = -PI * 0.5  # streaks point up
		a.position = Vector2(0, -step * 0.5 - i * step)
		a.frame = i % 4
		a.modulate.a = 0.85
		add_child(a)
		_parts.append(a)


func contains(p: Vector2) -> bool:
	return hit_rect().has_point(p)


func lift(v: Vector2) -> Vector2:
	if v.y < -MAX_RISE:
		return Vector2.ZERO
	return Vector2(0, -LIFT)


func _process(delta: float) -> void:
	_t += delta
	for i in _parts.size():
		_parts[i].position.x = sin(_t * 5.0 + i * 1.3) * 2.0
