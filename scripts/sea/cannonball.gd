class_name Cannonball
extends Node3D
## An iron ball flying in an arc. The player's balls hit SeaFoes, the pirates' ones the player's ship; a ball in the
## water splashes (and hurts beasts right under it), one on land raises dust.

const GRAVITY := 12.0
const SIZE := 0.42

var velocity := Vector3.ZERO
var damage := 10.0
## Shot by a foe: hurts the player's ship.
var hostile := false
## The ship it was shot at (hostile ones).
var ship: PlayerShip
var generator: TerrainGenerator
var water := 0.0
var _t := 0.0


## Seconds a ball flies to a distance.
static func flight_time(distance: float, speed: float) -> float:
	return maxf(0.45, distance / speed)


## Starting velocity that brings a ball from a point to another in a time.
static func launch(from: Vector3, to: Vector3, time: float) -> Vector3:
	var d := to - from
	return Vector3(d.x / time, (d.y + 0.5 * GRAVITY * time * time) / time, d.z / time)


static func shoot(parent: Node, from: Vector3, to: Vector3, speed: float, amount: float, gen: TerrainGenerator,
		water_y: float, target_ship: PlayerShip = null) -> Cannonball:
	var b := Cannonball.new()
	b.velocity = launch(from, to, flight_time(Vector2(to.x - from.x, to.z - from.z).length(), speed))
	b.damage = amount
	b.generator = gen
	b.water = water_y
	b.ship = target_ship
	b.hostile = target_ship != null
	b.name = "Cannonball"
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * SIZE
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.13, 0.13, 0.16)
	mesh.material = iron
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.layers = 2
	b.add_child(m)
	parent.add_child(b)
	b.global_position = from
	return b


func _physics_process(delta: float) -> void:
	_t += delta
	velocity.y -= GRAVITY * delta
	global_position += velocity * delta
	(get_child(0) as Node3D).rotate_x(delta * 9.0)
	var at := global_position
	if hostile:
		if is_instance_valid(ship) and ship.hull_at(at):
			ship.take_hit(damage, at)
			queue_free()
			return
	else:
		for node in get_tree().get_nodes_in_group(SeaFoe.GROUP):
			var foe := node as SeaFoe
			if foe and not foe.is_dead() and foe.struck_by(at):
				foe.take_hit(damage, at)
				queue_free()
				return
	if at.y <= water:
		var ground := -ShipDrive.sea_depth(generator, at)
		if ground < 0.0:
			at.y = water
			SeaFx.splash(get_parent(), at, 0.9)
			Sfx.play(self, "splash", at, -4.0, 0.12)
		queue_free()
	elif _t > 0.3 and generator and at.y < -ShipDrive.sea_depth(generator, at) + water:
		FxBits.dust(get_parent(), at, 8, 1.4)
		Sfx.play(self, "rock_fall", at, -10.0)
		queue_free()
