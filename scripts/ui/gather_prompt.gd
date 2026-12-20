class_name GatherPrompt
extends Control
## The gathering prompt at the bottom of the screen: the name of the spot the player stands at and a
## "Gather" button to hold (E on a keyboard); a bar fills while gathering. Hidden when nothing is near.
## Next to someone to talk to (the enchanter) it shows their name and a "Talk" button instead (show_talk).

## The Talk button was pressed.
signal talked

const BACK := Color(0.07, 0.09, 0.16, 0.75)
const FILL := Color(0.75, 0.95, 0.6)
const SIZE := Vector2(340, 132)

## True while the button is held down.
var holding := false
## How far the gathering is (0..1).
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

## Showing the Talk button (not gathering).
var talking := false
var button: Button
var _name: Label
var _touch := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 22)
	_name.position = Vector2(0, 6)
	_name.size = Vector2(SIZE.x, 30)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	button = Button.new()
	button.text = "GATHER_BUTTON_PC"
	button.position = Vector2(40, 40)
	button.size = Vector2(SIZE.x - 80, 64)
	button.focus_mode = Control.FOCUS_NONE
	button.button_down.connect(func() -> void: holding = not talking)
	button.button_up.connect(func() -> void: holding = false)
	button.pressed.connect(func() -> void:
		if talking:
			talked.emit())
	add_child(button)
	hide()


func use_touch(touch: bool) -> void:
	_touch = touch
	_set_talking(talking)


## Shows the prompt for a spot (null hides it).
func show_for(node: GatherNode) -> void:
	if node == null:
		if visible:
			hide()
			holding = false
			progress = 0.0
		return
	_set_talking(false)
	_name.text = tr(node.spot.type.name_key)
	if not visible:
		show()


## Shows the Talk button under a name (a translation key).
func show_talk(name_key: String) -> void:
	_set_talking(true)
	holding = false
	progress = 0.0
	_name.text = tr(name_key)
	if not visible:
		show()


func _set_talking(value: bool) -> void:
	talking = value
	if talking:
		button.text = "TALK_BUTTON_TOUCH" if _touch else "TALK_BUTTON_PC"
	else:
		button.text = "GATHER_BUTTON_TOUCH" if _touch else "GATHER_BUTTON_PC"


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var bar := Rect2(40, size.y - 18, size.x - 80, 10)
	draw_rect(bar, Color(1, 1, 1, 0.15))
	if progress > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y)), FILL)
