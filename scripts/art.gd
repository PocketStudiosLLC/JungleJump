class_name Art
extends RefCounted
## Sprite lookup by file name. The Pixelorama agent owns these files; re-exporting
## a PNG under the same name updates the game with no code change.

const PIXEL_DIR := "res://assets/pixel/"
const SPIDER_PATH := "res://spider/spider_velvet_pixel.png"
const ANIM_DIR := "res://assets/pixel/anim/"
const SPIDER_ANIMS := "spider_anim.json"
const FX_ANIMS := "fx_anim.json"

static var _cache := {}
static var _frames := {}


static func tex(sprite_name: String) -> Texture2D:
	return load_path(PIXEL_DIR + sprite_name + ".png")


static func spider() -> Texture2D:
	return load_path(SPIDER_PATH)


static func load_path(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		# Not imported yet (fresh art drop): read the PNG directly.
		var img := Image.load_from_file(path)
		if img:
			t = ImageTexture.create_from_image(img)
	if t == null:
		push_warning("Missing sprite: %s" % path)
		var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		img.fill(Color.MAGENTA)
		t = ImageTexture.create_from_image(img)
	_cache[path] = t
	return t


static func sprite(sprite_name: String, centered := true) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex(sprite_name)
	s.centered = centered
	return s


## Builds SpriteFrames from one of the art agent's anim JSON files
## ({frame_size, animations: [{name, count, fps, loop, strip}]}).
## Falls back to a single still frame per name if the JSON is missing.
static func sprite_frames(json_name: String, fallback: Texture2D = null) -> SpriteFrames:
	if _frames.has(json_name):
		return _frames[json_name]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var path := ANIM_DIR + json_name
	var data = null
	if FileAccess.file_exists(path):
		data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) == TYPE_DICTIONARY:
		var fw: int = int(data.frame_size[0])
		var fh: int = int(data.frame_size[1])
		for a in data.animations:
			var strip := load_path(ANIM_DIR + String(a.strip))
			sf.add_animation(a.name)
			sf.set_animation_loop(a.name, bool(a.loop))
			sf.set_animation_speed(a.name, float(a.fps))
			for i in int(a.count):
				var at := AtlasTexture.new()
				at.atlas = strip
				at.region = Rect2(i * fw, 0, fw, fh)
				sf.add_frame(a.name, at)
	else:
		push_warning("Missing anim json: %s" % path)
	if fallback and not sf.has_animation("idle"):
		sf.add_animation("idle")
		sf.add_frame("idle", fallback)
	_frames[json_name] = sf
	return sf


static func spider_frames() -> SpriteFrames:
	return sprite_frames(SPIDER_ANIMS, spider())


static func fx_frames() -> SpriteFrames:
	return sprite_frames(FX_ANIMS)


static func anim_tex(file_name: String) -> Texture2D:
	return load_path(ANIM_DIR + file_name)
