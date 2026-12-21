extends EnchantFx
## Oślepiający Błysk (light, on a block or parry): the shield flares up like a small sun – a starburst at the
## shield and beams of light fanning out ahead (enchant.size m long, HALF_ANGLE wide). The enemies in the
## beams are hurt and dazzled (EnemyStatus glare; after a parry so much that they go blind).

const HALF_ANGLE := deg_to_rad(50.0)
const RAYS := 11
const LIFE := 0.55

var _rays: Array[MeshInstance3D] = []
var _ray_mat := glow(LIGHT, 1.5, 0.0)
var _core_mat := glow(LIGHT_CORE, 2.0, 0.0)
var _star := Node3D.new()
var _light: OmniLight3D


func begin() -> void:
	var p := player()
	if p:
		global_position = p.global_position
	var dir := Vector3(forward.x, 0, forward.z)
	var from: Variant = answer.get("from", null)
	if from is Vector3 and p:
		var toward: Vector3 = (from as Vector3) - p.global_position
		toward.y = 0.0
		if toward.length() > 0.3:
			dir = toward
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	basis = Basis.looking_at(dir, Vector3.UP)
	var shield := Vector3(0, 1.0, -0.55)
	for i in RAYS:
		var a := lerpf(-HALF_ANGLE, HALF_ANGLE, float(i) / (RAYS - 1)) + randf_range(-0.05, 0.05)
		var tilt := randf_range(-0.18, 0.12)
		var length := enchant.size * randf_range(0.75, 1.0)
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.position = shield
		pivot.rotation = Vector3(tilt, a, 0)
		var w := randf_range(0.12, 0.3)
		var ray := box(Vector3(w, w * 0.5, length), _ray_mat, Vector3(0, 0, -length * 0.5), pivot)
		ray.scale = Vector3(1, 1, 0.01)
		_rays.append(ray)
	add_child(_star)
	_star.position = shield
	for k in 4:  # a starburst of crossed beams at the shield
		var beam := box(Vector3(1.8, 0.12, 0.12), _core_mat, Vector3.ZERO, _star)
		beam.rotation = Vector3(0, 0, PI / 4 * k)
	_star.rotation.y = 0.0
	var core := box(Vector3(0.5, 0.5, 0.5), _core_mat, Vector3.ZERO, _star)
	core.rotation = Vector3(PI / 4, PI / 4, 0)
	var motes := spark_burst(34, LIGHT, 8.0, 0.08)
	motes.direction = Vector3(0, 0.1, -1)
	motes.spread = 50.0
	motes.position = shield
	add_child(motes)
	free_later(motes)
	_light = flash(LIGHT, 7.0, enchant.size + 2.0, shield)
	var ahead := -basis.z
	for enemy in enemies_near(global_position, enchant.size):
		var to := enemy.global_position - global_position
		to.y = 0.0
		if to.length() > 0.6 and absf(ahead.signed_angle_to(to.normalized(), Vector3.UP)) > HALF_ANGLE + 0.15:
			continue
		hit(enemy, 1.0, false, global_position)


func _process(delta: float) -> void:
	_t += delta
	var out := clampf(_t / 0.08, 0.0, 1.0)
	var fade := clampf(1.0 - (_t - 0.1) / (LIFE - 0.1), 0.0, 1.0)
	for ray in _rays:
		ray.scale = Vector3(1.0 + (1.0 - fade) * 0.8, 1.0, maxf(0.01, out))
	_ray_mat.albedo_color.a = 0.55 * fade * fade
	_core_mat.albedo_color.a = 0.95 * fade
	_star.scale = Vector3.ONE * (0.4 + out * 0.8 + (1.0 - fade) * 0.4)
	_star.rotation.z += delta * 3.0
	_light.light_energy = 7.0 * fade
	if _t >= LIFE:
		queue_free()
