extends EnchantFx
## Drugi Oddech (nature, when health falls low; a long wait between): a gust of leaves and blossoms spirals up
## around the player, a green ring of life spreads over the ground and flowers spring up in it; the player
## heals (enchant.heal of full health, less at lower levels) and vines shoot along the ground at the enemies
## around (enchant.size m), hurting a little and winding them up strongly (EnemyStatus entanglement).

const LIFE := 1.6
const RING_TIME := 0.45
const VINE_TIME := 0.25
const FLOWERS := 14

var _ring: MeshInstance3D
var _ring_mat := glow(LEAF[0], 1.2, 0.0)
var _edge: MeshInstance3D
var _edge_mat := glow(LEAF[0], 1.7, 0.0)
var _column: MeshInstance3D
var _column_mat := glow(LEAF[0], 1.6, 0.0)
var _flowers: Array[Node3D] = []
var _vines: Array[Dictionary] = []  # {"enemy", "mesh", "from", "struck"}
var _vine_mat := solid(LEAF[1], 0.0, 0.3)
var _light: OmniLight3D


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
	var at := global_position
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3.ZERO
	if is_instance_valid(combat):
		combat.heal(combat.vitals.max_health * enchant.heal * level_part)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.03
	disc.radial_segments = 28
	_ring = add_mesh(disc, _ring_mat, Vector3(0, 0.06, 0))
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 4
	_edge = add_mesh(torus, _edge_mat, Vector3(0, 0.1, 0))
	var tube := CylinderMesh.new()
	tube.top_radius = 0.9
	tube.bottom_radius = 1.1
	tube.height = 3.2
	tube.radial_segments = 16
	tube.cap_top = false
	tube.cap_bottom = false
	_column = add_mesh(tube, _column_mat, Vector3(0, 1.6, 0))
	# leaves and petals whirling up around the player
	var swirl := cubes(60, 1.3, 0.12, [Color(LEAF[0], 1.0), Color(LEAF[1], 0.95), Color(BLOOM, 0.8), Color(LEAF[2], 0.0)],
		false, 1.2, true)
	swirl.explosiveness = 0.5
	swirl.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	swirl.emission_ring_axis = Vector3.UP
	swirl.emission_ring_radius = 1.2
	swirl.emission_ring_inner_radius = 0.7
	swirl.emission_ring_height = 0.2
	swirl.direction = Vector3.UP
	swirl.spread = 15.0
	swirl.initial_velocity_min = 2.5
	swirl.initial_velocity_max = 4.5
	swirl.orbit_velocity_min = 0.6
	swirl.orbit_velocity_max = 0.9
	swirl.gravity = Vector3(0, -1.0, 0)
	swirl.local_coords = true
	swirl.position = Vector3(0, 0.2, 0)
	add_child(swirl)
	free_later(swirl)
	var sparkle := spark_burst(24, LEAF[0], 3.0, 0.07)
	sparkle.position = Vector3(0, 1.2, 0)
	add_child(sparkle)
	free_later(sparkle)
	_light = flash(LEAF[0], 3.5, 7.0, Vector3(0, 1.4, 0))
	var petal := solid(BLOOM, 0.0, 0.4)
	var heart := solid(POLLEN, 0.0, 0.8)
	var stem := solid(LEAF[1])
	for i in FLOWERS:
		var a := randf() * TAU
		var spot := at + Vector3(cos(a), 0, sin(a)) * randf_range(0.8, enchant.size * 0.8)
		_flowers.append(_flower(spot, petal, heart, stem))
	for enemy in enemies_near(global_position, enchant.size):
		var mesh := add_mesh(ArrayMesh.new(), _vine_mat)
		mesh.top_level = true
		mesh.global_transform = Transform3D.IDENTITY
		_vines.append({"enemy": enemy, "mesh": mesh, "struck": false, "delay": randf_range(0.0, 0.12)})


## A small flower: a stem, four petals and a yellow heart; it grows out of the ground.
func _flower(at: Vector3, petal: Material, heart: Material, stem: Material) -> Node3D:
	var f := Node3D.new()
	add_child(f)
	f.global_position = Vector3(at.x, ground_y(at), at.z)
	f.rotation.y = randf() * TAU
	var h := randf_range(0.25, 0.45)
	box(Vector3(0.04, h, 0.04), stem, Vector3(0, h * 0.5, 0), f)
	for k in 4:
		var a := TAU * k / 4.0
		var p := box(Vector3(0.16, 0.04, 0.1), petal, Vector3(cos(a) * 0.1, h, sin(a) * 0.1), f)
		p.rotation.y = -a
	box(Vector3(0.08, 0.07, 0.08), heart, Vector3(0, h + 0.02, 0), f)
	f.scale = Vector3.ONE * 0.01
	f.set_meta("delay", randf_range(0.05, 0.4))
	return f


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / RING_TIME, 0.0, 1.0)
	var r := lerpf(0.4, enchant.size + 0.4, 1.0 - pow(1.0 - k, 2.0))
	var fade := clampf((LIFE - _t) / 0.6, 0.0, 1.0)
	_ring.scale = Vector3(r, 1.0, r)
	_ring_mat.albedo_color.a = 0.12 * fade * minf(1.0, _t / 0.1)
	_edge.scale = Vector3(r, 2.0, r)
	_edge_mat.albedo_color.a = 0.8 * fade * minf(1.0, _t / 0.1)
	_column.scale = Vector3(1.0 + k * 0.3, 0.3 + k * 0.7, 1.0 + k * 0.3)
	_column_mat.albedo_color.a = 0.28 * maxf(0.0, 1.0 - _t / 0.9)
	_light.light_energy = 3.5 * maxf(0.0, 1.0 - _t / 1.0)
	for f in _flowers:
		var g := clampf((_t - float(f.get_meta("delay"))) / 0.2, 0.0, 1.0)
		var s := g * (1.0 + sin(g * PI) * 0.3) * fade
		f.scale = Vector3.ONE * maxf(0.01, s)
	for v in _vines:
		_update_vine(v)
	if _t >= LIFE:
		queue_free()


## A vine runs over the ground from the player to an enemy, then climbs it (and the enemy is struck).
func _update_vine(v: Dictionary) -> void:
	var mesh: MeshInstance3D = v.mesh
	if not is_instance_valid(v.enemy):  # (gone: not even assigned to a typed variable)
		mesh.visible = false
		return
	var enemy: Enemy = v.enemy
	var reach := clampf((_t - float(v.delay)) / VINE_TIME, 0.0, 1.0)
	var back := clampf((_t - 1.1) / 0.4, 0.0, 1.0)
	if reach >= 1.0 and not v.struck:
		v.struck = true
		hit(enemy, 1.0, false, global_position)
	var from := global_position + Vector3(0, 0.1, 0)
	var to := enemy.global_position + Vector3(0, 0.1, 0)
	var side := (to - from).cross(Vector3.UP).normalized()
	var points := PackedVector3Array()
	var shown := reach * (1.0 - back)
	for i in 11:
		var k := float(i) / 10.0 * shown
		var p := from.lerp(to, k) + side * sin(k * TAU * 2.0) * 0.25
		p.y = ground_y(p) + 0.1
		points.append(p)
	if reach >= 1.0 and back < 1.0:  # winds up around the enemy
		var r := enemy.radius() * 0.9
		for i in 6:
			var a := float(i) / 5.0 * TAU * 1.2
			points.append(to + Vector3(cos(a) * r, i * 0.15 * enemy.type.size * (1.0 - back), sin(a) * r))
	if shown > 0.02:
		mesh.mesh = line_mesh(points, 0.09)
		mesh.visible = true
	else:
		mesh.visible = false
