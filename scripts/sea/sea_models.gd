class_name SeaModels
extends RefCounted
## Voxel models of the sea's beasts, built from boxes in code: the shark, the sea serpent, the kraken and its arms.
## y = 0 is the surface of the water, the front is -Z.


## Returns the tail, which wags.
static func shark(parent: Node3D, type: EnemyType) -> Node3D:
	var s := type.size
	var b := BoxMeshBuilder.new()
	var top := type.color
	var belly := type.alt_color
	b.box(Vector3(0.95, 0.7, 2.0) * s, Vector3(0, 0.05, 0) * s, top)
	b.box(Vector3(0.8, 0.3, 1.9) * s, Vector3(0, -0.36, -0.05) * s, belly)
	b.box(Vector3(0.75, 0.55, 0.8) * s, Vector3(0, 0.06, -1.3) * s, top)
	b.box(Vector3(0.5, 0.3, 0.4) * s, Vector3(0, 0.12, -1.8) * s, top.lightened(0.06))
	b.box(Vector3(0.6, 0.2, 0.75) * s, Vector3(0, -0.3, -1.25) * s, Color(0.75, 0.28, 0.3))
	for i in 4:
		b.box(Vector3(0.09, 0.14, 0.06) * s, Vector3(-0.24 + i * 0.16, -0.2, -1.66) * s, Color(0.97, 0.97, 0.93))
	for x: float in [-0.39, 0.39]:
		b.box(Vector3(0.05, 0.13, 0.13) * s, Vector3(x, 0.18, -1.4) * s, type.detail_color)
		b.box(Vector3(0.95, 0.1, 0.45) * s, Vector3(x * 2.0, -0.12, -0.35) * s, top.darkened(0.1), Vector3(0, x * 1.1, -x * 0.5))
		for i in 3:
			b.box(Vector3(0.03, 0.3, 0.05) * s, Vector3(x * 1.24, 0.05, -0.65 + i * 0.16) * s, top.darkened(0.35))
	b.box(Vector3(0.14, 0.5, 0.75) * s, Vector3(0, 0.6, 0.05) * s, top.darkened(0.08))
	b.box(Vector3(0.13, 0.42, 0.42) * s, Vector3(0, 0.98, 0.24) * s, top.darkened(0.08))
	parent.add_child(b.instance())
	var t := BoxMeshBuilder.new()
	t.box(Vector3(0.6, 0.45, 0.9) * s, Vector3(0, 0.04, 0.4) * s, top)
	t.box(Vector3(0.12, 0.8, 0.4) * s, Vector3(0, 0.38, 1.0) * s, top.darkened(0.08), Vector3(-0.5, 0, 0))
	t.box(Vector3(0.12, 0.5, 0.32) * s, Vector3(0, -0.2, 0.95) * s, top.darkened(0.08), Vector3(0.6, 0, 0))
	var tail := t.instance()
	tail.position = Vector3(0, 0, 0.95 * s)
	parent.add_child(tail)
	return tail


## Returns the body's segments (they follow the head; top_level nodes).
static func serpent(parent: Node3D, type: EnemyType) -> Array[Node3D]:
	var s := type.size
	var b := BoxMeshBuilder.new()
	# a neck rising out of the water with a horned head
	b.box(Vector3(0.85, 1.4, 0.8) * s, Vector3(0, 0.4, 0.1) * s, type.color, Vector3(-0.2, 0, 0))
	b.box(Vector3(0.6, 1.3, 0.2) * s, Vector3(0, 0.4, -0.36) * s, type.alt_color, Vector3(-0.2, 0, 0))
	b.box(Vector3(1.0, 0.7, 1.25) * s, Vector3(0, 1.35, -0.45) * s, type.color)
	b.box(Vector3(0.75, 0.34, 0.6) * s, Vector3(0, 1.36, -1.3) * s, type.color.lightened(0.07))
	b.box(Vector3(0.7, 0.16, 1.1) * s, Vector3(0, 0.93, -0.95) * s, type.alt_color, Vector3(0.12, 0, 0))
	for x: float in [-1.0, 1.0]:
		b.box(Vector3(0.08, 0.22, 0.24) * s, Vector3(x * 0.5, 1.5, -0.75) * s, type.detail_color)
		b.box(Vector3(0.16, 0.7, 0.16) * s, Vector3(x * 0.36, 1.95, 0.05) * s, Color(0.93, 0.9, 0.78), Vector3(0.5, 0, 0))
		b.box(Vector3(0.1, 0.8, 0.7) * s, Vector3(x * 0.62, 1.2, 0.25) * s, type.alt_color, Vector3(0, x * 0.5, 0))
		b.box(Vector3(0.09, 0.2, 0.09) * s, Vector3(x * 0.26, 1.1, -1.5) * s, Color(0.97, 0.97, 0.93))
	for i in 3:
		b.box(Vector3(0.12, 0.4, 0.26) * s, Vector3(0, 1.8 - i * 0.55, 0.32 + i * 0.12) * s, type.alt_color)
	parent.add_child(b.instance())
	var parts: Array[Node3D] = []
	var count := 9
	for i in count:
		var w := lerpf(0.85, 0.3, float(i) / (count - 1)) * s
		var p := BoxMeshBuilder.new()
		p.box(Vector3(w, w * 0.95, 1.05 * s), Vector3.ZERO, type.color if i % 2 == 0 else type.color.darkened(0.12))
		p.box(Vector3(w * 0.7, w * 0.2, 1.0 * s), Vector3(0, -w * 0.45, 0), type.alt_color)
		p.box(Vector3(0.12 * s, w * 0.6, 0.45 * s), Vector3(0, w * 0.65, 0), type.alt_color)
		if i == count - 1:
			p.box(Vector3(0.9, 0.1, 0.6) * s, Vector3(0, 0, 0.7 * s), type.alt_color)
		var node := p.instance()
		node.top_level = true
		parent.add_child(node)
		node.position = parent.position
		parts.append(node)
	return parts


## The kraken's head, its eyes just over the water when it is up.
static func kraken(parent: Node3D, type: EnemyType) -> Node3D:
	var s := type.size
	var b := BoxMeshBuilder.new()
	var skin := type.color
	b.box(Vector3(2.0, 1.4, 1.8) * s, Vector3(0, 0.3, 0) * s, skin)
	b.box(Vector3(2.4, 1.3, 2.1) * s, Vector3(0, 1.35, 0.25) * s, skin.lightened(0.04))
	b.box(Vector3(2.0, 0.9, 1.8) * s, Vector3(0, 2.3, 0.45) * s, skin)
	b.box(Vector3(1.3, 0.7, 1.2) * s, Vector3(0, 2.95, 0.65) * s, skin.darkened(0.08))
	for x: float in [-1.0, 1.0]:
		b.box(Vector3(0.5, 0.9, 0.9) * s, Vector3(x * 1.35, 2.2, 0.7) * s, skin.darkened(0.12), Vector3(0, 0, x * -0.5))
		b.box(Vector3(0.75, 0.62, 0.3) * s, Vector3(x * 0.62, 0.72, -0.86) * s, skin.darkened(0.25))
		b.box(Vector3(0.8, 0.18, 0.4) * s, Vector3(x * 0.6, 1.1, -0.95) * s, skin.darkened(0.35), Vector3(0, 0, x * 0.3))
		for i in 3:
			b.box(Vector3(0.24, 0.2, 0.1) * s, Vector3(x * (0.3 + i * 0.35), 1.7 + (i % 2) * 0.35, -0.82) * s, type.alt_color)
	b.box(Vector3(0.5, 0.4, 0.5) * s, Vector3(0, 0.05, -1.0) * s, Color(0.16, 0.14, 0.17))
	b.box(Vector3(0.28, 0.3, 0.3) * s, Vector3(0, -0.12, -1.25) * s, Color(0.16, 0.14, 0.17))
	for i in 5:
		b.box(Vector3(0.36, 0.7, 0.36) * s, Vector3(-0.9 + i * 0.45, -0.35, -0.9 - (i % 2) * 0.2) * s, skin.darkened(0.1), Vector3(-0.4, 0, 0))
	var root := Node3D.new()
	root.add_child(b.instance())
	var e := BoxMeshBuilder.new()
	for x: float in [-1.0, 1.0]:
		e.box(Vector3(0.52, 0.42, 0.12) * s, Vector3(x * 0.62, 0.72, -1.02) * s, type.detail_color)
		e.box(Vector3(0.12, 0.42, 0.14) * s, Vector3(x * 0.62, 0.72, -1.05) * s, Color(0.1, 0.05, 0.08))
	root.add_child(e.instance(1.0))
	parent.add_child(root)
	return root


## An arm: joints one on another (each turns), thinner towards the tip. The first joint stands in the water.
static func kraken_arm(parent: Node3D, type: EnemyType) -> Array[Node3D]:
	var s := type.size
	var joints: Array[Node3D] = []
	var under: Node3D = parent
	var count := 8
	var step := 1.35 * s
	for i in count:
		var w := lerpf(1.25, 0.4, float(i) / (count - 1)) * s
		var b := BoxMeshBuilder.new()
		b.box(Vector3(w, step + 0.12, w), Vector3(0, step * 0.5, 0), type.color if i % 2 == 0 else type.color.darkened(0.08))
		for k in 2:
			b.box(Vector3(w * 0.5, step * 0.3, 0.12), Vector3(0, step * (0.27 + 0.48 * k), -w * 0.5), type.alt_color)
		if i == count - 1:
			b.box(Vector3(w * 1.7, w * 1.5, w * 0.8), Vector3(0, step, 0), type.color.lightened(0.05))
			b.box(Vector3(w * 1.0, w * 0.9, 0.12), Vector3(0, step, -w * 0.42), type.alt_color)
		var joint := Node3D.new()
		joint.position = Vector3(0, step if i > 0 else -step, 0)
		joint.add_child(b.instance())
		under.add_child(joint)
		joints.append(joint)
		under = joint
	return joints
