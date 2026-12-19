class_name ItemModels
extends RefCounted
## Models of worn items, built from boxes in code: weapons and shields held in a hand. Colours come from the
## item's material tier (copper, iron, silver... LootConfig.tier_colors); legendary weapons glow in their colour.
## A held model points along +Y from the hand (the grip is at the origin).


## A weapon or shield model for an item; null for items that are not held.
static func held(item: Item, config: LootConfig) -> Node3D:
	if item == null:
		return null
	var tier := config.tier_of(item.level)
	var fams := item.base.materials
	var main := config.tier_color(fams[0], tier) if fams.size() > 0 else Color.GRAY
	var second := config.tier_color(fams[1], tier) if fams.size() > 1 else main.darkened(0.3)
	var root := Node3D.new()
	root.name = "Held"
	var metal := _material(main, 0.35, item.legend.color if item.legend else Color.BLACK)
	var grip := _material(second, 0.85)
	var big := 1.35 if item.is_two_handed() else 1.0
	match item.base.kind:
		"sword":
			var gold := _material(Color(0.86, 0.66, 0.24), 0.5)
			_box(root, Vector3(0.06, 0.2 * big, 0.06), Vector3(0, 0.0, 0), grip)
			_box(root, Vector3(0.08, 0.06, 0.08), Vector3(0, -0.12 * big, 0), gold)
			_box(root, Vector3(0.3 * big, 0.06, 0.08), Vector3(0, 0.12 * big, 0), gold)
			_box(root, Vector3(0.09 * big, 0.66 * big, 0.03), Vector3(0, 0.12 * big + 0.36 * big, 0), metal)
			_box(root, Vector3(0.05 * big, 0.08, 0.03), Vector3(0, 0.12 * big + 0.73 * big, 0), metal)
		"axe":
			var length := 0.72 * big
			_box(root, Vector3(0.06, length, 0.06), Vector3(0, length * 0.5 - 0.12, 0), grip)
			_box(root, Vector3(0.06, 0.34 * big, 0.3 * big), Vector3(0, length - 0.2 * big, -0.17 * big), metal)
			_box(root, Vector3(0.07, 0.1, 0.1), Vector3(0, length - 0.2 * big, 0.06), metal)
		"hammer":
			var length := 0.7 * big
			_box(root, Vector3(0.07, length, 0.07), Vector3(0, length * 0.5 - 0.12, 0), grip)
			_box(root, Vector3(0.22 * big, 0.24 * big, 0.42 * big), Vector3(0, length - 0.1 * big, 0), metal)
		"shield":
			var face := _material(second if fams[0] == "wood" else main, 0.7)
			var rim := _material(main if fams[0] == "wood" else second, 0.4)
			_box(root, Vector3(0.6, 0.66, 0.08), Vector3(0, 0.1, 0), face)
			_box(root, Vector3(0.66, 0.06, 0.1), Vector3(0, 0.44, 0), rim)
			_box(root, Vector3(0.66, 0.06, 0.1), Vector3(0, -0.24, 0), rim)
			_box(root, Vector3(0.16, 0.16, 0.06), Vector3(0, 0.1, -0.06), rim)
		_:
			return null
	return root


## Colour of a worn item's main material (armour colours on the character).
static func main_color(item: Item, config: LootConfig) -> Color:
	var fams := item.base.materials
	return config.tier_color(fams[0], config.tier_of(item.level)) if fams.size() > 0 else Color.GRAY


static func second_color(item: Item, config: LootConfig) -> Color:
	var fams := item.base.materials
	return config.tier_color(fams[1], config.tier_of(item.level)) if fams.size() > 1 else main_color(item, config).darkened(0.25)


static func _material(color: Color, roughness: float, glow := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = 0.6
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.layers = 2  # characters: attack warnings are not drawn on them
	parent.add_child(instance)
	return instance
