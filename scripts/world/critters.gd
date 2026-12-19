class_name Critters
extends Node3D
## Small life around the player, only for looks: butterflies over meadows and glowing motes in forests.
## How many come from the biome the player stands in (Biome.butterflies, Biome.motes); they wander near the
## player and move to a new spot when left behind.

## Metres around the player where critters live, and past which one moves back near the player.
const RANGE := 11.0
const LEAVE := 22.0
## Seconds between checks of the biome under the player.
const CHECK := 1.0
const WING_COLORS: Array[Color] = [Color(1.0, 0.82, 0.25), Color(0.98, 0.98, 1.0), Color(0.55, 0.75, 1.0),
	Color(1.0, 0.55, 0.3), Color(0.85, 0.55, 1.0)]

var generator: TerrainGenerator
var target: Node3D

var _butterflies: Array[Node3D] = []
var _motes: Array[Node3D] = []
var _goals := {}
var _check := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _mote_material: StandardMaterial3D


func setup(gen: TerrainGenerator, player: Node3D) -> void:
	generator = gen
	target = player
	_rng.randomize()
	_mote_material = StandardMaterial3D.new()
	_mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mote_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mote_material.albedo_color = Color(1.6, 1.5, 0.6)


func _process(delta: float) -> void:
	if generator == null or target == null:
		return
	_time += delta
	_check -= delta
	if _check <= 0.0:
		_check = CHECK
		_update_counts()
	for b in _butterflies:
		_fly(b, delta, 2.2, Vector2(0.5, 2.2))
		var flap := sin(_time * 18.0 + b.get_instance_id()) * 0.9
		b.get_child(0).rotation.z = flap
		b.get_child(1).rotation.z = -flap
	for m in _motes:
		_fly(m, delta, 0.7, Vector2(0.4, 2.6))
		var glow := 0.55 + 0.45 * sin(_time * 2.3 + m.get_instance_id() * 0.7)
		m.scale = Vector3.ONE * (0.6 + glow * 0.5)


func _update_counts() -> void:
	var at := target.global_position
	var bs := generator.config.block_size
	var biome := generator.regions.mix_at(floori(at.x / bs), floori(at.z / bs)).biome
	_fill(_butterflies, biome.butterflies if biome else 0, _make_butterfly)
	_fill(_motes, biome.motes if biome else 0, _make_mote)


func _fill(list: Array[Node3D], count: int, make: Callable) -> void:
	while list.size() > count:
		var last: Node3D = list.pop_back()
		_goals.erase(last)
		last.queue_free()
	while list.size() < count:
		var c: Node3D = make.call()
		add_child(c)
		c.global_position = _near_player(Vector2(0.6, 2.0))
		list.append(c)


## Moves a critter towards its goal, picking a new goal near the player when it gets there.
func _fly(c: Node3D, delta: float, speed: float, height: Vector2) -> void:
	var player := target.global_position
	if Vector2(c.global_position.x - player.x, c.global_position.z - player.z).length() > LEAVE:
		c.global_position = _near_player(height)
		_goals.erase(c)
	var goal: Vector3 = _goals.get(c, Vector3.INF)
	if goal == Vector3.INF or c.global_position.distance_to(goal) < 0.4:
		goal = _near_player(height)
		_goals[c] = goal
	var dir := (goal - c.global_position).normalized()
	# a fluttering path: wobble sideways and up and down on the way
	var side := Vector3(-dir.z, 0, dir.x) * sin(_time * 3.1 + c.get_instance_id()) * 0.8
	var bob := Vector3(0, sin(_time * 4.3 + c.get_instance_id() * 0.3) * 0.6, 0)
	c.global_position += (dir + side + bob) * speed * delta
	if dir.length() > 0.1:
		c.rotation.y = lerp_angle(c.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 6.0))


func _near_player(height: Vector2) -> Vector3:
	var player := target.global_position
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(2.0, RANGE)
	var p := player + Vector3(cos(a) * r, 0, sin(a) * r)
	var bs := generator.config.block_size
	var ground := maxf(generator.height_at(floori(p.x / bs), floori(p.z / bs)), generator.config.sea_level) * bs
	return Vector3(p.x, ground + _rng.randf_range(height.x, height.y), p.z)


func _make_butterfly() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = WING_COLORS[_rng.randi() % WING_COLORS.size()]
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		var wing := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.13, 0.01, 0.11)
		wing.mesh = box
		wing.material_override = mat
		wing.position = Vector3(side * 0.07, 0, 0)
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hinge.add_child(wing)
		root.add_child(hinge)
	return root


func _make_mote() -> Node3D:
	var mote := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.06
	mote.mesh = box
	mote.material_override = _mote_material
	mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mote
