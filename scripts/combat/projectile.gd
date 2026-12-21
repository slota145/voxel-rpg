class_name Projectile
extends Node3D
## A thrown spear (EnemyType.Attack.THROW): flies along the warned line and hurts the player once if it
## passes close enough. Blocking or a parry stops it like a blow; a roll or a step aside avoids it.
## Kobold slingers shoot pebbles instead (EnemyType.projectile "stone"), which spin as they fly; skeleton archers
## shoot arrows ("arrow").

var direction := Vector3.FORWARD
var length := 10.0
var speed := 18.0
var radius := 0.6
var damage := 10.0
var level := 1
var target: Player
## Who threw it (armour enchants answer them: Odbicie sends the spear back).
var thrower: Enemy

## What it looks like: "spear", "stone" or "arrow" (a skeleton archer's).
var look := "spear"
var _from := Vector3.ZERO
var _done := false


static func spawn(parent: Node, at: Vector3, dir: Vector3, flight: float, fly_speed: float, hit_radius: float,
		amount: float, enemy_level: int, player: Player, by: Enemy = null) -> Projectile:
	var p := Projectile.new()
	p.direction = Vector3(dir.x, 0, dir.z).normalized()
	p.length = flight
	p.speed = fly_speed
	p.radius = hit_radius
	p.damage = amount
	p.level = enemy_level
	p.target = player
	p.thrower = by
	p.name = "Spear"
	if by:
		p.look = by.type.projectile
	parent.add_child(p)
	p.global_position = at
	p._from = at
	p.rotation.y = atan2(-p.direction.x, -p.direction.z)
	p._build()
	return p


func _build() -> void:
	if look == "stone":
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color(0.55, 0.53, 0.5)
		_box(Vector3(0.18, 0.16, 0.18), Vector3.ZERO, stone)
		return
	if look == "arrow":
		var shaft := StandardMaterial3D.new()
		shaft.albedo_color = Color(0.55, 0.42, 0.28)
		var tip := StandardMaterial3D.new()
		tip.albedo_color = Color(0.6, 0.62, 0.66)
		var feather := StandardMaterial3D.new()
		feather.albedo_color = Color(0.85, 0.85, 0.82)
		_box(Vector3(0.04, 0.04, 0.95), Vector3.ZERO, shaft)
		_box(Vector3(0.08, 0.05, 0.14), Vector3(0, 0, -0.52), tip)
		_box(Vector3(0.14, 0.02, 0.18), Vector3(0, 0, 0.4), feather)
		_box(Vector3(0.02, 0.14, 0.18), Vector3(0, 0, 0.4), feather)
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.35, 0.2)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.75, 0.77, 0.8)
	_box(Vector3(0.06, 0.06, 1.4), Vector3.ZERO, wood)
	_box(Vector3(0.1, 0.06, 0.22), Vector3(0, 0, -0.78), metal)


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.layers = Enemy.CHARACTER_LAYER
	add_child(m)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	if look == "stone" and get_child_count() > 0:
		(get_child(0) as Node3D).rotate_x(delta * 14.0)
	if not _done and is_instance_valid(target) and not target.frozen and not target.combat.is_dead():
		var to := target.global_position - global_position
		var flat := Vector2(to.x, to.z).length()
		if flat <= radius + 0.35 and to.y > -2.0 and to.y < 1.0:
			_done = true
			target.combat.receive_hit(damage, global_position - direction, level,
				thrower if is_instance_valid(thrower) else null, true)
			queue_free()
			return
	if global_position.distance_to(_from) >= length:
		queue_free()
