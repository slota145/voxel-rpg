class_name WaterMark
extends Node3D
## A red warning on the water (decals do not show on the see-through sea, so these are flat meshes): a ring where a
## ball will fall, or a strip where a tentacle or a beast will strike. Fills up until the hit, then goes away.

const COLOR := Color(1.0, 0.22, 0.12)
const HEIGHT := 0.14

var time := 1.0
var _t := 0.0
var _fill := Node3D.new()
var _line := false


static func ring(parent: Node, at: Vector3, radius: float, seconds: float) -> WaterMark:
	var m := WaterMark.new()
	m.time = seconds
	var outer := TorusMesh.new()
	outer.inner_radius = radius * 0.88
	outer.outer_radius = radius
	outer.rings = 20
	outer.ring_segments = 4
	m._mesh(outer, 0.95, m).scale.y = 0.1
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 20
	disc.rings = 1
	m._mesh(disc, 0.4, m._fill)
	return m._start(parent, at)


## A strip of a length and half-width starting at a point and going along a direction.
static func strip(parent: Node, at: Vector3, dir: Vector3, length: float, half: float, seconds: float) -> WaterMark:
	var m := WaterMark.new()
	m.time = seconds
	m._line = true
	for s: float in [-1.0, 1.0]:
		var edge := BoxMesh.new()
		edge.size = Vector3(0.14, 0.03, length)
		m._mesh(edge, 0.95, m).position = Vector3(s * half, 0, -length * 0.5)
	var box := BoxMesh.new()
	box.size = Vector3(half * 2.0, 0.02, length)
	m._mesh(box, 0.4, m._fill).position = Vector3(0, 0, -length * 0.5)
	m.rotation.y = atan2(-dir.x, -dir.z)
	return m._start(parent, at)


func _mesh(mesh: PrimitiveMesh, alpha: float, under: Node3D) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(COLOR, alpha)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = 1  # over the sea
	mesh.material = material
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(m)
	return m


func _start(parent: Node, at: Vector3) -> WaterMark:
	add_child(_fill)
	parent.add_child(self)
	global_position = Vector3(at.x, at.y + HEIGHT, at.z)
	_show(0.02)
	return self


func _show(k: float) -> void:
	_fill.scale = Vector3(1.0, 1.0, k) if _line else Vector3(k, 1.0, k)


func _process(delta: float) -> void:
	_t += delta
	_show(clampf(_t / time, 0.02, 1.0))
	if _t >= time:
		queue_free()
