class_name ShipModel
extends Node3D
## A two-masted voxel ship, built from boxes in code: the player's (warm wood, cream sails) or a pirate's (dark wood,
## black-red sails with a skull). The bow points to -Z, y = 0 is the waterline. It bobs on the waves, leans in turns,
## its sails open and furl, foam trails behind it, and it can go down (sink()).

const LENGTH := 14.5
## Half of the hull's width (m).
const BEAM_HALF := 2.3
## Where the guns stand along the hull (m), and their height.
const GUNS: Array[float] = [-2.4, -0.2, 2.0]
const GUN_Y := 1.75
## Where the helmsman stands.
const HELM := Vector3(0, 2.34, 5.2)
const SINK_TIME := 4.0

var pirate := false
## How open the sails are (0..1) and how the ship moves (set every frame by its owner).
var sails := 0.0
var speed := 0.0
var rudder := 0.0
var sinking := false

var _t := randf() * 10.0
var _sink_t := 0.0
var _shown_sails := 0.0
var _kick := 0.0
var _sail_nodes: Array[Node3D] = []
var _flag: Node3D
var _wake: CPUParticles3D
var _bow_foam: CPUParticles3D


static func create(is_pirate := false) -> ShipModel:
	var m := ShipModel.new()
	m.pirate = is_pirate
	m.name = "Model"
	m._build()
	return m


func _build() -> void:
	var wood := Color(0.26, 0.19, 0.17) if pirate else Color(0.55, 0.35, 0.2)
	var plank := Color(0.38, 0.29, 0.24) if pirate else Color(0.76, 0.57, 0.36)
	var trim := Color(0.55, 0.12, 0.12) if pirate else Color(0.14, 0.52, 0.58)
	var gold := Color(0.6, 0.58, 0.55) if pirate else Color(0.95, 0.76, 0.32)
	var iron := Color(0.2, 0.21, 0.25)
	var b := BoxMeshBuilder.new()
	# hull: [from z, to z, half width, deck height]
	var parts: Array[Vector4] = [Vector4(-7.6, -6.6, 0.5, 2.0), Vector4(-6.6, -5.4, 1.1, 1.9), Vector4(-5.4, -3.8, 1.7, 1.7),
		Vector4(-3.8, 3.2, 2.1, 1.4), Vector4(3.2, 6.6, 2.0, 2.3)]
	for p in parts:
		var mid := (p.x + p.y) * 0.5
		var len := p.y - p.x
		b.box(Vector3(p.z * 1.5, 0.8, len), Vector3(0, -0.7, mid), wood.darkened(0.35))
		b.box(Vector3(p.z * 2.0, p.w - 0.1 + 0.3, len), Vector3(0, (p.w - 0.1 - 0.3) * 0.5, mid), wood)
		b.box(Vector3(p.z * 2.0 - 0.3, 0.1, len), Vector3(0, p.w - 0.05, mid), plank)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(0.14, 0.2, len), Vector3(s * (p.z + 0.03), p.w - 0.42, mid), trim)
			b.box(Vector3(0.16, 0.16, len), Vector3(s * (p.z + 0.02), 0.35, mid), wood.darkened(0.2))
			b.box(Vector3(0.2, 0.5, len), Vector3(s * (p.z - 0.1), p.w + 0.22, mid), wood.lightened(0.08))
			b.box(Vector3(0.3, 0.1, len), Vector3(s * (p.z - 0.1), p.w + 0.52, mid), plank.lightened(0.1))
	# deck planks (darker seams)
	for i in 5:
		b.box(Vector3(0.05, 0.02, 7.0), Vector3(-1.4 + i * 0.7, 1.41, -0.3), plank.darkened(0.25))
	# bow: rail, bowsprit, figurehead
	b.box(Vector3(1.0, 0.5, 0.2), Vector3(0, 2.22, -7.5), wood.lightened(0.08))
	b.box(Vector3(0.22, 0.22, 3.4), Vector3(0, 2.7, -8.6), wood.lightened(0.15), Vector3(0.28, 0, 0))
	b.box(Vector3(0.34, 0.7, 0.4), Vector3(0, 1.5, -7.85), gold)
	b.box(Vector3(0.4, 0.36, 0.44), Vector3(0, 1.95, -8.0), gold.lightened(0.1))
	# stern: the raised deck's front with a door and steps, the back with windows and a lantern
	b.box(Vector3(3.8, 0.9, 0.12), Vector3(0, 1.85, 3.18), plank.darkened(0.1))
	b.box(Vector3(0.8, 0.85, 0.06), Vector3(-1.0, 1.82, 3.1), wood.darkened(0.3))
	for i in 3:
		b.box(Vector3(1.1, 0.3 * (i + 1), 0.3), Vector3(1.0, 1.4 + 0.15 * (i + 1), 2.4 + 0.3 * i), plank)
	b.box(Vector3(4.0, 0.5, 0.2), Vector3(0, 2.52, 6.5), wood.lightened(0.08))
	b.box(Vector3(4.3, 0.14, 0.34), Vector3(0, 2.84, 6.5), gold.darkened(0.1))
	b.box(Vector3(4.3, 0.14, 0.2), Vector3(0, 1.1, 6.66), gold.darkened(0.1))
	for x: float in [-1.2, 0.0, 1.2]:
		b.box(Vector3(0.82, 0.66, 0.1), Vector3(x, 1.65, 6.62), wood.darkened(0.3))
		b.box(Vector3(0.6, 0.44, 0.12), Vector3(x, 1.65, 6.65), Color(1.0, 0.5, 0.3) if pirate else Color(1.0, 0.86, 0.5))
	b.box(Vector3(0.12, 0.8, 0.12), Vector3(0, 3.1, 6.5), iron)
	b.box(Vector3(0.36, 0.4, 0.36), Vector3(0, 3.6, 6.5), Color(1.0, 0.45, 0.25) if pirate else Color(1.0, 0.88, 0.5))
	b.box(Vector3(0.46, 0.1, 0.46), Vector3(0, 3.85, 6.5), iron)
	b.box(Vector3(0.2, 2.2, 0.8), Vector3(0, 0.1, 6.95), wood.darkened(0.25))
	# helm
	b.box(Vector3(0.3, 0.9, 0.24), Vector3(0, 2.75, 4.25), wood.darkened(0.15))
	for k in 4:
		b.box(Vector3(1.15, 0.1, 0.1), Vector3(0, 3.2, 4.42), plank.darkened(0.15), Vector3(0, 0, PI * k / 4.0))
	b.box(Vector3(0.28, 0.28, 0.16), Vector3(0, 3.2, 4.42), gold)
	# guns
	for z in GUNS:
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(0.9, 0.3, 0.6), Vector3(s * 1.45, 1.55, z), wood.darkened(0.15))
			b.box(Vector3(1.5, 0.36, 0.36), Vector3(s * 1.85, GUN_Y + 0.06, z), iron)
			b.box(Vector3(0.2, 0.46, 0.46), Vector3(s * 2.55, GUN_Y + 0.06, z), iron.lightened(0.12))
			b.box(Vector3(0.24, 0.52, 0.8), Vector3(s * 2.02, GUN_Y - 0.02, z), wood.darkened(0.4))
	# hatch, barrels
	b.box(Vector3(1.3, 0.16, 1.1), Vector3(0, 1.48, -1.2), wood.darkened(0.2))
	for p: Vector3 in [Vector3(-0.7, 1.75, -4.6), Vector3(0.1, 1.75, -4.9)]:
		b.box(Vector3(0.55, 0.7, 0.55), p + Vector3(0, 0.3, 0), plank.darkened(0.15))
		b.box(Vector3(0.6, 0.1, 0.6), p + Vector3(0, 0.32, 0), iron)
	# masts with their yards and shrouds
	for mast: Vector2 in [Vector2(-3.1, 8.6), Vector2(1.0, 10.4)]:
		b.box(Vector3(0.34, mast.y, 0.34), Vector3(0, 1.2 + mast.y * 0.5, mast.x), wood.lightened(0.12))
		b.box(Vector3(0.9, 0.3, 0.9), Vector3(0, 1.2 + mast.y * 0.62, mast.x), wood)
		b.box(Vector3(5.2, 0.2, 0.2), Vector3(0, 1.2 + mast.y * 0.58, mast.x - 0.3), wood.lightened(0.12))
		b.box(Vector3(4.0, 0.18, 0.18), Vector3(0, 1.2 + mast.y * 0.93, mast.x - 0.3), wood.lightened(0.12))
		for s: float in [-1.0, 1.0]:
			var foot := Vector3(s * 2.0, 1.9, mast.x + 0.9)
			var top := Vector3(0, 1.2 + mast.y * 0.62, mast.x)
			var to := top - foot
			b.box(Vector3(0.05, to.length(), 0.05), (foot + top) * 0.5, Color(0.25, 0.2, 0.16),
				Quaternion(Vector3.UP, to.normalized()).get_euler())
	add_child(b.instance())
	_add_sail(Vector3(0, 1.2 + 8.6 * 0.58, -3.45), 4.8, 2.9, false)
	_add_sail(Vector3(0, 1.2 + 8.6 * 0.93, -3.45), 3.6, 2.5, false)
	_add_sail(Vector3(0, 1.2 + 10.4 * 0.58, 0.65), 5.0, 3.7, true)
	_add_sail(Vector3(0, 1.2 + 10.4 * 0.93, 0.65), 3.8, 3.1, false)
	_build_flag(trim if not pirate else Color(0.08, 0.08, 0.1))
	_wake = _foam(Vector3(0, 0.12, 6.8), Vector3(1.4, 0.05, 0.5), 26, 2.2, 0.55)
	_bow_foam = _foam(Vector3(0, 0.25, -6.6), Vector3(0.9, 0.1, 0.5), 14, 0.8, 0.35)
	_apply_sails()


## One square sail hanging from its yard: strips that bulge forward.
func _add_sail(at: Vector3, width: float, height: float, sign: bool) -> void:
	var cloth := Color(0.34, 0.1, 0.12) if pirate else Color(0.97, 0.93, 0.82)
	var stripe := Color(0.12, 0.1, 0.12) if pirate else Color(0.2, 0.6, 0.64)
	var b := BoxMeshBuilder.new()
	var n := 6
	for i in n:
		var k := (i + 0.5) / n
		var bulge := -sin(k * PI) * 0.45
		var w := width * (0.94 + 0.06 * k)
		b.box(Vector3(w, height / n + 0.02, 0.12), Vector3(0, -k * height, bulge), stripe if i == n - 1 or i == 0 and pirate else cloth)
	if sign:
		if pirate:  # a skull
			var bone := Color(0.93, 0.9, 0.82)
			for s: float in [-0.35, 0.35]:  # drawn on both faces
				b.box(Vector3(1.3, 0.95, 0.1), Vector3(0, -1.55, -0.42 + s * 0.6), bone)
				b.box(Vector3(0.8, 0.4, 0.1), Vector3(0, -2.2, -0.42 + s * 0.6), bone)
				for x: float in [-0.32, 0.32]:
					b.box(Vector3(0.32, 0.34, 0.14), Vector3(x, -1.6, -0.42 + s * 0.6), Color(0.1, 0.05, 0.06))
		else:  # a sun
			for s: float in [-0.35, 0.35]:
				b.box(Vector3(1.0, 1.0, 0.1), Vector3(0, -1.75, -0.42 + s * 0.6), Color(0.96, 0.72, 0.25))
				b.box(Vector3(1.0, 1.0, 0.08), Vector3(0, -1.75, -0.42 + s * 0.6), Color(0.96, 0.6, 0.2), Vector3(0, 0, PI / 4.0))
	var node := Node3D.new()
	node.position = at
	node.add_child(b.instance())
	add_child(node)
	_sail_nodes.append(node)


func _build_flag(color: Color) -> void:
	var b := BoxMeshBuilder.new()
	b.box(Vector3(0.06, 0.6, 0.5), Vector3(0, 0, 0.3), color)
	b.box(Vector3(0.06, 0.5, 0.45), Vector3(0.05, -0.03, 0.75), color.lightened(0.12))
	b.box(Vector3(0.06, 0.36, 0.35), Vector3(-0.03, -0.05, 1.12), color)
	_flag = b.instance()
	_flag.position = Vector3(0, 11.8, 1.0)
	add_child(_flag)


func _foam(at: Vector3, spread: Vector3, amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size, size * 0.3, size)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.98, 1.0, 0.75)
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = white
	p.mesh = box
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = spread
	p.direction = Vector3(0, 0.3, 1)
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, -0.4, 0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.6))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = shrink
	p.position = at
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func sink() -> void:
	sinking = true
	_sink_t = 0.0


## Up again (a new ship at the harbour).
func raise() -> void:
	sinking = false
	_sink_t = 0.0
	position = Vector3.ZERO
	rotation = Vector3.ZERO


func has_sunk() -> bool:
	return sinking and _sink_t >= SINK_TIME


## The hull jerks away from its own broadside (side: 1 starboard, -1 port) or a hit.
func kick(side: float) -> void:
	_kick = side


## Muzzle of a gun in this model's space.
static func muzzle(gun: int, side: float) -> Vector3:
	return Vector3(side * 2.75, GUN_Y + 0.06, GUNS[gun])


## Whether a point in the ship's space is inside its hull (reach: how far around counts too).
static func hull_has(p: Vector3, reach := 0.3) -> bool:
	return absf(p.x) <= BEAM_HALF + reach and absf(p.z) <= LENGTH * 0.5 + reach and p.y > -1.2 and p.y < 3.4 + reach


func _process(delta: float) -> void:
	_t += delta
	_shown_sails = move_toward(_shown_sails, 0.0 if sinking else sails, delta * 1.2)
	_apply_sails()
	_kick = move_toward(_kick, 0.0, delta * 2.2)
	var moving := absf(speed) > 1.2 and not sinking
	_wake.emitting = moving
	_bow_foam.emitting = speed > 4.0 and not sinking
	if _flag:
		_flag.rotation.y = sin(_t * 3.1) * 0.35
	if sinking:
		_sink_t += delta
		var k := clampf(_sink_t / SINK_TIME, 0.0, 1.0)
		position.y = -8.0 * k * k
		rotation = Vector3(0.5 * k, 0.0, 0.35 * smoothstep(0.0, 0.5, k))
		return
	position.y = bob(_t)
	rotation.x = sin(_t * 0.8) * 0.018 + clampf(speed, 0.0, 12.0) * 0.0022
	rotation.z = sin(_t * 1.05 + 1.0) * 0.025 - rudder * clampf(absf(speed) / 10.0, 0.0, 1.0) * -0.09 + _kick * 0.09


static func bob(t: float) -> float:
	return sin(t * 1.1) * 0.09 + sin(t * 0.63 + 2.0) * 0.06


func _apply_sails() -> void:
	for node in _sail_nodes:
		node.scale = Vector3(1.0, lerpf(0.12, 1.0, _shown_sails), lerpf(0.4, 1.0, _shown_sails))
