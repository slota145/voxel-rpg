class_name EnchantEffect
extends Node3D
## How an enchant's effect looks for a moment (the damage is done by PlayerCombat):
## a ring of force spreading on the ground, a lightning beam, or a ghostly axe sweeping around the player.
## Bright (they glow), with a core and a halo, flying sparks and, for the axe, fading afterimages.

const TIME := {Enchant.Effect.SHOCKWAVE: 0.6, Enchant.Effect.LIGHTNING: 0.45, Enchant.Effect.PHANTOM_AXE: 0.65}

var enchant: Enchant
var _t := 0.0
var _material := StandardMaterial3D.new()
var _core := StandardMaterial3D.new()
var _shape := Node3D.new()
var _ghosts: Array[Node3D] = []


static func spawn(parent: Node, enchant_value: Enchant, at: Vector3, forward: Vector3) -> EnchantEffect:
	var e := EnchantEffect.new()
	e.enchant = enchant_value
	parent.add_child(e)
	e.global_position = at
	e.rotation.y = atan2(-forward.x, -forward.z)
	e._build()
	return e


func _build() -> void:
	for m in [_material, _core]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color(enchant.color * 1.8, 0.8)  # over 1: it blooms
	_core.albedo_color = Color(Color.WHITE.lerp(enchant.color, 0.3) * 2.2, 0.9)
	add_child(_shape)
	var parent := get_parent()
	FxBits.sparks(parent, global_position + Vector3(0, 0.6, 0), enchant.color.lightened(0.3), 16, 1.4)
	match enchant.effect:
		Enchant.Effect.SHOCKWAVE:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.85
			ring.outer_radius = 1.0
			ring.rings = 32
			ring.ring_segments = 6
			ring.material = _material
			_add(ring, Vector3(0, 0.3, 0))
			var inner := TorusMesh.new()
			inner.inner_radius = 0.6
			inner.outer_radius = 0.7
			inner.rings = 32
			inner.ring_segments = 4
			inner.material = _core
			_add(inner, Vector3(0, 0.15, 0))
			var disc := CylinderMesh.new()
			disc.top_radius = 0.95
			disc.bottom_radius = 0.95
			disc.height = 0.04
			disc.radial_segments = 32
			var floor_glow := StandardMaterial3D.new()
			floor_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			floor_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			floor_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			floor_glow.albedo_color = Color(enchant.color, 0.25)
			disc.material = floor_glow
			_add(disc, Vector3(0, 0.08, 0))
			FxBits.dust(parent, global_position + Vector3(0, 0.1, 0), 12, 1.6, Color(0.75, 0.66, 0.5))
		Enchant.Effect.LIGHTNING:
			# a zigzag of thin boxes ahead
			var steps := 8
			var prev := Vector3.ZERO
			for i in steps:
				var next := Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.25), -enchant.size * (i + 1) / steps)
				for layer in 2:
					var piece := BoxMesh.new()
					var thick := 0.26 if layer == 0 else 0.08
					piece.size = Vector3(thick, thick, prev.distance_to(next) + 0.08)
					piece.material = _material if layer == 0 else _core
					var m := _add(piece, (prev + next) * 0.5)
					m.basis = Basis.looking_at(next - prev, Vector3.UP)
				if i % 2 == 1:
					FxBits.sparks(parent, global_transform * next, enchant.color.lightened(0.4), 5, 0.8)
				prev = next
		Enchant.Effect.PHANTOM_AXE:
			var handle := BoxMesh.new()
			handle.size = Vector3(0.12, 0.12, enchant.size)
			handle.material = _material
			_add(handle, Vector3(0, 1.0, -enchant.size * 0.5))
			var blade := BoxMesh.new()
			blade.size = Vector3(0.15, 1.1, 0.8)
			blade.material = _material
			_add(blade, Vector3(0, 1.0, -enchant.size + 0.3))
			var edge := BoxMesh.new()
			edge.size = Vector3(0.18, 1.14, 0.12)
			edge.material = _core
			_add(edge, Vector3(0, 1.0, -enchant.size - 0.08))
			# afterimages: fainter copies lagging behind the sweep
			for g in 3:
				var ghost := _shape.duplicate() as Node3D
				var gm := _material.duplicate() as StandardMaterial3D
				gm.albedo_color.a = 0.35 - g * 0.1
				for child in ghost.get_children():
					(child as MeshInstance3D).material_override = gm
				add_child(ghost)
				_ghosts.append(ghost)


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
	_t = part * float(TIME[enchant.effect])
	_process(0.0)
	process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_t += delta
	var length: float = TIME[enchant.effect]
	var k := clampf(_t / length, 0.0, 1.0)
	match enchant.effect:
		Enchant.Effect.SHOCKWAVE:
			var r := lerpf(0.5, enchant.size, 1.0 - pow(1.0 - k, 2.0))
			_shape.scale = Vector3(r, 1.0 + 2.0 * (1.0 - k), r)
		Enchant.Effect.LIGHTNING:
			_shape.visible = fmod(_t, 0.08) < 0.05 or k > 0.5
		Enchant.Effect.PHANTOM_AXE:
			_shape.rotation.y = -TAU * (1.0 - pow(1.0 - k, 2.0))
			for g in _ghosts.size():
				var gk := maxf(0.0, k - 0.06 * (g + 1))
				_ghosts[g].rotation.y = -TAU * (1.0 - pow(1.0 - gk, 2.0))
	var fade := 1.0 - k * k
	_material.albedo_color.a = 0.85 * fade
	_core.albedo_color.a = 0.95 * fade
	if k >= 1.0:
		queue_free()
