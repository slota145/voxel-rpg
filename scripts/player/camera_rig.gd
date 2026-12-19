class_name CameraRig
extends Node3D
## Third-person camera behind the character. Turned by the mouse (when captured), the right gamepad stick
## and touch dragging (Player.input.look). A SpringArm3D keeps it from going into the terrain.

const MOUSE_SENSITIVITY := 0.0025  # radians per pixel
const STICK_SPEED := 2.6  # radians per second at full tilt
const MIN_PITCH := deg_to_rad(-70.0)
const MAX_PITCH := deg_to_rad(35.0)
## Point the camera looks at: above the feet (shoulder height).
const TARGET_HEIGHT := 1.45

## Turn around the vertical axis (0 = looking towards -Z) and up/down tilt, in radians.
var yaw := 0.0
var pitch := deg_to_rad(-18.0)

@onready var _player: Player = get_parent()
@onready var _arm: SpringArm3D = %Arm


func _ready() -> void:
	top_level = true  # follows the player by code, not by turning with it
	_arm.add_excluded_object(_player.get_rid())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(event.relative * MOUSE_SENSITIVITY)


func _process(delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.2:
		turn(stick * STICK_SPEED * delta)
	turn(_player.input.take_look())
	global_position = _player.global_position + Vector3(0, TARGET_HEIGHT + _player.visual.position.y, 0)
	rotation = Vector3(pitch, yaw, 0)


## Turns the camera: x to the right, y down (like mouse movement).
func turn(amount: Vector2) -> void:
	yaw = wrapf(yaw - amount.x, -PI, PI)
	pitch = clampf(pitch - amount.y, MIN_PITCH, MAX_PITCH)
