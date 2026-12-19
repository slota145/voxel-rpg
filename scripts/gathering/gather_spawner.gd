class_name GatherSpawner
extends Node3D
## Shows the gathering spots (GatherSpots) near the player as GatherNodes and forgets far ones; finds the spot
## the player can gather and gives its materials. What was gathered is kept in WorldProgress (it grows back
## after GatherType.respawn seconds of real time).

## Spots this close (columns) are shown; farther than FORGET they go away.
const SHOW_RADIUS := 130.0
const FORGET_RADIUS := 160.0
const UPDATE_INTERVAL := 0.5

var generator: TerrainGenerator
var loot: LootConfig
var progress: WorldProgress
var spots: GatherSpots
var target: Node3D

var _nodes: Dictionary = {}  # spot id -> GatherNode
var _timer := 0.0


func setup(gen: TerrainGenerator, loot_config: LootConfig, world_progress: WorldProgress, player: Node3D) -> void:
	generator = gen
	loot = loot_config
	progress = world_progress
	target = player
	spots = GatherSpots.new(gen, loot_config)


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= UPDATE_INTERVAL and target:
		_timer = 0.0
		update()


func update() -> void:
	var bs := generator.config.block_size
	var column := Vector2i(floori(target.global_position.x / bs), floori(target.global_position.z / bs))
	var now := Time.get_unix_time_from_system()
	for spot in spots.spots_near(column, SHOW_RADIUS):
		var node: GatherNode = _nodes.get(spot.id)
		if node == null:
			node = GatherNode.create(spot, loot, bs)
			add_child(node)
			_nodes[spot.id] = node
	for id: String in _nodes.keys():
		var node: GatherNode = _nodes[id]
		var gone := progress.is_gathered(id, now)
		if node.gathered != gone:
			node.set_gathered(gone)
		if Vector2(node.spot.column - column).length() > FORGET_RADIUS:
			node.queue_free()
			_nodes.erase(id)


## The closest spot that can be gathered within reach (m) of a position, or null.
func nearest(at: Vector3, reach: float) -> GatherNode:
	var best: GatherNode = null
	var best_d := reach
	for node: GatherNode in _nodes.values():
		if node.gathered:
			continue
		var d := Vector2(node.global_position.x - at.x, node.global_position.z - at.z).length()
		if d <= best_d and absf(node.global_position.y - at.y) < 1.6:
			best = node
			best_d = d
	return best


## Gathers a spot: it is gone until it grows back; returns the materials (id -> count).
func gather(node: GatherNode, rng: RandomNumberGenerator) -> Dictionary:
	if node.gathered:
		return {}
	node.set_gathered(true)
	progress.set_gathered(node.spot.id, Time.get_unix_time_from_system() + node.spot.type.respawn)
	return GatherSpots.yield_of(node.spot.type, rng)


## Shows one more spot (tests and screenshots put spots where they want them).
func add_node(node: GatherNode) -> void:
	add_child(node)
	_nodes[node.spot.id] = node


func nodes() -> Array[GatherNode]:
	var result: Array[GatherNode] = []
	for node: GatherNode in _nodes.values():
		result.append(node)
	return result
