class_name SeaSpawner
extends Node3D
## Brings the enemies of the sea (SeaCamps) near the player to life and takes far ones away. Defeated ones come back
## after a while. Nothing is saved.

signal foe_killed(foe: SeaFoe)
signal kraken_woke(kraken: Kraken)
signal kraken_calmed(kraken: Kraken)

const NEAR := 230.0
const FAR := 330.0
const INTERVAL := 0.6
const RESPAWN := 180.0
const KRAKEN_RESPAWN := 1200.0

var generator: TerrainGenerator
var config: CombatConfig
var camps: SeaCamps
var player: Player
var ship: PlayerShip
var active := true

var _camps: Dictionary = {}  # cell -> Array[SeaFoe]
var _cleared: Dictionary = {}  # cell -> clock time when it comes back
var _clock := 0.0
var _timer := 0.0


func setup(gen: TerrainGenerator, combat_config: CombatConfig, who: Player, harbors: Harbors) -> void:
	generator = gen
	config = combat_config
	player = who
	camps = SeaCamps.new(gen, harbors)


func _physics_process(delta: float) -> void:
	_clock += delta
	_timer += delta
	if _timer >= INTERVAL and active:
		_timer = 0.0
		update()


func update() -> void:
	var bs := generator.config.block_size
	var column := Vector2i(floori(player.global_position.x / bs), floori(player.global_position.z / bs))
	for camp in camps.near(column, NEAR):
		if _camps.has(camp.cell) or _clock < float(_cleared.get(camp.cell, -1.0)):
			continue
		var list: Array[SeaFoe] = []
		_camps[camp.cell] = list
		for i in camp.count:
			var at := Vector3((camp.column.x + 0.5) * bs, 0, (camp.column.y + 0.5) * bs)
			if camp.count > 1:
				at += Vector3(cos(TAU * i / camp.count), 0, sin(TAU * i / camp.count)) * 5.0
			var foe := spawn(camp.type, camp.level, at)
			foe.cell = camp.cell
			list.append(foe)
	for cell: Vector2i in _camps.keys():
		var near_one := false
		for foe: SeaFoe in _camps[cell]:
			near_one = near_one or Vector2(foe.global_position.x, foe.global_position.z).distance_to(
				Vector2(player.global_position.x, player.global_position.z)) < FAR * bs
		if not near_one:
			for foe: SeaFoe in _camps[cell]:
				foe.queue_free()
			_camps.erase(cell)


## Puts one foe into the sea (also used by tests and the developer menu).
func spawn(type: EnemyType, level: int, at: Vector3) -> SeaFoe:
	var foe := SeaFoe.make(type)
	foe.setup(type, level, config, generator, ship, at)
	foe.died.connect(_on_died)
	if foe is Kraken:
		(foe as Kraken).woke.connect(kraken_woke.emit)
		(foe as Kraken).calmed.connect(kraken_calmed.emit)
	add_child(foe)
	return foe


## The player took (or left) a ship.
func set_ship(value: PlayerShip) -> void:
	ship = value
	for child in get_children():
		if child is SeaFoe:
			(child as SeaFoe).ship = value


func _on_died(foe: SeaFoe) -> void:
	foe_killed.emit(foe)
	if not _camps.has(foe.cell):
		return
	var list: Array = _camps[foe.cell]
	list.erase(foe)
	if list.is_empty():
		_camps.erase(foe.cell)
		_cleared[foe.cell] = _clock + (KRAKEN_RESPAWN if foe is Kraken else RESPAWN)


func foes() -> Array[SeaFoe]:
	var result: Array[SeaFoe] = []
	for child in get_children():
		var foe := child as SeaFoe
		if foe and not foe.is_dead() and not foe.is_queued_for_deletion():
			result.append(foe)
	return result


func clear_all() -> void:
	for child in get_children():
		child.queue_free()
	_camps.clear()
