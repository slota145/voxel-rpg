class_name TouchControls
extends Control
## Touch controls in the world: a floating stick (appears where the left half of the screen is touched),
## camera turning by dragging on the right half, and the buttons in the right corner: attack (big), heavy
## attack, roll, block (hold) and jump (TouchScreenButtons: work together with the stick, several fingers
## at once). Writes into a PlayerInput.

const STICK_RADIUS := 90.0
## Stick pushed this far (0..1) means running.
const RUN_AT := 0.9
const LOOK_SENSITIVITY := 0.006  # radians per pixel

var input: PlayerInput
## Controls whose area does not start the stick or camera dragging (e.g. the pause button).
var blockers: Array[Control] = []

var _stick_index := -1
var _stick_center := Vector2.ZERO
var _stick_offset := Vector2.ZERO
var _look_index := -1

@onready var _jump: TouchScreenButton = %Jump
@onready var _attack: TouchScreenButton = %Attack
@onready var _heavy: TouchScreenButton = %Heavy
@onready var _dodge: TouchScreenButton = %Dodge
@onready var _block: TouchScreenButton = %Block


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place_buttons)
	_place_buttons()
	_attack.pressed.connect(_set_input.bind("attack", true))
	_heavy.pressed.connect(_set_input.bind("heavy", true))
	_dodge.pressed.connect(_set_input.bind("dodge", true))
	_block.pressed.connect(_set_input.bind("block", true))
	_block.released.connect(_set_input.bind("block", false))


func _set_input(field: StringName, value: bool) -> void:
	if input:
		input.set(field, value)


## Centres of the buttons, measured from the bottom right corner of the screen.
func _place_buttons() -> void:
	_place(_attack, Vector2(150, 150), 100.0)
	_place(_jump, Vector2(330, 100), 70.0)
	_place(_heavy, Vector2(310, 265), 70.0)
	_place(_dodge, Vector2(170, 340), 70.0)
	_place(_block, Vector2(490, 100), 70.0)


func _place(button: TouchScreenButton, from_corner: Vector2, radius: float) -> void:
	button.scale = Vector2.ONE * (radius * 2.0 / button.texture_normal.get_size().x)
	button.position = size - from_corner - Vector2(radius, radius)


## On a ship only the attack button stays (it fires the guns, with its own picture).
func set_sailing(on: bool) -> void:
	for button: TouchScreenButton in [_heavy, _dodge, _block, _jump]:
		button.visible = not on
	_attack.texture_normal = preload("res://assets/ui/touch_cannon.png") if on else preload("res://assets/ui/touch_attack.png")
	_attack.texture_pressed = preload("res://assets/ui/touch_cannon_pressed.png") if on else preload("res://assets/ui/touch_attack_pressed.png")


func buttons() -> Array[TouchScreenButton]:
	return [_attack, _heavy, _dodge, _block, _jump]


## Stops any touch in progress (pause, scene change).
func release_all() -> void:
	_stick_index = -1
	_look_index = -1
	_stick_offset = Vector2.ZERO
	if input:
		input.move = Vector2.ZERO
		input.sprint = false
		input.block = false
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or input == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_started(event.index, event.position)
		elif event.index == _stick_index:
			_stick_index = -1
			_stick_offset = Vector2.ZERO
			input.move = Vector2.ZERO
			input.sprint = false
		elif event.index == _look_index:
			_look_index = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _stick_index:
			_stick_offset = (event.position - _stick_center).limit_length(STICK_RADIUS)
			var v := _stick_offset / STICK_RADIUS
			input.move = v
			input.sprint = v.length() >= RUN_AT
			queue_redraw()
		elif event.index == _look_index:
			input.look += event.relative * LOOK_SENSITIVITY


func _touch_started(index: int, pos: Vector2) -> void:
	for button in buttons():
		if button.visible and _button_rect(button).has_point(pos):
			return
	for b in blockers:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return
	if pos.x < size.x * 0.5:
		if _stick_index == -1:
			_stick_index = index
			_stick_center = pos
			_stick_offset = Vector2.ZERO
	elif _look_index == -1:
		_look_index = index


func _button_rect(button: TouchScreenButton) -> Rect2:
	return Rect2(button.global_position, button.texture_normal.get_size() * button.scale)


func _draw() -> void:
	if _stick_index == -1:
		# a hint where the stick appears
		draw_circle(Vector2(170, size.y - 170), STICK_RADIUS, Color(1, 1, 1, 0.08))
		draw_arc(Vector2(170, size.y - 170), STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.25), 3.0)
		return
	draw_circle(_stick_center, STICK_RADIUS, Color(0.1, 0.15, 0.3, 0.35))
	draw_arc(_stick_center, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.5), 4.0)
	var run := _stick_offset.length() >= STICK_RADIUS * RUN_AT
	draw_circle(_stick_center + _stick_offset, 40.0, Color(0.55, 0.85, 0.45, 0.85) if run else Color(1, 1, 1, 0.75))
