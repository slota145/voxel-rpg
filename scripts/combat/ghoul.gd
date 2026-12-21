class_name Ghoul
extends Enemy
## A ghoul (GDD 5.3): it waits under a grave, unseen and out of reach, until the player passes close by; then it
## claws its way up (earth flies, a growl) and leaps at them with fast claws. It never goes back down.

## It rises when the player comes this close (m); rising takes this long (s).
const RISE_RANGE := 5.0
const RISE_TIME := 0.7

var buried := true
var _rise_t := -1.0


func setup(enemy_type: EnemyType, enemy_level: int, combat_config: CombatConfig, gen: TerrainGenerator, at: Vector3) -> void:
	super.setup(enemy_type, enemy_level, combat_config, gen, at)
	_model.visible = false
	remove_from_group(GROUP)
	collision_layer = 0
	_bar.hide()


func take_hit(amount: float, heavy: bool, from: Vector3, crit := false) -> void:
	if not buried:
		super.take_hit(amount, heavy, from, crit)


func take_damage_over_time(amount: float, color: Color) -> void:
	if not buried:
		super.take_damage_over_time(amount, color)


## Comes up at once (the player passed by, or a test).
func rise() -> void:
	if not buried or _rise_t >= 0.0:
		return
	_rise_t = 0.0
	_model.visible = true
	_model.position.y = -_model_height()
	Sfx.play(self, "ghoul", global_position + Vector3(0, 0.8, 0), -2.0, 0.1)
	Sfx.play(self, "worm_burst", global_position, -8.0, 0.1)
	FxBits.dust(get_parent(), global_position + Vector3(0, 0.2, 0), 10, 1.0, Color(0.36, 0.27, 0.2))
	if is_instance_valid(target):
		var to := target.global_position - global_position
		rotation.y = atan2(-to.x, -to.z)


func _physics_process(delta: float) -> void:
	if not buried:
		super._physics_process(delta)
		return
	if _rise_t < 0.0:
		if is_instance_valid(target) and not target.frozen and not target.combat.is_dead() and _distance_to_player() < RISE_RANGE:
			rise()
		return
	_rise_t += delta
	var k := clampf(_rise_t / RISE_TIME, 0.0, 1.0)
	_model.position.y = -_model_height() * (1.0 - k)
	_model.rotation.x = (1.0 - k) * -0.5
	if randf() < delta * 14.0:
		FxBits.dust(get_parent(), global_position + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5)), 2, 0.6, Color(0.36, 0.27, 0.2))
	if k >= 1.0:
		buried = false
		_model.rotation.x = 0.0
		add_to_group(GROUP)
		collision_layer = 4
		_set_state(State.CHASE)
		_cooldown = 0.3
