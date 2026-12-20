extends EnchantFx
## Kryształowa Fala (ice): from the hit enemy a wave of ice crystals grows away from the player, in a cone
## (HALF_ANGLE each side) enchant.size m long – row after row, the crystals taller the further they are.
## Every enemy the wave front reaches (the hit one too) is hurt and chilled. Frost puffs run along the
## front; after a while the crystals crack into shards and sink.

const HALF_ANGLE := deg_to_rad(28.0)
const ROW := 0.45
const SPEED := 11.0
const GROW := 0.12
const STAND := 1.1
const SINK := 0.3

var _rows: Array[Array] = []  # crystals (pivots) of each row
var _row_at: Array[float] = []  # distance of each row from the start
var _dir := Vector3.FORWARD
var _struck: Array[Enemy] = []
var _body_mat := ice(0.75)
var _core_mat := glow(FROST, 1.4, 0.85)
var _front: CPUParticles3D
var _light: OmniLight3D
var _shattered := false
var _life := 2.0


func begin() -> void:
	var start := target.global_position if target and not target.is_dead() else origin + forward * 1.5
	_dir = start - origin
	_dir.y = 0.0
	_dir = _dir.normalized() if _dir.length() > 0.05 else forward
	start -= _dir * 0.3
	start.y = ground_y(start)
	global_position = start
	rotation = Vector3.ZERO
	var length := maxf(enchant.size, 2.0)
	var side := _dir.cross(Vector3.UP).normalized()
	var rows := int(length / ROW)
	for i in rows:
		var d := (i + 1) * ROW
		var width := 2.0 * d * tan(HALF_ANGLE) + 0.5
		var count := maxi(1, int(width / 0.5))
		var crystals: Array[Node3D] = []
		for c in count:
			var across := (float(c) / maxf(1, count - 1) - 0.5) * width if count > 1 else 0.0
			var spot := start + _dir * (d + randf_range(-0.12, 0.12)) + side * (across + randf_range(-0.12, 0.12))
			crystals.append(_crystal(spot, lerpf(0.55, 1.6, d / length) * randf_range(0.75, 1.2)))
		_rows.append(crystals)
		_row_at.append(d)
	_front = cubes(40, 0.6, 0.22, [Color(FROST, 0.0), Color(FROST, 0.6), Color(ICE, 0.0)], false, 1.1)
	_front.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_front.emission_box_extents = Vector3(0.6, 0.2, 0.2)
	_front.direction = Vector3.UP
	_front.spread = 60.0
	_front.initial_velocity_min = 0.6
	_front.initial_velocity_max = 1.6
	_front.gravity = Vector3(0, -0.5, 0)
	add_child(_front)
	_light = flash(ICE_DEEP, 3.0, 6.0, Vector3(0, 1.0, 0))
	_life = length / SPEED + STAND + SINK + 0.7


## A crystal: two or three ice blocks leaning forward and apart, with a white core (pivot on the ground).
func _crystal(at: Vector3, height: float) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = Vector3(at.x, ground_y(at) - 0.08, at.z)
	pivot.basis = Basis(_dir.cross(Vector3.UP).normalized(), -deg_to_rad(randf_range(5.0, 25.0))) \
		* Basis(Vector3.UP, randf() * TAU)
	var w := height * 0.3
	box(Vector3(w, height, w), _body_mat, Vector3(0, height * 0.5, 0), pivot).rotation.y = PI / 4
	box(Vector3(w * 0.35, height * 0.85, w * 0.35), _core_mat, Vector3(0, height * 0.45, 0), pivot)
	for k in randi_range(1, 2):
		var h := height * randf_range(0.45, 0.7)
		var shard := box(Vector3(w * 0.6, h, w * 0.6), _body_mat, Vector3(0, 0, 0), pivot)
		var lean := randf_range(0.35, 0.7) * (1 if k == 0 else -1)
		shard.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, lean)
		shard.position = shard.basis * Vector3(0, h * 0.5, 0)
	pivot.scale = Vector3(1, 0.01, 1)
	return pivot


func _process(delta: float) -> void:
	_t += delta
	var front := _t * SPEED
	for i in _rows.size():
		var k := (front - _row_at[i]) / (SPEED * GROW)
		if k <= 0.0:
			continue
		var up := clampf(k, 0.0, 1.0) * (1.0 + sin(clampf(k, 0.0, 1.0) * PI) * 0.3)
		var sink := clampf((_t - _row_at[i] / SPEED - STAND) / SINK, 0.0, 1.0)
		for pivot: Node3D in _rows[i]:
			pivot.scale = Vector3(1.0 - sink * 0.5, maxf(0.01, up * (1.0 - sink)), 1.0 - sink * 0.5)
	var reach := maxf(enchant.size, 2.0)
	_front.emitting = front < reach
	_front.position = _dir * minf(front, reach) + Vector3(0, 0.25, 0)
	_front.rotation.y = atan2(_dir.x, _dir.z)
	_front.emission_box_extents = Vector3(minf(front, reach) * tan(HALF_ANGLE) + 0.3, 0.2, 0.2)
	_light.position = _dir * minf(front, reach) * 0.6 + Vector3(0, 1.0, 0)
	_light.light_energy = 3.0 * maxf(0.0, 1.0 - _t / (reach / SPEED + 0.6))
	# the front reaches enemies in the cone
	for enemy in enemies_near(global_position, minf(front, reach)):
		if enemy in _struck:
			continue
		var to := enemy.global_position - global_position
		to.y = 0.0
		var along := to.dot(_dir)
		var off := absf(to.dot(_dir.cross(Vector3.UP)))
		if along > -0.2 and off - enemy.radius() <= maxf(along, 0.0) * tan(HALF_ANGLE) + 0.5:
			_struck.append(enemy)
			hit(enemy, 1.0, false, global_position - _dir)
	if not _shattered and _t >= reach / SPEED + STAND:
		_shattered = true
		var shards := cubes(40, 0.6, 0.1, [Color(FROST, 1.0), Color(ICE, 0.9), Color(ICE_DEEP, 0.0)], false, 1.3, true)
		shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		shards.emission_box_extents = Vector3(reach * tan(HALF_ANGLE), 0.4, reach * 0.5)
		shards.position = _dir * reach * 0.5 + Vector3(0, 0.5, 0)
		shards.rotation.y = atan2(_dir.x, _dir.z)
		shards.direction = Vector3.UP
		shards.spread = 50.0
		shards.gravity = Vector3(0, -12.0, 0)
		shards.initial_velocity_min = 1.5
		shards.initial_velocity_max = 4.0
		add_child(shards)
		free_later(shards)
	if _t >= _life:
		queue_free()
