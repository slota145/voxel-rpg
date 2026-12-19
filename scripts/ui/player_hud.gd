class_name PlayerHud
extends Control
## The player's bars in the corner of the screen: level, health, stamina and experience.
## Drawn in code; reads PlayerCombat and CharacterLevel every frame.

const HEALTH := Color(0.88, 0.24, 0.22)
const HEALTH_LOST := Color(1.0, 0.8, 0.45)
const STAMINA := Color(0.55, 0.85, 0.3)
const STAMINA_SHORT := Color(1.0, 0.45, 0.2)
const XP := Color(0.66, 0.5, 1.0)
const BACK := Color(0.07, 0.09, 0.16, 0.7)
const BADGE := 64.0

var combat: PlayerCombat
var level: CharacterLevel

var _shown_health := 1.0  # health share drawn behind the bar, catching up after a hit


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if combat == null or combat.vitals == null:
		return
	var share := combat.vitals.health / combat.vitals.max_health
	_shown_health = share if share > _shown_health else move_toward(_shown_health, share, delta * 0.6)
	queue_redraw()


func _draw() -> void:
	if combat == null or level == null or combat.vitals == null:
		return
	var font := get_theme_default_font()
	var v := combat.vitals
	# level badge
	var c := Vector2(BADGE * 0.5, BADGE * 0.5)
	draw_circle(c, BADGE * 0.5, BACK)
	draw_arc(c, BADGE * 0.5 - 3.0, -PI * 0.5, -PI * 0.5 + TAU * level.xp / float(level.xp_to_next()), 40, XP, 5.0, true)
	var text := str(level.level)
	var fs := 30
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, c + Vector2(-tw * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.07, 0.09, 0.16))
	draw_string(font, c + Vector2(-tw * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# health
	var x := BADGE + 10.0
	var w := size.x - x
	var health := Rect2(x, 6, w, 28)
	draw_rect(health, BACK)
	draw_rect(_part(health, _shown_health), HEALTH_LOST)
	draw_rect(_part(health, v.health / v.max_health), HEALTH)
	var hp := "%d / %d" % [ceili(v.health), roundi(v.max_health)]
	fs = 20
	tw = font.get_string_size(hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(health.position.x + (w - tw) * 0.5, health.position.y + 21)
	draw_string_outline(font, at, hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.07, 0.09, 0.16))
	draw_string(font, at, hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# stamina: flashes when a move failed for want of it
	var stamina := Rect2(x, 40, w * 0.8, 12)
	draw_rect(stamina, BACK)
	var short := combat.stamina_short < 0.5 and fmod(combat.stamina_short, 0.2) < 0.1
	draw_rect(_part(stamina, v.stamina / v.max_stamina), STAMINA_SHORT if short else STAMINA)
	# experience
	var xp := Rect2(x, 58, w * 0.8, 6)
	draw_rect(xp, BACK)
	draw_rect(_part(xp, level.xp / float(level.xp_to_next())), XP)


static func _part(r: Rect2, share: float) -> Rect2:
	return Rect2(r.position, Vector2(r.size.x * clampf(share, 0.0, 1.0), r.size.y))
