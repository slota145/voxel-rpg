extends EnchantFx
## Kamienna Skóra (earth, when struck): stone plates snap onto the player's body out of a puff of dust and
## shield it for enchant.duration seconds (blows hurt enchant.guard less, less at lower levels – see
## PlayerCombat.add_stone_skin); chips of stone burst at the attacker, hurting and dazing it (EnemyStatus daze).
## When the time is up the plates crumble and fall. A newer stone skin replaces the older one.

const GROUP := "stone_skin"
const SNAP := 0.12
const CRUMBLE := 0.3

var _plates := Node3D.new()
var _ending := false
var _end_t := 0.0


func begin() -> void:
	for other in get_tree().get_nodes_in_group(GROUP):
		if other != self:
			other.queue_free()
	add_to_group(GROUP)
	if is_instance_valid(combat):
		combat.add_stone_skin(enchant.guard * level_part, maxf(enchant.duration, 0.5))
	add_child(_plates)
	var stone := solid(STONE)
	var dark := solid(STONE_DARK)
	# plates over the chest, back, shoulders, sides and head (the player's body: 0.6 x 0.5 x 0.42 m around
	# y 0.52, the head 0.64 x 0.58 x 0.56 around y 1.07), a little apart, like rough armour
	var spots := [
		[Vector3(0, 0.56, -0.25), Vector3(0.5, 0.36, 0.08)], [Vector3(0, 0.56, 0.25), Vector3(0.5, 0.36, 0.08)],
		[Vector3(-0.34, 0.8, 0), Vector3(0.22, 0.12, 0.44)], [Vector3(0.34, 0.8, 0), Vector3(0.22, 0.12, 0.44)],
		[Vector3(-0.33, 0.5, 0), Vector3(0.08, 0.3, 0.36)], [Vector3(0.33, 0.5, 0), Vector3(0.08, 0.3, 0.36)],
		[Vector3(0, 1.4, 0), Vector3(0.5, 0.1, 0.46)], [Vector3(0, 1.27, -0.3), Vector3(0.56, 0.1, 0.06)],
		[Vector3(-0.34, 1.1, 0), Vector3(0.06, 0.3, 0.4)], [Vector3(0.34, 1.1, 0), Vector3(0.06, 0.3, 0.4)],
	]
	for i in spots.size():
		var spot: Array = spots[i]
		var plate := box(spot[1], stone if i % 3 else dark, spot[0], _plates)
		plate.rotation = Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))
		plate.set_meta("home", spot[0])
		plate.set_meta("from", (spot[0] as Vector3) * Vector3(4, 1, 4) + Vector3(0, randf_range(-0.4, 0.4), 0))
	var dust := cubes(24, 0.7, 0.25, [Color(DUST, 0.0), Color(DUST, 0.65), Color(DUST, 0.0)], false, 1.0, true)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.5
	dust.spread = 180.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 2.5
	dust.damping_min = 3.0
	dust.damping_max = 5.0
	dust.gravity = Vector3(0, 0.3, 0)
	dust.position = Vector3(0, 0.7, 0)
	add_child(dust)
	free_later(dust)
	_follow()
	var who: Variant = answer.get("attacker", null)
	if who is Enemy and is_instance_valid(who) and not (who as Enemy).is_dead() \
			and (who as Enemy).global_position.distance_to(global_position) < 6.0:
		_chips_at(who)


## Stone chips fly from the player to the attacker and daze it.
func _chips_at(enemy: Enemy) -> void:
	var to := chest(enemy) - (global_position + Vector3(0, 0.7, 0))
	var chips := cubes(18, 0.35, 0.1, [Color(STONE, 1.0), Color(STONE_DARK, 1.0), Color(STONE_DARK, 0.0)], false, 1.0, true)
	chips.direction = to.normalized()
	chips.spread = 14.0
	chips.initial_velocity_min = to.length() / 0.3
	chips.initial_velocity_max = to.length() / 0.25
	chips.gravity = Vector3.ZERO
	get_parent().add_child(chips)
	chips.global_position = global_position + Vector3(0, 0.7, 0)
	free_later(chips)
	hit(enemy, 1.0, false, global_position)


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position
		rotation.y = p.visual.rotation.y


func _process(delta: float) -> void:
	_t += delta
	_follow()
	var k := clampf(_t / SNAP, 0.0, 1.0)
	if not _ending:
		for plate: MeshInstance3D in _plates.get_children():
			plate.position = (plate.get_meta("from") as Vector3).lerp(plate.get_meta("home"), 1.0 - pow(1.0 - k, 3.0))
		var p := player()
		var left := combat.stone_time if is_instance_valid(combat) else 0.0
		if _t > SNAP and (left <= 0.0 or p == null or combat.is_dead()):
			_crumble()
		return
	_end_t += delta
	for plate: MeshInstance3D in _plates.get_children():
		plate.position.y -= delta * (2.0 + _end_t * 9.0)
		plate.scale = Vector3.ONE * maxf(0.01, 1.0 - _end_t / CRUMBLE)
	if _end_t >= CRUMBLE:
		queue_free()


func _crumble() -> void:
	_ending = true
	var bits := cubes(22, 0.6, 0.09, [Color(STONE, 1.0), Color(STONE_DARK, 1.0), Color(DUST, 0.0)], false, 1.0, true)
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bits.emission_box_extents = Vector3(0.3, 0.5, 0.3)
	bits.spread = 180.0
	bits.initial_velocity_min = 0.5
	bits.initial_velocity_max = 2.0
	bits.gravity = Vector3(0, -12.0, 0)
	get_parent().add_child(bits)  # outlives the plates
	bits.global_position = global_position + Vector3(0, 0.7, 0)
	free_later(bits)
