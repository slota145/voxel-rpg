extends EnchantFx
## Pękający Lód (ice set bonus): an enemy's ice crystal bursts (its freeze melts or it dies frozen). Big ice
## shards fly out, a white ring of frost races over the ground and a cold flash lights up; the enemies within
## `size` m (not the one whose ice broke) are hurt (the set's power) and get `count` stacks of chill – enough
## for the chilled ones to freeze, so freezing spreads from crystal to crystal.

const LIFE := 1.1
const RING_TIME := 0.4

var _ring: MeshInstance3D
var _ring_mat := glow(FROST, 1.3, 0.0)
var _frost: MeshInstance3D
var _frost_mat := glow(ICE, 1.1, 0.0)
var _shards: Array[Dictionary] = []  # {"mesh", "velocity", "spin"}
var _shard_mat := ice(0.85)
var _light: OmniLight3D
var _struck := false


func begin() -> void:
	var at := origin
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3.ZERO
	# shards of the crystal: big ice blocks flying out and falling
	for i in 12:
		var a := TAU * i / 12.0 + randf_range(-0.2, 0.2)
		var s := randf_range(0.18, 0.4)
		var mesh := box(Vector3(s, s * randf_range(1.2, 2.2), s), _shard_mat, Vector3(0, 0.8, 0))
		mesh.rotation = Vector3(randf(), randf(), randf()) * TAU
		var out := Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 6.0) + Vector3(0, randf_range(3.0, 6.0), 0)
		_shards.append({"mesh": mesh, "velocity": out, "spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))})
	var dust := cubes(40, 0.7, 0.1, [Color(FROST, 1.0), Color(ICE, 0.9), Color(ICE_DEEP, 0.0)], false, 1.3, true)
	dust.spread = 180.0
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 5.5
	dust.gravity = Vector3(0, -10.0, 0)
	dust.position = Vector3(0, 0.8, 0)
	add_child(dust)
	free_later(dust)
	var mist := cubes(16, 0.9, 0.4, [Color(FROST, 0.0), Color(FROST, 0.5), Color(ICE, 0.0)], false, 1.1, true)
	mist.spread = 180.0
	mist.flatness = 0.8
	mist.initial_velocity_min = 2.0
	mist.initial_velocity_max = 3.5
	mist.damping_min = 3.0
	mist.damping_max = 4.0
	mist.gravity = Vector3.ZERO
	mist.position = Vector3(0, 0.4, 0)
	add_child(mist)
	free_later(mist)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.85
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 4
	_ring = add_mesh(ring, _ring_mat, Vector3(0, 0.12, 0))
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 20
	_frost = add_mesh(disc, _frost_mat, Vector3(0, 0.05, 0))
	_light = flash(ICE, 5.0, enchant.size + 4.0, Vector3(0, 1.2, 0))


func _process(delta: float) -> void:
	_t += delta
	if not _struck:
		# the burst bites (the enemy whose ice broke is set after begin(), so it waits for the first frame)
		_struck = true
		for enemy in enemies_near(global_position, enchant.size):
			if enemy != target:
				hit(enemy, 1.0, false, global_position)
	for shard in _shards:
		var mesh: MeshInstance3D = shard.mesh
		shard.velocity += Vector3(0, -16.0, 0) * delta
		mesh.position += (shard.velocity as Vector3) * delta
		mesh.rotation += (shard.spin as Vector3) * delta
		if mesh.position.y < 0.1:
			mesh.position.y = 0.1
			shard.velocity = (shard.velocity as Vector3) * Vector3(0.4, 0.0, 0.4)
		mesh.scale = Vector3.ONE * clampf((LIFE - _t) / 0.3, 0.0, 1.0)
	var k := clampf(_t / RING_TIME, 0.0, 1.0)
	var r := lerpf(0.3, enchant.size, 1.0 - pow(1.0 - k, 2.5))
	_ring.scale = Vector3(r, 0.5, r)
	_ring_mat.albedo_color.a = clampf((1.0 - k) * 2.0, 0.0, 1.0)
	_frost.scale = Vector3(r, 1.0, r)
	_frost_mat.albedo_color.a = 0.3 * clampf((LIFE - _t) / 0.5, 0.0, 1.0)
	_light.light_energy = 5.0 * maxf(0.0, 1.0 - _t / 0.4)
	if _t >= LIFE:
		queue_free()
