extends EnchantFx
## Świetlisty Ślad (light, on a roll): where the roll starts, a shining golden copy of the player stays behind,
## flickering and glowing brighter, and after DELAY seconds it bursts into light – a ring of light and a
## column of it rising – hurting and dazzling the enemies around (enchant.size m; EnemyStatus glare).

const DELAY := 0.6
const BURST := 0.5

var _copy := Node3D.new()
var _body_mat := glow(Color(1.0, 0.72, 0.22), 1.25, 0.0)
var _edge_mat := glow(LIGHT_CORE, 1.8, 0.0)
var _ring: MeshInstance3D
var _ring_mat := glow(LIGHT, 1.6, 0.0)
var _column: MeshInstance3D
var _column_mat := glow(LIGHT_CORE, 1.6, 0.0)
var _light: OmniLight3D
var _burst := false


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
		rotation.y = p.visual.rotation.y
	add_child(_copy)
	# the figure: the player's blocky shape (feet, body, floating hands, big head), a bright line on its edges
	for part in [
		[Vector3(0.26, 0.16, 0.36), Vector3(-0.15, 0.08, 0)], [Vector3(0.26, 0.16, 0.36), Vector3(0.15, 0.08, 0)],
		[Vector3(0.6, 0.5, 0.42), Vector3(0, 0.52, 0)], [Vector3(0.2, 0.2, 0.2), Vector3(-0.44, 0.5, -0.05)],
		[Vector3(0.2, 0.2, 0.2), Vector3(0.44, 0.5, -0.05)], [Vector3(0.64, 0.58, 0.56), Vector3(0, 1.07, 0)],
	]:
		box(part[0], _body_mat, part[1], _copy)
		box((part[0] as Vector3) * Vector3(1.08, 0.06, 1.08), _edge_mat, (part[1] as Vector3) + Vector3(0, (part[0] as Vector3).y * 0.5, 0), _copy)
	var motes := cubes(16, 0.8, 0.06, [Color(LIGHT_CORE, 0.0), Color(LIGHT, 1.0), Color(LIGHT, 0.0)], true, 1.8)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(0.3, 0.6, 0.25)
	motes.position = Vector3(0, 0.7, 0)
	motes.direction = Vector3.UP
	motes.spread = 30.0
	motes.initial_velocity_min = 0.3
	motes.initial_velocity_max = 1.0
	motes.gravity = Vector3(0, 0.5, 0)
	_copy.add_child(motes)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 4
	_ring = add_mesh(torus, _ring_mat, Vector3(0, 0.08, 0))
	var tube := CylinderMesh.new()
	tube.top_radius = 0.6
	tube.bottom_radius = 0.9
	tube.height = 5.0
	tube.radial_segments = 14
	tube.cap_top = false
	tube.cap_bottom = false
	_column = add_mesh(tube, _column_mat, Vector3(0, 2.5, 0))
	_column.scale = Vector3(1, 0.01, 1)
	_light = flash(LIGHT, 1.0, 5.0, Vector3(0, 1.0, 0))


func _process(delta: float) -> void:
	_t += delta
	if not _burst:
		var k := clampf(_t / DELAY, 0.0, 1.0)
		var flicker := 0.8 + 0.2 * sin(_t * 40.0)
		_body_mat.albedo_color.a = (0.6 + 0.3 * k) * flicker
		_edge_mat.albedo_color.a = (0.6 + 0.35 * k) * flicker
		_copy.scale = Vector3.ONE * (1.0 + k * k * 0.12)
		_light.light_energy = 1.0 + 2.0 * k
		if _t >= DELAY:
			_burst = true
			_explode()
		return
	var b := clampf((_t - DELAY) / BURST, 0.0, 1.0)
	var r := lerpf(0.4, enchant.size + 0.4, 1.0 - pow(1.0 - b, 2.0))
	_ring.scale = Vector3(r, 2.0, r)
	_ring_mat.albedo_color.a = 0.9 * (1.0 - b)
	_column.scale = Vector3(1.0 + b, minf(1.0, b * 5.0), 1.0 + b)
	_column_mat.albedo_color.a = 0.5 * (1.0 - b)
	_copy.scale = Vector3.ONE * maxf(0.01, 1.12 + b * 0.6)
	_body_mat.albedo_color.a = 0.6 * (1.0 - b) * (1.0 - b)
	_edge_mat.albedo_color.a = 0.9 * (1.0 - b)
	_light.light_energy = 6.0 * (1.0 - b)
	if b >= 1.0:
		queue_free()


func _explode() -> void:
	Sfx.play(self, "blinding_flash", global_position + Vector3(0, 1.0, 0), -4.0, 0.1)
	var sparks := spark_burst(44, LIGHT, 7.0, 0.09)
	sparks.position = Vector3(0, 0.9, 0)
	add_child(sparks)
	free_later(sparks)
	for enemy in enemies_near(global_position, enchant.size):
		hit(enemy, 1.0, false, global_position)
