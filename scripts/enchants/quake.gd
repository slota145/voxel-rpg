extends EnchantFx
## Wstrząs (earth, on a roll): as the roll ends, the ground cracks under the player and a ring of stone blocks
## bursts out of it, rolling outwards up to enchant.size m; dust billows and pebbles fly. The enemies it
## reaches are hurt, pushed back a little and dazed (EnemyStatus daze).

const DELAY := PlayerCombat.DODGE_TIME
const SPREAD := 0.28
const STAND := 0.35
const SINK := 0.4
const BLOCKS := 16
const PUSH := 4.0

var _blocks: Array[Node3D] = []
var _cracks: MeshInstance3D
var _crack_mat := shade(Color(0.16, 0.11, 0.08, 0.0))
var _burst := false
var _struck: Array[Enemy] = []


func begin() -> void:
	rotation = Vector3.ZERO
	_follow()


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position


func _process(delta: float) -> void:
	_t += delta
	if not _burst:
		_follow()
		if _t >= DELAY:
			_burst = true
			_build()
		return
	var k := _t - DELAY
	var out := clampf(k / SPREAD, 0.0, 1.0)
	var sink := clampf((k - SPREAD - STAND) / SINK, 0.0, 1.0)
	var reach := lerpf(0.8, enchant.size, 1.0 - pow(1.0 - out, 2.0))
	for b in _blocks:
		var a: float = b.get_meta("angle")
		var r: float = reach * float(b.get_meta("far"))
		var spot := global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		var rise := sin(clampf(out * 1.4, 0.0, 1.0) * PI * 0.5) * (1.0 - sink)
		b.global_position = Vector3(spot.x, ground_y(spot) - 0.6 + rise * float(b.get_meta("height")), spot.z)
	_crack_mat.albedo_color.a = 0.85 * clampf((k - 0.0) / 0.08, 0.0, 1.0) * (1.0 - sink)
	_cracks.scale = Vector3.ONE * lerpf(0.4, 1.0, out)
	if out < 1.0:
		for enemy in enemies_near(global_position, reach + 0.3):
			if enemy in _struck:
				continue
			_struck.append(enemy)
			hit(enemy, 1.0, false, global_position)
			var away := enemy.global_position - global_position
			away.y = 0.0
			if away.length() > 0.01:
				enemy.push(away.normalized() * PUSH)
	if sink >= 1.0:
		queue_free()


## The ground breaks: cracks, the stone blocks, dust and flying pebbles.
func _build() -> void:
	var at := global_position
	at.y = ground_y(at)
	global_position = at
	Sfx.play(self, "quake", at, -3.0, 0.08)
	var stone := solid(STONE)
	var dark := solid(STONE_DARK)
	var earth := solid(EARTH)
	for i in BLOCKS:
		var b := Node3D.new()
		add_child(b)
		var s := randf_range(0.35, 0.65)
		var block := box(Vector3(s, s * randf_range(1.1, 1.8), s * randf_range(0.8, 1.2)), stone if i % 3 else dark, Vector3.ZERO, b)
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		box(Vector3(s * 1.05, s * 0.25, s * 1.05), earth, Vector3(0, -s * 0.5, 0), b)  # earth clinging to its foot
		b.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
		b.set_meta("angle", TAU * i / BLOCKS + randf_range(-0.12, 0.12))
		b.set_meta("far", randf_range(0.85, 1.05))
		b.set_meta("height", s * randf_range(1.0, 1.6))
		b.top_level = true
		_blocks.append(b)
	var points := PackedVector3Array()
	var lines := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:  # jagged cracks running out from the middle
		var a := TAU * i / 7.0 + randf_range(-0.3, 0.3)
		points = bolt_points(Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * enchant.size * randf_range(0.7, 1.0), 6, 0.35)
		for p in points.size():
			points[p].y = 0.0
		st.append_from(line_mesh(points, 0.09), 0, Transform3D.IDENTITY)
	lines = st.commit()
	_cracks = add_mesh(lines, _crack_mat, Vector3(0, 0.05, 0))
	var dust := cubes(36, 1.1, 0.35, [Color(DUST, 0.0), Color(DUST, 0.7), Color(DUST, 0.0)], false, 1.0, true)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 1.0
	dust.emission_ring_inner_radius = 0.6
	dust.emission_ring_height = 0.1
	dust.direction = Vector3(1, 0.3, 0)
	dust.spread = 180.0
	dust.flatness = 0.8
	dust.initial_velocity_min = 3.5
	dust.initial_velocity_max = 6.0
	dust.damping_min = 4.0
	dust.damping_max = 6.0
	dust.gravity = Vector3(0, 0.4, 0)
	dust.position = Vector3(0, 0.3, 0)
	add_child(dust)
	free_later(dust)
	var pebbles := cubes(26, 0.8, 0.1, [Color(STONE, 1.0), Color(STONE_DARK, 1.0), Color(EARTH, 0.0)], false, 1.0, true)
	pebbles.direction = Vector3.UP
	pebbles.spread = 50.0
	pebbles.initial_velocity_min = 3.0
	pebbles.initial_velocity_max = 6.5
	pebbles.gravity = Vector3(0, -14.0, 0)
	pebbles.position = Vector3(0, 0.2, 0)
	add_child(pebbles)
	free_later(pebbles)
