class_name DynamiteChief
extends Enemy
## The Dynamite Chief, boss of the kobold mine (GDD 5.3). From afar he throws lit sticks of dynamite: several
## warning circles on the floor around the player, each blowing up when it fills. Up close he slams the ground.
## Hurt to two thirds he roars and calls kobolds for help (Dungeon spawns them); from then on rocks fall from the
## roof now and then (FallingRock), more often below one third, when he calls for help again.

## The Dungeon brings this many kobolds into the room.
signal summoned(count: int)

const PHASE_TWO := 0.66
const PHASE_THREE := 0.33
const DYNAMITE_RADIUS := 1.7
## Seconds between falling rocks in the second and third phase.
const ROCKS_EVERY := Vector2(3.4, 2.2)

## 1, 2 or 3.
var phase := 1
## The room (world X/Z) rocks fall in.
var arena := Rect2()
var _plan := ""
var _marks: Array[Telegraph] = []
var _spots: Array[Vector3] = []
var _sticks: Array[MeshInstance3D] = []
var _stick_from := Vector3.ZERO
var _rock_t := 2.0


func take_hit(amount: float, heavy: bool, from: Vector3, crit := false) -> void:
	super.take_hit(amount, heavy, from, crit)
	_check_phase()


func take_damage_over_time(amount: float, color: Color) -> void:
	super.take_damage_over_time(amount, color)
	_check_phase()


func _check_phase() -> void:
	if is_dead():
		return
	var share := vitals.health / vitals.max_health
	if phase == 1 and share <= PHASE_TWO:
		phase = 2
		_roar(3)
	elif phase == 2 and share <= PHASE_THREE:
		phase = 3
		_roar(4)


## A roar: the camera shakes and kobolds come running.
func _roar(count: int) -> void:
	Sfx.play(self, "roar", global_position + Vector3(0, 1.5, 0), 0.0, 0.05)
	FloatingText.spawn(get_parent(), global_position + Vector3(0, type.size * 1.6 + 1.0, 0), "!!!", Color(1.0, 0.45, 0.2), 1.6)
	if is_instance_valid(target):
		target.camera_rig.shake(0.55)
	_rock_t = 1.0
	summoned.emit(count)


func _start_windup(to_player: Vector3) -> void:
	if to_player.length() < 3.4:
		_plan = "slam"
		super._start_windup(to_player)
		return
	_plan = "dynamite"
	_set_state(State.WINDUP)
	_strike_hit = false
	_strike_from = global_position
	Sfx.play(self, "fuse", global_position + Vector3(0, 1.2, 0), -4.0, 0.1)
	var aim := target.global_position + Vector3(target.velocity.x, 0, target.velocity.z) * 0.35
	var count := 2 + phase
	_spots.clear()
	_spots.append(aim)
	var tries := 0
	while _spots.size() < count and tries < 40:
		tries += 1
		var a := randf() * TAU
		var p := aim + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 4.2)
		var apart := true
		for q in _spots:
			apart = apart and Vector2(p.x - q.x, p.z - q.z).length() > DYNAMITE_RADIUS * 1.3
		if apart and (arena.size == Vector2.ZERO or arena.has_point(Vector2(p.x, p.z))):
			_spots.append(p)
	_stick_from = global_position + Vector3(0, type.size * 1.1, 0)
	for p in _spots:
		p.y = _ground(p)
		var mark := Telegraph.new()
		get_parent().add_child(mark)
		mark.setup_circle(DYNAMITE_RADIUS)
		mark.global_position = p
		_marks.append(mark)
		_sticks.append(_stick())
	for i in _spots.size():
		_spots[i].y = _marks[i].global_position.y
	_telegraph = _marks[0]
	_telegraph.set_progress(0.0)


## A lit stick of dynamite flying to its circle.
func _stick() -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.14, 0.42, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.16, 0.12)
	mesh.material = m
	var stick := MeshInstance3D.new()
	stick.mesh = mesh
	stick.layers = CHARACTER_LAYER
	var spark := MeshInstance3D.new()
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.1, 0.1, 0.1)
	spark_mesh.material = EnchantFx.glow(Color(1.0, 0.85, 0.3), 4.0)
	spark.mesh = spark_mesh
	spark.position = Vector3(0, 0.26, 0)
	stick.add_child(spark)
	get_parent().add_child(stick)
	stick.global_position = _stick_from
	return stick


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.WINDUP and _plan == "dynamite":
		var k := clampf(_t / type.windup, 0.0, 1.0)
		for i in _marks.size():
			if is_instance_valid(_marks[i]):
				_marks[i].set_progress(k)
			if i < _sticks.size() and is_instance_valid(_sticks[i]):
				# thrown quickly in the first half, then lying on the floor with the fuse burning
				var f := clampf(k * 2.2 - float(i) * 0.15, 0.0, 1.0)
				var p := _stick_from.lerp(_spots[i] + Vector3(0, 0.15, 0), f)
				p.y += sin(f * PI) * 2.5
				_sticks[i].global_position = p
				_sticks[i].rotation = Vector3(f * 9.0, 0, f * 4.0) if f < 1.0 else Vector3(0, 0, PI * 0.5)
	if phase >= 2 and not is_dead() and state != State.IDLE and state != State.RETURN and is_instance_valid(target):
		_rock_t -= delta
		if _rock_t <= 0.0:
			_rock_t = ROCKS_EVERY.x if phase == 2 else ROCKS_EVERY.y
			_drop_rocks()


## Rocks fall: one onto the player's spot, more in the last phase, one somewhere in the room.
func _drop_rocks() -> void:
	var amount := config.enemy_hit(type, level, target.combat.level) * 0.6
	var spots: Array[Vector3] = [target.global_position]
	if phase == 3:
		var a := randf() * TAU
		spots.append(target.global_position + Vector3(cos(a), 0, sin(a)) * 2.6)
	if arena.size != Vector2.ZERO:
		spots.append(Vector3(randf_range(arena.position.x + 2, arena.end.x - 2), 0, randf_range(arena.position.y + 2, arena.end.y - 2)))
	for p in spots:
		p.y = _ground(p)
		if p.y < global_position.y + 3.0:
			FallingRock.spawn(get_parent(), p, amount, level, target, self)


func _start_strike() -> void:
	if _plan != "dynamite":
		super._start_strike()
		return
	_set_state(State.STRIKE)
	var hit := false
	for p in _spots:
		FxBits.dust(get_parent(), p + Vector3(0, 0.2, 0), 10, 1.6, Color(0.5, 0.45, 0.4))
		FxBits.sparks(get_parent(), p + Vector3(0, 0.6, 0), Color(1.0, 0.6, 0.2), 18, 1.8)
		FxBits.crack(get_parent(), p, 1.2)
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.65, 0.3)
		flash.light_energy = 4.0
		flash.omni_range = 5.0
		get_parent().add_child(flash)
		flash.global_position = p + Vector3(0, 1.0, 0)
		flash.create_tween().tween_property(flash, "light_energy", 0.0, 0.35).finished.connect(flash.queue_free)
		if not hit and is_instance_valid(target):
			var d := Vector2(target.global_position.x - p.x, target.global_position.z - p.z).length()
			if d <= DYNAMITE_RADIUS + 0.35 and absf(target.global_position.y - p.y) < 2.5:
				hit = true
				_hit_player()
	Sfx.play(self, "explosion", _spots[0] if not _spots.is_empty() else global_position, 0.0, 0.1)
	if is_instance_valid(target):
		target.camera_rig.shake(0.45)
	_finish_strike()


func _clear_telegraph() -> void:
	super._clear_telegraph()
	for mark in _marks:
		if is_instance_valid(mark):
			mark.queue_free()
	_marks.clear()
	for stick in _sticks:
		if is_instance_valid(stick):
			stick.queue_free()
	_sticks.clear()
