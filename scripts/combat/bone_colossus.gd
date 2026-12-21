class_name BoneColossus
extends Enemy
## The necropolis' boss (GDD 5.3): a giant of bones with heavy blows (a slam all around). At half health it falls
## apart into a pile and four skeletons get up from it (split: the Dungeon lets them out). After REFORM_TIME (or when
## all of them fall) the skeletons still standing fly back into the pile and it rises again, healed for each of them
## (reformed). While it lies in pieces it can't be hit.

signal split(count: int)
signal reformed(survivors: int)

const SPLIT_AT := 0.5
const SHARDS := 4
const REFORM_TIME := 10.0
## Share of its health it gets back for each skeleton that comes back.
const HEAL_PER_SHARD := 0.1

## 1: whole; 2: it has fallen apart once (it does so only once).
var phase := 1
var collapsed := false
## The skeletons it fell apart into (the Dungeon fills this in).
var shards: Array[Enemy] = []
var _reform_t := 0.0
var _pile: Node3D


func take_hit(amount: float, heavy: bool, from: Vector3, crit := false) -> void:
	if collapsed:
		return
	super.take_hit(amount, heavy, from, crit)
	_check_split()


func take_damage_over_time(amount: float, color: Color) -> void:
	if collapsed:
		return
	super.take_damage_over_time(amount, color)
	_check_split()


func _check_split() -> void:
	if phase == 1 and not is_dead() and vitals.health / vitals.max_health <= SPLIT_AT:
		_collapse()


func _collapse() -> void:
	phase = 2
	collapsed = true
	_reform_t = REFORM_TIME
	_clear_telegraph()
	_set_state(State.CHASE)
	remove_from_group(GROUP)
	collision_layer = 0
	status.clear()
	_model.visible = false
	_pile = UndeadModels.bone_pile(type.size, type.color)
	add_child(_pile)
	FxBits.shatter(get_parent(), global_position + Vector3(0, type.size * 0.8, 0), [type.color, type.alt_color], type.size, global_position.y)
	FxBits.dust(get_parent(), global_position + Vector3(0, 0.2, 0), 16, type.size, Color(0.6, 0.58, 0.52))
	Sfx.play(self, "bones", global_position + Vector3(0, 1.0, 0), 2.0, 0.05)
	if is_instance_valid(target):
		target.camera_rig.shake(0.5)
	split.emit(SHARDS)


func _physics_process(delta: float) -> void:
	if not collapsed:
		super._physics_process(delta)
		return
	_reform_t -= delta
	_time += delta
	var shake := 0.04 * type.size * (1.0 - clampf(_reform_t / 3.0, 0.0, 1.0))
	_pile.position = Vector3(sin(_time * 40.0), 0, cos(_time * 37.0)) * shake
	_bar.hide()
	var standing := shards.filter(func(e: Enemy) -> bool: return is_instance_valid(e) and not e.is_dead())
	if _reform_t <= 0.0 or (standing.is_empty() and _reform_t < REFORM_TIME - 1.0):
		_reform(standing)


## Its skeletons still standing come back into it; it rises, healed for each.
func _reform(standing: Array) -> void:
	collapsed = false
	for e: Enemy in standing:
		FxBits.dust(get_parent(), e.global_position + Vector3(0, 0.5, 0), 8, 0.8, Color(0.85, 0.82, 0.72))
		FxBits.sparks(get_parent(), e.global_position + Vector3(0, 0.8, 0), Color(0.5, 0.9, 1.0), 10, 1.0)
		e.queue_free()
	shards.clear()
	var healed := vitals.heal(vitals.max_health * HEAL_PER_SHARD * standing.size())
	if healed > 0.0:
		FloatingText.spawn(get_parent(), global_position + Vector3(0, _model_height() + 1.0, 0), "+%d" % int(healed), Color(0.5, 1.0, 0.6), 1.4)
	if _pile:
		_pile.queue_free()
		_pile = null
	_model.visible = true
	add_to_group(GROUP)
	collision_layer = 4
	_set_state(State.CHASE)
	_cooldown = 0.8
	FxBits.dust(get_parent(), global_position + Vector3(0, 0.2, 0), 16, type.size, Color(0.6, 0.58, 0.52))
	Sfx.play(self, "bones", global_position + Vector3(0, 1.0, 0), 0.0, 0.05)
	Sfx.play(self, "roar", global_position + Vector3(0, 2.0, 0), -3.0, 0.05)
	if is_instance_valid(target):
		target.camera_rig.shake(0.4)
	reformed.emit(standing.size())
