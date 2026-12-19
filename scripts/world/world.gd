extends Node3D
## The world: terrain from the world seed around the player, the sea, sky and sun, the HUD
## (touch controls, pause, loading). Esc / the Android back button / the Menu button pause the game.

const WATER_COLOR := Color(0.18, 0.45, 0.78, 0.78)
## Sky colour at the horizon: distant terrain fades into it.
const HORIZON_COLOR := Color(0.72, 0.85, 0.98)

var generator: TerrainGenerator
var loading := true
var paused := false

@onready var _env: WorldEnvironment = %Environment
@onready var _sun: DirectionalLight3D = %Sun
@onready var _terrain: TerrainStreamer = %Terrain
@onready var _water: MeshInstance3D = %Water
@onready var _player: Player = %Player
@onready var _touch: TouchControls = %TouchControls
@onready var _menu_button: Button = %MenuButton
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

	_touch.visible = Game.touch_controls()
	_touch.input = _player.input
	_touch.blockers = [_menu_button]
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


func _process(_delta: float) -> void:
	_water.position.x = snappedf(_player.global_position.x, 32.0)
	_water.position.z = snappedf(_player.global_position.z, 32.0)
	if loading:
		_loading_label.text = tr("LOADING_WORLD") % _terrain.shown_count()
		if _terrain.is_ready_at(_player.global_position):
			loading = false
			_player.frozen = false
			_loading_panel.hide()
			_update_mouse()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		set_paused(not paused)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and not loading:
		set_paused(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		set_paused(not paused)
	elif event is InputEventMouseButton and event.pressed and not paused:
		_update_mouse()  # clicking into the game takes the mouse back


func set_paused(value: bool) -> void:
	if loading and value:
		return
	paused = value
	get_tree().paused = value
	_pause_panel.visible = value
	_menu_button.visible = not value
	_touch.visible = Game.touch_controls() and not value
	_touch.release_all()
	if value:
		_resume.grab_focus()
	_update_mouse()


## On PC the mouse turns the camera while playing; it is freed for menus.
func _update_mouse() -> void:
	var capture := not paused and not loading and not Game.touch_controls()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


func quit_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.change_scene(Game.MAIN_MENU)
