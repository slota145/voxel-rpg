extends EnchantFx
## Burzowy Szept (storm): lightning leaps from the weapon to the hit enemy, then from enemy to enemy
## (enchant.count jumps, each to the nearest enemy not yet struck within enchant.size m), a little weaker each
## time. Every jump is a jagged bolt – a white core in a blue halo with small forks – that flickers, then
## fades; sparks and a blue flash where it strikes. Each struck enemy gets charge (EnemyStatus).

const JUMP_DELAY := 0.08
const BOLT_LIFE := 0.34
const FLICKER := 0.05
const FALLOFF := 0.88

var _struck: Array[Enemy] = []
var _from := Vector3.ZERO
var _jumps := 0
var _next := 0.0
var _done := false
## Each bolt: {"a", "b", "age", "halo", "core", "forks", "redraw"}.
var _bolts: Array[Dictionary] = []
var _halo := glow(STORM_HALO, 1.7, 0.7)
var _core := glow(STORM_CORE, 3.0, 1.0)
var _light: OmniLight3D


func begin() -> void:
	global_transform = Transform3D.IDENTITY  # children are placed in world space
	_from = origin + Vector3(0, 1.15, 0) + forward * 0.7
	_light = flash(STORM, 0.0, 7.0)
	if target == null or target.is_dead():
		target = _next_target()
	if target == null:
		# nothing to strike: a crackle into the air ahead
		_add_bolt(_from, _from + forward * 2.5 + Vector3(0, 0.3, 0))
		_done = true
		return
	_strike(target)


func _strike(enemy: Enemy) -> void:
	var to := chest(enemy)
	_add_bolt(_from, to)
	hit(enemy, pow(FALLOFF, _jumps), false, _from)
	_struck.append(enemy)
	var sparks := spark_burst(14, STORM, 5.0)
	sparks.position = to
	add_child(sparks)
	free_later(sparks)
	_light.position = to
	_light.light_energy = 5.0
	_from = to
	_jumps += 1
	_next = JUMP_DELAY
	if _jumps >= enchant.count:
		_done = true


func _next_target() -> Enemy:
	var best: Enemy = null
	var best_d := enchant.size
	for enemy in living_enemies():
		if enemy in _struck:
			continue
		var d := chest(enemy).distance_to(_from) - enemy.radius()
		if d < best_d:
			best = enemy
			best_d = d
	return best


func _add_bolt(a: Vector3, b: Vector3) -> void:
	var bolt := {"a": a, "b": b, "age": 0.0, "redraw": 0.0}
	bolt["halo"] = add_mesh(null, _halo.duplicate())
	bolt["core"] = add_mesh(null, _core.duplicate())
	bolt["forks"] = add_mesh(null, (bolt["halo"] as MeshInstance3D).material_override)
	_draw(bolt)
	_bolts.append(bolt)


## A new jagged shape for a bolt (it flickers while young).
func _draw(bolt: Dictionary) -> void:
	var a: Vector3 = bolt.a
	var b: Vector3 = bolt.b
	var steps := clampi(int(a.distance_to(b) / 0.45), 4, 14)
	var points := bolt_points(a, b, steps, clampf(a.distance_to(b) * 0.12, 0.15, 0.6))
	(bolt.halo as MeshInstance3D).mesh = line_mesh(points, 0.26)
	(bolt.core as MeshInstance3D).mesh = line_mesh(points, 0.08)
	# two small forks from points along the bolt
	var fork_mesh := ArrayMesh.new()
	for f in 2:
		var at := points[randi_range(1, points.size() - 2)]
		var out := at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.5, 0.2), randf_range(-0.6, 0.6))
		var fork := line_mesh(bolt_points(at, out, 3, 0.15), 0.08)
		if fork.get_surface_count() > 0:
			fork_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fork.surface_get_arrays(0))
	(bolt.forks as MeshInstance3D).mesh = fork_mesh


func _process(delta: float) -> void:
	_t += delta
	if not _done:
		_next -= delta
		if _next <= 0.0:
			var enemy := _next_target()
			if enemy:
				_strike(enemy)
			else:
				_done = true
	for i in range(_bolts.size() - 1, -1, -1):
		var bolt := _bolts[i]
		bolt.age += delta
		var k: float = bolt.age / BOLT_LIFE
		if k >= 1.0:
			for part: String in ["halo", "core", "forks"]:
				(bolt[part] as Node).queue_free()
			_bolts.remove_at(i)
			continue
		bolt.redraw -= delta
		if bolt.redraw <= 0.0 and k < 0.55:
			bolt.redraw = FLICKER
			_draw(bolt)
		var on := k > 0.5 or fmod(bolt.age, 0.07) < 0.05
		var fade := 1.0 - k * k
		(bolt.halo as MeshInstance3D).visible = on
		(bolt.forks as MeshInstance3D).visible = on and k < 0.6
		((bolt.halo as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.75 * fade
		((bolt.core as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = fade
	_light.light_energy = maxf(0.0, _light.light_energy - delta * 18.0)
	if _done and _bolts.is_empty():
		queue_free()
