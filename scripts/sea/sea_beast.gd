class_name SeaBeast
extends SeaFoe
## Sharks and sea serpents: they swim around the player's ship and now and then dash at it to bite the hull (a red
## strip on the water shows where), then swim off. A ball falling right by one hurts it too.

enum State { ROAM, STALK, WINDUP, LUNGE, AWAY, DEAD }

const LOSE := 2.2
const LEASH := 170.0
const DEATH_TIME := 1.6

var state := State.ROAM
var _t := 0.0
var _wait := 0.0
var _turn := 1.0
var _dir := Vector3.FORWARD
var _bitten := false
var _time := randf() * 10.0
var _angle := randf() * TAU
var _parts: Array[Node3D] = []
var _path: Array[Vector3] = []
var _tail: Node3D
var _mark: WaterMark


func is_serpent() -> bool:
	return type.model == "serpent"


func _build() -> void:
	bar_height = 2.6 if not is_serpent() else 4.4
	_turn = 1.0 if randf() < 0.5 else -1.0
	_wait = randf_range(1.5, 4.0)
	if is_serpent():
		_parts = SeaModels.serpent(self, type)
		for i in 80:
			_path.append(position)
	else:
		_tail = SeaModels.shark(self, type)


func struck_by(at: Vector3) -> bool:
	var reach := type.size * 0.75
	if at.y > water + type.size * 1.6:
		return false
	for p in body_points():
		var d := Vector2(at.x - p.x, at.z - p.z).length()
		# a ball splashing right beside it counts as well
		if d <= reach + (0.9 if at.y <= water + 0.4 else 0.2):
			return true
	return false


func body_points() -> Array[Vector3]:
	var result: Array[Vector3] = [global_position]
	for part in _parts:
		result.append(part.global_position)
	return result


func _on_hit(at: Vector3) -> void:
	super(at)
	SeaFx.splash(get_parent(), Vector3(at.x, water, at.z), 0.6)
	if state == State.ROAM:
		_set_state(State.STALK)


func _on_death() -> void:
	_drop_mark()
	_set_state(State.DEAD)
	velocity = Vector3.ZERO
	SeaFx.splash(get_parent(), global_position, 1.3)


func _exit_tree() -> void:
	_drop_mark()


func _drop_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


func _set_state(value: State) -> void:
	state = value
	_t = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_time += delta
	if state == State.DEAD:
		rotation.z = lerpf(0.0, PI, clampf(_t / 0.7, 0.0, 1.0))
		position.y = water - 3.0 * pow(clampf(_t / DEATH_TIME, 0.0, 1.0), 2.0)
		for part in _parts:
			part.global_position.y = position.y
		if _t >= DEATH_TIME:
			queue_free()
		return
	var to := to_ship()
	var dist := to.length()
	if state != State.ROAM and (not hunting() or dist > type.notice_range * LOSE or global_position.distance_to(home) > LEASH):
		_drop_mark()
		_calm_down()
		_set_state(State.ROAM)
	var want := Vector3.ZERO
	match state:
		State.ROAM:
			_angle += delta * 0.25 * _turn
			want = home + Vector3(cos(_angle), 0, sin(_angle)) * 14.0 - global_position
			want.y = 0.0
			want = want.limit_length(1.0) * type.speed * 0.4
			if hunting() and dist < type.notice_range:
				_bar.show()
				_set_state(State.STALK)
		State.STALK:
			var ring := type.keep_away
			var around := to.normalized().rotated(Vector3.UP, PI * 0.5 * _turn)
			var k := clampf((dist - ring) / 8.0, -1.0, 1.0)
			want = (around * (1.0 - absf(k)) + to.normalized() * k).normalized() * type.speed
			want += ship.velocity * 0.75  # keeps up with the ship
			want = want.limit_length(type.speed * 1.35)
			_wait -= delta
			if _wait <= 0.0 and dist < type.attack_range:
				_set_state(State.WINDUP)
				var ahead := to + ship.velocity * (type.windup + 0.35)
				_dir = ahead.normalized()
				_mark = WaterMark.strip(get_parent(), Vector3(global_position.x, water, global_position.z), _dir,
					type.charge_length, type.hit_radius, type.windup)
				Sfx.play(self, "splash", global_position, -6.0, 0.1)
		State.WINDUP:
			_turn_to(_dir, 8.0 * delta)
			if _t >= type.windup:
				_bitten = false
				_set_state(State.LUNGE)
		State.LUNGE:
			want = _dir * type.charge_speed
			if not _bitten and ship.hull_at(Vector3(global_position.x, water + 0.3, global_position.z), type.size * 0.6):
				_bitten = true
				ship.take_hit(hit_damage(), global_position + Vector3(0, 0.8, 0))
				SeaFx.splash(get_parent(), global_position, 1.0)
				_dir = -to.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
				_set_state(State.AWAY)
			elif _t > type.charge_length / type.charge_speed:
				_dir = _dir.rotated(Vector3.UP, randf_range(-0.6, 0.6))
				_set_state(State.AWAY)
		State.AWAY:
			want = _dir * type.speed
			if _t > type.recover:
				_wait = type.cooldown * randf_range(0.8, 1.3)
				_turn = -_turn if randf() < 0.4 else _turn
				_set_state(State.STALK)
	_swim(want, delta)
	update_bar()


func _swim(want: Vector3, delta: float) -> void:
	velocity = velocity.lerp(want, 1.0 - exp(-(9.0 if state == State.LUNGE else 3.0) * delta))
	var next := position + velocity * delta
	if deep(next + velocity.normalized() * 1.5, 1.0) or not deep(position, 1.0):
		position = next
	else:
		_turn = -_turn
		velocity = -velocity * 0.4
	if state != State.WINDUP and velocity.length() > 0.3:
		_turn_to(velocity, 5.0 * delta)
	var leap := sin(clampf(_t / 0.5, 0.0, 1.0) * PI) * 0.9 if state == State.LUNGE else 0.0
	position.y = water + sin(_time * 2.0) * 0.08 + leap
	if _tail:
		_tail.rotation.y = sin(_time * (5.0 + velocity.length())) * 0.45
	if is_serpent():
		_trail()


## The serpent's body follows the way its head went, arching out of the water.
func _trail() -> void:
	if _path[0].distance_to(position) > 0.25:
		_path.push_front(position)
		_path.pop_back()
	for i in _parts.size():
		var part := _parts[i]
		var k := mini(_path.size() - 2, 4 + i * 4)
		var at := _path[k]
		at.y = water + sin(_time * 3.0 - i * 0.9) * 0.55 - 0.1 - i * 0.03
		part.global_position = at
		var dir := _path[k - 1] - _path[k + 1]
		if dir.length() > 0.05:
			part.global_rotation = Vector3(cos(_time * 3.0 - i * 0.9) * 0.35, atan2(-dir.x, -dir.z), 0)
