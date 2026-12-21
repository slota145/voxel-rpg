class_name DungeonLayout
extends RefCounted
## The inside of a dungeon (GDD 5.3) as a pure function of its seed: an entrance hall, a few rooms joined by
## straight timbered tunnels, and the boss's room at the end. Rooms have ragged rock edges; some have stacks of
## crates (slingers stand on them), lanterns, glowing veins and crystals, scaffolding and carts.
## What lives where and where the chests are (one may be a mimic) is chosen here too.
## A crypt (DungeonType.style "crypt", the necropolis) has straight stone walls instead, square pillars along them,
## sarcophagi, stone platforms for the archers, burial niches, bones and candles, and arches along the tunnels.
## A grid of cells (one cell = one block column): each open cell has a floor height and a ceiling height
## (blocks); closed ones are rock. Coordinates: cells (x, z) from the grid's corner; heights in blocks.
## The world puts the grid somewhere (origin) and asks it for the ground under a point (ground_y).

const ROCK := -1
## Kinds of rooms.
enum Kind { HALL, FIGHT, BOSS }
## Steps along the grid; the chain of rooms never turns back towards the entrance (+Z).
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
const TUNNEL_WIDTH := 6
const TUNNEL_CEILING := 8
const ROOM_CEILING := 14
const BOSS_CEILING := 18
## Height of a stack of crates (blocks).
const CRATE_HEIGHT := 2
## Ragged rock edges: how many cells deep they reach into a room.
const RAGGED := 3


class Room:
	extends RefCounted
	var rect: Rect2i
	var kind := Kind.FIGHT
	var index := 0
	## Where the tunnel from the previous room comes in (a cell on the room's edge; the hall: the way out).
	var entry := Vector2i.ZERO


## Someone living in the dungeon.
class Spawn:
	extends RefCounted
	var type: EnemyType
	var cell: Vector2i
	var room := 0


class Chest:
	extends RefCounted
	## Unique in the dungeon ("boss" for the boss's chest).
	var id := ""
	var cell: Vector2i
	## The way it faces (a unit step).
	var facing := Vector2i(0, 1)
	var mimic := false
	var room := 0


## A thing standing in the dungeon: "lantern" (on a post, a light), "support" (posts and a beam across a tunnel,
## along dir), "rails" (from cell, length along dir), "cart", "vein" (glowing ore in a wall: dir points into the
## rock), "crystal" (a glowing cluster on the floor), "scaffold" (along a wall: dir points into the rock).
## In a crypt the same kinds look different (DungeonMesher: candles, stone arches, burial niches, bones), and there
## are also "pillar" (its foot and top around a 2x2 pillar from cell) and "tomb" (a sarcophagus' lid on the raised
## cells from cell, length along dir).
class Deco:
	extends RefCounted
	var kind := ""
	var cell: Vector2i
	var dir := Vector2i(0, -1)
	var length := 0
	var height := 0.0
	var color := Color.WHITE


var type: DungeonType
var seed_value := 0
var rooms: Array[Room] = []
var tunnels: Array[Rect2i] = []
## Grid size (cells).
var size := Vector2i.ZERO
var floor_heights := PackedInt32Array()
var ceilings := PackedInt32Array()
## Room index of each cell (-1: a tunnel or rock).
var owners := PackedInt32Array()
var spawns: Array[Spawn] = []
var chests: Array[Chest] = []
var decos: Array[Deco] = []
## The boss (in the last room), the boss's chest (shown after the fight) and the rope up (after the fight).
var boss_cell := Vector2i.ZERO
var boss_chest: Chest
var rope_cell := Vector2i.ZERO
## Where the player comes in (and the way out: daylight at the end of a short tunnel behind it).
var start := Vector2i.ZERO
var exit_cell := Vector2i.ZERO
## World position of the grid's corner (cell (0, 0) at floor 0) and the size of a block (m).
var origin := Vector3.ZERO
var block_size := 0.5

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func _init(dungeon_type: DungeonType, seed_number: int, block := 0.5) -> void:
	type = dungeon_type
	seed_value = seed_number
	block_size = block
	_rng.seed = seed_number
	_noise.seed = seed_number & 0x7fffffff
	_noise.frequency = 0.22
	_noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	_plan_rooms()
	_carve()
	_fill()


# --- asking ---

func index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func is_open(cell: Vector2i) -> bool:
	return inside(cell) and floor_heights[index(cell)] != ROCK


## Floor height of a cell (blocks), ROCK for rock.
func floor_at(cell: Vector2i) -> int:
	return floor_heights[index(cell)] if inside(cell) else ROCK


func ceiling_at(cell: Vector2i) -> int:
	return ceilings[index(cell)] if inside(cell) else 0


## The room a cell belongs to (-1: a tunnel or rock).
func room_at(cell: Vector2i) -> int:
	return owners[index(cell)] if inside(cell) else -1


func cell_at(at: Vector3) -> Vector2i:
	return Vector2i(floori((at.x - origin.x) / block_size), floori((at.z - origin.z) / block_size))


## World position of the middle of a cell, on its floor.
func world_at(cell: Vector2i) -> Vector3:
	var h := maxi(0, floor_at(cell))
	return origin + Vector3((cell.x + 0.5) * block_size, h * block_size, (cell.y + 0.5) * block_size)


## Height (m) of the ground under a world position; rock reads as high (walls stop walking).
func ground_y(at: Vector3) -> float:
	var h := floor_at(cell_at(at))
	if h == ROCK:
		return origin.y + 40.0
	return origin.y + h * block_size


## Whether a world point lies in a room (its rectangle), and which: -1 when not.
func room_of(at: Vector3) -> int:
	var cell := cell_at(at)
	for room in rooms:
		if room.rect.has_point(cell):
			return room.index
	return -1


## Open cells reachable from the start (walking on any floor).
func reachable() -> Dictionary:
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if is_open(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


# --- making ---

func _plan_rooms() -> void:
	var hall := Room.new()
	hall.kind = Kind.HALL
	hall.rect = Rect2i(0, 0, 18, 16)
	rooms.append(hall)
	var fights := _rng.randi_range(type.rooms.x, type.rooms.y)
	var last_dir := Vector2i(0, -1)
	for i in fights + 1:
		var boss := i == fights
		var placed := false
		for attempt in 24:
			var dirs := DIRS.duplicate()
			var d: Vector2i = dirs[_rng.randi() % dirs.size()]
			if d == -last_dir:
				continue
			var room_size := Vector2i(34, 32) if boss else Vector2i(_rng.randi_range(22, 30), _rng.randi_range(22, 28))
			var length := _rng.randi_range(8, 14)
			var made := _next_to(rooms[rooms.size() - 1].rect, d, room_size, length)
			if made.is_empty() or not _free(made[0], made[1]):
				continue
			var room := Room.new()
			room.rect = made[0]
			room.kind = Kind.BOSS if boss else Kind.FIGHT
			room.index = rooms.size()
			room.entry = made[2]
			rooms.append(room)
			tunnels.append(made[1])
			last_dir = d
			placed = true
			break
		if not placed:
			rooms[rooms.size() - 1].kind = Kind.BOSS  # no room left: the last one is the boss's
			break
	# the hall's way out: a short tunnel south to daylight
	var out_x := hall.rect.position.x + hall.rect.size.x / 2
	tunnels.append(Rect2i(out_x - TUNNEL_WIDTH / 2, hall.rect.end.y - 3, TUNNEL_WIDTH, 9))
	hall.entry = Vector2i(out_x, hall.rect.end.y - 1)
	# move everything so the grid starts at (0, 0), with a margin of rock
	var bounds := hall.rect
	for room in rooms:
		bounds = bounds.merge(room.rect)
	for t in tunnels:
		bounds = bounds.merge(t)
	bounds = bounds.grow(3)
	var shift := -bounds.position
	size = bounds.size
	for room in rooms:
		room.rect.position += shift
		room.entry += shift
	for k in tunnels.size():
		tunnels[k].position += shift
	var way_out := tunnels[tunnels.size() - 1]
	exit_cell = Vector2i(way_out.position.x + TUNNEL_WIDTH / 2, way_out.end.y - 2)
	start = Vector2i(exit_cell.x, hall.rect.end.y - 4)


## A room of a size beyond a room in a direction, joined by a straight tunnel of a length:
## [room, tunnel, the cell where the tunnel enters the new room] (empty when it cannot be placed).
func _next_to(from: Rect2i, d: Vector2i, room_size: Vector2i, length: int) -> Array:
	# work along the axis of d; "across" is the other axis
	var along_x := d.x != 0
	var f_pos := from.position.x if along_x else from.position.y
	var f_end := from.end.x if along_x else from.end.y
	var a_pos := from.position.y if along_x else from.position.x
	var a_end := from.end.y if along_x else from.end.x
	var r_along := room_size.x if along_x else room_size.y
	var r_across := room_size.y if along_x else room_size.x
	var sign := d.x if along_x else d.y
	var start_along := (f_end + length) if sign > 0 else (f_pos - length - r_along)
	# overlap across of at least 12 cells, so the tunnel fits with room to spare
	var lo := a_pos - r_across + 12
	var hi := a_end - 12
	if hi < lo:
		return []
	var across := _rng.randi_range(lo, hi)
	var o0 := maxi(a_pos, across) + 3
	var o1 := mini(a_end, across + r_across) - 3 - TUNNEL_WIDTH
	if o1 < o0:
		return []
	var mid := _rng.randi_range(o0, o1)
	var room: Rect2i
	var tunnel: Rect2i
	var entry: Vector2i
	if along_x:
		room = Rect2i(start_along, across, r_along, r_across)
		var t0 := (f_end - 3) if sign > 0 else (start_along + r_along - 3)
		tunnel = Rect2i(t0, mid, length + 6, TUNNEL_WIDTH)
		entry = Vector2i(start_along if sign > 0 else start_along + r_along - 1, mid + TUNNEL_WIDTH / 2)
	else:
		room = Rect2i(across, start_along, r_across, r_along)
		var t0 := (f_end - 3) if sign > 0 else (start_along + r_along - 3)
		tunnel = Rect2i(mid, t0, TUNNEL_WIDTH, length + 6)
		entry = Vector2i(mid + TUNNEL_WIDTH / 2, start_along if sign > 0 else start_along + r_along - 1)
	return [room, tunnel, entry]


## A new room (and its tunnel) keeps clear of the rooms and tunnels already there.
func _free(room: Rect2i, tunnel: Rect2i) -> bool:
	for other in rooms:
		if other.rect.grow(4).intersects(room):
			return false
	for t in tunnels:
		if t.grow(3).intersects(room):
			return false
	for i in rooms.size() - 1:
		if rooms[i].rect.grow(2).intersects(tunnel):
			return false
	return true


func is_crypt() -> bool:
	return type.style == "crypt"


func _carve() -> void:
	var cells := size.x * size.y
	floor_heights.resize(cells)
	floor_heights.fill(ROCK)
	ceilings.resize(cells)
	ceilings.fill(0)
	owners.resize(cells)
	owners.fill(-1)
	for room in rooms:
		var r := room.rect
		var top := BOSS_CEILING if room.kind == Kind.BOSS else ROOM_CEILING
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var edge := mini(mini(x - r.position.x, r.end.x - 1 - x), mini(z - r.position.y, r.end.y - 1 - z))
				var n := _noise.get_noise_2d(x, z)
				if not is_crypt() and edge < RAGGED and n > -0.4 + 0.38 * edge:
					continue
				var i := index(Vector2i(x, z))
				floor_heights[i] = 0
				owners[i] = room.index
				if is_crypt():
					ceilings[i] = top - 2 + mini(edge, 2)  # a low vault
				else:
					# the roof bulges up away from the walls
					ceilings[i] = top - 3 + mini(edge, 3) + roundi((_noise.get_noise_2d(x * 2 + 100, z * 2) + 1.0) * 1.0)
	for t in tunnels:
		for z in range(t.position.y, t.end.y):
			for x in range(t.position.x, t.end.x):
				var i := index(Vector2i(x, z))
				floor_heights[i] = 0
				ceilings[i] = maxi(ceilings[i], TUNNEL_CEILING)


## Who lives where, the chests, crates, lanterns, veins and the rest.
func _fill() -> void:
	var chest_rooms: Array[int] = []
	for room in rooms:
		match room.kind:
			Kind.HALL:
				if is_crypt():
					_add_pillars(room, [])
					_add_tomb(room)
				_decorate(room, false)
				if not is_crypt():
					_add_cart(room)
			Kind.FIGHT:
				if is_crypt():
					_add_pillars(room, [])
					for k in _rng.randi_range(1, 2):
						_add_tomb(room)
				_decorate(room, not is_crypt() and _rng.randf() < 0.5)
				_populate(room)
				for k in _rng.randi_range(type.room_chests.x, type.room_chests.y):
					chest_rooms.append(room.index)
				if not is_crypt() and _rng.randf() < 0.5:
					_add_cart(room)
			Kind.BOSS:
				var c := room.rect.get_center()
				var away := c - room.entry
				var step := Vector2i(signi(away.x), 0) if absi(away.x) > absi(away.y) else Vector2i(0, signi(away.y))
				if is_crypt():
					_add_pillars(room, [c, c + step * 6, c + step * 11])
				_decorate(room, false)
				boss_cell = c + step * 6
				boss_chest = Chest.new()
				boss_chest.id = "boss"
				boss_chest.cell = c
				boss_chest.facing = -step
				boss_chest.room = room.index
				rope_cell = c + step * 11
				_make_open(rope_cell)
	if chest_rooms.is_empty():
		for room in rooms:
			if room.kind == Kind.FIGHT:
				chest_rooms.append(room.index)
				break
	var mimic_at := _rng.randi() % maxi(1, chest_rooms.size()) if _rng.randf() < type.mimic_chance else -1
	for k in chest_rooms.size():
		var chest := _place_chest(rooms[chest_rooms[k]], k)
		if chest:
			chest.mimic = k == mimic_at
			chests.append(chest)
	for t in tunnels:
		_decorate_tunnel(t)


## Enemies of a room: a group in the middle, slingers on stacks of crates by the walls.
func _populate(room: Room) -> void:
	var count := _rng.randi_range(type.room_enemies.x, type.room_enemies.y)
	var r := room.rect
	var center := r.get_center() + Vector2i(_rng.randi_range(-3, 3), _rng.randi_range(-3, 3))
	for k in count:
		var kind: EnemyType = type.enemies[_rng.randi() % type.enemies.size()]
		var spawn := Spawn.new()
		spawn.type = kind
		spawn.room = room.index
		if kind.attack == EnemyType.Attack.THROW:
			var crates := _crate_spot(room)
			if crates != Vector2i.MAX:
				for dz in 3:
					for dx in 3:
						floor_heights[index(crates + Vector2i(dx - 1, dz - 1))] = CRATE_HEIGHT
				spawn.cell = crates
				spawns.append(spawn)
				continue
		var a := TAU * k / count + _rng.randf() * 0.5
		spawn.cell = _open_near(center + Vector2i(Vector2.from_angle(a) * 3.5))
		spawns.append(spawn)


## A 3x3 spot by a wall, away from the tunnels, for a stack of crates (Vector2i.MAX when none fits).
func _crate_spot(room: Room) -> Vector2i:
	var r := room.rect
	for attempt in 30:
		var c := Vector2i(_rng.randi_range(r.position.x + RAGGED + 2, r.end.x - RAGGED - 3),
			_rng.randi_range(r.position.y + RAGGED + 2, r.end.y - RAGGED - 3))
		var edge := mini(mini(c.x - r.position.x, r.end.x - 1 - c.x), mini(c.y - r.position.y, r.end.y - 1 - c.y))
		if edge > RAGGED + 4 or Vector2(c - room.entry).length() < 9.0 or _near_tunnel(c, 5):
			continue
		var ok := true
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				ok = ok and floor_at(c + Vector2i(dx, dz)) == 0
		if ok:
			return c
	return Vector2i.MAX


func _near_tunnel(c: Vector2i, distance: int) -> bool:
	for t in tunnels:
		if t.grow(distance).has_point(c):
			return true
	return false


## The nearest open floor cell (height 0) to a cell inside the dungeon.
func _open_near(c: Vector2i) -> Vector2i:
	for ring in 12:
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				var p := c + Vector2i(dx, dz)
				if floor_at(p) == 0 and floor_at(p + Vector2i(1, 0)) == 0 and floor_at(p + Vector2i(0, 1)) == 0:
					return p
	return c


func _make_open(c: Vector2i) -> void:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var p := c + Vector2i(dx, dz)
			if inside(p) and floor_heights[index(p)] == ROCK:
				floor_heights[index(p)] = 0
				ceilings[index(p)] = BOSS_CEILING - 3


## A chest by a wall of a room, facing in.
func _place_chest(room: Room, k: int) -> Chest:
	var r := room.rect
	for attempt in 40:
		var side := _rng.randi() % 4
		var along := _rng.randf_range(0.25, 0.75)
		var c: Vector2i
		var facing: Vector2i
		match side:
			0:
				c = Vector2i(r.position.x + int(r.size.x * along), r.position.y + RAGGED + 1)
				facing = Vector2i(0, 1)
			1:
				c = Vector2i(r.position.x + int(r.size.x * along), r.end.y - RAGGED - 2)
				facing = Vector2i(0, -1)
			2:
				c = Vector2i(r.position.x + RAGGED + 1, r.position.y + int(r.size.y * along))
				facing = Vector2i(1, 0)
			_:
				c = Vector2i(r.end.x - RAGGED - 2, r.position.y + int(r.size.y * along))
				facing = Vector2i(-1, 0)
		if _near_tunnel(c, 3):
			continue
		var ok := true
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				ok = ok and floor_at(c + Vector2i(dx, dz)) == 0
		if not ok:
			continue
		var chest := Chest.new()
		chest.id = "c%d" % k
		chest.cell = c
		chest.facing = facing
		chest.room = room.index
		return chest
	return null


## Lanterns along the walls, glowing veins and crystals, sometimes scaffolding.
func _decorate(room: Room, scaffold: bool) -> void:
	var r := room.rect
	var veins := type.vein_colors
	# lanterns: one near each wall's middle (skipping walls with a tunnel)
	for side in 4:
		var c: Vector2i
		match side:
			0:
				c = Vector2i(r.position.x + r.size.x / 2 + _rng.randi_range(-4, 4), r.position.y + RAGGED + 1)
			1:
				c = Vector2i(r.position.x + r.size.x / 2 + _rng.randi_range(-4, 4), r.end.y - RAGGED - 2)
			2:
				c = Vector2i(r.position.x + RAGGED + 1, r.position.y + r.size.y / 2 + _rng.randi_range(-4, 4))
			_:
				c = Vector2i(r.end.x - RAGGED - 2, r.position.y + r.size.y / 2 + _rng.randi_range(-4, 4))
		if _near_tunnel(c, 2) or floor_at(c) != 0:
			continue
		var lamp := Deco.new()
		lamp.kind = "lantern"
		lamp.cell = c
		decos.append(lamp)
	# veins: on open cells next to rock
	var wanted := 6 + _rng.randi() % 6
	for attempt in 200:
		if wanted <= 0:
			break
		var c := Vector2i(_rng.randi_range(r.position.x, r.end.x - 1), _rng.randi_range(r.position.y, r.end.y - 1))
		if floor_at(c) != 0:
			continue
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if floor_at(c + d) == ROCK:
				var vein := Deco.new()
				vein.kind = "vein"
				vein.cell = c
				vein.dir = d
				vein.height = _rng.randf_range(1.5, 9.0)
				vein.color = veins[_rng.randi() % veins.size()] if not veins.is_empty() else Color(1, 0.6, 0.2)
				decos.append(vein)
				wanted -= 1
				if _rng.randf() < 0.35:
					var crystal := Deco.new()
					crystal.kind = "crystal"
					crystal.cell = c
					crystal.dir = d
					crystal.color = vein.color
					decos.append(crystal)
				break
	if scaffold:
		# along the wall facing the entry
		var c := r.get_center()
		var away := c - room.entry
		var d := Vector2i(signi(away.x), 0) if absi(away.x) > absi(away.y) else Vector2i(0, signi(away.y))
		var p := c
		while floor_at(p + d) == 0 and r.has_point(p + d):
			p += d
		if Vector2(p - c).length() > 4.0 and not _near_tunnel(p, 4):
			var s := Deco.new()
			s.kind = "scaffold"
			s.cell = p
			s.dir = d
			s.length = 10
			decos.append(s)


## Square stone pillars (2x2 cells of rock) in two rows along a crypt room's longer walls, away from the tunnels'
## mouths and from the given cells (the boss's place, its chest, the rope).
func _add_pillars(room: Room, keep_free: Array) -> void:
	var r := room.rect
	var along_x := r.size.x >= r.size.y
	var length := r.size.x if along_x else r.size.y
	var inset := 5
	for side in 2:
		var k := 5
		while k < length - 6:
			var c: Vector2i
			if along_x:
				c = Vector2i(r.position.x + k, r.position.y + inset if side == 0 else r.end.y - inset - 2)
			else:
				c = Vector2i(r.position.x + inset if side == 0 else r.end.x - inset - 2, r.position.y + k)
			k += 7
			var ok := not _near_tunnel(c, 4) and Vector2(c - room.entry).length() > 7.0
			for free: Vector2i in keep_free:
				ok = ok and Vector2(c - free).length() > 5.0
			if not ok:
				continue
			for dz in 2:
				for dx in 2:
					var p := c + Vector2i(dx, dz)
					floor_heights[index(p)] = ROCK
					owners[index(p)] = -1
			var pillar := Deco.new()
			pillar.kind = "pillar"
			pillar.cell = c
			pillar.height = float(ceiling_at(c + Vector2i(-1, 0)))
			decos.append(pillar)


## A sarcophagus by a crypt room's wall: raised cells (like a stack of crates) with a lid on top.
func _add_tomb(room: Room) -> void:
	var r := room.rect
	for attempt in 20:
		var vertical := _rng.randf() < 0.5
		var size := Vector2i(3, 5) if vertical else Vector2i(5, 3)
		var c := Vector2i(_rng.randi_range(r.position.x + 3, r.end.x - 3 - size.x), _rng.randi_range(r.position.y + 3, r.end.y - 3 - size.y))
		var edge := mini(mini(c.x - r.position.x, r.end.x - c.x - size.x), mini(c.y - r.position.y, r.end.y - c.y - size.y))
		if edge > 9 or _near_tunnel(c, 4) or Vector2(c - room.entry).length() < 9.0 or Vector2(c - r.get_center()).length() < 6.0:
			continue
		var ok := true
		for dz in range(-1, size.y + 1):
			for dx in range(-1, size.x + 1):
				ok = ok and floor_at(c + Vector2i(dx, dz)) == 0
		if not ok:
			continue
		for dz in size.y:
			for dx in size.x:
				floor_heights[index(c + Vector2i(dx, dz))] = CRATE_HEIGHT
		var tomb := Deco.new()
		tomb.kind = "tomb"
		tomb.cell = c
		tomb.dir = Vector2i(0, 1) if vertical else Vector2i(1, 0)
		tomb.length = 5
		decos.append(tomb)
		return


## A cart on a short stretch of rails by a wall.
func _add_cart(room: Room) -> void:
	var r := room.rect
	for attempt in 20:
		var c := Vector2i(_rng.randi_range(r.position.x + RAGGED + 3, r.end.x - RAGGED - 4),
			_rng.randi_range(r.position.y + RAGGED + 3, r.end.y - RAGGED - 4))
		if Vector2(c - r.get_center()).length() < 5.0 or _near_tunnel(c, 3) or Vector2(c - room.entry).length() < 8.0:
			continue
		var ok := true
		for dz in range(-3, 4):
			for dx in range(-2, 3):
				ok = ok and floor_at(c + Vector2i(dx, dz)) == 0
		if not ok:
			continue
		var rails := Deco.new()
		rails.kind = "rails"
		rails.cell = c + Vector2i(0, -3)
		rails.dir = Vector2i(0, 1)
		rails.length = 7
		decos.append(rails)
		var cart := Deco.new()
		cart.kind = "cart"
		cart.cell = c
		cart.dir = Vector2i(0, 1)
		decos.append(cart)
		return


## Timber frames every few cells, rails along the floor and a lantern in the middle (a crypt: arches, no rails).
func _decorate_tunnel(t: Rect2i) -> void:
	var along_x := t.size.x > t.size.y
	var d := Vector2i(1, 0) if along_x else Vector2i(0, 1)
	var length := t.size.x if along_x else t.size.y
	var mid := Vector2i(t.position.x, t.position.y + TUNNEL_WIDTH / 2) if along_x else Vector2i(t.position.x + TUNNEL_WIDTH / 2, t.position.y)
	if not is_crypt():
		var rails := Deco.new()
		rails.kind = "rails"
		rails.cell = mid
		rails.dir = d
		rails.length = length
		decos.append(rails)
	for k in range(3, length - 2, 5):
		var s := Deco.new()
		s.kind = "support"
		s.cell = mid + d * k
		s.dir = d
		decos.append(s)
	var lamp := Deco.new()
	lamp.kind = "lantern"
	lamp.cell = mid + d * (length / 2)
	lamp.height = 1.0  # hangs from the beam
	decos.append(lamp)
