class_name BurningGround
extends EnchantFx
## A patch of burning ground left by the phoenix (fire): a scorched spot with low flames and rising embers
## for enchant.duration seconds; enemies standing in it catch fire (a small burn every TICK seconds).

const GROUP := &"burning_ground"
## Most patches at once (phones): new ones are not made past this.
const MAX := 36
const TICK := 0.5
const HALF := 1.0
## Part of the enchant's burning each tick.
const BURN_PART := 0.3

var _tick := 0.0
var _flames: CPUParticles3D
var _embers: CPUParticles3D
var _scorch_mat := shade(Color(0.1, 0.06, 0.04, 0.0))
var _glow_mat := glow(FIRE[1], 1.8, 0.0)


## Lays a patch at a spot (on the ground) facing along `along`; null when there are too many.
static func lay(parent: Node, fighter: PlayerCombat, value: Enchant, strength: float, at: Vector3, along: Vector3) -> Node3D:
	if parent.get_tree().get_node_count_in_group(GROUP) >= MAX:
		return null
	var script: GDScript = load("res://scripts/enchants/burning_ground.gd")
	return EnchantFx.start(script, parent, fighter, value, 0.0, strength, null, at, along)


func begin() -> void:
	add_to_group(GROUP)
	rotation.y = atan2(-forward.x, -forward.z)
	# scorched ground in uneven dark blocks, with glowing embers (voxels) lying on it
	for i in 6:
		var size := Vector3(randf_range(0.5, 0.9), 0.03, randf_range(0.4, 0.7))
		box(size, _scorch_mat, Vector3(randf_range(-0.6, 0.6), 0.03 + i * 0.002, randf_range(-0.35, 0.35)))
	for i in 7:
		var s := randf_range(0.1, 0.2)
		var coal := box(Vector3(s, s * 0.6, s), _glow_mat, Vector3(randf_range(-0.85, 0.85), s * 0.3, randf_range(-0.45, 0.45)))
		coal.rotation.y = randf() * TAU
	_flames = flames(20, Vector3(HALF * 0.85, 0.05, 0.45), 1.3, 0.6, 0.17)
	_flames.position = Vector3(0, 0.1, 0)
	add_child(_flames)
	_embers = cubes(6, 1.2, 0.05, [Color(FIRE[0], 1.0), Color(FIRE[1], 0.9), Color(FIRE[2], 0.0)], true, 2.5)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(HALF, 0.05, 0.5)
	_embers.direction = Vector3.UP
	_embers.spread = 25.0
	_embers.initial_velocity_min = 0.8
	_embers.initial_velocity_max = 1.8
	_embers.gravity = Vector3(0, 0.5, 0)
	_embers.position = Vector3(0, 0.2, 0)
	add_child(_embers)


func _process(delta: float) -> void:
	_t += delta
	var life := maxf(enchant.duration, 0.5)
	var k := _t / life
	var appear := clampf(_t / 0.2, 0.0, 1.0)
	var fade := clampf((1.0 - k) / 0.25, 0.0, 1.0)
	_scorch_mat.albedo_color.a = 0.6 * appear * clampf((1.15 - k) / 0.3, 0.0, 1.0)
	_glow_mat.albedo_color.a = appear * fade * (0.75 + 0.25 * sin(_t * 9.0))
	_flames.scale_amount_min = 0.6 * fade
	_flames.scale_amount_max = 1.2 * fade
	_tick += delta
	if _tick >= TICK and k < 1.0:
		_tick = 0.0
		var spot := global_position
		for enemy in living_enemies():
			var local := to_local(enemy.global_position)
			if absf(local.y) < 2.0 and absf(local.x) <= HALF + enemy.radius() and absf(local.z) <= 0.6 + enemy.radius():
				afflict(enemy, BURN_PART)
		global_position = spot
	if k >= 1.0:
		_flames.emitting = false
		_embers.emitting = false
	if k >= 1.15:
		queue_free()
