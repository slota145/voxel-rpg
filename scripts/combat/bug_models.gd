class_name BugModels
extends RefCounted
## Models of the farm's bugs (GDD 5.3), built from boxes on an Enemy like its other models, and their animation.
## Beetle: a low body under a big domed shell split down the middle, a dark head with a curved horn and two
## side mandibles, six legs and small glowing eyes. Larva: a pale grub of three segments with a brown head.
## (The worms are Burrower's.)


static func beetle(e: Enemy, shell: Material, under: Material, detail: Material) -> void:
	var s := e.type.size
	var dark := e._material(Color(0.16, 0.15, 0.17))
	var horn := e._material(Color(0.26, 0.24, 0.27))
	var b := e._part("body", Vector3(s * 0.9, s * 0.35, s * 1.15), Vector3(0, s * 0.42, s * 0.05), under)
	# the shell: two halves with a seam, a lighter ridge on each, rising to a dome
	for k: float in [-1.0, 1.0]:
		var half := e._part("shell_" + ("l" if k < 0 else "r"), Vector3(s * 0.5, s * 0.34, s * 1.2),
			Vector3(k * s * 0.255, s * 0.3, 0.02 * s), shell, b)
		e._part("ridge_" + ("l" if k < 0 else "r"), Vector3(s * 0.22, s * 0.12, s * 0.95), Vector3(-k * s * 0.02, s * 0.2, 0), detail, half)
		e._part("rim_" + ("l" if k < 0 else "r"), Vector3(s * 0.08, s * 0.1, s * 1.18), Vector3(k * s * 0.24, -s * 0.12, 0), under, half)
	e._part("seam", Vector3(s * 0.04, s * 0.36, s * 1.2), Vector3(0, s * 0.31, 0.02 * s), dark, b)
	var head := e._part("head", Vector3(s * 0.56, s * 0.36, s * 0.4), Vector3(0, s * 0.42, -s * 0.72), dark)
	var h := e._part("horn", Vector3(s * 0.14, s * 0.5, s * 0.16), Vector3(0, s * 0.3, -s * 0.18), horn, head)
	h.rotation.x = -0.45
	e._part("horn_tip", Vector3(s * 0.1, s * 0.26, s * 0.12), Vector3(0, s * 0.3, s * 0.05), horn, h).rotation.x = 0.7
	for k: float in [-1.0, 1.0]:
		var jaw := e._part("jaw_" + ("l" if k < 0 else "r"), Vector3(s * 0.08, s * 0.08, s * 0.34),
			Vector3(k * s * 0.22, -s * 0.1, -s * 0.28), horn, head)
		jaw.rotation.y = -k * 0.35
		e._part("eye_" + ("l" if k < 0 else "r"), Vector3(s * 0.09, s * 0.07, 0.02), Vector3(k * s * 0.17, s * 0.06, -s * 0.205),
			e._glow(Color(1.0, 0.75, 0.2), 1.8), head)
	# legs float beside the body, three a side, like the other models' feet
	for i in 6:
		var k := -1.0 if i < 3 else 1.0
		var z := (-0.4 + (i % 3) * 0.4) * s
		e._part("leg%d" % i, Vector3(s * 0.4, s * 0.1, s * 0.1), Vector3(k * s * 0.55, s * 0.2, z), dark)


static func animate_beetle(e: Enemy, w: float, speed: float) -> void:
	var s := e.type.size
	var charging := e.state == Enemy.State.STRIKE
	var step := sin(e._time * (22.0 if charging else 14.0)) * minf(1.0, speed / 2.0)
	for i in 6:
		var leg: MeshInstance3D = e._parts["leg%d" % i]
		var base: Vector3 = leg.get_meta("base")
		var sign := 1.0 if (i % 2 == 0) == (i < 3) else -1.0
		leg.position = leg.position.lerp(base + Vector3(0, maxf(0.0, step * sign) * 0.12 * s, step * sign * 0.15 * s), w)
	var head: MeshInstance3D = e._parts["head"]
	var down := 0.0
	if e.state == Enemy.State.WINDUP:
		down = 0.35 + sin(e._t * 20.0) * 0.05  # lowers the horn, scraping
	elif charging:
		down = 0.3
	head.rotation.x = lerp_angle(head.rotation.x, -down, w)
	var open := 0.35 + (0.25 if e.state == Enemy.State.WINDUP else 0.0) + sin(e._time * 6.0) * 0.05
	(e._parts["jaw_l"] as MeshInstance3D).rotation.y = lerp_angle((e._parts["jaw_l"] as MeshInstance3D).rotation.y, open, w)
	(e._parts["jaw_r"] as MeshInstance3D).rotation.y = lerp_angle((e._parts["jaw_r"] as MeshInstance3D).rotation.y, -open, w)


static func larva(e: Enemy, skin: Material, band: Material, detail: Material) -> void:
	var s := e.type.size
	var head_mat := e._material(Color(0.5, 0.3, 0.18))
	var prev: Node3D = null
	for i in 3:
		var size := Vector3(s * (0.5 - i * 0.07), s * (0.42 - i * 0.06), s * 0.34)
		var seg := e._part("seg%d" % i, size, Vector3(0, s * 0.23, s * 0.05) if i == 0 else Vector3(0, -s * 0.03, s * 0.3), skin, prev)
		e._part("band%d" % i, Vector3(size.x * 1.04, size.y * 1.04, s * 0.06), Vector3(0, 0, size.z * 0.5), band, seg)
		prev = seg
	var head := e._part("head", Vector3(s * 0.36, s * 0.32, s * 0.24), Vector3(0, s * 0.02, -s * 0.28), head_mat, e._parts["seg0"])
	for k: float in [-1.0, 1.0]:
		e._part("pincer_" + ("l" if k < 0 else "r"), Vector3(s * 0.06, s * 0.06, s * 0.14), Vector3(k * s * 0.09, -s * 0.08, -s * 0.16), detail, head)
		e._part("eye_" + ("l" if k < 0 else "r"), Vector3(s * 0.06, s * 0.06, 0.02), Vector3(k * s * 0.1, s * 0.06, -s * 0.125),
			e._material(Color(0.08, 0.05, 0.04)), head)


## Wriggles; hops on the attack. Returns (lift, squash) for the body.
static func animate_larva(e: Enemy, w: float, speed: float) -> Vector2:
	var s := e.type.size
	var wiggle := sin(e._time * (14.0 if speed > 0.3 else 4.0))
	for i in 3:
		var seg: MeshInstance3D = e._parts["seg%d" % i]
		seg.rotation.y = lerp_angle(seg.rotation.y, wiggle * (0.25 if i > 0 else 0.1) * (1.0 if i % 2 == 0 else -1.0), w)
	if e.state == Enemy.State.WINDUP:
		return Vector2(0.0, 1.0 - 0.3 * minf(1.0, e._t / e.type.windup))
	if speed > 0.3:
		var hop := absf(sin(e._time * 9.0))
		return Vector2(hop * 0.15 * s, 0.94 + hop * 0.1)
	return Vector2(0.0, 1.0 + sin(e._time * 3.0) * 0.03)
