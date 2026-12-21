class_name Farm
extends Dungeon
## A farm taken over by bugs (GDD 5.3), a dungeon on the surface: it lives while the player is near it (the World
## makes and frees it). Worms dig under the fields and armoured beetles roam them (FarmLayout); a field is cleared
## when its bugs fall (field_cleared). With all fields cleared the ground under the barn shakes and the Great Worm
## bursts up in front of the barn (boss_appeared). Hurt to half it comes up through the barn, which falls to a ruin
## (FarmBarn), and lets out larvae. After it falls its chest appears in front of the ruin. Chests and mimics work
## as in the mine (Dungeon); the ruin stays until the farm comes back (WorldProgress.dungeon_state).

signal field_cleared(done: int, total: int)
signal boss_appeared(enemy: Enemy)

## Seconds the ground shakes before the boss comes up.
const QUAKE_TIME := 2.2
## Larvae let out when the barn breaks.
const BARN_LARVAE := 5

var farm_layout: FarmLayout
var generator: TerrainGenerator
var barn: FarmBarn
## Fields cleared of bugs.
var fields_done := 0
## The player has been told they reached the farm.
var announced := false
var _field_of: Dictionary = {}  # Enemy -> field index
var _left: Dictionary = {}  # field index -> bugs still alive
var _quake_t := -1.0


## Builds the farm's life: bugs (unless cleared), chests, the barn (a ruin when cleared).
func setup_farm(farm_site: RegionPlaces.DungeonSite, world_seed: int, combat_config: CombatConfig, who: Player,
		gen: TerrainGenerator, opened: Array, was_cleared: bool) -> void:
	site = farm_site
	config = combat_config
	player = who
	generator = gen
	level = site.level
	cleared = was_cleared
	name = "Farm"
	farm_layout = FarmLayout.new(site, hash(str(world_seed) + site.id))
	barn = FarmBarn.new()
	add_child(barn)
	barn.setup(site, cleared, gen.config.block_size)
	if not cleared:
		for spawn in farm_layout.spawns:
			var enemy := spawn_enemy(spawn.type, spawn.column)
			enemy.home = _world_at(site.fields[spawn.field].get_center())
			_field_of[enemy] = spawn.field
			_left[spawn.field] = int(_left.get(spawn.field, 0)) + 1
	for info in farm_layout.chests:
		var chest := DungeonChest.new()
		add_child(chest)
		chest.position = _world_at(info.cell)
		chest.setup(info, opened.has(info.id))
		chests.append(chest)
	if cleared:
		fields_done = site.fields.size()
		_show_reward(opened.has("boss"))


## The middle of a column's top (world).
func _world_at(column: Vector2i) -> Vector3:
	var bs := generator.config.block_size
	return Vector3((column.x + 0.5) * bs, generator.height_at(column.x, column.y) * bs, (column.y + 0.5) * bs)


func _cell_of(at: Vector3) -> Vector2i:
	var bs := generator.config.block_size
	return Vector2i(floori(at.x / bs), floori(at.z / bs))


func spawn_enemy(type: EnemyType, cell: Vector2i) -> Enemy:
	var enemy := EnemyKinds.make(type)
	enemy.setup(type, level, config, generator, _world_at(cell) + Vector3(0, 0.05, 0))
	enemy.target = player
	enemy.died.connect(_on_died)
	add_child(enemy)
	return enemy


## True when the player stands on the farm.
func has_player() -> bool:
	if not is_instance_valid(player):
		return false
	var bs := generator.config.block_size
	var p := Vector2(player.global_position.x / bs, player.global_position.z / bs)
	return p.distance_to(Vector2(site.yard)) < RegionPlaces.FARM_RADIUS + 4


func _on_died(enemy: Enemy) -> void:
	super._on_died(enemy)
	if _field_of.has(enemy):
		var field: int = _field_of[enemy]
		_field_of.erase(enemy)
		_left[field] = int(_left[field]) - 1
		if int(_left[field]) <= 0:
			fields_done += 1
			field_cleared.emit(fields_done, site.fields.size())
			if fields_done >= site.fields.size():
				_quake_t = QUAKE_TIME
				Sfx.play(self, "burrow", barn.center(), 2.0, 0.0)


func _process(delta: float) -> void:
	if _quake_t < 0.0:
		return
	_quake_t -= delta
	if is_instance_valid(player):
		player.camera_rig.shake(0.08)
	if randf() < delta * 8.0:
		var a := randf() * TAU
		FxBits.dust(self, barn.center() + Vector3(cos(a), 0.2, sin(a)) * randf_range(1.0, 5.0), 3, 1.5, Color(0.5, 0.38, 0.26))
	if _quake_t <= 0.0:
		_quake_t = -1.0
		_wake_boss()


## The Great Worm bursts up in the yard in front of the barn.
func _wake_boss() -> void:
	if boss or cleared:
		return
	boss = spawn_enemy(site.type.boss, farm_layout.boss_column)
	boss.home = _world_at(site.yard)
	var worm := boss as GreatWorm
	if worm:
		worm.barn_spot = barn.center()
		worm.barn_burst.connect(_on_barn_burst)
		worm.summoned.connect(_on_summoned)
		worm.burst_at(_world_at(farm_layout.boss_column), 1.6)
		worm.state = Enemy.State.CHASE
	boss_appeared.emit(boss)


## The worm came up through the barn: it falls to a ruin and larvae crawl out.
func _on_barn_burst() -> void:
	barn.wreck()
	if is_instance_valid(player):
		player.camera_rig.shake(0.6)
	_let_out_larvae(BARN_LARVAE, barn.center(), 4.0)


func _on_summoned(count: int) -> void:
	if is_instance_valid(boss):
		_let_out_larvae(count, boss.global_position, 3.0)


func _let_out_larvae(count: int, around: Vector3, spread: float) -> void:
	if site.type.minions.is_empty():
		return
	for k in count:
		var a := TAU * k / count + randf() * 0.5
		var at := around + Vector3(cos(a), 0, sin(a)) * spread
		var larva := spawn_enemy(site.type.minions[0], _cell_of(at))
		larva.home = _world_at(site.yard)
		larva.state = Enemy.State.CHASE
		FxBits.dust(self, larva.global_position + Vector3(0, 0.2, 0), 5, 0.8, Color(0.5, 0.38, 0.26))


## After the boss: its chest in front of the barn (or the ruin).
func _show_reward(chest_open: bool) -> void:
	if barn and not barn.wrecked:
		barn.wreck()
	if boss_chest == null:
		boss_chest = DungeonChest.new()
		add_child(boss_chest)
		boss_chest.position = _world_at(farm_layout.boss_chest.cell)
		boss_chest.setup(farm_layout.boss_chest, chest_open)
		if not chest_open:
			FxBits.sparks(self, boss_chest.global_position + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 24, 1.6)


## A chest the player can open where they stand: {"kind": "chest", "chest": DungeonChest} or {}.
func interaction_at(at: Vector3) -> Dictionary:
	var best: DungeonChest = null
	for chest in chests + ([boss_chest] if boss_chest else []):
		if is_instance_valid(chest) and not chest.is_open and _flat(chest.global_position, at) <= REACH:
			if best == null or _flat(chest.global_position, at) < _flat(best.global_position, at):
				best = chest
	if best:
		return {"kind": "chest", "chest": best}
	return {}
