class_name DungeonChest
extends Node3D
## A chest in a dungeon (GDD 5.3): wood with iron bands and a lock; the boss's chest is bigger, with gold and gems.
## Opening it (the Open button, E) swings the lid up with a glow; the world gives what is inside (LootRoller.chest).
## A mimic looks almost the same (a subtle hint): its bands are a shade darker, it breathes very slowly, the tip
## of a tongue peeks out under the lid and now and then the lid twitches. Opening it wakes it (Dungeon).

const IRON := Color(0.36, 0.37, 0.41)
const WOOD := Color(0.5, 0.32, 0.18)
const GOLD := Color(0.95, 0.75, 0.3)
const OPEN_TIME := 0.45

var info: DungeonLayout.Chest
var is_open := false
var boss := false
## Uses the colour of the mimic's look (for tests).
var mimic := false

var _hinge := Node3D.new()
var _glow: MeshInstance3D
var _t := 0.0
var _open_t := -1.0
var _size := 1.0


func setup(chest: DungeonLayout.Chest, already_open: bool) -> void:
	info = chest
	boss = chest.id == "boss"
	mimic = chest.mimic
	_size = 1.4 if boss else 1.0
	rotation.y = atan2(-chest.facing.x, -chest.facing.y)  # the lock (-Z) towards the room
	_build()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 0.75, 0.7) * _size
	shape.shape = b
	shape.position = Vector3(0, 0.375 * _size, 0)
	body.add_child(shape)
	add_child(body)
	if already_open:
		is_open = true
		_hinge.rotation.x = -1.9
		_glow.hide()


func _box(size: Vector3, at: Vector3, color: Color, parent: Node3D, glow := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size * _size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at * _size
	parent.add_child(mi)
	return mi


func _build() -> void:
	var band := IRON.darkened(0.12) if mimic else IRON
	var trim := GOLD if boss else band
	_box(Vector3(1.0, 0.5, 0.7), Vector3(0, 0.25, 0), WOOD, self)
	_box(Vector3(1.04, 0.06, 0.74), Vector3(0, 0.03, 0), trim, self)
	for k: float in [-1.0, 1.0]:
		_box(Vector3(0.1, 0.52, 0.72), Vector3(k * 0.32, 0.25, 0), trim, self)
	_hinge.position = Vector3(0, 0.5, 0.35) * _size
	add_child(_hinge)
	var lid := _box(Vector3(1.02, 0.22, 0.72), Vector3(0, 0.11, -0.36), WOOD.lightened(0.06), _hinge)
	for k: float in [-1.0, 1.0]:
		_box(Vector3(0.1, 0.24, 0.74), Vector3(k * 0.32, 0, 0), trim, lid)
	_box(Vector3(0.18, 0.2, 0.06), Vector3(0, -0.06, -0.38), GOLD, lid)
	if boss:
		_box(Vector3(0.12, 0.12, 0.04), Vector3(-0.2, 0.02, -0.37), Color(0.3, 0.8, 1.0), lid, 1.2)
		_box(Vector3(0.12, 0.12, 0.04), Vector3(0.2, 0.02, -0.37), Color(1.0, 0.3, 0.4), lid, 1.2)
	if mimic:
		_box(Vector3(0.12, 0.03, 0.08), Vector3(0.12, 0.505, -0.33), Color(0.72, 0.22, 0.3), self)
	# a soft glow of treasure inside (shows when the lid opens)
	_glow = _box(Vector3(0.8, 0.04, 0.5), Vector3(0, 0.49, 0), Color(1.0, 0.85, 0.4), self, 2.5)
	_glow.hide()


func _process(delta: float) -> void:
	_t += delta
	if _open_t >= 0.0:
		_open_t += delta
		var k := clampf(_open_t / OPEN_TIME, 0.0, 1.0)
		_hinge.rotation.x = -1.9 * (1.0 - pow(1.0 - k, 3.0))
		if _open_t > 2.5:
			_glow.hide()
			_open_t = -1.0
		return
	if mimic and not is_open:
		scale = Vector3(1.0, 1.0 + sin(_t * 1.1) * 0.012, 1.0)
		var twitch := fmod(_t, 7.0)
		_hinge.rotation.x = -0.06 * sin(twitch * 20.0) if twitch < 0.15 else 0.0


## Opens the lid (an ordinary chest): its glow shows for a moment.
func open() -> void:
	if is_open:
		return
	is_open = true
	_open_t = 0.0
	_glow.show()
	Sfx.play(self, "chest_open", global_position + Vector3(0, 0.5, 0), -3.0, 0.05)
	FxBits.sparks(get_parent(), global_position + Vector3(0, 0.7 * _size, 0), Color(1.0, 0.85, 0.4), 16, 1.2)
