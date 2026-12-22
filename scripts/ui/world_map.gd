class_name WorldMap
extends Control
## The big 3D map (GDD 12): the discovered land as a block model on a dark table, seen by an orbiting camera.
## One finger / left mouse drags the map, two fingers or the mouse wheel zoom, two fingers twisting or the right
## mouse turn it; buttons turn it, centre it on the player and close it. Keys/gamepad: move actions pan.
## The model is built by MapMesher on a worker thread each time the map opens.

signal closed
## The player chose to travel to a discovered shrine.
signal travel_requested(shrine: RegionPlaces.Shrine)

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
const SHRINE := Color(0.45, 0.95, 1.0)
const DUNGEON := Color(0.95, 0.3, 0.22)
const DUNGEON_CLEARED := Color(0.55, 0.55, 0.58)
## A tap that moved less than this (pixels) selects; more is a drag.
const TAP_SLOP := 14.0
## Taps this close (pixels) to a shrine marker select it.
const PICK_DISTANCE := 56.0

var generator: TerrainGenerator
var exploration: ExplorationMap
var target: Player
## Discovered shrines come from here.
var progress: WorldProgress
## The shrine picked on the map or in the list (null when none).
var selected: RegionPlaces.Shrine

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
var _markers: Array = []  # [shrine, MeshInstance3D]
var _tap_start: Dictionary = {}  # touch index -> where it started
var _selection: PanelContainer
var _selection_name: Label
var _travel_button: Button
var _list: PanelContainer
var _list_rows: VBoxContainer
var _shrine_material := StandardMaterial3D.new()
var _dungeons: Array = []  # [DungeonSite, Node3D]
## Harbours on the coasts (set by World), and their markers.
var harbors: Harbors
var _harbor_markers: Array = []  # [Harbor, Node3D]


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

	# (no title: the buttons need the room on narrow screens)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.position = Vector2(-24, 24)
	add_child(bar)
	_add_button(bar, "MAP_TURN_LEFT", turn.bind(-TURN_STEP))
	_add_button(bar, "MAP_TURN_RIGHT", turn.bind(TURN_STEP))
	_add_button(bar, "MAP_CENTER", center_on_player)
	_add_button(bar, "MAP_SHRINES", show_list)
	close_button = _add_button(bar, "MAP_CLOSE", close)
	_build_selection()
	_build_list()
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
	for pair: Array in _markers:
		pair[1].queue_free()
	_markers.clear()
	for pair: Array in _dungeons:
		pair[1].queue_free()
	_dungeons.clear()
	for pair: Array in _harbor_markers:
		pair[1].queue_free()
	_harbor_markers.clear()
	_tap_start.clear()
	select(null)
	_list.hide()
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
	_add_shrine_markers()
	_add_dungeon_markers(_result.get("regions", {}))
	_add_harbor_markers()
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
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return true
	for panel: Control in [_selection, _list]:
		if panel.visible and panel.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not _on_button(event.position):
			_touches[event.index] = event.position
			_tap_start[event.index] = event.position
		else:
			if not event.pressed and _tap_start.has(event.index) and _touches.size() == 1 \
					and event.position.distance_to(_tap_start[event.index]) < TAP_SLOP:
				_tap(event.position)
			_touches.erase(event.index)
			_tap_start.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() > 1 or event.position.distance_to(_tap_start.get(event.index, event.position)) >= TAP_SLOP:
			_tap_start.erase(event.index)  # a drag, not a tap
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


# --- shrines and fast travel ---

func _build_selection() -> void:
	_selection = PanelContainer.new()
	_selection.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_selection.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_selection.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_selection.position.y -= 80
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	_selection.add_child(rows)
	_selection_name = Label.new()
	_selection_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selection_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	rows.add_child(_selection_name)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(line)
	_travel_button = _add_button(line, "MAP_TRAVEL", func() -> void: travel_requested.emit(selected))
	_add_button(line, "MAP_CANCEL", select.bind(null))
	add_child(_selection)
	_selection.hide()


func _build_list() -> void:
	_list = PanelContainer.new()
	_list.custom_minimum_size = Vector2(560, 0)
	_list.set_anchors_preset(Control.PRESET_CENTER)
	_list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_list.grow_vertical = Control.GROW_DIRECTION_BOTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	_list.add_child(rows)
	var title := Label.new()
	title.text = "MAP_SHRINES"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	_list_rows = VBoxContainer.new()
	_list_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_rows)
	_add_button(rows, "MAP_CANCEL", _list.hide)
	add_child(_list)
	_list.hide()


## Discovered shrines, nearest first.
func discovered_shrines() -> Array[RegionPlaces.Shrine]:
	var result: Array[RegionPlaces.Shrine] = []
	if progress == null:
		return result
	for id: String in progress.shrines:
		var shrine := generator.places.shrine_by_id(generator, id)
		if shrine:
			result.append(shrine)
	var me := _player_column()
	result.sort_custom(func(a: RegionPlaces.Shrine, b: RegionPlaces.Shrine) -> bool:
		return Vector2(a.column - me).length() < Vector2(b.column - me).length())
	return result


## Opens the list of discovered shrines.
func show_list() -> void:
	select(null)
	for child in _list_rows.get_children():
		child.queue_free()
	var shrines := discovered_shrines()
	if shrines.is_empty():
		var none := Label.new()
		none.text = "MAP_NO_SHRINES"
		none.theme_type_variation = &"MutedLabel"
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list_rows.add_child(none)
	var me := _player_column()
	for shrine in shrines:
		var km := Vector2(shrine.column - me).length() * generator.config.block_size / 1000.0
		var row := Button.new()
		var distance := "%.1f" % km
		if TranslationServer.get_locale().begins_with("pl"):
			distance = distance.replace(".", ",")
		row.text = tr("MAP_SHRINE_ROW") % [shrine.display_name(), distance]
		row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		row.custom_minimum_size = Vector2(0, 60)
		row.pressed.connect(func() -> void:
			_list.hide()
			select(shrine))
		_list_rows.add_child(row)
	_list.show()
	if not shrines.is_empty():
		(_list_rows.get_child(0) as Control).grab_focus.call_deferred()


## Picks a shrine (null: none): shows its name and the travel button, highlights its marker.
func select(shrine: RegionPlaces.Shrine) -> void:
	selected = shrine
	_selection.visible = shrine != null
	for pair: Array in _markers:
		var marker: MeshInstance3D = pair[1]
		marker.scale = Vector3.ONE * (1.8 if pair[0] == shrine else 1.0)
	if shrine:
		_selection_name.text = shrine.display_name()
		_travel_button.grab_focus.call_deferred()
		var spot := _map_position(shrine.column, shrine.height)
		if spot.x >= 0 and spot.z >= 0 and spot.x <= MAP_CELLS and spot.z <= MAP_CELLS:
			focus = spot
			_place_camera()


## Screen positions of shrine markers (for tests and picking).
func marker_screen_position(shrine_id: String) -> Vector2:
	for pair: Array in _markers:
		if pair[0].id == shrine_id:
			return _camera.unproject_position(pair[1].global_position)
	return Vector2(-1, -1)


func _tap(pos: Vector2) -> void:
	var best: RegionPlaces.Shrine = null
	var best_d := PICK_DISTANCE
	for pair: Array in _markers:
		var marker: MeshInstance3D = pair[1]
		if _camera.is_position_behind(marker.global_position):
			continue
		var d := _camera.unproject_position(marker.global_position).distance_to(pos)
		if d < best_d:
			best_d = d
			best = pair[0]
	if best:
		select(best)


func _add_shrine_markers() -> void:
	_shrine_material.albedo_color = SHRINE
	_shrine_material.emission_enabled = true
	_shrine_material.emission = SHRINE
	_shrine_material.emission_energy_multiplier = 0.8
	for shrine in discovered_shrines():
		var spot := _map_position(shrine.column, shrine.height)
		if spot.x < 0 or spot.z < 0 or spot.x > MAP_CELLS or spot.z > MAP_CELLS:
			continue
		var marker := MeshInstance3D.new()
		var gem := BoxMesh.new()
		gem.size = Vector3(1.3, 1.3, 1.3)
		gem.material = _shrine_material
		marker.mesh = gem
		marker.position = spot + Vector3(0, 2.2, 0)
		marker.rotation = Vector3(deg_to_rad(45), deg_to_rad(20), deg_to_rad(35))
		_viewport.add_child(marker)
		_markers.append([shrine, marker])


## A gate of blocks with the name and level over each dungeon entrance on discovered land
## (grey while it stays cleared).
func _add_dungeon_markers(regions: Dictionary) -> void:
	for id: Vector2i in regions:
		for site in generator.places.sites(generator, id).dungeons:
			if not exploration.is_discovered(ExplorationMap.cell_of(site.yard)):
				continue
			var spot := _map_position(site.door(), site.height)
			if spot.x < 0 or spot.z < 0 or spot.x > MAP_CELLS or spot.z > MAP_CELLS:
				continue
			var cleared: bool = progress != null and progress.dungeon_state(site.id, site.type.reset_time)["cleared"]
			var color := DUNGEON_CLEARED if cleared else DUNGEON
			var material := StandardMaterial3D.new()
			material.albedo_color = color
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = 0.5
			var gate := Node3D.new()
			# floats over the hill it is dug into, like the shrine gems
			gate.position = spot + Vector3(0, 2.0, 0)
			gate.scale = Vector3.ONE * 1.5
			gate.rotation.y = atan2(float(site.dir.x), float(site.dir.y))
			for part: AABB in [AABB(Vector3(-0.9, 0, -0.3), Vector3(0.5, 1.8, 0.6)),
					AABB(Vector3(0.4, 0, -0.3), Vector3(0.5, 1.8, 0.6)),
					AABB(Vector3(-1.1, 1.8, -0.35), Vector3(2.2, 0.55, 0.7))]:
				var block := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = part.size
				box.material = material
				block.mesh = box
				block.position = part.position + part.size / 2.0
				gate.add_child(block)
			var label := Label3D.new()
			var level := tr("DUNGEON_LEVEL") % site.level
			if cleared:
				level += " · " + tr("MAP_DUNGEON_CLEARED")
			label.text = "%s\n%s" % [site.display_name(), level]
			label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.fixed_size = true
			label.pixel_size = 0.0009
			label.font_size = 26
			label.outline_size = 8
			label.modulate = color.lightened(0.55)
			label.outline_modulate = Color(BACKGROUND, 0.9)
			label.no_depth_test = true
			label.position = Vector3(0, 3.2, 0)
			gate.add_child(label)
			_viewport.add_child(gate)
			_dungeons.append([site, gate])


## A little ship of blocks with a name over each harbour on discovered land.
func _add_harbor_markers() -> void:
	if harbors == null:
		return
	var middle := Vector2i((Vector2(_first_cell) + Vector2.ONE * MAP_CELLS * 0.5) * ExplorationMap.CELL)
	for h in harbors.near(middle, MAP_CELLS * ExplorationMap.CELL * 0.75):
		if not exploration.is_discovered(ExplorationMap.cell_of(h.shore)):
			continue
		var spot := _map_position(h.column(), generator.config.sea_level)
		if spot.x < 0 or spot.z < 0 or spot.x > MAP_CELLS or spot.z > MAP_CELLS:
			continue
		var b := BoxMeshBuilder.new()
		b.box(Vector3(1.0, 0.6, 2.2), Vector3(0, 0.3, 0), Color(0.6, 0.38, 0.22))
		b.box(Vector3(0.6, 0.6, 0.6), Vector3(0, 0.36, -1.3), Color(0.6, 0.38, 0.22))
		b.box(Vector3(0.16, 2.4, 0.16), Vector3(0, 1.6, 0), Color(0.45, 0.3, 0.2))
		b.box(Vector3(1.7, 1.4, 0.16), Vector3(0, 1.9, -0.15), Color(0.98, 0.95, 0.85))
		var node := Node3D.new()
		var model := b.instance()
		model.layers = 1
		node.add_child(model)
		node.position = spot + Vector3(0, 0.6, 0)
		node.scale = Vector3.ONE * 1.4
		node.rotation.y = h.heading() + 0.5
		var label := Label3D.new()
		label.text = tr("SEA_HARBOR")
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.pixel_size = 0.0009
		label.font_size = 24
		label.outline_size = 8
		label.modulate = Color(0.75, 0.92, 1.0)
		label.outline_modulate = Color(BACKGROUND, 0.9)
		label.no_depth_test = true
		label.position = Vector3(0, 3.4, 0)
		node.add_child(label)
		_viewport.add_child(node)
		_harbor_markers.append([h, node])


## Harbours shown on the map (for tests): their ids.
func harbor_markers() -> Array[String]:
	var ids: Array[String] = []
	for pair: Array in _harbor_markers:
		ids.append(pair[0].id)
	return ids


## Dungeon entrances shown on the map (for tests): their ids.
func dungeon_markers() -> Array[String]:
	var ids: Array[String] = []
	for pair: Array in _dungeons:
		ids.append(pair[0].id)
	return ids


## Map position of a column and a height in blocks.
func _map_position(column: Vector2i, height: int) -> Vector3:
	var p := (Vector2(column) + Vector2(0.5, 0.5)) / ExplorationMap.CELL - Vector2(_first_cell)
	return Vector3(p.x, MapMesher.height_units(generator, maxi(height, generator.config.sea_level)), p.y)
