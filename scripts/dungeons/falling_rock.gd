class_name FallingRock
extends Node3D
## A rock falling from a dungeon's roof (the Dynamite Chief's fight, GDD 5.3): a warning circle on the floor
## fills up, then the rock drops and hurts the player if they still stand in the circle.

const RADIUS := 1.3
const WARNING := 1.2
const FALL := 0.35
const DROP := 7.0

var damage := 10.0
var level := 1
var target: Player
var attacker: Enemy

var _t := 0.0
var _telegraph := Telegraph.new()
var _rock := MeshInstance3D.new()
var _done := false


static func spawn(parent: Node, at: Vector3, amount: float, enemy_level: int, player: Player, by: Enemy) -> FallingRock:
	var r := FallingRock.new()
	r.damage = amount
	r.level = enemy_level
	r.target = player
	r.attacker = by
	parent.add_child(r)
	r.global_position = at
	return r


func _ready() -> void:
	add_child(_telegraph)
	_telegraph.setup_circle(RADIUS)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 0.8, 0.9)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.41, 0.38)
	mesh.material = m
	_rock.mesh = mesh
	_rock.layers = Enemy.CHARACTER_LAYER
	_rock.rotation = Vector3(0.4, 0.7, 0.2)
	_rock.hide()
	add_child(_rock)


func _physics_process(delta: float) -> void:
	_t += delta
	_telegraph.set_progress(_t / (WARNING + FALL))
	if _t >= WARNING and not _done:
		_rock.show()
		var k := clampf((_t - WARNING) / FALL, 0.0, 1.0)
		_rock.position = Vector3(0, DROP * (1.0 - k * k) + 0.4, 0)
		_rock.rotate_y(delta * 4.0)
		if k >= 1.0:
			_land()


func _land() -> void:
	_done = true
	_telegraph.queue_free()
	var at := global_position
	var colors: Array[Color] = [Color(0.45, 0.41, 0.38), Color(0.36, 0.33, 0.3)]
	FxBits.shatter(get_parent(), at + Vector3(0, 0.3, 0), colors, 0.9, at.y)
	FxBits.dust(get_parent(), at + Vector3(0, 0.1, 0), 8, 1.2)
	Sfx.play(self, "rock_fall", at, -2.0, 0.1)
	if is_instance_valid(target) and not target.frozen and not target.combat.is_dead():
		var d := Vector2(target.global_position.x - at.x, target.global_position.z - at.z).length()
		if d <= RADIUS + 0.3 and absf(target.global_position.y - at.y) < 2.5:
			target.combat.receive_hit(damage, at, level, attacker if is_instance_valid(attacker) else null)
		if d < 8.0:
			target.camera_rig.shake(0.25)
	queue_free()
