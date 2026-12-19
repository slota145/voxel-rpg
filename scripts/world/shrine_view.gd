class_name ShrineView
extends Node3D
## A fast travel shrine in the world: a stone pillar with a floating crystal. Discovered shrines glow and send
## a beam of light up into the sky, so they can be found again from far away. Built in code (no scene file).

const STONE := Color(0.62, 0.62, 0.66)
const DARK_CRYSTAL := Color(0.45, 0.5, 0.6)
const LIGHT := Color(0.45, 0.95, 1.0)
const SPIN := 0.8  # radians per second

var shrine: RegionPlaces.Shrine
var discovered := false

var _crystal: MeshInstance3D
var _crystal_material := StandardMaterial3D.new()
var _beam: MeshInstance3D
var _time := 0.0


## Builds the shrine for a place; block_size: metres per block.
func setup(place: RegionPlaces.Shrine, block_size: float, is_discovered: bool) -> void:
	shrine = place
	name = "Shrine_" + place.id
	position = Vector3((place.column.x + 0.5) * block_size, place.height * block_size, (place.column.y + 0.5) * block_size)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = STONE
	stone.roughness = 0.9
	_add_box(Vector3(2.2, 0.3, 2.2), Vector3(0, 0.15, 0), stone)
	_add_box(Vector3(1.4, 0.3, 1.4), Vector3(0, 0.45, 0), stone)
	_add_box(Vector3(0.7, 2.0, 0.7), Vector3(0, 1.6, 0), stone)
	_add_box(Vector3(1.0, 0.25, 1.0), Vector3(0, 2.7, 0), stone)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.85, 1.0)
	shape.shape = box
	shape.position = Vector3(0, 1.425, 0)
	body.add_child(shape)
	var base := CollisionShape3D.new()
	var base_box := BoxShape3D.new()
	base_box.size = Vector3(2.2, 0.6, 2.2)
	base.shape = base_box
	base.position = Vector3(0, 0.3, 0)
	body.add_child(base)
	add_child(body)

	_crystal = MeshInstance3D.new()
	var gem := BoxMesh.new()
	gem.size = Vector3(0.55, 0.55, 0.55)
	gem.material = _crystal_material
	_crystal.mesh = gem
	_crystal.position = Vector3(0, 3.5, 0)
	_crystal.rotation = Vector3(deg_to_rad(45), 0, deg_to_rad(35))
	add_child(_crystal)

	_beam = MeshInstance3D.new()
	var beam := CylinderMesh.new()
	beam.top_radius = 0.12
	beam.bottom_radius = 0.12
	beam.height = 80.0
	beam.radial_segments = 6
	beam.rings = 1
	var beam_material := StandardMaterial3D.new()
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_material.albedo_color = Color(LIGHT, 0.35)
	beam_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material = beam_material
	_beam.mesh = beam
	_beam.position = Vector3(0, 3.5 + 40.0, 0)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	set_discovered(is_discovered)


func set_discovered(value: bool) -> void:
	discovered = value
	_crystal_material.albedo_color = LIGHT if value else DARK_CRYSTAL
	_crystal_material.emission_enabled = value
	_crystal_material.emission = LIGHT
	_crystal_material.emission_energy_multiplier = 1.5
	_beam.visible = value


func _process(delta: float) -> void:
	_time += delta
	_crystal.rotate_y(SPIN * delta * (2.0 if discovered else 1.0))
	_crystal.position.y = 3.5 + sin(_time * 1.6) * 0.12


func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	add_child(instance)
