extends EnchantFx
## Bariera Światła (light, when struck): a dome of golden tiles of light closes around the player and soaks up
## damage (enchant.guard of full health, less at lower levels; see PlayerCombat.add_barrier) for
## enchant.duration seconds; it shivers brighter when it soaks up a blow. When it breaks or fades it bursts in
## a flash that hurts and dazzles the enemies around (enchant.size m; EnemyStatus glare). A newer barrier
## replaces the older one.

const GROUP := "light_barrier"
const RADIUS := 1.15
const GROW := 0.15
const BURST := 0.45

var _dome := Node3D.new()
var _tile_mat := glow(LIGHT, 1.5, 0.0)
var _edge_mat := glow(LIGHT_CORE, 1.8, 0.0)
var _ring: MeshInstance3D
var _ring_mat := glow(LIGHT, 1.6, 0.0)
var _light: OmniLight3D
var _last := 0.0
var _shiver := 0.0
var _bursting := false
var _burst_t := 0.0


func begin() -> void:
	for other in get_tree().get_nodes_in_group(GROUP):
		if other != self:
			other.queue_free()
	add_to_group(GROUP)
	if is_instance_valid(combat):
		combat.add_barrier(combat.vitals.max_health * enchant.guard * level_part, maxf(enchant.duration, 0.5))
		_last = combat.barrier
	add_child(_dome)
	_dome.position = Vector3(0, 0.75, 0)
	# tiles on rings of latitude, each facing out
	for ring in [[-0.25, 12], [0.2, 12], [0.62, 9], [1.05, 5]]:
		var lat: float = ring[0]
		var count: int = ring[1]
		for i in count:
			var lon := TAU * (i + 0.5 * (int(lat * 10) % 2)) / count
			var out := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var tile := box(Vector3(0.5, 0.42, 0.03) * (1.0 - lat * 0.2), _tile_mat, out * RADIUS, _dome)
			tile.basis = Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.95 else Vector3.RIGHT)
			var edge := box(Vector3(0.5, 0.04, 0.04) * (1.0 - lat * 0.2), _edge_mat, Vector3(0, 0.2, 0), tile)
			edge.position.y = 0.21 * (1.0 - lat * 0.2)
	box(Vector3(0.3, 0.3, 0.3), _edge_mat, Vector3(0, RADIUS, 0), _dome).rotation = Vector3(PI / 4, 0, PI / 4)
	_dome.scale = Vector3.ONE * 0.3
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 4
	_ring = add_mesh(torus, _ring_mat, Vector3(0, 0.06, 0))
	_ring.scale = Vector3(RADIUS, 2.0, RADIUS)
	_light = flash(LIGHT, 1.5, 4.0, Vector3(0, 1.0, 0))
	var motes := spark_burst(20, LIGHT, 3.0, 0.07)
	motes.position = Vector3(0, 1.0, 0)
	add_child(motes)
	free_later(motes)
	_follow()


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position


func _process(delta: float) -> void:
	_t += delta
	_follow()
	if _bursting:
		_burst_t += delta
		var k := clampf(_burst_t / BURST, 0.0, 1.0)
		var r := lerpf(RADIUS, enchant.size + 0.5, 1.0 - pow(1.0 - k, 2.0))
		_ring.scale = Vector3(r, 2.0, r)
		_ring_mat.albedo_color.a = 0.9 * (1.0 - k)
		_dome.scale = Vector3.ONE * (1.0 + k * 0.6)
		_tile_mat.albedo_color.a = 0.5 * (1.0 - k)
		_edge_mat.albedo_color.a = 0.9 * (1.0 - k)
		_light.light_energy = 5.0 * (1.0 - k)
		if k >= 1.0:
			queue_free()
		return
	var grow := clampf(_t / GROW, 0.0, 1.0)
	_dome.scale = Vector3.ONE * lerpf(0.3, 1.0, 1.0 - pow(1.0 - grow, 3.0))
	_dome.rotation.y += delta * 0.6
	var left := combat.barrier if is_instance_valid(combat) else 0.0
	if left < _last - 0.01:
		_shiver = 1.0  # it soaked up a blow
	_last = left
	_shiver = maxf(0.0, _shiver - delta * 4.0)
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	_tile_mat.albedo_color.a = (0.22 + 0.06 * pulse + 0.35 * _shiver) * grow
	_edge_mat.albedo_color.a = (0.6 + 0.3 * _shiver) * grow
	_ring_mat.albedo_color.a = 0.5 * grow
	_dome.position.x = sin(_t * 70.0) * 0.04 * _shiver
	_light.light_energy = 1.2 + 2.5 * _shiver
	if _t > GROW and (left <= 0.0 or not is_instance_valid(combat) or combat.is_dead()):
		_burst()


## It breaks or fades: a flash of light that hurts and dazzles the enemies around.
func _burst() -> void:
	_bursting = true
	Sfx.play(self, "blinding_flash", global_position + Vector3(0, 1.0, 0), -5.0, 0.1)
	var sparks := spark_burst(40, LIGHT, 7.0, 0.09)
	sparks.position = Vector3(0, 1.0, 0)
	add_child(sparks)
	free_later(sparks)
	for enemy in enemies_near(global_position, enchant.size):
		hit(enemy, 1.0, false, global_position)
