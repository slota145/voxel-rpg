class_name CharacterVisual
extends Node3D
## The look of a character: head and body, with hands and feet floating beside it (no arms or legs, GDD 4).
## Animation is done in code: feet step, hands swing, the body bobs and leans. Parts are in player.tscn.
## Fighting poses (set_action) are laid over the walking: sword swings, the block, the roll, falling down.
## The sword is built from boxes in the right hand.

## Steps per metre walked.
const STEP_RATE := 1.35
const SMOOTH := 14.0

## Height of the point the character rolls around (in the visual's own units).
const ROLL_PIVOT := 0.5
## Resting tilt of the sword: blade up and a little forward.
const SWORD_REST := -0.45

## Fighting pose: "", light1..light3, heavy, block, dodge, dead; and how far it is (0..1).
var action := ""
var action_t := 0.0
## heavy: part of the move spent winding up (the hit comes after it).
var heavy_windup := 0.6

var _phase := 0.0
var _time := 0.0
var _base: Dictionary = {}  # part -> starting position
var _sword: Node3D

@onready var _body: Node3D = %Body
@onready var _head: Node3D = %Head
@onready var _hand_l: Node3D = %HandL
@onready var _hand_r: Node3D = %HandR
@onready var _foot_l: Node3D = %FootL
@onready var _foot_r: Node3D = %FootR


func _ready() -> void:
	for part: Node3D in [_body, _head, _hand_l, _hand_r, _foot_l, _foot_r]:
		_base[part] = part.position
	_sword = _make_sword()
	_hand_r.add_child(_sword)


func _make_sword() -> Node3D:
	var sword := Node3D.new()
	sword.name = "Sword"
	var steel := _material(Color(0.84, 0.88, 0.94), 0.35)
	var gold := _material(Color(0.86, 0.66, 0.24), 0.5)
	var leather := _material(Color(0.36, 0.22, 0.13), 0.9)
	_box(sword, Vector3(0.06, 0.2, 0.06), Vector3(0, 0.0, 0), leather)
	_box(sword, Vector3(0.08, 0.06, 0.08), Vector3(0, -0.12, 0), gold)
	_box(sword, Vector3(0.3, 0.06, 0.08), Vector3(0, 0.12, 0), gold)
	_box(sword, Vector3(0.09, 0.66, 0.03), Vector3(0, 0.48, 0), steel)
	_box(sword, Vector3(0.05, 0.08, 0.03), Vector3(0, 0.85, 0), steel)
	sword.position = Vector3(0, 0.02, 0)
	return sword


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)


## Sets the fighting pose shown over the walking ("" for none) and how far it is (0..1).
func set_action(value: String, t: float) -> void:
	action = value
	action_t = clampf(t, 0.0, 1.0)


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
	var hand_r := Basis(Vector3.RIGHT, SWORD_REST)
	var hand_l := Basis.IDENTITY
	var lean := -0.15 * k if on_floor else 0.0
	var twist := 0.0
	var roll := 0.0
	var fast := false  # swings follow exactly, not smoothed
	var t := action_t
	var chest := Vector3(0.12, 0.05, -0.05)  # relative to the right hand's rest
	match action:
		"light1", "light2", "heavy":
			var from := -1.25
			var to := 1.25
			var e := 1.0 - pow(1.0 - t, 3.0)
			if action == "light2":
				from = 1.25
				to = -1.35
			elif action == "heavy":
				if t < heavy_windup:
					e = 0.0
					from = lerpf(0.0, -2.4, sin(t / heavy_windup * PI * 0.5))
				else:
					from = -2.4
					to = 2.3
					e = 1.0 - pow(1.0 - (t - heavy_windup) / (1.0 - heavy_windup), 3.0)
			var a := lerpf(from, to, e)
			var turn := Basis(Vector3.UP, a)
			targets[_hand_r] = chest + turn * Vector3(0, 0, -0.38) + Vector3(-0.12, 0.05, 0)
			hand_r = turn * Basis(Vector3.RIGHT, -PI * 0.5)
			targets[_hand_l] = Vector3(0.05, 0.02, -0.12)
			twist = a * 0.25
			lean = -0.12
			fast = true
		"light3":
			var e := 1.0 - pow(1.0 - t, 3.0)
			var p := lerpf(0.6, -2.0, e)
			var swing := Basis(Vector3.RIGHT, p)
			targets[_hand_r] = Vector3(-0.15, 0.12, -0.1) + swing * Vector3(0, 0.36, 0)
			hand_r = swing
			targets[_hand_l] = Vector3(0.05, 0.1, -0.15)
			lean = -0.25 * e
			fast = true
		"block":
			targets[_hand_r] = Vector3(-0.2, 0.12, -0.3)
			hand_r = Basis(Vector3.BACK, 1.15)
			targets[_hand_l] = Vector3(0.2, 0.06, -0.28)
			lean = 0.05
		"dodge":
			roll = -TAU * (1.0 - pow(1.0 - t, 2.0))
			for part: Node3D in [_hand_l, _hand_r]:
				targets[part] = Vector3(0, -0.1, -0.15)
			targets[_foot_l] = Vector3(0, 0.25, -0.1)
			targets[_foot_r] = Vector3(0, 0.25, -0.1)
			fast = true
		"dead":
			roll = PI * 0.5 * minf(1.0, t * 3.0)
			fast = true
	var w := 1.0 - exp(-SMOOTH * delta)
	var wf := 1.0 - exp(-SMOOTH * 3.0 * delta) if fast else w
	for part: Node3D in targets:
		var weight := wf if part == _hand_r or part == _hand_l else w
		part.position = part.position.lerp(_base[part] + targets[part], weight)
	_hand_r.basis = _hand_r.basis.orthonormalized().slerp(hand_r, wf)
	_hand_l.basis = _hand_l.basis.orthonormalized().slerp(hand_l, w)
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, w)
	_body.rotation.y = lerp_angle(_body.rotation.y, twist, wf)
	_head.rotation.x = _body.rotation.x * 0.5
	_head.rotation.y = _body.rotation.y * 0.5
	# rolling and falling turn the whole character around a point at its middle
	if action == "dodge" or action == "dead":
		rotation.x = roll
	else:
		rotation.x = lerp_angle(rotation.x, 0.0, wf)
	var pivot := Vector3(0, ROLL_PIVOT, 0)
	var turned := Basis(Vector3.RIGHT, rotation.x) * pivot
	position.x = 0.0
	position.z = 0.0
	position += Basis(Vector3.UP, rotation.y) * (pivot - turned) * scale.x
