class_name Dungeon
extends Node3D
## The inside of a dungeon while the player is in it (GDD 5.3): a separate map deep under the entrance
## (DungeonLayout, DungeonMesher), lit by lanterns, with its enemies, chests (a mimic among them now and then),
## the boss and, after the fight, the boss's chest and a rope up to the surface.
## The World moves the player in and out, gives the loot and remembers what was cleared (WorldProgress).

signal enemy_killed(enemy: Enemy)
## A chest was opened (not a mimic): the world gives what is inside.
signal chest_opened(chest: DungeonChest)
## A mimic woke up, and later fell (the world gives its loot).
signal mimic_defeated(enemy: Enemy)
signal boss_defeated(enemy: Enemy)

## The floor of the dungeon is this far (m) below the world's zero.
const DEPTH := -300.0
## Standing this close (m) to the way out, the rope or a chest lets the player use it.
const REACH := 2.4

var site: RegionPlaces.DungeonSite
var layout: DungeonLayout
var level := 1
var config: CombatConfig
var player: Player
## The boss fell (now or before, within the reset time).
var cleared := false
var boss: Enemy
var chests: Array[DungeonChest] = []
var boss_chest: DungeonChest

var _rope: Node3D
var _mimics: Dictionary = {}  # Enemy -> chest id


## Builds the inside. opened: ids of chests already opened; was_cleared: the boss already fell.
func setup(dungeon_site: RegionPlaces.DungeonSite, world_seed: int, combat_config: CombatConfig, who: Player,
		opened: Array, was_cleared: bool, block_size := 0.5) -> void:
	site = dungeon_site
	config = combat_config
	player = who
	level = site.level
	cleared = was_cleared
	name = "Dungeon"
	layout = DungeonLayout.new(site.type, hash(str(world_seed) + site.id), block_size)
	# the grid lies under the entrance, the hall's way out right below the mine's door
	var door := Vector3((site.door().x + 0.5) * block_size, DEPTH, (site.door().y + 0.5) * block_size)
	layout.origin = door - Vector3((layout.exit_cell.x + 0.5) * block_size, 0, (layout.exit_cell.y + 0.5) * block_size)
	_build()
	if not cleared:
		for spawn in layout.spawns:
			spawn_enemy(spawn.type, spawn.cell)
		boss = spawn_enemy(site.type.boss, layout.boss_cell)
		var room := layout.rooms[layout.rooms.size() - 1].rect
		var chief := boss as DynamiteChief
		if chief:
			chief.arena = Rect2(Vector2(layout.origin.x, layout.origin.z) + Vector2(room.position) * block_size,
				Vector2(room.size) * block_size)
			chief.summoned.connect(_on_summoned)
		var colossus := boss as BoneColossus
		if colossus:
			colossus.split.connect(_on_split)
		var facing := layout.boss_chest.facing
		boss.rotation.y = atan2(-float(facing.x), -float(facing.y))
	for info in layout.chests:
		var chest := DungeonChest.new()
		add_child(chest)
		chest.position = layout.world_at(info.cell)
		chest.setup(info, opened.has(info.id))
		chests.append(chest)
	if cleared:
		_show_reward(opened.has("boss"))


func _build() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/terrain.gdshader")
	for piece in DungeonMesher.build(layout):
		var arrays: Array = piece.arrays
		if arrays.is_empty():
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.position = layout.origin
		add_child(view)
		var faces: PackedVector3Array = piece.faces
		if not faces.is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			body.position = layout.origin
			add_child(body)
		for at: Vector3 in piece.lights:
			var light := OmniLight3D.new()
			light.light_color = site.type.light_color
			light.light_energy = 1.5
			light.omni_range = 8.0
			light.omni_attenuation = 1.1
			light.position = layout.origin + at
			add_child(light)


## Puts one enemy of the dungeon on its floor (the boss: a DynamiteChief, a BoneColossus).
func spawn_enemy(type: EnemyType, cell: Vector2i) -> Enemy:
	var enemy := EnemyKinds.make(type)
	enemy.dungeon = layout
	enemy.setup(type, level, config, null, layout.world_at(cell))
	enemy.target = player
	enemy.died.connect(_on_died)
	add_child(enemy)
	return enemy


func enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for child in get_children():
		var enemy := child as Enemy
		if enemy and not enemy.is_dead() and not enemy.is_queued_for_deletion():
			result.append(enemy)
	return result


func _on_died(enemy: Enemy) -> void:
	enemy_killed.emit(enemy)
	if _mimics.has(enemy):
		_mimics.erase(enemy)
		mimic_defeated.emit(enemy)
	if enemy == boss:
		cleared = true
		_show_reward(false)
		boss_defeated.emit(enemy)


## The chief calls kobolds: they run in from the room's edges.
func _on_summoned(count: int) -> void:
	var room := layout.rooms[layout.rooms.size() - 1].rect
	var miner: EnemyType = site.type.enemies[0]
	for k in count:
		var a := TAU * k / count + randf()
		var cell := room.get_center() + Vector2i(Vector2.from_angle(a) * (minf(room.size.x, room.size.y) * 0.5 - 5.0))
		cell = layout._open_near(cell)
		var enemy := spawn_enemy(miner, cell)
		enemy.state = Enemy.State.CHASE
		FxBits.dust(self, enemy.global_position + Vector3(0, 0.2, 0), 8, 1.0, Color(0.5, 0.45, 0.4))


## The Bone Colossus fell apart: its skeletons get up around the pile.
func _on_split(count: int) -> void:
	var colossus := boss as BoneColossus
	if colossus == null or site.type.minions.is_empty():
		return
	var center := layout.cell_at(colossus.global_position)
	for k in count:
		var a := TAU * k / count + randf() * 0.4
		var cell := layout._open_near(center + Vector2i(Vector2.from_angle(a) * 6.0))
		var shard := spawn_enemy(site.type.minions[0], cell)
		shard.state = Enemy.State.CHASE
		colossus.shards.append(shard)
		FxBits.dust(self, shard.global_position + Vector3(0, 0.2, 0), 8, 1.0, Color(0.8, 0.77, 0.68))


## After the boss: its chest in the middle of the room and a rope down from a hole in the roof.
func _show_reward(chest_open: bool) -> void:
	if boss_chest == null:
		boss_chest = DungeonChest.new()
		add_child(boss_chest)
		boss_chest.position = layout.world_at(layout.boss_chest.cell)
		boss_chest.setup(layout.boss_chest, chest_open)
		FxBits.sparks(self, boss_chest.global_position + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 24, 1.6)
	if _rope == null:
		_rope = Node3D.new()
		add_child(_rope)
		_rope.position = layout.world_at(layout.rope_cell)
		var height := layout.ceiling_at(layout.rope_cell) * layout.block_size
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.14, height, 0.14)
		mesh.material = EnchantFx.solid(Color(0.75, 0.62, 0.4))
		var rope := MeshInstance3D.new()
		rope.mesh = mesh
		rope.position.y = height * 0.5
		_rope.add_child(rope)
		for k in int(height / 0.6):
			var knot := MeshInstance3D.new()
			var knot_mesh := BoxMesh.new()
			knot_mesh.size = Vector3(0.22, 0.12, 0.22)
			knot_mesh.material = rope.mesh.material
			knot.mesh = knot_mesh
			knot.position.y = 0.4 + k * 0.6
			_rope.add_child(knot)
		var shaft := MeshInstance3D.new()
		var shaft_mesh := BoxMesh.new()
		shaft_mesh.size = Vector3(1.6, 0.05, 1.6)
		shaft_mesh.material = EnchantFx.glow(Color(1.0, 0.96, 0.8), 3.0)
		shaft.mesh = shaft_mesh
		shaft.position.y = height - 0.02
		_rope.add_child(shaft)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.96, 0.85)
		light.light_energy = 2.0
		light.omni_range = 9.0
		light.position.y = height - 1.0
		_rope.add_child(light)


## What the player can use where they stand: {"kind": "exit" | "rope" | "chest", "chest": DungeonChest} or {}.
func interaction_at(at: Vector3) -> Dictionary:
	if _flat(layout.world_at(layout.exit_cell), at) <= REACH + 0.6:
		return {"kind": "exit"}
	if _rope and _flat(_rope.global_position, at) <= REACH:
		return {"kind": "rope"}
	var best: DungeonChest = null
	for chest in chests + ([boss_chest] if boss_chest else []):
		if is_instance_valid(chest) and not chest.is_open and _flat(chest.global_position, at) <= REACH:
			if best == null or _flat(chest.global_position, at) < _flat(best.global_position, at):
				best = chest
	if best:
		return {"kind": "chest", "chest": best}
	return {}


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() if absf(a.y - b.y) < 2.5 else INF


## Opens a chest: an ordinary one gives its loot (chest_opened); a mimic wakes up and attacks.
func open_chest(chest: DungeonChest) -> void:
	if chest.is_open:
		return
	if chest.mimic:
		chest.is_open = true
		chests.erase(chest)
		var at := chest.global_position
		var facing := chest.rotation.y
		chest.queue_free()
		var mimic := spawn_enemy(site.type.mimic, _cell_of(at))
		mimic.global_position = at
		mimic.rotation.y = facing
		mimic.state = Enemy.State.CHASE
		mimic.set_meta("chest", chest.info.id)
		_mimics[mimic] = chest.info.id
		Sfx.play(self, "mimic", at + Vector3(0, 0.5, 0), 0.0, 0.05)
		FloatingText.spawn(self, at + Vector3(0, 1.6, 0), tr("MIMIC_SHOUT"), Color(1.0, 0.4, 0.3), 1.3)
		if is_instance_valid(player):
			player.camera_rig.shake(0.35)
		return
	chest.open()
	chest_opened.emit(chest)


## The grid cell (a farm: the column) of a point.
func _cell_of(at: Vector3) -> Vector2i:
	return layout.cell_at(at)


## The id of the chest a mimic was.
static func mimic_chest(enemy: Enemy) -> String:
	return str(enemy.get_meta("chest", ""))
