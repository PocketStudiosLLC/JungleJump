class_name BiomeBoss
extends JJObject
## One boss per biome (spec §16.6), ~20 s at the top of the screen like the Rival
## Monkey. Behaviour comes from Biomes.BOSSES: a movement style and a list of
## attacks it cycles through. Each attack plays the art's "windup" then "attack".
##   drop    - throws its projectile at the spider's X (falling-object warning)
##   spit    - spits a spore at the spider
##   lane    - telegraphed column down one lane (tongue, beam, tail)
##   summon  - guard swarm (chasers) or patrolling bats
##   lightning - calls a lightning strike at the spider's X
##   burst   - Sand Worm: bursts out of a wall across the gap at the spider's height
##   gust    - Moon Moth: pushes mid-air jumps sideways and sheds meteors

signal finished

enum P { ENTER, ACTIVE, EXIT }

const DURATION := 20.0
const HANG_Y := 52.0
const WINDUP := 0.6
const BURST_REACH := 150.0

var id := "mushroom"
var cfg: Dictionary = {}
var encounter := 0
var interval := 2.4
var warn_time := 0.8
var _p := P.ENTER
var _t := 0.0
var _attack_timer := 1.6
var _attack_i := 0
var _offset_y := -70.0
var _winding := false
var _sprite: AnimatedSprite2D
var _size := Vector2(64, 56)
# Sand worm
var _burst_t := -1.0
var _burst_side := -1
var _burst_y := 0.0


func _init(biome_id: String, encounter_index: int) -> void:
	kind = Kind.BOSS
	is_hazard = true
	id = biome_id
	biome = biome_id
	role = "boss"
	cfg = Biomes.BOSSES.get(id, {"move": "sway", "attacks": ["drop"]})
	encounter = encounter_index
	interval = maxf(1.0, 2.4 * pow(0.88, encounter))
	warn_time = maxf(0.5, 0.8 * pow(0.93, encounter))


func _ready() -> void:
	z_index = 4
	_sprite = Biomes.anim_sprite(id, "boss")
	var ft := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
	if ft:
		_size = ft.get_size()
	add_child(_sprite)
	add_child(Glow.make(Biomes.glow_color(id), 0.5, 1.4))
	local_rect = Rect2(-_size * 0.3, _size * 0.6)
	if _wall_mode():
		active = false
		_sprite.visible = false
		_sprite.centered = false
		_offset_y = HANG_Y
		_p = P.ACTIVE
	else:
		position = Vector2(Tuning.WORLD_W * 0.5, game.cam_top() + _offset_y)
	Audio.sfx("hoot", -2.0)


func _wall_mode() -> bool:
	return cfg.get("move", "sway") == "wall"


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	_t += delta
	match _p:
		P.ENTER:
			_offset_y = move_toward(_offset_y, HANG_Y, 90.0 * delta)
			if _offset_y >= HANG_Y:
				_p = P.ACTIVE
				_t = 0.0
		P.ACTIVE:
			_attack_timer -= delta
			if not _winding and _attack_timer <= WINDUP:
				_winding = true
				_play("windup")
			if _attack_timer <= 0.0:
				_attack()
				_winding = false
				_attack_timer = interval
			if _t >= DURATION and _burst_t < 0.0:
				_p = P.EXIT
				Audio.sfx("hoot", -2.0)
		P.EXIT:
			_offset_y -= 120.0 * delta
			if _offset_y < -90.0 or _wall_mode():
				finished.emit()
				queue_free()
				return
	if _wall_mode():
		_update_burst(delta)
	else:
		_move()


func _move() -> void:
	var gap := Tuning.WALL_R - Tuning.WALL_L
	var mid := Tuning.WORLD_W * 0.5
	var x := mid
	var y := _offset_y
	match cfg.get("move", "sway"):
		"eight":
			x += sin(_t * 1.1) * gap * 0.34
			y += sin(_t * 2.2) * 26.0
		"weave":
			x += sin(_t * 1.4) * gap * 0.38
			y += sin(_t * 2.8) * 10.0
		_:
			x += sin(_t * 0.9) * gap * 0.32
			_sprite.position.y = sin(_t * 3.0) * 1.5
	position = Vector2(x, game.cam_top() + y)
	_sprite.flip_h = cos(_t * 0.9) < 0.0 and cfg.get("move", "sway") != "sway"


func _play(anim: String) -> void:
	if _sprite.sprite_frames.has_animation(anim):
		_sprite.play(anim)


func _back_to_idle(after: float) -> void:
	var tw := create_tween()
	tw.tween_interval(after)
	tw.tween_callback(func():
		if is_instance_valid(_sprite) and _burst_t < 0.0:
			_play("idle"))


func _player_x() -> float:
	var sp: Node2D = game.player
	return clampf(sp.position.x, Tuning.WALL_L + 10.0, Tuning.WALL_R - 10.0)


func _attack() -> void:
	var list: Array = cfg.get("attacks", ["drop"])
	var a: String = list[_attack_i % list.size()]
	_attack_i += 1
	_play("attack")
	_back_to_idle(0.45)
	var mult := 1.0 + encounter * 0.15
	match a:
		"drop":
			var d := DropHazard.new(_player_x(), game.cam_top(), mult, "biome")
			d.biome = id
			d.role = "boss"
			if cfg.has("proj"):
				d.tex_override = Biomes.tex(id, cfg.proj)
			game.add_object(d)
			d.start_warn(warn_time)
			Audio.sfx("throw")
		"spit":
			var sp: Node2D = game.player
			var dir := (sp.position - global_position).normalized()
			var s := Spore.new(dir * 95.0 * mult)
			s.position = global_position + Vector2(0, _size.y * 0.3)
			s.role = "boss"
			s.biome = "jungle"
			game.add_object(s)
			Audio.sfx("spore")
		"lane":
			var l := LaneStrike.new(_player_x(), HANG_Y + _size.y * 0.3, warn_time)
			l.biome = id
			l.role = "boss"
			if cfg.has("lane_tile"):
				l.tile = Biomes.tex(id, cfg.lane_tile)
				l.rotate_tile = bool(cfg.get("lane_rotate", false))
			l.color = Biomes.glow_color(id)
			game.add_object(l)
			Audio.sfx("warn", -4.0)
		"summon":
			_summon(mult)
		"lightning":
			var z := Lightning.new(_player_x(), game.cam_top(), mult)
			z.biome = "storm" if Biomes.has_role(id, "new_lightning") == false else id
			z.role = "boss"
			game.add_object(z)
			z.start_now()
		"gust":
			var dir := -1.0 if randf() < 0.5 else 1.0
			game.start_gust(dir, 1.6, 300.0)
			for i in 2:
				var d := DropHazard.new(clampf(_player_x() + (i * 2 - 1) * 40.0, Tuning.WALL_L + 10.0, Tuning.WALL_R - 10.0), game.cam_top(), mult, "biome")
				d.biome = id
				d.role = "boss"
				game.add_object(d)
				d.start_warn(warn_time + i * 0.25)
			Audio.sfx("flap")
		"burst":
			_start_burst()


func _summon(mult: float) -> void:
	Audio.sfx("buzz")
	if Biomes.has_role(id, "swarm_unit"):
		for i in 3 + mini(encounter, 2):
			var b := Bee.new(mult, i)
			b.biome = id
			b.role = "boss"
			b.position = global_position + Vector2(randf_range(-10, 10), 10)
			game.add_object(b)
	else:
		for i in 2:
			var r := Robin.new(true, mult)
			r.biome = id
			r.role = "boss"
			r.position = Vector2(global_position.x, global_position.y + 70.0 + i * 70.0)
			game.add_object(r)


# ---------------------------------------------------------------- sand worm

func _start_burst() -> void:
	var sp: Spider = game.player
	_burst_side = sp.side if sp.state == Spider.State.CLING else (-1 if sp.position.x < Tuning.WORLD_W * 0.5 else 1)
	var lo: float = game.cam_top() + 60.0
	var hi: float = game.cam_bottom() - 40.0
	_burst_y = clampf(sp.position.y, lo, hi)
	_burst_t = 0.0
	side = _burst_side
	position = Vector2(Tuning.WALL_L if side < 0 else Tuning.WALL_R, _burst_y)
	_sprite.visible = true
	_sprite.scale = Vector2(2.0 * -side, 2.0)
	_sprite.position = Vector2(0, -_size.y)
	_play("windup")
	game.shake = maxf(game.shake, 2.0)
	Audio.sfx("crumble")


func _update_burst(delta: float) -> void:
	if _burst_t < 0.0:
		return
	_burst_t += delta
	var tell := 0.8 * warn_time / 0.8
	if _burst_t < tell:
		_sprite.position.x = randf_range(-1, 1)
		return
	if _burst_t - delta < tell:
		_play("attack")
		active = true
		Audio.sfx("hiss")
	var out := clampf((_burst_t - tell) / 0.15, 0.0, 1.0)
	local_rect = Rect2(0, -14, BURST_REACH * out, 28)
	if _burst_t > tell + 0.9:
		active = false
		_sprite.visible = false
		_burst_t = -1.0
		_play("idle")
