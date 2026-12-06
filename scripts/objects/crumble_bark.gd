class_name CrumbleBark
extends JJObject
## A bark section that cracks and falls away 0.5 s after the spider lands on it.
## Once gone, that stretch of wall can't be clung to.

enum S { SOLID, CRACKING, GONE }

const CRACK_TIME := 0.5
const HALF_H := 24.0
var state := S.SOLID
var _timer := 0.0
var _sprite: Sprite2D


func _init(wall_side: int) -> void:
	kind = Kind.CRUMBLE
	side = wall_side
	local_rect = Rect2(-8, -HALF_H, 30, HALF_H * 2.0)


func _ready() -> void:
	z_index = 1
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture = Biomes.tex(biome, "crumble")
	_sprite.position = Vector2(-48, -HALF_H)
	add_child(_sprite)


func _draw() -> void:
	if state != S.GONE:
		return
	draw_rect(Rect2(-48, -HALF_H, 48, HALF_H * 2.0), Color("04050a"))
	for i in 6:
		var y := -HALF_H + i * 8.0
		draw_rect(Rect2(-3 - (i % 3) * 2, y, 3 + (i % 3) * 2, 8), Color("1c1d29"))


## True while the spider is clinging to it (starts the crack timer).
func step_on() -> void:
	if state == S.SOLID:
		state = S.CRACKING
		_timer = CRACK_TIME
		Fx.spawn(game.world, "jump_dust", to_world(Vector2(4, 0)), 16)
		Audio.sfx("crumble")


func blocks(r: Rect2) -> bool:
	if state != S.GONE:
		return false
	var top := global_position.y - HALF_H
	return r.end.y > top + 4.0 and r.position.y < top + HALF_H * 2.0 - 4.0


func _physics_process(delta: float) -> void:
	if state != S.CRACKING:
		return
	_timer -= delta
	_sprite.position = Vector2(-48 + randf_range(-1, 1), -HALF_H + randf_range(-0.5, 0.5))
	if _timer <= 0.0:
		state = S.GONE
		queue_redraw()
		var falling := _sprite
		_sprite = null
		var tw := falling.create_tween()
		tw.tween_property(falling, "position:y", falling.position.y + 120.0, 0.6).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(falling, "rotation", 0.5, 0.6)
		tw.parallel().tween_property(falling, "modulate:a", 0.0, 0.6)
		tw.tween_callback(falling.queue_free)
