extends EnchantFx
## Oko Burzy (storm set bonus): a storm cloud gathers over the player and follows them for `duration` s – a
## slowly turning ring of dark cloud blocks around a glowing eye, lit from inside by flickers, with rain
## streaks falling under it. Every so often a bolt falls from it on an enemy within `size` m (charged ones
## rather, and not the same one twice in a row): it hurts (the set's power) and charges it (not counted for the bonus). feed() – charge the player
## gathers meanwhile – makes it last longer (up to MAX_LIFE) and strike faster (down to FASTEST).

const HEIGHT := 5.5
const FIRST_STRIKE := 0.6
const SLOWEST := 1.0
const FASTEST := 0.3
const MAX_LIFE := 14.0
## Each stack of charge fed: seconds more, and how much faster the strikes come.
const PER_STACK_TIME := 0.3
const PER_STACK_SPEED := 0.05
const BOLT_LIFE := 0.28

var _left := 6.0
var _rate := 0.0
var _next := FIRST_STRIKE
var _cloud := Node3D.new()
var _ring := Node3D.new()
var _cloud_mat := shade(Color(0.18, 0.2, 0.27, 0.0))
var _edge_mat := shade(Color(0.32, 0.35, 0.44, 0.0))
var _eye_mat := glow(STORM_HALO, 1.6, 0.0)
var _flicker_mat := glow(STORM, 1.6, 0.0)
var _flickers: Array[MeshInstance3D] = []
var _rain: CPUParticles3D
var _bolts: Array[Dictionary] = []  # {"halo", "core", "age", "a", "b"}
var _halo_mat := glow(STORM_HALO, 1.8, 0.8)
var _core_mat := glow(STORM_CORE, 3.2, 1.0)
var _light: OmniLight3D
var _flash_light: OmniLight3D
## The enemy struck last (the next bolt picks another one if there is one).
var _last: Enemy


func begin() -> void:
	global_transform = Transform3D(Basis.IDENTITY, origin)
	_left = maxf(enchant.duration, 1.0)
	_cloud.position.y = HEIGHT
	add_child(_cloud)
	_cloud.add_child(_ring)
	# a ring of heavy dark blocks with lighter tops, open in the middle (the eye)
	for i in 26:
		var a := TAU * i / 26.0 + randf_range(-0.1, 0.1)
		var d := randf_range(1.6, 3.4)
		var s := randf_range(0.8, 1.5)
		var top := i % 3 == 0
		var puff := box(Vector3(s * 1.3, s * 0.7, s), _edge_mat if top else _cloud_mat,
			Vector3(cos(a) * d, (0.4 if top else 0.0) + randf_range(-0.2, 0.2), sin(a) * d), _ring)
		puff.rotation.y = -a
	# the eye: a glowing disc in the middle, and blocks lit from inside here and there
	var disc := CylinderMesh.new()
	disc.top_radius = 1.2
	disc.bottom_radius = 1.4
	disc.height = 0.3
	disc.radial_segments = 16
	add_mesh(disc, _eye_mat, Vector3(0, -0.1, 0), _cloud)
	for i in 6:
		var a := randf() * TAU
		var d := randf_range(1.4, 3.0)
		_flickers.append(box(Vector3(0.9, 0.35, 0.9), _flicker_mat, Vector3(cos(a) * d, -0.35, sin(a) * d), _ring))
	_rain = cubes(70, 0.55, 0.05, [Color(STORM, 0.0), Color(STORM, 0.55), Color(STORM, 0.0)], false, 1.2)
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(3.0, 0.1, 3.0)
	_rain.position = Vector3(0, HEIGHT - 0.4, 0)
	_rain.direction = Vector3.DOWN
	_rain.spread = 3.0
	_rain.gravity = Vector3(0, -20.0, 0)
	_rain.initial_velocity_min = 6.0
	_rain.initial_velocity_max = 8.0
	_rain.angular_velocity_min = 0.0
	_rain.angular_velocity_max = 0.0
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 1.0
	(_rain.mesh as BoxMesh).size = Vector3(0.03, 0.5, 0.03)
	add_child(_rain)
	_light = flash(STORM, 1.0, 9.0, Vector3(0, HEIGHT - 1.0, 0))
	_flash_light = flash(STORM_CORE, 0.0, 12.0, Vector3(0, 2.0, 0))
	_flash_light.top_level = true


## Charge the player gathered while the storm is up: it lasts longer and strikes faster.
func feed(stacks: int) -> void:
	_left = minf(_left + PER_STACK_TIME * stacks, MAX_LIFE)
	_rate += PER_STACK_SPEED * stacks


## Seconds between strikes now.
func interval() -> float:
	return maxf(FASTEST, SLOWEST / (1.0 + _rate))


func _process(delta: float) -> void:
	_t += delta
	_left -= delta
	var p := player()
	if p:
		global_position = global_position.lerp(p.global_position, 1.0 - exp(-6.0 * delta))
	var come := clampf(_t / 0.6, 0.0, 1.0)
	var go := clampf(_left / 0.8, 0.0, 1.0)
	var strength := minf(come, go)
	_cloud_mat.albedo_color.a = 0.93 * strength
	_edge_mat.albedo_color.a = 0.93 * strength
	_eye_mat.albedo_color.a = (0.25 + 0.15 * sin(_t * 5.0)) * strength
	_cloud.scale = Vector3.ONE * lerpf(0.5, 1.0, come)
	_ring.rotation.y += delta * (0.6 + _rate * 0.4)
	_rain.emitting = _left > 0.5
	_light.light_energy = (0.8 + 0.6 * randf()) * strength
	for f in _flickers:
		f.visible = randf() < 0.12 * strength
	_flicker_mat.albedo_color.a = 0.8
	# strikes
	_next -= delta
	if _next <= 0.0 and _left > 0.4:
		_next = interval()
		_strike()
	_update_bolts(delta)
	_flash_light.light_energy = maxf(0.0, _flash_light.light_energy - delta * 30.0)
	if _left <= 0.0 and _bolts.is_empty():
		queue_free()


## A bolt on an enemy in reach: the most charged, nearer ones first.
func _strike() -> void:
	var best: Enemy = null
	var best_score := -INF
	for enemy in living_enemies():
		var d := enemy.global_position.distance_to(global_position)
		if d > enchant.size:
			continue
		var score := enemy.status.shock * 0.5 - d * 0.4 + randf() * 2.0 - (6.0 if enemy == _last else 0.0)
		if score > best_score:
			best = enemy
			best_score = score
	if best == null:
		return
	_last = best
	var top := global_position + Vector3(randf_range(-1.2, 1.2), HEIGHT - 0.2, randf_range(-1.2, 1.2))
	var end := chest(best)
	hit(best, 1.0, false, top)
	if not best.is_dead():
		best.add_shock(1)  # straight on the enemy: the storm's own charge does not feed itself
	var bolt := {"a": top, "b": end, "age": 0.0}
	bolt["halo"] = add_mesh(null, _halo_mat.duplicate())
	bolt["core"] = add_mesh(null, _core_mat.duplicate())
	for part: MeshInstance3D in [bolt.halo, bolt.core]:
		part.top_level = true  # the bolt's points are in world space
		part.global_transform = Transform3D.IDENTITY
	_draw(bolt)
	_bolts.append(bolt)
	var sparks := spark_burst(16, STORM, 5.0)
	add_child(sparks)
	sparks.top_level = true
	sparks.global_position = end
	free_later(sparks)
	_flash_light.global_position = end + Vector3(0, 1.0, 0)
	_flash_light.light_energy = 6.0
	Sfx.play(self, "zap", end, -6.0, 0.1)


func _draw(bolt: Dictionary) -> void:
	var a: Vector3 = bolt.a
	var b: Vector3 = bolt.b
	var points := bolt_points(a, b, 9, 0.5)
	(bolt.halo as MeshInstance3D).mesh = line_mesh(points, 0.24)
	(bolt.core as MeshInstance3D).mesh = line_mesh(points, 0.08)


func _update_bolts(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		var bolt := _bolts[i]
		bolt.age += delta
		var k: float = bolt.age / BOLT_LIFE
		if k >= 1.0:
			(bolt.halo as Node).queue_free()
			(bolt.core as Node).queue_free()
			_bolts.remove_at(i)
			continue
		if randf() < 0.5:
			_draw(bolt)
		((bolt.halo as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.8 * (1.0 - k)
		((bolt.core as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 1.0 - k * k
