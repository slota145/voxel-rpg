class_name SeaFoe
extends Node3D
## Base of what the ship's guns are for: pirate ships, sea beasts, the kraken and its arms. Numbers come from an
## EnemyType (data/sea/*.tres) like land enemies'. Knows its place in the water, takes hits from cannonballs, shows a
## bar with its name; how it moves and attacks is up to the kinds. Hunts only a ship with the player on board.

signal died(foe: SeaFoe)

const GROUP := &"sea_foes"

var type: EnemyType
var level := 1
var config: CombatConfig
var generator: TerrainGenerator
## The player's ship (hunted only while they sail it).
var ship: PlayerShip
var vitals: Vitals
var home := Vector3.ZERO
## The spawner's cell it belongs to.
var cell := Vector2i.MAX
var water := 0.0
## Speed over the water (m/s, flat): the guns lead their aim by it.
var velocity := Vector3.ZERO
var bar_height := 3.0
var bar_width := 2.4

var _bar := Node3D.new()
var _bar_fill := QuadMesh.new()
var _dead := false


## Which node a kind gets (EnemyType.behaviour).
static func make(kind: EnemyType) -> SeaFoe:
	match kind.behaviour:
		"pirate":
			return PirateShip.new()
		"kraken":
			return Kraken.new()
	return SeaBeast.new()


func setup(enemy_type: EnemyType, enemy_level: int, combat_config: CombatConfig, gen: TerrainGenerator,
		target: PlayerShip, at: Vector3) -> void:
	type = enemy_type
	level = enemy_level
	config = combat_config
	generator = gen
	ship = target
	water = gen.config.sea_level * gen.config.block_size - 0.1
	home = Vector3(at.x, water, at.z)
	position = home
	name = type.id.to_pascal_case()
	vitals = Vitals.new(config.enemy_max_health(type, level))
	_build()
	_build_bar()
	add_to_group(GROUP)


## Overridden: the model.
func _build() -> void:
	pass


## Overridden: whether a ball at a point hits it.
func struck_by(_at: Vector3) -> bool:
	return false


## Where to aim (m, world).
func aim_point() -> Vector3:
	return global_position


## Can be aimed at now.
func exposed() -> bool:
	return not _dead


func is_dead() -> bool:
	return _dead


func title() -> String:
	return tr("ENEMY_LABEL") % [tr(type.name_key), level]


## The player sails a ship that is still afloat.
func hunting() -> bool:
	return is_instance_valid(ship) and ship.sailed and not ship.sunk


func to_ship() -> Vector3:
	if not is_instance_valid(ship):
		return Vector3.ZERO
	var to := ship.global_position - global_position
	to.y = 0.0
	return to


func hit_damage() -> float:
	return config.enemy_hit(type, level, ship.level) if is_instance_valid(ship) else 0.0


func take_hit(amount: float, at: Vector3) -> void:
	if _dead:
		return
	var taken := vitals.damage(amount)
	FloatingText.spawn(get_parent(), at + Vector3(0, 1.6, 0), str(int(taken)), Color(1.0, 0.95, 0.6), 1.9)
	_on_hit(at)
	_bar.show()
	if vitals.is_dead():
		_dead = true
		remove_from_group(GROUP)
		_bar.hide()
		_on_death()
		died.emit(self)


## Overridden: what a hit looks like.
func _on_hit(at: Vector3) -> void:
	FxBits.sparks(get_parent(), at, FxBits.SPARK_COLOR, 10)
	Sfx.play(self, "hit_heavy", at, -2.0)


## Overridden: how it goes down (it frees itself).
func _on_death() -> void:
	queue_free()


## Heals up again (the player got away).
func _calm_down() -> void:
	vitals.heal_full()
	_bar.hide()


## Whether the sea at a place is deep enough to swim or sail in (m).
func deep(at: Vector3, needed := 1.2) -> bool:
	return ShipDrive.sea_depth(generator, at) >= needed


func _turn_to(direction: Vector3, rate: float) -> void:
	if direction.length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.z), rate)


func update_bar() -> void:
	_bar_fill.size.x = bar_width * 0.98 * clampf(vitals.health / vitals.max_health, 0.0, 1.0)
	_bar_fill.center_offset.x = -(bar_width * 0.98 - _bar_fill.size.x) * 0.5


func _build_bar() -> void:
	_bar.position = Vector3(0, bar_height, 0)
	add_child(_bar)
	var back := QuadMesh.new()
	back.size = Vector2(bar_width, 0.26)
	_bar_quad(back, Color(0.07, 0.09, 0.16, 0.8), 1)
	_bar_fill.size = Vector2(bar_width * 0.98, 0.17)
	_bar_quad(_bar_fill, Color(0.9, 0.25, 0.2), 2)
	var label := Label3D.new()
	label.text = title()
	label.font_size = 36
	label.outline_size = 10
	label.pixel_size = 0.008 * bar_width
	label.position = Vector3(0, 0.2 + 0.14 * bar_width, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 4
	label.outline_render_priority = 3
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_bar.add_child(label)
	_bar.hide()


func _bar_quad(mesh: QuadMesh, color: Color, priority: int) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.render_priority = priority
	mesh.material = m
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(node)
