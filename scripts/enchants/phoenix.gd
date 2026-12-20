extends EnchantFx
## Feniks (fire): a fiery bird bursts out of the player and flies straight ahead (towards the hit enemy) for
## enchant.size m, wings beating, tail plumes swaying, leaving a trail of flames and embers. Every enemy on
## its way (a strip about 4 blocks wide) is hurt and set on fire, and the ground behind it burns for
## enchant.duration seconds (BurningGround). At the end it bursts into flames.

const FLIGHT := 0.85
const HEIGHT := 1.3
const HALF_WIDTH := 1.0
const PATCH_EVERY := 1.15

var _bird := Node3D.new()
var _wings: Array[Node3D] = []
var _tail: Array[Node3D] = []
var _trail: CPUParticles3D
var _embers: CPUParticles3D
var _light: OmniLight3D
var _struck: Array[Enemy] = []
var _laid := 0.0
var _start := Vector3.ZERO
var _dir := Vector3.FORWARD
var _ended := false
var _end_t := 0.0


func begin() -> void:
	_dir = forward
	if target and not target.is_dead():
		var to := target.global_position - origin
		to.y = 0.0
		if to.length() > 0.3:
			_dir = to.normalized()
	_start = origin
	global_position = origin + Vector3(0, HEIGHT, 0)
	rotation = Vector3(0, atan2(-_dir.x, -_dir.z), 0)
	add_child(_bird)
	_build_bird()
	_trail = flames(70, Vector3(0.35, 0.15, 0.4), 0.6, 0.55, 0.2)
	_trail.spread = 60.0
	add_child(_trail)
	_embers = cubes(30, 1.0, 0.06, [Color(FIRE[0], 1.0), Color(FIRE[1], 1.0), Color(FIRE[2], 0.0)], true, 2.6)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(1.0, 0.2, 0.4)
	_embers.direction = Vector3.UP
	_embers.spread = 90.0
	_embers.initial_velocity_min = 0.5
	_embers.initial_velocity_max = 1.6
	_embers.gravity = Vector3(0, -1.2, 0)
	add_child(_embers)
	_light = flash(FIRE[1], 3.0, 7.0, Vector3.ZERO)
	_bird.scale = Vector3.ONE * 0.3


func _build_bird() -> void:
	var hot := glow(FIRE[0], 2.6, 1.0)
	var warm := glow(FIRE[1], 2.3, 0.95)
	var red := glow(FIRE[2], 2.0, 0.85)
	box(Vector3(0.34, 0.32, 0.95), hot, Vector3.ZERO, _bird)
	box(Vector3(0.42, 0.38, 0.5), warm, Vector3(0, -0.02, 0.15), _bird)  # chest
	box(Vector3(0.3, 0.3, 0.32), hot, Vector3(0, 0.14, -0.6), _bird)  # head
	box(Vector3(0.1, 0.08, 0.22), warm, Vector3(0, 0.1, -0.86), _bird)  # beak
	for i in 3:  # crest
		var crest := box(Vector3(0.06, 0.24 - i * 0.04, 0.08), red, Vector3(0, 0.36 - i * 0.03, -0.52 + i * 0.12), _bird)
		crest.rotation.x = 0.5
	for side: float in [-1.0, 1.0]:
		var root := Node3D.new()
		root.position = Vector3(side * 0.17, 0.08, -0.05)
		_bird.add_child(root)
		var parent := root
		var widths := [0.62, 0.58, 0.55]
		var depths := [0.5, 0.42, 0.34]
		var mats: Array[StandardMaterial3D] = [hot, warm, red]
		for s in 3:
			var joint := Node3D.new()
			if s > 0:
				joint.position = Vector3(side * widths[s - 1], 0, 0.04)
			parent.add_child(joint)
			box(Vector3(widths[s], 0.07, depths[s]), mats[s], Vector3(side * widths[s] * 0.5, 0, 0.06 * s), joint)
			# feather tips along the back edge
			box(Vector3(widths[s] * 0.8, 0.05, 0.16), red, Vector3(side * widths[s] * 0.5, -0.02, depths[s] * 0.5 + 0.05), joint)
			_wings.append(joint)
			parent = joint
	for i in 3:
		var plume := Node3D.new()
		plume.position = Vector3(0, 0.02, 0.45)
		plume.rotation.y = (i - 1) * 0.35
		_bird.add_child(plume)
		box(Vector3(0.12, 0.05, 1.0), warm, Vector3(0, 0, 0.5), plume)
		box(Vector3(0.2, 0.06, 0.25), red, Vector3(0, 0, 1.05), plume)
		_tail.append(plume)


func _process(delta: float) -> void:
	_t += delta
	if _ended:
		_end_t += delta
		_light.light_energy = maxf(0.0, 5.0 * (1.0 - _end_t / 0.5))
		if _end_t >= 0.6:
			queue_free()
		return
	var k := clampf(_t / FLIGHT, 0.0, 1.0)
	var travelled := enchant.size * (0.25 * k + 0.75 * (1.0 - pow(1.0 - k, 1.6)))
	var at := _start + _dir * travelled
	at.y = maxf(_start.y, ground_y(at)) + HEIGHT + sin(k * PI) * 0.45
	global_position = at
	_bird.scale = Vector3.ONE * minf(1.5, 0.3 + _t * 9.0)
	# wings beat (outer parts lag and bend more), the tail sways, the body bobs with each beat
	var beat := sin(_t * 26.0)
	for i in _wings.size():
		var side := -1.0 if i < 3 else 1.0
		var seg := i % 3
		_wings[i].rotation.z = side * (beat * (0.55 if seg == 0 else 0.35) + (0.25 if seg == 0 else 0.1))
	for i in _tail.size():
		_tail[i].rotation.x = sin(_t * 14.0 + i) * 0.15 - 0.1
	_bird.position.y = -beat * 0.08
	_light.light_energy = 3.0 + randf() * 1.0
	# enemies on the way burn
	for enemy in living_enemies():
		if enemy in _struck:
			continue
		var to := enemy.global_position - _start
		to.y = 0.0
		var along := to.dot(_dir)
		var side := (to - _dir * along).length()
		if along >= -0.5 and along <= travelled + 0.5 and side <= HALF_WIDTH + enemy.radius() \
				and absf(enemy.global_position.y - global_position.y) < HEIGHT + 2.0:
			_struck.append(enemy)
			hit(enemy, 1.0, false, global_position)
	# the ground behind it catches fire
	while _laid + PATCH_EVERY * 0.5 <= travelled:
		var spot := _start + _dir * (_laid + PATCH_EVERY * 0.5)
		spot.y = ground_y(spot)
		BurningGround.lay(get_parent(), combat, enchant, level_part, spot, _dir)
		_laid += PATCH_EVERY
	if k >= 1.0:
		_burst()


## At the end of its flight the bird bursts into flames and embers.
func _burst() -> void:
	_ended = true
	_bird.visible = false
	var fire := flames(50, Vector3(0.5, 0.4, 0.5), 3.0, 0.6, 0.24)
	fire.one_shot = true
	fire.explosiveness = 0.9
	fire.spread = 80.0
	add_child(fire)
	free_later(fire)
	var sparks := spark_burst(30, FIRE[1], 6.0, 0.08)
	add_child(sparks)
	free_later(sparks)
	leave(_trail)
	leave(_embers)
