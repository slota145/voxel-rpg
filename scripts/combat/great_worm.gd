class_name GreatWorm
extends Burrower
## The Great Worm from under the Barn, boss of the farm (GDD 5.3). It comes up under the player (a wide warning
## circle) and, up on the surface, sweeps its tail all around itself (a circle around it). Hurt to half it roars,
## digs off to the barn and bursts up through it (barn_burst: the Farm wrecks the barn and lets out larvae);
## from then on it stays up for shorter and calls more larvae now and then (summoned).

signal barn_burst
## The Farm brings this many larvae out of the ground around it.
signal summoned(count: int)

const PHASE_TWO := 0.5
const LARVAE_EVERY := 11.0

## 1 or 2.
var phase := 1
## Where it bursts up through the barn (the Farm sets it).
var barn_spot := Vector3.INF
var _rampage := false
var _larva_t := LARVAE_EVERY * 0.6


func take_hit(amount: float, heavy: bool, from: Vector3, crit := false) -> void:
	super.take_hit(amount, heavy, from, crit)
	_check_phase()


func take_damage_over_time(amount: float, color: Color) -> void:
	super.take_damage_over_time(amount, color)
	_check_phase()


func _check_phase() -> void:
	if is_dead() or phase != 1 or vitals.health / vitals.max_health > PHASE_TWO:
		return
	phase = 2
	Sfx.play(self, "roar", global_position + Vector3(0, 2.0, 0), -2.0, 0.05)
	FloatingText.spawn(get_parent(), global_position + Vector3(0, _model_height() + 1.0, 0), "!!!", Color(1.0, 0.45, 0.35), 1.6)
	if is_instance_valid(target):
		target.camera_rig.shake(0.5)
	if barn_spot != Vector3.INF:
		_rampage = true
		if dig == Dig.UP:
			_start_sink()


func _wants_to_dig() -> bool:
	return true


func _surface_time() -> float:
	return type.surface_time * (0.7 if phase == 2 else 1.0)


func _dig_under(dt: float) -> void:
	if not _rampage:
		super._dig_under(dt)
		return
	state = State.CHASE
	var to := barn_spot - global_position
	to.y = 0.0
	if to.length() < CLOSE:
		_spot = barn_spot
		_start_aim(1.1)
		return
	var p := global_position + to.normalized() * minf(type.burrow_speed * 1.4 * dt, to.length())
	global_position = Vector3(p.x, _ground(p), p.z)
	rotation.y = atan2(-to.x, -to.z)


func _on_risen() -> void:
	if _rampage:
		_rampage = false
		barn_burst.emit()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if phase == 2 and not is_dead() and state != State.IDLE and state != State.RETURN and is_instance_valid(target):
		_larva_t -= delta
		if _larva_t <= 0.0:
			_larva_t = LARVAE_EVERY
			summoned.emit(2)


## The tail sweeps all around: a ring of dust, the body spins.
func _start_strike() -> void:
	FxBits.ring(get_parent(), global_position + Vector3(0, 0.1, 0), type.hit_radius, Color(0.55, 0.42, 0.3))
	FxBits.dust(get_parent(), global_position + Vector3(0, 0.2, 0), 12, type.hit_radius, Color(0.5, 0.38, 0.26))
	Sfx.play(self, "swish_heavy", global_position + Vector3(0, 1.5, 0), 0.0, 0.05)
	if is_instance_valid(target):
		target.camera_rig.shake(0.3)
	super._start_strike()


func _animate(delta: float, speed: float) -> void:
	super._animate(delta, speed)
	if state == State.RECOVER and _t < 0.5:
		_model.basis = Basis(Vector3.UP, _t / 0.5 * TAU) * _model.basis
