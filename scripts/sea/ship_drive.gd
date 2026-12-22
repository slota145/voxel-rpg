class_name ShipDrive
extends RefCounted
## How a ship moves: sails give speed, the rudder turns it, shallow water stops it. Moves a node (the player's ship
## or a pirate's); no physics bodies, only the depth of the sea under the hull is looked at.

## Points of the hull (x across, z along; m) that need water under them.
const HULL_POINTS: Array[Vector2] = [Vector2(0, -7.5), Vector2(-2, -4), Vector2(2, -4), Vector2(-2.2, 0),
	Vector2(2.2, 0), Vector2(-2, 5.5), Vector2(2, 5.5)]

var generator: TerrainGenerator
var draft := 1.0
var top_speed := 11.0
var back_speed := 2.5
var acceleration := 2.6
var turn_speed := 0.75
var rudder_speed := 1.6
## Speed forward (m/s, negative: backwards), rudder (-1 left .. 1 right).
var speed := 0.0
var rudder := 0.0
## Ran aground in the last step.
var aground := false
## Piers the hull can't go through (Harbors.Harbor).
var piers: Array[Harbors.Harbor] = []


func setup(gen: TerrainGenerator, config: ShipConfig, speed_scale := 1.0) -> void:
	generator = gen
	draft = config.draft
	top_speed = config.speed * speed_scale
	back_speed = config.back_speed
	acceleration = config.acceleration
	turn_speed = config.turn_speed
	rudder_speed = config.rudder_speed


## Heading of a node: where its bow (-Z) points.
static func bow(node: Node3D) -> Vector3:
	var yaw := node.rotation.y
	return Vector3(-sin(yaw), 0, -cos(yaw))


static func starboard(node: Node3D) -> Vector3:
	var yaw := node.rotation.y
	return Vector3(cos(yaw), 0, -sin(yaw))


## One step; want: part of the top speed (-1: backing off), steer: -1 left .. 1 right.
func step(node: Node3D, delta: float, want: float, steer: float) -> void:
	var goal := want * top_speed if want >= 0.0 else want * back_speed
	speed = move_toward(speed, goal, acceleration * delta * (1.8 if absf(goal) < absf(speed) else 1.0))
	rudder = move_toward(rudder, clampf(steer, -1.0, 1.0), rudder_speed * delta)
	# a ship needs way on to turn, but never gets quite stuck
	var grip := clampf(0.35 + absf(speed) / top_speed, 0.35, 1.0) * (-1.0 if speed < -0.1 else 1.0)
	var yaw := node.rotation.y - rudder * turn_speed * grip * delta
	var from := node.position
	var to := from + Vector3(-sin(yaw), 0, -cos(yaw)) * speed * delta
	aground = false
	var now := trouble(from, node.rotation.y)
	if trouble(to, yaw) <= now + 0.0001:
		node.position = to
		node.rotation.y = yaw
		return
	aground = true
	if trouble(to, node.rotation.y) <= now + 0.0001:
		node.position = to
	elif trouble(from, yaw) <= now + 0.0001:
		node.rotation.y = yaw
		speed = move_toward(speed, 0.0, 14.0 * delta)
	else:
		speed = -speed * 0.25


## How much the hull at a place touches the ground or a pier (0: floats free).
func trouble(at: Vector3, yaw: float) -> float:
	var sum := 0.0
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var back := Vector3(sin(yaw), 0, cos(yaw))
	for p in HULL_POINTS:
		var q := at + right * p.x + back * p.y
		sum += maxf(0.0, draft - depth_at(q))
		for pier in piers:
			sum += _in_pier(pier, q)
	return sum


static func _in_pier(pier: Harbors.Harbor, q: Vector3) -> float:
	var to := q - pier.start()
	var along := to.dot(pier.forward())
	var across := absf(to.dot(pier.side()))
	var reach := pier.length * pier.block_size + 0.4
	var half := Harbors.PIER_HALF + 0.25
	if along < 0.0 or along > reach or across > half:
		return 0.0
	return minf(half - across, reach - along)


## Depth of the sea at a place (m; negative on land).
func depth_at(at: Vector3) -> float:
	return sea_depth(generator, at)


static func sea_depth(gen: TerrainGenerator, at: Vector3) -> float:
	var bs := gen.config.block_size
	return (gen.config.sea_level - gen.height_at(floori(at.x / bs), floori(at.z / bs))) * bs - 0.1
