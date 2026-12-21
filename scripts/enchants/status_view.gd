class_name StatusView
extends Node3D
## How an enemy's states look (EnemyStatus): burning – flames and smoke rising from its body, more with more
## stacks; charge – small lightning arcs crackling over the body and blue sparks, more with more stacks;
## bleeding – drops of blood dripping and spurting from the body; chill – frost flakes drifting off it (the
## body itself turns blue, see Enemy); frozen – a crystal of ice blocks around the body that pops into place
## and bursts into shards when it melts; entanglement – vines wound around the legs, one more with each
## stack, and thick roots out of the ground while it is rooted; cracked armour – glowing cracks over the
## body, one more with each stack, chipping metal bits off; daze – pebbles circling at its feet, one per stack,
## and stars circling over its head while stunned; glare – golden motes about its head, and a blazing band
## over its eyes while blinded.
## A child of the Enemy, made when it first gets a state.

const ARCS := 3
const ARC_EVERY := 0.07
const FLARE_EVERY := 0.35

var status: EnemyStatus
var _size := 1.0
var _height := 1.0
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _arcs: Array[MeshInstance3D] = []
var _arc_t := 0.0
var _arc_material := EnchantFx.glow(EnchantFx.STORM_HALO, 2.0, 0.95)
var _drips: CPUParticles3D
var _frost: CPUParticles3D
var _crystal := Node3D.new()
var _crystal_t := 0.0
var _was_frozen := false
var _flare_t := 10.0
var _vines: Array[MeshInstance3D] = []
var _roots := Node3D.new()
var _roots_t := 0.0
var _was_rooted := false
var _leaves: CPUParticles3D
var _cracks: Array[MeshInstance3D] = []
var _shown_cracks := 0
var _pebbles: Array[MeshInstance3D] = []
var _stars := Node3D.new()
var _glare: CPUParticles3D
var _blindfold: MeshInstance3D
var _spin := 0.0


func setup(enemy_status: EnemyStatus, body_size: float, body_height: float) -> void:
	status = enemy_status
	_size = body_size
	_height = body_height
	var half := Vector3(_size * 0.4, _height * 0.35, _size * 0.4)
	_flames = EnchantFx.flames(36, half, 2.2, 0.7, 0.22 * clampf(_size, 0.8, 1.6))
	_flames.position = Vector3(0, _height * 0.45, 0)
	_flames.emitting = false
	add_child(_flames)
	_smoke = EnchantFx.smoke(8, half * 0.8, 1.3, 0.3 * clampf(_size, 0.8, 1.6))
	_smoke.position = Vector3(0, _height * 0.85, 0)
	_smoke.emitting = false
	add_child(_smoke)
	_sparks = EnchantFx.cubes(10, 0.3, 0.06, [Color(Color.WHITE, 1.0), Color(EnchantFx.STORM, 0.8), Color(EnchantFx.STORM, 0.0)], true, 2.4)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = half
	_sparks.position = Vector3(0, _height * 0.5, 0)
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 2.5
	_sparks.gravity = Vector3.ZERO
	_sparks.emitting = false
	add_child(_sparks)
	_drips = EnchantFx.cubes(22, 0.8, 0.12, [Color(EnchantFx.BLOOD[0], 1.0), Color(EnchantFx.BLOOD[1], 1.0),
		Color(EnchantFx.BLOOD[2], 0.0)], false, 1.15)
	_drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drips.emission_box_extents = Vector3(_size * 0.4, _height * 0.25, _size * 0.4)
	_drips.position = Vector3(0, _height * 0.6, 0)
	_drips.direction = Vector3.UP
	_drips.spread = 70.0
	_drips.initial_velocity_min = 0.5
	_drips.initial_velocity_max = 2.0
	_drips.gravity = Vector3(0, -12.0, 0)
	_drips.emitting = false
	add_child(_drips)
	_frost = EnchantFx.cubes(10, 1.2, 0.08, [Color(EnchantFx.FROST, 0.0), Color(EnchantFx.FROST, 0.95),
		Color(EnchantFx.ICE, 0.0)], false, 1.3)
	_frost.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_frost.emission_box_extents = half * 1.1
	_frost.position = Vector3(0, _height * 0.5, 0)
	_frost.spread = 180.0
	_frost.initial_velocity_min = 0.1
	_frost.initial_velocity_max = 0.4
	_frost.gravity = Vector3(0, -0.4, 0)
	_frost.emitting = false
	add_child(_frost)
	_build_crystal()
	_build_vines()
	_build_cracks()
	_build_earth_and_light()
	for i in ARCS:
		var arc := MeshInstance3D.new()
		arc.material_override = _arc_material
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arc.layers = Enemy.CHARACTER_LAYER
		add_child(arc)
		_arcs.append(arc)


func _process(delta: float) -> void:
	if status == null:
		return
	_flare_t += delta
	var burning := status.burning()
	_flames.emitting = burning
	_smoke.emitting = burning
	if burning:
		var heat := clampf(0.6 + 0.4 * status.burns.size() / float(EnemyStatus.MAX_BURNS), 0.0, 1.0)
		_flames.scale_amount_min = 0.6 * heat
		_flames.scale_amount_max = 1.5 * heat
	_drips.emitting = status.bleeding()
	if status.bleeding():
		var flow := clampf(0.5 + 0.5 * status.bleeds.size() / 4.0, 0.0, 1.5)
		_drips.scale_amount_max = 1.2 * flow
	_frost.emitting = status.chill > 0 or status.is_frozen()
	_update_crystal(delta)
	_update_vines(delta)
	_update_cracks()
	_update_earth_and_light(delta)
	var charge := float(status.shock) / EnemyStatus.MAX_SHOCK
	_sparks.emitting = status.shock > 0
	if status.shock > 0:
		_sparks.scale_amount_max = 0.8 + charge
	_arc_t -= delta
	if _arc_t <= 0.0:
		_arc_t = ARC_EVERY
		var shown := 0 if status.shock == 0 else clampi(1 + status.shock / 4, 1, ARCS)
		for i in _arcs.size():
			var arc := _arcs[i]
			arc.visible = i < shown and randf() < 0.8
			if arc.visible:
				arc.mesh = EnchantFx.line_mesh(EnchantFx.bolt_points(_body_point(), _body_point(), 4, 0.14 * _size), 0.06)


## A random point on the body's outside.
func _body_point() -> Vector3:
	var a := randf() * TAU
	return Vector3(cos(a) * _size * 0.45, randf_range(0.15, 0.95) * _height, sin(a) * _size * 0.45)


## The ice crystal for freezing: big see-through blocks around the body, a few leaning out like shards.
func _build_crystal() -> void:
	add_child(_crystal)
	_crystal.visible = false
	var body := EnchantFx.ice(0.55)
	var edge := EnchantFx.glow(EnchantFx.FROST, 1.3, 0.5)
	var w := _size * 1.1
	var h := _height * 1.15
	_crystal_box(Vector3(w, h, w), body, Vector3(0, h * 0.5, 0), Vector3(0, 0.3, 0))
	_crystal_box(Vector3(w * 0.9, h * 0.8, w * 0.9), body, Vector3(0, h * 0.42, 0), Vector3(0, 1.1, 0.05))
	for i in 5:
		var a := TAU * i / 5.0 + randf_range(-0.3, 0.3)
		var s := randf_range(0.35, 0.6) * w
		var at := Vector3(cos(a) * w * 0.5, randf_range(0.15, 0.7) * h, sin(a) * w * 0.5)
		_crystal_box(Vector3(s * 0.5, s * 1.4, s * 0.5), body, at, Vector3(cos(a + PI / 2) * 0.5, a, sin(a + PI / 2) * 0.5))
	for i in 3:
		var a := randf() * TAU
		_crystal_box(Vector3(0.04, h * 0.7, 0.04), edge, Vector3(cos(a) * w * 0.48, h * 0.45, sin(a) * w * 0.48), Vector3(0, 0, randf_range(-0.2, 0.2)))


func _crystal_box(size: Vector3, material: Material, at: Vector3, turn: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation = turn
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = Enemy.CHARACTER_LAYER
	_crystal.add_child(m)


## The crystal pops in when the enemy freezes (a real freeze, not a steady enemy's slow) and bursts when it
## melts.
func _update_crystal(delta: float) -> void:
	var frozen := status.is_frozen() and status.solid
	if frozen and not _was_frozen:
		_crystal_t = 0.0
		_crystal.rotation.y = randf() * TAU
		_burst(16, 0.08)
	elif _was_frozen and not frozen:
		_burst(30, 0.12)
	_was_frozen = frozen
	_crystal.visible = frozen
	if frozen:
		_crystal_t += delta
		var k := clampf(_crystal_t / 0.15, 0.0, 1.0)
		_crystal.scale = Vector3.ONE * (k * (1.0 + sin(k * PI) * 0.2))


## Shards of ice flying off (freezing and melting).
func _burst(amount: int, size: float) -> void:
	var shards := EnchantFx.cubes(amount, 0.6, size, [Color(EnchantFx.FROST, 1.0), Color(EnchantFx.ICE, 0.9),
		Color(EnchantFx.ICE_DEEP, 0.0)], false, 1.3, true)
	shards.position = Vector3(0, _height * 0.5, 0)
	shards.spread = 180.0
	shards.initial_velocity_min = 1.5
	shards.initial_velocity_max = 4.0
	shards.gravity = Vector3(0, -12.0, 0)
	add_child(shards)
	EnchantFx.free_later(shards)


## Vines (one per entanglement stack) wound around the lower body, and roots that grow out of the ground
## around it when it is rooted.
func _build_vines() -> void:
	var green := EnchantFx.solid(EnchantFx.LEAF[1], 0.0, 0.25)
	var leaf := EnchantFx.solid(EnchantFx.LEAF[0], 0.0, 0.35)
	var r := _size * 0.5
	for i in EnemyStatus.ROOT_AT:
		var points := PackedVector3Array()
		var start := TAU * i / EnemyStatus.ROOT_AT + randf_range(-0.4, 0.4)
		var low := randf_range(0.05, 0.25) * _height
		var high := low + randf_range(0.25, 0.45) * _height
		for k in 9:
			var t := k / 8.0
			var a := start + t * TAU * 0.9 * (1 if i % 2 == 0 else -1)
			points.append(Vector3(cos(a) * r, lerpf(low, high, t), sin(a) * r))
		var vine := MeshInstance3D.new()
		vine.mesh = EnchantFx.line_mesh(points, 0.07 * clampf(_size, 0.8, 1.6))
		vine.material_override = green
		vine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vine.layers = Enemy.CHARACTER_LAYER
		vine.visible = false
		add_child(vine)
		for k in 3:  # a few leaves on it
			var p := points[2 + k * 2]
			var l := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.14, 0.03, 0.09) * clampf(_size, 0.8, 1.4)
			l.mesh = mesh
			l.material_override = leaf
			l.position = p * 1.08
			l.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
			l.layers = Enemy.CHARACTER_LAYER
			vine.add_child(l)
		_vines.append(vine)
	add_child(_roots)
	_roots.visible = false
	var bark := EnchantFx.solid(EnchantFx.BARK)
	for i in 6:
		var a := TAU * i / 6.0 + randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var points := PackedVector3Array()
		for k in 6:
			var t := k / 5.0
			var reach := lerpf(r * 2.2, r * 0.85, sqrt(t))
			var turn := out.rotated(Vector3.UP, t * 1.2)
			points.append(turn * reach + Vector3(0, -0.15 + t * _height * 0.65, 0))
		var root := MeshInstance3D.new()
		root.mesh = EnchantFx.line_mesh(points, 0.18 * clampf(_size, 0.8, 1.6))
		root.material_override = bark if i % 2 == 0 else green
		root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.layers = Enemy.CHARACTER_LAYER
		_roots.add_child(root)
	_leaves = EnchantFx.cubes(8, 1.1, 0.09, [Color(EnchantFx.LEAF[0], 0.0), Color(EnchantFx.LEAF[1], 0.95),
		Color(EnchantFx.LEAF[2], 0.0)], false, 1.15)
	_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaves.emission_box_extents = Vector3(r, _height * 0.2, r)
	_leaves.position = Vector3(0, _height * 0.3, 0)
	_leaves.spread = 180.0
	_leaves.initial_velocity_min = 0.2
	_leaves.initial_velocity_max = 0.6
	_leaves.gravity = Vector3(0, -1.0, 0)
	_leaves.emitting = false
	add_child(_leaves)


func _update_vines(delta: float) -> void:
	for i in _vines.size():
		_vines[i].visible = i < status.entangle or status.is_rooted()
	_leaves.emitting = status.entangle > 0 or status.is_rooted()
	var rooted := status.is_rooted()
	if rooted and not _was_rooted:
		_roots_t = 0.0
		_roots.rotation.y = randf() * TAU
		_dirt_burst()
	_was_rooted = rooted
	_roots.visible = rooted
	if rooted:
		_roots_t += delta
		var k := clampf(_roots_t / 0.2, 0.0, 1.0)
		var sink := clampf(status.rooted / 0.25, 0.0, 1.0)  # draws back into the ground at the end
		_roots.scale = Vector3(1.0, maxf(0.01, k * (1.0 + sin(k * PI) * 0.15) * sink), 1.0)


## Earth and leaves bursting up as the roots come out.
func _dirt_burst() -> void:
	var bits := EnchantFx.cubes(22, 0.6, 0.1, [Color(EnchantFx.BARK, 1.0), Color(EnchantFx.LEAF[1], 0.9),
		Color(EnchantFx.LEAF[2], 0.0)], false, 1.1, true)
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	bits.emission_ring_axis = Vector3.UP
	bits.emission_ring_radius = _size * 0.8
	bits.emission_ring_inner_radius = _size * 0.4
	bits.emission_ring_height = 0.1
	bits.direction = Vector3.UP
	bits.spread = 35.0
	bits.initial_velocity_min = 2.0
	bits.initial_velocity_max = 4.0
	bits.gravity = Vector3(0, -12.0, 0)
	add_child(bits)
	EnchantFx.free_later(bits)


## Cracks (one per stack) over the body's outside: jagged glowing lines.
func _build_cracks() -> void:
	var glint := EnchantFx.glow(EnchantFx.STEEL_GLINT, 1.6, 0.95)
	var r := _size * 0.5 + 0.02
	for i in EnemyStatus.MAX_CRACKS:
		var a := TAU * i / EnemyStatus.MAX_CRACKS + randf_range(-0.25, 0.25)
		var y := randf_range(0.25, 0.85) * _height
		var a2 := a + randf_range(-0.35, 0.35)
		var from := Vector3(cos(a) * r, y + 0.2 * _height, sin(a) * r)
		var to := Vector3(cos(a2) * r, y - 0.2 * _height, sin(a2) * r)
		var crack := MeshInstance3D.new()
		crack.mesh = EnchantFx.line_mesh(EnchantFx.bolt_points(from, to, 5, 0.1 * _size), 0.04)
		crack.material_override = glint
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crack.layers = Enemy.CHARACTER_LAYER
		crack.visible = false
		add_child(crack)
		_cracks.append(crack)


func _update_cracks() -> void:
	if status.cracks == _shown_cracks:
		return
	if status.cracks > _shown_cracks:
		_chips(6 + 3 * (status.cracks - _shown_cracks))
	_shown_cracks = status.cracks
	for i in _cracks.size():
		_cracks[i].visible = i < _shown_cracks


## Bits of metal chipping off.
func _chips(amount: int) -> void:
	var bits := EnchantFx.cubes(amount, 0.5, 0.07, [Color(Color.WHITE, 1.0), Color(EnchantFx.STEEL, 1.0),
		Color(EnchantFx.STEEL_DARK, 0.0)], false, 1.3, true)
	bits.position = Vector3(0, _height * 0.55, 0)
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bits.emission_sphere_radius = _size * 0.45
	bits.spread = 180.0
	bits.initial_velocity_min = 1.5
	bits.initial_velocity_max = 3.5
	bits.gravity = Vector3(0, -12.0, 0)
	add_child(bits)
	EnchantFx.free_later(bits)


func _build_earth_and_light() -> void:
	var stone := EnchantFx.solid(EnchantFx.STONE)
	for i in EnemyStatus.STUN_AT:
		var p := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * randf_range(0.1, 0.16) * clampf(_size, 0.8, 1.5)
		p.mesh = mesh
		p.material_override = stone
		p.layers = Enemy.CHARACTER_LAYER
		p.visible = false
		add_child(p)
		_pebbles.append(p)
	add_child(_stars)
	_stars.position = Vector3(0, _height + 0.25, 0)
	_stars.visible = false
	var gold := EnchantFx.glow(Color(1.0, 0.85, 0.3), 1.7, 0.95)
	for i in 4:
		var a := TAU * i / 4.0
		var star := Node3D.new()
		star.position = Vector3(cos(a), 0, sin(a)) * (_size * 0.45 + 0.15)
		_stars.add_child(star)
		for k in 2:  # two crossed boxes: a little voxel star
			var b := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.18, 0.06, 0.06)
			b.mesh = mesh
			b.material_override = gold
			b.rotation.z = PI / 4 + k * PI / 2
			b.layers = Enemy.CHARACTER_LAYER
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			star.add_child(b)
	_glare = EnchantFx.cubes(10, 0.7, 0.06, [Color(EnchantFx.LIGHT_CORE, 0.0), Color(EnchantFx.LIGHT, 1.0),
		Color(EnchantFx.LIGHT, 0.0)], true, 2.0)
	_glare.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_glare.emission_sphere_radius = _size * 0.4
	_glare.position = Vector3(0, _height * 0.8, 0)
	_glare.spread = 180.0
	_glare.initial_velocity_min = 0.2
	_glare.initial_velocity_max = 0.6
	_glare.gravity = Vector3(0, 0.4, 0)
	_glare.emitting = false
	add_child(_glare)
	_blindfold = MeshInstance3D.new()
	var band := BoxMesh.new()
	band.size = Vector3(_size * 0.75, 0.12 * clampf(_size, 0.8, 1.5), _size * 0.75)
	_blindfold.mesh = band
	_blindfold.material_override = EnchantFx.glow(EnchantFx.LIGHT_CORE, 1.8, 0.85)
	_blindfold.position = Vector3(0, _height * 0.82, 0)
	_blindfold.layers = Enemy.CHARACTER_LAYER
	_blindfold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blindfold.visible = false
	add_child(_blindfold)


func _update_earth_and_light(delta: float) -> void:
	_spin += delta
	for i in _pebbles.size():
		var p := _pebbles[i]
		p.visible = i < status.daze
		if p.visible:
			var a := _spin * 2.2 + TAU * i / _pebbles.size()
			p.position = Vector3(cos(a) * _size * 0.6, 0.15 + 0.08 * sin(_spin * 5.0 + i), sin(a) * _size * 0.6)
			p.rotation = Vector3(_spin * 3.0, _spin * 2.0, 0)
	_stars.visible = status.is_stunned()
	if _stars.visible:
		_stars.rotation.y = _spin * 4.0
		for star: Node3D in _stars.get_children():
			star.rotation.z = _spin * 6.0
	_glare.emitting = status.glare > 0 or status.is_blinded()
	_blindfold.visible = status.is_blinded()
	if _blindfold.visible:
		_blindfold.scale = Vector3.ONE * (1.0 + 0.08 * sin(_spin * 14.0))


## Pożoga: the burning flares up at once – a burst of flame tongues and embers and a flash of light
## (at most every FLARE_EVERY seconds, so fields of fire don't flood the screen).
func flare() -> void:
	if _flare_t < FLARE_EVERY:
		return
	_flare_t = 0.0
	var burst := EnchantFx.flames(40, Vector3(_size * 0.45, _height * 0.3, _size * 0.45), 5.0, 0.55, 0.26 * clampf(_size, 0.8, 1.6))
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.spread = 40.0
	burst.position = Vector3(0, _height * 0.35, 0)
	add_child(burst)
	EnchantFx.free_later(burst)
	var embers := EnchantFx.spark_burst(22, EnchantFx.FIRE[1], 5.5, 0.08)
	embers.position = Vector3(0, _height * 0.6, 0)
	add_child(embers)
	EnchantFx.free_later(embers)
	var light := OmniLight3D.new()
	light.light_color = EnchantFx.FIRE[1]
	light.light_energy = 4.0
	light.omni_range = 5.0
	light.position = Vector3(0, _height * 0.6, 0)
	add_child(light)
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.45)
	fade.tween_callback(light.queue_free)
