class_name EnchantFx
extends Node3D
## Base of the enchant effects that live for a while and hurt enemies themselves (chain lightning, storm ring,
## sky bolt, phoenix, fire tornado...): what they know (the player's fighting, the enchant, its power) and
## helpers for building glowing voxel effects in code: glowing materials, jagged lightning lines made of
## boxes in one mesh, and particle cubes (flames, embers, sparks, smoke).
## PlayerCombat creates them with start(); each subclass overrides begin() and _process().

## Fire colours from the hottest (young flame) to smoke.
const FIRE := [Color(1.0, 0.86, 0.3), Color(1.0, 0.5, 0.08), Color(0.88, 0.16, 0.04), Color(0.25, 0.08, 0.04)]
const STORM := Color(0.55, 0.8, 1.0)
const STORM_CORE := Color(0.92, 0.97, 1.0)
## A deeper blue for glowing halos (bright STORM turns white once it blooms).
const STORM_HALO := Color(0.22, 0.5, 1.0)
## Blood from bright fresh red to dried dark.
const BLOOD := [Color(1.0, 0.22, 0.22), Color(0.78, 0.03, 0.08), Color(0.45, 0.0, 0.04), Color(0.2, 0.0, 0.02)]
## Ice: pale body, deeper blue glow, white frost.
const ICE := Color(0.72, 0.92, 1.0)
const ICE_DEEP := Color(0.3, 0.62, 1.0)
const FROST := Color(0.94, 0.98, 1.0)
## Nature: leaves from young bright to dark, bark, blossoms and pollen.
const LEAF := [Color(0.62, 1.0, 0.3), Color(0.3, 0.78, 0.2), Color(0.12, 0.45, 0.12)]
const BARK := Color(0.4, 0.27, 0.15)
const BLOOM := Color(1.0, 0.5, 0.72)
const POLLEN := Color(1.0, 0.9, 0.42)
## Steel: bright blade, its cold glint, dark iron.
const STEEL := Color(0.8, 0.84, 0.9)
const STEEL_GLINT := Color(0.72, 0.88, 1.0)
const STEEL_DARK := Color(0.32, 0.35, 0.42)
## Earth: stone, its dark cracks, earth and dust.
const STONE := Color(0.62, 0.6, 0.58)
const STONE_DARK := Color(0.38, 0.35, 0.33)
const EARTH := Color(0.5, 0.36, 0.22)
const DUST := Color(0.78, 0.7, 0.58)
## Light: warm gold, its white-hot core.
const LIGHT := Color(1.0, 0.82, 0.35)
const LIGHT_CORE := Color(1.0, 0.96, 0.8)

var combat: PlayerCombat
var enchant: Enchant
## Damage as a part of a weapon hit (the enchant's level already counted in).
var power := 1.0
## Part of the enchant's full strength at its level (for states it leaves).
var level_part := 1.0
## The enemy the blow hit (may be null) and where the player stood and looked.
var target: Enemy
var origin := Vector3.ZERO
var forward := Vector3.FORWARD
## Set bonus effects (SetBonuses): the set whose bonus this is (null for an enchant's effect).
var bonus: EnchantSet
## Armour enchants: about the blow taken – "attacker" (Enemy or null), "from" (Vector3), "thrown", "parry".
var answer := {}
var _t := 0.0


## Creates an effect of a script under a parent and starts it.
static func start(script: GDScript, parent: Node, fighter: PlayerCombat, value: Enchant, part_of_hit: float,
		strength: float, hit: Enemy, from: Vector3, facing: Vector3, about := {}) -> EnchantFx:
	var fx: EnchantFx = script.new()
	fx.answer = about
	fx.combat = fighter
	fx.enchant = value
	fx.power = part_of_hit
	fx.level_part = strength
	fx.target = hit
	fx.origin = from
	fx.forward = facing
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent.add_child(fx)
	fx.global_position = from
	fx.begin()
	return fx


## Creates a set bonus's effect: its power is the set's (a part of a weapon hit) times `strength` (the set's
## enchant levels); `state`/`state_power` – the state its hits leave (like an enchant's status).
static func start_bonus(script: GDScript, parent: Node, fighter: PlayerCombat, value: EnchantSet, strength: float,
		from: Vector3, state := "", state_power := 0.0) -> EnchantFx:
	var e := Enchant.new()
	e.id = value.id + "_bonus"
	e.color = value.color
	e.size = value.size
	e.count = value.count
	e.duration = value.duration
	e.status = state
	e.status_power = state_power
	var fx: EnchantFx = script.new()
	fx.bonus = value
	fx.combat = fighter
	fx.enchant = e
	fx.power = value.power * strength
	fx.level_part = strength
	fx.origin = from
	fx.forward = Vector3.FORWARD
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	parent.add_child(fx)
	fx.global_position = from
	fx.begin()
	return fx


## The player (the fighter's parent), or null.
func player() -> Player:
	if is_instance_valid(combat):
		return combat.get_parent() as Player
	return null


## Builds the effect (in the tree, at the player's spot).
func begin() -> void:
	pass


## Hurts an enemy with the effect (a part of its power) and leaves the enchant's state on it.
func hit(enemy: Enemy, part := 1.0, heavy := false, from := Vector3.INF) -> void:
	if not is_instance_valid(combat) or not is_instance_valid(enemy) or enemy.is_dead():
		return
	combat.enchant_hit(enemy, power * part, enchant, global_position if from == Vector3.INF else from, heavy, level_part,
		more())


## How many times more stacks its hits leave (after a parry).
func more() -> float:
	return PlayerCombat.PARRY_BOOST if answer.get("parry", false) else 1.0


## Damage without a blow (no knockback or flash, small numbers) and the enchant's state: storms, fields.
func hurt(enemy: Enemy, part := 1.0, color := Color(0.75, 0.92, 1.0)) -> void:
	if not is_instance_valid(combat) or not is_instance_valid(enemy) or enemy.is_dead():
		return
	enemy.take_damage_over_time(combat.enchant_damage(enemy, power * part), color)
	afflict(enemy)


## Only the enchant's state, without damage (burning ground, a storm cloud's charge...).
func afflict(enemy: Enemy, part := 1.0) -> void:
	if is_instance_valid(combat) and is_instance_valid(enemy) and not enemy.is_dead():
		combat.apply_status(enemy, enchant, level_part * part, more())


func living_enemies() -> Array[Enemy]:
	if is_instance_valid(combat):
		return combat.enemies()
	return []


## Living enemies within a distance (m, on the ground plane, counting their size) of a point.
func enemies_near(at: Vector3, distance: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for enemy in living_enemies():
		var to := enemy.global_position - at
		if absf(to.y) > 3.0:
			continue
		to.y = 0.0
		if to.length() - enemy.radius() <= distance:
			result.append(enemy)
	return result


## Height of the ground (m) under a point (the player's height without a world).
func ground_y(at: Vector3) -> float:
	if is_instance_valid(combat) and combat.get_parent() is Player:
		var gen: TerrainGenerator = (combat.get_parent() as Player).generator
		if gen:
			var bs := gen.config.block_size
			return gen.height_at(floori(at.x / bs), floori(at.z / bs)) * bs
	return origin.y


## The middle of an enemy's body.
static func chest(enemy: Enemy) -> Vector3:
	return enemy.global_position + Vector3(0, enemy.type.size * 0.55 + 0.25, 0)


# --- building blocks ---

## A glowing material: unshaded, its own colour (not added to what is behind, so it stays saturated on bright
## grass); energy over 1 makes it bloom.
static func glow(color: Color, energy := 2.0, alpha := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, alpha)
	return m


## Ice: a see-through, lit material (shines a little in the sun) – crystals and spikes.
static func ice(alpha := 0.72, color := ICE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = ICE_DEEP
	m.emission_energy_multiplier = 0.55
	m.roughness = 0.15
	m.metallic_specular = 0.9
	return m


## A lit, solid material (bark, petals, blades), optionally a bit shiny like metal.
static func solid(color: Color, metal := 0.0, shine := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.85 - metal * 0.6
	if shine > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = shine
	return m


## A solid, see-through material (smoke, clouds, scorch marks).
static func shade(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


func add_mesh(mesh: Mesh, material: Material, at := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = Enemy.CHARACTER_LAYER
	(parent if parent else self).add_child(m)
	return m


func box(size: Vector3, material: Material, at := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add_mesh(mesh, material, at, parent)


## Points of a jagged lightning line from a to b (local or world, as given): `steps` pieces, bent sideways
## by up to `jag` metres (less at the ends).
static func bolt_points(a: Vector3, b: Vector3, steps: int, jag: float) -> PackedVector3Array:
	var points := PackedVector3Array([a])
	var along := b - a
	var side := along.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(along).normalized()
	for i in range(1, steps):
		var k := float(i) / steps
		var bend := jag * sin(k * PI) * (0.5 + 0.5 * randf())
		points.append(a + along * k + side * randf_range(-1, 1) * bend + up * randf_range(-1, 1) * bend * 0.6)
	points.append(b)
	return points


## One mesh of boxes, a box along each piece of a line (thickness m); `closed` joins the last point to the first.
static func line_mesh(points: PackedVector3Array, thickness: float, closed := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := points.size() if closed else points.size() - 1
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var length := a.distance_to(b)
		if length < 0.001:
			continue
		var dir := (b - a) / length
		var helper := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var basis := Basis.looking_at(dir, helper)
		_add_box(st, Transform3D(basis, (a + b) * 0.5), Vector3(thickness, thickness, length + thickness * 0.6))
	return st.commit()


## Adds a box (centre and orientation in xf) to a SurfaceTool.
static func _add_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var c: Array[Vector3] = []
	for k in 8:
		c.append(xf * Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1)))
	for face: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		st.add_vertex(c[face[0]])
		st.add_vertex(c[face[1]])
		st.add_vertex(c[face[2]])
		st.add_vertex(c[face[0]])
		st.add_vertex(c[face[2]])
		st.add_vertex(c[face[3]])


## Particle cubes: `amount` living `life` seconds, `size` m, coloured along `colors` over their life and
## shrinking away; energy over 1 blooms; additive ones add their light to what is behind (tiny sparks).
## Emitting at once if `burst`.
static func cubes(amount: int, life: float, size: float, colors: Array, additive := false, energy := 1.15,
		burst := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, amount)
	p.lifetime = life
	p.one_shot = burst
	p.explosiveness = 0.95 if burst else 0.0
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = Enemy.CHARACTER_LAYER
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		energy *= 0.6
	m.albedo_color = Color(energy, energy, energy, 1.0)
	mesh.material = m
	p.mesh = mesh
	var ramp := Gradient.new()
	var offsets := PackedFloat32Array()
	var ramp_colors := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / maxf(1.0, colors.size() - 1))
		ramp_colors.append(colors[i])
	ramp.offsets = offsets
	ramp.colors = ramp_colors
	p.color_ramp = ramp
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	return p


## Flames rising from a box-shaped area (half extents), for `life` seconds each.
static func flames(amount: int, extents: Vector3, rise := 1.6, life := 0.6, size := 0.16) -> CPUParticles3D:
	var p := cubes(amount, life, size, [Color(FIRE[0], 0.95), Color(FIRE[1], 0.9), Color(FIRE[2], 0.6), Color(FIRE[3], 0.0)])
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, rise * 0.8, 0)
	p.initial_velocity_min = rise * 0.5
	p.initial_velocity_max = rise
	return p


## Dark smoke drifting up.
static func smoke(amount: int, extents: Vector3, life := 1.2, size := 0.3) -> CPUParticles3D:
	var p := cubes(amount, life, size, [Color(0.3, 0.27, 0.25, 0.0), Color(0.22, 0.2, 0.19, 0.45),
		Color(0.18, 0.17, 0.17, 0.0)], false, 1.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.9
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.3))
	p.scale_amount_curve = grow
	return p


## A burst of bright sparks flying out (lightning hits, ignition).
static func spark_burst(amount: int, color: Color, speed := 5.0, size := 0.08) -> CPUParticles3D:
	var p := cubes(amount, 0.45, size, [Color(Color.WHITE, 1.0), Color(color, 0.9), Color(color, 0.0)], true, 2.4, true)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = 2.0
	p.damping_max = 4.0
	return p


## A short, bright light (fades by itself with fade_light()).
func flash(color: Color, energy := 4.0, reach := 7.0, at := Vector3(0, 1.0, 0)) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.position = at
	add_child(light)
	return light


## Frees particles once their last cubes are gone (one-shot bursts in the world).
static func free_later(p: CPUParticles3D) -> void:
	p.finished.connect(p.queue_free)
	p.emitting = true


## Leaves a particle emitter behind in the world when the effect ends: it stops emitting and goes when empty.
func leave(p: CPUParticles3D) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree() or get_parent() == null:
		return
	p.reparent(get_parent())
	p.emitting = false
	get_tree().create_timer(p.lifetime + 0.2, false).timeout.connect(p.queue_free)


## Seconds since it started.
func age() -> float:
	return _t
