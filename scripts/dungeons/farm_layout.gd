class_name FarmLayout
extends RefCounted
## Who and what is on a farm (GDD 5.3), worked out from the seed (pure logic, no view): the bugs in each field
## (worms under the ground, armoured beetles), the chests (one may be a mimic) in the fields' corners and in front of
## the shed, where the boss comes up and where its chest appears. Positions in columns.


class Spawn:
	extends RefCounted
	var type: EnemyType
	var column: Vector2i
	## Index of its field.
	var field := 0


var site: RegionPlaces.DungeonSite
var spawns: Array[Spawn] = []
var chests: Array[DungeonLayout.Chest] = []
## Where the Great Worm bursts up first (the lane in front of the barn) and where its chest appears.
var boss_column: Vector2i
var boss_chest: DungeonLayout.Chest


func _init(farm: RegionPlaces.DungeonSite, seed_value: int) -> void:
	site = farm
	var type := site.type
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var side := Vector2i(-site.dir.y, site.dir.x)
	var first := rng.randi() % maxi(1, type.enemies.size())
	for i in site.fields.size():
		var field := site.fields[i]
		var count := rng.randi_range(type.room_enemies.x, type.room_enemies.y)
		for k in count:
			var spawn := Spawn.new()
			spawn.type = type.enemies[(first + i + k) % type.enemies.size()]
			spawn.column = Vector2i(rng.randi_range(field.position.x + 2, field.end.x - 3),
				rng.randi_range(field.position.y + 2, field.end.y - 3))
			spawn.field = i
			spawns.append(spawn)
		if rng.randi_range(type.room_chests.x, type.room_chests.y) > 0:
			# in the field's far corner from the lane, facing the lane
			var local := RegionPlaces.FARM_FIELDS[i]
			var across := local.end.y - 2 if local.position.y > 0 else local.position.y + 1
			var chest := DungeonLayout.Chest.new()
			chest.id = "field%d" % i
			chest.cell = site.at(local.position.x + 1 + rng.randi() % 3, across)
			chest.facing = -side if local.position.y > 0 else side
			chest.room = i
			chests.append(chest)
	if chests.is_empty() or rng.randf() < 0.5:
		var shed := DungeonLayout.Chest.new()
		shed.id = "shed"
		shed.cell = site.at(RegionPlaces.FARM_SHED.position.x - 2, RegionPlaces.FARM_SHED.position.y + 3)
		shed.facing = -site.dir
		shed.room = -1
		chests.append(shed)
	if rng.randf() < type.mimic_chance and chests.size() > 1:
		chests[rng.randi() % chests.size()].mimic = true
	boss_column = site.door()
	boss_chest = DungeonLayout.Chest.new()
	boss_chest.id = "boss"
	boss_chest.cell = site.at(RegionPlaces.FARM_BARN.position.x - 2, 0)
	boss_chest.facing = -site.dir
	boss_chest.room = -1


## How many bugs live in a field.
func field_count(field: int) -> int:
	var n := 0
	for spawn in spawns:
		n += int(spawn.field == field)
	return n
