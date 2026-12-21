extends EnchantFx
## Anielskie Skrzydła (light set bonus): wings of glowing golden feathers unfold on the player's back for as
## long as SetBonuses.wings_left lasts (healing and speed are SetBonuses' part), beating slowly, with motes of
## light falling off them. feather_at(enemy): a feather of light shoots from a wing at an enemy whose attack
## missed, hurting it (the set's power) and dazzling it (glare).

const GROW := 0.35
const FADE := 0.4
const FEATHERS := 7
## The wing's arm: its length (m) and how steeply it rises.
const ARM := 0.95
const ARM_ANGLE := 0.55
const FEATHER_TIME := 0.22

var _wings: Array[Node3D] = []
var _gold := glow(LIGHT, 1.35, 0.8)
var _core := glow(LIGHT_CORE, 1.7, 0.9)
var _motes: CPUParticles3D
var _light: OmniLight3D
var _ending := false
var _end_t := 0.0
var _side := 1.0
var _flights: Array[Dictionary] = []  # {"node", "age", "from", "enemy"}


func begin() -> void:
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.12 * side, 0.92, 0.3)
		add_child(pivot)
		# the wing's arm rises up and out from the shoulder blade; feathers hang from it, longer towards the tip
		var arm := Vector3(cos(ARM_ANGLE) * side, sin(ARM_ANGLE), 0)
		for j in 3:
			var piece := box(Vector3(0.36, 0.1, 0.06), _core, arm * ARM * (j + 0.5) / 3.0, pivot)
			piece.rotation.z = ARM_ANGLE * side
		for j in FEATHERS:
			var t := (j + 1.0) / FEATHERS
			var feather := Node3D.new()
			feather.position = arm * ARM * t
			feather.rotation.z = lerpf(0.05, 0.75, t) * side
			pivot.add_child(feather)
			var length := lerpf(0.45, 0.95, t)
			box(Vector3(0.12, length, 0.03), _gold if j % 2 else _core, Vector3(0, -length * 0.5, 0), feather)
			box(Vector3(0.04, length * 0.8, 0.04), _core, Vector3(0, -length * 0.45, -0.01), feather)
		pivot.scale = Vector3.ONE * 0.01
		_wings.append(pivot)
	_motes = cubes(18, 1.0, 0.06, [Color(LIGHT_CORE, 0.9), Color(LIGHT, 0.7), Color(LIGHT, 0.0)], true, 2.0)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(0.9, 0.3, 0.1)
	_motes.direction = Vector3.DOWN
	_motes.spread = 25.0
	_motes.initial_velocity_min = 0.2
	_motes.initial_velocity_max = 0.6
	_motes.gravity = Vector3(0, -0.8, 0)
	_motes.position = Vector3(0, 0.9, 0.35)
	add_child(_motes)
	_light = flash(LIGHT, 1.0, 4.0, Vector3(0, 1.0, 0.4))
	_follow()


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position
		rotation.y = p.visual.rotation.y


func _process(delta: float) -> void:
	_t += delta
	_follow()
	var left: float = combat.set_bonuses.wings_left if is_instance_valid(combat) else 0.0
	if not _ending and left <= 0.0:
		_ending = true
		_motes.emitting = false
	var size := clampf(_t / GROW, 0.0, 1.0)
	size = 1.0 - pow(1.0 - size, 3.0)
	if _ending:
		_end_t += delta
		size *= maxf(0.0, 1.0 - _end_t / FADE)
	# a slow beat: the wings sweep back and forth (faster while rolling)
	var rolling := is_instance_valid(combat) and combat.is_rolling()
	var beat := sin(_t * (9.0 if rolling else 3.5))
	for i in _wings.size():
		var side := -1.0 if i == 0 else 1.0
		_wings[i].scale = Vector3.ONE * maxf(0.01, size)
		_wings[i].rotation = Vector3(0.0, -(0.35 + 0.3 * beat) * side, 0.12 * beat * side)
	_light.light_energy = 1.0 * size
	_move_feathers(delta)
	if _ending and _end_t >= FADE and _flights.is_empty():
		queue_free()


## A feather of light shoots from a wing tip at an enemy.
func feather_at(enemy: Enemy) -> void:
	_side = -_side
	var from := global_position + global_transform.basis * Vector3(0.9 * _side, 1.4, 0.35)
	var feather := box(Vector3(0.07, 0.07, 0.45), _core)
	feather.top_level = true
	feather.global_position = from
	_flights.append({"node": feather, "age": 0.0, "from": from, "enemy": enemy})
	Sfx.play(self, "feather", from, -6.0, 0.15)


func _move_feathers(delta: float) -> void:
	for f in _flights.duplicate():
		var node: MeshInstance3D = f.node
		f.age = float(f.age) + delta
		var enemy: Enemy = f.enemy if is_instance_valid(f.enemy) else null
		var k := clampf(float(f.age) / FEATHER_TIME, 0.0, 1.0)
		if enemy and k < 1.0:
			var to := chest(enemy)
			var at := (f.from as Vector3).lerp(to, k) + Vector3(0, sin(k * PI) * 0.6, 0)
			if at.distance_to(to) > 0.05:
				node.look_at_from_position(at, to, Vector3.UP)
			continue
		if enemy:
			var burst := spark_burst(14, LIGHT, 4.0, 0.06)
			get_parent().add_child(burst)
			burst.global_position = chest(enemy)
			free_later(burst)
			hit(enemy, 1.0, false, f.from)
		node.queue_free()
		_flights.erase(f)
