class_name UndeadModels
extends RefCounted
## Models of the graveyard's dead (GDD 5.3), built from boxes on an Enemy like its other models.
## Skeleton: a skull with dark sockets and small glowing eyes, a jaw, a spine with ribs and a pelvis, hands and feet
## floating beside it (like the player's); the shield-bearer wears a dented helmet and carries a round wooden shield
## and a sword, the archer a bow, the Colossus' shards a rusty blade. Ghoul: hunched, grey-green, a big head thrust
## forward with yellow eyes and teeth, long claws, a torn loincloth. Bone Colossus: a giant of piled bones with a
## crown of spikes, glowing eyes, a ribcage, big shoulders and huge bone fists.


static func skeleton(e: Enemy, bone: Material, alt: Material, detail: Material) -> void:
	var s := e.type.size
	var dark := e._material(Color(0.08, 0.07, 0.07))
	var bone_dark := e._material((bone as StandardMaterial3D).albedo_color.darkened(0.2))
	var iron := e._material(Color(0.5, 0.52, 0.56))
	var spine := e._part("body", Vector3(s * 0.1, s * 0.46, s * 0.1), Vector3(0, s * 0.62, 0.02 * s), bone_dark)
	for k in 3:
		e._part("rib%d" % k, Vector3(s * (0.44 - k * 0.05), s * 0.07, s * 0.26), Vector3(0, s * (0.12 - k * 0.1), -s * 0.02), bone, spine)
	e._part("pelvis", Vector3(s * 0.3, s * 0.1, s * 0.18), Vector3(0, -s * 0.28, 0), bone, spine)
	var head := e._part("head", Vector3(s * 0.4, s * 0.36, s * 0.38), Vector3(0, s * 1.04, 0), bone)
	for k: float in [-1.0, 1.0]:
		var socket := e._part("socket_" + ("l" if k < 0 else "r"), Vector3(s * 0.12, s * 0.11, 0.02), Vector3(k * s * 0.1, s * 0.02, -s * 0.19), dark, head)
		e._part("eye_" + ("l" if k < 0 else "r"), Vector3(s * 0.05, s * 0.05, 0.02), Vector3(0, 0, -0.01), e._glow((detail as StandardMaterial3D).albedo_color, 2.2), socket)
	e._part("nose", Vector3(s * 0.06, s * 0.06, 0.02), Vector3(0, -s * 0.07, -s * 0.19), dark, head)
	var jaw := e._part("jaw", Vector3(s * 0.32, s * 0.09, s * 0.3), Vector3(0, -s * 0.2, -s * 0.02), bone, head)
	e._part("teeth", Vector3(s * 0.24, s * 0.04, 0.02), Vector3(0, s * 0.05, -s * 0.15), bone_dark, jaw)
	var hand_l := e._part("hand_l", Vector3(s * 0.12, s * 0.12, s * 0.12), Vector3(-s * 0.38, s * 0.52, -s * 0.05), bone)
	var hand_r := e._part("hand_r", Vector3(s * 0.12, s * 0.12, s * 0.12), Vector3(s * 0.38, s * 0.52, -s * 0.05), bone)
	e._part("foot_l", Vector3(s * 0.13, s * 0.08, s * 0.22), Vector3(-s * 0.14, s * 0.04, 0), bone)
	e._part("foot_r", Vector3(s * 0.13, s * 0.08, s * 0.22), Vector3(s * 0.14, s * 0.04, 0), bone)
	if e.type.behaviour == "shield":
		e._part("helmet", Vector3(s * 0.46, s * 0.14, s * 0.44), Vector3(0, s * 0.2, 0), iron, head)
		e._part("helmet_rim", Vector3(s * 0.5, s * 0.04, s * 0.48), Vector3(0, s * 0.13, 0), e._material(Color(0.4, 0.41, 0.45)), head)
		# the shield is held in front of the body, a little to the left
		hand_l.position = Vector3(-s * 0.2, s * 0.58, -s * 0.32)
		var shield := e._part("shield", Vector3(s * 0.56, s * 0.62, s * 0.08), Vector3(s * 0.08, 0, -s * 0.06), alt, hand_l)
		e._part("shield_rim_t", Vector3(s * 0.58, s * 0.05, s * 0.1), Vector3(0, s * 0.31, 0), iron, shield)
		e._part("shield_rim_b", Vector3(s * 0.58, s * 0.05, s * 0.1), Vector3(0, -s * 0.31, 0), iron, shield)
		e._part("shield_boss", Vector3(s * 0.14, s * 0.14, s * 0.06), Vector3(0, 0, -s * 0.06), iron, shield)
		_sword(e, hand_r, iron, s)
	elif e.type.attack == EnemyType.Attack.THROW:
		var wood := e._material(Color(0.4, 0.28, 0.17))
		var bow := e._part("bow", Vector3(s * 0.06, s * 0.72, s * 0.06), Vector3(0, s * 0.05, -s * 0.06), wood, hand_l)
		e._part("bow_top", Vector3(s * 0.06, s * 0.2, s * 0.06), Vector3(0, s * 0.42, s * 0.06), wood, bow).rotation.x = 0.5
		e._part("bow_bottom", Vector3(s * 0.06, s * 0.2, s * 0.06), Vector3(0, -s * 0.42, s * 0.06), wood, bow).rotation.x = -0.5
		e._part("bow_string", Vector3(s * 0.015, s * 0.96, s * 0.015), Vector3(0, 0, s * 0.12), e._material(Color(0.85, 0.82, 0.72)), bow)
		e._part("quiver", Vector3(s * 0.14, s * 0.4, s * 0.12), Vector3(s * 0.1, s * 0.05, s * 0.18), alt, spine).rotation.z = 0.3
	else:
		_sword(e, hand_r, e._material(Color(0.55, 0.4, 0.3)), s)


static func _sword(e: Enemy, hand: MeshInstance3D, metal: Material, s: float) -> void:
	e._part("blade", Vector3(s * 0.06, s * 0.08, s * 0.62), Vector3(0, 0, -s * 0.38), metal, hand)
	e._part("guard", Vector3(s * 0.24, s * 0.06, s * 0.06), Vector3(0, 0, -s * 0.07), e._material(Color(0.35, 0.3, 0.25)), hand)


## The skeleton's jaw chatters; the shield-bearer's shield drops when its guard is broken (guard: 1 up, 0 down).
static func animate_skeleton(e: Enemy, w: float, guard: float) -> void:
	var jaw: MeshInstance3D = e._parts["jaw"]
	var open := 0.05 + absf(sin(e._time * 7.0)) * 0.12 + (0.3 if e.state == Enemy.State.WINDUP else 0.0)
	jaw.rotation.x = lerp_angle(jaw.rotation.x, open, w)
	if e._parts.has("shield"):
		var hand: MeshInstance3D = e._parts["hand_l"]
		var base: Vector3 = hand.get_meta("base")
		var s := e.type.size
		var down := Vector3(-s * 0.18, -s * 0.22, s * 0.25) * (1.0 - guard)
		hand.position = base + down + Vector3(0, sin(e._time * 2.0) * 0.02 * s, 0)
		hand.rotation.z = lerp_angle(hand.rotation.z, 0.9 * (1.0 - guard), w)


static func ghoul(e: Enemy, skin: Material, cloth: Material, eyes: Material) -> void:
	var s := e.type.size
	var dark := e._material(Color(0.12, 0.08, 0.08))
	var claw := e._material(Color(0.82, 0.78, 0.66))
	var b := e._part("body", Vector3(s * 0.5, s * 0.46, s * 0.38), Vector3(0, s * 0.56, 0.05 * s), skin)
	b.rotation.x = -0.35
	e._part("spine", Vector3(s * 0.12, s * 0.42, s * 0.08), Vector3(0, s * 0.04, s * 0.2), e._material((skin as StandardMaterial3D).albedo_color.darkened(0.25)), b)
	e._part("cloth", Vector3(s * 0.48, s * 0.2, s * 0.36), Vector3(0, -s * 0.28, 0), cloth, b)
	var head := e._part("head", Vector3(s * 0.4, s * 0.34, s * 0.4), Vector3(0, s * 0.86, -s * 0.24), skin)
	for k: float in [-1.0, 1.0]:
		e._part("eye_" + ("l" if k < 0 else "r"), Vector3(s * 0.09, s * 0.07, 0.02), Vector3(k * s * 0.1, s * 0.05, -s * 0.205), eyes, head)
		var ear := e._part("ear_" + ("l" if k < 0 else "r"), Vector3(s * 0.08, s * 0.22, s * 0.06), Vector3(k * s * 0.22, s * 0.12, 0.04 * s), skin, head)
		ear.rotation.z = -k * 0.5
	var mouth := e._part("jaw", Vector3(s * 0.3, s * 0.1, s * 0.12), Vector3(0, -s * 0.12, -s * 0.18), dark, head)
	e._part("teeth", Vector3(s * 0.26, s * 0.04, s * 0.02), Vector3(0, s * 0.04, -s * 0.06), claw, mouth)
	var hand_l := e._part("hand_l", Vector3(s * 0.16, s * 0.16, s * 0.16), Vector3(-s * 0.42, s * 0.36, -s * 0.2), skin)
	var hand_r := e._part("hand_r", Vector3(s * 0.16, s * 0.16, s * 0.16), Vector3(s * 0.42, s * 0.36, -s * 0.2), skin)
	for hand: MeshInstance3D in [hand_l, hand_r]:
		for k in 3:
			e._part("claw", Vector3(s * 0.03, s * 0.03, s * 0.2), Vector3((k - 1) * s * 0.05, -s * 0.06, -s * 0.15), claw, hand)
	e._part("foot_l", Vector3(s * 0.16, s * 0.1, s * 0.26), Vector3(-s * 0.16, s * 0.05, 0), skin)
	e._part("foot_r", Vector3(s * 0.16, s * 0.1, s * 0.26), Vector3(s * 0.16, s * 0.05, 0), skin)


static func colossus(e: Enemy, bone: Material, alt: Material, detail: Material) -> void:
	var s := e.type.size
	var dark := e._material(Color(0.07, 0.06, 0.06))
	var glow := e._glow((detail as StandardMaterial3D).albedo_color, 2.6)
	e._part("foot_l", Vector3(s * 0.3, s * 0.18, s * 0.42), Vector3(-s * 0.28, s * 0.09, 0), alt)
	e._part("foot_r", Vector3(s * 0.3, s * 0.18, s * 0.42), Vector3(s * 0.28, s * 0.09, 0), alt)
	var pelvis := e._part("pelvis", Vector3(s * 0.62, s * 0.2, s * 0.36), Vector3(0, s * 0.5, 0), bone)
	var spine := e._part("body", Vector3(s * 0.16, s * 0.6, s * 0.16), Vector3(0, s * 0.42, s * 0.04), alt, pelvis)
	for k in 4:
		e._part("rib%d" % k, Vector3(s * (0.86 - k * 0.1), s * 0.08, s * 0.44), Vector3(0, s * (0.28 - k * 0.14), -s * 0.04), bone, spine)
	for k: float in [-1.0, 1.0]:
		var side := "l" if k < 0 else "r"
		var shoulder := e._part("shoulder_" + side, Vector3(s * 0.34, s * 0.28, s * 0.34), Vector3(k * s * 0.58, s * 0.34, 0), bone, spine)
		e._part("spike_" + side, Vector3(s * 0.08, s * 0.24, s * 0.08), Vector3(0, s * 0.22, 0), alt, shoulder).rotation.z = -k * 0.4
	var head := e._part("head", Vector3(s * 0.48, s * 0.44, s * 0.46), Vector3(0, s * 1.5, -s * 0.04), bone)
	for k: float in [-1.0, 1.0]:
		var side := "l" if k < 0 else "r"
		var socket := e._part("socket_" + side, Vector3(s * 0.14, s * 0.12, 0.02), Vector3(k * s * 0.11, s * 0.03, -s * 0.235), dark, head)
		e._part("eye_" + side, Vector3(s * 0.07, s * 0.06, 0.02), Vector3(0, 0, -0.01), glow, socket)
	var jaw := e._part("jaw", Vector3(s * 0.38, s * 0.1, s * 0.36), Vector3(0, -s * 0.25, -s * 0.03), bone, head)
	e._part("teeth", Vector3(s * 0.3, s * 0.05, 0.02), Vector3(0, s * 0.06, -s * 0.18), alt, jaw)
	for k in 5:
		var spike := e._part("crown%d" % k, Vector3(s * 0.06, s * (0.16 + (k % 2) * 0.08), s * 0.06), Vector3((k - 2) * s * 0.1, s * 0.28, 0), alt, head)
		spike.rotation.z = (k - 2) * -0.2
	# huge bone fists (clubs of fused bones with spikes)
	for k: float in [-1.0, 1.0]:
		var side := "l" if k < 0 else "r"
		var fist := e._part("fist_" + side, Vector3(s * 0.38, s * 0.5, s * 0.38), Vector3(k * s * 0.8, s * 0.72, -s * 0.12), bone)
		e._part("knuckles_" + side, Vector3(s * 0.42, s * 0.12, s * 0.42), Vector3(0, -s * 0.2, 0), alt, fist)
		e._part("fist_spike_" + side, Vector3(s * 0.08, s * 0.08, s * 0.2), Vector3(0, -s * 0.05, -s * 0.24), alt, fist)


## The pile of bones a collapsed Colossus lies in (a node of boxes; it shakes while waiting to rise).
static func bone_pile(size: float, bone: Color) -> Node3D:
	var pile := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 26:
		var mesh := BoxMesh.new()
		var long := rng.randf() < 0.6
		mesh.size = Vector3(0.12, 0.12, rng.randf_range(0.5, 1.1)) * size * 0.45 if long else Vector3.ONE * rng.randf_range(0.18, 0.36) * size * 0.45
		var m := StandardMaterial3D.new()
		m.albedo_color = bone.darkened(rng.randf_range(0.0, 0.3))
		mesh.material = m
		var part := MeshInstance3D.new()
		part.mesh = mesh
		var a := rng.randf() * TAU
		var r := rng.randf() * size * 0.55
		part.position = Vector3(cos(a) * r, rng.randf_range(0.05, 0.3) * size * (1.0 - r / size), sin(a) * r)
		part.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		part.layers = Enemy.CHARACTER_LAYER
		pile.add_child(part)
	return pile
