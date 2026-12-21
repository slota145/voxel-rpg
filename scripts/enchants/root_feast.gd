extends EnchantFx
## Pożerające Korzenie (nature set bonus): glowing roots coil around a rooted enemy (`target`) and drain it every
## DRAIN_EVERY s for as long as it stays rooted (the set's power: a part of a weapon hit). Each drain sends a
## green spark to the player that heals them (the set's heal: a part of their health, times the strength) as it
## arrives. As it starts, a vine leaps to the nearest other enemy within the set's size and entangles it.

const DRAIN_EVERY := 0.5
const SPARK_TIME := 0.45
const VINE_TIME := 0.4
const FADE := 0.3
const ROOTS := 7

var _next := DRAIN_EVERY
var _started := false
var _done := false
var _fade_t := 0.0
var _roots := Node3D.new()
var _root_mat := glow(LEAF[0], 1.3, 0.85)
var _bark_mat := solid(BARK)
var _sparks: Array[Dictionary] = []  # {"node", "age", "from"}
var _vine: MeshInstance3D
var _vine_age := 0.0
var _light: OmniLight3D


func begin() -> void:
	add_child(_roots)


func _build() -> void:
	var r := target.radius() + 0.15 if is_instance_valid(target) else 0.6
	# thick bark roots curling up around the enemy, with glowing veins sucking up its life
	for i in ROOTS:
		var a := TAU * i / ROOTS + randf_range(-0.15, 0.15)
		var root := Node3D.new()
		root.rotation.y = -a
		_roots.add_child(root)
		var h := randf_range(0.8, 1.2) * (target.type.size + 0.6 if is_instance_valid(target) else 1.2)
		for k in 5:
			var t := k / 4.0
			var at := Vector3(r * (1.0 - 0.3 * t) + 0.25 * (1.0 - t), h * t * 0.85, 0)
			var w := 0.24 - 0.035 * k
			box(Vector3(w, h * 0.28, w), _bark_mat, at, root).rotation.z = 0.4 * t
			box(Vector3(0.07, h * 0.26, w + 0.02), _root_mat, at + Vector3(-w * 0.45, 0, 0), root).rotation.z = 0.4 * t
		box(Vector3(0.12, 0.12, 0.12), _root_mat, Vector3(r * 0.7, h * 0.85, 0), root)
	_roots.scale = Vector3(1, 0.01, 1)
	_light = flash(LEAF[0], 1.2, 4.0, Vector3(0, 0.5, 0))


func _process(delta: float) -> void:
	_t += delta
	if not _started:
		_started = true
		_build()
		_leap()
		Sfx.play(self, "leech", global_position + Vector3(0, 0.8, 0), -8.0, 0.1)
	var held := is_instance_valid(target) and not target.is_dead() and target.status.is_rooted() \
		and is_instance_valid(combat) and not combat.is_dead()
	if held and not _done:
		global_position = target.global_position
		_roots.scale.y = minf(1.0, _roots.scale.y + delta * 6.0)
		_roots.rotation.y += delta * 0.6
		var e := 1.3 + 0.5 * sin(_t * 9.0)
		_root_mat.albedo_color = Color(LEAF[0].r * e, LEAF[0].g * e, LEAF[0].b * e, 0.85)
		_next -= delta
		if _next <= 0.0:
			_next += DRAIN_EVERY
			_drain()
	else:
		_done = true
	_move_sparks(delta)
	_move_vine(delta)
	if _done:
		_fade_t += delta
		_roots.scale.y = maxf(0.01, 1.0 - _fade_t / FADE)
		if is_instance_valid(_light):
			_light.light_energy = maxf(0.0, 1.2 * (1.0 - _fade_t / FADE))
		if _fade_t >= FADE and _sparks.is_empty() and _vine == null:
			queue_free()


## Hurts the rooted enemy and sends a healing spark to the player.
func _drain() -> void:
	target.take_damage_over_time(combat.enchant_damage(target, power), LEAF[1])
	var spark := box(Vector3(0.22, 0.22, 0.22), glow(LEAF[0], 2.4, 0.95))
	spark.top_level = true
	spark.global_position = chest(target)
	_sparks.append({"node": spark, "age": 0.0, "from": spark.global_position})


func _move_sparks(delta: float) -> void:
	var p := player()
	for spark in _sparks.duplicate():
		var node: MeshInstance3D = spark.node
		spark.age = float(spark.age) + delta
		var k := clampf(float(spark.age) / SPARK_TIME, 0.0, 1.0)
		var to := p.global_position + Vector3(0, 0.8, 0) if p else spark.from as Vector3
		node.global_position = (spark.from as Vector3).lerp(to, k) + Vector3(0, sin(k * PI) * 1.2, 0)
		node.rotation += Vector3(7, 9, 5) * delta
		if k >= 1.0:
			if is_instance_valid(combat) and bonus:
				combat.heal(combat.vitals.max_health * bonus.heal * level_part)
			node.queue_free()
			_sparks.erase(spark)


## A vine leaps from the rooted enemy to the nearest other enemy and entangles it.
func _leap() -> void:
	if not is_instance_valid(target):
		return
	var best: Enemy = null
	var best_d := enchant.size
	for enemy in enemies_near(target.global_position, enchant.size):
		if enemy == target:
			continue
		var d := enemy.global_position.distance_to(target.global_position)
		if d < best_d or best == null:
			best = enemy
			best_d = d
	if best == null:
		return
	_vine = MeshInstance3D.new()
	_vine.mesh = line_mesh(bolt_points(target.global_position + Vector3(0, 0.3, 0), best.global_position + Vector3(0, 0.3, 0),
		8, 0.25), 0.08)
	_vine.material_override = glow(LEAF[0], 1.6, 0.9)
	_vine.top_level = true
	add_child(_vine)
	_vine.global_transform = Transform3D.IDENTITY
	afflict(best)


func _move_vine(delta: float) -> void:
	if _vine == null:
		return
	_vine_age += delta
	(_vine.material_override as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - _vine_age / VINE_TIME)
	if _vine_age >= VINE_TIME:
		_vine.queue_free()
		_vine = null
