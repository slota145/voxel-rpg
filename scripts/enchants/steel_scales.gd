extends EnchantFx
## Stalowa Łuska (steel set bonus): shiny steel scales on the player's body, one for every crack on enemies
## nearby (SetBonuses.scales, up to the set's count); each new one flies in with a glint, and full scales shine.
## bounce(attacker): an enemy's blow bounces back – sparks fly at it and hurt it (the set's power).
## It goes once there have been no scales for a while.

const GROW := 0.15
const EMPTY_TIME := 0.6
const BOUNCE_TIME := 0.18

## Where the scales sit on the chibi body (0.6 x 0.5 x 0.42 m around y 0.52, the head from y 0.78) and how each
## is turned: the back first (the camera mostly looks at it), the shoulders, the chest.
const SPOTS := [
	[Vector3(-0.13, 0.58, 0.24), Vector3(0, 0, PI / 4)],
	[Vector3(0.13, 0.4, 0.24), Vector3(0, 0, PI / 4)],
	[Vector3(-0.33, 0.64, 0), Vector3(PI / 4, 0, 0)],
	[Vector3(0.33, 0.64, 0), Vector3(PI / 4, 0, 0)],
	[Vector3(0, 0.52, -0.24), Vector3(0, 0, PI / 4)],
]

var _scales: Array[MeshInstance3D] = []
var _grow: Array[float] = []
var _empty := 0.0
var _steel := solid(STEEL, 0.85, 0.0)
var _shine := glow(STEEL_GLINT, 1.5, 0.0)
var _bounces: Array[Dictionary] = []  # {"node", "age", "from", "enemy"}


func begin() -> void:
	for spot: Array in SPOTS:
		var front := (spot[0] as Vector3).z != 0.0
		var size := Vector3(0.24, 0.24, 0.05) if front else Vector3(0.05, 0.24, 0.24)
		var scale_mesh := box(size, _steel, spot[0])
		scale_mesh.rotation = spot[1]
		var edge := box(size * 1.25, _shine, Vector3.ZERO, scale_mesh)
		edge.scale = Vector3.ONE
		scale_mesh.scale = Vector3.ONE * 0.01
		scale_mesh.visible = false
		_scales.append(scale_mesh)
		_grow.append(0.0)
	_follow()


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position
		rotation.y = p.visual.rotation.y


func _process(delta: float) -> void:
	_t += delta
	_follow()
	var have: int = combat.set_bonuses.scales if is_instance_valid(combat) else 0
	var full := is_instance_valid(combat) and combat.set_bonuses.scales_full()
	for i in _scales.size():
		var on := i < have
		if on and not _scales[i].visible:
			_scales[i].visible = true
			_grow[i] = 0.0
		elif not on and _scales[i].visible:
			_scales[i].visible = false
			_pop(_scales[i])
		if on:
			_grow[i] = minf(1.0, _grow[i] + delta / GROW)
			var k := 1.0 - pow(1.0 - _grow[i], 3.0)
			_scales[i].scale = Vector3.ONE * maxf(0.01, k * (1.0 + 0.4 * (1.0 - k)))
	# a glint runs over full scales
	var a := (0.35 + 0.25 * sin(_t * 6.0)) if full else 0.0
	_shine.albedo_color.a = a * 0.6
	_move_bounces(delta)
	_empty = _empty + delta if have == 0 else 0.0
	if _empty > EMPTY_TIME and _bounces.is_empty():
		queue_free()


## A scale falls off: a few steel bits.
func _pop(at: MeshInstance3D) -> void:
	var bits := cubes(6, 0.4, 0.06, [Color(STEEL, 1.0), Color(STEEL_DARK, 0.0)], false, 1.0, true)
	bits.spread = 180.0
	bits.initial_velocity_min = 0.8
	bits.initial_velocity_max = 1.8
	bits.gravity = Vector3(0, -9.0, 0)
	get_parent().add_child(bits)
	bits.global_position = at.global_position
	free_later(bits)


## An enemy's blow bounces off the full scales: steel sparks fly back at it.
func bounce(enemy: Enemy) -> void:
	var from := global_position + Vector3(0, 0.6, 0)
	var burst := spark_burst(22, STEEL_GLINT, 6.0, 0.07)
	get_parent().add_child(burst)
	burst.global_position = from
	free_later(burst)
	var bolt := MeshInstance3D.new()
	bolt.material_override = glow(STEEL_GLINT, 2.2, 0.95)
	bolt.top_level = true
	add_child(bolt)
	bolt.global_transform = Transform3D.IDENTITY
	_bounces.append({"node": bolt, "age": 0.0, "from": from, "enemy": enemy})
	Sfx.play(self, "deflect", from, -5.0, 0.15)


func _move_bounces(delta: float) -> void:
	for b in _bounces.duplicate():
		var node: MeshInstance3D = b.node
		b.age = float(b.age) + delta
		var enemy: Enemy = b.enemy if is_instance_valid(b.enemy) else null
		var k := clampf(float(b.age) / BOUNCE_TIME, 0.0, 1.0)
		if enemy and k < 1.0:
			var to := chest(enemy)
			node.mesh = line_mesh(bolt_points(b.from, (b.from as Vector3).lerp(to, maxf(k, 0.15)), 5, 0.12), 0.05)
			continue
		if enemy:
			hit(enemy, 1.0, false, b.from)
		node.queue_free()
		_bounces.erase(b)
