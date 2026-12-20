extends EnchantFx
## Zamieć (ice): a snowstorm rises over the hit enemy's spot for enchant.duration seconds, enchant.size m
## around. Every TICK it hurts and chills (EnemyStatus chill) the enemies inside, so the ones that stay
## freeze. A low grey-white cloud hangs over it, snow whirls down in a spiral, streaks of wind circle at
## different heights, cold mist drifts, frost and snow drifts cover the ground. At most MOST at once.

const GROUP := &"blizzard"
const MOST := 2
const TICK := 0.5
const CLOUD_HEIGHT := 4.2
const STREAKS := 7

var _snow: CPUParticles3D
var _flakes: CPUParticles3D
var _mist: CPUParticles3D
var _cloud := Node3D.new()
var _cloud_mat := shade(Color(0.58, 0.64, 0.74, 0.0))
var _cloud_top_mat := shade(Color(0.86, 0.9, 0.96, 0.0))
var _streaks: Array[Node3D] = []
var _streak_mat := glow(FROST, 1.2, 0.0)
var _frost: MeshInstance3D
var _frost_mat := glow(ICE, 1.1, 0.0)
var _drifts: Array[MeshInstance3D] = []
var _drift_mat := shade(Color(0.95, 0.98, 1.0, 0.0))
var _light: OmniLight3D
var _tick := 0.0


func begin() -> void:
	var others := get_tree().get_nodes_in_group(GROUP)
	if others.size() >= MOST:
		(others[0] as Node).set("_t", 999.0)
	add_to_group(GROUP)
	var at := target.global_position if target and not target.is_dead() else origin + forward * 2.5
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3.ZERO
	var r := maxf(enchant.size, 1.5)
	# the cloud
	_cloud.position.y = CLOUD_HEIGHT
	add_child(_cloud)
	# lumpy puffs: a darker, heavier underside and light tops
	for i in 22:
		var a := randf() * TAU
		var d := sqrt(randf()) * r * 0.9
		var s := randf_range(0.6, 1.3) * (1.0 - d / (r * 1.6))
		var top := i % 3 == 0
		var puff := box(Vector3(s * 1.2, s * 0.8, s), _cloud_top_mat if top else _cloud_mat,
			Vector3(cos(a) * d, (0.45 if top else 0.0) + randf_range(-0.15, 0.25), sin(a) * d), _cloud)
		puff.rotation.y = randf() * TAU
	# snow whirling down
	_snow = cubes(170, 1.6, 0.1, [Color(FROST, 0.0), Color(FROST, 1.0), Color(FROST, 0.9), Color(ICE, 0.0)], false, 1.25)
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(r, 0.5, r)
	_snow.position = Vector3(0, CLOUD_HEIGHT - 0.5, 0)
	_snow.direction = Vector3(0.5, -1, 0)
	_snow.spread = 20.0
	_snow.initial_velocity_min = 2.0
	_snow.initial_velocity_max = 3.5
	_snow.gravity = Vector3(0, -2.0, 0)
	_snow.tangential_accel_min = 4.0
	_snow.tangential_accel_max = 8.0
	_snow.particle_flag_rotate_y = true
	add_child(_snow)
	# big flakes near the ground, swirling
	_flakes = cubes(36, 1.0, 0.13, [Color(FROST, 0.0), Color(FROST, 0.95), Color(ICE, 0.0)], false, 1.3)
	_flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_flakes.emission_ring_axis = Vector3.UP
	_flakes.emission_ring_radius = r
	_flakes.emission_ring_inner_radius = r * 0.3
	_flakes.emission_ring_height = 1.6
	_flakes.position = Vector3(0, 1.0, 0)
	_flakes.direction = Vector3.UP
	_flakes.spread = 30.0
	_flakes.initial_velocity_min = 0.3
	_flakes.initial_velocity_max = 1.0
	_flakes.gravity = Vector3(0, -0.6, 0)
	_flakes.tangential_accel_min = 10.0
	_flakes.tangential_accel_max = 16.0
	add_child(_flakes)
	_mist = cubes(16, 1.8, 0.6, [Color(FROST, 0.0), Color(FROST, 0.32), Color(ICE, 0.0)], false, 1.05)
	_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_mist.emission_box_extents = Vector3(r * 0.8, 0.3, r * 0.8)
	_mist.position = Vector3(0, 0.5, 0)
	_mist.spread = 180.0
	_mist.flatness = 0.8
	_mist.initial_velocity_min = 0.2
	_mist.initial_velocity_max = 0.6
	_mist.gravity = Vector3.ZERO
	_mist.tangential_accel_min = 1.0
	_mist.tangential_accel_max = 2.0
	add_child(_mist)
	# streaks of wind circling
	for i in STREAKS:
		var pivot := Node3D.new()
		pivot.position.y = randf_range(0.4, 3.0)
		pivot.rotation.y = randf() * TAU
		pivot.set_meta("speed", randf_range(3.5, 6.0))
		add_child(pivot)
		var radius := randf_range(0.6, r)
		var arc := PackedVector3Array()
		var span := randf_range(0.6, 1.2)
		for k in 7:
			var a := span * k / 6.0
			arc.append(Vector3(cos(a) * radius, sin(k * 0.9) * 0.08, sin(a) * radius))
		add_mesh(line_mesh(arc, 0.05), _streak_mat, Vector3.ZERO, pivot)
		_streaks.append(pivot)
	# frost and drifts on the ground
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 24
	_frost = add_mesh(disc, _frost_mat, Vector3(0, 0.05, 0))
	_frost.scale = Vector3(r, 1, r)
	for i in 10:
		var a := randf() * TAU
		var d := randf_range(0.2, r * 0.9)
		var spot := at + Vector3(cos(a) * d, 0, sin(a) * d)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(randf_range(0.3, 0.7), 0.1, randf_range(0.3, 0.6))
		var drift := add_mesh(mesh, _drift_mat)
		drift.global_position = Vector3(spot.x, ground_y(spot) + 0.05, spot.z)
		drift.rotation.y = randf() * TAU
		drift.set_meta("at", randf_range(0.3, 1.8))
		drift.scale = Vector3.ZERO
		_drifts.append(drift)
	_light = flash(ICE_DEEP, 0.0, r + 4.0, Vector3(0, 2.0, 0))


func _process(delta: float) -> void:
	_t += delta
	var life := maxf(enchant.duration, 1.0)
	var come := clampf(_t / 0.5, 0.0, 1.0)
	var go := clampf((life - _t) / 0.7, 0.0, 1.0)
	var strength := minf(come, go)
	_snow.emitting = _t < life - 0.5
	_flakes.emitting = _snow.emitting
	_mist.emitting = _snow.emitting
	_cloud_mat.albedo_color.a = 0.92 * strength
	_cloud_top_mat.albedo_color.a = 0.92 * strength
	_cloud.rotation.y += delta * 0.4
	_cloud.scale = Vector3.ONE * lerpf(0.6, 1.0, come)
	for pivot in _streaks:
		pivot.rotation.y += delta * float(pivot.get_meta("speed"))
	_streak_mat.albedo_color.a = 0.45 * strength * (0.75 + 0.25 * sin(_t * 9.0))
	_frost_mat.albedo_color.a = 0.28 * strength
	_drift_mat.albedo_color.a = 0.9 * go
	for drift in _drifts:
		drift.scale = Vector3.ONE * clampf((_t - float(drift.get_meta("at"))) / 0.6, 0.0, 1.0)
	_light.light_energy = 1.6 * strength
	# the storm bites the enemies inside
	_tick -= delta
	if _tick <= 0.0 and _t < life - 0.3:
		_tick = TICK
		for enemy in enemies_near(global_position, maxf(enchant.size, 1.5)):
			hurt(enemy)
	if _t >= life:
		queue_free()
