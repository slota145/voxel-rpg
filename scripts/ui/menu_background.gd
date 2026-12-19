class_name MenuBackground
extends ColorRect
## Background of the menu screens: a night-blue gradient with a warm glow low on the screen and slowly
## drifting, glowing blocks (the game's voxel motif). Drawn in code; the ColorRect colour is the base.

const TOP := Color(0.1, 0.13, 0.3)
const BOTTOM := Color(0.05, 0.06, 0.13)
const GLOW := Color(1.0, 0.65, 0.3, 0.1)
const BLOCKS := 26
const BLOCK_COLORS: Array[Color] = [Color(0.45, 0.75, 1.0), Color(1.0, 0.8, 0.35), Color(0.6, 0.95, 0.5), Color(0.85, 0.55, 1.0)]

var _blocks: Array[Dictionary] = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in BLOCKS:
		_blocks.append({"x": rng.randf(), "y": rng.randf(), "size": rng.randf_range(6.0, 22.0),
			"speed": rng.randf_range(0.006, 0.02), "spin": rng.randf_range(-0.4, 0.4), "phase": rng.randf() * TAU,
			"color": BLOCK_COLORS[rng.randi() % BLOCK_COLORS.size()]})


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var bands := 24
	for i in bands:
		var a := float(i) / bands
		draw_rect(Rect2(0, h * a, w, h / bands + 1.0), TOP.lerp(BOTTOM, a))
	# a warm glow rising from the bottom
	for i in 8:
		var r := h * (0.25 + i * 0.09)
		draw_circle(Vector2(w * 0.5, h * 1.15), r, Color(GLOW, GLOW.a * (1.0 - i / 8.0) * 0.5))
	for b: Dictionary in _blocks:
		var y := fposmod(float(b.y) - _t * float(b.speed), 1.0)
		var x := float(b.x) + sin(_t * 0.3 + float(b.phase)) * 0.01
		var s := float(b.size)
		var fade := sin(y * PI)
		var c: Color = b.color
		draw_set_transform(Vector2(x * w, y * h), _t * float(b.spin) + float(b.phase), Vector2.ONE)
		draw_rect(Rect2(-s, -s, s * 2.0, s * 2.0), Color(c, 0.05 * fade))
		draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), Color(c, 0.16 * fade))
	draw_set_transform(Vector2.ZERO)
