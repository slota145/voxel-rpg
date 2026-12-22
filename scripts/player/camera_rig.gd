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

## Shake: grows with hits (shake()), fades by itself; the camera wobbles by its square.
var trauma := 0.0
var _shake_t := 0.0
## Punch: a short push of the camera towards a blow and a slight zoom in (punch()), fading fast.
var _punch := 0.0
var _punch_dir := Vector3.ZERO
var _fov := 75.0
## Over the shoulder (Options): how far the camera sits to the right of the character (m), eased in and out.
const SHOULDER_OFFSET := 0.85
const SHOULDER_LIFT := 0.1
var _side := 0.0
## View from further away and higher (on a ship; set_view): wanted and shown arm length and lift (m).
const ARM_LENGTH := 4.5
var _want_length := ARM_LENGTH
var _want_lift := 0.0
var _lift := 0.0
var _moving_view := false
var _game: Node  # the Game autoload (looked up by path: scripts used in tests can't name it)

@onready var _player: Player = get_parent()
@onready var _arm: SpringArm3D = %Arm
@onready var _camera: Camera3D = %Camera


func _ready() -> void:
	top_level = true  # follows the player by code, not by turning with it
	_arm.add_excluded_object(_player.get_rid())
	_fov = _camera.fov
	_game = get_node_or_null("/root/Game")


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
	var want := 1.0 if _game and _game.shoulder_camera() else 0.0
	_side = move_toward(_side, want, delta * 3.0)
	if _side > 0.0:
		var k := smoothstep(0.0, 1.0, _side)
		global_position += Basis(Vector3.UP, yaw) * Vector3(SHOULDER_OFFSET * k, SHOULDER_LIFT * k, 0)
	if _moving_view:
		var ease_in := 1.0 - exp(-delta * 4.0)
		_arm.spring_length = lerpf(_arm.spring_length, _want_length, ease_in)
		_lift = lerpf(_lift, _want_lift, ease_in)
		if absf(_arm.spring_length - _want_length) < 0.02 and absf(_lift - _want_lift) < 0.02:
			_arm.spring_length = _want_length
			_lift = _want_lift
			_moving_view = false
	global_position.y += _lift
	_shake_t += delta
	trauma = maxf(0.0, trauma - delta * 2.2)
	var k := trauma * trauma
	_camera.h_offset = (sin(_shake_t * 61.0) + sin(_shake_t * 37.0) * 0.6) * 0.09 * k
	_camera.v_offset = (sin(_shake_t * 53.0 + 1.3) + sin(_shake_t * 29.0) * 0.6) * 0.09 * k
	_punch *= exp(-delta * 9.0)
	global_position += _punch_dir * 0.3 * _punch
	_camera.v_offset -= 0.06 * _punch
	_camera.fov = _fov * (1.0 - 0.06 * _punch)


## Looks from this far (m) and this much higher; with no values: the usual view.
func set_view(length := ARM_LENGTH, lift := 0.0) -> void:
	_want_length = length
	_want_lift = lift
	_moving_view = true


## Shakes the camera (0..1: a light hit .. a big slam).
func shake(amount: float) -> void:
	trauma = clampf(maxf(trauma, amount), 0.0, 1.0)


## Pushes the camera a little towards a blow (direction on the ground) and zooms in for a moment (0..1).
func punch(direction: Vector3, amount: float) -> void:
	_punch_dir = Vector3(direction.x, 0, direction.z).normalized()
	_punch = clampf(maxf(_punch, amount), 0.0, 1.0)


## Turns the camera: x to the right, y down (like mouse movement).
func turn(amount: Vector2) -> void:
	yaw = wrapf(yaw - amount.x, -PI, PI)
	pitch = clampf(pitch - amount.y, MIN_PITCH, MAX_PITCH)
