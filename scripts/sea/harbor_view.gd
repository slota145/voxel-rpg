class_name HarborView
extends Node3D
## A harbour in the world: a plank pier on posts with barrels, lanterns and an anchor sign, and the ship moored at its
## end (hidden while the player has taken it). Built in code.

const WOOD := Color(0.62, 0.45, 0.28)
const DARK := Color(0.4, 0.28, 0.18)
const GLOW := Color(1.0, 0.86, 0.5)

var harbor: Harbors.Harbor
## Height of the planks (m).
var deck := 0.65

var _ship: ShipModel
var _ship_root := Node3D.new()
var _ship_body: StaticBody3D


func setup(place: Harbors.Harbor, gen: TerrainGenerator) -> void:
	harbor = place
	name = "Harbor_" + place.id
	var bs := gen.config.block_size
	deck = maxf(0.65, gen.height_at(place.shore.x, place.shore.y) * bs + 0.15)
	position = place.start()
	rotation.y = place.heading()  # the pier goes along -Z, the ship lies on the +X side
	var length := place.length * bs
	var half := Harbors.PIER_HALF
	var b := BoxMeshBuilder.new()
	var from := 1.6  # a little onto the land
	var n := int((length + from) / 0.5)
	for i in n:
		var z := from - (i + 0.5) * 0.5
		var tone := WOOD.lightened(0.1 * float((i * 7) % 3) / 2.0).darkened(0.05 * float((i * 5) % 2))
		b.box(Vector3(half * 2.0 + (0.1 if i % 3 == 0 else 0.0), 0.12, 0.44), Vector3(0, deck - 0.06, z), tone)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.18, 0.2, length + from), Vector3(s * (half - 0.2), deck - 0.22, (from - length) * 0.5), DARK)
		var k := 0
		var z := -0.4
		while z > -length:
			var tall := 0.75 if k % 2 == 0 else 0.25
			b.box(Vector3(0.3, 5.0 + tall, 0.3), Vector3(s * (half + 0.05), deck + tall - (5.0 + tall) * 0.5, z), DARK)
			b.box(Vector3(0.36, 0.1, 0.36), Vector3(s * (half + 0.05), deck + tall, z), WOOD.lightened(0.15))
			k += 1
			z -= 2.4
	# ropes to the ship
	for z: float in [-length + 1.2, -length + 8.4]:
		b.box(Vector3(1.0, 0.07, 0.07), Vector3(half + 0.45, deck + 0.75, z), Color(0.85, 0.76, 0.55), Vector3(0, 0, 0.35))
	# barrels and crates on the free side
	for p: Vector2 in [Vector2(-0.85, -length + 3.0), Vector2(-0.8, -length + 3.8), Vector2(-0.85, -length * 0.45)]:
		b.box(Vector3(0.6, 0.8, 0.6), Vector3(p.x, deck + 0.4, p.y), WOOD.darkened(0.1))
		b.box(Vector3(0.66, 0.1, 0.66), Vector3(p.x, deck + 0.22, p.y), Color(0.3, 0.3, 0.34))
		b.box(Vector3(0.66, 0.1, 0.66), Vector3(p.x, deck + 0.6, p.y), Color(0.3, 0.3, 0.34))
	b.box(Vector3(0.8, 0.7, 0.8), Vector3(-0.75, deck + 0.35, -length * 0.45 - 1.1), WOOD.lightened(0.12))
	b.box(Vector3(0.86, 0.1, 0.86), Vector3(-0.75, deck + 0.68, -length * 0.45 - 1.1), DARK)
	# the sign: an anchor on a board
	var sx := -half - 0.7
	b.box(Vector3(0.22, 3.2, 0.22), Vector3(sx, deck + 1.0, 1.0), DARK)
	b.box(Vector3(1.5, 1.2, 0.14), Vector3(sx, deck + 2.3, 1.0), WOOD.lightened(0.1))
	b.box(Vector3(1.6, 0.12, 0.2), Vector3(sx, deck + 2.95, 1.0), DARK)
	for face: float in [-0.09, 0.09]:
		var z := 1.0 + face
		var iron := Color(0.16, 0.3, 0.42)
		b.box(Vector3(0.12, 0.78, 0.05), Vector3(sx, deck + 2.28, z), iron)
		b.box(Vector3(0.44, 0.1, 0.05), Vector3(sx, deck + 2.52, z), iron)
		b.box(Vector3(0.24, 0.2, 0.05), Vector3(sx, deck + 2.74, z), iron)
		b.box(Vector3(0.7, 0.12, 0.05), Vector3(sx, deck + 1.93, z), iron)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(0.12, 0.24, 0.05), Vector3(sx + s * 0.34, deck + 2.05, z), iron)
	# lanterns
	for p: Vector2 in [Vector2(-half - 0.05, -length + 0.2), Vector2(half + 0.05, 0.6)]:
		b.box(Vector3(0.16, 2.2, 0.16), Vector3(p.x, deck + 1.1, p.y), DARK)
		b.box(Vector3(0.44, 0.08, 0.44), Vector3(p.x, deck + 2.62, p.y), Color(0.2, 0.2, 0.25))
	var mesh := b.instance()
	mesh.layers = 1
	add_child(mesh)
	var g := BoxMeshBuilder.new()
	for p: Vector2 in [Vector2(-half - 0.05, -length + 0.2), Vector2(half + 0.05, 0.6)]:
		g.box(Vector3(0.32, 0.36, 0.32), Vector3(p.x, deck + 2.4, p.y), GLOW)
	add_child(g.instance(1.0))
	_build_body(length, half, from)
	_ship_root.position = Vector3(Harbors.BERTH, gen.config.sea_level * bs - 0.1, -length + 5.0)
	add_child(_ship_root)
	show_ship(true)


## Planks to walk on, with a ramp up from the land.
func _build_body(length: float, half: float, from: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var floor_box := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2.0, 0.5, length + from)
	floor_box.shape = box
	floor_box.position = Vector3(0, deck - 0.25, (from - length) * 0.5)
	body.add_child(floor_box)
	var ramp := CollisionShape3D.new()
	var slope := BoxShape3D.new()
	slope.size = Vector3(half * 2.0 + 0.6, 0.5, 3.0)
	ramp.shape = slope
	var tilt := 0.32
	ramp.rotation.x = tilt
	ramp.position = Vector3(0, deck - 0.25 * cos(tilt) - 1.5 * sin(tilt), from + 1.5 * cos(tilt) - 0.25 * sin(tilt))
	body.add_child(ramp)
	add_child(body)


func has_ship() -> bool:
	return _ship != null


## Shows the moored ship, or takes it away.
func show_ship(on: bool) -> void:
	if on == has_ship():
		return
	if on:
		_ship = ShipModel.create()
		_ship_root.add_child(_ship)
		_ship_body = PlayerShip.make_body()
		_ship_root.add_child(_ship_body)
	else:
		_ship.queue_free()
		_ship_body.queue_free()
		_ship = null
		_ship_body = null


## Where the player stands after leaving the ship.
func landing() -> Vector3:
	var at := harbor.gangway()
	return Vector3(at.x, deck + 0.05, at.z)
