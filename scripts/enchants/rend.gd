extends EnchantFx
## Rozdarcie (blood): three glowing red claw marks tear across the hit enemy one after another, blood sprays
## out away from the player and drops splash on the ground; the enemy starts bleeding (EnemyStatus bleed
## stacks, shown by its StatusView).

const LIFE := 2.4
const CLAWS := 3
const CLAW_EVERY := 0.05
const CLAW_TIME := 0.32

var _claws: Array[MeshInstance3D] = []
var _claw_mats: Array[StandardMaterial3D] = []
var _splats: Array[MeshInstance3D] = []
var _splat_mat := shade(Color(BLOOD[2], 1.0))
var _light: OmniLight3D


func begin() -> void:
	if target == null or target.is_dead():
		queue_free()
		return
	var at := chest(target)
	global_position = at
	var away := target.global_position - origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else forward
	# faces the player: the claw marks lie across the enemy, facing the camera side
	look_at(at - away, Vector3.UP)
	hit(target, 1.0, false, origin)
	var size := clampf(target.type.size, 0.8, 1.8)
	for i in CLAWS:
		var mat := glow(BLOOD[0].lerp(BLOOD[1], 0.2), 1.25, 0.0)
		var claw := Node3D.new()
		add_child(claw)
		# three parallel, slightly curved slashes from top-left to bottom-right
		var offset := (i - 1) * 0.22 * size
		var points := PackedVector3Array()
		for k in 7:
			var f := k / 6.0
			points.append(Vector3(lerpf(-0.55, 0.55, f) * size + offset * 0.5, lerpf(0.5, -0.5, f) * size + offset,
				-0.55 * size - sin(f * PI) * 0.12))
		var mesh := add_mesh(line_mesh(points, 0.07), mat, Vector3.ZERO, claw)
		mesh.scale = Vector3(1, 1, 1)
		_claws.append(mesh)
		_claw_mats.append(mat)
	var spray := cubes(26, 0.7, 0.1, [Color(BLOOD[0], 1.0), Color(BLOOD[1], 1.0), Color(BLOOD[2], 0.0)], false, 1.1, true)
	spray.direction = Vector3(0, 0.5, 1)  # local: away from the player (we look at the player)
	spray.spread = 35.0
	spray.gravity = Vector3(0, -14.0, 0)
	spray.initial_velocity_min = 2.5
	spray.initial_velocity_max = 5.5
	spray.local_coords = false
	add_child(spray)
	free_later(spray)
	var mist := cubes(10, 0.5, 0.16, [Color(BLOOD[1], 0.6), Color(BLOOD[2], 0.0)], false, 1.0, true)
	mist.spread = 180.0
	mist.initial_velocity_min = 0.4
	mist.initial_velocity_max = 1.2
	mist.gravity = Vector3(0, -1.0, 0)
	add_child(mist)
	free_later(mist)
	# drops land behind the enemy
	var ground := ground_y(target.global_position)
	for i in 6:
		var spot := target.global_position + away * randf_range(0.4, 1.8) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		var s := randf_range(0.12, 0.3)
		var splat := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(s, 0.02, s * randf_range(0.7, 1.4))
		splat.mesh = mesh
		splat.material_override = _splat_mat
		splat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(splat)
		splat.global_position = Vector3(spot.x, ground + 0.03, spot.z)
		splat.global_rotation = Vector3(0, randf() * TAU, 0)
		splat.scale = Vector3.ZERO
		_splats.append(splat)
	_light = flash(BLOOD[1], 2.5, 4.0, Vector3.ZERO)


func _process(delta: float) -> void:
	_t += delta
	for i in _claws.size():
		var k := (_t - i * CLAW_EVERY) / CLAW_TIME
		var mat := _claw_mats[i]
		if k <= 0.0:
			continue
		# the slash cuts in fast (grows along its length), glows, then fades
		_claws[i].scale = Vector3(1.0, 1.0, 1.0) * clampf(k * 4.0, 0.05, 1.0)
		mat.albedo_color.a = clampf(1.0 - (k - 0.3) / 0.7, 0.0, 1.0) * 0.95
	for i in _splats.size():
		var land := clampf((_t - 0.25 - i * 0.04) / 0.12, 0.0, 1.0)
		_splats[i].scale = Vector3.ONE * land
	_splat_mat.albedo_color.a = clampf((LIFE - _t) / 0.6, 0.0, 1.0)
	_light.light_energy = 2.5 * maxf(0.0, 1.0 - _t / 0.35)
	if _t >= LIFE:
		queue_free()
