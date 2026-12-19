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

## Terrain to walk on (set by World).
var generator: TerrainGenerator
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

@onready var visual: CharacterVisual = %Visual
@onready var camera_rig: CameraRig = %CameraRig


func _ready() -> void:
	combat.name = "Combat"
	add_child(combat)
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
	var target := direction * speed * combat.move_factor() + combat.extra_velocity()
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
	if was_on_floor and velocity.y <= 0.0:
		_step_up(direction)
	move_and_slide()
	combat.push_out_of_enemies()
	if was_on_floor and is_on_floor():
		_smooth_y = clampf(_smooth_y - (global_position.y - y_before), -0.7, 0.7)
	_smooth_y = move_toward(_smooth_y, 0.0, 6.0 * delta)
	visual.position.y = _smooth_y

	if global_position.y < LOWEST_Y:
		respawn()
	if direction.length() > 0.1 and combat.can_turn():
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-direction.x, -direction.z), 12.0 * delta)
	visual.animate(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), velocity.y, swimming)


## Climbs a step of up to one block in the walking direction (only onto solid ground, not into water).
func _step_up(direction: Vector3) -> void:
	if generator == null or direction.length() < 0.1:
		return
	var ahead := global_position + direction.normalized() * 0.45
	var rise := ground_height(ahead) - global_position.y
	if rise > 0.05 and rise <= STEP_HEIGHT:
		global_position.y += rise + 0.01
		_smooth_y -= rise


## Top of the terrain under a world position, in metres.
func ground_height(world_pos: Vector3) -> float:
	var bs := generator.config.block_size
	return generator.height_at(floori(world_pos.x / bs), floori(world_pos.z / bs)) * bs


## Height of the sea surface in metres.
func water_height() -> float:
	if generator == null:
		return -INF
	return generator.config.sea_level * generator.config.block_size - 0.1


## How deep the feet are under the water surface (negative: above it).
func _water_depth() -> float:
	return water_height() - global_position.y


func respawn() -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO
