class_name FloatingText
extends Label3D
## A short text that rises and fades above a fighter: damage numbers, "Parry!", experience.

const RISE := 1.2  # metres
const TIME := 0.9


## Shows a text at a world position under a parent node; scale: 1 normal, more for big news.
static func spawn(parent: Node, at: Vector3, text_value: String, color: Color, size_scale := 1.0) -> FloatingText:
	var label := FloatingText.new()
	label.text = text_value
	label.modulate = color
	label.font_size = roundi(56 * size_scale)
	label.outline_size = roundi(14 * size_scale)
	label.outline_modulate = Color(0.07, 0.09, 0.16, 0.9)
	label.pixel_size = 0.008
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = false
	label.render_priority = 10
	label.outline_render_priority = 9
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(label)
	label.global_position = at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + RISE, TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, TIME * 0.5).set_delay(TIME * 0.5)
	tween.chain().tween_callback(label.queue_free)
	return label
