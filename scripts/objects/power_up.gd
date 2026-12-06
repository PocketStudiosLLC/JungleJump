class_name PowerUp
extends JJObject
## Floating pickup. Types: helmet, taxi, slowmo, lantern (spec §4.3), plus the
## Crystal Cave prism (bonus coins, spec §16.4). The taxi icon is the biome's taxi.

const SPRITES := {
	"helmet": "coconut_helmet",
	"taxi": "toucan_taxi",
	"slowmo": "slowmo_fruit",
	"lantern": "firefly_lantern",
}
const COLORS := {
	"helmet": Color("c08a4a"),
	"taxi": Color("ffb347"),
	"slowmo": Color("9a5aff"),
	"lantern": Color("c8ff6a"),
	"prism": Color("ff9cf2"),
}
const PRISM_COINS := 3

var ptype := "helmet"
var _t := 0.0
var _sprite: Node2D


func _init(power_type: String) -> void:
	kind = Kind.POWERUP
	ptype = power_type
	local_rect = Rect2(-11, -11, 22, 22)


func _ready() -> void:
	z_index = 3
	_t = randf() * TAU
	if ptype == "prism":
		_sprite = Biomes.anim_sprite(biome, "new_prism")
	elif ptype == "taxi" and biome != "jungle" and Biomes.has_taxi(biome):
		_sprite = Biomes.anim_sprite(biome, "taxi")
		_sprite.scale = Vector2.ONE * 0.75
	else:
		_sprite = Art.sprite(SPRITES[ptype])
	add_child(_sprite)
	add_child(Glow.make(COLORS[ptype], 0.8, 0.6))


func _process(delta: float) -> void:
	_t += delta
	_sprite.position.y = sin(_t * 3.0) * 2.5
	var base := 0.75 if ptype == "taxi" and _sprite is AnimatedSprite2D else 1.0
	_sprite.scale = Vector2.ONE * base * (1.0 + 0.06 * sin(_t * 6.0))


func collect() -> void:
	active = false
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.8, 1.8), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)
