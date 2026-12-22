class_name Kraken
extends SeaFoe
## The rare boss of the deep: a dark whirl on the water until a ship comes near. Then its four arms rise around the
## ship and slam its deck. After a while, or at once when all arms are cut off, the head comes up beside the ship:
## only then can the kraken itself be hurt. Then it dives and the arms are back. Sailing far away makes it give up.

signal woke(kraken: Kraken)
signal calmed(kraken: Kraken)

enum State { ASLEEP, ARMS, RISING, HEAD, DIVING, DEAD }

const ARMS := 4
## Seconds the arms fight before the head shows, and how long it stays (longer when the arms were cut off).
const ARMS_TIME := 17.0
const HEAD_TIME := 6.5
const HEAD_TIME_CUT := 10.0
const RISE_TIME := 1.1
## The arms come up this far (m) from the ship; one farther than ARM_LOST dives and comes up again.
const ARM_DISTANCE := 8.5
const ARM_LOST := 19.0
const HEAD_DISTANCE := 17.0
## Gives up when the ship is this far from its lair.
const LEASH := 130.0
const DEATH_TIME := 3.0
const DOWN_Y := -13.0

var state := State.ASLEEP
var arms: Array[KrakenArm] = []
var _t := 0.0
var _cut := 0
var _head: Node3D
var _whirl: Node3D
var _time := 0.0
var _arm_type: EnemyType = load("res://data/sea/kraken_arm.tres")


func _build() -> void:
	bar_height = 12.0
	bar_width = 5.0
	_head = SeaModels.kraken(self, type)
	_head.position.y = DOWN_Y
	_head.visible = false
	var b := BoxMeshBuilder.new()
	for i in 26:
		var a := i * 0.62
		var r := 1.2 + i * 0.26
		b.box(Vector3(1.5, 0.05, 0.6), Vector3(cos(a) * r, 0.12, sin(a) * r), Color(0.06, 0.12, 0.3).lerp(Color(0.5, 0.75, 0.95), i / 34.0),
			Vector3(0, -a - PI * 0.5, 0))
	_whirl = b.instance()
	add_child(_whirl)


func exposed() -> bool:
	return not is_dead() and state == State.HEAD


func struck_by(at: Vector3) -> bool:
	if not exposed():
		return false
	var flat := Vector2(at.x - global_position.x, at.z - global_position.z).length()
	return flat < type.size * 1.35 and at.y < water + type.size * 3.2


func aim_point() -> Vector3:
	return global_position + Vector3(0, type.size * 1.0, 0)


func awake() -> bool:
	return state != State.ASLEEP and state != State.DEAD


## Its health shows at the top of the screen (PlayerHud), not over its head.
func _on_hit(at: Vector3) -> void:
	super(at)
	FxBits.shatter(get_parent(), at, [type.color, type.alt_color], 1.0, water)


func _build_bar() -> void:
	pass


func _set_state(value: State) -> void:
	state = value
	_t = 0.0


func _on_death() -> void:
	_set_state(State.DEAD)
	for arm in _living_arms():
		arm.dive()
	Sfx.play(self, "kraken", global_position, 2.0)
	SeaFx.splash(get_parent(), global_position, 3.0)


func _exit_tree() -> void:
	for arm in arms:
		if is_instance_valid(arm):
			arm.queue_free()


func _living_arms() -> Array[KrakenArm]:
	var result: Array[KrakenArm] = []
	for arm in arms:
		if is_instance_valid(arm) and not arm.is_dead():
			result.append(arm)
	return result


func _physics_process(delta: float) -> void:
	_t += delta
	_time += delta
	_whirl.rotation.y -= delta * 0.9
	_whirl.visible = state == State.ASLEEP
	if awake() and (not hunting() or ship.global_position.distance_to(home) > LEASH):
		_give_up()
		return
	match state:
		State.ASLEEP:
			if hunting() and to_ship().length() < type.notice_range:
				Sfx.play(self, "kraken", global_position, 2.0)
				woke.emit(self)
				_send_arms()
		State.ARMS:
			_guide_arms()
			if _living_arms().is_empty() or _t > ARMS_TIME:
				for arm in _living_arms():
					arm.dive()
				_surface()
		State.RISING:
			_head.position.y = lerpf(DOWN_Y, 0.0, smoothstep(0.0, 1.0, _t / RISE_TIME))
			_turn_to(to_ship(), delta * 6.0)
			if _t >= RISE_TIME:
				_set_state(State.HEAD)
		State.HEAD:
			_head.position.y = sin(_time * 1.6) * 0.25
			_turn_to(to_ship(), delta * 2.0)
			_follow(delta)
			if _t >= (HEAD_TIME_CUT if _cut >= ARMS else HEAD_TIME):
				_set_state(State.DIVING)
				SeaFx.splash(get_parent(), global_position, 2.5)
		State.DIVING:
			_head.position.y = lerpf(0.0, DOWN_Y, clampf(_t / RISE_TIME, 0.0, 1.0))
			if _t >= RISE_TIME:
				_head.visible = false
				_send_arms()
		State.DEAD:
			_head.position.y = DOWN_Y * pow(clampf(_t / DEATH_TIME, 0.0, 1.0), 2.0)
			_head.rotation.z = 0.7 * clampf(_t / DEATH_TIME, 0.0, 1.0)
			if _t >= DEATH_TIME:
				queue_free()
	update_bar()


## The head swims after a sailing ship, more slowly than it can sail.
func _follow(delta: float) -> void:
	var to := to_ship()
	velocity = to.normalized() * type.speed if to.length() > HEAD_DISTANCE + 4.0 else Vector3.ZERO
	var next := position + velocity * delta
	if deep(next, 3.0):
		position = next


## New arms rise around the ship.
func _send_arms() -> void:
	_set_state(State.ARMS)
	_cut = 0
	for arm in arms:
		if is_instance_valid(arm):
			arm.queue_free()
	arms.clear()
	for i in ARMS:
		var arm := KrakenArm.new()
		arm.setup(_arm_type, level, config, generator, ship, position)
		arm.died.connect(func(_foe: SeaFoe) -> void: _cut += 1)
		get_parent().add_child(arm)
		arms.append(arm)
		arm.rise_at(_arm_spot(i), 1.0 + i * 1.1)


## A place beside the ship for an arm: two on each side, a little ahead of where it sails.
func _arm_spot(i: int) -> Vector3:
	var side := 1.0 if i % 2 == 0 else -1.0
	var along := 3.5 if i < 2 else -4.0
	var at := ship.global_position + ship.velocity * 1.0 + ShipDrive.starboard(ship) * side * (ARM_DISTANCE + randf_range(-0.8, 1.2)) \
		+ ShipDrive.bow(ship) * along
	if not deep(at, 1.5):
		at = ship.global_position - ShipDrive.starboard(ship) * side * ARM_DISTANCE + ShipDrive.bow(ship) * along
	return at


func _guide_arms() -> void:
	for i in arms.size():
		var arm := arms[i]
		if not is_instance_valid(arm) or arm.is_dead():
			continue
		if arm.is_down():
			arm.rise_at(_arm_spot(i), randf_range(0.6, 1.6))
		elif arm.state == KrakenArm.State.SWAY and arm.to_ship().length() > ARM_LOST:
			arm.dive()


func _surface() -> void:
	_set_state(State.RISING)
	# beside the ship, on the side with deeper water
	var out := ShipDrive.starboard(ship) * (1.0 if randf() < 0.5 else -1.0)
	var middle := ship.global_position + ship.velocity * 1.5
	var at := middle + out * HEAD_DISTANCE
	if not deep(at, 4.0) and deep(middle - out * HEAD_DISTANCE, 2.0):
		at = middle - out * HEAD_DISTANCE
	position = Vector3(at.x, water, at.z)
	_head.visible = true
	SeaFx.splash(get_parent(), position, 3.0)
	Sfx.play(self, "kraken", position, 0.0)


func _give_up() -> void:
	for arm in _living_arms():
		arm.dive()
	_head.visible = false
	_head.position.y = DOWN_Y
	velocity = Vector3.ZERO
	position = home
	_set_state(State.ASLEEP)
	_calm_down()
	calmed.emit(self)
