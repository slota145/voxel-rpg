class_name Telegraph
extends Node3D
## The warning of an enemy attack (GDD 7): a red area on the ground that fills up until the hit comes.
## A circle (leaps, slams) or a line ahead (charges, along -Z). Drawn with decals, so it lies on the terraces;
## characters are on render layer 2, which the decals skip.

const COLOR := Color(1.0, 0.22, 0.12)
## Render layers the warning is drawn on (the terrain and places, not characters).
const LAYERS := 1
const DEPTH := 8.0

static var _textures: Dictionary = {}

var _outline := Decal.new()
var _fill := Decal.new()
var _line := false
var _size := Vector2.ONE  # metres: circle diameter or line width, x; length, y


func _init() -> void:
	for d: Decal in [_outline, _fill]:
		d.cull_mask = LAYERS
		d.modulate = COLOR
		d.upper_fade = 0.15
		d.lower_fade = 0.15
		d.albedo_mix = 1.0
		add_child(d)


## A circle of a radius (m) around this node.
func setup_circle(radius: float) -> void:
	_line = false
	_size = Vector2(radius * 2.0, radius * 2.0)
	_outline.texture_albedo = _texture("circle_outline")
	_fill.texture_albedo = _texture("circle_fill")
	_outline.size = Vector3(_size.x, DEPTH, _size.y)
	set_progress(0.0)


## A line of a length and half-width (m) starting here and going along -Z.
func setup_line(length: float, half_width: float) -> void:
	_line = true
	_size = Vector2(half_width * 2.0, length)
	_outline.texture_albedo = _texture("line_outline")
	_fill.texture_albedo = _texture("line_fill")
	_outline.size = Vector3(_size.x, DEPTH, _size.y)
	_outline.position = Vector3(0, 0, -length * 0.5)
	set_progress(0.0)


## How full the warning is (0..1): the hit comes at 1.
func set_progress(value: float) -> void:
	var p := clampf(value, 0.02, 1.0)
	if _line:
		_fill.size = Vector3(_size.x, DEPTH, _size.y * p)
		_fill.position = Vector3(0, 0, -_size.y * p * 0.5)
	else:
		_fill.size = Vector3(_size.x * p, DEPTH, _size.y * p)
	_fill.modulate = Color(1.0, 0.12, 0.05, 0.55 + 0.4 * p)


func is_line() -> bool:
	return _line


static func _texture(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var a := 0.0
			if kind.begins_with("circle"):
				var d := Vector2(x - c, y - c).length() / c
				if kind == "circle_fill":
					a = 0.55 if d <= 1.0 else 0.0
				else:
					a = 1.0 if d <= 1.0 and d > 0.88 else (0.18 if d <= 0.88 else 0.0)
			else:
				var edge := mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
				if kind == "line_fill":
					a = 0.55
				else:
					a = 1.0 if edge < 4 else 0.18
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	return tex
