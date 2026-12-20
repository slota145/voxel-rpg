extends EnchantFx
## Riposta (steel, on a block or parry): a ghostly steel sword appears over the attacker, raised high, and
## cuts down across it in one fast stroke – a bright crescent left in the air, sparks and metal chips flying
## – a strong blow that knocks it back and cracks its armour (EnemyStatus cracks). Stronger after a parry.
## Then the sword breaks up into glints.

const APPEAR := 0.16
const SWING := 0.13
const LIFE := 0.85
## Raised and finished angles of the stroke (radians around the line from the player to the enemy).
const RAISED := -2.0
const DONE := 1.3

var _pivot := Node3D.new()
var _blade_mat := glow(STEEL_GLINT, 1.3, 0.0)
var _edge_mat := glow(Color.WHITE, 1.8, 0.0)
var _arc: MeshInstance3D
var _arc_mat := glow(STEEL_GLINT, 1.7, 0.0)
var _length := 2.0
var _struck := false
var _light: OmniLight3D


func begin() -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	var p := player()
	var from := p.global_position if p else origin
	var to := target.global_position
	var along := Vector3(to.x - from.x, 0, to.z - from.z)
	if along.length() < 0.1:
		along = forward
	along = along.normalized()
	global_position = to - along * (target.radius() + 0.2)
	basis = Basis.looking_at(along, Vector3.UP)
	_length = 1.6 + target.type.size * 0.8
	add_child(_pivot)
	_pivot.position = Vector3(0, target.type.size * 0.5 + 0.5, 0)
	_pivot.rotation.z = RAISED
	var w := 0.3 + target.type.size * 0.05
	box(Vector3(w, _length, 0.04), _blade_mat, Vector3(0, _length * 0.5 + 0.35, 0), _pivot)
	box(Vector3(0.04, _length * 0.95, 0.06), _edge_mat, Vector3(-w * 0.5, _length * 0.5 + 0.35, 0), _pivot)
	var tip := box(Vector3(w * 0.72, w * 0.72, 0.04), _blade_mat, Vector3(0, _length + 0.35, 0), _pivot)
	tip.rotation.z = PI / 4
	box(Vector3(w * 3.2, 0.1, 0.12), _blade_mat, Vector3(0, 0.3, 0), _pivot)  # the guard
	box(Vector3(0.09, 0.4, 0.09), _blade_mat, Vector3(0, 0.08, 0), _pivot)  # the hilt
	_pivot.scale = Vector3.ONE * 0.6
	var glints := cubes(18, 0.4, 0.06, [Color(Color.WHITE, 1.0), Color(STEEL_GLINT, 0.8), Color(STEEL_GLINT, 0.0)], true, 2.2, true)
	glints.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	glints.emission_box_extents = Vector3(0.3, _length * 0.5, 0.1)
	glints.spread = 180.0
	glints.initial_velocity_min = 0.3
	glints.initial_velocity_max = 1.0
	glints.gravity = Vector3.ZERO
	glints.position = Vector3(0, _length * 0.5 + 0.35, 0)
	_pivot.add_child(glints)
	free_later(glints)
	_arc = add_mesh(ArrayMesh.new(), _arc_mat)
	_light = flash(STEEL_GLINT, 0.0, 6.0, Vector3(0, 1.2, 0))


func _process(delta: float) -> void:
	if _arc == null:
		return
	_t += delta
	var appear := clampf(_t / APPEAR, 0.0, 1.0)
	var k := clampf((_t - APPEAR) / SWING, 0.0, 1.0)
	var swing := 1.0 - pow(1.0 - k, 3.0)
	var fade := clampf((LIFE - _t) / 0.35, 0.0, 1.0)
	_pivot.rotation.z = lerpf(RAISED, DONE, swing)
	_pivot.scale = Vector3.ONE * lerpf(0.6, 1.0, appear)
	_blade_mat.albedo_color.a = 0.9 * appear * fade
	_edge_mat.albedo_color.a = 0.95 * appear * fade
	if k > 0.0:
		_arc.mesh = _crescent(swing)
		_arc_mat.albedo_color.a = 0.85 * clampf(1.0 - (_t - APPEAR - SWING) / 0.3, 0.0, 1.0)
	if k >= 0.5 and not _struck:
		_struck = true
		_strike()
	_light.light_energy = 4.0 * clampf(1.0 - absf(_t - APPEAR - SWING * 0.5) / 0.2, 0.0, 1.0)
	if _t >= LIFE:
		queue_free()


## The bright crescent the sword's tip leaves, from where it started to where it is now.
func _crescent(swing: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var steps := 10
	var start := RAISED + 0.4
	var now := lerpf(RAISED, DONE, swing)
	for i in steps + 1:
		var a := lerpf(start, now, float(i) / steps)
		var r := _length * (0.75 + 0.1 * float(i) / steps)
		points.append(_pivot.position + Vector3(-sin(a) * r, cos(a) * r, 0))
	return line_mesh(points, 0.12)


func _strike() -> void:
	if not is_instance_valid(target) or target.is_dead():
		return
	var at := chest(target)
	hit(target, 1.0, true, global_position + basis.z)  # from the player's side: knocked away
	var sparks := spark_burst(26, STEEL_GLINT, 6.0, 0.08)
	get_parent().add_child(sparks)
	sparks.global_position = at
	free_later(sparks)
	var chips := cubes(14, 0.6, 0.08, [Color(STEEL, 1.0), Color(STEEL_DARK, 0.0)], false, 1.3, true)
	chips.spread = 180.0
	chips.initial_velocity_min = 2.0
	chips.initial_velocity_max = 4.5
	chips.gravity = Vector3(0, -12.0, 0)
	get_parent().add_child(chips)
	chips.global_position = at
	free_later(chips)
