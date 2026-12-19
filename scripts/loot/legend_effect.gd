class_name LegendEffect
extends Node3D
## How a legendary effect looks for a moment (the damage is done by PlayerCombat):
## a ring of force spreading on the ground, a lightning beam, or a ghostly axe sweeping around the player.

const TIME := {Legend.Effect.SHOCKWAVE: 0.6, Legend.Effect.LIGHTNING: 0.45, Legend.Effect.PHANTOM_AXE: 0.65}

var legend: Legend
var _t := 0.0
var _material := StandardMaterial3D.new()
var _shape := Node3D.new()


static func spawn(parent: Node, legend_value: Legend, at: Vector3, forward: Vector3) -> LegendEffect:
	var e := LegendEffect.new()
	e.legend = legend_value
	parent.add_child(e)
	e.global_position = at
	e.rotation.y = atan2(-forward.x, -forward.z)
	e._build()
	return e


func _build() -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(legend.color, 0.8)
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_shape)
	match legend.effect:
		Legend.Effect.SHOCKWAVE:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.85
			ring.outer_radius = 1.0
			ring.rings = 32
			ring.ring_segments = 6
			ring.material = _material
			_add(ring, Vector3(0, 0.3, 0))
		Legend.Effect.LIGHTNING:
			# a zigzag of thin boxes ahead
			var steps := 8
			var prev := Vector3.ZERO
			for i in steps:
				var next := Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.25), -legend.size * (i + 1) / steps)
				var piece := BoxMesh.new()
				piece.size = Vector3(0.16, 0.16, prev.distance_to(next) + 0.08)
				piece.material = _material
				var m := _add(piece, (prev + next) * 0.5)
				m.basis = Basis.looking_at(next - prev, Vector3.UP)
				prev = next
		Legend.Effect.PHANTOM_AXE:
			var handle := BoxMesh.new()
			handle.size = Vector3(0.12, 0.12, legend.size)
			handle.material = _material
			_add(handle, Vector3(0, 1.0, -legend.size * 0.5))
			var blade := BoxMesh.new()
			blade.size = Vector3(0.15, 1.1, 0.8)
			blade.material = _material
			_add(blade, Vector3(0, 1.0, -legend.size + 0.3))


func _add(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = Enemy.CHARACTER_LAYER
	_shape.add_child(m)
	return m


## Shows the effect at a moment of its life (0..1) and stops it there (screenshots).
func freeze_at(part: float) -> void:
	_t = part * float(TIME[legend.effect])
	_process(0.0)
	process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_t += delta
	var length: float = TIME[legend.effect]
	var k := clampf(_t / length, 0.0, 1.0)
	match legend.effect:
		Legend.Effect.SHOCKWAVE:
			var r := lerpf(0.5, legend.size, 1.0 - pow(1.0 - k, 2.0))
			_shape.scale = Vector3(r, 1.0 + 2.0 * (1.0 - k), r)
		Legend.Effect.LIGHTNING:
			_shape.visible = fmod(_t, 0.08) < 0.05 or k > 0.5
		Legend.Effect.PHANTOM_AXE:
			_shape.rotation.y = -TAU * (1.0 - pow(1.0 - k, 2.0))
	_material.albedo_color.a = 0.85 * (1.0 - k * k)
	if k >= 1.0:
		queue_free()
