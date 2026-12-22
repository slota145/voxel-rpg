class_name World
extends Node3D
## The world: terrain from the world seed around the player, the sea, sky and sun, the HUD
## (touch controls, minimap, pause, loading). Esc / the Android back button / the Menu button pause the game;
## M / gamepad Back / tapping the minimap open the 3D map (which pauses the game too).
## Shrines near the player stand in the world as ShrineViews; walking up to one discovers it, and the map can
## take the player to any discovered shrine (fast travel).
## What the character discovers here is saved per world and character (SaveStore.save_progress).
## Fighting (GDD 6, 7): enemy camps come to life around the player (EnemySpawner); defeated enemies give
## experience and levels (saved with the character); a fallen player loses part of the experience and comes
## back at the last shrine.
## Loot (GDD 8): defeated enemies may leave a glowing bag (LootBag); walking up to it puts the items into the
## character's bag (Inventory, saved with the character). I / Tab / the Bag button open the InventoryScreen.
## Gathering (GDD 9): rocks with ore, young trees and plants stand around (GatherSpawner); holding the Gather
## button (E) next to one gives materials. Animals (hares) run around and leave materials when caught.
## Enchanter (GDD 8): stands on every capital's square (EnchanterView); the Talk button (E) next to it opens the
## bag in the enchanter's mode (putting enchants into items for materials, raising their levels).
## Developer mode (Options): the pause menu gets a Developer button opening the DevMenu (DevTools).
## Dungeons (GDD 5.3): their entrances stand in the world (RegionPlaces.DungeonSite, guarded by a camp); the Enter
## button (E) by the door takes the player into the inside (Dungeon), a separate map deep below with its own dark
## lighting. Chests give loot, a mimic bites, the boss leaves a chest and a rope up. What was cleared and opened
## comes back after a while of play (WorldProgress.dungeon_state).

## Sea (GDD 11.1): harbours on the coasts, the player's ship and the enemies of the sea are the Sea node's; the button
## (E) goes on board, moors and lands.

## Sky colour at the horizon: distant terrain fades into it.
const HORIZON_COLOR := Color(0.68, 0.86, 1.0)
## Columns around the player that get discovered (120 columns = 60 m).
const REVEAL_RADIUS := 120.0
const REVEAL_INTERVAL := 0.25
## Seconds between saves of newly discovered places.
const AUTOSAVE_INTERVAL := 20.0
## Walking this close (metres) to a shrine discovers it.
const SHRINE_DISCOVER_DISTANCE := 8.0
## Where the player lands after fast travel: this many columns south of the shrine (in front of it).
const TRAVEL_OFFSET := Vector2i(0, 5)
## Seconds between falling and the panel with the way back.
const DEATH_PANEL_DELAY := 1.4
## Walking this close (metres) to a loot bag picks it up; bags farther than LOOT_FORGET are removed.
const LOOT_PICKUP_DISTANCE := 1.6
const LOOT_FORGET := 160.0
## From the ship's deck loot on the water is picked up from this far (m).
const LOOT_SHIP_DISTANCE := 8.0
const MATERIAL_TEXT := Color(0.75, 0.95, 0.6)
## Gathering spots this close (m) can be gathered.
const GATHER_REACH := 1.9
## Standing this close (m) to the enchanter lets the player talk to them.
const ENCHANTER_REACH := 3.6
## Standing this close (m) to a dungeon's door lets the player go in.
const DOOR_REACH := 2.8

var generator: TerrainGenerator
var loading := true
var paused := false
var progress: WorldProgress
var exploration: ExplorationMap
## The region the player is in (WorldRegions id).
var current_region := Vector2i(1 << 30, 0)
var combat_config: CombatConfig = load("res://data/combat/default.tres")
## The character's level and experience (saved in its file).
var level: CharacterLevel
var spawner := EnemySpawner.new()
## Animals (hares): run away, leave materials when caught.
var animals := EnemySpawner.new()
var loot_config: LootConfig = load("res://data/loot/default.tres")
## What the character carries and wears (saved in its file).
var inventory: Inventory
var loot_roller: LootRoller
var loot_rng := RandomNumberGenerator.new()
var _loot_root := Node3D.new()
var gathering := GatherSpawner.new()
## The spot being gathered and how long the button was held (s).
var _gather_node: GatherNode
var _gather_t := 0.0
var _bag_full_shown := 0.0
## The player has fallen and waits to come back.
var dead := false
## Developer mode: no enemy camps or animals appear.
var enemies_off := false
var _death_shown := false

var _reveal_timer := 0.0
var _save_timer := 0.0
var _shrine_views: Dictionary = {}  # shrine id -> ShrineView
var _enchanter_views: Dictionary = {}  # region -> EnchanterView
var _shrine_tick := 0
var _loading_text := "LOADING_WORLD"
var _shrines_root := Node3D.new()
var _character: Dictionary = {}
var _character_dirty := false
var _spawn_position := Vector3.ZERO
## The dungeon the player is in (null on the surface).
var dungeon: Dungeon
## The farm near the player (a dungeon on the surface, GDD 5.3), or null.
var farm: Farm
## What the Talk button does now: {"kind": "enchanter" | "enter" | "exit" | "rope" | "chest", ...}.
var _interaction: Dictionary = {}
var _outdoor_env: Environment
var _dungeon_env: Environment
var _critters: Node3D
## Harbours, the ship, sea enemies.
var sea := Sea.new()
var _ship_hud := ShipHud.new()

@onready var _env: WorldEnvironment = %Environment
@onready var _sun: DirectionalLight3D = %Sun
@onready var _terrain: TerrainStreamer = %Terrain
@onready var _water: MeshInstance3D = %Water
@onready var _player: Player = %Player
@onready var _touch: TouchControls = %TouchControls
@onready var _menu_button: Button = %MenuButton
@onready var _minimap: Minimap = %Minimap
@onready var _map: WorldMap = %WorldMap
@onready var _banner: RegionBanner = %RegionBanner
@onready var _loading_panel: Control = %Loading
@onready var _loading_label: Label = %LoadingLabel
@onready var _pause_panel: Control = %Pause
@onready var _controls_hint: Label = %ControlsHint
@onready var _resume: Button = %Resume
@onready var _quit: Button = %Quit
@onready var _options_button: Button = %Options
@onready var _save_button: Button = %Save
@onready var _hud: PlayerHud = %PlayerHud
@onready var _death_panel: Control = %Death
@onready var _death_info: Label = %DeathInfo
@onready var _respawn: Button = %Respawn
@onready var _bag_button: Button = %BagButton
@onready var _inventory_screen: InventoryScreen = %InventoryScreen
@onready var _gather_prompt: GatherPrompt = %GatherPrompt
@onready var _developer: Button = %Developer
@onready var _dev_menu: DevMenu = %DevMenu


func _ready() -> void:
	var world := Game.world()
	generator = TerrainGenerator.new(SaveStore.world_seed(world))
	var bs := generator.config.block_size
	var spawn := generator.find_spawn()
	_player.generator = generator
	_player.spawn_point = Vector3((spawn.x + 0.5) * bs, generator.height_at(spawn.x, spawn.y) * bs + 0.05, (spawn.y + 0.5) * bs)
	_player.global_position = _player.spawn_point
	_spawn_position = _player.spawn_point
	_character = Game.character()
	level = CharacterLevel.from_character(combat_config, _character)
	_player.touch_mode = Game.touch_controls()
	inventory = Inventory.for_character(loot_config, combat_config, _character)
	loot_roller = LootRoller.new(loot_config, combat_config)
	loot_rng.randomize()
	_player.combat.setup(combat_config, level.level, inventory)
	_player.visual.set_equipment(inventory)
	inventory.changed.connect(_on_inventory_changed)
	_loot_root.name = "Loot"
	_loot_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_loot_root)
	_inventory_screen.setup(inventory, combat_config, level)
	_inventory_screen.closed.connect(_update_hud)
	_player.combat.died.connect(_on_player_died)
	_hud.combat = _player.combat
	_hud.level = level
	spawner.name = "Enemies"
	spawner.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(spawner)
	spawner.setup(generator, combat_config, _player, spawn)
	spawner.active = false  # until the land is ready
	spawner.enemy_killed.connect(_on_enemy_killed)
	animals.name = "Animals"
	animals.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(animals)
	animals.setup(generator, combat_config, _player, spawn, true)
	animals.active = false
	animals.enemy_killed.connect(_on_enemy_killed)
	sea.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sea)
	sea.setup(generator, combat_config, _player)
	sea.boarded.connect(_on_ship_boarded)
	sea.left.connect(_on_ship_left)
	sea.sank.connect(_on_ship_sank)
	sea.foe_killed.connect(_on_foe_killed)
	sea.boss_changed.connect(func(kraken: Kraken) -> void:
		_hud.sea_boss = kraken
		if kraken:
			_banner.show_message(kraken.title(), tr("SEA_KRAKEN_WAKES")))
	_ship_hud.position = Vector2(24, 176)
	_ship_hud.size = Vector2(330, 90)
	_hud.get_parent().add_child(_ship_hud)
	_hud.get_parent().move_child(_ship_hud, _hud.get_index() + 1)
	_terrain.generator = generator
	_terrain.target = _player
	_water.position.y = _player.water_height()
	_outdoor_env = _env.environment
	_dungeon_env = _make_dungeon_environment()
	_apply_quality()
	progress = Game.saves.load_progress(Game.world_id, Game.character_id)
	exploration = progress.exploration
	_shrines_root.name = "Shrines"
	_shrines_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_shrines_root)
	gathering.name = "Gathering"
	gathering.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(gathering)
	gathering.setup(generator, loot_config, progress, _player)
	var critters := Critters.new()
	critters.name = "Critters"
	critters.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(critters)
	critters.setup(generator, _player)
	_critters = critters
	_gather_prompt.use_touch(Game.touch_controls())
	_gather_prompt.talked.connect(use_interaction)
	_minimap.generator = generator
	_minimap.exploration = exploration
	_minimap.target = _player
	_minimap.open_requested.connect(open_map)
	_map.generator = generator
	_map.exploration = exploration
	_map.progress = progress
	_map.harbors = sea.harbors
	_map.travel_requested.connect(travel_to)
	_map.target = _player
	_map.closed.connect(_on_map_closed)
	_map.use_touch_hint(Game.touch_controls())

	_touch.visible = Game.touch_controls()
	_touch.input = _player.input
	_touch.blockers = [_menu_button, _bag_button, _minimap, _gather_prompt]
	_controls_hint.text = "CONTROLS_TOUCH" if Game.touch_controls() else "CONTROLS_PC"
	_menu_button.pressed.connect(set_paused.bind(true))
	_bag_button.pressed.connect(open_inventory)
	_resume.pressed.connect(set_paused.bind(false))
	_quit.pressed.connect(quit_to_menu)
	_options_button.pressed.connect(open_options)
	_save_button.pressed.connect(save_now)
	_developer.visible = Game.dev_mode()
	_developer.pressed.connect(open_dev_menu)
	_dev_menu.setup(DevTools.new(self))
	_dev_menu.closed.connect(_update_hud)
	_respawn.pressed.connect(respawn)
	_pause_panel.hide()
	_death_panel.hide()
	_loading_panel.show()


func _apply_quality() -> void:
	var preset: Dictionary = Game.QUALITY[Game.quality()]
	var view: float = preset.view
	_terrain.view_distance = view
	_sun.shadow_enabled = preset.shadows
	_dungeon_env.glow_enabled = preset.get("glow", true)
	var env := _outdoor_env
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HORIZON_COLOR
	env.fog_depth_begin = view * 0.35
	env.fog_depth_end = view * 0.95
	env.fog_depth_curve = 1.6
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	env.glow_enabled = preset.get("glow", true)
	var plane := PlaneMesh.new()
	plane.size = Vector2(view * 2.5, view * 2.5)
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/water.gdshader")
	plane.material = water
	_water.mesh = plane
	(_player.camera_rig.get_node("%Camera") as Camera3D).far = view + 100.0


func _process(delta: float) -> void:
	_water.position.x = snappedf(_player.global_position.x, 32.0)
	_water.position.z = snappedf(_player.global_position.z, 32.0)
	if loading:
		_loading_label.text = tr(_loading_text) % _terrain.shown_count()
		if _terrain.is_ready_at(_player.global_position):
			loading = false
			_player.frozen = false
			spawner.active = not enemies_off
			animals.active = not enemies_off
			_loading_panel.hide()
			reveal_around_player()
			update_shrines()
			_update_mouse()
		return
	if get_tree().paused:
		return
	progress.add_play_time(delta)
	update_loot()
	update_gathering(delta)
	_bag_full_shown = maxf(0.0, _bag_full_shown - delta)
	_reveal_timer += delta
	if _reveal_timer >= REVEAL_INTERVAL:
		_reveal_timer = 0.0
		reveal_around_player()
		_shrine_tick += 1
		if _shrine_tick % 2 == 0:
			update_shrines()
	_save_timer += delta
	if _save_timer >= AUTOSAVE_INTERVAL:
		_save_timer = 0.0
		save_progress()


## Discovers the land around the player (shown on the minimap and the map)
## and announces the region when the player enters a new one.
func reveal_around_player() -> void:
	var bs := generator.config.block_size
	var column := Vector2i(floori(_player.global_position.x / bs), floori(_player.global_position.z / bs))
	if not exploration.reveal(column, REVEAL_RADIUS).is_empty():
		_minimap.mark_discovered()
	var region := generator.regions.region_at(column.x, column.y)
	if region != current_region:
		current_region = region
		_banner.show_region(generator.regions.region(region))


## Shows the shrines within sight, hides far ones, and discovers the one the player stands by.
func update_shrines() -> void:
	var bs := generator.config.block_size
	var column := Vector2i(floori(_player.global_position.x / bs), floori(_player.global_position.z / bs))
	var sight := _terrain.view_distance / bs
	var near := generator.places.shrines_near(generator, column, sight)
	var keep := {}
	var minimap_shrines: Array[RegionPlaces.Shrine] = []
	for shrine in near:
		keep[shrine.id] = true
		if not _shrine_views.has(shrine.id):
			var view := ShrineView.new()
			_shrines_root.add_child(view)
			view.setup(shrine, bs, progress.has_shrine(shrine.id))
			_shrine_views[shrine.id] = view
		var near_it := Vector2(shrine.column - column).length() * bs <= SHRINE_DISCOVER_DISTANCE
		if progress.has_shrine(shrine.id):
			minimap_shrines.append(shrine)
			if near_it:
				progress.set_last_shrine(shrine.id)
		elif near_it:
			discover_shrine(shrine)
			minimap_shrines.append(shrine)
	for id: String in _shrine_views.keys():
		if not keep.has(id):
			_shrine_views[id].queue_free()
			_shrine_views.erase(id)
	_minimap.shrines = minimap_shrines
	var doors: Array[Vector2i] = []
	for site in generator.places.dungeons_near(generator, column, sight):
		doors.append(site.door())
	_minimap.dungeons = doors
	sea.update_harbors(column, minf(sight, 500.0))
	var piers: Array[Vector2i] = []
	for view: HarborView in sea.views.values():
		piers.append(view.harbor.column())
	_minimap.harbors = piers
	_update_enchanters(column, sight)
	_update_farm(column)


## Columns: a farm comes to life this close to the player and goes away beyond the second distance.
const FARM_NEAR := 170.0
const FARM_FAR := 220.0


## Makes the farm the player comes near (its bugs, chests and barn) and frees it when they go away.
func _update_farm(column: Vector2i) -> void:
	if dungeon or loading:
		return
	if farm:
		if Vector2(farm.site.yard - column).length() <= FARM_FAR:
			return
		_close_farm()
	for site in generator.places.dungeons_near(generator, column, FARM_NEAR):
		if site.is_surface():
			_open_farm(site)
			return


func _open_farm(site: RegionPlaces.DungeonSite) -> void:
	var state := progress.dungeon_state(site.id, site.type.reset_time)
	farm = Farm.new()
	farm.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(farm)
	farm.setup_farm(site, generator.world_seed, combat_config, _player, generator, state["opened"], state["cleared"])
	farm.enemy_killed.connect(_on_enemy_killed)
	farm.chest_opened.connect(_on_chest_opened)
	farm.mimic_defeated.connect(_on_mimic_defeated)
	farm.boss_defeated.connect(_on_boss_defeated)
	farm.field_cleared.connect(_on_field_cleared)
	farm.boss_appeared.connect(_on_farm_boss)


func _close_farm() -> void:
	if farm == null:
		return
	if _hud.boss and _hud.boss.get_parent() == farm:
		_hud.boss = null
	farm.queue_free()
	farm = null
	_interaction = {}


## The dungeon whose loot is given now: the one the player is in, or the farm.
func _run() -> Dungeon:
	return dungeon if dungeon else farm


func _on_field_cleared(done: int, total: int) -> void:
	_banner.show_message(tr("FARM_FIELD_CLEARED") % [done, total],
		tr("FARM_GROUND_SHAKES") if done >= total else farm.site.display_name())
	Sfx.play(self, "gathered", null, -4.0)


func _on_farm_boss(enemy: Enemy) -> void:
	_hud.boss = enemy
	_banner.show_message(enemy.title(), farm.site.display_name())


## Shows the enchanters of the villages within sight.
func _update_enchanters(column: Vector2i, sight: float) -> void:
	var keep := {}
	for s in generator.places.sites_around(generator, column):
		if s.enchanter == Vector2i.MAX or Vector2(s.enchanter - column).length() > sight:
			continue
		keep[s.region] = true
		if not _enchanter_views.has(s.region):
			var view := EnchanterView.new()
			_shrines_root.add_child(view)
			view.setup(s.enchanter, s.capital_height, s.capital, generator.config.block_size)
			_enchanter_views[s.region] = view
	for region: Vector2i in _enchanter_views.keys():
		if not keep.has(region):
			_enchanter_views[region].queue_free()
			_enchanter_views.erase(region)


## The enchanter the player stands by, or null.
func near_enchanter() -> EnchanterView:
	for view: EnchanterView in _enchanter_views.values():
		if is_instance_valid(view) and view.global_position.distance_to(_player.global_position) <= ENCHANTER_REACH:
			return view
	return null


## The Talk button (or E) was pressed: talks to the enchanter, enters or leaves a dungeon, opens a chest.
func use_interaction() -> void:
	if loading or paused or dead:
		return
	match str(_interaction.get("kind", "")):
		"enchanter":
			open_enchanter()
		"enter":
			enter_dungeon(_interaction["site"])
		"exit", "rope":
			leave_dungeon()
		"chest":
			if _run() and is_instance_valid(_interaction["chest"]):
				_run().open_chest(_interaction["chest"])
		"sea":
			sea.use(_interaction["what"])
	_interaction = {}


## The dungeon whose door the player stands by, or null.
func near_dungeon_door() -> RegionPlaces.DungeonSite:
	var bs := generator.config.block_size
	var me := _player.global_position
	for site in generator.places.dungeons_near(generator, player_column(), 60.0):
		if site.is_surface():
			continue
		var door := Vector2((site.door().x + 0.5) * bs, (site.door().y + 0.5) * bs)
		if door.distance_to(Vector2(me.x, me.z)) <= DOOR_REACH:
			return site
	return null


## Goes into a dungeon: the surface is hidden, the inside built deep below, the player stands in its hall.
func enter_dungeon(site: RegionPlaces.DungeonSite) -> void:
	if dungeon or dead or loading:
		return
	sea.abandon()
	_close_farm()
	_stop_gathering()
	spawner.active = false
	spawner.clear_all()
	animals.active = false
	animals.clear_all()
	var state := progress.dungeon_state(site.id, site.type.reset_time)
	dungeon = Dungeon.new()
	dungeon.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(dungeon)
	dungeon.setup(site, generator.world_seed, combat_config, _player, state["opened"], state["cleared"],
		generator.config.block_size)
	dungeon.enemy_killed.connect(_on_enemy_killed)
	dungeon.chest_opened.connect(_on_chest_opened)
	dungeon.mimic_defeated.connect(_on_mimic_defeated)
	dungeon.boss_defeated.connect(_on_boss_defeated)
	_player.dungeon = dungeon.layout
	_player.velocity = Vector3.ZERO
	_player.global_position = dungeon.layout.world_at(dungeon.layout.start) + Vector3(0, 0.05, 0)
	_player.visual.rotation.y = 0.0
	_player.camera_rig.yaw = 0.0
	_set_underground(true)
	_hud.boss = dungeon.boss
	_banner.show_message(site.display_name(), tr("DUNGEON_LEVEL") % site.level)
	Sfx.play(self, "dungeon_enter", null, -4.0, 0.0)
	_update_hud()


## Back to the surface, in front of the dungeon's door.
func leave_dungeon() -> void:
	if dungeon == null:
		return
	var site := dungeon.site
	_close_dungeon()
	var bs := generator.config.block_size
	var spot := site.door() - site.dir * 3
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3((spot.x + 0.5) * bs, generator.height_at(spot.x, spot.y) * bs + 0.05, (spot.y + 0.5) * bs)
	var yaw := atan2(float(site.dir.x), float(site.dir.y))
	_player.visual.rotation.y = yaw
	_player.camera_rig.yaw = yaw
	spawner.active = not enemies_off and not dead
	animals.active = not enemies_off and not dead
	Sfx.play(self, "dungeon_enter", null, -6.0, 0.0)
	save_progress()
	_update_hud()


func _close_dungeon() -> void:
	if dungeon == null:
		return
	dungeon.queue_free()
	dungeon = null
	_player.dungeon = null
	_hud.boss = null
	_interaction = {}
	_set_underground(false)


## Hides the surface (land, sea, sun, plants, shrines) under ground and lights the dungeon its own way.
func _set_underground(under: bool) -> void:
	_terrain.visible = not under
	_water.visible = not under
	_sun.visible = not under
	gathering.visible = not under
	_critters.visible = not under
	_shrines_root.visible = not under
	sea.set_active(not under)
	sea.spawner.active = not under and not enemies_off
	_env.environment = _dungeon_env if under else _outdoor_env


func _make_dungeon_environment() -> Environment:
	var env := _env.environment.duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.015, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.55, 0.55)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.07, 0.05, 0.04)
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 48.0
	env.fog_depth_curve = 1.2
	env.fog_sun_scatter = 0.0
	return env


## The prompt inside a dungeon: the way out, the rope, a chest.
func _update_dungeon_prompt() -> void:
	_interaction = {} if dead or loading else dungeon.interaction_at(_player.global_position)
	match str(_interaction.get("kind", "")):
		"exit":
			_gather_prompt.show_talk("DUNGEON_WAY_OUT", "LEAVE")
		"rope":
			_gather_prompt.show_talk("DUNGEON_ROPE", "CLIMB")
		"chest":
			var chest: DungeonChest = _interaction["chest"]
			_gather_prompt.show_talk("CHEST_BOSS" if chest.boss else "CHEST", "OPEN")
		_:
			_gather_prompt.show_for(null)
			return
	if Input.is_action_just_pressed("interact"):
		use_interaction()


## The prompt on a farm by a chest (true when shown); tells the player when they reach the farm.
func _update_farm_prompt() -> bool:
	if not farm.announced and farm.has_player() and not farm.cleared:
		farm.announced = true
		_banner.show_message(farm.site.display_name(), tr("DUNGEON_LEVEL") % farm.level)
	if dead or loading:
		return false
	var found := farm.interaction_at(_player.global_position)
	if found.is_empty():
		return false
	_stop_gathering()
	_interaction = found
	var chest: DungeonChest = found["chest"]
	_gather_prompt.show_talk("CHEST_BOSS" if chest.boss else "CHEST", "OPEN")
	if Input.is_action_just_pressed("interact"):
		use_interaction()
	return true


func _on_chest_opened(chest: DungeonChest) -> void:
	var run := _run()
	var t := run.site.type
	var loot: Dictionary
	if chest.boss:
		loot = loot_roller.chest(run.level, t.boss_items, t.boss_rarity, t.boss_enchant, loot_rng, t.enchant_sets, t.set_share)
	else:
		loot = loot_roller.chest(run.level, loot_rng.randi_range(t.chest_items.x, t.chest_items.y), 0, t.chest_enchant, loot_rng, t.enchant_sets, t.set_share)
	var mats := {LootConfig.material_id(t.chest_material, loot_config.tier_of(run.level)): loot_rng.randi_range(2, 4)}
	var front := chest.global_basis * Vector3(0, 0, -1.0)
	drop_bag(loot["items"], chest.global_position + front, mats)
	if loot["enchant"]:
		find_enchant(loot["enchant"])
	progress.mark_chest_opened(run.site.id, chest.info.id)
	save_progress()


func _on_mimic_defeated(enemy: Enemy) -> void:
	var run := _run()
	var t := run.site.type
	var loot := loot_roller.chest(run.level, t.mimic_items, t.mimic_rarity, t.mimic_enchant, loot_rng, t.enchant_sets, t.set_share)
	drop_bag(loot["items"], enemy.global_position)
	if loot["enchant"]:
		find_enchant(loot["enchant"])
	progress.mark_chest_opened(run.site.id, Dungeon.mimic_chest(enemy))
	save_progress()


func _on_boss_defeated(_enemy: Enemy) -> void:
	var run := _run()
	progress.mark_dungeon_cleared(run.site.id)
	_hud.boss = null
	_banner.show_message(tr("DUNGEON_CLEARED"), run.site.display_name())
	Sfx.play(self, "level_up", null, -2.0, 0.0)
	save_progress()


## Opens the bag in the enchanter's mode (the Talk button next to them; anywhere in developer mode).
func open_enchanter() -> void:
	if loading or paused or dead or _map.is_open() or _inventory_screen.is_open():
		return
	_stop_gathering()
	_inventory_screen.open(true)
	_update_hud()


func discover_shrine(shrine: RegionPlaces.Shrine) -> void:
	if not progress.discover_shrine(shrine.id):
		return
	if _shrine_views.has(shrine.id):
		_shrine_views[shrine.id].set_discovered(true)
	_banner.show_message(tr("SHRINE_DISCOVERED"), shrine.display_name())
	Sfx.play(self, "shrine", null, -2.0, 0.0)
	save_progress()


## Fast travel: the player appears in front of a discovered shrine once the land there is built.
func travel_to(shrine: RegionPlaces.Shrine) -> void:
	if not progress.has_shrine(shrine.id) or dead:
		return
	if _map.is_open():
		_map.close()
	progress.set_last_shrine(shrine.id)
	_place_player(shrine.column + TRAVEL_OFFSET, "TRAVELING")


## Puts the player at a column (facing north) and waits for the land there to be built.
func _place_player(spot: Vector2i, loading_text: String) -> void:
	_close_dungeon()
	_close_farm()
	sea.abandon()
	var bs := generator.config.block_size
	spawner.active = false
	spawner.clear_all()
	animals.active = false
	animals.clear_all()
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3((spot.x + 0.5) * bs, generator.height_at(spot.x, spot.y) * bs + 0.05, (spot.y + 0.5) * bs)
	_player.visual.rotation.y = 0.0  # facing north, towards the shrine
	_player.camera_rig.yaw = 0.0
	_player.frozen = true
	loading = true
	_loading_text = loading_text
	_loading_label.text = tr(loading_text) % 0
	_loading_panel.show()
	_touch.release_all()
	_update_mouse()


# --- fighting ---

func _on_enemy_killed(enemy: Enemy) -> void:
	_gain_xp(enemy.type, enemy.level, enemy.global_position + Vector3(0, enemy.type.size + 1.6, 0), _drop_loot.bind(enemy))


## Experience for a defeated enemy, then its loot (drop), then the new level if there is one.
func _gain_xp(type: EnemyType, enemy_level: int, at: Vector3, drop: Callable, text_size := 0.9) -> void:
	var xp := combat_config.kill_xp(type, enemy_level, level.level)
	FloatingText.spawn(self, at, tr("COMBAT_XP") % xp, PlayerHud.XP, text_size)
	var gained := level.add_xp(xp)
	_character_dirty = true
	drop.call()
	if gained > 0:
		_player.combat.set_level(level.level, inventory)
		_banner.show_message(tr("LEVEL_UP"), tr("LEVEL_UP_SUB") % level.level)
		Sfx.play(self, "level_up", null, -1.0, 0.0)
		save_progress()


## An enemy of the sea went down: experience, and its loot floats on the water. The kraken leaves a boss's treasure.
func _on_foe_killed(foe: SeaFoe) -> void:
	_gain_xp(foe.type, foe.level, foe.global_position + Vector3(0, 5.0, 0), _drop_sea_loot.bind(foe), 1.9)


func _drop_sea_loot(foe: SeaFoe) -> void:
	var at := Vector3(foe.global_position.x, foe.water, foe.global_position.z)
	var mats := loot_roller.drop_materials(foe.type, foe.level, loot_rng)
	var items: Array[Item] = []
	var found: Enchant
	if foe is Kraken:
		var loot := loot_roller.chest(foe.level, KRAKEN_ITEMS, KRAKEN_RARITY, 1.0, loot_rng)
		items = loot["items"]
		found = loot["enchant"]
		_hud.sea_boss = null
		_banner.show_message(tr("SEA_KRAKEN_DEAD"), foe.title())
		Sfx.play(self, "level_up", null, -2.0, 0.0)
	else:
		items = loot_roller.drop(foe.type, foe.level, loot_rng)
		found = loot_roller.drop_enchant(foe.type, loot_rng)
	if not items.is_empty() or not mats.is_empty():
		drop_bag(items, at, mats).scale = Vector3.ONE * 2.2
	if found:
		find_enchant(found)


## The kraken's treasure: items, the lowest rarity of the best one (index in LootConfig.rarities).
const KRAKEN_ITEMS := 3
const KRAKEN_RARITY := 2


func _on_ship_boarded() -> void:
	_stop_gathering()
	_ship_hud.ship = sea.ship
	_touch.release_all()
	_touch.set_sailing(true)
	_banner.show_message(tr("SEA_SHIP"), tr("SEA_HOW_TOUCH" if Game.touch_controls() else "SEA_HOW_PC"))


func _on_ship_left() -> void:
	_ship_hud.ship = null
	_hud.sea_boss = null
	_touch.release_all()
	_touch.set_sailing(false)


func _on_ship_sank() -> void:
	_on_ship_left()
	_banner.show_message(tr("SEA_SUNK"), tr("SEA_SUNK_SUB"))


func _on_player_died() -> void:
	dead = true
	spawner.active = false
	var lost := level.lose_on_death()
	_character_dirty = true
	save_progress()
	_death_info.text = tr("DEATH_XP_LOST") % lost if lost > 0 else tr("DEATH_NO_XP_LOST")
	_respawn.text = tr("DEATH_RESPAWN_SHRINE") if _respawn_shrine() else tr("DEATH_RESPAWN_START")
	_touch.release_all()
	await get_tree().create_timer(DEATH_PANEL_DELAY, false).timeout
	if dead:
		_death_shown = true
		_update_hud()
		_respawn.grab_focus()


## The shrine the fallen player comes back to, or null (then: the start).
func _respawn_shrine() -> RegionPlaces.Shrine:
	if progress.last_shrine.is_empty() or not progress.has_shrine(progress.last_shrine):
		return null
	return generator.places.shrine_by_id(generator, progress.last_shrine)


## Back on the feet at the last shrine (or the start), with full health.
func respawn() -> void:
	if not dead:
		return
	dead = false
	_death_shown = false
	_player.combat.revive()
	var shrine := _respawn_shrine()
	var bs := generator.config.block_size
	var spot := shrine.column + TRAVEL_OFFSET if shrine else Vector2i(floori(_spawn_position.x / bs), floori(_spawn_position.z / bs))
	_place_player(spot, "RESPAWNING")
	_update_hud()


## Saves what was discovered and the character's experience, if anything new.
func save_progress() -> void:
	if progress != null and progress.is_dirty():
		Game.saves.save_progress(Game.world_id, Game.character_id, progress)
	if _character_dirty and not _character.is_empty():
		level.write_to(_character)
		_character["inventory"] = inventory.to_dict()
		Game.saves.save_character(_character)
		_character_dirty = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		set_paused(not paused)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and not loading:
		save_progress()
		if not _map.is_open():
			set_paused(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		save_progress()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		set_paused(not paused)
	elif event.is_action_pressed("inventory") and not paused and not loading and not dead and not _map.is_open():
		get_viewport().set_input_as_handled()
		if _inventory_screen.is_open():
			_inventory_screen.close()
		else:
			open_inventory()
	elif event.is_action_pressed("map") and not paused and not loading and not dead and not _inventory_screen.is_open():
		get_viewport().set_input_as_handled()
		if _map.is_open():
			_map.close()
		else:
			open_map()
	elif event is InputEventMouseButton and event.pressed and not paused and not _map.is_open():
		_update_mouse()  # clicking into the game takes the mouse back


func set_paused(value: bool) -> void:
	if loading and value:
		return
	if _map.is_open():
		_map.close()  # Esc / back on the map closes the map
		return
	if _inventory_screen.is_open():
		_inventory_screen.close()
		return
	if _dev_menu.is_open():
		_dev_menu.close()  # Esc / back in the developer menu goes back to the pause menu
		return
	if is_instance_valid(_options):
		return  # the options close themselves (Esc / back) and go back to the pause menu
	paused = value
	if value:
		save_progress()
	_update_hud()
	if value:
		_resume.grab_focus()


func open_map() -> void:
	if loading or paused or dead or dungeon or _map.is_open() or _inventory_screen.is_open():
		return
	reveal_around_player()
	_map.open()
	_update_hud()


func _on_map_closed() -> void:
	_update_hud()


func _update_hud() -> void:
	var map := _map.is_open() or _inventory_screen.is_open()
	get_tree().paused = paused or map
	_pause_panel.visible = paused and not _dev_menu.is_open() and not is_instance_valid(_options)
	_death_panel.visible = _death_shown and not paused and not map
	_menu_button.visible = not paused and not map
	if paused or map:
		_gather_prompt.hide()
	_bag_button.visible = not paused and not map
	_minimap.visible = not paused and not map and dungeon == null
	_hud.visible = not paused and not map
	_touch.visible = Game.touch_controls() and not paused and not map and not dead
	_touch.release_all()
	_update_mouse()


## On PC the mouse turns the camera while playing; it is freed for menus and the map.
func _update_mouse() -> void:
	var capture := not paused and not loading and not dead and not _map.is_open() and not _inventory_screen.is_open() \
		and not Game.touch_controls()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


# --- pause menu: options and saving ---

## The options screen opened from the pause menu (null when closed).
var _options: Control


func open_options() -> void:
	if not paused or is_instance_valid(_options):
		return
	_options = (load(Game.OPTIONS) as PackedScene).instantiate()
	_options.set("in_game", true)
	_options.connect("closed", _on_options_closed)
	_pause_panel.get_parent().add_child(_options)
	_update_hud()


## Settings changed in the options take effect at once (graphics, developer button); sound, language and
## the camera read them by themselves.
func _on_options_closed() -> void:
	_options = null
	_apply_quality()
	_developer.visible = Game.dev_mode()
	_update_hud()
	_options_button.grab_focus()


## Saves the character and the world now (the Save button); the button says so for a moment.
func save_now() -> void:
	_character_dirty = true
	save_progress()
	_save_button.text = "PAUSE_SAVED"
	_save_button.disabled = true
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(_save_button):
		_save_button.text = "PAUSE_SAVE"
		_save_button.disabled = false


# --- developer mode ---

func open_dev_menu() -> void:
	if not paused or not Game.dev_mode():
		return
	_dev_menu.open()
	_update_hud()


func player() -> Player:
	return _player


## The column the player stands in.
func player_column() -> Vector2i:
	var bs := generator.config.block_size
	return Vector2i(floori(_player.global_position.x / bs), floori(_player.global_position.z / bs))


## The character (level, bag) changed: saved with the next save.
func mark_character_changed() -> void:
	_character_dirty = true


## Redraws what was discovered on the minimap and the map.
func refresh_map() -> void:
	_minimap.mark_discovered()


## Closes the menus and takes the player to a column (developer mode).
func teleport(spot: Vector2i) -> void:
	if dead:
		return
	if _dev_menu.is_open():
		_dev_menu.hide()
	paused = false
	_update_hud()
	_place_player(spot, "TRAVELING")


## Developer mode: closes the menus and opens the enchanter's bag where the player stands.
func dev_open_enchanter() -> void:
	if _dev_menu.is_open():
		_dev_menu.hide()
	paused = false
	_update_hud()
	open_enchanter()


# --- gathering ---

## Gathers while the button (or E) is held next to a spot, standing still and not fighting.
func update_gathering(delta: float) -> void:
	if dungeon:
		_update_dungeon_prompt()
		return
	if _update_sea_prompt():
		return
	if farm and _update_farm_prompt():
		return
	var near: GatherNode = null
	if not dead and not loading:
		near = gathering.nearest(_player.global_position, GATHER_REACH)
	if near == null and not dead and not loading and near_enchanter():
		_stop_gathering()
		_interaction = {"kind": "enchanter"}
		_gather_prompt.show_talk("ENCHANTER")
		if Input.is_action_just_pressed("interact"):
			use_interaction()
		return
	var door := near_dungeon_door() if near == null and not dead and not loading else null
	if door:
		_stop_gathering()
		_interaction = {"kind": "enter", "site": door}
		_gather_prompt.show_talk(door.type.name_key, "ENTER")
		if Input.is_action_just_pressed("interact"):
			use_interaction()
		return
	_interaction = {}
	_gather_prompt.show_for(near)
	var holding := _gather_prompt.holding or Input.is_action_pressed("interact")
	var still := Vector2(_player.velocity.x, _player.velocity.z).length() < 0.6
	var free := _player.combat.state == PlayerCombat.State.READY
	if near == null or not holding or not still or not free:
		_stop_gathering()
		return
	if near != _gather_node:
		_gather_node = near
		_gather_t = 0.0
	var kind := near.spot.type.kind
	_player.combat.gather_action = "gather_" + kind
	_player.visual.set_tool(kind)
	var to := near.global_position - _player.global_position
	_player.visual.rotation.y = lerp_angle(_player.visual.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-12.0 * delta))
	var beat := 0.5 if kind == "herb" else 0.8
	var before := floori((_gather_t + 0.25) / beat)
	_gather_t += delta
	if floori((_gather_t + 0.25) / beat) != before:
		Sfx.play(self, "gather_" + kind, near.global_position + Vector3(0, 0.5, 0), -3.0, 0.12)
	_gather_prompt.progress = _gather_t / near.spot.type.gather_time
	if _gather_t >= near.spot.type.gather_time:
		var gained := gathering.gather(near, loot_rng)
		inventory.add_materials(gained)
		show_materials(gained)
		Sfx.play(self, "gathered", null, -4.0)
		_stop_gathering()


## The prompt by the sea: going on board, mooring, landing (true when the button is the sea's now).
func _update_sea_prompt() -> bool:
	if dead or loading:
		return false
	var what := sea.interaction()
	if what.is_empty():
		if sea.sailing():
			_interaction = {}
			_gather_prompt.show_for(null)
		return sea.sailing()
	_stop_gathering()
	if str(what["kind"]) == "wait":
		_interaction = {}
		_gather_prompt.show_note(tr("SEA_SHIP_BACK_IN") % int(what["seconds"]))
		return true
	_interaction = {"kind": "sea", "what": what}
	_gather_prompt.show_talk(what["key"], what["action"])
	if Input.is_action_just_pressed("interact"):
		use_interaction()
	return true


func _stop_gathering() -> void:
	_gather_node = null
	_gather_t = 0.0
	_gather_prompt.progress = 0.0
	if _player.combat.gather_action != "":
		_player.combat.gather_action = ""
		_player.visual.set_tool("")


# --- loot ---

func open_inventory() -> void:
	if loading or paused or dead or _map.is_open() or _inventory_screen.is_open():
		return
	_inventory_screen.open()
	_update_hud()


func _on_inventory_changed() -> void:
	_player.combat.set_stats(PlayerStats.compute(level.level, inventory, combat_config))
	_player.visual.set_equipment(inventory)
	_character_dirty = true


## A defeated enemy may leave a bag with items at its feet.
func _drop_loot(enemy: Enemy) -> void:
	var items := loot_roller.drop(enemy.type, enemy.level, loot_rng)
	var mats := loot_roller.drop_materials(enemy.type, enemy.level, loot_rng)
	if not items.is_empty() or not mats.is_empty():
		drop_bag(items, enemy.global_position, mats)
	var found: Enchant
	var run := _run()
	if run and enemy.get_parent() == run:
		found = loot_roller.drop_enchant(enemy.type, loot_rng, run.site.type.enchant_sets, run.site.type.set_share)
	else:
		found = loot_roller.drop_enchant(enemy.type, loot_rng)
	if found:
		find_enchant(found)


## An enchant joins the collection (a copy raises its level): a banner says what happened.
func find_enchant(e: Enchant) -> void:
	var before := inventory.enchant_level(e.id)
	var after := inventory.add_enchant(e.id)
	var title := tr(e.name_key) + " " + Enchant.roman(after)
	if before == 0:
		_banner.show_message(tr("ENCHANT_FOUND"), title)
	elif after > before:
		_banner.show_message(tr("ENCHANT_LEVEL_UP"), title)
	else:
		var copies := inventory.enchant_copies(e.id)
		_banner.show_message(tr("ENCHANT_COPY") % [copies.x, copies.y] if after < Enchant.MAX_LEVEL
			else tr("ENCHANT_MAXED"), title)
	Sfx.play(self, "legend", null, -4.0)
	_character_dirty = true
	save_progress()


func drop_bag(items: Array[Item], at: Vector3, mats := {}) -> LootBag:
	var bag := LootBag.create(items, loot_config, mats)
	_loot_root.add_child(bag)
	bag.global_position = at
	return bag


func loot_bags() -> Array[LootBag]:
	var result: Array[LootBag] = []
	for child in _loot_root.get_children():
		if child is LootBag and not child.is_queued_for_deletion():
			result.append(child)
	return result


## Picks up the bags the player walked up to and forgets the ones left far behind.
func update_loot() -> void:
	if dead:
		return
	var me := _player.global_position
	for bag in loot_bags():
		var d := bag.global_position.distance_to(me)
		if d > LOOT_FORGET:
			bag.queue_free()
		elif d <= (LOOT_SHIP_DISTANCE if sea.sailing() else LOOT_PICKUP_DISTANCE) and absf(bag.global_position.y - me.y) < (4.0 if sea.sailing() else 2.0):
			_pick_up(bag)


func _pick_up(bag: LootBag) -> void:
	var height := 2.2
	var got := not bag.materials.is_empty()
	if got:
		height = show_materials(bag.materials, height)
		inventory.add_materials(bag.materials)
		bag.materials = {}
	var left: Array[Item] = []
	for item in bag.items:
		if inventory.add(item):
			got = true
			FloatingText.spawn(self, _player.global_position + Vector3(0, height, 0), item.display_name(), item.rarity.color, 0.8)
			height += 0.35
		else:
			left.append(item)
	if got:
		Sfx.play(self, "pickup", null, -3.0)
	if left.is_empty():
		bag.queue_free()
		_character_dirty = true
		save_progress()
		return
	bag.items = left
	if _bag_full_shown <= 0.0:
		_bag_full_shown = 3.0
		FloatingText.spawn(self, _player.global_position + Vector3(0, height, 0), tr("LOOT_BAG_FULL"), Color(1.0, 0.45, 0.35), 0.8)


## Shows "+2 Copper"-like lines over the player; returns the height for the next line.
func show_materials(mats: Dictionary, height := 2.2) -> float:
	for id: String in mats:
		FloatingText.spawn(self, _player.global_position + Vector3(0, height, 0),
			tr("GATHER_GAINED") % [int(mats[id]), tr(LootConfig.material_key(id))], MATERIAL_TEXT, 0.8)
		height += 0.35
	return height


func quit_to_menu() -> void:
	save_progress()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.change_scene(Game.MAIN_MENU)
