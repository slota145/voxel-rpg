extends EnchantFx
## Ciernie (nature, when struck): a crown of thorns bursts out of the armour – sharp dark-green spikes in
## every direction, leaves flying – and a thorny vine lashes out at the attacker, hurting it and winding vines
## around it (EnemyStatus entanglement). Enemies right next to the player get smaller thorns (THORN_PART of the
## damage). Then the spikes draw back in.

const SPIKES := 16
const GROW := 0.09
const HOLD := 0.3
const SHRINK := 0.25
const LASH_TIME := 0.16
const LIFE := 0.9
## Part of the damage the small thorns do to enemies near the player (not the attacker).
const THORN_PART := 0.4
## How far the vine reaches for the attacker (m).
const LASH_REACH := 7.0

var _spikes: Array[Node3D] = []
var _lash: MeshInstance3D
var _lash_points := PackedVector3Array()
var _lash_mat := solid(LEAF[1], 0.0, 0.3)
var _attacker: Enemy
var _lashed := false
var _light: OmniLight3D


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
	rotation = Vector3.ZERO
	var dark := solid(LEAF[2], 0.0, 0.15)
	var tip := solid(Color(0.85, 0.95, 0.55), 0.0, 0.6)
	for i in SPIKES:
		var a := TAU * i / SPIKES + randf_range(-0.15, 0.15)
		var tilt := randf_range(-0.35, 0.75)  # mostly out, some up and down
		var dir := Vector3(cos(a) * cos(tilt), sin(tilt), sin(a) * cos(tilt))
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.position = Vector3(0, randf_range(0.6, 1.4), 0) + dir * 0.3
		pivot.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		var length := randf_range(0.55, 0.95)
		box(Vector3(0.09, 0.09, length), dark, Vector3(0, 0, -length * 0.5), pivot)
		box(Vector3(0.05, 0.05, 0.2), tip, Vector3(0, 0, -length - 0.05), pivot)
		pivot.scale = Vector3(1, 1, 0.01)
		_spikes.append(pivot)
	var leaves := cubes(26, 0.8, 0.11, [Color(LEAF[0], 1.0), Color(LEAF[1], 0.9), Color(LEAF[2], 0.0)], false, 1.15, true)
	leaves.position = Vector3(0, 1.0, 0)
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	leaves.emission_sphere_radius = 0.4
	leaves.spread = 180.0
	leaves.initial_velocity_min = 2.5
	leaves.initial_velocity_max = 5.0
	leaves.damping_min = 2.0
	leaves.damping_max = 4.0
	leaves.gravity = Vector3(0, -3.0, 0)
	add_child(leaves)
	free_later(leaves)
	_light = flash(LEAF[0], 2.5, 5.0)
	var who: Variant = answer.get("attacker", null)
	if who is Enemy and is_instance_valid(who) and not (who as Enemy).is_dead():
		_attacker = who
	elif target and not target.is_dead():
		_attacker = target
	if _attacker and _attacker.global_position.distance_to(global_position) > LASH_REACH:
		_attacker = null
	for enemy in enemies_near(global_position, enchant.size):
		if enemy != _attacker:
			hit(enemy, THORN_PART, false, global_position)
	if _attacker:
		_lash = add_mesh(ArrayMesh.new(), _lash_mat)
		_lash.top_level = true
		_lash.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_t += delta
	var out := clampf(_t / GROW, 0.0, 1.0)
	var back := clampf((_t - GROW - HOLD) / SHRINK, 0.0, 1.0)
	var length := out * (1.0 + sin(out * PI) * 0.3) * (1.0 - back)
	for pivot in _spikes:
		pivot.scale = Vector3(1.0 - back * 0.5, 1.0 - back * 0.5, maxf(0.01, length))
	if _lash:
		_update_lash()
	_light.light_energy = 2.5 * maxf(0.0, 1.0 - _t / 0.5)
	if _t >= LIFE:
		queue_free()


## The vine grows out to the attacker along a wavy curve, strikes it, and withers back.
func _update_lash() -> void:
	if not is_instance_valid(_attacker):
		_lash.visible = false
		return
	var from := global_position + Vector3(0, 1.1, 0)
	var to := chest(_attacker)
	var reach := clampf(_t / LASH_TIME, 0.0, 1.0)
	var back := clampf((_t - LASH_TIME - 0.3) / 0.3, 0.0, 1.0)
	if reach >= 1.0 and not _lashed:
		_lashed = true
		hit(_attacker, 1.0, false, global_position)
		var burst := spark_burst(14, LEAF[0], 4.0, 0.09)
		add_child(burst)
		burst.global_position = to
		free_later(burst)
	var side := (to - from).cross(Vector3.UP).normalized()
	var points := PackedVector3Array()
	var steps := 12
	var shown := reach * (1.0 - back)
	for i in steps + 1:
		var k := float(i) / steps * shown
		points.append(from.lerp(to, k) + side * sin(k * TAU * 1.5) * 0.35 * (1.0 - k) + Vector3(0, sin(k * PI) * 0.6, 0))
	if points.size() >= 2 and shown > 0.02:
		var mesh := line_mesh(points, 0.12)
		_lash.mesh = mesh
		_lash.visible = true
		# thorns along the vine
		for c in _lash.get_children():
			c.queue_free()
		for i in range(2, points.size() - 1, 2):
			var t := box(Vector3(0.05, 0.22, 0.05), _lash_mat, points[i] + Vector3(0, 0.1, 0), _lash)
			t.rotation = Vector3(sin(i * 1.7) * 0.5, 0, cos(i * 2.3) * 0.5)
	else:
		_lash.visible = false
