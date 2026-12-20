extends EnchantFx
## Ogniste Tornado (fire): a whirling tornado of fire rises where the blow landed and wanders over the fight
## for enchant.duration seconds – changing its way chaotically, but always drifting towards enemies. Every
## TICK it hurts and sets on fire the enemies it touches (enchant.size m) and swings them around it.
## Built from rings of flame blocks turning at different speeds (white-hot at the bottom, red at the top),
## a glowing core, flames, embers and smoke, a scorched ring on the ground and a flickering light.

const GROUP := &"fire_tornado"
const MOST := 2
const LAYERS := 9
const TICK := 0.4
const SPEED := 2.6
const TURN_EVERY := 0.55
const ROAM := 7.0

var _layers: Array[Node3D] = []
var _spin := Node3D.new()
var _flames: CPUParticles3D
var _embers: CPUParticles3D
var _smoke: CPUParticles3D
var _light: OmniLight3D
var _scorch_mat := shade(Color(0.12, 0.06, 0.03, 0.55))
var _home := Vector3.ZERO
var _heading := Vector3.FORWARD
var _turn := 0.0
var _tick := 0.0
var _mats: Array[StandardMaterial3D] = []


func begin() -> void:
	# at most MOST tornadoes: the oldest one dies down
	var others := get_tree().get_nodes_in_group(GROUP)
	if others.size() >= MOST:
		(others[0] as Node).set("_t", 999.0)
	add_to_group(GROUP)
	var at := target.global_position if target and not target.is_dead() else origin + forward * 2.5
	at.y = ground_y(at)
	_home = at
	global_position = at
	rotation = Vector3.ZERO
	_heading = forward
	add_child(_spin)
	for i in LAYERS:
		var k := float(i) / (LAYERS - 1)
		var layer := Node3D.new()
		layer.position.y = 0.15 + i * 0.34
		_spin.add_child(layer)
		var color: Color = FIRE[0].lerp(FIRE[1], minf(1.0, k * 2.0)).lerp(FIRE[2], maxf(0.0, k * 2.0 - 1.0))
		var mat := glow(color, 2.4 - k * 0.8, 0.9 - k * 0.35)
		_mats.append(mat)
		var count := 5 + i / 2
		var radius := 0.22 + k * 0.95
		var size := 0.2 + k * 0.16
		for b in count:
			var a := TAU * b / count
			var piece := box(Vector3(size, size * 0.8, size * 1.6), mat, Vector3(cos(a) * radius, randf_range(-0.08, 0.08), sin(a) * radius), layer)
			piece.rotation.y = -a
		_layers.append(layer)
	box(Vector3(0.28, 2.6, 0.28), glow(FIRE[0], 2.2, 0.55), Vector3(0, 1.3, 0), _spin)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.75
	ring.outer_radius = 1.1
	ring.rings = 20
	ring.ring_segments = 4
	add_mesh(ring, _scorch_mat, Vector3(0, 0.03, 0)).scale = Vector3(1, 0.05, 1)
	_flames = flames(40, Vector3(0.5, 0.1, 0.5), 3.0, 0.7, 0.2)
	_flames.position = Vector3(0, 0.2, 0)
	add_child(_flames)
	_embers = cubes(24, 1.3, 0.06, [Color(FIRE[0], 1.0), Color(FIRE[1], 1.0), Color(FIRE[2], 0.0)], true, 2.6)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_embers.emission_ring_axis = Vector3.UP
	_embers.emission_ring_radius = 0.9
	_embers.emission_ring_inner_radius = 0.4
	_embers.emission_ring_height = 2.0
	_embers.direction = Vector3.UP
	_embers.spread = 40.0
	_embers.initial_velocity_min = 1.5
	_embers.initial_velocity_max = 3.5
	_embers.tangential_accel_min = 6.0
	_embers.tangential_accel_max = 10.0
	_embers.position = Vector3(0, 1.2, 0)
	add_child(_embers)
	_smoke = smoke(10, Vector3(0.6, 0.2, 0.6), 1.5, 0.45)
	_smoke.position = Vector3(0, 3.1, 0)
	add_child(_smoke)
	_light = flash(FIRE[1], 3.0, 8.0, Vector3(0, 1.4, 0))
	_spin.scale = Vector3(0.2, 0.2, 0.2)


func _process(delta: float) -> void:
	_t += delta
	var life := maxf(enchant.duration, 1.0)
	var grow := clampf(_t / 0.35, 0.0, 1.0)
	var die := clampf((life - _t) / 0.5, 0.0, 1.0)
	var size := minf(grow, die)
	_spin.scale = Vector3(lerpf(0.2, 1.0, size), lerpf(0.1, 1.0, size), lerpf(0.2, 1.0, size))
	# layers turn at different speeds and sway like a snake
	for i in _layers.size():
		var layer := _layers[i]
		layer.rotation.y += delta * (9.0 - i * 0.55)
		layer.position.x = sin(_t * 3.1 + i * 0.55) * 0.05 * i
		layer.position.z = cos(_t * 2.7 + i * 0.5) * 0.05 * i
	_light.light_energy = (2.5 + randf() * 1.5) * size
	_flames.scale_amount_min = 0.6 * size
	_flames.scale_amount_max = 1.2 * size
	# wandering: a new way now and then, half random, half towards the nearest enemy, never far from home
	_turn -= delta
	if _turn <= 0.0:
		_turn = TURN_EVERY * randf_range(0.7, 1.3)
		var wish := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var prey := _nearest()
		if prey:
			var to := prey.global_position - global_position
			to.y = 0.0
			wish = (wish * 0.55 + to.normalized()).normalized()
		var from_home := global_position - _home
		from_home.y = 0.0
		if from_home.length() > ROAM:
			wish = (wish - from_home.normalized() * 1.5).normalized()
		_heading = wish
	var at := global_position + _heading * SPEED * delta
	at.y = lerpf(global_position.y, ground_y(at), minf(1.0, delta * 8.0))
	global_position = at
	_tick += delta
	if _tick >= TICK and size > 0.5:
		_tick = 0.0
		for enemy in enemies_near(global_position, enchant.size):
			hit(enemy, 1.0, false, global_position)
			var to := enemy.global_position - global_position
			to.y = 0.0
			if to.length() > 0.1:
				enemy.push(to.normalized().cross(Vector3.UP) * 5.0 + to.normalized() * 1.5)
	if _t >= life:
		leave(_embers)
		leave(_smoke)
		leave(_flames)
		queue_free()


func _nearest() -> Enemy:
	var best: Enemy = null
	var best_d := 12.0
	for enemy in living_enemies():
		var d := enemy.global_position.distance_to(global_position)
		if d < best_d:
			best = enemy
			best_d = d
	return best
