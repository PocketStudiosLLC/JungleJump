class_name Walls
extends Node2D
## Two tiled walls that follow the camera. Only the inner edge is on screen.
## With a Biomes table, each 96 px row uses the biome wall at its height; the row
## holding a biome seam uses the art agent's transition tile, and a gateway clump
## sits on both walls at the seam (spec §16.5).

const TILE_W := 48.0
const TILE_H := 96.0
const TILES_OUT := 4  # extra width so wide screens still see the wall

var biomes: Biomes
var start_y := 0.0
var _rows: Array = []        # [left Sprite2D, right Sprite2D]
var _gates: Array = []       # [left Sprite2D, right Sprite2D]
var _bark: Texture2D


func _init(b: Biomes = null, origin_y := 0.0) -> void:
	biomes = b
	start_y = origin_y


func _ready() -> void:
	z_index = 5
	_bark = Art.tex("bark_wall_tile")


func _make(flip: bool) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_rect = Rect2(0, 0, TILE_W * TILES_OUT, TILE_H)
	s.flip_h = flip
	add_child(s)
	return s


func _height(y: float) -> float:
	return (start_y - y) / Tuning.PX_PER_M


func _row_tex(y_top: float) -> Array:
	if biomes == null:
		return [_bark, -1.0]
	var h_hi := _height(y_top)
	var h_lo := _height(y_top + TILE_H)
	var seam := floorf(h_hi / Biomes.LEN_M) * Biomes.LEN_M
	var id := biomes.id_at(maxf((h_hi + h_lo) * 0.5, 0.0))
	if seam > 0.0 and h_lo < seam and h_hi >= seam:
		var above := biomes.id_at(seam + 1.0)
		var t := Biomes.tex(above, "wall_transition") if Biomes.has_role(above, "wall_transition") else Biomes.tex(above, "wall")
		return [t, start_y - seam * Tuning.PX_PER_M]
	return [Biomes.tex(id, "wall"), -1.0]


func follow(cam_top: float, view_h: float) -> void:
	var top := floorf(cam_top / TILE_H) * TILE_H - TILE_H
	var count := int(ceil(view_h / TILE_H)) + 4
	while _rows.size() < count:
		_rows.append([_make(false), _make(true)])
	var gate_i := 0
	for i in _rows.size():
		var pair: Array = _rows[i]
		var y := top + i * TILE_H
		var info := _row_tex(y)
		for k in 2:
			var s: Sprite2D = pair[k]
			s.visible = i < count
			s.texture = info[0]
			s.position = Vector2(Tuning.WALL_L - TILE_W * TILES_OUT if k == 0 else Tuning.WALL_R, y)
		if info[1] >= 0.0 and i < count:
			_place_gate(gate_i, info[1])
			gate_i += 1
	for j in range(gate_i, _gates.size()):
		_gates[j][0].visible = false
		_gates[j][1].visible = false


func _place_gate(i: int, seam_y: float) -> void:
	var above := biomes.id_at(_height(seam_y) + 1.0)
	if not Biomes.has_role(above, "gateway"):
		return
	while _gates.size() <= i:
		var l := Sprite2D.new()
		var r := Sprite2D.new()
		r.flip_h = true
		for s in [l, r]:
			s.z_index = 1
			add_child(s)
		_gates.append([l, r])
	var t := Biomes.tex(above, "gateway")
	var pair: Array = _gates[i]
	for k in 2:
		var s: Sprite2D = pair[k]
		s.texture = t
		s.visible = true
		s.position = Vector2(Tuning.WALL_L + 16.0 if k == 0 else Tuning.WALL_R - 16.0, seam_y)
