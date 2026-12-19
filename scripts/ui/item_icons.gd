class_name ItemIcons
extends RefCounted
## Item pictures for the bag and the worn slots, drawn in code from simple shapes (our own look, no images).

const OUTLINE := Color(0.05, 0.06, 0.1)


## Draws the picture of an item kind (ItemBase.kind) into a square.
static func draw(canvas: CanvasItem, kind: String, rect: Rect2, color: Color, accent: Color, two_handed := false) -> void:
	var c := rect.get_center()
	var s := rect.size.x / 64.0  # shapes are made for a 64 px square
	match kind:
		"sword", "axe", "hammer":
			_weapon(canvas, kind, c, s * (1.12 if two_handed else 0.95), color, accent)
		"shield":
			var pts := PackedVector2Array()
			for p: Vector2 in [Vector2(-20, -22), Vector2(20, -22), Vector2(20, 2), Vector2(0, 24), Vector2(-20, 2)]:
				pts.append(c + p * s)
			_poly(canvas, pts, color)
			canvas.draw_circle(c + Vector2(0, -3) * s, 6 * s, accent)
		"helmet", "hood":
			if kind == "hood":
				var hood := PackedVector2Array([c + Vector2(0, -24) * s, c + Vector2(20, 4) * s, c + Vector2(16, 20) * s,
					c + Vector2(-16, 20) * s, c + Vector2(-20, 4) * s])
				_poly(canvas, hood, color)
				canvas.draw_rect(Rect2(c + Vector2(-10, 0) * s, Vector2(20, 14) * s), OUTLINE)
			else:
				canvas.draw_circle(c + Vector2(0, 2) * s, 20 * s, OUTLINE)
				canvas.draw_circle(c + Vector2(0, 2) * s, 18 * s, color)
				canvas.draw_rect(Rect2(c + Vector2(-20, 2) * s, Vector2(40, 20) * s), color)
				canvas.draw_rect(Rect2(c + Vector2(-12, 4) * s, Vector2(24, 6) * s), OUTLINE)
				canvas.draw_rect(Rect2(c + Vector2(-3, 4) * s, Vector2(6, 16) * s), OUTLINE)
		"plate", "leather", "robe":
			var body := PackedVector2Array([c + Vector2(-22, -18) * s, c + Vector2(-8, -22) * s, c + Vector2(8, -22) * s,
				c + Vector2(22, -18) * s, c + Vector2(18, -4) * s, c + Vector2(14, -6) * s,
				c + Vector2(14, 22 if kind != "robe" else 26) * s, c + Vector2(-14, 22 if kind != "robe" else 26) * s,
				c + Vector2(-14, -6) * s, c + Vector2(-18, -4) * s])
			_poly(canvas, body, color)
			canvas.draw_rect(Rect2(c + Vector2(-14, 6) * s, Vector2(28, 4) * s), accent)
		"gloves", "gauntlets":
			canvas.draw_rect(Rect2(c + Vector2(-12, -18) * s, Vector2(22, 30) * s), OUTLINE)
			canvas.draw_rect(Rect2(c + Vector2(-10, -16) * s, Vector2(18, 26) * s), color)
			canvas.draw_rect(Rect2(c + Vector2(8, -6) * s, Vector2(8, 12) * s), color)
			canvas.draw_rect(Rect2(c + Vector2(-12, 12) * s, Vector2(22, 10) * s), accent)
		"boots", "greaves":
			var boot := PackedVector2Array([c + Vector2(-12, -22) * s, c + Vector2(6, -22) * s, c + Vector2(6, 8) * s,
				c + Vector2(20, 12) * s, c + Vector2(20, 22) * s, c + Vector2(-12, 22) * s])
			_poly(canvas, boot, color)
			canvas.draw_rect(Rect2(c + Vector2(-12, 16) * s, Vector2(32, 6) * s), accent)
		"amulet":
			canvas.draw_arc(c + Vector2(0, -8) * s, 16 * s, PI * 0.1, PI * 0.9, 16, OUTLINE, 5 * s)
			canvas.draw_arc(c + Vector2(0, -8) * s, 16 * s, PI * 1.0, PI * 2.0, 16, color, 3 * s)
			canvas.draw_circle(c + Vector2(0, 12) * s, 10 * s, OUTLINE)
			canvas.draw_circle(c + Vector2(0, 12) * s, 8 * s, accent)
		"ring":
			canvas.draw_arc(c + Vector2(0, 6) * s, 15 * s, 0, TAU, 24, OUTLINE, 9 * s)
			canvas.draw_arc(c + Vector2(0, 6) * s, 15 * s, 0, TAU, 24, color, 5 * s)
			canvas.draw_circle(c + Vector2(0, -12) * s, 8 * s, OUTLINE)
			canvas.draw_circle(c + Vector2(0, -12) * s, 6 * s, accent)
		_:
			canvas.draw_circle(c, 14 * s, color)


static func _weapon(canvas: CanvasItem, kind: String, c: Vector2, s: float, color: Color, accent: Color) -> void:
	canvas.draw_set_transform(c, -PI / 4.0, Vector2(s, s))
	var wood := Color(0.5, 0.33, 0.2)
	match kind:
		"sword":
			_rect(canvas, Rect2(-3, 8, 6, 16), wood)
			_rect(canvas, Rect2(-12, 4, 24, 5), accent)
			_rect(canvas, Rect2(-5, -26, 10, 31), color)
		"axe":
			_rect(canvas, Rect2(-3, -24, 6, 48), wood)
			var blade := PackedVector2Array([Vector2(2, -22), Vector2(18, -28), Vector2(20, -4), Vector2(2, -8)])
			canvas.draw_colored_polygon(blade, color)
			canvas.draw_polyline(blade + PackedVector2Array([blade[0]]), OUTLINE, 2.0)
		"hammer":
			_rect(canvas, Rect2(-3, -16, 6, 40), wood)
			_rect(canvas, Rect2(-14, -28, 28, 14), color)
			_rect(canvas, Rect2(-14, -16, 28, 3), accent)
	canvas.draw_set_transform(Vector2.ZERO)


static func _rect(canvas: CanvasItem, r: Rect2, color: Color) -> void:
	canvas.draw_rect(r.grow(1.5), OUTLINE)
	canvas.draw_rect(r, color)


static func _poly(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	canvas.draw_colored_polygon(pts, color)
	var closed := pts.duplicate()
	closed.append(pts[0])
	canvas.draw_polyline(closed, OUTLINE, 2.5)
