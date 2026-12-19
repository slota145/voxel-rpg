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
	# smooth gradients: colours blended between polygon corners (no visible bands)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))
	# a warm glow rising from the bottom: a fan, bright in the middle, clear at the rim
	var centre := Vector2(w * 0.5, h * 1.15)
	var radius := h * 0.95
	var rim := Color(GLOW, 0.0)
	var steps := 48
	for i in steps:
		var a0 := TAU * i / steps
		var a1 := TAU * (i + 1) / steps
		draw_polygon(PackedVector2Array([centre, centre + Vector2(cos(a0), sin(a0)) * radius,
			centre + Vector2(cos(a1), sin(a1)) * radius]), PackedColorArray([Color(GLOW, GLOW.a * 2.2), rim, rim]))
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
