extends EnchantFx
## Żar (fire): the hit enemy catches fire – a burst of flame tongues and embers leaps up around it, a ring of
## fire flashes on the ground and an orange light flares; then it keeps burning (EnemyStatus burn stacks,
## shown by its StatusView).

const LIFE := 0.7

var _ring: MeshInstance3D
var _ring_mat := glow(FIRE[1], 2.4, 0.9)
var _light: OmniLight3D


func begin() -> void:
	if target == null or target.is_dead():
		queue_free()
		return
	global_position = target.global_position
	rotation = Vector3.ZERO
	hit(target, 1.0, false, origin)
	var size := clampf(target.type.size, 0.8, 1.8)
	var burst := flames(56, Vector3(0.45, 0.25, 0.45) * size, 4.2, 0.6, 0.28)
	burst.one_shot = true
	burst.explosiveness = 0.85
	burst.spread = 35.0
	burst.position = Vector3(0, 0.3, 0)
	add_child(burst)
	free_later(burst)
	var embers := spark_burst(28, FIRE[0], 5.0, 0.08)
	embers.gravity = Vector3(0, 1.5, 0)
	embers.position = Vector3(0, size * 0.6, 0)
	add_child(embers)
	free_later(embers)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.85
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 4
	_ring = add_mesh(ring, _ring_mat, Vector3(0, 0.1, 0))
	_light = flash(FIRE[1], 3.5, 6.0, Vector3(0, 1.0, 0))


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / LIFE, 0.0, 1.0)
	var r := lerpf(0.3, 1.6, 1.0 - pow(1.0 - k, 3.0))
	_ring.scale = Vector3(r, 0.4, r)
	_ring_mat.albedo_color.a = 0.9 * (1.0 - k)
	_light.light_energy = 3.5 * (1.0 - k) * (0.8 + randf() * 0.4)
	if k >= 1.0:
		queue_free()
