extends EnchantFx
## Pierścień Burzy (storm): a crackling ring of lightning spreads slowly around the hit enemy out to
## enchant.size m, hurting every enemy it passes, stops for a moment and comes back to the middle, pulling
## enemies in and hurting them again. The ring is a jagged loop of light (redrawn all the time, so it
## crackles) with short arcs down to the ground, sparks along it and a glow on the ground inside.

const OUT := 0.55
const HOLD := 0.14
const BACK := 0.45
const POINTS := 30
const SPIKES := 6
const REDRAW := 0.045
const PULL := 34.0

var _radius := 0.4
var _hit_out: Array[Enemy] = []
var _hit_back: Array[Enemy] = []
var _redraw := 0.0
var _halo_mat := glow(STORM_HALO, 1.7, 0.75)
var _core_mat := glow(STORM_CORE, 3.0, 1.0)
var _halo: MeshInstance3D
var _core: MeshInstance3D
var _spikes: MeshInstance3D
var _floor: MeshInstance3D
var _floor_mat := glow(STORM_HALO, 1.1, 0.25)
var _sparks: CPUParticles3D
var _light: OmniLight3D


func begin() -> void:
	var center := target.global_position if target else origin + forward * 2.2
	center.y = ground_y(center) if target == null else target.global_position.y
	global_position = center
	rotation = Vector3.ZERO
	_halo = add_mesh(null, _halo_mat)
	_core = add_mesh(null, _core_mat)
	_spikes = add_mesh(null, _halo_mat)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 32
	_floor = add_mesh(disc, _floor_mat, Vector3(0, 0.05, 0))
	_sparks = cubes(40, 0.35, 0.07, [Color(Color.WHITE, 1.0), Color(STORM, 0.8), Color(STORM, 0.0)], true, 2.4)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparks.emission_ring_axis = Vector3.UP
	_sparks.emission_ring_height = 0.3
	_sparks.direction = Vector3.UP
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 3.0
	_sparks.gravity = Vector3(0, -5.0, 0)
	_sparks.position = Vector3(0, 0.45, 0)
	add_child(_sparks)
	_light = flash(STORM, 2.5, 6.0, Vector3(0, 1.2, 0))
	_draw()


## Ring size over time: eases out, waits, snaps back.
func _radius_at(t: float) -> float:
	var full := enchant.size
	if t < OUT:
		var k := t / OUT
		return lerpf(0.4, full, 1.0 - pow(1.0 - k, 2.0))
	if t < OUT + HOLD:
		return full
	var k := clampf((t - OUT - HOLD) / BACK, 0.0, 1.0)
	return lerpf(full, 0.3, k * k)


func _draw() -> void:
	var loop := PackedVector3Array()
	for i in POINTS:
		var a := TAU * i / POINTS
		var r := _radius + randf_range(-0.14, 0.14)
		loop.append(Vector3(cos(a) * r, 0.45 + randf_range(-0.16, 0.16), sin(a) * r))
	_halo.mesh = line_mesh(loop, 0.24, true)
	_core.mesh = line_mesh(loop, 0.075, true)
	# short arcs from the ring down to the ground
	var arcs := ArrayMesh.new()
	for s in SPIKES:
		var top := loop[randi() % loop.size()]
		var bottom := Vector3(top.x * randf_range(0.9, 1.15), 0.02, top.z * randf_range(0.9, 1.15))
		var piece := line_mesh(bolt_points(top, bottom, 3, 0.1), 0.07)
		if piece.get_surface_count() > 0:
			arcs.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.surface_get_arrays(0))
	_spikes.mesh = arcs


func _process(delta: float) -> void:
	_t += delta
	var before := _radius
	_radius = _radius_at(_t)
	_redraw -= delta
	if _redraw <= 0.0:
		_redraw = REDRAW
		_draw()
	_floor.scale = Vector3(_radius, 1.0, _radius)
	_sparks.emission_ring_radius = _radius
	_sparks.emission_ring_inner_radius = maxf(0.0, _radius - 0.15)
	_light.light_energy = 2.0 + randf() * 1.5
	var center := global_position
	var back := _t >= OUT + HOLD
	for enemy in living_enemies():
		var to := enemy.global_position - center
		if absf(to.y) > 2.5:
			continue
		to.y = 0.0
		var d := to.length()
		if not back:
			# the ring passes it on the way out
			if not enemy in _hit_out and d - enemy.radius() <= _radius and d + enemy.radius() >= minf(before, _radius) - 0.3:
				_hit_out.append(enemy)
				hit(enemy, 1.0, false, center)
		elif d <= enchant.size + 1.0:
			if d > 0.6:
				enemy.push(-to.normalized() * PULL * delta)
			if not enemy in _hit_back and d - enemy.radius() >= _radius - 0.2 and d - enemy.radius() <= before + 0.3:
				_hit_back.append(enemy)
				hit(enemy, 1.0, false, center)
	var end := OUT + HOLD + BACK
	if _t >= end:
		# it snaps shut: a burst of sparks in the middle
		var burst := spark_burst(26, STORM, 6.0)
		burst.position = Vector3(0, 0.6, 0)
		get_parent().add_child(burst)
		burst.global_position = center + Vector3(0, 0.6, 0)
		free_later(burst)
		leave(_sparks)
		queue_free()
