class_name FxBits
extends Node3D
## Small flying blocks for a moment: hit sparks, dust puffs, an enemy breaking into blocks, legend sparkles.
## Each block flies with its own velocity, falls with gravity, bounces once on the ground (floor height) and
## shrinks and fades away. Cheap: a few boxes, no physics engine. Created by the static helpers below.

const SPARK_COLOR := Color(1.0, 0.92, 0.6)

var life := 0.6
var gravity := 9.0
var floor_y := -INF
var drag := 0.0
var spin := 8.0
var _t := 0.0
var _bits: Array[MeshInstance3D] = []
var _vel: Array[Vector3] = []
var _rot: Array[Vector3] = []
var _size: Array[float] = []
var _materials: Array[StandardMaterial3D] = []


## Hit sparks: a quick spray of bright little blocks.
static func sparks(parent: Node, at: Vector3, color := SPARK_COLOR, count := 10, power := 1.0) -> FxBits:
	var fx := FxBits.new()
	fx.life = 0.35
	fx.gravity = 6.0
	fx.drag = 3.0
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)).normalized()
		fx._add(dir * randf_range(3.0, 7.0) * power, randf_range(0.05, 0.11), color, true)
	return fx._start(parent, at)


## A puff of dust on the ground (rolls, landings, running steps, heavy hits).
static func dust(parent: Node, at: Vector3, count := 6, size := 1.0, color := Color(0.9, 0.84, 0.7)) -> FxBits:
	var fx := FxBits.new()
	fx.life = 0.55
	fx.gravity = -0.8
	fx.drag = 4.0
	fx.spin = 2.0
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 0.5), randf_range(-1, 1)).normalized()
		fx._add(dir * randf_range(1.0, 2.6) * size, randf_range(0.12, 0.22) * size, Color(color, 0.55), false)
	return fx._start(parent, at)


## A defeated enemy breaks into blocks of its colours that jump, bounce and fade.
static func shatter(parent: Node, at: Vector3, colors: Array[Color], body_size: float, ground_y: float) -> FxBits:
	var fx := FxBits.new()
	fx.life = 1.3
	fx.gravity = 14.0
	fx.floor_y = ground_y
	fx.drag = 0.6
	var count := clampi(int(10 + body_size * 10), 10, 28)
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.4, 1.4), randf_range(-1, 1)).normalized()
		var c: Color = colors[i % colors.size()] if not colors.is_empty() else Color.GRAY
		var bit := fx._add(dir * randf_range(2.5, 6.0), randf_range(0.1, 0.2) * clampf(body_size, 0.7, 2.0), c, false)
		bit.position = Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 1.0) * body_size, randf_range(-0.3, 0.3))
	return fx._start(parent, at)


## Cracks in the ground where a slam hit: dark lines spreading out from the spot, fading after a while.
static func crack(parent: Node, at: Vector3, size := 1.0) -> FxBits:
	var fx := FxBits.new()
	fx.life = 1.6
	fx.gravity = 0.0
	fx.spin = 0.0
	var count := 6 + int(size * 2.0)
	for i in count:
		var angle := TAU * (i + randf_range(-0.3, 0.3)) / count
		var length := randf_range(0.35, 0.8) * size
		var bit := fx._add(Vector3.ZERO, 1.0, Color(0.22, 0.17, 0.12, 0.85), false)
		(bit.mesh as BoxMesh).size = Vector3(0.07, 0.03, length)
		bit.rotation.y = angle
		bit.position = Vector3(sin(angle), 0, cos(angle)) * (length * 0.5 + 0.1) + Vector3(0, 0.02, 0)
	return fx._start(parent, at)


## A ring of dust rolling outwards along the ground (slams).
static func ring(parent: Node, at: Vector3, size := 1.0, color := Color(0.9, 0.84, 0.7)) -> FxBits:
	var fx := FxBits.new()
	fx.life = 0.6
	fx.gravity = -0.5
	fx.drag = 3.5
	fx.spin = 2.0
	var count := int(12 * size) + 4
	for i in count:
		var angle := TAU * i / count
		var dir := Vector3(sin(angle), randf_range(0.05, 0.25), cos(angle))
		fx._add(dir * randf_range(4.0, 6.0) * size, randf_range(0.14, 0.24) * size, Color(color, 0.6), false)
	return fx._start(parent, at)


func _add(velocity: Vector3, size: float, color: Color, glow: bool) -> MeshInstance3D:
	var material: StandardMaterial3D = null
	for m in _materials:
		if m.albedo_color.is_equal_approx(color):
			material = m
	if material == null:
		material = StandardMaterial3D.new()
		material.albedo_color = color
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = Color(color * 2.0, color.a)  # bright enough to bloom
		_materials.append(material)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * size
	box.material = material
	var bit := MeshInstance3D.new()
	bit.mesh = box
	bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bit)
	_bits.append(bit)
	_vel.append(velocity)
	_rot.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin)
	_size.append(size)
	return bit


func _start(parent: Node, at: Vector3) -> FxBits:
	top_level = true
	parent.add_child(self)
	global_position = at
	return self


func _process(delta: float) -> void:
	_t += delta
	var k := _t / life
	if k >= 1.0:
		queue_free()
		return
	for i in _bits.size():
		var bit := _bits[i]
		_vel[i].y -= gravity * delta
		_vel[i] *= maxf(0.0, 1.0 - drag * delta)
		bit.position += _vel[i] * delta
		if global_position.y + bit.position.y < floor_y + _size[i] * 0.5 and _vel[i].y < 0.0:
			bit.position.y = floor_y - global_position.y + _size[i] * 0.5
			_vel[i] = Vector3(_vel[i].x * 0.6, -_vel[i].y * 0.35, _vel[i].z * 0.6)
			_rot[i] *= 0.5
		bit.rotation += _rot[i] * delta
		bit.scale = Vector3.ONE * clampf((1.0 - k) * 2.0, 0.0, 1.0)
	var fade := clampf((1.0 - k) * 2.5, 0.0, 1.0)
	for m in _materials:
		m.albedo_color.a = minf(m.albedo_color.a, fade)
