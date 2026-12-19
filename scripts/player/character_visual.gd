class_name CharacterVisual
extends Node3D
## The look of a character: head and body, with hands and feet floating beside it (no arms or legs, GDD 4).
## Animation is done in code: feet step, hands swing, the body bobs and leans. Parts are in player.tscn.

## Steps per metre walked.
const STEP_RATE := 1.35
const SMOOTH := 14.0

var _phase := 0.0
var _time := 0.0
var _base: Dictionary = {}  # part -> starting position

@onready var _body: Node3D = %Body
@onready var _head: Node3D = %Head
@onready var _hand_l: Node3D = %HandL
@onready var _hand_r: Node3D = %HandR
@onready var _foot_l: Node3D = %FootL
@onready var _foot_r: Node3D = %FootR


func _ready() -> void:
	for part: Node3D in [_body, _head, _hand_l, _hand_r, _foot_l, _foot_r]:
		_base[part] = part.position


## speed: horizontal metres per second; vertical_speed: up is positive.
func animate(delta: float, speed: float, on_floor: bool, vertical_speed: float, swimming: bool) -> void:
	_time += delta
	_phase = fmod(_phase + delta * speed * STEP_RATE * TAU / 2.0, TAU * 2.0)
	var k := clampf(speed / 7.5, 0.0, 1.0)  # 0 standing .. 1 running
	var s := sin(_phase)
	var breathe := sin(_time * 2.2) * 0.012 * (1.0 - k)
	var bob := absf(s) * 0.06 * k + breathe
	var targets := {}
	if swimming:
		var stroke := sin(_time * 5.0)
		targets[_body] = Vector3(0, 0.02, 0)
		targets[_hand_l] = Vector3(-0.05, 0.08 + stroke * 0.06, -0.25 + stroke * 0.15)
		targets[_hand_r] = Vector3(0.05, 0.08 - stroke * 0.06, -0.25 - stroke * 0.15)
		targets[_foot_l] = Vector3(0, 0.15, 0.2 + stroke * 0.1)
		targets[_foot_r] = Vector3(0, 0.15, 0.2 - stroke * 0.1)
	elif not on_floor:
		var rising := clampf(vertical_speed / 8.0, -1.0, 1.0)
		targets[_body] = Vector3(0, 0.03, 0)
		targets[_hand_l] = Vector3(-0.06, 0.22 + 0.1 * rising, -0.05)
		targets[_hand_r] = Vector3(0.06, 0.22 + 0.1 * rising, -0.05)
		targets[_foot_l] = Vector3(0, 0.12, -0.1)
		targets[_foot_r] = Vector3(0, 0.06, 0.14)
	else:
		var stride := 0.3 * k + 0.12 * minf(speed, 1.0) * (1.0 - k)
		targets[_body] = Vector3(0, bob, 0)
		targets[_foot_l] = Vector3(0, maxf(0.0, cos(_phase)) * 0.14 * minf(1.0, speed), -s * stride)
		targets[_foot_r] = Vector3(0, maxf(0.0, -cos(_phase)) * 0.14 * minf(1.0, speed), s * stride)
		targets[_hand_l] = Vector3(0, bob + breathe, s * stride * 0.8)
		targets[_hand_r] = Vector3(0, bob + breathe, -s * stride * 0.8)
	targets[_head] = targets[_body]
	var w := 1.0 - exp(-SMOOTH * delta)
	for part: Node3D in targets:
		part.position = part.position.lerp(_base[part] + targets[part], w)
	_body.rotation.x = lerp_angle(_body.rotation.x, -0.15 * k if on_floor else 0.0, w)
	_head.rotation.x = _body.rotation.x * 0.5
