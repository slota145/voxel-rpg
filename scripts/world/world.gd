extends Node3D
## The world: terrain from the world seed around the player, the sea, sky and sun, the HUD
## (touch controls, minimap, pause, loading). Esc / the Android back button / the Menu button pause the game;
## M / gamepad Back / tapping the minimap open the 3D map (which pauses the game too).
## Shrines near the player stand in the world as ShrineViews; walking up to one discovers it, and the map can
## take the player to any discovered shrine (fast travel).
## What the character discovers here is saved per world and character (SaveStore.save_progress).

const WATER_COLOR := Color(0.18, 0.45, 0.78, 0.78)
## Sky colour at the horizon: distant terrain fades into it.
const HORIZON_COLOR := Color(0.72, 0.85, 0.98)
## Columns around the player that get discovered (120 columns = 60 m).
const REVEAL_RADIUS := 120.0
const REVEAL_INTERVAL := 0.25
## Seconds between saves of newly discovered places.
const AUTOSAVE_INTERVAL := 20.0
## Walking this close (metres) to a shrine discovers it.
const SHRINE_DISCOVER_DISTANCE := 8.0
## Where the player lands after fast travel: this many columns south of the shrine (in front of it).
const TRAVEL_OFFSET := Vector2i(0, 5)

var generator: TerrainGenerator
var loading := true
var paused := false
var progress: WorldProgress
var exploration: ExplorationMap
## The region the player is in (WorldRegions id).
var current_region := Vector2i(1 << 30, 0)

var _reveal_timer := 0.0
var _save_timer := 0.0
var _shrine_views: Dictionary = {}  # shrine id -> ShrineView
var _shrine_tick := 0
var _loading_text := "LOADING_WORLD"
var _shrines_root := Node3D.new()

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


func _ready() -> void:
	var world := Game.world()
	generator = TerrainGenerator.new(SaveStore.world_seed(world))
	var bs := generator.config.block_size
	var spawn := generator.find_spawn()
	_player.generator = generator
	_player.spawn_point = Vector3((spawn.x + 0.5) * bs, generator.height_at(spawn.x, spawn.y) * bs + 0.05, (spawn.y + 0.5) * bs)
	_player.global_position = _player.spawn_point
	_terrain.generator = generator
	_terrain.target = _player
	_water.position.y = _player.water_height()
	_apply_quality()
	progress = Game.saves.load_progress(Game.world_id, Game.character_id)
	exploration = progress.exploration
	_shrines_root.name = "Shrines"
	_shrines_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_shrines_root)
	_minimap.generator = generator
	_minimap.exploration = exploration
	_minimap.target = _player
	_minimap.open_requested.connect(open_map)
	_map.generator = generator
	_map.exploration = exploration
	_map.progress = progress
	_map.travel_requested.connect(travel_to)
	_map.target = _player
	_map.closed.connect(_on_map_closed)
	_map.use_touch_hint(Game.touch_controls())

	_touch.visible = Game.touch_controls()
	_touch.input = _player.input
	_touch.blockers = [_menu_button, _minimap]
	_controls_hint.text = "CONTROLS_TOUCH" if Game.touch_controls() else "CONTROLS_PC"
	_menu_button.pressed.connect(set_paused.bind(true))
	_resume.pressed.connect(set_paused.bind(false))
	_quit.pressed.connect(quit_to_menu)
	_pause_panel.hide()
	_loading_panel.show()


func _apply_quality() -> void:
	var preset: Dictionary = Game.QUALITY[Game.quality()]
	var view: float = preset.view
	_terrain.view_distance = view
	_sun.shadow_enabled = preset.shadows
	var env := _env.environment
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HORIZON_COLOR
	env.fog_depth_begin = view * 0.55
	env.fog_depth_end = view * 0.95
	env.fog_sky_affect = 0.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(view * 2.5, view * 2.5)
	var water := StandardMaterial3D.new()
	water.albedo_color = WATER_COLOR
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.15
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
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
			_loading_panel.hide()
			reveal_around_player()
			update_shrines()
			_update_mouse()
		return
	if get_tree().paused:
		return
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
		if progress.has_shrine(shrine.id):
			minimap_shrines.append(shrine)
		elif Vector2(shrine.column - column).length() * bs <= SHRINE_DISCOVER_DISTANCE:
			discover_shrine(shrine)
			minimap_shrines.append(shrine)
	for id: String in _shrine_views.keys():
		if not keep.has(id):
			_shrine_views[id].queue_free()
			_shrine_views.erase(id)
	_minimap.shrines = minimap_shrines


func discover_shrine(shrine: RegionPlaces.Shrine) -> void:
	if not progress.discover_shrine(shrine.id):
		return
	if _shrine_views.has(shrine.id):
		_shrine_views[shrine.id].set_discovered(true)
	_banner.show_message(tr("SHRINE_DISCOVERED"), shrine.display_name())
	save_progress()


## Fast travel: the player appears in front of a discovered shrine once the land there is built.
func travel_to(shrine: RegionPlaces.Shrine) -> void:
	if not progress.has_shrine(shrine.id):
		return
	if _map.is_open():
		_map.close()
	var bs := generator.config.block_size
	var spot := shrine.column + TRAVEL_OFFSET
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3((spot.x + 0.5) * bs, generator.height_at(spot.x, spot.y) * bs + 0.05, (spot.y + 0.5) * bs)
	_player.visual.rotation.y = 0.0  # facing north, towards the shrine
	_player.camera_rig.yaw = 0.0
	_player.frozen = true
	loading = true
	_loading_text = "TRAVELING"
	_loading_label.text = tr("TRAVELING") % 0
	_loading_panel.show()
	_touch.release_all()
	_update_mouse()


## Saves what was discovered, if anything new.
func save_progress() -> void:
	if progress != null and progress.is_dirty():
		Game.saves.save_progress(Game.world_id, Game.character_id, progress)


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
	elif event.is_action_pressed("map") and not paused and not loading:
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
	paused = value
	if value:
		save_progress()
	_update_hud()
	if value:
		_resume.grab_focus()


func open_map() -> void:
	if loading or paused or _map.is_open():
		return
	reveal_around_player()
	_map.open()
	_update_hud()


func _on_map_closed() -> void:
	_update_hud()


func _update_hud() -> void:
	var map := _map.is_open()
	get_tree().paused = paused or map
	_pause_panel.visible = paused
	_menu_button.visible = not paused and not map
	_minimap.visible = not paused and not map
	_touch.visible = Game.touch_controls() and not paused and not map
	_touch.release_all()
	_update_mouse()


## On PC the mouse turns the camera while playing; it is freed for menus and the map.
func _update_mouse() -> void:
	var capture := not paused and not loading and not _map.is_open() and not Game.touch_controls()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


func quit_to_menu() -> void:
	save_progress()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.change_scene(Game.MAIN_MENU)
