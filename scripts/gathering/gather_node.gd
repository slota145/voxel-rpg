class_name GatherNode
extends Node3D
## How a gathering spot looks (GDD 9), built from boxes: a grey rock with ore chunks sticking out, a young
## white-barked birch (slim and small, unlike the round forest trees), a sunbell plant with glowing yellow
## bells. Once gathered: the bare rock, a stump, a few leaves; it grows back later (GatherSpawner).

var spot: GatherSpots.Spot
var gathered := false

var _full := Node3D.new()  # what goes away when gathered
var _left := Node3D.new()  # what stays
var _time := 0.0
var _sway: Array[Node3D] = []


static func create(gather_spot: GatherSpots.Spot, loot: LootConfig, block_size: float) -> GatherNode:
	var node := GatherNode.new()
	node.spot = gather_spot
	node.name = "Gather_" + gather_spot.id
	node.position = Vector3((gather_spot.column.x + 0.5) * block_size, gather_spot.ground * block_size, (gather_spot.column.y + 0.5) * block_size)
	node.rotation.y = float(gather_spot.hash % 360) * PI / 180.0
	node._build(loot)
	return node


func _build(loot: LootConfig) -> void:
	add_child(_full)
	add_child(_left)
	var h := spot.hash
	var color := loot.tier_color(spot.type.family, spot.type.tier)
	match spot.type.kind:
		"ore":
			var stone := _mat(Color(0.52, 0.53, 0.55), 0.95)
			var dark := _mat(Color(0.42, 0.43, 0.46), 0.95)
			_box(_left, Vector3(1.1, 0.7, 0.9), Vector3(0, 0.35, 0), stone)
			_box(_left, Vector3(0.7, 0.5, 0.6), Vector3(0.45, 0.25, 0.35), dark)
			_box(_left, Vector3(0.6, 0.45, 0.55), Vector3(-0.4, 0.22, -0.3), dark)
			_box(_left, Vector3(0.55, 0.35, 0.5), Vector3(0.1, 0.85, -0.05), stone)
			var ore := _mat(color, 0.35, 0.6)
			ore.emission_enabled = true
			ore.emission = color
			ore.emission_energy_multiplier = 0.25
			var chunks := [Vector3(0.3, 0.6, -0.42), Vector3(-0.5, 0.45, 0.1), Vector3(0.58, 0.35, 0.0),
				Vector3(-0.05, 1.02, 0.1), Vector3(0.2, 0.25, 0.62), Vector3(-0.3, 0.7, 0.35)]
			for i in chunks.size():
				var s := 0.16 + float((h >> i) % 3) * 0.04
				var c := _box(_full, Vector3(s, s, s), chunks[i], ore)
				c.rotation = Vector3(0.4 * i, 0.7 * i, 0.2)
		"wood":
			var bark := _mat(color, 0.9)
			var marks := _mat(Color(0.12, 0.12, 0.12), 0.9)
			var leaves := _mat(Color(0.62, 0.8, 0.3), 0.85)
			var leaves_alt := _mat(Color(0.75, 0.85, 0.35), 0.85)
			_box(_left, Vector3(0.24, 0.35, 0.24), Vector3(0, 0.175, 0), bark)
			var tree := Node3D.new()
			_full.add_child(tree)
			_sway.append(tree)
			var height := 2.2 + float(h % 5) * 0.12
			_box(tree, Vector3(0.2, height, 0.2), Vector3(0, height * 0.5, 0), bark)
			for i in 5:
				var y := 0.5 + i * height / 6.0
				_box(tree, Vector3(0.22, 0.05, 0.1), Vector3(0.02 if i % 2 else -0.02, y, 0.07 if i % 2 else -0.07), marks)
			_box(tree, Vector3(0.06, 0.06, 0.5), Vector3(0, height * 0.62, -0.25), bark)  # a little branch
			_box(tree, Vector3(0.9, 0.7, 0.9), Vector3(0, height + 0.1, 0), leaves)
			_box(tree, Vector3(0.6, 0.55, 0.6), Vector3(0.3, height - 0.25, 0.2), leaves_alt)
			_box(tree, Vector3(0.55, 0.5, 0.55), Vector3(-0.28, height - 0.1, -0.22), leaves_alt)
			_box(tree, Vector3(0.45, 0.45, 0.45), Vector3(0.05, height - 0.55, -0.4), leaves)
		"herb":
			var leaf := _mat(Color(0.3, 0.6, 0.25), 0.85)
			var stem := _mat(Color(0.35, 0.55, 0.22), 0.85)
			var bell := _mat(color, 0.6)
			bell.emission_enabled = true
			bell.emission = color
			bell.emission_energy_multiplier = 0.6
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				var l := _box(_left, Vector3(0.26, 0.06, 0.12), Vector3(cos(a) * 0.14, 0.04, sin(a) * 0.14), leaf)
				l.rotation.y = -a
			var count := 3 + h % 3
			for i in count:
				var plant := Node3D.new()
				var a := TAU * i / count + float(h % 7)
				plant.position = Vector3(cos(a) * 0.14, 0, sin(a) * 0.14)
				_full.add_child(plant)
				_sway.append(plant)
				var tall := 0.38 + float((h >> i) % 4) * 0.06
				_box(plant, Vector3(0.04, tall, 0.04), Vector3(0, tall * 0.5, 0), stem)
				_box(plant, Vector3(0.14, 0.12, 0.14), Vector3(0, tall + 0.02, 0), bell)
				_box(plant, Vector3(0.1, 0.05, 0.1), Vector3(0, tall - 0.06, 0), bell)


func set_gathered(value: bool) -> void:
	gathered = value
	_full.visible = not value


func _process(delta: float) -> void:
	if _sway.is_empty() or gathered:
		return
	_time += delta
	for i in _sway.size():
		_sway[i].rotation.z = sin(_time * 1.6 + i * 1.3) * (0.03 if spot.type.kind == "wood" else 0.12)


func _mat(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	parent.add_child(m)
	return m
