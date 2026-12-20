class_name WeaponTrail
extends MeshInstance3D
## A glowing ribbon behind a swinging weapon: remembers where the blade's base and tip were over the last
## moments and draws a strip between them that fades towards its end. Lives in world space (top_level).
## The owner calls record(base, tip, boost) every frame while swinging and stop() when the swing ends;
## near the impact (boost) the ribbon gets wider and brighter.

const LIFE := 0.16
const MAX_POINTS := 24

var color := Color(1.0, 1.0, 1.0, 0.55)
var _points: Array[Dictionary] = []  # {base, tip, t}
var _time := 0.0
var _imesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _active := false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	material_override = _material


## boost (0..1): how close the blow is to landing; the ribbon is wider and brighter there.
func record(base: Vector3, tip: Vector3, boost := 0.0) -> void:
	_active = true
	# a wider ribbon: reaching further down the blade and a little past the tip
	var wide := base.lerp(tip, -0.35 * boost)
	var past := tip + (tip - base).normalized() * 0.12 * boost
	_points.append({"base": wide, "tip": past, "t": _time, "boost": boost})
	if _points.size() > MAX_POINTS:
		_points.pop_front()


func stop() -> void:
	_active = false


func is_empty() -> bool:
	return _points.is_empty()


func _process(delta: float) -> void:
	_time += delta
	while not _points.is_empty() and _time - float(_points[0].t) > LIFE:
		_points.pop_front()
	_imesh.clear_surfaces()
	if _points.size() < 2:
		return
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in _points:
		var k := clampf(1.0 - (_time - float(p.t)) / LIFE, 0.0, 1.0)
		var boost := float(p.get("boost", 0.0))
		var c := Color(color * (1.0 + 0.8 * boost), minf(1.0, color.a * (1.0 + 1.2 * boost)) * k * k)
		_imesh.surface_set_color(Color(c, 0.0))
		_imesh.surface_add_vertex(p.base)
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p.tip)
	_imesh.surface_end()
