class_name Lightning
extends JJObject
## Storm Cliffs NEW mechanic (spec §16.4 #8) and the Thunderbird's attack: a spark
## crawls down the strike column (~1 s), then the bolt strikes the whole column
## and the screen flashes.

enum P { WAIT, WARN, STRIKE }

const WARN_TIME := 1.0
const STRIKE_TIME := 0.3
const WIDTH := 14.0
var strike_x := 120.0
var trigger_y := 0.0
var warn_time := WARN_TIME
var _p := P.WAIT
var _timer := 0.0
var _spark: AnimatedSprite2D
var _bolt: AnimatedSprite2D


func _init(x: float, trig_y: float, mult: float) -> void:
	kind = Kind.LIGHTNING
	is_hazard = true
	active = false
	strike_x = x
	trigger_y = trig_y
	warn_time = WARN_TIME / sqrt(mult)


## Skip the wait (boss calls it at the spider's X).
func start_now() -> void:
	_begin_warn()


func _ready() -> void:
	z_index = 4
	position = Vector2(strike_x, trigger_y)
	_spark = Biomes.anim_sprite(biome, "new_lightning_spark")
	_spark.visible = false
	add_child(_spark)
	_bolt = Biomes.anim_sprite(biome, "new_lightning", "strike")
	_bolt.centered = false
	_bolt.visible = false
	_bolt.stop()
	add_child(_bolt)
	if _p == P.WARN:
		_spark.visible = true


func _begin_warn() -> void:
	_p = P.WARN
	_timer = warn_time
	if _spark:
		_spark.visible = true
	Audio.sfx("warn", -4.0)


func _physics_process(delta: float) -> void:
	delta = hz(delta)
	var vh: float = game.view_size().y
	match _p:
		P.WAIT:
			if game.cam_top() < trigger_y:
				_begin_warn()
		P.WARN:
			_timer -= delta
			position = Vector2(strike_x, game.cam_top())
			_spark.position = Vector2(0, vh * (1.0 - _timer / warn_time))
			if _timer <= 0.0:
				_p = P.STRIKE
				_timer = STRIKE_TIME
				_spark.visible = false
				_bolt.visible = true
				var fh := 128.0
				var ft := _bolt.sprite_frames.get_frame_texture(_bolt.animation, 0)
				if ft:
					fh = ft.get_height()
					_bolt.position = Vector2(-ft.get_width() * 0.5, 0)
				_bolt.scale.y = vh / fh
				_bolt.play("strike")
				active = true
				local_rect = Rect2(-WIDTH * 0.5, 0, WIDTH, vh)
				game.flash(0.45)
				game.shake = maxf(game.shake, 3.0)
				Audio.sfx("crumble", 2.0)
		P.STRIKE:
			_timer -= delta
			position = Vector2(strike_x, game.cam_top())
			if _timer <= 0.0:
				queue_free()
	queue_redraw()


func _draw() -> void:
	if _p == P.WARN:
		var vh: float = game.view_size().y
		var a := 0.12 + 0.1 * sin(_timer * 25.0)
		draw_rect(Rect2(-WIDTH * 0.5, 0, WIDTH, vh), Color(0.8, 0.9, 1.0, a))
