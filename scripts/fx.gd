class_name Fx
extends AnimatedSprite2D
## One-shot or looping FX from fx_anim.json. One-shots free themselves.


static func spawn(parent: Node, anim: String, pos: Vector2, z := 15, flip := false, scale_by := 1.0) -> Fx:
	var f := Fx.new()
	f.sprite_frames = Art.fx_frames()
	if not f.sprite_frames.has_animation(anim):
		f.queue_free()
		return null
	f.position = pos
	f.z_index = z
	f.flip_h = flip
	f.scale = Vector2.ONE * scale_by
	parent.add_child(f)
	f.play(anim)
	if not f.sprite_frames.get_animation_loop(anim):
		f.animation_finished.connect(f.queue_free)
	return f
