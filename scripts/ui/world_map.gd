class_name WorldMap
extends Control
## The big 3D map (GDD 12): the discovered land as a block model on a dark table, seen by an orbiting camera.
## One finger / left mouse drags the map, two fingers or the mouse wheel zoom, two fingers twisting or the right
## mouse turn it; buttons turn it, centre it on the player and close it. Keys/gamepad: move actions pan.
## The model is built by MapMesher on a worker thread each time the map opens.

signal closed

## Cells per side of the model, centred on the player (one cell = 8 m).
const MAP_CELLS := 160
const MIN_DISTANCE := 12.0
const MAX_DISTANCE := 160.0
const PITCH := deg_to_rad(-55.0)
const TURN_STEP := PI / 4.0
## Map units per second when panning with keys.
const KEY_PAN_SPEED := 40.0
const BACKGROUND := Color(0.07, 0.09, 0.16)
const MARKER := Color(1.0, 0.82, 0.32)

var generator: TerrainGenerator
var exploration: ExplorationMap
var target: Player

var yaw := 0.0
var distance := 60.0
## Point the camera looks at, in map units.
var focus := Vector3.ZERO

var _first_cell := Vector2i.ZERO
var _task := -1
var _result: Dictionary = {}
var _touches: Dictionary = {}  # touch index -> position
var _right_drag := false

var _viewport: SubViewport
var _camera: Camera3D
var _model: MeshInstance3D
var _marker: MeshInstance3D
var _labels: Node3D
var _loading: Label
var _buttons: Array[Button] = []
var _hint: Label
var close_button: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = BACKGROUND
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_viewport)
	_build_scene()

	_loading = Label.new()
	_loading.text = "MAP_LOADING"
	_loading.theme_type_variation = &"HeaderLabel"
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loading)

	# darker strips behind the title, the buttons and the hint
	for strip: Array in [[Control.PRESET_TOP_WIDE, 0.0, 112.0], [Control.PRESET_BOTTOM_WIDE, -64.0, 0.0]]:
		var shade := ColorRect.new()
		shade.color = Color(BACKGROUND, 0.7)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(strip[0])
		shade.offset_top = strip[1]
		shade.offset_bottom = strip[2]
		add_child(shade)

	var hint := Label.new()
	_hint = hint
	hint.text = "MAP_HINT_PC"
	hint.theme_type_variation = &"MutedLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -64.0
	hint.offset_bottom = 0.0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

	var title := Label.new()
	title.text = "MAP_TITLE"
	title.theme_type_variation = &"HeaderLabel"
	title.position = Vector2(32, 24)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.position = Vector2(-24, 24)
	add_child(bar)
	_add_button(bar, "MAP_TURN_LEFT", turn.bind(-TURN_STEP))
	_add_button(bar, "MAP_TURN_RIGHT", turn.bind(TURN_STEP))
	_add_button(bar, "MAP_CENTER", center_on_player)
	close_button = _add_button(bar, "MAP_CLOSE", close)
	hide()


func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKGROUND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-35), 0)  # light from the north-west, like the minimap
	_viewport.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.far = 1000.0
	_viewport.add_child(_camera)

	_model = MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.9
	_model.material_override = material
	_viewport.add_child(_model)

	_marker = MeshInstance3D.new()
	var arrow := PrismMesh.new()
	arrow.size = Vector3(2.4, 3.2, 0.8)
	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = MARKER
	marker_material.emission_enabled = true
	marker_material.emission = MARKER
	marker_material.emission_energy_multiplier = 0.4
	arrow.material = marker_material
	_marker.mesh = arrow
	_viewport.add_child(_marker)
	_labels = Node3D.new()
	_viewport.add_child(_labels)


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	parent.add_child(b)
	_buttons.append(b)
	return b


## Shows the hint for touch screens instead of mouse and keys.
func use_touch_hint(touch: bool) -> void:
	_hint.text = "MAP_HINT_TOUCH" if touch else "MAP_HINT_PC"


func is_open() -> bool:
	return visible


func is_built() -> bool:
	return _task == -1 and visible and not _loading.visible


func cells_drawn() -> int:
	return int(_result.get("cells", 0))


func open() -> void:
	if visible:
		return
	show()
	_touches.clear()
	_right_drag = false
	_loading.show()
	_model.mesh = null
	for label in _labels.get_children():
		label.queue_free()
	_marker.hide()
	var me := ExplorationMap.cell_of(_player_column())
	_first_cell = me - Vector2i(MAP_CELLS / 2, MAP_CELLS / 2)
	var gen := generator
	var map := exploration
	var first := _first_cell
	_task = WorkerThreadPool.add_task(func() -> void: _result = MapMesher.build(gen, map, first, MAP_CELLS),
		false, "world map")
	yaw = 0.0
	center_on_player()
	close_button.grab_focus()


func close() -> void:
	if not visible:
		return
	_finish_task()
	hide()
	closed.emit()


func turn(angle: float) -> void:
	yaw = wrapf(yaw + angle, -PI, PI)
	_place_camera()


func center_on_player() -> void:
	focus = _player_map_position()
	_place_camera()


func _exit_tree() -> void:
	_finish_task()


func _finish_task() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(delta: float) -> void:
	if not visible:
		return
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		_finish_task()
		_show_model()
	var pan := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if pan != Vector2.ZERO:
		_pan(pan * KEY_PAN_SPEED * delta * distance / 60.0)


func _show_model() -> void:
	_loading.hide()
	var arrays: Array = _result.get("arrays", [])
	if not arrays.is_empty():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_model.mesh = mesh
	_marker.show()
	_add_region_labels(_result.get("regions", {}))
	var pos := _player_map_position()
	_marker.position = pos + Vector3(0, 2.6, 0)
	# the prism's tip points up (+Y); lay it flat so the tip points where the player faces
	var facing := target.visual.rotation.y if target else 0.0
	_marker.basis = Basis(Vector3.UP, facing) * Basis(Vector3.RIGHT, -PI / 2.0)


## Name and levels of each discovered region, floating over the middle of its discovered part.
func _add_region_labels(regions: Dictionary) -> void:
	for id: Vector2i in regions:
		var sum: Vector4 = regions[id]
		if sum.w < 4:
			continue  # just a corner seen: no label
		var region := generator.regions.region(id)
		var label := Label3D.new()
		label.text = "%s\n%s" % [region.display_name(), tr("REGION_LEVELS") % [region.level_min, region.level_max]]
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.pixel_size = 0.0012
		label.font_size = 30
		label.outline_size = 10
		label.modulate = MARKER
		label.outline_modulate = Color(BACKGROUND, 0.9)
		label.no_depth_test = true
		label.position = Vector3(sum.x / sum.w, sum.y / sum.w + 6.0, sum.z / sum.w)
		_labels.add_child(label)


## Labels shown on the map (for tests).
func region_labels() -> Array[String]:
	var result: Array[String] = []
	for label: Label3D in _labels.get_children():
		if not label.is_queued_for_deletion():
			result.append(label.text)
	return result


func _player_column() -> Vector2i:
	if target == null or generator == null:
		return Vector2i.ZERO
	var bs := generator.config.block_size
	return Vector2i(floori(target.global_position.x / bs), floori(target.global_position.z / bs))


func _player_map_position() -> Vector3:
	if target == null or generator == null:
		return Vector3.ZERO
	var column := Vector2(target.global_position.x, target.global_position.z) / generator.config.block_size
	var p := column / ExplorationMap.CELL - Vector2(_first_cell)
	var h := MapMesher.height_units(generator, maxi(generator.height_at(int(column.x), int(column.y)),
		generator.config.sea_level))
	return Vector3(p.x, h, p.y)


func _place_camera() -> void:
	distance = clampf(distance, MIN_DISTANCE, MAX_DISTANCE)
	focus.x = clampf(focus.x, 0.0, MAP_CELLS)
	focus.z = clampf(focus.z, 0.0, MAP_CELLS)
	var offset := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PITCH) * Vector3(0, 0, distance)
	_camera.position = focus + offset
	_camera.look_at(focus, Vector3.UP)


## Moves the map by a screen-space amount in map units (x right, y down on screen).
func _pan(amount: Vector2) -> void:
	focus += Basis(Vector3.UP, yaw) * Vector3(amount.x, 0, amount.y)
	_place_camera()


## Map units per screen pixel at the focus point.
func _units_per_pixel() -> float:
	var h := maxf(size.y, 1.0)
	return 2.0 * distance * tan(deg_to_rad(_camera.fov) / 2.0) / h


func _on_button(pos: Vector2) -> bool:
	for b in _buttons:
		if b.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not _on_button(event.position):
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() == 1:
			_pan(-event.relative * _units_per_pixel())
		else:
			_two_finger_drag(event.index, event.position)
		_touches[event.index] = event.position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom(1.0 / 1.15)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom(1.15)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_right_drag = mb.pressed
	elif event is InputEventMouseMotion and _right_drag:
		turn(-event.relative.x * 0.008)
	elif event is InputEventMagnifyGesture:
		zoom(1.0 / event.factor)


func zoom(factor: float) -> void:
	distance *= factor
	_place_camera()


func _two_finger_drag(index: int, pos: Vector2) -> void:
	var other := -1
	for i: int in _touches:
		if i != index:
			other = i
			break
	if other == -1:
		return
	var anchor: Vector2 = _touches[other]
	var before: Vector2 = _touches[index] - anchor
	var after := pos - anchor
	if before.length() < 1.0 or after.length() < 1.0:
		return
	zoom(before.length() / after.length())
	turn(before.angle_to(after))
