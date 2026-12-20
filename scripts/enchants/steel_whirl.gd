extends EnchantFx
## Stalowy Wir (steel, on a roll): ghostly steel blades whirl around the rolling player (enchant.size m out)
## for enchant.duration seconds, leaving bright trails and sparks; every enemy they pass through is cut once
## and its armour cracks (EnemyStatus cracks). It follows the player.

const BLADES := 4
const TURNS := 3.2  # turns a second
const GROW := 0.1
const FADE := 0.2

var _ring := Node3D.new()
var _blade_mat := glow(STEEL_GLINT, 1.25, 0.9)
var _edge_mat := glow(Color.WHITE, 1.8, 0.95)
var _trail_mat := glow(STEEL_GLINT, 1.6, 0.0)
var _trail: MeshInstance3D
var _sparks: CPUParticles3D
var _struck: Array[Enemy] = []


func begin() -> void:
	rotation = Vector3.ZERO
	add_child(_ring)
	_ring.position = Vector3(0, 0.75, 0)
	var r := maxf(enchant.size, 1.0)
	for i in BLADES:
		var holder := Node3D.new()
		_ring.add_child(holder)
		holder.rotation.y = TAU * i / BLADES
		var blade := Node3D.new()
		holder.add_child(blade)
		blade.position = Vector3(0, 0, -r)
		blade.rotation = Vector3(0, 0, 0.35)  # leaning, cutting edge forward
		box(Vector3(1.3, 0.3, 0.05), _blade_mat, Vector3.ZERO, blade)
		box(Vector3(1.25, 0.06, 0.07), _edge_mat, Vector3(0, 0.15, 0), blade)
		var tip := box(Vector3(0.22, 0.22, 0.05), _blade_mat, Vector3(-0.65, 0, 0), blade)
		tip.rotation.z = PI / 4
	_trail = add_mesh(_circle(r), _trail_mat, Vector3(0, 0.75, 0))
	_sparks = cubes(30, 0.35, 0.06, [Color(Color.WHITE, 1.0), Color(STEEL_GLINT, 0.8), Color(STEEL_GLINT, 0.0)], true, 2.2)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparks.emission_ring_axis = Vector3.UP
	_sparks.emission_ring_radius = r
	_sparks.emission_ring_inner_radius = r - 0.2
	_sparks.emission_ring_height = 0.2
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 0.5
	_sparks.initial_velocity_max = 2.0
	_sparks.gravity = Vector3(0, -4.0, 0)
	_sparks.position = Vector3(0, 0.75, 0)
	add_child(_sparks)
	_ring.scale = Vector3.ONE * 0.2
	_follow()


## A flat ring of boxes (the blades' trail).
static func _circle(r: float) -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 24:
		var a := TAU * i / 24.0
		points.append(Vector3(cos(a) * r, 0, sin(a) * r))
	return line_mesh(points, 0.07, true)


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position


func _process(delta: float) -> void:
	_t += delta
	_follow()
	var life := maxf(enchant.duration, 0.3)
	var grow := clampf(_t / GROW, 0.0, 1.0)
	var fade := clampf((life - _t) / FADE, 0.0, 1.0)
	_ring.rotation.y -= TAU * TURNS * delta
	_ring.scale = Vector3.ONE * lerpf(0.2, 1.0, grow) * lerpf(0.7, 1.0, fade)
	_blade_mat.albedo_color.a = 0.9 * fade
	_edge_mat.albedo_color.a = 0.95 * fade
	_trail_mat.albedo_color.a = 0.3 * grow * fade
	_trail.scale = _ring.scale
	if fade > 0.3:
		for enemy in enemies_near(global_position, enchant.size + 0.4):
			if enemy in _struck:
				continue
			_struck.append(enemy)
			hit(enemy, 1.0, false, global_position)
			var burst := spark_burst(12, STEEL_GLINT, 4.0, 0.07)
			get_parent().add_child(burst)
			burst.global_position = chest(enemy)
			free_later(burst)
	if _t >= life:
		leave(_sparks)
		queue_free()
