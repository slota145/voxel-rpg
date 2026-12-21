class_name EnchantIcons
extends RefCounted
## Enchant and set bonus pictures, drawn in code from simple shapes (placeholders until painted icons come): a
## badge in the enchant's colour with a pictogram of what it does (a bolt, a flame, a flower...). Shapes are made
## for a 64 px square around its middle and scaled to the rect.

const OUTLINE := Color(0.05, 0.06, 0.1)
const WHITE := Color(1.0, 0.98, 0.92)
const BLOOD := Color(0.86, 0.1, 0.14)
const FLAME := Color(1.0, 0.45, 0.1)
const FLAME_CORE := Color(1.0, 0.86, 0.35)
const ICE := Color(0.72, 0.92, 1.0)
const LEAF := Color(0.4, 0.85, 0.3)
const BARK := Color(0.45, 0.3, 0.18)
const STEEL := Color(0.82, 0.86, 0.92)
const STONE := Color(0.62, 0.6, 0.58)
const STONE_DARK := Color(0.38, 0.35, 0.33)
const GOLD := Color(1.0, 0.84, 0.4)


## The badge behind a picture: a dark square in the colour with a soft glow in the middle and a coloured edge.
static func badge(canvas: CanvasItem, rect: Rect2, color: Color, dim := false) -> void:
	var c := rect.get_center()
	var base := color.darkened(0.72)
	canvas.draw_rect(rect, base)
	var r := rect.size.x * 0.5
	for i in 4:
		canvas.draw_circle(c, r * (0.95 - 0.2 * i), Color(color, 0.08 + 0.04 * i))
	canvas.draw_rect(rect.grow(-1.5), color.darkened(0.15) if not dim else Color(color, 0.4), false, 3.0)
	if dim:
		canvas.draw_rect(rect, Color(0, 0, 0, 0.45))


## An enchant's picture (with its badge).
static func draw_enchant(canvas: CanvasItem, e: Enchant, rect: Rect2, dim := false) -> void:
	badge(canvas, rect, e.color, dim)
	var fg := e.color.lightened(0.45)
	_begin(canvas, rect)
	match e.effect:
		Enchant.Effect.SHOCKWAVE:
			for i in 3:
				canvas.draw_arc(Vector2(0, 14), 10.0 + 8.0 * i, PI * 1.1, PI * 1.9, 12, Color(fg, 1.0 - 0.25 * i), 3.0)
			_rect(canvas, Rect2(-3, -24, 6, 22), Color(0.55, 0.36, 0.2))
			_rect(canvas, Rect2(-12, -6, 24, 12), STEEL)
			canvas.draw_line(Vector2(-22, 18), Vector2(22, 18), fg, 3.0)
		Enchant.Effect.LIGHTNING:
			var pts := PackedVector2Array([Vector2(-22, -16), Vector2(-6, -2), Vector2(-10, 4), Vector2(8, 14), Vector2(4, 4), Vector2(20, 18)])
			_bolt(canvas, pts, fg)
			for p: Vector2 in [Vector2(-22, -16), Vector2(8, 14), Vector2(20, 18)]:
				_dot(canvas, p, 5.0, WHITE)
		Enchant.Effect.PHANTOM_AXE:
			canvas.draw_arc(Vector2.ZERO, 22.0, -PI * 0.2, PI * 1.3, 20, Color(fg, 0.8), 3.0)
			_arrow_head(canvas, Vector2(22, 0).rotated(PI * 1.3), PI * 1.3 + PI / 2.0, fg)
			_rect(canvas, Rect2(-2, -14, 4, 28), Color(fg, 0.7))
			_poly(canvas, PackedVector2Array([Vector2(2, -14), Vector2(14, -18), Vector2(15, -2), Vector2(2, -5)]), Color(fg, 0.85))
		Enchant.Effect.STORM_RING:
			canvas.draw_arc(Vector2.ZERO, 18.0, 0, TAU, 28, OUTLINE, 7.0)
			canvas.draw_arc(Vector2.ZERO, 18.0, 0, TAU, 28, fg, 4.0)
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4.0
				var o := Vector2.from_angle(a)
				_bolt(canvas, PackedVector2Array([o * 8, o * 13 + o.orthogonal() * 3, o * 17, o * 24 + o.orthogonal() * 3]), WHITE, 2.0)
			_dot(canvas, Vector2.ZERO, 5.0, WHITE)
		Enchant.Effect.SKY_BOLT:
			_cloud(canvas, Vector2(0, -12), Color(0.5, 0.56, 0.7))
			_bolt(canvas, PackedVector2Array([Vector2(2, -4), Vector2(-6, 8), Vector2(2, 8), Vector2(-4, 24)]), fg, 4.0)
		Enchant.Effect.IGNITE:
			_flame(canvas, Vector2(0, 4), 1.0)
		Enchant.Effect.PHOENIX:
			var bird := PackedVector2Array([Vector2(0, 6), Vector2(-24, -12), Vector2(-12, -4), Vector2(-16, -20),
				Vector2(-4, -6), Vector2(0, -14), Vector2(4, -6), Vector2(16, -20), Vector2(12, -4), Vector2(24, -12)])
			_poly(canvas, bird, FLAME)
			_poly(canvas, PackedVector2Array([Vector2(-6, 4), Vector2(6, 4), Vector2(0, 24)]), FLAME_CORE)
			_dot(canvas, Vector2(0, -10), 3.0, FLAME_CORE)
		Enchant.Effect.FIRE_TORNADO:
			for i in 5:
				var w := 6.0 + 4.0 * i
				canvas.draw_arc(Vector2(sin(i * 1.3) * 3.0, 20 - 9.0 * i), w, PI * 0.05, PI * 0.95, 10,
					FLAME_CORE if i % 2 else FLAME, 4.0)
				canvas.draw_arc(Vector2(sin(i * 1.3) * 3.0, 20 - 9.0 * i), w, PI * 1.05, PI * 1.95, 10, Color(FLAME, 0.6), 3.0)
		Enchant.Effect.REND:
			for i in 3:
				var x := -12.0 + 12.0 * i
				canvas.draw_line(Vector2(x + 8, -20), Vector2(x - 8, 18), OUTLINE, 7.0)
				canvas.draw_line(Vector2(x + 8, -20), Vector2(x - 8, 18), BLOOD.lightened(0.25), 4.0)
			_drop(canvas, Vector2(16, 14), 0.5, BLOOD)
		Enchant.Effect.LEECH:
			_drop(canvas, Vector2(-4, 2), 1.0, BLOOD)
			_rect(canvas, Rect2(12, -16, 4, 14), LEAF)
			_rect(canvas, Rect2(7, -11, 14, 4), LEAF)
		Enchant.Effect.BLOOD_ERUPTION:
			for i in 6:
				var o := Vector2.from_angle(TAU * i / 6.0 - PI / 2.0)
				_drop(canvas, o * 20, 0.35, BLOOD.lightened(0.15))
			_drop(canvas, Vector2(0, 2), 0.75, BLOOD)
		Enchant.Effect.ICE_SPIKES:
			for spike: Array in [[-14, 10, 18], [0, 16, 30], [14, 10, 20]]:
				var x: float = spike[0]
				_poly(canvas, PackedVector2Array([Vector2(x - spike[1] * 0.5, 20), Vector2(x, 20 - spike[2]),
					Vector2(x + spike[1] * 0.5, 20)]), ICE)
			canvas.draw_line(Vector2(-24, 21), Vector2(24, 21), fg, 3.0)
		Enchant.Effect.CRYSTAL_WAVE:
			for i in 4:
				var x := -20.0 + 13.0 * i
				var h := 10.0 + 6.0 * i
				_poly(canvas, PackedVector2Array([Vector2(x - 4, 18), Vector2(x - 2, 18 - h), Vector2(x + 2, 14 - h),
					Vector2(x + 5, 18)]), ICE if i % 2 else ICE.darkened(0.15))
		Enchant.Effect.BLIZZARD:
			for i in 3:
				var o := Vector2.from_angle(PI * i / 3.0) * 22.0
				canvas.draw_line(-o, o, OUTLINE, 6.0)
				canvas.draw_line(-o, o, ICE, 3.5)
				for sign: float in [-1.0, 1.0]:
					var at: Vector2 = o * 0.6 * sign
					var d: Vector2 = o.normalized() * sign
					canvas.draw_line(at, at + (d * 6.0).rotated(2.5), ICE, 2.5)
					canvas.draw_line(at, at + (d * 6.0).rotated(-2.5), ICE, 2.5)
		Enchant.Effect.THORNS:
			canvas.draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, OUTLINE, 7.0)
			canvas.draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(0.32, 0.6, 0.22), 4.0)
			for i in 8:
				var o := Vector2.from_angle(TAU * i / 8.0)
				_poly(canvas, PackedVector2Array([o * 15 + o.orthogonal() * 4, o * 26, o * 15 - o.orthogonal() * 4]), fg)
		Enchant.Effect.SECOND_WIND:
			_heart(canvas, Vector2(0, 2), 1.0, Color(1.0, 0.42, 0.5))
			_leaf(canvas, Vector2(-16, -14), -0.6, LEAF)
			_leaf(canvas, Vector2(17, -12), 0.7, LEAF)
			_leaf(canvas, Vector2(-17, 16), -2.4, LEAF.darkened(0.2))
		Enchant.Effect.BLOOM:
			for i in 5:
				var o := Vector2.from_angle(TAU * i / 5.0 - PI / 2.0)
				canvas.draw_circle(o * 12.0, 10.0, OUTLINE)
				canvas.draw_circle(o * 12.0, 8.5, Color(1.0, 0.55, 0.75))
			canvas.draw_circle(Vector2.ZERO, 7.0, OUTLINE)
			canvas.draw_circle(Vector2.ZERO, 5.5, Color(1.0, 0.9, 0.4))
		Enchant.Effect.RIPOSTE:
			_begin_rotated(canvas, -PI / 4.0)
			_rect(canvas, Rect2(-3, 8, 6, 14), Color(0.5, 0.33, 0.2))
			_rect(canvas, Rect2(-11, 4, 22, 5), GOLD)
			_rect(canvas, Rect2(-4, -24, 8, 29), STEEL)
			_restore(canvas)
			canvas.draw_arc(Vector2(0, 0), 24.0, PI * 0.15, PI * 0.75, 12, fg, 3.0)
			_arrow_head(canvas, Vector2(24, 0).rotated(PI * 0.75), PI * 0.75 + PI / 2.0, fg)
		Enchant.Effect.STEEL_WHIRL:
			for i in 3:
				var a := TAU * i / 3.0
				var blade := PackedVector2Array([Vector2(4, -3), Vector2(24, -8), Vector2(22, 2), Vector2(4, 3)])
				var turned := PackedVector2Array()
				for p in blade:
					turned.append(p.rotated(a))
				_poly(canvas, turned, STEEL)
			canvas.draw_arc(Vector2.ZERO, 26.0, 0.3, 1.6, 10, Color(fg, 0.7), 2.5)
			canvas.draw_arc(Vector2.ZERO, 26.0, 2.4, 3.7, 10, Color(fg, 0.7), 2.5)
			_dot(canvas, Vector2.ZERO, 5.0, STEEL.darkened(0.3))
		Enchant.Effect.DEFLECT:
			_shield(canvas, Vector2(-4, 0), 0.8, STEEL)
			canvas.draw_line(Vector2(24, -20), Vector2(8, -4), fg, 3.0)
			canvas.draw_line(Vector2(8, -4), Vector2(24, 10), fg, 3.0)
			_arrow_head(canvas, Vector2(24, 10), atan2(14, 16), fg)
			_dot(canvas, Vector2(8, -4), 3.5, WHITE)
		Enchant.Effect.QUAKE:
			_rect(canvas, Rect2(-24, 6, 48, 14), Color(0.5, 0.36, 0.22))
			canvas.draw_polyline(PackedVector2Array([Vector2(-4, 6), Vector2(2, 11), Vector2(-3, 15), Vector2(3, 20)]), OUTLINE, 2.5)
			for rock: Array in [[-16, -6, 10], [14, -10, 12], [-2, -18, 8]]:
				_rect(canvas, Rect2(rock[0] - rock[2] * 0.5, rock[1], rock[2], rock[2]), STONE)
		Enchant.Effect.STONE_SKIN:
			var body := PackedVector2Array([Vector2(-18, -16), Vector2(18, -16), Vector2(14, 20), Vector2(-14, 20)])
			_poly(canvas, body, STONE)
			for line: Array in [[-16, -4, 16, -4], [-15, 8, 15, 8], [0, -16, 0, -4], [-6, -4, -6, 8], [7, 8, 7, 20]]:
				canvas.draw_line(Vector2(line[0], line[1]), Vector2(line[2], line[3]), STONE_DARK, 2.5)
		Enchant.Effect.STONE_CIRCLE:
			canvas.draw_arc(Vector2(0, 8), 20.0, 0, TAU, 24, Color(fg, 0.5), 2.0)
			for i in 6:
				var a := TAU * i / 6.0 + PI / 6.0
				var at := Vector2(cos(a) * 20.0, 8 + sin(a) * 9.0)
				var h := 16.0 if sin(a) > 0 else 12.0
				_rect(canvas, Rect2(at.x - 4, at.y - h, 8, h), STONE if sin(a) > 0 else STONE_DARK)
			_dot(canvas, Vector2(0, 2), 3.5, Color(1.0, 0.62, 0.25))
		Enchant.Effect.LIGHT_BARRIER:
			var dome := PackedVector2Array()
			for i in 13:
				dome.append(Vector2.from_angle(PI + PI * i / 12.0) * 22.0 + Vector2(0, 14))
			canvas.draw_colored_polygon(dome, Color(GOLD, 0.3))
			canvas.draw_polyline(dome, GOLD, 3.0)
			canvas.draw_line(Vector2(-24, 14), Vector2(24, 14), GOLD, 3.0)
			_figure(canvas, Vector2(0, 14), 0.7, Color(1, 1, 1, 0.9))
		Enchant.Effect.BLINDING_FLASH:
			for i in 7:
				var a := -0.6 + 1.2 * i / 6.0
				canvas.draw_line(Vector2(-14, 0), Vector2(-14, 0) + Vector2.from_angle(a) * 38.0, Color(GOLD, 0.85), 3.0)
			_shield(canvas, Vector2(-14, 0), 0.5, STEEL)
			_star(canvas, Vector2(-14, 0), 9.0, WHITE)
		Enchant.Effect.LIGHT_TRAIL:
			_figure(canvas, Vector2(-10, 20), 0.9, Color(GOLD, 0.55))
			_figure(canvas, Vector2(10, 20), 0.9, Color(1, 1, 1, 0.95))
			_star(canvas, Vector2(-12, -14), 6.0, GOLD)
	_end(canvas)


## A set bonus's picture (with its badge).
static func draw_bonus(canvas: CanvasItem, es: EnchantSet, rect: Rect2, dim := false) -> void:
	badge(canvas, rect, es.color, dim)
	# a second, inner edge in gold: a set bonus, not an enchant
	canvas.draw_rect(rect.grow(-5.0), Color(GOLD, 0.35 if dim else 0.8), false, 1.5)
	var fg := es.color.lightened(0.45)
	_begin(canvas, rect)
	match es.id:
		"storm":
			_cloud(canvas, Vector2(0, -6), Color(0.34, 0.38, 0.5))
			canvas.draw_circle(Vector2(0, -6), 6.0, fg)
			canvas.draw_circle(Vector2(0, -6), 2.5, WHITE)
			for x: float in [-14.0, 0.0, 14.0]:
				_bolt(canvas, PackedVector2Array([Vector2(x, 6), Vector2(x - 4, 14), Vector2(x + 2, 14), Vector2(x - 3, 24)]), fg, 2.5)
		"fire":
			_star(canvas, Vector2(0, 2), 24.0, FLAME)
			_flame(canvas, Vector2(0, 6), 0.65)
		"blood":
			for i in 9:
				var a := i * 0.75
				var d := 6.0 + i * 2.2
				_drop(canvas, Vector2.from_angle(a) * d, 0.22 + 0.03 * i, BLOOD.lightened(0.05 * (i % 3)))
		"ice":
			_poly(canvas, PackedVector2Array([Vector2(0, -22), Vector2(10, -4), Vector2(4, 20), Vector2(-6, 20), Vector2(-10, -4)]), ICE)
			canvas.draw_polyline(PackedVector2Array([Vector2(-2, -12), Vector2(3, -2), Vector2(-3, 6), Vector2(2, 14)]), OUTLINE, 2.0)
			for shard: Vector2 in [Vector2(-20, -10), Vector2(20, -8), Vector2(-20, 14), Vector2(20, 16)]:
				_poly(canvas, PackedVector2Array([shard + Vector2(-3, 2), shard + Vector2(0, -5), shard + Vector2(3, 2)]), ICE)
		"nature":
			for i in 3:
				var x := -14.0 + 14.0 * i
				canvas.draw_polyline(PackedVector2Array([Vector2(x, 22), Vector2(x + 4, 10), Vector2(x - 2, 0), Vector2(x + 3, -10)]),
					OUTLINE, 7.0)
				canvas.draw_polyline(PackedVector2Array([Vector2(x, 22), Vector2(x + 4, 10), Vector2(x - 2, 0), Vector2(x + 3, -10)]),
					BARK, 4.0)
			for at: Vector2 in [Vector2(-8, -18), Vector2(8, -20), Vector2(0, -8)]:
				_dot(canvas, at, 4.0, LEAF.lightened(0.3))
		"steel":
			for row in 3:
				for col in 3 - (row % 2):
					var at := Vector2(-14.0 + 14.0 * col + 7.0 * (row % 2), -14.0 + 14.0 * row)
					_poly(canvas, PackedVector2Array([at + Vector2(0, -8), at + Vector2(7, 0), at + Vector2(0, 8), at + Vector2(-7, 0)]), STEEL)
		"earth":
			_shield(canvas, Vector2(0, 0), 1.0, STONE)
			canvas.draw_line(Vector2(-8, -10), Vector2(8, 8), Color(1.0, 0.62, 0.25), 3.5)
			canvas.draw_line(Vector2(8, -10), Vector2(-8, 8), Color(1.0, 0.62, 0.25), 3.5)
		"light":
			for sign: float in [-1.0, 1.0]:
				for j in 5:
					var t := (j + 1) / 5.0
					var root := Vector2(4.0 * sign, -4) + Vector2(18.0 * sign, -12.0) * t
					var tip := root + Vector2(4.0 * sign * t, 10.0 + 12.0 * t)
					canvas.draw_line(root, tip, OUTLINE, 6.0)
					canvas.draw_line(root, tip, GOLD if j % 2 else WHITE, 3.5)
			_figure(canvas, Vector2(0, 22), 0.6, WHITE)
	_end(canvas)


## A question mark on a dark badge: an enchant not found yet.
static func draw_unknown(canvas: CanvasItem, rect: Rect2) -> void:
	badge(canvas, rect, Color(0.4, 0.44, 0.55), true)
	var font := ThemeDB.fallback_font
	var size := int(rect.size.y * 0.5)
	var at := rect.get_center() + Vector2(-size * 0.28, size * 0.36)
	canvas.draw_string(font, at, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.75, 0.8, 0.92, 0.7))


# --- shapes (in the 64 px square around the middle; _begin sets the transform) ---

static func _begin(canvas: CanvasItem, rect: Rect2) -> void:
	var s := rect.size.x / 64.0 * 0.86
	canvas.draw_set_transform(rect.get_center(), 0.0, Vector2(s, s))
	canvas.set_meta("_icon_center", rect.get_center())
	canvas.set_meta("_icon_scale", s)


static func _begin_rotated(canvas: CanvasItem, angle: float) -> void:
	var s: float = canvas.get_meta("_icon_scale", 1.0)
	canvas.draw_set_transform(canvas.get_meta("_icon_center", Vector2.ZERO), angle, Vector2(s, s))


static func _restore(canvas: CanvasItem) -> void:
	_begin_rotated(canvas, 0.0)


static func _end(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(Vector2.ZERO)


static func _rect(canvas: CanvasItem, r: Rect2, color: Color) -> void:
	canvas.draw_rect(r.grow(1.5), OUTLINE)
	canvas.draw_rect(r, color)


static func _poly(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	canvas.draw_polyline(closed, OUTLINE, 4.0)
	canvas.draw_colored_polygon(pts, color)


static func _dot(canvas: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	canvas.draw_circle(at, r + 1.5, OUTLINE)
	canvas.draw_circle(at, r, color)


static func _bolt(canvas: CanvasItem, pts: PackedVector2Array, color: Color, width := 3.5) -> void:
	canvas.draw_polyline(pts, OUTLINE, width + 3.0)
	canvas.draw_polyline(pts, color, width)


static func _arrow_head(canvas: CanvasItem, at: Vector2, angle: float, color: Color) -> void:
	var d := Vector2.from_angle(angle)
	_poly(canvas, PackedVector2Array([at + d * 6.0, at - d * 3.0 + d.orthogonal() * 5.0, at - d * 3.0 - d.orthogonal() * 5.0]), color)


static func _cloud(canvas: CanvasItem, at: Vector2, color: Color) -> void:
	for puff: Vector3 in [Vector3(-12, 2, 9), Vector3(12, 2, 9), Vector3(-3, -4, 12), Vector3(6, 4, 8)]:
		canvas.draw_circle(at + Vector2(puff.x, puff.y), puff.z + 1.5, OUTLINE)
	for puff: Vector3 in [Vector3(-12, 2, 9), Vector3(12, 2, 9), Vector3(-3, -4, 12), Vector3(6, 4, 8)]:
		canvas.draw_circle(at + Vector2(puff.x, puff.y), puff.z, color)


static func _flame(canvas: CanvasItem, at: Vector2, size: float) -> void:
	var outer := PackedVector2Array([Vector2(0, -26), Vector2(10, -10), Vector2(16, 4), Vector2(10, 16), Vector2(0, 20),
		Vector2(-10, 16), Vector2(-16, 4), Vector2(-8, -6), Vector2(-4, -14)])
	var inner := PackedVector2Array([Vector2(0, -10), Vector2(6, 2), Vector2(4, 12), Vector2(-4, 12), Vector2(-6, 2)])
	var o := PackedVector2Array()
	for p in outer:
		o.append(at + p * size)
	var n := PackedVector2Array()
	for p in inner:
		n.append(at + p * size)
	_poly(canvas, o, FLAME)
	canvas.draw_colored_polygon(n, FLAME_CORE)


static func _drop(canvas: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var pts := PackedVector2Array([at + Vector2(0, -20) * size])
	for i in 9:
		pts.append(at + Vector2.from_angle(-PI * 0.15 + PI * 1.3 * i / 8.0) * 12.0 * size + Vector2(0, 4) * size)
	_poly(canvas, pts, color)
	canvas.draw_circle(at + Vector2(-4, 0) * size, 3.0 * size, Color(1, 1, 1, 0.5))


static func _heart(canvas: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		pts.append(at + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * size)
	_poly(canvas, pts, color)


static func _leaf(canvas: CanvasItem, at: Vector2, angle: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-9, 0), Vector2(-3, -5), Vector2(6, -4), Vector2(10, 0), Vector2(6, 4), Vector2(-3, 5)]:
		pts.append(at + p.rotated(angle))
	_poly(canvas, pts, color)


static func _shield(canvas: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-18, -20), Vector2(18, -20), Vector2(18, 2), Vector2(0, 22), Vector2(-18, 2)]:
		pts.append(at + p * size)
	_poly(canvas, pts, color)


static func _star(canvas: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		pts.append(at + Vector2.from_angle(TAU * i / 16.0 - PI / 2.0) * (r if i % 2 == 0 else r * 0.45))
	_poly(canvas, pts, color)


## A little chibi figure standing on `feet` (big head, small body).
static func _figure(canvas: CanvasItem, feet: Vector2, size: float, color: Color) -> void:
	canvas.draw_rect(Rect2(feet + Vector2(-7, -16) * size, Vector2(14, 16) * size), color)
	canvas.draw_rect(Rect2(feet + Vector2(-9, -32) * size, Vector2(18, 16) * size), color)
