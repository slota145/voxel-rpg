extends EnchantFx
## Pijawka (blood): drains life from the hit enemy – a dark red siphon flickers between it and the player and
## glowing drops of blood fly along curving paths into the player's chest; when they arrive, a red ring
## pulses around the player and they heal (enchant.heal of the damage done, twice as much from a bleeding
## enemy). Works in world space (follows the player as they move).

const LIFE := 1.25
const DROPS := 16
const FLY := 0.5
const SPREAD := 0.06

var _drops: Array[MeshInstance3D] = []
var _paths: Array[Vector3] = []  # a bend for each drop
var _drop_mat := glow(BLOOD[0], 1.15, 0.95)
var _siphon: MeshInstance3D
var _siphon_mat := glow(BLOOD[1], 1.2, 0.0)
var _ring: MeshInstance3D
var _ring_mat := glow(BLOOD[1], 1.2, 0.0)
var _source := Vector3.ZERO
var _gain := 0.0
var _healed := false
var _light: OmniLight3D
var _trail: CPUParticles3D


func begin() -> void:
	global_transform = Transform3D.IDENTITY  # children are placed in world space
	if target == null or target.is_dead():
		queue_free()
		return
	_source = chest(target)
	var before := target.vitals.health
	var bleeding := target.status.bleeding()
	hit(target, 1.0, false, origin)
	_gain = maxf(0.0, before - target.vitals.health) * enchant.heal * (2.0 if bleeding else 1.0)
	for i in DROPS:
		var drop := box(Vector3.ONE * randf_range(0.14, 0.24), _drop_mat, _source)
		drop.rotation = Vector3(randf(), randf(), randf()) * TAU
		_drops.append(drop)
		_paths.append(Vector3(randf_range(-1, 1), randf_range(0.3, 1.3), randf_range(-1, 1)) * 1.1)
	_siphon = add_mesh(null, _siphon_mat)
	_trail = cubes(40, 0.35, 0.07, [Color(BLOOD[0], 0.9), Color(BLOOD[1], 0.7), Color(BLOOD[2], 0.0)], false, 1.3)
	_trail.spread = 180.0
	_trail.initial_velocity_min = 0.1
	_trail.initial_velocity_max = 0.4
	_trail.gravity = Vector3(0, -2.0, 0)
	_trail.position = _source
	add_child(_trail)
	var burst := cubes(16, 0.5, 0.1, [Color(BLOOD[0], 1.0), Color(BLOOD[2], 0.0)], false, 1.1, true)
	burst.spread = 180.0
	burst.initial_velocity_min = 1.0
	burst.initial_velocity_max = 2.5
	burst.gravity = Vector3(0, -8.0, 0)
	burst.position = _source
	add_child(burst)
	free_later(burst)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.8
	ring.outer_radius = 1.0
	ring.rings = 24
	ring.ring_segments = 4
	_ring = add_mesh(ring, _ring_mat)
	_ring.visible = false
	_light = flash(BLOOD[1], 2.0, 4.0, _source)


## Where the drops fly to: the player's chest, wherever they are now.
func _sink() -> Vector3:
	if is_instance_valid(combat) and combat.get_parent() is Node3D:
		return (combat.get_parent() as Node3D).global_position + Vector3(0, 1.1, 0)
	return origin + Vector3(0, 1.1, 0)


func _process(delta: float) -> void:
	_t += delta
	var sink := _sink()
	var mid := (_source + sink) * 0.5
	# the drops: each leaves a little later and flies on its own curve (a quadratic bend), speeding up
	var lead := Vector3.ZERO
	for i in _drops.size():
		var k := clampf((_t - i * SPREAD) / FLY, 0.0, 1.0)
		var drop := _drops[i]
		drop.visible = k > 0.0 and k < 1.0
		if not drop.visible:
			continue
		var e := k * k * (3.0 - 2.0 * k)
		var bend := mid + _paths[i]
		var p := _source.lerp(bend, e).lerp(bend.lerp(sink, e), e)
		drop.global_position = p
		drop.rotation += Vector3(9, 7, 5) * delta
		drop.scale = Vector3.ONE * (1.0 - 0.5 * k)
		if lead == Vector3.ZERO:
			lead = p
	_trail.emitting = lead != Vector3.ZERO
	if lead != Vector3.ZERO:
		_trail.global_position = lead
	# a flickering siphon between them while the drops fly
	var flow := clampf(1.0 - absf(_t - 0.35) / 0.45, 0.0, 1.0)
	_siphon_mat.albedo_color.a = minf(1.0, 1.4 * flow) * (0.75 + randf() * 0.25)
	if flow > 0.0:
		_siphon.mesh = line_mesh(bolt_points(_source, sink, 8, 0.25), 0.05)
	_light.position = _source.lerp(sink, clampf(_t / (FLY + DROPS * SPREAD), 0.0, 1.0))
	_light.light_energy = 2.0 * (1.0 - clampf(_t / LIFE, 0.0, 1.0))
	# the drops arrive: the player heals and a ring pulses around them
	var arrive := FLY + 0.12
	if _t >= arrive and not _healed:
		_healed = true
		if is_instance_valid(combat) and _gain > 0.0:
			combat.heal(_gain)
		var soak := spark_burst(18, BLOOD[0], 3.0, 0.07)
		add_child(soak)
		soak.global_position = sink
		free_later(soak)
	if _t >= arrive:
		var k := clampf((_t - arrive) / 0.5, 0.0, 1.0)
		_ring.visible = true
		_ring.global_position = Vector3(sink.x, sink.y - 1.0, sink.z)
		var r := lerpf(0.4, 1.4, 1.0 - pow(1.0 - k, 3.0))
		_ring.scale = Vector3(r, 0.3, r)
		_ring_mat.albedo_color.a = clampf((1.0 - k) * 2.0, 0.0, 1.0)
	if _t >= LIFE:
		queue_free()
