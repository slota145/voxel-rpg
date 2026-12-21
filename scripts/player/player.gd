class_name Player
extends CharacterBody3D
## The player's character: walking, running, jumping and swimming, third-person camera (CameraRig),
## fighting (PlayerCombat, a child made in code).
## Steps up one block by itself (the terrain is a height field, see TerrainGenerator), higher ones need a jump.
## Sizes in metres; one block is 0.5 m, the character about 1.75 m (3-4 blocks).

const WALK_SPEED := 3.8
const RUN_SPEED := 7.5
const SWIM_SPEED := 2.6
const GROUND_ACCEL := 40.0
const AIR_ACCEL := 12.0
const GRAVITY := 24.0
## About 1.3 m high: two blocks and a bit.
const JUMP_VELOCITY := 8.0
const SWIM_JUMP_VELOCITY := 6.0
## Highest step climbed without jumping (one block plus a margin).
const STEP_HEIGHT := 0.6
## Grace times: jump just after leaving a ledge, or pressed just before landing.
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
## How deep the feet are when floating (the head stays above water).
const FLOAT_DEPTH := 1.1
## Below this height the character is put back at the start (should never happen).
const LOWEST_Y := -80.0
## The feel of hits: the game freezes for a blink (s) and the camera shakes.
const HIT_STOP_LIGHT := 0.045
const HIT_STOP_HEAVY := 0.09
const HIT_STOP_SCALE := 0.05
## Dust puffs while running (s between puffs) and after a fall faster than this (m/s).
const RUN_DUST_EVERY := 0.28
const LAND_DUST_SPEED := 7.0

## Terrain to walk on (set by World).
var generator: TerrainGenerator
## Inside a dungeon: its floor instead of the terrain, no sea (set by World).
var dungeon: DungeonLayout
var spawn_point := Vector3.ZERO
## Touch controls write here; tests too.
var input := PlayerInput.new()
## No movement until the terrain under the character is ready.
var frozen := true
var swimming := false
## Fight buttons are on the screen (touches also come as mouse clicks, which must not attack).
var touch_mode := false
var combat := PlayerCombat.new()

var _coyote := 0.0
var _jump_buffer := 0.0
var _smooth_y := 0.0  # visual offset that smooths stepping up and down
var _dust_t := 0.0
var _step_t := 0.0  # metres walked since the last step sound
var _last_state := PlayerCombat.State.READY
var _fall_speed := 0.0

@onready var visual: CharacterVisual = %Visual
@onready var camera_rig: CameraRig = %CameraRig


func _ready() -> void:
	combat.name = "Combat"
	add_child(combat)
	combat.struck.connect(_on_struck)
	combat.blow_landed.connect(_on_blow_landed)
	combat.hit_taken.connect(_on_hit_taken)
	for node in visual.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = Enemy.CHARACTER_LAYER  # attack warnings are not drawn on us


func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	var stick := input.move + Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	stick = stick.limit_length(1.0)
	var sprint := input.sprint or Input.is_action_pressed("sprint")
	var direction := Basis(Vector3.UP, camera_rig.yaw) * Vector3(stick.x, 0, stick.y)
	combat.step(delta, direction)
	if (input.jump or Input.is_action_just_pressed("jump")) and combat.can_jump():
		_jump_buffer = JUMP_BUFFER
	input.jump = false

	swimming = _water_depth() > FLOAT_DEPTH - 0.2
	var speed := SWIM_SPEED if swimming else (RUN_SPEED if sprint and combat.move_factor() >= 1.0 else WALK_SPEED)
	var target := direction * speed * combat.move_factor() * combat.speed_factor() + combat.extra_velocity()
	var accel := GROUND_ACCEL if is_on_floor() or swimming else AIR_ACCEL
	if combat.is_rolling():
		accel *= 4.0
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y

	_coyote = COYOTE_TIME if is_on_floor() else maxf(0.0, _coyote - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if swimming:
		# float: pulled towards the surface, slowly
		velocity.y = lerpf(velocity.y, (_water_depth() - FLOAT_DEPTH) * 3.0, 4.0 * delta)
		if _jump_buffer > 0.0 and _water_depth() < FLOAT_DEPTH + 0.3:
			velocity.y = SWIM_JUMP_VELOCITY
			_jump_buffer = 0.0
	else:
		velocity.y -= GRAVITY * delta
		if _jump_buffer > 0.0 and _coyote > 0.0:
			velocity.y = JUMP_VELOCITY
			_jump_buffer = 0.0
			_coyote = 0.0

	var was_on_floor := is_on_floor()
	var y_before := global_position.y
	if not was_on_floor:
		_fall_speed = -velocity.y
	if was_on_floor and velocity.y <= 0.0:
		_step_up(direction)
	move_and_slide()
	combat.push_out_of_enemies()
	if was_on_floor and is_on_floor():
		_smooth_y = clampf(_smooth_y - (global_position.y - y_before), -0.7, 0.7)
	_smooth_y = move_toward(_smooth_y, 0.0, 6.0 * delta)
	visual.position.y = _smooth_y

	_feet_dust(delta, was_on_floor)
	if dungeon and global_position.y < dungeon.origin.y - 10.0:
		global_position = dungeon.world_at(dungeon.start) + Vector3(0, 0.1, 0)
		velocity = Vector3.ZERO
	elif dungeon == null and global_position.y < LOWEST_Y:
		respawn()
	if direction.length() > 0.1 and combat.can_turn():
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-direction.x, -direction.z), 12.0 * delta)
	visual.animate(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), velocity.y, swimming)


## Dust: when rolling starts, landing after a fall, and now and then while running.
func _feet_dust(delta: float, was_on_floor: bool) -> void:
	var feet := global_position + Vector3(0, 0.08, 0)
	if combat.state == PlayerCombat.State.DODGE and _last_state != PlayerCombat.State.DODGE and is_on_floor():
		FxBits.dust(get_parent(), feet, 8, 1.0)
	_last_state = combat.state
	if is_on_floor() and not was_on_floor and _fall_speed > LAND_DUST_SPEED:
		FxBits.dust(get_parent(), feet, 7, 0.9)
		Sfx.play(self, "step", null, 2.0)
	var speed := Vector2(velocity.x, velocity.z).length()
	_dust_t += delta
	_step_t += delta * speed
	if is_on_floor() and not swimming and speed > 0.5 and _step_t > 1.5:
		_step_t = 0.0
		Sfx.play(self, "step", null, -14.0 if speed < RUN_SPEED * 0.85 else -10.0, 0.15)
	if is_on_floor() and not swimming and speed > RUN_SPEED * 0.85 and _dust_t > RUN_DUST_EVERY:
		_dust_t = 0.0
		FxBits.dust(get_parent(), feet - Vector3(velocity.x, 0, velocity.z).normalized() * 0.3, 2, 0.6)


func _on_struck(count: int, heavy: bool, crit: bool) -> void:
	Sfx.play(self, "crit" if crit else ("hit_heavy" if heavy else "hit"), null, 0.0 if heavy or crit else -2.0)
	camera_rig.shake((0.42 if heavy else 0.22) + (0.15 if crit else 0.0) + 0.04 * (count - 1))
	camera_rig.punch(combat.facing_dir(), (0.9 if heavy else 0.45) + (0.2 if crit else 0.0))
	hit_stop(HIT_STOP_HEAVY if heavy or crit else HIT_STOP_LIGHT)
	if heavy:
		FxBits.dust(get_parent(), global_position + combat.facing_dir() * 1.3 + Vector3(0, 0.1, 0), 10, 1.3)


## A slam (hammer, axe or fists from above) hits the ground: cracks, a ring of dust and a thud, hit or not.
func _on_blow_landed(heavy: bool) -> void:
	if not visual.slams(visual.action):
		return
	var at := global_position + combat.facing_dir() * (1.1 if heavy else 0.9)
	at.y = ground_height(at)
	var size := 1.3 if heavy else 0.9
	FxBits.crack(get_parent(), at, size)
	FxBits.ring(get_parent(), at + Vector3(0, 0.1, 0), size)
	camera_rig.shake(0.3 if heavy else 0.15)
	Sfx.play(self, "hit_heavy", at, -6.0 if heavy else -10.0, 0.1)


func _on_hit_taken(amount: float, result: String) -> void:
	if result != "dodged" and result != "none":
		Sfx.play(self, "hurt" if result == "hit" else "block", null, -2.0)
	match result:
		"hit":
			camera_rig.shake(clampf(0.25 + amount / maxf(1.0, combat.vitals.max_health), 0.25, 0.6))
		"blocked", "parried":
			camera_rig.shake(0.18)
			FxBits.sparks(get_parent(), global_position + Vector3(0, 1.0, 0) + combat.facing_dir() * 0.5,
				Color(0.7, 0.85, 1.0), 10)
			if result == "parried":
				hit_stop(HIT_STOP_HEAVY)


## Freezes the game for a blink (the weight of a hit). Uses real time; nothing happens if already frozen.
func hit_stop(seconds: float) -> void:
	if Engine.time_scale < 1.0 or not is_inside_tree():
		return
	Engine.time_scale = HIT_STOP_SCALE
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Climbs a step of up to one block in the walking direction (only onto solid ground, not into water).
func _step_up(direction: Vector3) -> void:
	if (generator == null and dungeon == null) or direction.length() < 0.1:
		return
	var ahead := global_position + direction.normalized() * 0.45
	var rise := ground_height(ahead) - global_position.y
	if rise > 0.05 and rise <= STEP_HEIGHT:
		global_position.y += rise + 0.01
		_smooth_y -= rise


## Top of the terrain under a world position, in metres.
func ground_height(world_pos: Vector3) -> float:
	if dungeon:
		return dungeon.ground_y(world_pos)
	var bs := generator.config.block_size
	return generator.height_at(floori(world_pos.x / bs), floori(world_pos.z / bs)) * bs


## Height of the sea surface in metres.
func water_height() -> float:
	if generator == null or dungeon:
		return -INF
	return generator.config.sea_level * generator.config.block_size - 0.1


## How deep the feet are under the water surface (negative: above it).
func _water_depth() -> float:
	return water_height() - global_position.y


func respawn() -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO
