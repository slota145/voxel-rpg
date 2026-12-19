class_name LootBag
extends Node3D
## Loot on the ground (GDD 8): a small sack glowing in the colour of its rarest item, with a beam of light for
## rare and better items. Walking up to it picks it up (World.update_loot).

const BEAM_FROM := 2  # rarity index (rare) from which a beam of light shows

var items: Array[Item] = []
## Materials in the bag: material id -> count (they take no bag places).
var materials: Dictionary = {}
var _time := 0.0
var _sack := Node3D.new()
var _glow := StandardMaterial3D.new()


static func create(bag_items: Array[Item], config: LootConfig, bag_materials := {}) -> LootBag:
	var bag := LootBag.new()
	bag.items = bag_items
	bag.materials = bag_materials
	bag.name = "LootBag"
	bag._build(config)
	return bag


## Index of the rarest item's rarity (0 = common).
func best_rank(config: LootConfig) -> int:
	var best := 0
	for item in items:
		best = maxi(best, config.rarities.find(item.rarity))
	return best


func _build(config: LootConfig) -> void:
	var rank := best_rank(config)
	var color := config.rarities[rank].color if not items.is_empty() else Color(0.95, 0.9, 0.75)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.62, 0.46, 0.28)
	cloth.roughness = 0.95
	var rope := StandardMaterial3D.new()
	rope.albedo_color = color
	rope.emission_enabled = true
	rope.emission = color
	rope.emission_energy_multiplier = 0.8
	add_child(_sack)
	_box(_sack, Vector3(0.5, 0.42, 0.46), Vector3(0, 0.21, 0), cloth)
	_box(_sack, Vector3(0.3, 0.14, 0.28), Vector3(0, 0.48, 0), cloth)
	_box(_sack, Vector3(0.34, 0.06, 0.32), Vector3(0, 0.42, 0), rope)
	# glowing ring on the ground
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.albedo_color = Color(color, 0.45)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.55
	ring.bottom_radius = 0.55
	ring.height = 0.02
	ring.radial_segments = 16
	ring.material = _glow
	var ring_mesh := MeshInstance3D.new()
	ring_mesh.mesh = ring
	ring_mesh.position.y = 0.03
	ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_mesh)
	if rank >= BEAM_FROM:
		var beam := CylinderMesh.new()
		beam.top_radius = 0.06
		beam.bottom_radius = 0.1
		beam.height = 6.0
		beam.radial_segments = 6
		beam.rings = 1
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		light.albedo_color = Color(color, 0.4)
		beam.material = light
		var beam_mesh := MeshInstance3D.new()
		beam_mesh.mesh = beam
		beam_mesh.position.y = 3.0
		beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam_mesh)


func _process(delta: float) -> void:
	_time += delta
	_sack.position.y = 0.08 + sin(_time * 2.5) * 0.06
	_sack.rotation.y += delta * 0.8
	_glow.albedo_color.a = 0.3 + 0.2 * sin(_time * 3.0)


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.layers = 2
	parent.add_child(m)
