extends EnchantFx
## Kwitnąca Tarcza (nature, on a block or parry): a great flower opens around the player – big pink petals
## rise from the ground and spread out, a glowing heart of pollen in the middle – and its blooming pushes
## the enemies around (enchant.size m) away, hurting them and rooting them with vines (EnemyStatus
## entanglement). Then the petals fall and wither into the ground, pollen drifting.

const PETALS := 10
const OPEN := 0.22
const STAND := 0.5
const FALL := 0.45
const LIFE := 1.3
const PUSH := 9.0

var _petals: Array[Node3D] = []
var _inner: Array[Node3D] = []
var _heart: MeshInstance3D
var _wave: MeshInstance3D
var _wave_mat := glow(BLOOM, 1.3, 0.0)
var _light: OmniLight3D
var _struck := false


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
	var at := global_position
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3(0, randf() * TAU, 0)
	var petal := solid(BLOOM, 0.0, 0.35)
	var pale := solid(BLOOM.lerp(Color.WHITE, 0.55), 0.0, 0.45)
	var leaf := solid(LEAF[1], 0.0, 0.2)
	var reach := maxf(1.5, enchant.size * 0.55)
	for i in PETALS:
		_petals.append(_petal(TAU * i / PETALS, reach, 0.55 + 0.2 * (i % 2), petal, pale))
	for i in PETALS / 2:
		_inner.append(_petal(TAU * (i + 0.5) / (PETALS / 2), reach * 0.6, 1.0, pale, petal))
	for i in 6:  # green leaves under the flower
		var l := _petal(TAU * (i + 0.25) / 6, reach * 0.9, 0.08, leaf, leaf)
		l.scale = Vector3(1.2, 1, 1)
		_petals.append(l)
	var ball := BoxMesh.new()
	ball.size = Vector3(0.5, 0.35, 0.5)
	_heart = add_mesh(ball, glow(POLLEN, 1.6, 0.95), Vector3(0, 0.25, 0))
	_heart.scale = Vector3.ONE * 0.01
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.03
	disc.radial_segments = 28
	_wave = add_mesh(disc, _wave_mat, Vector3(0, 0.08, 0))
	_light = flash(BLOOM, 3.0, enchant.size + 3.0, Vector3(0, 0.8, 0))


## A petal: a long flat leaf-shape of boxes (wider in the middle, a pale tip), its pivot at the flower's
## middle; it rises from lying flat to leaning out at `lift`.
func _petal(angle: float, length: float, lift: float, body: Material, tip: Material) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = Vector3(0, 0.1, 0)
	pivot.rotation.y = angle
	var hold := Node3D.new()
	pivot.add_child(hold)
	hold.set_meta("lift", lift)
	box(Vector3(length * 0.22, 0.05, length * 0.35), body, Vector3(0, 0, -length * 0.2), hold)
	box(Vector3(length * 0.34, 0.05, length * 0.4), body, Vector3(0, 0, -length * 0.55), hold)
	box(Vector3(length * 0.2, 0.05, length * 0.22), tip, Vector3(0, 0.01, -length * 0.85), hold)
	pivot.scale = Vector3.ONE * 0.01
	return pivot


func _process(delta: float) -> void:
	_t += delta
	var open := clampf(_t / OPEN, 0.0, 1.0)
	var fall := clampf((_t - OPEN - STAND) / FALL, 0.0, 1.0)
	if open >= 0.6 and not _struck:
		_struck = true
		_strike()
	var pop := open * (1.0 + sin(open * PI) * 0.25)
	for list: Array[Node3D] in [_petals, _inner]:
		for pivot in list:
			var hold: Node3D = pivot.get_child(0)
			pivot.scale = Vector3.ONE * maxf(0.01, pop * (1.0 - fall * 0.4))
			# rises up to lean out, then falls flat outwards
			hold.rotation.x = lerpf(-1.25, float(hold.get_meta("lift")), open) * (1.0 - fall) + fall * -0.05
	_heart.scale = Vector3.ONE * maxf(0.01, pop * (1.0 - fall))
	var k := clampf(_t / 0.35, 0.0, 1.0)
	var r := lerpf(0.5, enchant.size + 0.3, 1.0 - pow(1.0 - k, 2.0))
	_wave.scale = Vector3(r, 1.0, r)
	_wave_mat.albedo_color.a = 0.16 * (1.0 - k)
	_light.light_energy = 3.0 * maxf(0.0, 1.0 - _t / 0.6)
	if fall > 0.0 and not has_meta("pollen"):
		set_meta("pollen", true)
		_pollen()
	if _t >= LIFE:
		queue_free()


## The flower opens: the enemies around are pushed away, hurt and rooted.
func _strike() -> void:
	for enemy in enemies_near(global_position, enchant.size):
		var away := enemy.global_position - global_position
		away.y = 0.0
		hit(enemy, 1.0, false, global_position)
		if away.length() > 0.01:
			enemy.push(away.normalized() * PUSH)
	var petals := cubes(30, 1.0, 0.12, [Color(BLOOM, 1.0), Color(BLOOM.lerp(Color.WHITE, 0.5), 0.9), Color(BLOOM, 0.0)],
		false, 1.15, true)
	petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	petals.emission_ring_axis = Vector3.UP
	petals.emission_ring_radius = 1.4
	petals.emission_ring_inner_radius = 0.8
	petals.emission_ring_height = 0.2
	petals.direction = Vector3(1, 0.6, 0)
	petals.spread = 180.0
	petals.flatness = 0.6
	petals.initial_velocity_min = 3.0
	petals.initial_velocity_max = 6.0
	petals.damping_min = 2.0
	petals.damping_max = 4.0
	petals.gravity = Vector3(0, -2.5, 0)
	petals.position = Vector3(0, 0.5, 0)
	add_child(petals)
	free_later(petals)


## Pollen drifting up from the heart as the flower withers.
func _pollen() -> void:
	var p := cubes(24, 1.2, 0.06, [Color(POLLEN, 0.0), Color(POLLEN, 1.0), Color(POLLEN, 0.0)], true, 1.8, true)
	p.explosiveness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.3, 0)
	get_parent().add_child(p)  # outlives the flower
	p.global_position = global_position + Vector3(0, 0.4, 0)
	free_later(p)
