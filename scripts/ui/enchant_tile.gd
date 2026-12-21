class_name EnchantTile
extends Button
## A square with an enchant's (or a set bonus's) picture: an item's enchant slot, an enchant to choose, a place in
## the collection, an enchant worn. Its level shows in a corner, copies towards the next level as a thin bar, and
## a short caption (a chance) in the other corner. An empty slot is a dashed square (with a plus where it can be
## filled), an enchant not found yet a question mark. Pointing at it (or focusing it) emits pointed, leaving it
## left – the screen shows what it is on a card (InventoryScreen); pressing it works like a button.

signal pointed(tile: EnchantTile)
signal left(tile: EnchantTile)

const FRAME := Color(0.25, 0.29, 0.4)

var enchant: Enchant
var set_bonus: EnchantSet
## Level shown in the corner (0: none).
var level := 0
var known := true
var empty := false
## An empty slot that can be filled here (shows a plus).
var can_fill := false
var caption := ""
## Copies towards the next level (0..1; below 0: no bar).
var progress := -1.0
var dim := false
var chosen := false


func _init(side := 72.0) -> void:
	custom_minimum_size = Vector2(side, side)
	focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for style in ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]:
		add_theme_stylebox_override(style, none)
	mouse_entered.connect(func() -> void: pointed.emit(self))
	mouse_exited.connect(func() -> void: left.emit(self))
	focus_entered.connect(func() -> void: pointed.emit(self))
	toggled.connect(func(_on: bool) -> void: queue_redraw())


## The enchant's name and level, or the set bonus's name, as plain text (tests).
func describe() -> String:
	if set_bonus:
		return tr(set_bonus.bonus_key)
	if enchant and known:
		return "%s %s" % [tr(enchant.name_key), Enchant.roman(level)] if level > 0 else tr(enchant.name_key)
	return "?" if not empty else ""


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var inner := r.grow(-3)
	if empty:
		draw_rect(r, Color(0.1, 0.12, 0.2))
		var edge := Color(0.55, 0.62, 0.8, 0.8 if can_fill else 0.4)
		for side: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
				[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			draw_dashed_line(side[0], side[1], edge, 2.0, 7.0)
		if can_fill:
			var c := r.get_center()
			var arm := r.size.x * 0.16
			draw_line(c - Vector2(arm, 0), c + Vector2(arm, 0), edge, 4.0)
			draw_line(c - Vector2(0, arm), c + Vector2(0, arm), edge, 4.0)
	elif set_bonus:
		EnchantIcons.draw_bonus(self, set_bonus, inner, dim)
	elif enchant and known:
		EnchantIcons.draw_enchant(self, enchant, inner, dim)
	else:
		EnchantIcons.draw_unknown(self, inner)
	if is_hovered() and not disabled:
		draw_rect(r, Color(1, 1, 1, 0.1))
	var font := get_theme_default_font()
	var small := maxi(13, int(size.y * 0.22))
	if level > 0 and known and not empty:
		var text := Enchant.roman(level)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var at := Vector2(size.x - w - 5, size.y - (9 if progress >= 0.0 else 5))
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 4, EnchantIcons.OUTLINE)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color.WHITE)
	if not caption.is_empty():
		var at := Vector2(5, small + 2)
		draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 4, EnchantIcons.OUTLINE)
		draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(1, 0.95, 0.75))
	if progress >= 0.0:
		var bar := Rect2(4, size.y - 7, size.x - 8, 4)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y)), Color(0.55, 0.85, 1.0))
	if chosen or button_pressed:
		draw_rect(r.grow(-1), Color.WHITE, false, 3.0)
	elif has_focus():
		draw_rect(r.grow(-1), Color(1, 1, 1, 0.5), false, 2.0)
