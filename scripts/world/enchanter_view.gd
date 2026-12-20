class_name EnchanterView
extends Node3D
## The enchanter on a capital's square (GDD 8): an old figure in a starry robe and a pointed hat behind a table
## with a floating, glowing crystal, facing the square. Walking up to it lets the player put enchants into
## items and raise their levels (World opens the bag in the enchanter's mode). Built in code.

const ROBE := Color(0.3, 0.22, 0.55)
const ROBE_DARK := Color(0.2, 0.15, 0.4)
const SKIN := Color(0.93, 0.78, 0.66)
const BEARD := Color(0.92, 0.92, 0.95)
const WOOD := Color(0.5, 0.33, 0.2)
const CLOTH := Color(0.55, 0.16, 0.3)
const GLOW := Color(0.75, 0.5, 1.0)
const GOLD := Color(0.95, 0.78, 0.3)

## Where it stands (column).
var column := Vector2i.ZERO
var _time := 0.0
var _crystal: MeshInstance3D
var _figure := Node3D.new()
var _hands: Array[Node3D] = []
var _sparks: Array[Node3D] = []


## Builds the enchanter on a column (ground height in blocks), turned towards a column (the square's centre).
func setup(at: Vector2i, height: int, facing: Vector2i, block_size: float) -> void:
	column = at
	name = "Enchanter_%d_%d" % [at.x, at.y]
	position = Vector3((at.x + 0.5) * block_size, height * block_size, (at.y + 0.5) * block_size)
	var to := Vector2(facing - at)
	if to.length() > 0.1:
		rotation.y = atan2(-to.x, -to.y)
	var wood := _material(WOOD, 0.85)
	var cloth := _material(CLOTH, 0.9)
	var gold := _material(GOLD, 0.4)
	# the table, in front (towards -z)
	_box(self, Vector3(1.5, 0.12, 0.8), Vector3(0, 0.86, -0.55), wood)
	_box(self, Vector3(1.56, 0.04, 0.5), Vector3(0, 0.94, -0.55), cloth)
	_box(self, Vector3(0.06, 0.3, 0.52), Vector3(0.76, 0.8, -0.55), cloth)
	_box(self, Vector3(0.06, 0.3, 0.52), Vector3(-0.76, 0.8, -0.55), cloth)
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.85, -0.25]:
			_box(self, Vector3(0.1, 0.8, 0.1), Vector3(x, 0.4, z), wood)
	_box(self, Vector3(0.36, 0.08, 0.36), Vector3(0, 0.99, -0.55), gold)  # the crystal's stand
	_box(self, Vector3(0.2, 0.26, 0.14), Vector3(-0.5, 1.09, -0.5), _material(Color(0.45, 0.3, 0.2), 0.9))  # a book
	_box(self, Vector3(0.22, 0.04, 0.16), Vector3(-0.5, 1.23, -0.5), _material(Color(0.95, 0.92, 0.82), 0.9))
	var crystal_material := _material(GLOW, 0.15)
	crystal_material.emission_enabled = true
	crystal_material.emission = GLOW
	crystal_material.emission_energy_multiplier = 1.8
	_crystal = _box(self, Vector3(0.32, 0.32, 0.32), Vector3(0, 1.4, -0.55), crystal_material)
	_crystal.rotation = Vector3(deg_to_rad(45), 0, deg_to_rad(35))
	for i in 3:
		var spark := _box(self, Vector3(0.07, 0.07, 0.07), Vector3(0, 1.4, -0.55), crystal_material)
		_sparks.append(spark)
	# the figure, behind the table
	add_child(_figure)
	_figure.position = Vector3(0, 0, 0.35)
	var robe := _material(ROBE, 0.9)
	var robe_dark := _material(ROBE_DARK, 0.9)
	_box(_figure, Vector3(0.78, 0.9, 0.56), Vector3(0, 0.45, 0), robe_dark)
	_box(_figure, Vector3(0.7, 0.55, 0.5), Vector3(0, 1.17, 0), robe)
	_box(_figure, Vector3(0.74, 0.08, 0.54), Vector3(0, 0.9, 0), gold)  # belt
	for star: Vector3 in [Vector3(-0.2, 0.55, -0.29), Vector3(0.22, 0.3, -0.29), Vector3(0.05, 1.25, -0.26)]:
		_box(_figure, Vector3(0.07, 0.07, 0.02), star, gold)
	_box(_figure, Vector3(0.62, 0.58, 0.58), Vector3(0, 1.74, 0), _material(SKIN, 0.8))
	_box(_figure, Vector3(0.5, 0.34, 0.08), Vector3(0, 1.52, -0.3), _material(BEARD, 0.9))
	_box(_figure, Vector3(0.3, 0.18, 0.08), Vector3(0, 1.3, -0.3), _material(BEARD, 0.9))
	var eyes := _material(Color(0.12, 0.12, 0.2), 0.5)
	for x: float in [-0.13, 0.13]:
		_box(_figure, Vector3(0.08, 0.1, 0.02), Vector3(x, 1.8, -0.3), eyes)
	# a wide brim and a pointed hat in steps, its tip bent back
	_box(_figure, Vector3(0.95, 0.08, 0.95), Vector3(0, 2.06, 0), robe)
	_box(_figure, Vector3(0.6, 0.3, 0.6), Vector3(0, 2.25, 0), robe)
	_box(_figure, Vector3(0.42, 0.28, 0.42), Vector3(0, 2.52, 0.04), robe)
	_box(_figure, Vector3(0.26, 0.26, 0.26), Vector3(0, 2.78, 0.1), robe)
	_box(_figure, Vector3(0.14, 0.2, 0.14), Vector3(0, 2.98, 0.2), robe)
	_box(_figure, Vector3(0.62, 0.07, 0.62), Vector3(0, 2.13, 0), gold)
	for side: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		_figure.add_child(hand)
		_box(hand, Vector3(0.22, 0.22, 0.22), Vector3.ZERO, _material(SKIN, 0.8))
		_box(hand, Vector3(0.26, 0.12, 0.26), Vector3(0, -0.12, 0.02), robe)
		_hands.append(hand)
	# it can't be walked through
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.6, 1.8)
	shape.shape = box
	shape.position = Vector3(0, 0.8, -0.15)
	body.add_child(shape)
	add_child(body)
	# its name over the head
	var label := Label3D.new()
	label.text = tr("ENCHANTER")
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 12
	label.modulate = Color(0.85, 0.75, 1.0)
	label.position = Vector3(0, 3.4, 0.35)
	label.no_depth_test = false
	add_child(label)
	_process(0.0)


## Where the player stands to talk (in front of the table), in world space.
func talk_spot() -> Vector3:
	return global_transform * Vector3(0, 0, -1.6)


func _process(delta: float) -> void:
	_time += delta
	_crystal.rotate_y(delta * 1.2)
	_crystal.position.y = 1.42 + sin(_time * 1.8) * 0.06
	for i in _sparks.size():
		var a := _time * 1.6 + TAU * i / _sparks.size()
		_sparks[i].position = Vector3(cos(a) * 0.32, 1.42 + sin(_time * 2.3 + i) * 0.12, -0.55 + sin(a) * 0.32)
	# hands weave over the crystal
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var w := _time * 1.4 + i * 1.7
		_hands[i].position = Vector3(side * (0.36 + sin(w) * 0.05), 1.18 + cos(w) * 0.06, -0.55 - 0.35)
	_figure.position.y = sin(_time * 1.1) * 0.015


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
