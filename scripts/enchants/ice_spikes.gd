extends EnchantFx
## Lodowe Kolce (ice): a nova of frost around the player – rings of ice spikes burst out of the ground one
## after another, leaning outwards, up to enchant.size m away. Each ring hurts and chills (EnemyStatus chill)
## the enemies it reaches. The spikes stand for a moment, then crack into shards and sink; frost spreads on
## the ground under them and cold mist rolls out.

const RINGS := 3
const RING_EVERY := 0.08
const GROW := 0.14
const STAND := 0.85
const SINK := 0.3
const LIFE := 1.75

var _rings: Array[Array] = []  # spikes (pivots) of each ring
var _radii: Array[float] = []
var _struck: Array[Enemy] = []
var _shattered: Array[bool] = []
var _body_mat := ice(0.78)
var _core_mat := glow(FROST, 1.5, 0.9)
var _frost: MeshInstance3D
var _frost_mat := glow(ICE, 1.15, 0.0)
var _light: OmniLight3D


func begin() -> void:
	var at := origin
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3.ZERO
	var reach := maxf(enchant.size, 1.5)
	for r in RINGS:
		var radius := lerpf(1.0, reach - 0.3, float(r) / (RINGS - 1))
		_radii.append(radius)
		var count := 8 + r * 5
		var spikes: Array[Node3D] = []
		for i in count:
			var a := TAU * (i + randf_range(-0.25, 0.25) + r * 0.5) / count
			var spot := at + Vector3(cos(a), 0, sin(a)) * (radius + randf_range(-0.2, 0.2))
			spikes.append(_spike(spot, a, lerpf(0.7, 1.15, float(r) / (RINGS - 1)) * randf_range(0.75, 1.15)))
		_rings.append(spikes)
		_shattered.append(false)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 24
	_frost = add_mesh(disc, _frost_mat, Vector3(0, 0.05, 0))
	var mist := cubes(30, 0.9, 0.35, [Color(FROST, 0.0), Color(FROST, 0.5), Color(ICE, 0.0)], false, 1.1, true)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	mist.emission_ring_axis = Vector3.UP
	mist.emission_ring_radius = 0.8
	mist.emission_ring_inner_radius = 0.5
	mist.emission_ring_height = 0.1
	mist.direction = Vector3(1, 0.2, 0)
	mist.spread = 180.0
	mist.flatness = 0.9
	mist.initial_velocity_min = 3.0
	mist.initial_velocity_max = 5.0
	mist.damping_min = 3.0
	mist.damping_max = 5.0
	mist.gravity = Vector3.ZERO
	mist.position = Vector3(0, 0.3, 0)
	add_child(mist)
	free_later(mist)
	_light = flash(ICE_DEEP, 3.0, reach + 3.0, Vector3(0, 1.0, 0))


## One spike: a pale ice block leaning outwards (its pivot on the ground), a white core and a pointed tip.
func _spike(at: Vector3, angle: float, height: float) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = Vector3(at.x, ground_y(at) - 0.1, at.z)
	var out := Vector3(cos(angle), 0, sin(angle))
	pivot.basis = Basis(out.cross(Vector3.UP).normalized(), -deg_to_rad(randf_range(18.0, 35.0))) \
		* Basis(Vector3.UP, randf() * TAU)
	var w := height * 0.28
	box(Vector3(w, height, w), _body_mat, Vector3(0, height * 0.5, 0), pivot)
	box(Vector3(w * 0.4, height * 0.9, w * 0.4), _core_mat, Vector3(0, height * 0.45, 0), pivot)
	var tip := box(Vector3(w * 0.7, w * 0.7, w * 0.7), _body_mat, Vector3(0, height, 0), pivot)
	tip.rotation = Vector3(PI / 4, 0, PI / 4)
	pivot.scale = Vector3(1, 0.01, 1)
	return pivot


func _process(delta: float) -> void:
	_t += delta
	for r in _rings.size():
		var start := r * RING_EVERY
		var k := (_t - start) / GROW
		if k < 0.0:
			continue
		_strike_ring(r)  # every ring hurts once, as it rises
		var grow := 1.0 + sin(clampf(k, 0.0, 1.0) * PI) * 0.25 if k < 1.0 else 1.0
		var up := clampf(k, 0.0, 1.0) * grow
		var sink := clampf((_t - start - STAND) / SINK, 0.0, 1.0)
		if sink > 0.0 and not _shattered[r]:
			_shattered[r] = true
			_shatter(r)
		for pivot: Node3D in _rings[r]:
			pivot.scale = Vector3(1.0 - sink * 0.6, maxf(0.01, up * (1.0 - sink)), 1.0 - sink * 0.6)
	var spread := clampf(_t / 0.35, 0.0, 1.0)
	var r := lerpf(0.5, enchant.size + 0.5, 1.0 - pow(1.0 - spread, 2.0))
	_frost.scale = Vector3(r, 1.0, r)
	_frost_mat.albedo_color.a = 0.22 * clampf((LIFE - _t) / 0.6, 0.0, 1.0) * spread
	_light.light_energy = 3.0 * maxf(0.0, 1.0 - _t / 0.7)
	if _t >= LIFE:
		queue_free()


## A ring rises: the enemies it reaches (not yet struck) are hurt and chilled.
func _strike_ring(r: int) -> void:
	if get_meta("struck_%d" % r, false):
		return
	set_meta("struck_%d" % r, true)
	for enemy in enemies_near(global_position, _radii[r] + 0.6):
		if enemy in _struck:
			continue
		_struck.append(enemy)
		hit(enemy, 1.0, false, global_position)


## A ring cracks: shards fly out of it.
func _shatter(r: int) -> void:
	var shards := cubes(10 + r * 8, 0.6, 0.1, [Color(FROST, 1.0), Color(ICE, 0.9), Color(ICE_DEEP, 0.0)], false, 1.3, true)
	shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	shards.emission_ring_axis = Vector3.UP
	shards.emission_ring_radius = _radii[r]
	shards.emission_ring_inner_radius = _radii[r] - 0.3
	shards.emission_ring_height = 0.6
	shards.direction = Vector3.UP
	shards.spread = 60.0
	shards.gravity = Vector3(0, -12.0, 0)
	shards.initial_velocity_min = 2.0
	shards.initial_velocity_max = 4.5
	shards.position = Vector3(0, 0.5, 0)
	add_child(shards)
	free_later(shards)
