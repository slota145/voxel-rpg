class_name Minimap
extends Control
## Flat minimap in the corner of the screen (GDD 12): north always up, the player's arrow turns,
## only discovered places are shown (the rest is covered by fog). Terrain pictures are painted by MapPainter
## on worker threads and kept as textures; tapping the minimap asks to open the big map.

signal open_requested

## Metres shown across the minimap.
const VIEW_METERS := 160.0
## Fog picture size in cells (covers more than the view, so its edges never show).
const FOG_CELLS := 40
## Terrain pictures farther than this many tiles from the player are forgotten.
const KEEP_TILES := 4
const FRAME := Color(0.11, 0.15, 0.27, 1.0)
const ARROW := Color(1.0, 0.82, 0.32)
const SHRINE := Color(0.45, 0.95, 1.0)

var generator: TerrainGenerator
var exploration: ExplorationMap
## Whose position and facing the minimap follows (the player).
var target: Player
## Discovered shrines nearby (drawn as glowing diamonds).
var shrines: Array[RegionPlaces.Shrine] = []
## Dungeon entrances nearby (columns; drawn as dark red squares with crossed picks).
var dungeons: Array[Vector2i] = []
## Harbours nearby (columns; drawn as blue discs with an anchor), and the ship at anchor (null: none).
var harbors: Array[Vector2i] = []

var _textures: Dictionary = {}  # tile -> ImageTexture
var _tasks: Dictionary = {}  # tile -> WorkerThreadPool task id
var _done: Dictionary = {}  # tile -> Image, written by worker threads
var _mutex := Mutex.new()
var _fog_cell := Vector2i(1 << 30, 0)
var _fog_dirty := true
var _fog: Control
var _fog_texture: ImageTexture
var _overlay: Control


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fog = Control.new()
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fog.draw.connect(_draw_fog)
	add_child(_fog)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func _exit_tree() -> void:
	for id: int in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


## Something new was discovered: the fog picture must be redrawn.
func mark_discovered() -> void:
	_fog_dirty = true


## Screen pixels per metre.
func pixels_per_meter() -> float:
	return size.x / VIEW_METERS


## Number of terrain pictures ready (for tests).
func ready_tiles() -> int:
	return _textures.size()


func _process(_delta: float) -> void:
	if generator == null or target == null or not is_visible_in_tree():
		return
	_collect_tiles()
	_request_tiles()
	var cell := ExplorationMap.cell_of(_player_column())
	if _fog_dirty or cell != _fog_cell:
		_update_fog(cell)
	queue_redraw()
	_fog.queue_redraw()
	_overlay.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		open_requested.emit()


func _player_column() -> Vector2i:
	var bs := generator.config.block_size
	return Vector2i(floori(target.global_position.x / bs), floori(target.global_position.z / bs))


## Screen position of a point given in columns.
func _to_screen(column: Vector2) -> Vector2:
	var bs := generator.config.block_size
	var me := Vector2(target.global_position.x, target.global_position.z)
	return size / 2.0 + (column * bs - me) * pixels_per_meter()


func _visible_tiles() -> Array[Vector2i]:
	var bs := generator.config.block_size
	var half := VIEW_METERS / 2.0 / bs * size.length() / size.x  # columns, corner to centre
	var me := _player_column()
	var a := MapPainter.tile_of(me - Vector2i(ceili(half), ceili(half)))
	var b := MapPainter.tile_of(me + Vector2i(ceili(half), ceili(half)))
	var result: Array[Vector2i] = []
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			result.append(Vector2i(x, z))
	return result


func _request_tiles() -> void:
	var gen := generator
	for tile in _visible_tiles():
		if _textures.has(tile) or _tasks.has(tile):
			continue
		_tasks[tile] = WorkerThreadPool.add_task(_paint.bind(gen, tile), false, "minimap tile")


func _paint(gen: TerrainGenerator, tile: Vector2i) -> void:
	var img := MapPainter.paint_tile(gen, tile)
	_mutex.lock()
	_done[tile] = img
	_mutex.unlock()


func _collect_tiles() -> void:
	_mutex.lock()
	var done := _done
	_done = {}
	_mutex.unlock()
	for tile: Vector2i in done:
		WorkerThreadPool.wait_for_task_completion(_tasks[tile])
		_tasks.erase(tile)
		_textures[tile] = ImageTexture.create_from_image(done[tile])
	var me := MapPainter.tile_of(_player_column())
	for tile: Vector2i in _textures.keys():
		if absi(tile.x - me.x) > KEEP_TILES or absi(tile.y - me.y) > KEEP_TILES:
			_textures.erase(tile)


func _update_fog(cell: Vector2i) -> void:
	_fog_cell = cell
	_fog_dirty = false
	if exploration == null:
		return
	var img := MapPainter.paint_fog(exploration, _fog_first_cell(), FOG_CELLS)
	if _fog_texture == null:
		_fog_texture = ImageTexture.create_from_image(img)
	else:
		_fog_texture.update(img)


func _fog_first_cell() -> Vector2i:
	return _fog_cell - Vector2i(FOG_CELLS / 2, FOG_CELLS / 2)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MapPainter.FOG)
	if generator == null or target == null:
		return
	var tile_cols := float(MapPainter.tile_columns())
	for tile: Vector2i in _textures:
		var corner := _to_screen(Vector2(tile) * tile_cols)
		var side := tile_cols * generator.config.block_size * pixels_per_meter()
		draw_texture_rect(_textures[tile], Rect2(corner, Vector2(side, side)), false)


func _draw_fog() -> void:
	if _fog_texture == null or generator == null or target == null:
		return
	# Pixel centres sit on cell centres: the soft edge between a seen and an unseen cell falls on their border.
	var cell := float(ExplorationMap.CELL)
	var corner := _to_screen(Vector2(_fog_first_cell()) * cell)
	var side := FOG_CELLS * cell * generator.config.block_size * pixels_per_meter()
	_fog.draw_texture_rect(_fog_texture, Rect2(corner, Vector2(side, side)), false)


func _draw_overlay() -> void:
	for column in dungeons:
		var p := _to_screen(Vector2(column) + Vector2(0.5, 0.5))
		if not Rect2(Vector2.ZERO, size).grow(-6).has_point(p):
			continue
		_overlay.draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), Color(0.55, 0.16, 0.12))
		_overlay.draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), FRAME, false, 2.0)
		_overlay.draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), Color(0.95, 0.85, 0.6), 2.0)
		_overlay.draw_line(p + Vector2(5, -5), p + Vector2(-5, 5), Color(0.95, 0.85, 0.6), 2.0)
	for column in harbors:
		var p := _to_screen(Vector2(column) + Vector2(0.5, 0.5))
		if not Rect2(Vector2.ZERO, size).grow(-8).has_point(p):
			continue
		_overlay.draw_circle(p, 10.0, FRAME)
		_overlay.draw_circle(p, 8.5, Color(0.2, 0.5, 0.75))
		var white := Color(0.97, 0.97, 0.92)
		_overlay.draw_line(p + Vector2(0, -5), p + Vector2(0, 5), white, 2.0)
		_overlay.draw_line(p + Vector2(-3, -2.5), p + Vector2(3, -2.5), white, 2.0)
		_overlay.draw_arc(p + Vector2(0, 0.5), 4.5, 0.3, PI - 0.3, 8, white, 2.0)
	for shrine in shrines:
		var p := _to_screen(Vector2(shrine.column) + Vector2(0.5, 0.5))
		if not Rect2(Vector2.ZERO, size).grow(-4).has_point(p):
			continue
		var diamond := PackedVector2Array([p + Vector2(0, -8), p + Vector2(6, 0), p + Vector2(0, 8), p + Vector2(-6, 0)])
		_overlay.draw_colored_polygon(diamond, SHRINE)
		diamond.append(diamond[0])
		_overlay.draw_polyline(diamond, FRAME, 2.0, true)
	if target != null:
		var c := size / 2.0
		var angle := target.visual.rotation.y
		var forward := Vector2(-sin(angle), -cos(angle))
		var right := Vector2(-forward.y, forward.x)
		var points := PackedVector2Array([c + forward * 13.0, c - forward * 8.0 + right * 9.0,
			c - forward * 4.0, c - forward * 8.0 - right * 9.0])
		_overlay.draw_colored_polygon(points, ARROW)
		points.append(points[0])
		_overlay.draw_polyline(points, FRAME, 2.0, true)
	# compass: the letter N at the top edge
	var font := get_theme_default_font()
	var letter := tr("COMPASS_NORTH")
	var font_size := 22
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var top := Vector2(size.x / 2.0, 6.0)
	_overlay.draw_circle(top + Vector2(0, 13), 16.0, PlayerHud.RIM)
	_overlay.draw_circle(top + Vector2(0, 13), 14.0, Color(FRAME, 0.95))
	_overlay.draw_string(font, top + Vector2(-w / 2.0, 21), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ARROW)
	_overlay.draw_rect(Rect2(Vector2.ZERO, size), FRAME, false, 6.0)
	_overlay.draw_rect(Rect2(Vector2.ZERO, size).grow(-3.0), PlayerHud.RIM, false, 2.0)
