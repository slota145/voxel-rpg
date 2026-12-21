extends EnchantFx
## Skalny Pancerz (earth set bonus): heavy stone plates with a glowing rune on the player's body, one for every
## enemy stunned (SetBonuses.plates, up to the set's count); each new one snaps on out of a puff of dust.
## shatter(attacker): the plate soaked up a whole blow and bursts – stone bits fall, and shards fly at the
## attacker (within the set's size), hurting (the set's power) and dazing it. It goes once no plates are left.

const SNAP := 0.14
const EMPTY_TIME := 0.5
const SHARD_TIME := 0.22

## The plates on the chibi body (0.6 x 0.5 x 0.42 m around y 0.52, the head from y 0.78): the back (the camera
## mostly looks at it), then the two shoulders, below the head. [position, size, the rune's offset]
const SPOTS := [
	[Vector3(0, 0.5, 0.27), Vector3(0.52, 0.4, 0.1), Vector3(0, 0, 0)],
	[Vector3(-0.38, 0.66, 0), Vector3(0.22, 0.2, 0.5), Vector3(0, 0, 0)],
	[Vector3(0.38, 0.66, 0), Vector3(0.22, 0.2, 0.5), Vector3(0, 0, 0)],
]

var _plates: Array[Node3D] = []
var _snap: Array[float] = []
var _empty := 0.0
var _stone := solid(STONE)
var _dark := solid(STONE_DARK)
var _rune := glow(Color(1.0, 0.62, 0.25), 1.5, 0.9)
var _shards: Array[Dictionary] = []  # {"node", "age", "from", "enemy"}


func begin() -> void:
	for i in SPOTS.size():
		var spot: Array = SPOTS[i]
		var plate := Node3D.new()
		plate.position = spot[0]
		add_child(plate)
		var size: Vector3 = spot[1]
		box(size, _stone, Vector3.ZERO, plate).rotation = Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08))
		# a darker rim and a glowing rune line on the outer face
		var out: Vector3 = spot[2]
		box(size * Vector3(1.06, 0.3, 1.06), _dark, Vector3(0, -size.y * 0.38, 0), plate)
		# a glowing rune: a cross on the back plate, a stripe along the top of each shoulder
		if i == 0:
			for r in [0.6, -0.6]:
				box(Vector3(0.05, size.y * 0.75, 0.04), _rune, out + Vector3(0, 0.02, size.z * 0.5), plate).rotation.z = r
		else:
			box(Vector3(0.06, 0.04, size.z * 0.7), _rune, out + Vector3(0, size.y * 0.5, 0), plate)
		plate.visible = false
		_plates.append(plate)
		_snap.append(0.0)
	_follow()


func _follow() -> void:
	var p := player()
	if p:
		global_position = p.global_position
		rotation.y = p.visual.rotation.y


func _process(delta: float) -> void:
	_t += delta
	_follow()
	var have: int = combat.set_bonuses.plates if is_instance_valid(combat) else 0
	for i in _plates.size():
		var on := i < have
		if on and not _plates[i].visible:
			_plates[i].visible = true
			_snap[i] = 0.0
			_dust(_plates[i].global_position)
		elif not on and _plates[i].visible:
			_plates[i].visible = false
		if on:
			_snap[i] = minf(1.0, _snap[i] + delta / SNAP)
			var home: Vector3 = SPOTS[i][0]
			var k := 1.0 - pow(1.0 - _snap[i], 3.0)
			_plates[i].position = (home * Vector3(4, 1.4, 4)).lerp(home, k)
	var e := 1.4 + 0.4 * sin(_t * 3.0)
	_rune.albedo_color = Color(1.0 * e, 0.62 * e, 0.25 * e, 0.9)
	_move_shards(delta)
	_empty = _empty + delta if have == 0 else 0.0
	if _empty > EMPTY_TIME and _shards.is_empty():
		queue_free()


func _dust(at: Vector3) -> void:
	var dust := cubes(12, 0.6, 0.2, [Color(DUST, 0.0), Color(DUST, 0.6), Color(DUST, 0.0)], false, 1.0, true)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.8
	dust.initial_velocity_max = 2.0
	dust.damping_min = 3.0
	dust.damping_max = 5.0
	dust.gravity = Vector3(0, 0.3, 0)
	get_parent().add_child(dust)
	dust.global_position = at
	free_later(dust)


## The last plate soaked up a blow and bursts; shards fly at the attacker.
func shatter(attacker: Enemy) -> void:
	var have: int = combat.set_bonuses.plates if is_instance_valid(combat) else 0
	var plate := _plates[clampi(have, 0, _plates.size() - 1)]
	var at := plate.global_position if plate.visible else global_position + Vector3(0, 0.6, 0)
	plate.visible = false
	var bits := cubes(26, 0.7, 0.11, [Color(STONE, 1.0), Color(STONE_DARK, 1.0), Color(DUST, 0.0)], false, 1.0, true)
	bits.spread = 180.0
	bits.initial_velocity_min = 1.5
	bits.initial_velocity_max = 4.0
	bits.gravity = Vector3(0, -12.0, 0)
	get_parent().add_child(bits)
	bits.global_position = at
	free_later(bits)
	Sfx.play(self, "stone_break", at, -3.0, 0.1)
	if attacker and is_instance_valid(attacker) and not attacker.is_dead() \
			and attacker.global_position.distance_to(global_position) <= enchant.size:
		for j in 5:
			var shard := box(Vector3(0.16, 0.12, 0.14), _stone if j % 2 else _dark)
			shard.top_level = true
			shard.global_position = at
			_shards.append({"node": shard, "age": -0.03 * j, "from": at, "enemy": attacker, "hits": j == 0})


func _move_shards(delta: float) -> void:
	for s in _shards.duplicate():
		var node: MeshInstance3D = s.node
		s.age = float(s.age) + delta
		var enemy: Enemy = s.enemy if is_instance_valid(s.enemy) else null
		var k := clampf(float(s.age) / SHARD_TIME, 0.0, 1.0)
		if enemy and k < 1.0:
			node.global_position = (s.from as Vector3).lerp(chest(enemy), k) + Vector3(0, sin(k * PI) * 0.5, 0)
			node.rotation += Vector3(11, 7, 9) * delta
			continue
		if enemy and s.hits:
			hit(enemy, 1.0, false, s.from)
		node.queue_free()
		_shards.erase(s)
