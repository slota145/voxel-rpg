class_name Enemy
extends CharacterBody3D
## An enemy (GDD 7): wanders around its camp, notices the player, comes closer and attacks. Every attack is
## announced by a red area on the ground (Telegraph) before it hits, and leaves the enemy open for a moment.
## Gloops leap onto the player's spot, tuskers charge along a line, boulderkin slam the ground around them;
## goblins stab with a short lunge or throw spears from afar. Animals (hares) never attack: they run away.
## The model is built from boxes in code; a bar with the name, level and health floats above it.
## Enchants may leave states on it (EnemyStatus: burning, charge), shown by a StatusView.

signal died(enemy: Enemy)

const GROUP := &"enemies"
enum State { IDLE, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, RETURN, DEAD, FLEE }

const GRAVITY := 24.0
const STEP_HEIGHT := 1.1
## Gives up the chase this far (m) from its camp, and walks back healing.
const LEASH := 30.0
const STAGGER_TIME := 1.3
const LEAP_TIME := 0.5
const DEATH_TIME := 0.9
## A defeated enemy breaks into blocks this long after falling (s).
const SHATTER_AT := 0.22
const FLASH_TIME := 0.12
## Colours of damage numbers from burning and bleeding.
const BURN_COLOR := Color(1.0, 0.55, 0.2)
const BLEED_COLOR := Color(0.95, 0.18, 0.2)
## Animals run at least this long (s) once scared.
const FLEE_TIME := 2.5
## Render layer of characters (the telegraph decals skip it).
const CHARACTER_LAYER := 2

var type: EnemyType
var level := 1
var config: CombatConfig
var generator: TerrainGenerator
## Inside a dungeon: its floor instead of the terrain (and no sea).
var dungeon: DungeonLayout
var target: Player
var vitals: Vitals
## Camp it belongs to (EnemyCamps cell) and where it lives.
var camp := Vector2i.ZERO
var home := Vector3.ZERO
var state := State.IDLE

var _t := 0.0
var _cooldown := 0.0
var _wander := Vector3.ZERO
var _wander_timer := 0.0
var _telegraph: Telegraph
var _strike_from := Vector3.ZERO
var _strike_to := Vector3.ZERO
var _strike_dir := Vector3.FORWARD
var _strike_hit := false
var _flash := 0.0
## Emission the body shows now (a hit's flash, chill, ice; alpha = energy, 0 = its own glow).
var _look := Color(0, 0, 0, 0)
## Whether it stood frozen in ice last frame (to notice the ice breaking).
var _was_frozen := false
var _knock := Vector3.ZERO
## Reaction to the last hit: strength (0..1, fades), time since it, and the direction it pushed (world, flat).
var _recoil := 0.0
var _recoil_t := 0.0
var _recoil_dir := Vector3.ZERO
var _shape := Vector3.ONE
var _time := 0.0
var _model := Node3D.new()
var _parts: Dictionary = {}  # name -> MeshInstance3D
var _materials: Array[StandardMaterial3D] = []
var _shattered := false
var _bar := Node3D.new()
var _bar_fill := QuadMesh.new()
var _label := Label3D.new()
## States left by enchants (burning, charge).
var status := EnemyStatus.new()
var _status_view: StatusView


func setup(enemy_type: EnemyType, enemy_level: int, combat_config: CombatConfig, gen: TerrainGenerator, at: Vector3) -> void:
	type = enemy_type
	level = enemy_level
	config = combat_config
	generator = gen
	home = at
	vitals = Vitals.new(config.enemy_max_health(type, level))
	position = at
	_wander = at
	collision_layer = 4  # enemies
	# terrain, each other and walls of enchants (Kamienny Krąg); the player is pushed out softly (PlayerCombat)
	collision_mask = 1 | 4 | 16  # (16: stone_circle.gd BARRIER_LAYER)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius()
	capsule.height = maxf(type.size * 1.1, capsule.radius * 2.0)
	shape.shape = capsule
	shape.position = Vector3(0, capsule.height * 0.5, 0)
	add_child(shape)
	add_child(_model)
	_build_model()
	_build_bar()
	add_to_group(GROUP)


## Which model it has (EnemyType.model, or by attack for the first enemies).
func model_name() -> String:
	if not type.model.is_empty():
		return type.model
	match type.attack:
		EnemyType.Attack.CHARGE:
			return "tusker"
		EnemyType.Attack.SLAM:
			return "golem"
	return "gloop"


## Radius of its body (m).
func radius() -> float:
	return type.size * (0.55 if type.attack != EnemyType.Attack.CHARGE else 0.5)


func is_dead() -> bool:
	return state == State.DEAD


## Name with level, as shown above it.
func title() -> String:
	return tr("ENEMY_LABEL") % [tr(type.name_key), level]


## A hit from the player (critical hits show bigger numbers).
func take_hit(amount: float, heavy: bool, from: Vector3, crit := false) -> void:
	if is_dead():
		return
	if type.front_armor > 0.0 and _from_front(from):
		amount *= 1.0 - type.front_armor
		FxBits.sparks(get_parent(), global_position + Vector3(0, type.size * 0.6, 0) - global_basis.z * radius(),
			Color(0.85, 0.85, 0.8), 8, 0.8)
		Sfx.play(self, "block", global_position + Vector3(0, 0.6, 0), -6.0, 0.1)
		FloatingText.spawn(get_parent(), global_position + Vector3(0, type.size + 1.5, 0), tr("ENEMY_ARMOR"),
			Color(0.75, 0.78, 0.85), 0.8)
	var taken := vitals.damage(amount * status.damage_taken())
	_flash = FLASH_TIME
	var toward := from - global_position
	toward.y = 0.0
	var spot := global_position + Vector3(0, type.size * 0.6 + 0.3, 0)
	if toward.length() > 0.01:
		spot += toward.normalized() * radius() * 0.8
	FxBits.sparks(get_parent(), spot, Color(1.0, 0.75, 0.25) if crit else FxBits.SPARK_COLOR, 14 if heavy or crit else 9,
		1.3 if heavy else 1.0)
	FloatingText.spawn(get_parent(), global_position + Vector3(0, type.size + 1.0, 0), str(int(taken)) + ("!" if crit else ""),
		Color(1.0, 0.75, 0.2) if crit else (Color(1.0, 0.95, 0.6) if heavy else Color.WHITE), 1.4 if crit else (1.15 if heavy else 1.0))
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * ((7.0 if heavy else 2.5) / (1.0 if not type.steady else 3.0))
		_recoil_dir = away.normalized()
	# the body squashes, springs back and leans away from the blow (steady ones less)
	_recoil = (1.0 if heavy else 0.6) + (0.25 if crit else 0.0)
	if type.steady:
		_recoil *= 0.5
	_recoil_t = 0.0
	if vitals.is_dead():
		_die()
		return
	if type.flees:
		_set_state(State.FLEE)
		return
	if heavy and not type.steady and (state == State.WINDUP or state == State.RECOVER):
		stagger()
	elif state == State.IDLE or state == State.RETURN:
		_set_state(State.CHASE)


## True when a blow from a point lands on its front (where a shell stops most of it).
func _from_front(from: Vector3) -> bool:
	var to := from - global_position
	to.y = 0.0
	return to.length() > 0.01 and (-global_basis.z).dot(to.normalized()) > 0.4


## A burn stack doing `damage` over `time` (EnemyStatus.BURN_TIME; shorter with Pożoga – the flames flare up).
func add_burn(damage: float, time := EnemyStatus.BURN_TIME) -> void:
	if is_dead():
		return
	status.add_burn(damage, time)
	_show_status()
	if time < EnemyStatus.BURN_TIME:
		_status_view.flare()


## Stacks of electric charge.
func add_shock(stacks: int) -> void:
	if is_dead():
		return
	status.add_shock(stacks)
	_show_status()


## A bleed stack doing `damage` over EnemyStatus.BLEED_TIME.
func add_bleed(damage: float) -> void:
	if is_dead():
		return
	status.add_bleed(damage)
	_show_status()


## Stacks of chill; enough of them freeze it in ice (steady ones are only slowed hard). Returns true if it froze.
func add_chill(stacks: int) -> bool:
	if is_dead():
		return false
	var froze := status.add_chill(stacks, not type.steady)
	_show_status()
	if froze:
		Sfx.play(self, "freeze", global_position + Vector3(0, 0.8, 0), -4.0, 0.1)
		if status.solid:
			_clear_telegraph()
			_knock = Vector3.ZERO
			if not type.flees:
				_set_state(State.STAGGER)  # the attack it was making breaks off; it stands in the ice
	return froze


## Stacks of vines (Natura); enough of them root it to the ground (steady ones only walk slowly). Returns true
## if it got rooted.
func add_entangle(stacks: int) -> bool:
	if is_dead():
		return false
	var rooted := status.add_entangle(stacks, not type.steady)
	_show_status()
	if rooted:
		Sfx.play(self, "roots", global_position + Vector3(0, 0.4, 0), -4.0, 0.1)
		if status.held:
			_knock = Vector3.ZERO
			if is_instance_valid(target):
				target.combat.enemy_rooted(self)
	return rooted


## Stacks of cracks in its armour (Stal): it takes more damage.
func add_crack(stacks: int) -> void:
	if is_dead():
		return
	status.add_crack(stacks)
	_show_status()


## Stacks of daze (Ziemia); enough of them stun it (steady ones only stagger). Returns true if it got stunned
## (or staggered).
func add_daze(stacks: int) -> bool:
	if is_dead():
		return false
	var stunned := status.add_daze(stacks, not type.steady)
	_show_status()
	if stunned:
		Sfx.play(self, "stun", global_position + Vector3(0, type.size + 0.5, 0), -4.0, 0.1)
		if not type.flees:
			stagger()  # the attack breaks off; a stun keeps it staggering (see STAGGER)
		if status.is_stunned() and is_instance_valid(target):
			target.combat.enemy_stunned(self)
	return stunned


## Stacks of glare (Światłość): its attacks may miss; enough of them blind it (not steady ones). Returns true if
## it got blinded.
func add_glare(stacks: int) -> bool:
	if is_dead():
		return false
	var blind := status.add_glare(stacks, not type.steady)
	_show_status()
	if blind:
		Sfx.play(self, "blind", global_position + Vector3(0, type.size + 0.5, 0), -5.0, 0.1)
		if state == State.WINDUP:
			_clear_telegraph()
			_set_state(State.CHASE)
		if is_instance_valid(target):
			target.combat.enemy_blinded(self)
	return blind


## Held in place (frozen solid or rooted): pushes and knockback don't move it.
func is_held() -> bool:
	return (status.is_frozen() and status.solid) or (status.is_rooted() and status.held)


## Pushed by a force (m/s, fading; steady ones move less).
func push(velocity: Vector3) -> void:
	if not is_dead() and not is_held():
		_knock += velocity / (3.0 if type.steady else 1.0)


## Damage over time (burning): a small number, no knockback.
func take_damage_over_time(amount: float, color: Color) -> void:
	if is_dead() or amount <= 0.0:
		return
	var taken := vitals.damage(amount)
	if taken >= 1.0:
		FloatingText.spawn(get_parent(), global_position + Vector3(randf_range(-0.3, 0.3), type.size + 0.8, 0), str(int(taken)),
			color, 0.8)
	if vitals.is_dead():
		_die()
	elif state == State.IDLE or state == State.RETURN:
		_set_state(State.FLEE if type.flees else State.CHASE)


func _show_status() -> void:
	if _status_view == null:
		_status_view = StatusView.new()
		add_child(_status_view)
		_status_view.setup(status, type.size, _model_height())


## How far up its guard is (a shield-bearer's shield: 1 up, 0 down); others have none.
func guard() -> float:
	return 0.0


## Knocked off balance (a parry or a heavy hit): stops its attack and is open to hits.
func stagger() -> void:
	if is_dead():
		return
	_clear_telegraph()
	_set_state(State.STAGGER)


func _set_state(value: State) -> void:
	state = value
	_t = 0.0


func _physics_process(delta: float) -> void:
	# chill slows its own time (moving, attacking, animating); frozen in ice it stops
	var slow := status.time_scale()
	var dt := delta * slow
	_time += dt
	_t += dt
	_cooldown -= dt
	_flash = maxf(0.0, _flash - delta)
	_knock = _knock.move_toward(Vector3.ZERO, 14.0 * delta)
	if slow == 0.0 or status.walk_scale() == 0.0:
		_knock = Vector3.ZERO  # held in the ice or by the roots
	if state != State.DEAD and status.active():
		var hurt := status.tick(delta)
		var solid := status.is_frozen() and status.solid
		if _was_frozen and not solid:
			_ice_broke()
		_was_frozen = solid
		take_damage_over_time(hurt.x, BURN_COLOR)
		take_damage_over_time(hurt.y, BLEED_COLOR)
	var want := Vector3.ZERO  # horizontal velocity
	var walk := status.walk_scale()
	var speed := type.speed * slow * walk
	var player_ok := target != null and not target.frozen and not target.combat.is_dead()
	var to_player := (target.global_position - global_position) if target else Vector3.ZERO
	to_player.y = 0.0
	var player_dist := to_player.length()
	var home_dist := Vector2(global_position.x - home.x, global_position.z - home.z).length()
	if type.flees and state != State.DEAD:
		want = _animal(dt, player_ok, to_player, player_dist) * slow * walk
		_move(want + _knock, delta)
		_animate(dt, want.length())
		_update_bar()
		return
	match state:
		State.IDLE:
			_wander_timer -= delta
			if _wander_timer <= 0.0:
				_wander_timer = randf_range(2.0, 5.0)
				var a := randf() * TAU
				_wander = home + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 5.0)
			var to_wander := _wander - global_position
			to_wander.y = 0.0
			if to_wander.length() > 0.5:
				want = to_wander.normalized() * speed * 0.45
			if player_ok and player_dist < type.notice_range:
				_set_state(State.CHASE)
		State.CHASE:
			if status.is_blinded():  # stumbles about, can't find the player
				var id := float(get_instance_id() % 13)
				want = Vector3(cos(_time * 1.3 + id), 0, sin(_time * 0.9 + id * 2.0)).normalized() * speed * 0.4
				_face(want, dt)
			elif not player_ok:
				_set_state(State.RETURN)
			elif home_dist > LEASH:
				_set_state(State.RETURN)
			elif player_dist <= type.attack_range and _cooldown <= 0.0:
				_start_windup(to_player)
			elif type.keep_away > 0.0 and player_dist < type.keep_away:
				want = -to_player.normalized() * speed * 0.7  # backs off to throw from afar
			elif player_dist > (type.attack_range - 1.0 if type.keep_away > 0.0 else radius() + 1.2):
				want = to_player.normalized() * speed
			_face(to_player, dt)
		State.WINDUP:
			if type.attack == EnemyType.Attack.LEAP:
				_face(_strike_to - global_position, dt)
			_telegraph.set_progress(_t / type.windup)
			if _t >= type.windup:
				_start_strike()
		State.STRIKE:
			want = _strike(dt) * slow
		State.RECOVER:
			if _t >= type.recover:
				_cooldown = type.cooldown
				_set_state(State.CHASE)
		State.STAGGER:
			if _t >= STAGGER_TIME and not status.is_stunned():
				_cooldown = type.cooldown * 0.5
				_set_state(State.CHASE)
		State.RETURN:
			var back := home - global_position
			back.y = 0.0
			if back.length() < 1.5:
				vitals.heal_full()
				_set_state(State.IDLE)
			else:
				want = back.normalized() * speed * 1.3
				_face(back, dt)
		State.DEAD:
			_animate_death()
			if not _shattered and _t >= SHATTER_AT:
				_shatter()
			if _t >= DEATH_TIME:
				queue_free()
			return
	if state != State.STRIKE or type.attack != EnemyType.Attack.LEAP:
		_move(want + _knock, delta)
	_animate(dt, want.length())
	_update_bar()


func _start_windup(to_player: Vector3) -> void:
	_set_state(State.WINDUP)
	_strike_hit = false
	_strike_from = global_position
	Sfx.play(self, "enemy_attack", global_position + Vector3(0, 0.8, 0), -8.0, 0.15)
	_telegraph = Telegraph.new()
	get_parent().add_child(_telegraph)
	match type.attack:
		EnemyType.Attack.LEAP:
			var reach := minf(to_player.length(), type.attack_range + 0.5)
			_strike_to = global_position + to_player.normalized() * reach
			_strike_to.y = _ground(_strike_to)
			_telegraph.setup_circle(type.hit_radius)
			_telegraph.global_position = _strike_to
		EnemyType.Attack.CHARGE:
			_strike_dir = to_player.normalized()
			_telegraph.setup_line(type.charge_length + radius(), type.hit_radius)
			_telegraph.global_position = global_position
			_telegraph.rotation.y = atan2(-_strike_dir.x, -_strike_dir.z)
			rotation.y = _telegraph.rotation.y
		EnemyType.Attack.SLAM:
			_telegraph.setup_circle(type.hit_radius)
			_telegraph.global_position = global_position
		EnemyType.Attack.THROW:
			_strike_dir = to_player.normalized()
			_telegraph.setup_line(throw_length(), type.hit_radius)
			_telegraph.global_position = global_position
			_telegraph.rotation.y = atan2(-_strike_dir.x, -_strike_dir.z)
			rotation.y = _telegraph.rotation.y
	_telegraph.set_progress(0.0)


func _start_strike() -> void:
	_set_state(State.STRIKE)
	_strike_from = global_position
	if type.attack == EnemyType.Attack.SLAM:
		_hit_player_within(global_position, type.hit_radius)
		_finish_strike()
	elif type.attack == EnemyType.Attack.THROW:
		var amount := config.enemy_hit(type, level, target.combat.level) if target else 0.0
		Sfx.play(self, "throw", global_position + Vector3(0, 1.0, 0), -4.0)
		if randf() < status.miss_chance():  # dazzled: the spear flies wide
			_strike_dir = _strike_dir.rotated(Vector3.UP, randf_range(0.45, 0.8) * (1.0 if randf() < 0.5 else -1.0))
			if is_instance_valid(target):
				target.combat.enemy_missed(self)
		Projectile.spawn(get_parent(), global_position + Vector3(0, type.size * 0.9, 0), _strike_dir, throw_length(),
			type.projectile_speed, type.hit_radius, amount, level, target, self)
		_finish_strike()


## How far a thrown spear flies (m).
func throw_length() -> float:
	return type.attack_range + 3.0


## Animals: hop around, run away zigzagging from the player (or after a hit), settle down far away.
func _animal(delta: float, player_ok: bool, to_player: Vector3, player_dist: float) -> Vector3:
	if state == State.FLEE:
		if _t > FLEE_TIME and (not player_ok or player_dist > type.notice_range * 1.8):
			home = global_position
			_wander = home
			_set_state(State.IDLE)
			return Vector3.ZERO
		var away := -to_player.normalized() if player_dist > 0.1 else -global_basis.z
		var zig := away.rotated(Vector3.UP, sin(_time * 4.0 + float(get_instance_id() % 7)) * 0.75)
		_face(zig, delta)
		return zig * type.speed
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(2.0, 6.0)
		var a := randf() * TAU
		_wander = home + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 4.0)
	var want := Vector3.ZERO
	var to_wander := _wander - global_position
	to_wander.y = 0.0
	if to_wander.length() > 0.4:
		want = to_wander.normalized() * type.speed * 0.25
		_face(to_wander, delta)
	if player_ok and player_dist < type.notice_range:
		_set_state(State.FLEE)
	return want


## One frame of the attack itself; returns the horizontal velocity.
func _strike(_delta: float) -> Vector3:
	match type.attack:
		EnemyType.Attack.LEAP:
			if status.walk_scale() == 0.0:
				_strike_to = _strike_from  # the roots hold it down: it lands where it stood
			var k := clampf(_t / LEAP_TIME, 0.0, 1.0)
			var p := _strike_from.lerp(_strike_to, k)
			p.y += sin(k * PI) * 2.2
			global_position = p
			if k >= 1.0:
				_hit_player_within(_strike_to, type.hit_radius)
				_finish_strike()
		EnemyType.Attack.CHARGE:
			var run := Vector2(global_position.x - _strike_from.x, global_position.z - _strike_from.z).length()
			if not _strike_hit and target and _distance_to_player() < type.hit_radius + 0.4:
				_strike_hit = true
				_hit_player()
			if run >= type.charge_length or _t > type.charge_length / type.charge_speed + 0.3:
				_finish_strike()
				return Vector3.ZERO
			return _strike_dir * type.charge_speed * status.walk_scale()
	return Vector3.ZERO


func _finish_strike() -> void:
	_clear_telegraph()
	if state == State.STRIKE:  # not when a parry already knocked it off balance
		_set_state(State.RECOVER)


func _hit_player_within(center: Vector3, reach: float) -> void:
	if target == null:
		return
	var d := Vector2(target.global_position.x - center.x, target.global_position.z - center.z).length()
	if d <= reach + 0.35 and absf(target.global_position.y - center.y) < 2.5:
		_hit_player()


func _hit_player() -> void:
	if target.frozen:
		return
	if randf() < status.miss_chance():  # dazzled by light
		FloatingText.spawn(get_parent(), target.global_position + Vector3(0, 2.2, 0), tr("COMBAT_MISS"), Color(1.0, 0.92, 0.6), 0.9)
		target.combat.enemy_missed(self)
		return
	var result := target.combat.receive_hit(config.enemy_hit(type, level, target.combat.level), global_position, level, self)
	if result == "parried":
		stagger()


func _distance_to_player() -> float:
	return Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()


func _clear_telegraph() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = null


func _die() -> void:
	if status.is_frozen() and status.solid:
		_ice_broke()
	_was_frozen = false
	_clear_telegraph()
	_set_state(State.DEAD)
	remove_from_group(GROUP)
	collision_layer = 0
	status.clear()
	_bar.hide()
	died.emit(self)
	if is_instance_valid(target):
		target.combat.enemy_fell(self)


## Its ice crystal breaks (the freeze melts or it dies frozen): Pękający Lód may burst it.
func _ice_broke() -> void:
	if is_instance_valid(target):
		target.combat.ice_broke(self)


func _exit_tree() -> void:
	_clear_telegraph()


## Walks with a velocity: steps up terraces like the player, never into the sea, always on the ground.
func _move(horizontal: Vector3, delta: float) -> void:
	if horizontal.length() > 0.1 and (generator or dungeon):
		var ahead := global_position + horizontal.normalized() * (radius() + 0.2)
		var ground := _ground(ahead)
		if ground < _water_level() - 0.3:
			horizontal = Vector3.ZERO  # stays out of the sea
		else:
			var rise := ground - global_position.y
			if rise > 0.05 and rise <= STEP_HEIGHT and (is_on_floor() or _on_ground()):
				global_position.y += rise + 0.01
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if generator or dungeon:
		var g := _ground(global_position)
		if global_position.y < g:
			global_position.y = g
			velocity.y = maxf(velocity.y, 0.0)


func _on_ground() -> bool:
	return (generator != null or dungeon != null) and global_position.y <= _ground(global_position) + 0.08


func _ground(at: Vector3) -> float:
	if dungeon:
		return dungeon.ground_y(at)
	if generator == null:
		return at.y
	var bs := generator.config.block_size
	return generator.height_at(floori(at.x / bs), floori(at.z / bs)) * bs


func _water_level() -> float:
	if dungeon or generator == null:
		return -INF
	return generator.config.sea_level * generator.config.block_size


func _face(direction: Vector3, delta: float) -> void:
	if direction.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-10.0 * delta))


# --- look ---

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	_materials.append(m)
	return m


func _part(part_name: String, size: Vector3, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var m := MeshInstance3D.new()
	m.name = part_name
	m.mesh = mesh
	m.position = at
	m.layers = CHARACTER_LAYER
	(parent if parent else _model).add_child(m)
	_parts[part_name] = m
	return m


func _build_model() -> void:
	var s := type.size
	var body := _material(type.color)
	var alt := _material(type.alt_color)
	var detail := _material(type.detail_color)
	match model_name():
		"gloop":
			var b := _part("body", Vector3(s, s * 0.85, s), Vector3(0, s * 0.425, 0), body)
			_part("top", Vector3(s * 0.7, s * 0.15, s * 0.7), Vector3(0, s * 0.5, 0), alt, b)
			_part("eye_l", Vector3(s * 0.12, s * 0.2, 0.02), Vector3(-s * 0.2, s * 0.08, -s * 0.5), detail, b)
			_part("eye_r", Vector3(s * 0.12, s * 0.2, 0.02), Vector3(s * 0.2, s * 0.08, -s * 0.5), detail, b)
			_part("mouth", Vector3(s * 0.3, s * 0.06, 0.02), Vector3(0, -s * 0.14, -s * 0.5), detail, b)
		"tusker":
			var b := _part("body", Vector3(s * 0.9, s * 0.75, s * 1.4), Vector3(0, s * 0.72, 0), body)
			_part("mane", Vector3(s * 0.5, s * 0.2, s * 1.1), Vector3(0, s * 0.45, 0.05), alt, b)
			var head := _part("head", Vector3(s * 0.66, s * 0.6, s * 0.55), Vector3(0, s * 0.05, -s * 0.9), body, b)
			_part("snout", Vector3(s * 0.4, s * 0.3, s * 0.2), Vector3(0, -s * 0.12, -s * 0.36), alt, head)
			_part("tusk_l", Vector3(s * 0.08, s * 0.3, s * 0.08), Vector3(-s * 0.24, -s * 0.02, -s * 0.38), detail, head)
			_part("tusk_r", Vector3(s * 0.08, s * 0.3, s * 0.08), Vector3(s * 0.24, -s * 0.02, -s * 0.38), detail, head)
			_part("eye_l", Vector3(s * 0.08, s * 0.08, 0.02), Vector3(-s * 0.2, s * 0.12, -s * 0.28), _material(Color(0.1, 0.08, 0.06)), head)
			_part("eye_r", Vector3(s * 0.08, s * 0.08, 0.02), Vector3(s * 0.2, s * 0.12, -s * 0.28), _material(Color(0.1, 0.08, 0.06)), head)
			_part("ear_l", Vector3(s * 0.12, s * 0.18, s * 0.08), Vector3(-s * 0.26, s * 0.36, -s * 0.1), alt, head)
			_part("ear_r", Vector3(s * 0.12, s * 0.18, s * 0.08), Vector3(s * 0.26, s * 0.36, -s * 0.1), alt, head)
			# hooves float under the body, like the player's feet
			for i in 4:
				var x := (-0.3 if i % 2 == 0 else 0.3) * s
				var z := (-0.45 if i < 2 else 0.45) * s
				_part("foot%d" % i, Vector3(s * 0.22, s * 0.16, s * 0.26), Vector3(x, s * 0.08, z), alt)
		"goblin":
			_build_goblin(body, alt, detail)
		"hare":
			_build_hare(body, alt, detail)
		"kobold", "kobold_chief":
			_build_kobold(body, alt, detail)
		"mimic":
			_build_mimic(body, alt, detail)
		"beetle":
			BugModels.beetle(self, body, alt, detail)
		"larva":
			BugModels.larva(self, body, alt, detail)
		"skeleton":
			UndeadModels.skeleton(self, body, alt, detail)
		"ghoul":
			UndeadModels.ghoul(self, body, alt, _glow(type.detail_color, 1.8))
		"colossus":
			UndeadModels.colossus(self, body, alt, detail)
		"golem":
			var b := _part("body", Vector3(s * 0.95, s * 0.85, s * 0.7), Vector3(0, s * 0.85, 0), body)
			_part("moss", Vector3(s * 0.7, s * 0.14, s * 0.5), Vector3(0, s * 0.48, 0), _material(Color(0.36, 0.58, 0.3)), b)
			var head := _part("head", Vector3(s * 0.42, s * 0.36, s * 0.38), Vector3(0, s * 0.56, -s * 0.06), alt, b)
			var glow := _material(type.detail_color)
			glow.emission_enabled = true
			glow.emission = type.detail_color
			glow.emission_energy_multiplier = 1.4
			glow.set_meta("glow", type.detail_color)
			_part("eye_l", Vector3(s * 0.08, s * 0.06, 0.02), Vector3(-s * 0.1, s * 0.02, -s * 0.2), glow, head)
			_part("eye_r", Vector3(s * 0.08, s * 0.06, 0.02), Vector3(s * 0.1, s * 0.02, -s * 0.2), glow, head)
			_part("fist_l", Vector3(s * 0.42, s * 0.42, s * 0.42), Vector3(-s * 0.75, s * 0.7, -s * 0.1), alt)
			_part("fist_r", Vector3(s * 0.42, s * 0.42, s * 0.42), Vector3(s * 0.75, s * 0.7, -s * 0.1), alt)
			_part("foot_l", Vector3(s * 0.3, s * 0.2, s * 0.38), Vector3(-s * 0.26, s * 0.1, 0), alt)
			_part("foot_r", Vector3(s * 0.3, s * 0.2, s * 0.38), Vector3(s * 0.26, s * 0.1, 0), alt)
	for p: MeshInstance3D in _parts.values():
		p.set_meta("base", p.position)


## A goblin: a small green fighter with a big head and pointed ears, floating hands and feet (like the player),
## a knife or a spear in the hand.
func _build_goblin(skin: Material, cloth: Material, eyes: Material) -> void:
	var s := type.size
	var dark := _material(Color(0.22, 0.16, 0.12))
	var b := _part("body", Vector3(s * 0.5, s * 0.46, s * 0.36), Vector3(0, s * 0.52, 0), cloth)
	_part("belt", Vector3(s * 0.52, s * 0.08, s * 0.38), Vector3(0, -s * 0.14, 0), dark, b)
	var head := _part("head", Vector3(s * 0.56, s * 0.46, s * 0.46), Vector3(0, s * 1.0, 0), skin)
	var ear_l := _part("ear_l", Vector3(s * 0.34, s * 0.1, s * 0.06), Vector3(-s * 0.38, s * 0.06, 0.02), skin, head)
	ear_l.rotation.z = 0.35
	var ear_r := _part("ear_r", Vector3(s * 0.34, s * 0.1, s * 0.06), Vector3(s * 0.38, s * 0.06, 0.02), skin, head)
	ear_r.rotation.z = -0.35
	_part("eye_l", Vector3(s * 0.1, s * 0.08, 0.02), Vector3(-s * 0.13, s * 0.04, -s * 0.235), eyes, head)
	_part("eye_r", Vector3(s * 0.1, s * 0.08, 0.02), Vector3(s * 0.13, s * 0.04, -s * 0.235), eyes, head)
	_part("nose", Vector3(s * 0.1, s * 0.14, s * 0.12), Vector3(0, -s * 0.05, -s * 0.28), skin, head)
	var hand_l := _part("hand_l", Vector3(s * 0.15, s * 0.15, s * 0.15), Vector3(-s * 0.4, s * 0.5, -s * 0.05), skin)
	var hand_r := _part("hand_r", Vector3(s * 0.15, s * 0.15, s * 0.15), Vector3(s * 0.4, s * 0.5, -s * 0.05), skin)
	_part("foot_l", Vector3(s * 0.17, s * 0.12, s * 0.24), Vector3(-s * 0.15, s * 0.06, 0), dark)
	_part("foot_r", Vector3(s * 0.17, s * 0.12, s * 0.24), Vector3(s * 0.15, s * 0.06, 0), dark)
	var metal := _material(Color(0.72, 0.74, 0.78))
	if type.attack == EnemyType.Attack.THROW:
		var spear := _part("spear", Vector3(s * 0.06, s * 1.5, s * 0.06), Vector3(0, s * 0.35, 0), _material(Color(0.5, 0.35, 0.2)), hand_r)
		_part("spear_tip", Vector3(s * 0.12, s * 0.2, s * 0.06), Vector3(0, s * 0.82, 0), metal, spear)
	else:
		_part("knife", Vector3(s * 0.06, s * 0.08, s * 0.4), Vector3(0, 0, -s * 0.24), metal, hand_r)
	if type.attack != EnemyType.Attack.THROW:
		_part("shield", Vector3(s * 0.06, s * 0.32, s * 0.3), Vector3(-s * 0.08, 0, 0), _material(Color(0.45, 0.3, 0.18)), hand_l)


## A glowing material (candle flames, a cigar's tip, a mimic's eyes).
func _glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := _material(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.set_meta("glow", color)
	return m


## A kobold: a small orange-brown lizard-dog with big ears, a snout and a tail, floating hands and feet (like the
## player). Miners wear a helmet with a candle and swing a pickaxe; slingers shoot pebbles from a slingshot.
## The chief (kobold_chief) is bigger, with a red bandana, an eyepatch, a cigar, a leather vest, belts of dynamite
## and spiked wristbands, a lit stick in the hand.
func _build_kobold(skin: Material, leather: Material, eyes: Material) -> void:
	var s := type.size
	var chief := model_name() == "kobold_chief"
	var belly := _material((type.color as Color).lightened(0.3))
	var dark := _material(Color(0.12, 0.09, 0.07))
	var metal := _material(Color(0.5, 0.52, 0.56))
	var wood := _material(Color(0.5, 0.34, 0.2))
	var b := _part("body", Vector3(s * 0.5, s * 0.5, s * 0.38), Vector3(0, s * 0.5, 0), skin)
	_part("belly", Vector3(s * 0.32, s * 0.36, 0.02), Vector3(0, -s * 0.02, -s * 0.195), belly, b)
	_part("strap", Vector3(s * 0.52, s * 0.08, s * 0.4), Vector3(0, -s * 0.16, 0), leather, b)
	var head := _part("head", Vector3(s * 0.5, s * 0.42, s * 0.48), Vector3(0, s * 0.98, 0), skin)
	var snout := _part("snout", Vector3(s * 0.28, s * 0.18, s * 0.26), Vector3(0, -s * 0.09, -s * 0.34), belly, head)
	_part("nose", Vector3(s * 0.1, s * 0.07, 0.03), Vector3(0, s * 0.06, -s * 0.13), dark, snout)
	for k: float in [-1.0, 1.0]:
		var ear := _part("ear_" + ("l" if k < 0 else "r"), Vector3(s * 0.08, s * 0.42, s * 0.28), Vector3(k * s * 0.3, s * 0.24, s * 0.06), skin, head)
		ear.rotation.z = -k * 0.75
		_part("ear_in_" + ("l" if k < 0 else "r"), Vector3(0.02, s * 0.3, s * 0.16), Vector3(-k * s * 0.04, -s * 0.02, 0), _material(Color(0.95, 0.62, 0.55)), ear)
		_part("eye_" + ("l" if k < 0 else "r"), Vector3(s * 0.1, s * 0.1, 0.02), Vector3(k * s * 0.13, s * 0.03, -s * 0.245), eyes, head)
		_part("pupil_" + ("l" if k < 0 else "r"), Vector3(s * 0.04, s * 0.07, 0.02), Vector3(k * s * 0.13, s * 0.03, -s * 0.255), dark, head)
	var tail := _part("tail", Vector3(s * 0.14, s * 0.14, s * 0.42), Vector3(0, s * 0.3, s * 0.36), skin)
	tail.rotation.x = 0.45
	_part("tail_tip", Vector3(s * 0.1, s * 0.1, s * 0.22), Vector3(0, -s * 0.02, s * 0.28), skin, tail)
	var hand_l := _part("hand_l", Vector3(s * 0.15, s * 0.15, s * 0.15), Vector3(-s * 0.4, s * 0.48, -s * 0.05), skin)
	var hand_r := _part("hand_r", Vector3(s * 0.15, s * 0.15, s * 0.15), Vector3(s * 0.4, s * 0.48, -s * 0.05), skin)
	_part("foot_l", Vector3(s * 0.18, s * 0.12, s * 0.26), Vector3(-s * 0.15, s * 0.06, -s * 0.02), skin)
	_part("foot_r", Vector3(s * 0.18, s * 0.12, s * 0.26), Vector3(s * 0.15, s * 0.06, -s * 0.02), skin)
	if chief:
		var red := _material(type.detail_color)
		_part("bandana", Vector3(s * 0.54, s * 0.14, s * 0.52), Vector3(0, s * 0.17, 0), red, head)
		_part("knot", Vector3(s * 0.12, s * 0.22, s * 0.06), Vector3(s * 0.08, s * 0.1, s * 0.28), red, head)
		_part("patch_band", Vector3(s * 0.52, s * 0.04, s * 0.5), Vector3(0, s * 0.06, 0), dark, head)
		_part("patch", Vector3(s * 0.14, s * 0.13, 0.03), Vector3(-s * 0.13, s * 0.03, -s * 0.262), dark, head)
		var cigar := _part("cigar", Vector3(s * 0.2, s * 0.05, s * 0.05), Vector3(s * 0.18, -s * 0.06, -s * 0.1), _material(Color(0.4, 0.24, 0.12)), snout)
		_part("ember", Vector3(s * 0.04, s * 0.055, s * 0.055), Vector3(s * 0.11, 0, 0), _glow(Color(1.0, 0.45, 0.1), 3.0), cigar)
		_part("vest", Vector3(s * 0.54, s * 0.4, s * 0.42), Vector3(0, s * 0.05, 0.0), leather, b)
		# belts of dynamite across the chest
		var stick := _material(Color(0.8, 0.16, 0.12))
		for i in 5:
			var t := float(i) / 4.0
			_part("dyn%d" % i, Vector3(s * 0.07, s * 0.14, s * 0.06), Vector3(lerpf(-s * 0.2, s * 0.2, t), lerpf(s * 0.16, -s * 0.14, t), -s * 0.22), stick, b)
		for k: float in [-1.0, 1.0]:
			var band := _part("cuff_" + ("l" if k < 0 else "r"), Vector3(s * 0.19, s * 0.08, s * 0.19), Vector3.ZERO, dark, hand_l if k < 0 else hand_r)
			for j in 3:
				_part("spike_%s%d" % ["l" if k < 0 else "r", j], Vector3(s * 0.04, s * 0.04, s * 0.06), Vector3(k * s * 0.1, 0, (j - 1) * s * 0.06), metal, band)
		var held := _part("held", Vector3(s * 0.08, s * 0.24, s * 0.08), Vector3(0, s * 0.14, 0), stick, hand_r)
		_part("fuse", Vector3(s * 0.04, s * 0.06, s * 0.04), Vector3(0, s * 0.14, 0), _glow(Color(1.0, 0.8, 0.3), 3.0), held)
	else:
		_part("helmet", Vector3(s * 0.56, s * 0.14, s * 0.54), Vector3(0, s * 0.24, 0), metal, head)
		_part("brim", Vector3(s * 0.62, s * 0.04, s * 0.6), Vector3(0, s * 0.17, -s * 0.02), metal, head)
		_part("candle", Vector3(s * 0.08, s * 0.16, s * 0.08), Vector3(0, s * 0.39, -s * 0.06), _material(Color(0.96, 0.93, 0.82)), head)
		_part("flame", Vector3(s * 0.06, s * 0.09, s * 0.06), Vector3(0, s * 0.52, -s * 0.06), _glow(Color(1.0, 0.7, 0.25), 3.0), head)
		if type.attack == EnemyType.Attack.THROW:
			var grip := _part("sling", Vector3(s * 0.06, s * 0.28, s * 0.06), Vector3(0, s * 0.12, 0), wood, hand_r)
			for k: float in [-1.0, 1.0]:
				var prong := _part("prong_" + ("l" if k < 0 else "r"), Vector3(s * 0.05, s * 0.2, s * 0.05), Vector3(k * s * 0.07, s * 0.2, 0), wood, grip)
				prong.rotation.z = -k * 0.4
			_part("pouch", Vector3(s * 0.16, s * 0.14, s * 0.1), Vector3(s * 0.2, -s * 0.18, -s * 0.12), leather, b)
		else:
			var handle := _part("pick", Vector3(s * 0.06, s * 0.7, s * 0.06), Vector3(0, s * 0.28, 0), wood, hand_r)
			var pick := _part("pick_head", Vector3(s * 0.08, s * 0.08, s * 0.5), Vector3(0, s * 0.33, -s * 0.05), metal, handle)
			pick.rotation.x = 0.15


## A mimic: a treasure chest whose lid is a jaw with teeth, eyes glowing in the dark inside and a tongue.
func _build_mimic(wood: Material, band: Material, teeth: Material) -> void:
	var s := type.size
	var gold := _material(Color(0.62, 0.48, 0.2))
	var base := _part("body", Vector3(s * 1.0, s * 0.5, s * 0.7), Vector3(0, s * 0.27, 0), wood)
	_part("inside", Vector3(s * 0.9, 0.02, s * 0.6), Vector3(0, s * 0.25, 0), _material(Color(0.25, 0.04, 0.06)), base)
	for k: float in [-1.0, 1.0]:
		_part("band_" + ("l" if k < 0 else "r"), Vector3(s * 0.1, s * 0.52, s * 0.72), Vector3(k * s * 0.32, 0, 0), band, base)
	for i in 6:
		_part("tooth%d" % i, Vector3(s * 0.08, s * 0.12, s * 0.06), Vector3(-s * 0.4 + i * s * 0.16, s * 0.3, -s * 0.3), teeth, base)
	_part("tongue", Vector3(s * 0.3, s * 0.06, s * 0.5), Vector3(0, s * 0.27, -s * 0.15), _material(Color(0.75, 0.2, 0.3)), base)
	# the lid turns around a hinge at the back
	var hinge := _part("hinge", Vector3(s * 0.02, s * 0.02, s * 0.02), Vector3(0, s * 0.52, s * 0.35), band)
	var lid := _part("lid", Vector3(s * 1.04, s * 0.24, s * 0.74), Vector3(0, s * 0.12, -s * 0.37), wood, hinge)
	for k: float in [-1.0, 1.0]:
		_part("lid_band_" + ("l" if k < 0 else "r"), Vector3(s * 0.1, s * 0.26, s * 0.76), Vector3(k * s * 0.32, 0, 0), band, lid)
	for i in 5:
		_part("fang%d" % i, Vector3(s * 0.08, s * 0.13, s * 0.06), Vector3(-s * 0.32 + i * s * 0.16, -s * 0.16, -s * 0.33), teeth, lid)
	_part("lock", Vector3(s * 0.16, s * 0.18, s * 0.06), Vector3(0, -s * 0.04, -s * 0.39), gold, lid)
	var eye := _glow(Color(1.0, 0.85, 0.2), 2.5)
	_part("eye_l", Vector3(s * 0.12, s * 0.07, 0.02), Vector3(-s * 0.2, -s * 0.15, -s * 0.2), eye, lid)
	_part("eye_r", Vector3(s * 0.12, s * 0.07, 0.02), Vector3(s * 0.2, -s * 0.15, -s * 0.2), eye, lid)


## A hare: a small body, a head with long ears and a white tail.
func _build_hare(fur: Material, dark_fur: Material, eyes: Material) -> void:
	var s := type.size
	var white := _material(Color(0.95, 0.94, 0.9))
	var b := _part("body", Vector3(s * 0.55, s * 0.5, s * 0.85), Vector3(0, s * 0.32, 0.05 * s), fur)
	var head := _part("head", Vector3(s * 0.42, s * 0.4, s * 0.42), Vector3(0, s * 0.62, -s * 0.42), fur)
	_part("ear_l", Vector3(s * 0.11, s * 0.5, s * 0.07), Vector3(-s * 0.1, s * 0.42, s * 0.05), dark_fur, head)
	_part("ear_r", Vector3(s * 0.11, s * 0.5, s * 0.07), Vector3(s * 0.1, s * 0.42, s * 0.05), dark_fur, head)
	_part("eye_l", Vector3(0.02, s * 0.08, s * 0.08), Vector3(-s * 0.21, s * 0.05, -s * 0.08), eyes, head)
	_part("eye_r", Vector3(0.02, s * 0.08, s * 0.08), Vector3(s * 0.21, s * 0.05, -s * 0.08), eyes, head)
	_part("nose", Vector3(s * 0.1, s * 0.07, 0.03), Vector3(0, -s * 0.06, -s * 0.21), white, head)
	_part("tail", Vector3(s * 0.2, s * 0.2, s * 0.16), Vector3(0, s * 0.1, s * 0.46), white, b)
	_part("foot_l", Vector3(s * 0.16, s * 0.1, s * 0.34), Vector3(-s * 0.2, s * 0.05, s * 0.2), dark_fur)
	_part("foot_r", Vector3(s * 0.16, s * 0.1, s * 0.34), Vector3(s * 0.2, s * 0.05, s * 0.2), dark_fur)


func _build_bar() -> void:
	_bar.position = Vector3(0, _model_height() + 0.55, 0)
	add_child(_bar)
	var back := QuadMesh.new()
	back.size = Vector2(1.0, 0.11)
	back.material = _bar_material(Color(0.07, 0.09, 0.16, 0.8), 0)
	var back_mesh := MeshInstance3D.new()
	back_mesh.mesh = back
	back_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(back_mesh)
	_bar_fill.size = Vector2(0.96, 0.07)
	_bar_fill.material = _bar_material(Color(0.9, 0.25, 0.2), 1)
	var fill_mesh := MeshInstance3D.new()
	fill_mesh.mesh = _bar_fill
	fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(fill_mesh)
	_label.text = title()
	_label.font_size = 36
	_label.outline_size = 10
	_label.pixel_size = 0.006
	_label.position = Vector3(0, 0.2, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.render_priority = 3
	_label.outline_render_priority = 2
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_bar.add_child(_label)
	_bar.hide()


func _bar_material(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.render_priority = priority
	return m


func _model_height() -> float:
	match model_name():
		"tusker":
			return type.size * 1.2
		"golem":
			return type.size * 1.75
		"goblin":
			return type.size * 1.3
		"hare":
			return type.size * 1.1
		"kobold":
			return type.size * 1.55
		"kobold_chief":
			return type.size * 1.35
		"mimic":
			return type.size * 0.9
		"beetle":
			return type.size * 1.05
		"larva":
			return type.size * 0.6
		"skeleton":
			return type.size * 1.3
		"ghoul":
			return type.size * 1.1
		"colossus":
			return type.size * 1.8
	return type.size * 0.95


## Colour of the name: how dangerous it is for the player's level.
func label_color(player_level: int) -> Color:
	var gap := level - player_level
	if gap >= 5:
		return Color(1.0, 0.3, 0.25)
	if gap >= 2:
		return Color(1.0, 0.65, 0.25)
	if gap <= -config.xp_gray_gap - 1:
		return Color(0.7, 0.7, 0.7)
	if gap <= -2:
		return Color(0.5, 0.9, 0.45)
	return Color(1.0, 0.95, 0.7)


func _update_bar() -> void:
	var engaged := state != State.IDLE and state != State.RETURN
	_bar.visible = engaged or vitals.health < vitals.max_health
	if not _bar.visible:
		return
	var share := vitals.health / vitals.max_health
	_bar_fill.size = Vector2(0.96 * share, 0.07)
	_bar_fill.center_offset = Vector3(-0.48 * (1.0 - share), 0, 0.001)
	if target:
		_label.modulate = label_color(target.combat.level)


## The body's tint from its states: icy blue while chilled (more with more stacks), pale ice when frozen.
func _status_look() -> Color:
	if status.is_frozen():
		return Color(0.55, 0.82, 1.0, 0.6)
	if status.chill > 0:
		return Color(0.3, 0.55, 1.0, 0.1 * status.chill)
	if status.is_blinded():
		return Color(1.0, 0.85, 0.4, 0.5)
	if status.glare > 0:
		return Color(1.0, 0.85, 0.4, 0.07 * status.glare)
	return Color(0, 0, 0, 0)


func _animate(delta: float, speed: float) -> void:
	var s := type.size
	var w := 1.0 - exp(-12.0 * delta)
	var look := Color(1, 1, 1, 0.8) if _flash > 0.0 else _status_look()
	if look != _look:
		_look = look
		for m: StandardMaterial3D in _materials:
			var glow: Color = m.get_meta("glow", Color.BLACK)
			m.emission_enabled = look.a > 0.0 or glow != Color.BLACK
			m.emission = Color(look.r, look.g, look.b) if look.a > 0.0 else glow
			m.emission_energy_multiplier = look.a if look.a > 0.0 else 1.4
	var squash := 1.0
	var lift := 0.0
	var wobble := 0.0
	match model_name():
		"gloop":
			if state == State.WINDUP:
				squash = 1.0 - 0.35 * minf(1.0, _t / type.windup)
			elif state == State.STRIKE:
				squash = 1.2
			elif speed > 0.2:
				var hop := absf(sin(_time * 7.0))
				lift = hop * 0.35 * s
				squash = 0.9 + hop * 0.2
			else:
				squash = 1.0 + sin(_time * 3.0) * 0.04
		"tusker":
			var step := sin(_time * (14.0 if state == State.STRIKE else 9.0)) * minf(1.0, speed / 3.0)
			for i in 4:
				var f: MeshInstance3D = _parts["foot%d" % i]
				var base: Vector3 = f.get_meta("base")
				var sign := 1.0 if (i == 0 or i == 3) else -1.0
				f.position = f.position.lerp(base + Vector3(0, maxf(0.0, step * sign) * 0.15 * s, step * sign * 0.2 * s), w)
			if state == State.WINDUP:
				# scrapes the ground, head down
				var scrape := sin(_t * 18.0)
				var f0: MeshInstance3D = _parts["foot0"]
				f0.position = (f0.get_meta("base") as Vector3) + Vector3(0, absf(scrape) * 0.15 * s, scrape * 0.2 * s)
				_parts["head"].rotation.x = lerp_angle(_parts["head"].rotation.x, -0.3, w)
			else:
				_parts["head"].rotation.x = lerp_angle(_parts["head"].rotation.x, 0.0, w)
		"goblin":
			_animate_goblin(w, speed)
		"kobold", "kobold_chief":
			_animate_goblin(w, speed)
			_parts["tail"].rotation.y = sin(_time * (9.0 if speed > 0.3 else 3.0)) * 0.45
			var perk := 0.25 if state == State.WINDUP else 0.0
			_parts["ear_l"].rotation.z = lerp_angle(_parts["ear_l"].rotation.z, 0.75 - perk + sin(_time * 2.0) * 0.05, w)
			_parts["ear_r"].rotation.z = lerp_angle(_parts["ear_r"].rotation.z, -0.75 + perk - sin(_time * 2.0) * 0.05, w)
		"mimic":
			var open := 0.15
			if state == State.WINDUP:
				open = 0.9 * minf(1.0, _t / type.windup)
			elif state == State.STRIKE:
				open = 0.0
			elif state == State.CHASE or state == State.RECOVER:
				open = 0.25 + absf(sin(_time * 9.0)) * 0.35  # chomping
			_parts["hinge"].rotation.x = lerp_angle(_parts["hinge"].rotation.x, open, w * 1.5)
			if state == State.STRIKE:
				squash = 1.15
			elif speed > 0.2:
				var hop := absf(sin(_time * 8.0))
				lift = hop * 0.3 * s
				squash = 0.92 + hop * 0.12
		"beetle":
			BugModels.animate_beetle(self, w, speed)
		"larva":
			var hop := BugModels.animate_larva(self, w, speed)
			lift = hop.x
			squash = hop.y
		"hare":
			if speed > 0.3:
				var hop := absf(sin(_time * (11.0 if state == State.FLEE else 7.0)))
				lift = hop * 0.3 * s
				squash = 0.92 + hop * 0.12
			var ears := sin(_time * 3.0) * 0.1 + (0.5 if state == State.FLEE else 0.0)
			_parts["ear_l"].rotation.x = lerp_angle(_parts["ear_l"].rotation.x, ears, w)
			_parts["ear_r"].rotation.x = lerp_angle(_parts["ear_r"].rotation.x, ears, w)
		"skeleton":
			_animate_goblin(w, speed)
			UndeadModels.animate_skeleton(self, w, guard())
		"ghoul":
			_animate_goblin(w, speed)
			var gape := 0.1 + (0.5 if state == State.WINDUP or state == State.STRIKE else absf(sin(_time * 5.0)) * 0.15)
			_parts["jaw"].rotation.x = lerp_angle(_parts["jaw"].rotation.x, gape, w)
		"golem", "colossus":
			var raise := 0.0
			if state == State.WINDUP:
				raise = minf(1.0, _t / type.windup)
			elif state == State.RECOVER and _t < 0.3:
				raise = -0.6
			for side: String in ["fist_l", "fist_r"]:
				var f: MeshInstance3D = _parts[side]
				var base: Vector3 = f.get_meta("base")
				var bob := sin(_time * 2.0 + (0.0 if side == "fist_l" else 1.5)) * 0.06 * s
				var up := Vector3(0, raise * 1.1 * s, 0) if raise >= 0.0 else Vector3(0, raise * 0.7 * s, -0.3 * s)
				f.position = f.position.lerp(base + up + Vector3(0, bob, 0), w)
	if state == State.STAGGER:
		wobble = sin(_t * 20.0) * 0.15
	elif state == State.RECOVER and model_name() == "tusker":
		wobble = sin(_t * 10.0) * 0.1  # dizzy after running
	_shape = _shape.lerp(Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash)), w)
	_model.position.y = lerpf(_model.position.y, lift, w)
	# hit reaction: a quickly damped wobble of squash and lean
	_recoil_t += delta
	var wave := _recoil * exp(-_recoil_t * 7.0) * cos(_recoil_t * 26.0)
	var hit_squash := 1.0 - 0.28 * wave
	var lean := Basis.IDENTITY
	var dir := global_basis.inverse() * _recoil_dir
	dir.y = 0.0
	if dir.length() > 0.01 and _recoil > 0.0:
		lean = Basis(Vector3.UP.cross(dir.normalized()), 0.45 * _recoil * exp(-_recoil_t * 6.0) * (1.0 - exp(-_recoil_t * 40.0)))
	var shape := _shape * Vector3(1.0 / sqrt(hit_squash), hit_squash, 1.0 / sqrt(hit_squash))
	_model.basis = lean * Basis(Vector3.BACK, wobble) * Basis.from_scale(shape)


func _animate_goblin(w: float, speed: float) -> void:
	var s := type.size
	var step := sin(_time * 10.0) * minf(1.0, speed / 2.5)
	for side in ["l", "r"]:
		var sign := 1.0 if side == "l" else -1.0
		var foot: MeshInstance3D = _parts["foot_" + side]
		foot.position = foot.position.lerp((foot.get_meta("base") as Vector3) + Vector3(0, maxf(0.0, step * sign) * 0.12 * s, step * sign * 0.2 * s), w)
	var hand_l: MeshInstance3D = _parts["hand_l"]
	var hand_r: MeshInstance3D = _parts["hand_r"]
	var base_r: Vector3 = hand_r.get_meta("base")
	var r := base_r + Vector3(0, absf(step) * 0.04 * s, -step * 0.12 * s)
	var turn := 0.0
	var thrower := type.attack == EnemyType.Attack.THROW
	if state == State.WINDUP:
		var k := minf(1.0, _t / type.windup)
		r = base_r + (Vector3(0, 0.45 * s, 0.3 * s) if thrower else Vector3(0, 0.15 * s, 0.35 * s)) * k
		turn = (-0.9 if thrower else 0.0) * k
	elif state == State.STRIKE or (state == State.RECOVER and _t < 0.25):
		r = base_r + Vector3(-0.15 * s, 0.25 * s if thrower else 0.1 * s, -0.4 * s)
		turn = 0.9 if thrower else 0.0
	hand_r.position = hand_r.position.lerp(r, w * 1.5)
	hand_r.rotation.x = lerp_angle(hand_r.rotation.x, turn, w)
	hand_l.position = hand_l.position.lerp((hand_l.get_meta("base") as Vector3) + Vector3(0, absf(step) * 0.04 * s, step * 0.12 * s), w)
	if _parts.has("spear"):
		_parts["spear"].visible = not (state == State.RECOVER or (state == State.STRIKE))


## Breaks into blocks of the body's colours.
func _shatter() -> void:
	_shattered = true
	var colors: Array[Color] = []
	for m in _materials:
		if m.albedo_color.a > 0.5 and not m.albedo_color in colors:
			colors.append(m.albedo_color)
	FxBits.shatter(get_parent(), global_position, colors, type.size, global_position.y)
	Sfx.play(self, "shatter", global_position + Vector3(0, 0.5, 0), -2.0)
	FxBits.dust(get_parent(), global_position + Vector3(0, 0.1, 0), 6, type.size)
	_model.hide()


func _animate_death() -> void:
	var k := clampf(_t / DEATH_TIME, 0.0, 1.0)
	_model.scale = Vector3.ONE * maxf(0.05, 1.0 - k)
	_model.rotation.z = k * 1.2
	_model.position.y = k * 0.3
