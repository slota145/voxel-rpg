class_name StatusView
extends Node3D
## How an enemy's states look (EnemyStatus): burning – flames and smoke rising from its body, more with more
## stacks; charge – small lightning arcs crackling over the body and blue sparks, more with more stacks.
## A child of the Enemy, made when it first gets a state.

const ARCS := 3
const ARC_EVERY := 0.07

var status: EnemyStatus
var _size := 1.0
var _height := 1.0
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _arcs: Array[MeshInstance3D] = []
var _arc_t := 0.0
var _arc_material := EnchantFx.glow(EnchantFx.STORM_HALO, 2.0, 0.95)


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
	var burning := status.burning()
	_flames.emitting = burning
	_smoke.emitting = burning
	if burning:
		var heat := clampf(0.6 + 0.4 * status.burns.size() / float(EnemyStatus.MAX_BURNS), 0.0, 1.0)
		_flames.scale_amount_min = 0.6 * heat
		_flames.scale_amount_max = 1.5 * heat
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
