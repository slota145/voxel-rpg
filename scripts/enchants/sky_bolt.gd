extends EnchantFx
## Gniew Niebios (storm): a dark storm cloud gathers over an enemy near the player – the most charged one
## first – and a bolt of lightning falls from it with a bright flash: it hurts the enemy (more for each stack
## of charge it carries) and, less, the enemies close by. A glowing ring on the ground marks the spot before,
## a burst of sparks, dust and cracks and a scorch mark stay after. The cloud then drifts apart.

const GATHER := 0.3
const CLOUD_HEIGHT := 8.5
const SPLASH := 1.7
const SPLASH_PART := 0.5
## More damage on the main target for each stack of charge.
const PER_CHARGE := 0.15
const LIFE := 1.7

var _cloud := Node3D.new()
var _puffs: Array[MeshInstance3D] = []
var _cloud_mat := shade(Color(0.2, 0.22, 0.3, 0.0))
var _cloud_glow := glow(STORM, 2.0, 0.0)
var _marker: MeshInstance3D
var _marker_mat := glow(STORM, 2.0, 0.0)
var _bolt := Node3D.new()
var _bolt_halo := glow(STORM_HALO, 1.8, 0.8)
var _bolt_core := glow(STORM_CORE, 3.4, 1.0)
var _scorch: MeshInstance3D
var _scorch_mat := shade(Color(0.08, 0.07, 0.08, 0.0))
var _light: OmniLight3D
var _struck := false


func begin() -> void:
	target = _pick()
	if target == null:
		queue_free()
		return
	var spot := target.global_position
	global_position = spot
	rotation = Vector3.ZERO
	# the cloud: a cluster of dark blocks, lit from inside now and then
	_cloud.position = Vector3(0, CLOUD_HEIGHT, 0)
	add_child(_cloud)
	for i in 11:
		var size := randf_range(0.9, 1.8)
		var at := Vector3(randf_range(-1.4, 1.4), randf_range(-0.3, 0.4), randf_range(-1.4, 1.4))
		_puffs.append(box(Vector3(size, size * 0.6, size), _cloud_mat, at, _cloud))
	box(Vector3(1.4, 0.5, 1.4), _cloud_glow, Vector3(0, -0.2, 0), _cloud)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 4
	_marker = add_mesh(ring, _marker_mat, Vector3(0, 0.08, 0))
	_marker.scale = Vector3(1.0, 0.3, 1.0)
	add_child(_bolt)
	_bolt.visible = false
	var scorch := CylinderMesh.new()
	scorch.top_radius = 1.0
	scorch.bottom_radius = 1.0
	scorch.height = 0.02
	scorch.radial_segments = 12
	_scorch = add_mesh(scorch, _scorch_mat, Vector3(0, 0.04, 0))
	_light = flash(STORM_CORE, 0.0, 13.0, Vector3(0, 3.0, 0))


## The enemy near the player with the most charge (nearer ones win ties); the hit one if it is as charged.
func _pick() -> Enemy:
	var best: Enemy = null
	var best_score := -INF
	for enemy in living_enemies():
		var d := enemy.global_position.distance_to(origin)
		if d > enchant.size:
			continue
		var score := enemy.status.shock * 3.0 - d * 0.3 + (0.5 if enemy == target else 0.0)
		if score > best_score:
			best = enemy
			best_score = score
	return best


func _strike() -> void:
	_struck = true
	if is_instance_valid(target) and not target.is_dead():
		global_position = Vector3(target.global_position.x, global_position.y, target.global_position.z)
	var charge := target.status.shock if is_instance_valid(target) else 0
	if is_instance_valid(target):
		hit(target, 1.0 + PER_CHARGE * charge, true, global_position + Vector3(0, 3, 0))
	for enemy in enemies_near(global_position, SPLASH):
		if enemy != target:
			hit(enemy, SPLASH_PART, false, global_position)
	# the bolt: a thick main line from the cloud and two branches
	var top := Vector3(randf_range(-0.4, 0.4), CLOUD_HEIGHT - 0.3, randf_range(-0.4, 0.4))
	var main := bolt_points(top, Vector3(0, 0.0, 0), 12, 0.7)
	add_mesh(line_mesh(main, 0.34), _bolt_halo, Vector3.ZERO, _bolt)
	add_mesh(line_mesh(main, 0.12), _bolt_core, Vector3.ZERO, _bolt)
	for b in 2:
		var from := main[randi_range(3, 8)]
		var to := from + Vector3(randf_range(-2.0, 2.0), -randf_range(1.5, 3.0), randf_range(-2.0, 2.0))
		var branch := bolt_points(from, to, 5, 0.35)
		add_mesh(line_mesh(branch, 0.14), _bolt_halo, Vector3.ZERO, _bolt)
		add_mesh(line_mesh(branch, 0.05), _bolt_core, Vector3.ZERO, _bolt)
	_bolt.visible = true
	_light.light_energy = 9.0
	var sparks := spark_burst(36, STORM, 7.5, 0.1)
	sparks.position = Vector3(0, 0.3, 0)
	add_child(sparks)
	free_later(sparks)
	var parent := get_parent()
	FxBits.ring(parent, global_position + Vector3(0, 0.05, 0), 1.3, Color(0.75, 0.8, 0.9))
	FxBits.crack(parent, global_position, 1.4)
	_scorch_mat.albedo_color.a = 0.7
	_marker.visible = false
	if is_instance_valid(combat) and combat.get_parent() is Player:
		var player := combat.get_parent() as Player
		if player.global_position.distance_to(global_position) < 14.0 and player.camera_rig.has_method("shake"):
			player.camera_rig.call("shake", 0.35)


func _process(delta: float) -> void:
	_t += delta
	if not _struck:
		var k := clampf(_t / GATHER, 0.0, 1.0)
		_cloud_mat.albedo_color.a = 0.85 * k
		_cloud_glow.albedo_color.a = 0.6 * k if fmod(_t, 0.12) < 0.05 else 0.0
		_marker_mat.albedo_color.a = 0.9 * k
		_marker.scale = Vector3(lerpf(1.8, 0.9, k), 0.3, lerpf(1.8, 0.9, k))
		_cloud.rotation.y += delta * 0.6
		if is_instance_valid(target) and not target.is_dead():
			# the cloud follows its prey until it strikes
			global_position = global_position.lerp(target.global_position, minf(1.0, delta * 10.0))
		if _t >= GATHER:
			_strike()
		return
	var after := _t - GATHER
	_bolt.visible = after < 0.3 and (after > 0.15 or fmod(after, 0.06) < 0.04)
	var fade := clampf(1.0 - after / 0.4, 0.0, 1.0)
	_bolt_halo.albedo_color.a = 0.85 * fade
	_bolt_core.albedo_color.a = fade
	_light.light_energy = 9.0 * fade * fade
	_cloud_glow.albedo_color.a = 0.0
	# the cloud spreads and fades, the scorch mark fades last
	var spread := clampf(after / 0.9, 0.0, 1.0)
	_cloud_mat.albedo_color.a = 0.85 * (1.0 - spread)
	_cloud.scale = Vector3.ONE * (1.0 + spread * 0.6)
	_scorch_mat.albedo_color.a = 0.7 * clampf(1.0 - (after - 0.6) / (LIFE - 0.6), 0.0, 1.0)
	if _t >= LIFE:
		queue_free()
