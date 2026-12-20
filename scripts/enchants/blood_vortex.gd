extends EnchantFx
## Krwawy Wir (blood set bonus): blood of fallen enemies gathers in drops whirling around the player – each on
## its own tilted orbit, at its own distance, height and speed (a vortex, not rings). A drop flies in from the
## fallen enemy first. Drops hurt the enemies they pass through (a part of the set's power, and bleeding; each
## enemy at most every DROP_GAP s per drop). With `count` drops the vortex bursts: a wave of blood rolls out
## `size` m (hurting and bleeding every enemy it reaches), the drops pour into the player and heal them
## (`heal` of their health per drop). Without new drops for IDLE s the drops fall off one by one.

const FLY_IN := 0.4
const DROP_GAP := 0.6
const DROP_PART := 0.5
const BURST_PART := 3.0
const IDLE := 18.0
const FALL_EVERY := 0.8
const POUR := 0.45
const WAVE := 0.6

## Each drop: {"mesh", "trail", "radius", "height", "tilt": Basis, "angle", "speed", "from", "age", "hits": {}}.
var _drops: Array[Dictionary] = []
var _drop_mat := glow(BLOOD[0], 1.15, 1.0)
var _core_mat := glow(Color(1.0, 0.55, 0.5), 1.2, 1.0)
var _idle := 0.0
var _fall := 0.0
var _burst_t := -1.0
var _pour: Array[Vector3] = []
var _wave: MeshInstance3D
var _wave_mat := glow(BLOOD[1], 1.15, 0.0)
var _light: OmniLight3D


func begin() -> void:
	global_transform = Transform3D(Basis.IDENTITY, origin)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.86
	ring.outer_radius = 1.0
	ring.rings = 36
	ring.ring_segments = 4
	_wave = add_mesh(ring, _wave_mat, Vector3(0, 0.15, 0))
	_wave.visible = false
	_light = flash(BLOOD[1], 0.0, 5.0, Vector3(0, 1.2, 0))


func drops() -> int:
	return _drops.size()


## The blood of a fallen enemy (its chest) joins the vortex.
func add_drop(from: Vector3) -> void:
	if _burst_t >= 0.0:
		return  # bursting now
	_idle = 0.0
	var mesh := box(Vector3.ONE * 0.24, _drop_mat)
	box(Vector3.ONE * 0.13, _core_mat, Vector3.ZERO, mesh)
	mesh.top_level = true
	mesh.global_position = from
	var trail := cubes(14, 0.35, 0.1, [Color(BLOOD[0], 0.9), Color(BLOOD[1], 0.7), Color(BLOOD[2], 0.0)], false, 1.1)
	trail.spread = 180.0
	trail.initial_velocity_min = 0.05
	trail.initial_velocity_max = 0.2
	trail.gravity = Vector3(0, -1.5, 0)
	mesh.add_child(trail)
	var n := _drops.size()
	var tilt := Basis(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), randf_range(0.15, 0.6))
	_drops.append({"mesh": mesh, "trail": trail, "radius": 1.1 + (n % 4) * 0.4 + randf_range(-0.1, 0.1),
		"height": randf_range(0.5, 2.0), "tilt": tilt, "angle": randf() * TAU,
		"speed": randf_range(2.6, 4.0) * (1.0 if n % 3 else -1.0), "from": from, "age": 0.0, "hits": {}})
	var splash := spark_burst(10, BLOOD[0], 2.5, 0.08)
	add_child(splash)
	splash.top_level = true
	splash.global_position = from
	free_later(splash)
	if _drops.size() >= enchant.count:
		_burst()


## Where a drop circles now (world).
func _orbit(drop: Dictionary) -> Vector3:
	var local: Vector3 = (drop.tilt as Basis) * (Vector3(cos(drop.angle), 0, sin(drop.angle)) * float(drop.radius))
	return global_position + local + Vector3(0, float(drop.height), 0)


func _process(delta: float) -> void:
	_t += delta
	var p := player()
	if p:
		global_position = p.global_position
	if _burst_t >= 0.0:
		_bursting(delta)
		return
	for drop in _drops:
		drop.age += delta
		drop.angle += float(drop.speed) * delta
		var mesh: MeshInstance3D = drop.mesh
		var at := _orbit(drop)
		var k := clampf(float(drop.age) / FLY_IN, 0.0, 1.0)
		if k < 1.0:
			var e := k * k * (3.0 - 2.0 * k)
			var from: Vector3 = drop.from
			at = from.lerp(at, e) + Vector3(0, sin(k * PI) * 1.2, 0)
		mesh.global_position = at
		mesh.rotation += Vector3(4, 6, 3) * delta
		if k >= 1.0:
			_cut(drop, at)
	_light.light_energy = 0.25 * _drops.size()
	# without new blood, the drops fall off one by one
	_idle += delta
	if _idle > IDLE and not _drops.is_empty():
		_fall -= delta
		if _fall <= 0.0:
			_fall = FALL_EVERY
			_drop_off(_drops.pop_back())
	if _drops.is_empty() and _idle > IDLE:
		queue_free()


## A drop passing through enemies hurts them (each one at most every DROP_GAP s).
func _cut(drop: Dictionary, at: Vector3) -> void:
	var hits: Dictionary = drop.hits
	for enemy in living_enemies():
		var to := chest(enemy) - at
		if absf(to.y) > 0.9 or Vector2(to.x, to.z).length() > enemy.radius() + 0.25:
			continue
		var id := enemy.get_instance_id()
		if _t - float(hits.get(id, -10.0)) < DROP_GAP:
			continue
		hits[id] = _t
		hit(enemy, DROP_PART, false, at)
		var spray := spark_burst(8, BLOOD[0], 2.0, 0.07)
		add_child(spray)
		spray.top_level = true
		spray.global_position = at
		free_later(spray)


func _drop_off(drop: Dictionary) -> void:
	var mesh: MeshInstance3D = drop.mesh
	var splash := spark_burst(8, BLOOD[1], 2.0, 0.08)
	add_child(splash)
	splash.top_level = true
	splash.global_position = mesh.global_position
	free_later(splash)
	mesh.queue_free()


## Full: the wave rolls out, the drops pour into the player.
func _burst() -> void:
	_burst_t = 0.0
	for drop in _drops:
		_pour.append((drop.mesh as Node3D).global_position)
	for enemy in enemies_near(global_position, enchant.size):
		hit(enemy, BURST_PART, true, global_position)
	_wave.visible = true
	var fountain := cubes(60, 0.9, 0.14, [Color(BLOOD[0], 1.0), Color(BLOOD[1], 1.0), Color(BLOOD[2], 0.0)], false, 1.15, true)
	fountain.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fountain.emission_ring_axis = Vector3.UP
	fountain.emission_ring_radius = 1.0
	fountain.emission_ring_inner_radius = 0.6
	fountain.emission_ring_height = 0.2
	fountain.direction = Vector3(0, 1, 0)
	fountain.spread = 50.0
	fountain.gravity = Vector3(0, -14.0, 0)
	fountain.initial_velocity_min = 4.0
	fountain.initial_velocity_max = 8.0
	fountain.position = Vector3(0, 0.4, 0)
	add_child(fountain)
	free_later(fountain)
	_light.light_energy = 6.0
	Sfx.play(self, "blood_burst", global_position + Vector3(0, 1, 0), -2.0, 0.05)
	var pl := player()
	if pl and pl.camera_rig.has_method("shake"):
		pl.camera_rig.call("shake", 0.25)


func _bursting(delta: float) -> void:
	_burst_t += delta
	var k := clampf(_burst_t / WAVE, 0.0, 1.0)
	var r := lerpf(0.5, enchant.size, 1.0 - pow(1.0 - k, 2.5))
	_wave.scale = Vector3(r, 0.6, r)
	_wave_mat.albedo_color.a = clampf((1.0 - k) * 2.5, 0.0, 1.0)
	_light.light_energy = 6.0 * (1.0 - k)
	# the drops pour into the player's chest
	var chest_at := global_position + Vector3(0, 1.1, 0)
	var pour := clampf(_burst_t / POUR, 0.0, 1.0)
	for i in _drops.size():
		var mesh: MeshInstance3D = _drops[i].mesh
		if not is_instance_valid(mesh):
			continue
		var e := pour * pour
		mesh.global_position = _pour[i].lerp(chest_at, e)
		mesh.scale = Vector3.ONE * (1.0 - 0.6 * e)
		if pour >= 1.0:
			mesh.queue_free()
	if pour >= 1.0 and not _drops.is_empty():
		if is_instance_valid(combat):
			combat.heal(combat.vitals.max_health * bonus.heal * level_part * _drops.size())
		var soak := spark_burst(30, BLOOD[0], 3.5, 0.09)
		add_child(soak)
		soak.top_level = true
		soak.global_position = chest_at
		free_later(soak)
		_drops.clear()
		_pour.clear()
	if k >= 1.0 and _drops.is_empty():
		queue_free()
