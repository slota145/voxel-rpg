class_name Burrower
extends Enemy
## A worm from under the ground (GDD 5.3). Under the ground only a heap of moving earth shows where it is; it
## can't be hit there. Noticing the player it digs towards them, then a warning circle shows under them
## (burrow_windup) and it bursts up there, biting whoever still stands in it. Up on the surface it fights like
## the others (its attack: a bite all around), and after surface_time it digs in again.
## Its model: a thick pink body of ringed segments with bristles, bent forward to a round mouth full of teeth.

## Under the ground, the warning circle, coming up, up on the surface, going down.
enum Dig { UNDER, AIM, RISE, UP, SINK }

const RISE_TIME := 0.28
const SINK_TIME := 0.55
## The worm digs on to the next spot this close (m) to the player.
const CLOSE := 0.8

var dig := Dig.UNDER
var _dig_t := 0.0
var _spot := Vector3.ZERO
var _mark: Telegraph
var _mound := Node3D.new()
var _mound_parts: Array[MeshInstance3D] = []
var _sink := 0.0
var _dust_t := 0.0
var _segments: Array[MeshInstance3D] = []
var _aim_time := 0.9


func setup(enemy_type: EnemyType, enemy_level: int, combat_config: CombatConfig, gen: TerrainGenerator, at: Vector3) -> void:
	super.setup(enemy_type, enemy_level, combat_config, gen, at)
	_build_mound()
	_hide(true)
	_sink = _height()


## Can it be hit now (up, or on the way up or down)?
func is_up() -> bool:
	return dig == Dig.RISE or dig == Dig.UP or dig == Dig.SINK


## Starts under the ground already aiming at a spot (a boss coming up somewhere).
func burst_at(spot: Vector3, windup: float) -> void:
	_spot = spot
	global_position = Vector3(spot.x, _ground(spot), spot.z)
	_start_aim(windup)


func _height() -> float:
	return _model_height() + 0.3


func _hide(hidden: bool) -> void:
	_model.visible = not hidden
	if hidden:
		remove_from_group(GROUP)
		collision_layer = 0
		_bar.hide()
	else:
		add_to_group(GROUP)
		collision_layer = 4


func _physics_process(delta: float) -> void:
	if is_dead() or dig == Dig.UP:
		super._physics_process(delta)
		if dig == Dig.UP and not is_dead():
			_dig_t += delta
			var calm := state == State.CHASE or state == State.IDLE or state == State.RECOVER
			if state == State.RETURN or (calm and _dig_t > _surface_time() and _wants_to_dig()):
				_start_sink()
		_update_mound(delta)
		return
	var dt := delta * status.time_scale()
	_time += dt
	_dig_t += dt
	match dig:
		Dig.UNDER:
			_dig_under(dt)
		Dig.AIM:
			if _mark:
				_mark.set_progress(_dig_t / _aim_time)
			if _dig_t >= _aim_time:
				_rise()
		Dig.RISE:
			_sink = _height() * (1.0 - clampf(_dig_t / RISE_TIME, 0.0, 1.0))
			if _dig_t >= RISE_TIME:
				_sink = 0.0
				dig = Dig.UP
				_dig_t = 0.0
				_set_state(State.CHASE)
				_cooldown = 0.5
		Dig.SINK:
			_sink = _height() * clampf(_dig_t / SINK_TIME, 0.0, 1.0)
			if _dig_t >= SINK_TIME:
				_hide(true)
				dig = Dig.UNDER
				_dig_t = 0.0
	_animate(dt, 0.0)
	_update_mound(delta)


## Whether to go down after its time up (the boss may decide by itself).
func _wants_to_dig() -> bool:
	return true


## Seconds up on the surface before digging in again.
func _surface_time() -> float:
	return type.surface_time


## Under the ground: digs towards the player (within its leash), or back home.
func _dig_under(dt: float) -> void:
	var player_ok := target != null and not target.frozen and not target.combat.is_dead()
	var goal := home
	var hunting := false
	if player_ok:
		var to := target.global_position - global_position
		to.y = 0.0
		var from_home := Vector2(target.global_position.x - home.x, target.global_position.z - home.z).length()
		if (to.length() < type.notice_range or _dig_t > 0.0 and state == State.CHASE) and from_home < LEASH:
			goal = target.global_position
			hunting = true
			state = State.CHASE
	if not hunting:
		state = State.IDLE
	goal = _goal(goal)
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if hunting and to_goal.length() < CLOSE and _dig_t > 0.6:
		_spot = target.global_position
		_start_aim(type.burrow_windup)
		return
	if to_goal.length() > 0.2:
		var p := global_position + to_goal.normalized() * minf(type.burrow_speed * dt, to_goal.length())
		if _ground(p) >= _water_level():
			global_position = Vector3(p.x, _ground(p), p.z)
			rotation.y = atan2(-to_goal.x, -to_goal.z)


## Where it really digs to (the boss may pick a spot of its own).
func _goal(goal: Vector3) -> Vector3:
	return goal


func _start_aim(windup: float) -> void:
	dig = Dig.AIM
	_dig_t = 0.0
	_aim_time = windup
	_spot.y = _ground(_spot)
	global_position = _spot
	_clear_mark()
	_mark = Telegraph.new()
	get_parent().add_child(_mark)
	_mark.setup_circle(type.burrow_radius)
	_mark.global_position = _spot
	_mark.set_progress(0.0)
	Sfx.play(self, "burrow", _spot, -6.0, 0.1)


func _rise() -> void:
	_clear_mark()
	dig = Dig.RISE
	_dig_t = 0.0
	_hide(false)
	if is_instance_valid(target):
		var to := target.global_position - global_position
		if to.length() > 0.1:
			rotation.y = atan2(-to.x, -to.z)
	FxBits.dust(get_parent(), _spot + Vector3(0, 0.2, 0), 10, type.burrow_radius, Color(0.5, 0.38, 0.26))
	FxBits.crack(get_parent(), _spot, type.burrow_radius * 0.8)
	Sfx.play(self, "worm_burst", _spot + Vector3(0, 0.5, 0), -2.0, 0.1)
	_hit_player_within(_spot, type.burrow_radius)
	if is_instance_valid(target) and type.size > 1.5:
		target.camera_rig.shake(0.4)
	_on_risen()


## Called when it comes up (the boss reacts).
func _on_risen() -> void:
	pass


func _start_sink() -> void:
	_clear_telegraph()
	dig = Dig.SINK
	_dig_t = 0.0
	remove_from_group(GROUP)
	collision_layer = 0
	_bar.hide()
	FxBits.dust(get_parent(), global_position + Vector3(0, 0.2, 0), 6, type.size, Color(0.5, 0.38, 0.26))
	Sfx.play(self, "burrow", global_position, -8.0, 0.1)


func _clear_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


func _die() -> void:
	_clear_mark()
	super._die()


func _exit_tree() -> void:
	_clear_mark()
	super._exit_tree()


# --- look ---

func _model_height() -> float:
	if _is_worm():
		return type.size * (_segment_count() * 0.3 + 0.2)
	return super._model_height()


func _is_worm() -> bool:
	return model_name() == "worm" or model_name() == "great_worm"


func _segment_count() -> int:
	return 8 if model_name() == "great_worm" else 6


func _build_model() -> void:
	if not _is_worm():
		super._build_model()
		return
	var s := type.size
	var skin := _material(type.color)
	var band := _material(type.alt_color)
	var teeth := _material(type.detail_color)
	var bristle := _material((type.color as Color).lightened(0.2))
	var mouth := _material(Color(0.45, 0.06, 0.08))
	var throat := _material(Color(0.12, 0.02, 0.03))
	var n := _segment_count()
	var prev: Node3D = null
	for i in n:
		var w := s * (0.62 - 0.015 * i)
		var h := s * 0.3
		var at := Vector3(0, h * 0.5, 0) if i == 0 else Vector3(0, h, 0)
		var seg := _part("seg%d" % i, Vector3(w, h * 0.94, w), at, skin, prev)
		_part("band%d" % i, Vector3(w * 1.05, h * 0.2, w * 1.05), Vector3(0, -h * 0.4, 0), band, seg)
		for k: float in [-1.0, 1.0]:
			_part("bristle%d_%s" % [i, "l" if k < 0 else "r"], Vector3(s * 0.12, s * 0.04, s * 0.04),
				Vector3(k * w * 0.56, -h * 0.1, 0), bristle, seg)
		_segments.append(seg)
		prev = seg
	# the head: a wider ring with a round mouth on the front, teeth all around it
	var head := _part("head", Vector3(s * 0.72, s * 0.42, s * 0.72), Vector3(0, s * 0.3, 0), skin, prev)
	_part("head_band", Vector3(s * 0.75, s * 0.08, s * 0.75), Vector3(0, -s * 0.16, 0), band, head)
	var face := _part("mouth", Vector3(s * 0.56, s * 0.34, 0.04), Vector3(0, 0, -s * 0.36), mouth, head)
	_part("throat", Vector3(s * 0.3, s * 0.18, 0.02), Vector3(0, 0, -0.025), throat, face)
	for i in 10:
		var a := TAU * i / 10.0
		var r := Vector2(cos(a) * s * 0.21, sin(a) * s * 0.12)
		_part("tooth%d" % i, Vector3(s * 0.06, s * 0.06, s * 0.08), Vector3(r.x, r.y, -0.03), teeth, face)
	for p: MeshInstance3D in _parts.values():
		p.set_meta("base", p.position)


func _animate(delta: float, speed: float) -> void:
	super._animate(delta, speed)
	if not _is_worm():
		return
	var w := 1.0 - exp(-10.0 * delta)
	var n := _segments.size()
	var lean := -0.16  # bends forward towards its mouth
	if state == State.WINDUP:
		lean = 0.14 * minf(1.0, _t / maxf(type.windup, 0.01))  # rears back
	elif state == State.STRIKE or (state == State.RECOVER and _t < 0.3):
		lean = -0.3
	if dig == Dig.RISE:
		lean = 0.05
	for i in n:
		var seg := _segments[i]
		var upper := float(i) / float(n - 1)
		var sway := sin(_time * 2.2 + i * 0.7) * 0.06
		seg.rotation.z = lerp_angle(seg.rotation.z, sway, w)
		seg.rotation.x = lerp_angle(seg.rotation.x, lean * upper * upper * 1.6, w)
	(_parts["head"] as MeshInstance3D).rotation.x = lerp_angle((_parts["head"] as MeshInstance3D).rotation.x, lean * 1.5, w)
	_model.position.y = -_sink


# --- the heap of earth ---

func _build_mound() -> void:
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.42, 0.3, 0.2)
	soil.roughness = 1.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.33, 0.23, 0.15)
	dark.roughness = 1.0
	var s := maxf(0.7, type.size * 0.8)
	for k in 7:
		var a := TAU * k / 7.0
		var mesh := BoxMesh.new()
		var size := s * (0.35 + 0.1 * float(k % 3))
		mesh.size = Vector3(size, size * 0.55, size)
		mesh.material = soil if k % 2 == 0 else dark
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.position = Vector3(cos(a) * s * 0.4, size * 0.2, sin(a) * s * 0.4)
		part.set_meta("base", part.position)
		_mound.add_child(part)
		_mound_parts.append(part)
	add_child(_mound)


func _update_mound(delta: float) -> void:
	_mound.visible = not is_dead()
	var moving := dig == Dig.UNDER and state == State.CHASE
	var shaking := dig == Dig.AIM
	for i in _mound_parts.size():
		var part := _mound_parts[i]
		var base: Vector3 = part.get_meta("base")
		var bob := 0.0
		if moving or shaking:
			bob = absf(sin(_time * (16.0 if shaking else 10.0) + i * 1.3)) * type.size * (0.18 if shaking else 0.1)
		part.position = base + Vector3(0, bob, 0)
	# the heap stands still on the ground while the body turns
	_mound.global_rotation = Vector3.ZERO
	if moving or shaking:
		_dust_t -= delta
		if _dust_t <= 0.0:
			_dust_t = 0.25 if moving else 0.15
			FxBits.dust(get_parent(), global_position + Vector3(0, 0.15, 0), 2, type.size * 0.5, Color(0.5, 0.38, 0.26))
