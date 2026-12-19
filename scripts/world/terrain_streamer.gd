class_name TerrainStreamer
extends Node3D
## Shows the terrain around a target (the player): asks LodTree which chunks are needed, builds them on
## worker threads (ChunkMesher) and turns finished data into meshes on the main thread, a few per frame.
## A chunk that is no longer needed disappears only when the chunks replacing it are ready (no holes).
## Only the most detailed chunks (level 0) get collision.

signal chunk_shown(key: Vector3i)

## Terrain to show; set before the first frame (World does it).
var generator: TerrainGenerator
## What the terrain follows.
var target: Node3D
## View distance in metres (Options: graphics quality).
var view_distance := 320.0
var max_level := 5
## Chunks turned into meshes per frame (main thread work).
var uploads_per_frame := 2

var material: Material

var _shown: Dictionary = {}  # key -> Node3D
var _wanted: Dictionary = {}  # key -> true
var _queue: Array[Vector3i] = []  # wanted, not shown, not building; nearest first
var _tasks: Dictionary = {}  # key -> WorkerThreadPool task id
var _results: Dictionary = {}  # key -> result (written by workers)
var _mutex := Mutex.new()
var _max_tasks := clampi(OS.get_processor_count() - 1, 1, 4)
var _last_center := Vector2(INF, INF)


func _ready() -> void:
	if material == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		material = m


func _exit_tree() -> void:
	for id: int in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _process(_delta: float) -> void:
	if generator == null or target == null:
		return
	var center := column_of(target.global_position)
	if center.distance_to(_last_center) > 8.0:
		_last_center = center
		_update_wanted(center)
	_finish_tasks()
	_start_tasks()


## Column (x, z) under a world position.
func column_of(world_pos: Vector3) -> Vector2:
	var bs := generator.config.block_size
	return Vector2(world_pos.x / bs, world_pos.z / bs)


## True when the detailed chunk under a world position is shown (with collision).
func is_ready_at(world_pos: Vector3) -> bool:
	var c := column_of(world_pos)
	var size := float(ChunkMesher.chunk_columns(0))
	return _shown.has(Vector3i(floori(c.x / size), floori(c.y / size), 0))


func shown_count() -> int:
	return _shown.size()


func pending_count() -> int:
	return _queue.size() + _tasks.size()


func _update_wanted(center: Vector2) -> void:
	var radius := view_distance / generator.config.block_size
	_wanted.clear()
	for key in LodTree.leaves(center, radius, max_level):
		_wanted[key] = true
	_queue.clear()
	for key: Vector3i in _wanted:
		if not _shown.has(key) and not _tasks.has(key):
			_queue.append(key)
	# detailed and near chunks first
	_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return LodTree.distance(a, center) / (1 << a.z) < LodTree.distance(b, center) / (1 << b.z))
	_remove_unneeded()


func _start_tasks() -> void:
	while _tasks.size() < _max_tasks and not _queue.is_empty():
		var key: Vector3i = _queue.pop_front()
		_tasks[key] = WorkerThreadPool.add_task(_build.bind(key), false, "terrain chunk")


## Runs on a worker thread.
func _build(key: Vector3i) -> void:
	var result := ChunkMesher.build(generator, key, key.z == 0)
	_mutex.lock()
	_results[key] = result
	_mutex.unlock()


func _finish_tasks() -> void:
	var uploads := 0
	for key: Vector3i in _tasks.keys():
		if uploads >= uploads_per_frame:
			break
		if not WorkerThreadPool.is_task_completed(_tasks[key]):
			continue
		WorkerThreadPool.wait_for_task_completion(_tasks[key])
		_tasks.erase(key)
		_mutex.lock()
		var result: Dictionary = _results.get(key, {})
		_results.erase(key)
		_mutex.unlock()
		if _wanted.has(key) and not _shown.has(key):
			_show(key, result)
			uploads += 1
	if uploads > 0:
		_remove_unneeded()


func _show(key: Vector3i, result: Dictionary) -> void:
	var node := Node3D.new()
	node.name = "Chunk_%d_%d_%d" % [key.x, key.y, key.z]
	var origin := ChunkMesher.chunk_origin(key)
	var bs := generator.config.block_size
	node.position = Vector3(origin.x * bs, 0, origin.y * bs)
	var arrays: Array = result.get("arrays", [])
	if not arrays.is_empty():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		node.add_child(mi)
	var faces: PackedVector3Array = result.get("faces", PackedVector3Array())
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var body := StaticBody3D.new()
		body.collision_layer = 1  # terrain
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		node.add_child(body)
	add_child(node)
	_shown[key] = node
	chunk_shown.emit(key)


## Removes shown chunks nobody wants, once every wanted chunk overlapping them is shown.
func _remove_unneeded() -> void:
	for key: Vector3i in _shown.keys():
		if _wanted.has(key):
			continue
		var covered := true
		for w: Vector3i in _wanted:
			if not _shown.has(w) and LodTree.overlaps(key, w):
				covered = false
				break
		if covered:
			_shown[key].queue_free()
			_shown.erase(key)
