class_name BoxMeshBuilder
extends RefCounted
## Puts many coloured boxes into one mesh (vertex colours, one material): a whole ship costs one draw call.

var _tool := SurfaceTool.new()
var _count := 0


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## A box around a middle point, turned by euler angles (radians).
func box(size: Vector3, at: Vector3, color: Color, turned := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(turned)
	var h := size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			if s > 0.0:
				var w := u
				u = v
				v = w
			var c := n * h[axis]
			var corners: Array[Vector3] = [c - u - v, c + u - v, c + u + v, c - u + v]
			_tool.set_normal(basis * n)
			_tool.set_color(color)
			for i: int in [0, 1, 2, 0, 2, 3]:
				_tool.set_normal(basis * n)
				_tool.set_color(color)
				_tool.add_vertex(at + basis * corners[i])
	_count += 1


## The mesh as a node, on the characters' render layer.
func instance(emission := 0.0) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.9
	if emission > 0.0:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var m := MeshInstance3D.new()
	m.mesh = _tool.commit()
	m.material_override = material
	m.layers = 2
	return m
