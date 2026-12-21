extends EnchantFx
## Kamienny Krąg (earth, when health falls low; a long wait between): a ring of stone pillars with glowing
## runes bursts out of the ground around the player (enchant.size m out). Enemies inside are thrown out of it,
## hurt and dazed hard (EnemyStatus daze); for enchant.duration seconds the pillars keep enemies out (they
## collide with BARRIER_LAYER, which only enemies feel), then sink back into the ground.

## Physics layer of the pillars (enemies collide with it, the player doesn't).
const BARRIER_LAYER := 16
const RISE := 0.3
const SINK := 0.5
const PUSH := 12.0
const WALL_AT := 0.6
const RUNE := Color(1.0, 0.62, 0.22)

var _pillars: Array[Node3D] = []
var _bodies: Array[StaticBody3D] = []
var _rune_mat := glow(RUNE, 1.8, 0.95)
var _struck := false
var _light: OmniLight3D


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
	var at := global_position
	at.y = ground_y(at)
	global_position = at
	rotation = Vector3.ZERO
	var stone := solid(STONE)
	var dark := solid(STONE_DARK)
	var earth := solid(EARTH)
	var r := maxf(enchant.size, 2.0)
	var count := maxi(8, roundi(TAU * r / 1.15))  # close enough that enemies can't slip between
	for i in count:
		var a := TAU * i / count
		var spot := at + Vector3(cos(a), 0, sin(a)) * r
		var pillar := Node3D.new()
		add_child(pillar)
		pillar.global_position = Vector3(spot.x, ground_y(spot), spot.z)
		pillar.rotation.y = -a + randf_range(-0.15, 0.15)
		var h := randf_range(1.6, 2.3)
		var w := randf_range(0.75, 0.9)
		box(Vector3(w, h * 0.45, w), dark, Vector3(0, h * 0.22, 0), pillar)
		box(Vector3(w * 0.85, h * 0.35, w * 0.85), stone, Vector3(0, h * 0.62, 0), pillar)
		var top := box(Vector3(w * 0.6, h * 0.22, w * 0.6), stone, Vector3(0, h * 0.9, 0), pillar)
		top.rotation = Vector3(randf_range(-0.2, 0.2), randf() * TAU, randf_range(-0.2, 0.2))
		box(Vector3(w * 1.25, 0.2, w * 1.25), earth, Vector3(0, 0.05, 0), pillar)
		box(Vector3(w * 0.5, 0.1, 0.03), _rune_mat, Vector3(0, h * 0.5, -w * 0.5 - 0.01), pillar)  # runes facing in
		box(Vector3(0.08, h * 0.25, 0.03), _rune_mat, Vector3(0, h * 0.62, -w * 0.43 - 0.01), pillar)
		for m: MeshInstance3D in pillar.get_children():
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		pillar.set_meta("height", h)
		pillar.scale = Vector3(1, 0.01, 1)
		_pillars.append(pillar)
		var body := StaticBody3D.new()
		body.collision_layer = 0  # a wall once the thrown-out enemies are past it (WALL_AT)
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(w * 1.1, h + 1.0, w * 1.1)
		shape.shape = b
		shape.position = Vector3(0, h * 0.5, 0)
		body.add_child(shape)
		pillar.add_child(body)
		_bodies.append(body)
	var dust := cubes(48, 1.2, 0.4, [Color(DUST, 0.0), Color(DUST, 0.7), Color(DUST, 0.0)], false, 1.0, true)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = r
	dust.emission_ring_inner_radius = r - 0.4
	dust.emission_ring_height = 0.2
	dust.direction = Vector3.UP
	dust.spread = 70.0
	dust.initial_velocity_min = 1.5
	dust.initial_velocity_max = 3.5
	dust.damping_min = 2.0
	dust.damping_max = 3.0
	dust.gravity = Vector3(0, 0.2, 0)
	dust.position = Vector3(0, 0.3, 0)
	add_child(dust)
	free_later(dust)
	var pebbles := cubes(40, 0.8, 0.11, [Color(STONE, 1.0), Color(EARTH, 1.0), Color(EARTH, 0.0)], false, 1.0, true)
	pebbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	pebbles.emission_ring_axis = Vector3.UP
	pebbles.emission_ring_radius = r
	pebbles.emission_ring_inner_radius = r - 0.5
	pebbles.emission_ring_height = 0.1
	pebbles.direction = Vector3.UP
	pebbles.spread = 40.0
	pebbles.initial_velocity_min = 3.0
	pebbles.initial_velocity_max = 6.0
	pebbles.gravity = Vector3(0, -14.0, 0)
	add_child(pebbles)
	free_later(pebbles)
	_light = flash(RUNE, 0.0, r + 3.0, Vector3(0, 1.2, 0))


func _process(delta: float) -> void:
	_t += delta
	var life := maxf(enchant.duration, 1.0)
	var rise := clampf(_t / RISE, 0.0, 1.0)
	var sink := clampf((_t - RISE - life) / SINK, 0.0, 1.0)
	var up := (1.0 - pow(1.0 - rise, 3.0)) * (1.0 + sin(rise * PI) * 0.12) * (1.0 - sink)
	for pillar in _pillars:
		pillar.scale = Vector3(1, maxf(0.01, up), 1)
	if rise >= 0.4 and not _struck:
		_struck = true
		_throw_out()
	_rune_mat.albedo_color.a = 0.95 * rise * (1.0 - sink) * (0.75 + 0.25 * sin(_t * 6.0))
	_light.light_energy = 1.6 * rise * (1.0 - sink)
	var wall := _t >= WALL_AT and sink < 0.3  # (sinking: no longer a wall)
	for body in _bodies:
		body.collision_layer = BARRIER_LAYER if wall else 0
	if sink >= 1.0:
		queue_free()


## Enemies inside the ring (and on it) are thrown out, hurt and stunned.
func _throw_out() -> void:
	for enemy in enemies_near(global_position, enchant.size + 0.6):
		var away := enemy.global_position - global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3.FORWARD
		hit(enemy, 1.0, false, global_position)
		enemy.push(away.normalized() * PUSH)
