class_name ShipHud
extends Control
## The ship's bars while sailing: the hull, the sails and whether each side's guns are loaded (the aimed side has a
## golden rim). Drawn in code like PlayerHud.

const HULL := Color(0.86, 0.56, 0.28)
const SAIL := Color(0.95, 0.92, 0.82)
const READY := Color(1.0, 0.82, 0.35)
const LOADING := Color(0.5, 0.56, 0.68)

var ship: PlayerShip


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	visible = is_instance_valid(ship) and ship.sailed
	if visible:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(ship) or ship.hull == null:
		return
	_text(Vector2(0, 16), tr("SHIP_HULL"), 18)
	_bar(Rect2(90, 0, size.x - 90, 22), ship.hull.health / ship.hull.max_health, HULL)
	var hp := "%d / %d" % [ceili(ship.hull.health), roundi(ship.hull.max_health)]
	var font := get_theme_default_font()
	var w := font.get_string_size(hp, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_text(Vector2(90 + (size.x - 90 - w) * 0.5, 17), hp, 17)
	_text(Vector2(0, 46), tr("SHIP_SAILS"), 18)
	_bar(Rect2(90, 34, size.x - 90, 12), ship.sail, SAIL)
	var half := (size.x - 10) * 0.5
	for i in 2:
		var side := -1 if i == 0 else 1
		var r := Rect2(i * (half + 10), 60, half, 26)
		var share := 1.0 - ship.loading[i] / ship.config.reload
		_bar(r, share, READY if share >= 1.0 else LOADING, ship.aim_side == side)
		var key := "SHIP_PORT" if i == 0 else "SHIP_STARBOARD"
		var label := tr(key)
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(r.position + Vector2((half - tw) * 0.5, 19), label, 16)


func _text(at: Vector2, text: String, font_size: int) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, PlayerHud.OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


func _bar(r: Rect2, share: float, color: Color, chosen := false) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = PlayerHud.BACK
	back.set_corner_radius_all(int(r.size.y * 0.5))
	back.set_border_width_all(3 if chosen else 2)
	back.border_color = Color(1.0, 0.9, 0.5) if chosen else Color(PlayerHud.RIM, 0.7)
	back.set_expand_margin_all(4.0 if chosen else 2.0)
	draw_style_box(back, r)
	var w := r.size.x * clampf(share, 0.0, 1.0)
	if w < 2.0:
		return
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(fill, Rect2(r.position, Vector2(w, r.size.y)))
