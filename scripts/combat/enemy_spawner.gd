class_name EnemySpawner
extends Node3D
## Brings the enemy camps (EnemyCamps) near the player to life and takes far ones away again.
## A camp whose enemies were all defeated stays empty for a while, then comes back.
## Nothing here is saved: enemies are part of the world made from the seed.

signal enemy_killed(enemy: Enemy)

## Camps this close (columns) come to life; ones further than FORGET_RADIUS go away (unless fighting).
const ACTIVE_RADIUS := 100.0
const FORGET_RADIUS := 150.0
const UPDATE_INTERVAL := 0.5
## Seconds before a cleared camp comes back.
const RESPAWN_TIME := 150.0
## Enemies of a camp stand this far (m) around its centre.
const CAMP_SPREAD := 2.5

var generator: TerrainGenerator
var config: CombatConfig
var camps: EnemyCamps
var target: Player
## Off while the world loads or the player is down.
var active := true

var _camps: Dictionary = {}  # cell -> Array[Enemy]
var _cleared: Dictionary = {}  # cell -> clock time
var _clock := 0.0
var _timer := 0.0


## animals: brings groups of animals to life instead of enemy camps.
func setup(gen: TerrainGenerator, combat_config: CombatConfig, player: Player, start: Vector2i, animals := false) -> void:
	generator = gen
	config = combat_config
	target = player
	camps = EnemyCamps.new(gen, combat_config, start, animals)


func _process(delta: float) -> void:
	_clock += delta
	_timer += delta
	if _timer >= UPDATE_INTERVAL and active and target:
		_timer = 0.0
		update()


## Brings near camps to life and removes far ones.
func update() -> void:
	var bs := generator.config.block_size
	var column := Vector2i(floori(target.global_position.x / bs), floori(target.global_position.z / bs))
	for camp in camps.camps_near(column, ACTIVE_RADIUS):
		if _camps.has(camp.cell):
			continue
		if _cleared.has(camp.cell) and _clock - float(_cleared[camp.cell]) < RESPAWN_TIME:
			continue
		_cleared.erase(camp.cell)
		_spawn_camp(camp)
	for cell: Vector2i in _camps.keys():
		var camp := camps.camp_in(cell)
		if Vector2(camp.column - column).length() <= FORGET_RADIUS:
			continue
		var fighting := false
		for enemy: Enemy in _camps[cell]:
			fighting = fighting or enemy.state != Enemy.State.IDLE
		if not fighting:
			for enemy: Enemy in _camps[cell]:
				enemy.queue_free()
			_camps.erase(cell)


func _spawn_camp(camp: EnemyCamps.Camp) -> void:
	var bs := generator.config.block_size
	var center := Vector3((camp.column.x + 0.5) * bs, 0, (camp.column.y + 0.5) * bs)
	var list: Array[Enemy] = []
	_camps[camp.cell] = list
	var turn := float(generator.regions.hash_of(camp.cell.x, camp.cell.y, 77) % 628) / 100.0
	var kinds: Array[EnemyType] = [camp.type]
	for other in camp.type.camp_mix:
		kinds.append(other as EnemyType)
	for i in camp.count:
		var at := center
		if not camp.spots.is_empty():
			var spot := camp.spots[i]
			at = Vector3((spot.x + 0.5) * bs, 0, (spot.y + 0.5) * bs)
			var enemy := spawn_enemy(camp.kinds[i], camp.level, at, camp.cell)
			enemy.rotation.y = turn
			list.append(enemy)
			continue
		if camp.count > 1:
			var a := turn + TAU * i / camp.count
			at += Vector3(cos(a), 0, sin(a)) * CAMP_SPREAD
		list.append(spawn_enemy(kinds[i % kinds.size()], camp.level, at, camp.cell))


## Puts one enemy on the ground at a place (also used by tests).
func spawn_enemy(type: EnemyType, level: int, at: Vector3, cell := Vector2i(1 << 30, 0)) -> Enemy:
	var bs := generator.config.block_size
	at.y = generator.height_at(floori(at.x / bs), floori(at.z / bs)) * bs
	var enemy := EnemyKinds.make(type)
	enemy.setup(type, level, config, generator, at)
	enemy.camp = cell
	enemy.target = target
	enemy.died.connect(_on_died)
	add_child(enemy)
	return enemy


func _on_died(enemy: Enemy) -> void:
	enemy_killed.emit(enemy)
	if not _camps.has(enemy.camp):
		return
	var list: Array = _camps[enemy.camp]
	list.erase(enemy)
	if list.is_empty():
		_camps.erase(enemy.camp)
		_cleared[enemy.camp] = _clock


## Takes every enemy away (after the player falls or travels); cleared camps stay cleared.
func clear_all() -> void:
	for child in get_children():
		child.queue_free()
	_camps.clear()


## Living enemies.
func enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for child in get_children():
		var enemy := child as Enemy
		if enemy and not enemy.is_dead() and not enemy.is_queued_for_deletion():
			result.append(enemy)
	return result


func is_active_camp(cell: Vector2i) -> bool:
	return _camps.has(cell)
