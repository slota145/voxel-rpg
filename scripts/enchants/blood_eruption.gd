extends EnchantFx
## Krwawa Erupcja (blood): a bleeding enemy bursts with blood (PlayerCombat picks it: the hit one if it bleeds,
## else the nearest bleeding one). It takes a heavy hit; the enemies within enchant.size m are hurt less and
## catch its bleeding (status_power of what it still has to bleed, plus the enchant's own stack). A fountain
## of blood shoots up, drops rain around, a dark red wave rolls over the ground, red threads leap to the
## infected enemies and splashes stay on the ground for a while.

const LIFE := 3.0
const SPLASH := 0.6
const THREAD_TIME := 0.35

var _wave: MeshInstance3D
var _wave_mat := glow(BLOOD[1], 1.15, 0.0)
var _splat_mat := shade(Color(BLOOD[2], 1.0))
var _splats: Array[MeshInstance3D] = []
var _threads: Array[Dictionary] = []  # {"to": Enemy, "mesh", "mat"}
var _light: OmniLight3D
var _from := Vector3.ZERO


func begin() -> void:
	if target == null or target.is_dead():
		queue_free()
		return
	var at := target.global_position
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3.ZERO
	_from = chest(target)
	var spread := target.status.bleed_left() * enchant.status_power
	for enemy in enemies_near(at, enchant.size):
		if enemy == target:
			continue
		hit(enemy, SPLASH, false, at)
		if spread > 0.0 and not enemy.is_dead():
			enemy.add_bleed(spread)
		_thread(enemy)
	hit(target, 1.0, true, origin)
	var size := clampf(target.type.size, 0.8, 1.8)
	# the fountain and the rain of drops
	var fountain := cubes(46, 1.0, 0.14, [Color(BLOOD[0], 1.0), Color(BLOOD[1], 1.0), Color(BLOOD[2], 0.0)], false, 1.15, true)
	fountain.direction = Vector3.UP
	fountain.spread = 28.0
	fountain.gravity = Vector3(0, -15.0, 0)
	fountain.initial_velocity_min = 5.0
	fountain.initial_velocity_max = 9.0
	fountain.position = Vector3(0, size * 0.6, 0)
	add_child(fountain)
	free_later(fountain)
	var rain := cubes(40, 0.9, 0.1, [Color(BLOOD[0], 1.0), Color(BLOOD[1], 0.9), Color(BLOOD[2], 0.0)], false, 1.1, true)
	rain.direction = Vector3.UP
	rain.spread = 80.0
	rain.gravity = Vector3(0, -12.0, 0)
	rain.initial_velocity_min = 3.0
	rain.initial_velocity_max = 6.5
	rain.position = Vector3(0, size * 0.6, 0)
	add_child(rain)
	free_later(rain)
	var mist := cubes(16, 0.8, 0.3, [Color(BLOOD[1], 0.55), Color(BLOOD[3], 0.0)], false, 1.0, true)
	mist.spread = 180.0
	mist.initial_velocity_min = 0.8
	mist.initial_velocity_max = 2.0
	mist.gravity = Vector3(0, -0.5, 0)
	mist.position = Vector3(0, size * 0.6, 0)
	add_child(mist)
	free_later(mist)
	# the wave over the ground
	var ring := TorusMesh.new()
	ring.inner_radius = 0.82
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 4
	_wave = add_mesh(ring, _wave_mat, Vector3(0, 0.12, 0))
	# splashes of blood on the ground around
	for i in 14:
		var a := randf() * TAU
		var d := randf_range(0.3, enchant.size * 0.8)
		var s := randf_range(0.15, 0.45)
		var spot := at + Vector3(cos(a) * d, 0, sin(a) * d)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(s, 0.02, s * randf_range(0.6, 1.5))
		var splat := add_mesh(mesh, _splat_mat)
		splat.global_position = Vector3(spot.x, ground_y(spot) + 0.03, spot.z)
		splat.rotation.y = randf() * TAU
		splat.scale = Vector3.ZERO
		splat.set_meta("land", 0.15 + d / enchant.size * 0.5)
		_splats.append(splat)
	_light = flash(BLOOD[1], 5.0, 7.0, Vector3(0, 1.2, 0))
	if is_instance_valid(combat) and combat.get_parent() is Player:
		var player := combat.get_parent() as Player
		if player.camera_rig.has_method("shake"):
			player.camera_rig.call("shake", 0.2)


## A red thread leaping to an infected enemy.
func _thread(enemy: Enemy) -> void:
	var mat := glow(BLOOD[1], 1.2, 1.0)
	var mesh := MeshInstance3D.new()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.top_level = true  # drawn in world space
	add_child(mesh)
	_threads.append({"to": enemy, "mesh": mesh, "mat": mat, "end": chest(enemy)})


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / 0.6, 0.0, 1.0)
	var r := lerpf(0.4, enchant.size, 1.0 - pow(1.0 - k, 2.5))
	_wave.scale = Vector3(r, 0.5, r)
	_wave_mat.albedo_color.a = clampf((1.0 - k) * 2.5, 0.0, 1.0)
	_light.light_energy = 5.0 * maxf(0.0, 1.0 - _t / 0.5)
	for splat in _splats:
		splat.scale = Vector3.ONE * clampf((_t - float(splat.get_meta("land"))) / 0.1, 0.0, 1.0)
	_splat_mat.albedo_color.a = clampf((LIFE - _t) / 0.8, 0.0, 1.0)
	# the threads: an arc from the burst to each enemy, drawn on, flickering, then gone
	for thread in _threads:
		var mesh: MeshInstance3D = thread.mesh
		var end: Vector3 = thread.end
		if is_instance_valid(thread.to):
			end = chest(thread.to)
		var grow := clampf(_t / 0.12, 0.0, 1.0)
		var fade := clampf(1.0 - (_t - 0.12) / THREAD_TIME, 0.0, 1.0)
		(thread.mat as StandardMaterial3D).albedo_color.a = minf(1.0, fade * 2.0)
		mesh.visible = fade > 0.0
		if mesh.visible:
			var points := PackedVector3Array()
			for i in 9:
				var f := i / 8.0 * grow
				points.append(_from.lerp(end, f) + Vector3(0, sin(f / maxf(grow, 0.01) * PI) * 0.8, 0)
					+ Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05)))
			mesh.mesh = line_mesh(points, 0.06)
	if _t >= LIFE:
		queue_free()
