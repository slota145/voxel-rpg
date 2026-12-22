class_name PlayerHud
extends Control
## The player's bars in the corner of the screen: level, health, stamina and experience; in a boss fight
## (boss set by the World) a wide bar with the boss's name at the top middle of the screen.
## Drawn in code; reads PlayerCombat and CharacterLevel every frame.

const HEALTH := Color(0.92, 0.22, 0.26)
const HEALTH_LOST := Color(1.0, 0.8, 0.45)
const STAMINA := Color(0.5, 0.9, 0.3)
const STAMINA_SHORT := Color(1.0, 0.45, 0.2)
const XP := Color(0.66, 0.5, 1.0)
const BACK := Color(0.07, 0.09, 0.16, 0.75)
const BACK_SOLID := Color(0.1, 0.12, 0.22)
const RIM := Color(0.85, 0.66, 0.3)
const OUTLINE := Color(0.07, 0.09, 0.16)
const BADGE := 64.0

var combat: PlayerCombat
var level: CharacterLevel
## The boss of the dungeon the player is in (its bar shows while it fights).
var boss: Enemy
## The kraken the player's ship fights (its bar shows while it is awake).
var sea_boss: Kraken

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
	# level badge: dark disc, gold ring, experience arc
	var c := Vector2(BADGE * 0.5, BADGE * 0.5)
	draw_circle(c + Vector2(0, 3), BADGE * 0.5, Color(0, 0, 0, 0.3))
	draw_circle(c, BADGE * 0.5, RIM)
	draw_circle(c, BADGE * 0.5 - 4.0, BACK_SOLID)
	draw_arc(c, BADGE * 0.5 - 7.0, -PI * 0.5, -PI * 0.5 + TAU * level.xp / float(level.xp_to_next()), 40, XP, 5.0, true)
	var text := str(level.level)
	var fs := 30
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, c + Vector2(-tw * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, OUTLINE)
	draw_string(font, c + Vector2(-tw * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.92, 0.7))
	# health: the lost part shows a moment longer in pale gold
	var x := BADGE + 10.0
	var w := size.x - x
	var health := Rect2(x, 6, w, 28)
	_bar_back(health)
	_bar_fill(health, _shown_health, HEALTH_LOST)
	_bar_fill(health, v.health / v.max_health, HEALTH)
	var hp := "%d / %d" % [ceili(v.health), roundi(v.max_health)]
	fs = 20
	tw = font.get_string_size(hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(health.position.x + (w - tw) * 0.5, health.position.y + 21)
	draw_string_outline(font, at, hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, OUTLINE)
	draw_string(font, at, hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# stamina: flashes when a move failed for want of it
	var stamina := Rect2(x, 40, w * 0.8, 13)
	_bar_back(stamina)
	var short := combat.stamina_short < 0.5 and fmod(combat.stamina_short, 0.2) < 0.1
	_bar_fill(stamina, v.stamina / v.max_stamina, STAMINA_SHORT if short else STAMINA)
	# experience
	var xp := Rect2(x, 59, w * 0.8, 7)
	_bar_back(xp)
	_bar_fill(xp, level.xp / float(level.xp_to_next()), XP)
	if boss_shown():
		_draw_boss(font, boss.title(), boss.vitals)
	elif sea_boss_shown():
		_draw_boss(font, sea_boss.title(), sea_boss.vitals)


## The boss's bar shows while it is alive and has noticed the player.
func boss_shown() -> bool:
	return is_instance_valid(boss) and not boss.is_dead() and boss.state != Enemy.State.IDLE \
		and boss.state != Enemy.State.RETURN


func sea_boss_shown() -> bool:
	return is_instance_valid(sea_boss) and not sea_boss.is_dead() and sea_boss.awake()


func _draw_boss(font: Font, text: String, vitals: Vitals) -> void:
	var screen := get_viewport_rect().size
	var w := minf(560.0, screen.x * 0.5)
	var bar := Rect2(screen.x * 0.5 - w * 0.5 - global_position.x, 150 - global_position.y, w, 20)
	_bar_back(bar)
	_bar_fill(bar, vitals.health / vitals.max_health, HEALTH)
	var fs := 24
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(bar.position.x + (w - tw) * 0.5, bar.position.y - 8)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.6))


## A rounded dark bar with a thin gold rim.
func _bar_back(r: Rect2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = BACK
	box.set_corner_radius_all(int(r.size.y * 0.5))
	box.set_border_width_all(2)
	box.border_color = Color(RIM, 0.8)
	box.expand_margin_left = 2.0
	box.expand_margin_right = 2.0
	box.expand_margin_top = 2.0
	box.expand_margin_bottom = 2.0
	box.shadow_color = Color(0, 0, 0, 0.3)
	box.shadow_size = 3
	draw_style_box(box, r)


## The filled part of a bar with a light stripe on top (a glossy look).
func _bar_fill(r: Rect2, share: float, color: Color) -> void:
	var part := _part(r, share)
	if part.size.x < 1.0:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(box, part)
	if r.size.y >= 10.0:
		var shine := StyleBoxFlat.new()
		shine.bg_color = Color(1, 1, 1, 0.22)
		shine.set_corner_radius_all(int(r.size.y * 0.25))
		draw_style_box(shine, Rect2(part.position + Vector2(r.size.y * 0.3, 2), Vector2(maxf(0.0, part.size.x - r.size.y * 0.6), r.size.y * 0.32)))


static func _part(r: Rect2, share: float) -> Rect2:
	return Rect2(r.position, Vector2(r.size.x * clampf(share, 0.0, 1.0), r.size.y))
