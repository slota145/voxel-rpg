class_name Sea
extends Node3D
## Everything at sea (GDD 11.1): harbours on the coasts, the player's ship (going on board, sailing, landing, sinking)
## and the enemies there. Every harbour has a ship; the player has at most one at a time. Left by a shore it waits at
## anchor; left at a harbour (or for another ship, or by travelling) it is back at the harbour it came from. A sunk ship
## waits there again after ShipConfig.return_time. Nothing is saved. Used by World.

signal boarded
signal left
## The ship went down; the player is in the water.
signal sank
signal foe_killed(foe: SeaFoe)
signal boss_changed(kraken: Kraken)

## Standing this close (m) to the gangway lets the player go on board; sailing this close to a berth lets them moor.
const BOARD_REACH := 3.4
const DOCK_REACH := 17.0
## Land this close (m) to a slow ship can be stepped on, and a ship at anchor boarded from there.
const LAND_REACH := 20.0
const LAND_SPEED := 4.0
const LAND_HEIGHT := 8
const CAMERA_LENGTH := 17.0
const CAMERA_LIFT := 3.2

var generator: TerrainGenerator
var combat: CombatConfig
var config: ShipConfig = load("res://data/sea/ship.tres")
var player: Player
var harbors: Harbors
var spawner := SeaSpawner.new()
## The ship in use (sailed or at anchor), or null.
var ship: PlayerShip
var views: Dictionary = {}  # harbour id -> HarborView

var _sunk: Dictionary = {}  # harbour id -> seconds until its ship is back


func setup(gen: TerrainGenerator, combat_config: CombatConfig, who: Player) -> void:
	generator = gen
	combat = combat_config
	player = who
	name = "Sea"
	harbors = Harbors.new(gen)
	spawner.name = "Foes"
	add_child(spawner)
	spawner.setup(gen, combat_config, who, harbors)
	spawner.foe_killed.connect(foe_killed.emit)
	spawner.kraken_woke.connect(boss_changed.emit)
	spawner.kraken_calmed.connect(func(_k: Kraken) -> void: boss_changed.emit(null))


func sailing() -> bool:
	return ship != null and ship.sailed


func _physics_process(delta: float) -> void:
	for id: String in _sunk.keys():
		_sunk[id] = float(_sunk[id]) - delta
		if float(_sunk[id]) <= 0.0:
			_sunk.erase(id)
			_refresh_ships()


# --- harbours ---

## Shows the harbours within sight (columns) of a column.
func update_harbors(column: Vector2i, sight: float) -> void:
	var near := harbors.near(column, sight)
	var keep := {}
	for h in near:
		keep[h.id] = true
		if not views.has(h.id):
			var view := HarborView.new()
			add_child(view)
			view.setup(h, generator)
			view.show_ship(ship_home(h))
			views[h.id] = view
	for id: String in views.keys():
		if not keep.has(id):
			views[id].queue_free()
			views.erase(id)
	if ship:
		ship.drive.piers = near


## Whether a harbour's ship is there (not taken, not sunk).
func ship_home(h: Harbors.Harbor) -> bool:
	return not _sunk.has(h.id) and (ship == null or ship.harbor == null or ship.harbor.id != h.id)


func _refresh_ships() -> void:
	for view: HarborView in views.values():
		view.show_ship(ship_home(view.harbor))


## What the button does by the sea now: {"kind": "board" | "anchored" | "dock" | "land" | "wait", "key", "action"...};
## {} when there is nothing.
func interaction() -> Dictionary:
	var me := player.global_position
	if sailing():
		for view: HarborView in views.values():
			if _flat(view.harbor.berth(), ship.global_position) <= DOCK_REACH:
				return {"kind": "dock", "key": "SEA_HARBOR", "action": "DOCK", "view": view}
		if absf(ship.drive.speed) <= LAND_SPEED:
			var spot := landing_spot()
			if spot != Vector3.INF:
				return {"kind": "land", "key": "SEA_SHORE", "action": "LAND", "spot": spot}
		return {}
	for view: HarborView in views.values():
		if _flat(view.harbor.gangway(), me) <= BOARD_REACH and me.y > -0.5:
			if ship_home(view.harbor):
				return {"kind": "board", "key": "SEA_SHIP", "action": "BOARD", "view": view}
			if _sunk.has(view.harbor.id):
				return {"kind": "wait", "seconds": ceili(float(_sunk[view.harbor.id]))}
	if ship and not ship.sunk and _flat(ship.global_position, me) <= LAND_REACH + 2.0:
		return {"kind": "anchored", "key": "SEA_SHIP", "action": "BOARD"}
	return {}


func use(what: Dictionary) -> void:
	match str(what.get("kind", "")):
		"board":
			board((what["view"] as HarborView).harbor)
		"anchored":
			_go_aboard()
		"dock":
			dock(what["view"])
		"land":
			land(what["spot"])


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- the ship ---

## Takes the ship of a harbour out.
func board(h: Harbors.Harbor) -> void:
	if sailing() or not ship_home(h):
		return
	_remove_ship()
	ship = PlayerShip.new()
	add_child(ship)
	ship.setup(config, combat, generator, player, h)
	ship.sank.connect(_on_sank)
	ship.drive.piers = harbors.near(h.shore, 300.0)
	_refresh_ships()
	_go_aboard()


func _go_aboard() -> void:
	ship.set_sailed(true)
	spawner.set_ship(ship)
	player.camera_rig.set_view(CAMERA_LENGTH, CAMERA_LIFT)
	player.camera_rig.yaw = ship.rotation.y
	player.camera_rig.pitch = deg_to_rad(-16.0)
	Sfx.play(self, "ship_creak", null, -8.0)
	boarded.emit()


## Moors at a harbour: the ship goes back to where it was taken from, whole again.
func dock(view: HarborView) -> void:
	_put_player(view.landing(), view.harbor.heading() + PI)
	_remove_ship()


## Steps on land; the ship waits at anchor.
func land(spot: Vector3) -> void:
	var to := spot - ship.global_position
	ship.set_sailed(false)
	_put_player(spot, atan2(-to.x, -to.z))


func _put_player(at: Vector3, yaw: float) -> void:
	if ship:
		ship.set_sailed(false)
	player.frozen = false
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.visual.rotation.y = yaw
	player.camera_rig.yaw = yaw
	player.camera_rig.set_view()
	Sfx.play(self, "step", null, -4.0)
	left.emit()


## Low land near the ship to step on, or Vector3.INF.
func landing_spot() -> Vector3:
	var bs := generator.config.block_size
	var sea := generator.config.sea_level
	var me := ship.global_position
	var r := 3.0
	while r <= LAND_REACH:
		for i in 16:
			var a := TAU * i / 16.0
			var x := floori((me.x + cos(a) * r) / bs)
			var z := floori((me.z + sin(a) * r) / bs)
			var h := generator.height_at(x, z)
			if h > sea and h <= sea + LAND_HEIGHT:
				# a step further in, so the feet stay dry
				var x2 := floori((me.x + cos(a) * (r + 1.0)) / bs)
				var z2 := floori((me.z + sin(a) * (r + 1.0)) / bs)
				var h2 := generator.height_at(x2, z2)
				if h2 > sea and h2 <= sea + LAND_HEIGHT:
					return Vector3((x2 + 0.5) * bs, h2 * bs + 0.1, (z2 + 0.5) * bs)
		r += 1.0
	return Vector3.INF


## The player goes elsewhere (travel, a dungeon, falling): the ship is left and goes home.
func abandon() -> void:
	if ship == null:
		return
	if sailing():
		ship.set_sailed(false)
		player.camera_rig.set_view()
		left.emit()
	_remove_ship()


func _remove_ship() -> void:
	if ship == null:
		return
	var old := ship
	ship = null
	spawner.set_ship(null)
	old.queue_free()
	_refresh_ships()


func _on_sank() -> void:
	var old := ship
	ship = null
	spawner.set_ship(null)
	if old.harbor:
		_sunk[old.harbor.id] = config.return_time
	_refresh_ships()
	old.set_sailed(false)
	old._body.collision_layer = 0
	player.frozen = false
	player.velocity = Vector3.ZERO
	# thrown clear of the hull
	player.global_position = Vector3(old.global_position.x, old.water - Player.FLOAT_DEPTH, old.global_position.z) \
		+ ShipDrive.starboard(old) * 4.0
	player.camera_rig.set_view()
	get_tree().create_timer(ShipModel.SINK_TIME, false).timeout.connect(old.queue_free)
	sank.emit()


## Hides the sea and rests it while the player is under ground.
func set_active(on: bool) -> void:
	visible = on
	spawner.active = on
	if not on:
		spawner.clear_all()
