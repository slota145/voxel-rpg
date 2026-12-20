extends EnchantFx
## Odbicie (steel, on a block or parry): the blow bounces off the shield as a wave of steel – a bright arc of
## blade-like plates spreading out in a cone ahead (enchant.size m long, HALF_ANGLE wide), with sparks and
## a ring of shimmering air at the shield. Enemies the wave front reaches are struck (knocked back) and
## their armour cracks (EnemyStatus cracks). A blocked spear flies back at whoever threw it (SPEAR_PART of the
## damage more).

const HALF_ANGLE := deg_to_rad(35.0)
const SPEED := 16.0
const PLATES := 9
const LIFE := 0.75
const SPEAR_SPEED := 24.0
const SPEAR_PART := 1.5

var _front: Node3D
var _plates: Array[MeshInstance3D] = []
var _plate_mat := glow(STEEL_GLINT, 1.5, 0.85)
var _shimmer: MeshInstance3D
var _shimmer_mat := glow(STEEL_GLINT, 1.4, 0.0)
var _struck: Array[Enemy] = []
var _light: OmniLight3D
var _spear: Node3D
var _thrower: Enemy
var _spear_done := false


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
	var dir := Vector3(forward.x, 0, forward.z)
	var from: Variant = answer.get("from", null)
	if from is Vector3 and p:
		var toward: Vector3 = (from as Vector3) - p.global_position
		toward.y = 0.0
		if toward.length() > 0.3:
			dir = toward
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	basis = Basis.looking_at(dir, Vector3.UP)
	_front = Node3D.new()
	add_child(_front)
	_front.position = Vector3(0, 0.9, 0)
	for i in PLATES:
		var a := lerpf(-HALF_ANGLE, HALF_ANGLE, float(i) / (PLATES - 1))
		var plate := box(Vector3(0.55, 0.9 + 0.35 * cos(a * 3.0), 0.06), _plate_mat, Vector3.ZERO, _front)
		plate.set_meta("angle", a)
		_plates.append(plate)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.75
	ring.outer_radius = 0.9
	ring.rings = 20
	ring.ring_segments = 6
	_shimmer = add_mesh(ring, _shimmer_mat, Vector3(0, 1.0, -0.7))
	_shimmer.rotation.x = PI / 2
	var sparks := spark_burst(30, STEEL_GLINT, 7.0, 0.08)
	sparks.direction = Vector3(0, 0.3, -1)
	sparks.spread = 50.0
	sparks.position = Vector3(0, 1.0, -0.6)
	add_child(sparks)
	free_later(sparks)
	_light = flash(STEEL_GLINT, 4.0, 6.0, Vector3(0, 1.0, -0.6))
	if answer.get("thrown", false):
		var who: Variant = answer.get("attacker", null)
		if who is Enemy and is_instance_valid(who) and not (who as Enemy).is_dead():
			_thrower = who
			_build_spear()


## The thrown spear, now glinting steel, flying back from the shield.
func _build_spear() -> void:
	_spear = Node3D.new()
	add_child(_spear)
	_spear.top_level = true
	_spear.global_position = global_position + Vector3(0, 1.0, 0)
	var wood := solid(Color(0.5, 0.35, 0.2))
	box(Vector3(0.06, 0.06, 1.4), wood, Vector3.ZERO, _spear)
	box(Vector3(0.12, 0.08, 0.26), glow(STEEL_GLINT, 1.6, 0.95), Vector3(0, 0, -0.8), _spear)
	var trail := cubes(24, 0.3, 0.07, [Color(Color.WHITE, 0.9), Color(STEEL_GLINT, 0.0)], true, 2.0)
	trail.gravity = Vector3.ZERO
	trail.spread = 10.0
	trail.initial_velocity_max = 0.3
	trail.position = Vector3(0, 0, 0.6)
	_spear.add_child(trail)


func _process(delta: float) -> void:
	_t += delta
	var reach := minf(enchant.size, 0.6 + _t * SPEED)
	var travel := (enchant.size - 0.6) / SPEED  # seconds until the front reaches its end
	var fade := clampf(1.0 - (_t - travel) / 0.18, 0.0, 1.0)
	for plate in _plates:
		var a: float = plate.get_meta("angle")
		plate.position = Vector3(-sin(a) * reach, 0, -cos(a) * reach)
		plate.rotation.y = a
		plate.scale = Vector3(0.6 + reach * 0.15, 1.0, 1.0)
	_plate_mat.albedo_color.a = 0.85 * fade
	var k := clampf(_t / 0.3, 0.0, 1.0)
	_shimmer.scale = Vector3.ONE * (0.5 + k * 1.2)
	_shimmer_mat.albedo_color.a = 0.6 * (1.0 - k)
	_light.light_energy = 4.0 * maxf(0.0, 1.0 - _t / 0.4)
	if _t <= travel + 0.05:
		_strike(reach)
	if _spear:
		_fly_spear(delta)
	if _t >= LIFE and (_spear == null or _spear_done):
		queue_free()


## Enemies in the cone the front has reached are struck once.
func _strike(reach: float) -> void:
	var ahead := -basis.z
	for enemy in enemies_near(global_position, reach):
		if enemy in _struck:
			continue
		var to := enemy.global_position - global_position
		to.y = 0.0
		if to.length() > 0.5 and absf(ahead.signed_angle_to(to.normalized(), Vector3.UP)) > HALF_ANGLE + 0.2:
			continue
		_struck.append(enemy)
		hit(enemy, 1.0, true, global_position)


func _fly_spear(delta: float) -> void:
	if _spear_done:
		return
	if not is_instance_valid(_thrower) or _thrower.is_dead() or _t > 2.0:
		_spear_done = true
		_spear.visible = false
		return
	var to := chest(_thrower) - _spear.global_position
	if to.length() < 0.6:
		_spear_done = true
		_spear.visible = false
		hit(_thrower, SPEAR_PART, true, _spear.global_position - to.normalized())
		var burst := spark_burst(18, STEEL_GLINT, 5.0, 0.08)
		get_parent().add_child(burst)
		burst.global_position = chest(_thrower)
		free_later(burst)
		return
	_spear.global_position += to.normalized() * minf(SPEAR_SPEED * delta, to.length())
	_spear.basis = Basis.looking_at(to.normalized(), Vector3.UP)
