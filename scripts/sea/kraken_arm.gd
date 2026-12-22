class_name KrakenArm
extends SeaFoe
## One arm of the kraken: rises by the ship, sways, and slams down along a warned strip; lying on the water after a
## slam it is an easy target. Cut off, it sinks.

enum State { DOWN, RISING, SWAY, WINDUP, SLAM, LYING, SINKING }

const RISE_TIME := 0.9
const SLAM_TIME := 0.18
const LYING_TIME := 1.3
const SINK_TIME := 0.8
const LENGTH := 11.0
const HALF_WIDTH := 1.5

var state := State.DOWN
var _t := 0.0
var _wait := 1.0
var _time := randf() * 10.0
var _joints: Array[Node3D] = []
var _dir := Vector3.FORWARD
var _mark: WaterMark
var _root := Node3D.new()


func _build() -> void:
	bar_height = 8.0
	add_child(_root)
	_joints = SeaModels.kraken_arm(_root, type)
	_root.position.y = -14.0
	visible = false


func exposed() -> bool:
	return not is_dead() and state != State.DOWN and state != State.RISING and state != State.SINKING


func aim_point() -> Vector3:
	return global_position + (_dir * LENGTH * 0.35 + Vector3(0, 0.3, 0) if state == State.LYING else Vector3(0, 1.6, 0))


func struck_by(at: Vector3) -> bool:
	if not exposed():
		return false
	var flat := Vector3(at.x - global_position.x, 0, at.z - global_position.z)
	if state == State.LYING or state == State.SLAM:
		var along := clampf(flat.dot(_dir), 0.0, LENGTH)
		return at.y < water + 2.0 and flat.distance_to(_dir * along) < 1.4
	return at.y < water + 8.0 and flat.length() < 1.5


func rise_at(at: Vector3, wait: float) -> void:
	position = Vector3(at.x, water, at.z)
	_wait = wait
	_set_state(State.RISING)
	visible = true
	SeaFx.splash(get_parent(), position, 1.8)


## Goes back under.
func dive() -> void:
	if state != State.DOWN and state != State.SINKING:
		_drop_mark()
		_set_state(State.SINKING)


func is_down() -> bool:
	return state == State.DOWN or is_dead()


func _set_state(value: State) -> void:
	state = value
	_t = 0.0


func _drop_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


func _exit_tree() -> void:
	_drop_mark()


func _on_hit(at: Vector3) -> void:
	super(at)
	FxBits.shatter(get_parent(), at, [type.color, type.alt_color], 0.6, water)


func _on_death() -> void:
	_drop_mark()
	_set_state(State.SINKING)
	SeaFx.splash(get_parent(), global_position, 1.8)


func _physics_process(delta: float) -> void:
	_t += delta
	_time += delta
	match state:
		State.DOWN:
			return
		State.RISING:
			_root.position.y = lerpf(-14.0, 0.0, smoothstep(0.0, 1.0, _t / RISE_TIME))
			_face_ship(delta * 6.0)
			_pose(0.0)
			if _t >= RISE_TIME:
				_root.position.y = 0.0
				_set_state(State.SWAY)
		State.SWAY:
			_face_ship(delta * 2.5)
			_pose(0.0)
			_wait -= delta
			if _wait <= 0.0 and hunting() and to_ship().length() < LENGTH + 3.0:
				_aim_slam()
		State.WINDUP:
			_turn_to(_dir, delta * 8.0)
			_pose(-0.45 * smoothstep(0.0, 1.0, _t / type.windup))
			if _t >= type.windup:
				_mark = null
				_set_state(State.SLAM)
		State.SLAM:
			_pose(lerpf(-0.45, 1.0, clampf(_t / SLAM_TIME, 0.0, 1.0)))
			if _t >= SLAM_TIME:
				_land()
				_set_state(State.LYING)
		State.LYING:
			_pose(1.0)
			if _t >= LYING_TIME:
				_wait = type.cooldown * randf_range(0.8, 1.3)
				_set_state(State.SWAY)
		State.SINKING:
			_root.position.y = lerpf(0.0, -14.0, clampf(_t / SINK_TIME, 0.0, 1.0))
			if _t >= SINK_TIME:
				visible = false
				if is_dead():
					queue_free()
				else:
					_set_state(State.DOWN)
	update_bar()


func _face_ship(rate: float) -> void:
	_turn_to(to_ship(), rate)


func _aim_slam() -> void:
	_set_state(State.WINDUP)
	_dir = (to_ship() + ship.velocity * type.windup * 0.7).normalized()
	_mark = WaterMark.strip(get_parent(), global_position, _dir, LENGTH, HALF_WIDTH, type.windup)
	Sfx.play(self, "enemy_attack", global_position, -2.0, 0.15)


## The arm hits the water, and the ship when it lies in the strip.
func _land() -> void:
	SeaFx.splash(get_parent(), global_position + _dir * LENGTH * 0.6, 2.0)
	Sfx.play(self, "splash", global_position, 0.0, 0.1)
	if hunting():
		for i in 12:
			var p := global_position + _dir * LENGTH * (i / 11.0)
			if ship.hull_at(Vector3(p.x, water + 0.5, p.z), HALF_WIDTH * 0.7):
				ship.take_hit(hit_damage(), Vector3(p.x, water + 2.0, p.z))
				return


## Bends the arm: 0 upright and swaying, -1 drawn back, 1 flat on the water ahead (-Z).
func _pose(bend: float) -> void:
	for i in _joints.size():
		var sway := sin(_time * 1.7 - i * 0.55) * 0.13 * (1.0 - absf(bend))
		var curl := -0.09 * (1.0 - absf(bend))
		var fall := 0.0
		if bend > 0.0:
			fall = -bend * ([0.5, 0.55, 0.42, 0.12, 0.0, -0.04, -0.03, 0.0][i])
		else:
			fall = -bend * 0.32
		_joints[i].rotation = Vector3(fall + curl + sway, 0, cos(_time * 1.3 - i * 0.5) * 0.07)
