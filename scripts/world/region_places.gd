class_name RegionPlaces
extends RefCounted
## Places of each region (GDD 5.3), a pure function of the seed like the terrain: the capital village
## (a stone square with a shrine, a well and the enchanter, winding streets with houses along them, gardens, lamps, barrels)
## and fast travel shrines. Roads (RoadNet) link each capital with the capitals of the neighbouring regions,
## and paths lead from the shrines to the capital.
## Places are found on the raw land (TerrainGenerator.raw_height_at); the generator then flattens the ground
## under them. Worked out once per region and kept (with a lock: worker threads build terrain at the same time).
## Positions in columns, heights in blocks.

## A mine's yard: flat ground this far (columns) around its centre; the rock face this far from the centre
## towards the hill; the hill: its height (blocks), the half-width and depth of its flat top, how far it slopes down.
const MINE_YARD := 15
const MINE_FACE := 11
const HILL_HEIGHT := 14
const HILL_HALF := 11
const HILL_DEPTH := 14
const HILL_FALL := 20
## A farm: flat ground this far (columns) around its centre.
const FARM_RADIUS := 48
## Parts of a farm in its own frame (forward: towards the barn's back, across: to the side), columns:
## Rect2i(forward from, across from, forward size, across size). A grid of 3 x 3 cells with paths between them:
## the barn's yard in the middle, eight fields around it.
const FARM_FIELDS: Array[Rect2i] = [Rect2i(-33, -32, 16, 16), Rect2i(-33, -10, 16, 21), Rect2i(-33, 17, 16, 16),
	Rect2i(-11, -32, 22, 16), Rect2i(-11, 17, 22, 16),
	Rect2i(17, -32, 16, 16), Rect2i(17, -10, 16, 21), Rect2i(17, 17, 16, 16)]
## The whole grid (paths between the fields) and its middle cell (the barn's yard).
const FARM_GRID := Rect2i(-33, -32, 66, 65)
const FARM_YARD := Rect2i(-11, -10, 22, 21)
const FARM_BARN := Rect2i(-5, -8, 12, 17)
## The shed stands beside the grid, its door towards the farm.
const FARM_SHED := Rect2i(-3, 36, 7, 7)
## A graveyard over a necropolis: flat ground this far (columns) around its centre; its wall (Rect2i(forward from,
## across from, forward size, across size), the gate in the near side); the crypt over the stairs down (its front
## this far forward, half as wide across, this deep); rows of graves (forward) and their places across; the path
## from the gate to the crypt (half width).
const GRAVEYARD_RADIUS := 24
const GRAVEYARD_WALL := Rect2i(-18, -17, 33, 35)
const CRYPT_FRONT := 6
const CRYPT_HALF := 6
const CRYPT_DEPTH := 9
const GRAVE_ROWS: Array[int] = [-13, -8, -3, 2]
const GRAVE_COLUMNS: Array[int] = [-14, -10, -6, 6, 10, 14]
const GRAVEYARD_PATH := 2.5
## Dungeon entrances keep this far (columns) from villages and shrines.
const DUNGEON_SPACING := 90


## Where a farm field's gate opens (in the farm's own frame): towards the path to the barn's yard.
static func farm_gate(local: Rect2i) -> Vector2i:
	var c := Vector2(local.position) + Vector2(local.size) * 0.5
	if absf(c.y) > FARM_YARD.end.y:
		return Vector2i(0, -signi(roundi(c.y)))
	return Vector2i(-signi(roundi(c.x)), 0)


## A house of a village: walls on a stone foundation with a stepped roof along its longer side.
## Kinds: COTTAGE (one storey, timber frame), TOWNHOUSE (stone ground floor, an overhanging upper storey),
## HALL (long and low, a wide door).
class House:
	extends RefCounted
	## Footprint in columns.
	var rect: Rect2i
	## Height of the ground (the square's level) the house stands on.
	var floor_height: int
	var wall_height: int
	## Side with the door (a unit step towards the square).
	var door: Vector2i
	var wall: Color
	var roof: Color
	var chimney: bool
	var kind := 0
	var shutters: Color
	var flowers := false

	## Column in front of the door (where the path starts).
	func door_column() -> Vector2i:
		var c := rect.get_center()
		var half := rect.size / 2
		return c + Vector2i(door.x * (half.x + 1), door.y * (half.y + 1))


## Something small standing in a village: "well", "lamp", "barrel", "crate", "stall", "fence" (around rect);
## by a mine: "mine_entrance", "rails", "cart", "crane", "ore_pile" (turned by dir: the way into the hill).
## by a farm: "field_fence" (around rect, a gate towards dir), "crops", "hay", "farm_cart", "scarecrow", "wheel";
## by a graveyard: "graveyard_wall" (around rect, the gate towards dir), "crypt", "grave" (rect.position.x: the
## headstone's shape), "dead_tree", "grave_lamp".
class Prop:
	extends RefCounted
	var kind: String
	var column: Vector2i
	var height: int
	var rect: Rect2i
	var color: Color
	var dir := Vector2i(0, -1)


## A dungeon in the world (GDD 5.3). A mine: a flat yard with sheds, a crane, rails and carts, and behind it
## a grassy hill with a rock face; the timber-framed tunnel goes into it. The inside is a separate map
## (DungeonLayout). A farm (surface): a barn in the middle of eight fenced fields (FarmBarn, a node: it can be
## wrecked) and a shed; the fight happens right there (Farm).
class DungeonSite:
	extends RefCounted
	## Unique in the world: "<region x>_<region z>_d".
	var id: String
	var type: DungeonType
	var region: Vector2i
	## Centre of the flat yard, its height (blocks) and the way from it into the hill (a unit step).
	var yard: Vector2i
	var height: int
	var dir := Vector2i(0, -1)
	## Level of the enemies inside (the region's level there).
	var level := 1
	## A farm's fields and barn (columns; empty for a mine).
	var fields: Array[Rect2i] = []
	var barn := Rect2i()
	## A graveyard's graves (the middle of each mound) and its guards: where each stands and which of the
	## type's guards it is (ghouls wait in graves, archers stand behind headstones).
	var graves: Array[Vector2i] = []
	var guard_spots: Array[Vector2i] = []
	var guard_kinds: Array[int] = []

	func is_surface() -> bool:
		return type.surface

	## A graveyard with a crypt over the necropolis (otherwise a mine's yard and hill, or a farm).
	func is_graveyard() -> bool:
		return not type.surface and type.style == "crypt"

	func is_mine() -> bool:
		return not type.surface and not is_graveyard()

	## Flat ground this far (columns) around the yard.
	func radius() -> int:
		if is_surface():
			return FARM_RADIUS
		return GRAVEYARD_RADIUS if is_graveyard() else MINE_YARD

	## A column given forward (along dir) and across (to the side) from the yard's centre.
	func at(forward: int, across: int) -> Vector2i:
		return yard + dir * forward + Vector2i(-dir.y, dir.x) * across

	## A direction given in the site's own frame (x: forward, y: across) in the world.
	func turn(local: Vector2i) -> Vector2i:
		return dir * local.x + Vector2i(-dir.y, dir.x) * local.y

	## Columns of a rectangle given in the site's own frame (see FARM_FIELDS).
	func rect(local: Rect2i) -> Rect2i:
		var a := at(local.position.x, local.position.y)
		var b := at(local.end.x - 1, local.end.y - 1)
		return Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), (a - b).abs() + Vector2i.ONE)

	## The first column of the hill in the middle of the rock face (where the tunnel goes in).
	func face() -> Vector2i:
		return yard + dir * MINE_FACE

	## The yard column in front of the tunnel (where the player stands to go in, and comes out);
	## on a farm the yard in front of the barn (where its boss comes up); in a graveyard in front of the crypt.
	func door() -> Vector2i:
		if is_surface():
			return at(FARM_BARN.position.x - 4, 0)
		if is_graveyard():
			return at(CRYPT_FRONT - 2, 0)
		return face() - dir

	func display_name() -> String:
		return TranslationServer.translate(type.name_key)


## A fast travel shrine.
class Shrine:
	extends RefCounted
	## Unique in the world: "<region x>_<region z>_<number>" (number 0 = the capital's shrine).
	var id: String
	var region: Vector2i
	var column: Vector2i
	## Height of the shrine's pad.
	var height: int
	var capital := false
	## Made-up name (same in every language).
	var name := ""

	func display_name() -> String:
		var key := "SHRINE_CAPITAL" if capital else "SHRINE_NAME"
		return TranslationServer.translate(key) % name


## Everything placed in one region.
class Sites:
	extends RefCounted
	var region: Vector2i
	## Centre of the capital's square, or Vector2i.MAX when the region has no room for one (e.g. mostly sea).
	var capital := Vector2i.MAX
	## Height of the village ground.
	var capital_height := 0
	var houses: Array[House] = []
	var shrines: Array[Shrine] = []
	## Village streets (centre lines, columns), gardens (tilled ground) and small things.
	var streets: Array[PackedVector2Array] = []
	var gardens: Array[Rect2i] = []
	var props: Array[Prop] = []
	## Where the enchanter stands on the square (Vector2i.MAX: no village).
	var enchanter := Vector2i.MAX
	var dungeons: Array[DungeonSite] = []

	func has_capital() -> bool:
		return capital != Vector2i.MAX


const COTTAGE := 0
const TOWNHOUSE := 1
const HALL := 2
## Half widths (columns) of streets, roads and paths.
const STREET_HALF := 2.3
const ROAD_HALF := 2.0
const PATH_HALF := 1.1

var config: RegionConfig
var _sites: Dictionary = {}
var _nets: Dictionary = {}
var _mutex := Mutex.new()


func _init(region_config: RegionConfig) -> void:
	config = region_config


## The places of a region (found the first time they are asked for).
func sites(gen: TerrainGenerator, region: Vector2i) -> Sites:
	_mutex.lock()
	var known: Sites = _sites.get(region)
	_mutex.unlock()
	if known:
		return known
	var found := _find(gen, region)
	_mutex.lock()
	if _sites.has(region):
		found = _sites[region]  # another thread was quicker: keep one answer
	else:
		_sites[region] = found
	_mutex.unlock()
	return found


## Places of the regions around a column (its region and the 8 around it in the region grid).
func sites_around(gen: TerrainGenerator, column: Vector2i) -> Array[Sites]:
	var result: Array[Sites] = []
	var home := gen.regions.region_at(column.x, column.y)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			result.append(sites(gen, home + Vector2i(dx, dz)))
	return result


## Shrines within a distance (columns) of a column.
func shrines_near(gen: TerrainGenerator, column: Vector2i, distance: float) -> Array[Shrine]:
	var result: Array[Shrine] = []
	for s in sites_around(gen, column):
		for shrine in s.shrines:
			if Vector2(shrine.column - column).length() <= distance:
				result.append(shrine)
	return result


## A shrine by its id, or null.
func shrine_by_id(gen: TerrainGenerator, id: String) -> Shrine:
	var parts := id.split("_")
	if parts.size() != 3:
		return null
	var s := sites(gen, Vector2i(parts[0].to_int(), parts[1].to_int()))
	for shrine in s.shrines:
		if shrine.id == id:
			return shrine
	return null


## The flattened height of a column of a region, given its raw height (the generator calls this).
func flatten(gen: TerrainGenerator, region: Vector2i, x: int, z: int, raw: float) -> float:
	var s := sites(gen, region)
	var p := Vector2(x, z)
	var blend := float(config.flatten_blend)
	if s.has_capital():
		var d := p.distance_to(Vector2(s.capital))
		if d < config.village_radius + blend:
			return lerpf(s.capital_height, raw, smoothstep(config.village_radius, config.village_radius + blend, d))
	for shrine in s.shrines:
		if shrine.capital:
			continue
		var d := p.distance_to(Vector2(shrine.column))
		if d < config.shrine_pad + blend * 0.5:
			return lerpf(shrine.height, raw, smoothstep(config.shrine_pad, config.shrine_pad + blend * 0.5, d))
	for site in s.dungeons:
		if not site.is_mine():
			var d := p.distance_to(Vector2(site.yard))
			if d < site.radius() + blend:
				raw = lerpf(site.height, raw, smoothstep(site.radius(), site.radius() + blend, d))
		else:
			raw = mine_height(site, p, raw, blend)
	return raw


## Height of a column by a mine (given its height without the mine): the flat yard, easing back into the land,
## and the hill behind it, with a straight rock face towards the yard and terraced slopes elsewhere.
static func mine_height(site: DungeonSite, p: Vector2, raw: float, blend: float) -> float:
	var rel := p - Vector2(site.yard)
	var dist := rel.length()
	if dist > MINE_YARD + MINE_FACE + HILL_DEPTH + HILL_FALL + blend:
		return raw
	var out := raw
	if dist < MINE_YARD + blend * 0.5:
		out = lerpf(site.height, raw, smoothstep(MINE_YARD, MINE_YARD + blend * 0.5, dist))
	var d := Vector2(site.dir)
	var forward := rel.dot(d)
	if forward >= MINE_FACE:
		var across := maxf(0.0, absf(rel.dot(Vector2(-d.y, d.x))) - HILL_HALF)
		var behind := maxf(0.0, forward - (MINE_FACE + HILL_DEPTH))
		var k := 1.0 - smoothstep(0.0, HILL_FALL, Vector2(across, behind).length())
		if k > 0.0:
			out = maxf(out, site.height + floorf(HILL_HEIGHT * k / 2.0) * 2.0)
	return out


## What covers the ground of a column: "square", "garden", "street", "road", "path" (the last three also with
## "_mid": their middle), "pad", "yard" (a mine's), "rock" (the edge of its rock face) or "" (plain land).
## Used for top colours.
func ground_at(gen: TerrainGenerator, region: Vector2i, x: int, z: int) -> String:
	var s := sites(gen, region)
	var p := Vector2(x, z)
	if s.has_capital():
		var d := p.distance_to(Vector2(s.capital))
		if d < config.square_radius:
			return "square"
		if d < config.village_radius:
			for g in s.gardens:
				if g.has_point(Vector2i(x, z)):
					return "garden"
	for shrine in s.shrines:
		if not shrine.capital and p.distance_to(Vector2(shrine.column)) < config.shrine_pad:
			return "pad"
	for site in s.dungeons:
		var rel := p - Vector2(site.yard)
		var d := Vector2(site.dir)
		var forward := rel.dot(d)
		if site.is_surface():
			if rel.length() >= FARM_RADIUS:
				continue
			for field in site.fields:
				if field.has_point(Vector2i(x, z)):
					return "garden"
			if site.barn.grow(2).has_point(Vector2i(x, z)):
				return "yard"
			var local := Vector2i(roundi(forward), roundi(rel.dot(Vector2(-d.y, d.x))))
			if FARM_YARD.has_point(local):
				return "yard"
			if FARM_GRID.has_point(local):
				return "path"
			continue
		if site.is_graveyard():
			if rel.length() >= GRAVEYARD_RADIUS:
				continue
			var across := absf(rel.dot(Vector2(-d.y, d.x)))
			if forward >= CRYPT_FRONT - 4 and forward < CRYPT_FRONT + CRYPT_DEPTH + 1 and across < CRYPT_HALF + 2:
				return "yard"
			if across < GRAVEYARD_PATH and forward >= GRAVEYARD_WALL.position.x - 3 and forward < CRYPT_FRONT:
				return "path"
			continue
		if forward < MINE_FACE and rel.length() < MINE_YARD - 1:
			return "yard"
		if forward >= MINE_FACE and forward < MINE_FACE + 2 and absf(rel.dot(Vector2(-d.y, d.x))) < HILL_HALF:
			return "rock"
	return net(gen, region).way_at(x, z)


## True when a tree must not grow at a column (in a village, on a shrine's pad, in a mine's yard or at its face).
func keeps_clear(gen: TerrainGenerator, region: Vector2i, column: Vector2i) -> bool:
	var s := sites(gen, region)
	var p := Vector2(column)
	if s.has_capital() and p.distance_to(Vector2(s.capital)) < config.village_radius + 10:
		return true
	for shrine in s.shrines:
		if p.distance_to(Vector2(shrine.column)) < config.shrine_pad + 6:
			return true
	for site in s.dungeons:
		var rel := p - Vector2(site.yard)
		var d := Vector2(site.dir)
		var forward := rel.dot(d)
		if rel.length() < site.radius() + 6:
			return true
		if not site.is_mine():
			continue
		if forward > MINE_FACE - 4 and forward < MINE_FACE + 5 and absf(rel.dot(Vector2(-d.y, d.x))) < HILL_HALF + 8:
			return true
	return net(gen, region).distance(column) < 3.0


## The roads and paths touching a region (worked out the first time they are asked for).
func net(gen: TerrainGenerator, region: Vector2i) -> RoadNet:
	_mutex.lock()
	var known: RoadNet = _nets.get(region)
	_mutex.unlock()
	if known:
		return known
	var made := _make_net(gen, region)
	_mutex.lock()
	if _nets.has(region):
		made = _nets[region]
	else:
		_nets[region] = made
	_mutex.unlock()
	return made


func _make_net(gen: TerrainGenerator, region: Vector2i) -> RoadNet:
	var n := RoadNet.new()
	var s := sites(gen, region)
	if s.has_capital():
		for street in s.streets:
			n.add(_way(street, STREET_HALF, "street"))
		# a short path from every door to the nearest street
		for house in s.houses:
			var door := Vector2(house.door_column()) + Vector2(0.5, 0.5)
			var near := _nearest_on(s.streets, door)
			if door.distance_to(near) < 30.0:
				n.add(_way(PackedVector2Array([door, near]), PATH_HALF, "path"))
	# roads to the capitals of the four neighbours (the same line from both sides)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var other := region + d
		var first := region if (region.x < other.x or region.y < other.y) else other
		var second := other if first == region else region
		var a := sites(gen, first)
		var b := sites(gen, second)
		if not a.has_capital() or not b.has_capital():
			continue
		var start := _street_end_towards(a, Vector2(b.capital))
		var end := _street_end_towards(b, Vector2(a.capital))
		var h := gen.regions.hash_of(first.x, first.y, 70 + (0 if second.x != first.x else 1))
		n.add(_way(RoadNet.winding(start, end, h, 110.0, 80.0), ROAD_HALF, "road"))
	# paths from the shrines to the village
	if s.has_capital():
		for shrine in s.shrines:
			if shrine.capital:
				continue
			var from := Vector2(shrine.column) + Vector2(0.5, 0.5)
			var to := _street_end_towards(s, from)
			var h := gen.regions.hash_of(region.x, region.y, 80 + shrine.id.hash() % 50)
			n.add(_way(RoadNet.winding(from, to, h, 70.0, 35.0), PATH_HALF + 0.3, "path"))
		# and from the dungeon's yard
		for site in s.dungeons:
			var from := Vector2(site.yard) - Vector2(site.dir) * (site.radius() - 3) + Vector2(0.5, 0.5)
			if site.is_surface():
				from = Vector2(site.at(FARM_GRID.position.x - 3, -14)) + Vector2(0.5, 0.5)  # a farm: at a side path
			var to := _street_end_towards(s, from)
			var h := gen.regions.hash_of(region.x, region.y, 75)
			n.add(_way(RoadNet.winding(from, to, h, 70.0, 35.0), PATH_HALF + 0.3, "path"))
	return n


static func _way(points: PackedVector2Array, half: float, kind: String) -> RoadNet.Way:
	var w := RoadNet.Way.new()
	w.points = points
	w.half_width = half
	w.kind = kind
	return w


## The outer end of the street that points most towards a place (the capital itself if there are none).
static func _street_end_towards(s: Sites, target: Vector2) -> Vector2:
	var best := Vector2(s.capital)
	var best_d := INF
	for street in s.streets:
		var end := street[street.size() - 1]
		var d := end.distance_to(target)
		if d < best_d:
			best_d = d
			best = end
	return best


static func _nearest_on(lines: Array[PackedVector2Array], p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for line in lines:
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			if q.distance_to(p) < best_d:
				best_d = q.distance_to(p)
				best = q
	return best


# --- finding places ---

func _find(gen: TerrainGenerator, region: Vector2i) -> Sites:
	var s := Sites.new()
	s.region = region
	var regions := gen.regions
	var center := Vector2i(regions.center_of(region))
	var seed_hash := regions.hash_of(region.x, region.y, 21)
	# the capital: the flat land spot nearest to the region's centre
	var reach := config.village_radius + config.flatten_blend
	for ring in range(0, 760, 40):
		var steps := maxi(1, ring / 20)
		for k in steps:
			var angle := TAU * (k + float(seed_hash % 100) / 100.0) / steps
			var c := center + Vector2i(Vector2.from_angle(angle) * ring)
			var h := _flat_land(gen, region, c, reach, 6)
			if h != -1000:
				s.capital = c
				s.capital_height = h
				break
		if s.has_capital():
			break
	if s.has_capital():
		_build_village(gen, s)
		var square := Shrine.new()
		square.id = "%d_%d_0" % [region.x, region.y]
		square.region = region
		square.column = s.capital
		square.height = s.capital_height
		square.capital = true
		square.name = regions.region(region).name
		s.shrines.append(square)
	# shrines: spread around the centre, on small flat land spots
	var size := float(regions.config.region_size)
	var count := config.shrines_per_region
	for k in count:
		var angle := TAU * (k + float(regions.hash_of(region.x, region.y, 30 + k) % 60) / 100.0) / count
		var away := size * (0.22 + float(regions.hash_of(region.x, region.y, 40 + k) % 18) / 100.0)
		var aim := center + Vector2i(Vector2.from_angle(angle) * away)
		var spot := _find_shrine_spot(gen, s, aim)
		if spot == Vector2i.MAX:
			continue
		var shrine := Shrine.new()
		shrine.id = "%d_%d_%d" % [region.x, region.y, k + 1]
		shrine.region = region
		shrine.column = spot
		shrine.height = roundi(gen.raw_height_at(spot.x, spot.y))
		shrine.name = regions.make_name(regions.hash_of(region.x, region.y, 50 + k))
		s.shrines.append(shrine)
	var biome := regions.biome_of(region)
	if not biome.dungeons.is_empty():
		_add_dungeon(gen, s, biome)
	return s


## Height of a spot if the land within radius is dry, low enough, about flat (heights within tolerance) and all
## in the region; -1000 otherwise.
func _flat_land(gen: TerrainGenerator, region: Vector2i, c: Vector2i, radius: int, tolerance: int) -> int:
	var cfg := gen.config
	var h := roundi(gen.raw_height_at(c.x, c.y))
	if h <= cfg.sea_level + 3 or h >= cfg.sea_level + cfg.rock_height - 8:
		return -1000
	for r: float in [radius * 0.4, radius * 0.75, radius * 1.0]:
		for k in 10:
			var p := c + Vector2i(Vector2.from_angle(TAU * k / 10.0) * r)
			var ph := gen.raw_height_at(p.x, p.y)
			if ph <= cfg.sea_level + 2 or absf(ph - h) > tolerance:
				return -1000
			if r == radius and gen.regions.region_at(p.x, p.y) != region:
				return -1000
	return h


func _find_shrine_spot(gen: TerrainGenerator, s: Sites, aim: Vector2i) -> Vector2i:
	var reach := config.shrine_pad + config.flatten_blend / 2
	for ring in range(0, 240, 24):
		var steps := maxi(1, ring / 12)
		for k in steps:
			var c := aim + Vector2i(Vector2.from_angle(TAU * k / steps) * ring)
			if s.has_capital() and Vector2(c - s.capital).length() < config.village_radius + config.flatten_blend + reach:
				continue
			var crowded := false
			for other in s.shrines:
				crowded = crowded or Vector2(c - other.column).length() < config.shrine_spacing
			if crowded:
				continue
			if _flat_land(gen, s.region, c, reach, 3) != -1000:
				return c
	return Vector2i.MAX


## A dungeon of the biome: on flat land somewhere between the centre and the edge, away from the village and the
## shrines, with a mine's hill (or a farm's barn) on the side where the land rises. When the kind picked for the
## region finds no room, the biome's other kinds try.
func _add_dungeon(gen: TerrainGenerator, s: Sites, biome: Biome) -> void:
	var regions := gen.regions
	var r := s.region
	var first := regions.hash_of(r.x, r.y, 140) % biome.dungeons.size()
	for k in biome.dungeons.size():
		var type := biome.dungeons[(first + k) % biome.dungeons.size()]
		if _place_dungeon(gen, s, type):
			return


func _place_dungeon(gen: TerrainGenerator, s: Sites, type: DungeonType) -> bool:
	var regions := gen.regions
	var r := s.region
	var angle := TAU * float(regions.hash_of(r.x, r.y, 141) % 1000) / 1000.0
	var away := float(regions.config.region_size) * (0.14 + float(regions.hash_of(r.x, r.y, 142) % 16) / 100.0)
	var aim := Vector2i(regions.center_of(r)) + Vector2i(Vector2.from_angle(angle) * away)
	var reach := (FARM_RADIUS + 4) if type.surface else (GRAVEYARD_RADIUS + 4 if type.style == "crypt" else MINE_YARD + 8)
	var tolerance := 5 if type.surface else 3
	for ring in range(0, 400, 24):
		var steps := maxi(1, ring / 12)
		for k in steps:
			var c := aim + Vector2i(Vector2.from_angle(TAU * k / steps) * ring)
			if s.has_capital() and Vector2(c - s.capital).length() < config.village_radius + config.flatten_blend + DUNGEON_SPACING:
				continue
			var crowded := false
			for shrine in s.shrines:
				crowded = crowded or Vector2(c - shrine.column).length() < DUNGEON_SPACING
			if crowded:
				continue
			var h := _flat_land(gen, r, c, reach, tolerance)
			if h == -1000:
				continue
			var site := DungeonSite.new()
			site.id = "%d_%d_d" % [r.x, r.y]
			site.type = type
			site.region = r
			site.yard = c
			site.height = h
			var best := -INF
			for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				var ahead := c + d * (MINE_FACE + HILL_DEPTH)
				var rise := gen.raw_height_at(ahead.x, ahead.y)
				if rise > best:
					best = rise
					site.dir = d
			var region_info := regions.region(r)
			site.level = clampi(regions.level_at(c.x, c.y), region_info.level_min, region_info.level_max)
			s.dungeons.append(site)
			if site.is_surface():
				_build_farm(s, site)
			elif site.is_graveyard():
				_build_graveyard(s, site)
			else:
				_build_mine(s, site)
			return true
	return false


## Sheds, a crane, rails with a cart, ore, crates, barrels and lamps in a mine's yard.
func _build_mine(s: Sites, site: DungeonSite) -> void:
	var side := Vector2i(-site.dir.y, site.dir.x)
	var at := func(forward: int, across: int) -> Vector2i:
		return site.yard + site.dir * forward + side * across
	for k: int in [-1, 1]:
		var house := House.new()
		var size := Vector2i(7, 7)
		house.rect = Rect2i(at.call(3, k * 10) - size / 2, size)
		house.floor_height = site.height
		house.door = -side * k
		house.kind = COTTAGE
		house.wall_height = 5
		house.wall = Color(0.62, 0.48, 0.32) if k < 0 else Color(0.56, 0.44, 0.3)
		house.roof = Color(0.38, 0.4, 0.44) if k < 0 else Color(0.42, 0.3, 0.22)
		house.shutters = Color(0.35, 0.25, 0.16)
		s.houses.append(house)
	var things := [["mine_entrance", MINE_FACE, 0], ["rails", MINE_FACE - 1, 0], ["cart", 2, 0], ["crane", -1, -5],
		["ore_pile", 7, 5], ["crate", 8, 7], ["crate", -4, 8], ["crate", -5, 7], ["barrel", 9, -8], ["barrel", -6, -5],
		["barrel", 8, -9], ["lamp", -9, 3], ["lamp", -9, -3]]
	for t: Array in things:
		var prop := Prop.new()
		prop.kind = t[0]
		prop.column = at.call(t[1], t[2])
		prop.height = site.height
		prop.dir = site.dir
		prop.rect = Rect2i(0, 0, MINE_FACE + 4, 0)  # rails: how long
		s.props.append(prop)


## A farm: eight fenced fields with crops around the barn, paths between them, a shed beside them (the barn itself is
## a node, FarmBarn, as it can be wrecked), haystacks, a cart, scarecrows, crates and barrels.
func _build_farm(s: Sites, site: DungeonSite) -> void:
	var side := Vector2i(-site.dir.y, site.dir.x)
	site.barn = site.rect(FARM_BARN)
	for local in FARM_FIELDS:
		var field := site.rect(local)
		site.fields.append(field)
		var fence := Prop.new()
		fence.kind = "field_fence"
		fence.rect = field.grow(1)
		fence.column = fence.rect.position
		fence.height = site.height
		fence.dir = site.turn(farm_gate(local))  # the gate opens to the path towards the barn
		s.props.append(fence)
		var crops := Prop.new()
		crops.kind = "crops"
		crops.rect = field
		crops.column = field.position
		crops.height = site.height
		crops.dir = site.dir
		s.props.append(crops)
	var shed := House.new()
	shed.rect = site.rect(FARM_SHED)
	shed.floor_height = site.height
	shed.door = -side
	shed.kind = COTTAGE
	shed.wall_height = 5
	shed.wall = Color(0.55, 0.4, 0.26)
	shed.roof = Color(0.4, 0.3, 0.22)
	shed.shutters = Color(0.35, 0.25, 0.16)
	s.houses.append(shed)
	var things := [["hay", -7, -38], ["hay", 0, -39], ["hay", 7, -38], ["farm_cart", 14, -39], ["hay", -9, 7],
		["scarecrow", -26, -24], ["scarecrow", 25, 24], ["scarecrow", -1, 25], ["scarecrow", 24, -2],
		["wheel", 8, 38], ["crate", -7, 37], ["crate", -7, 39], ["barrel", 6, 35], ["barrel", 8, 35],
		["barrel", -8, -10], ["crate", 9, 9]]
	for t: Array in things:
		var prop := Prop.new()
		prop.kind = t[0]
		prop.column = site.at(t[1], t[2])
		# village crates and barrels stand a block up (on cobbles); here on the ground
		prop.height = site.height - (1 if t[0] == "crate" or t[0] == "barrel" else 0)
		prop.dir = site.dir
		s.props.append(prop)


## A graveyard: a low stone wall with iron railings and a gate, rows of graves (mounds with headstones) on both sides
## of a path to the crypt (its door over the stairs down into the necropolis), dead trees and lanterns. Ghouls wait
## in some of the graves and archers stand behind headstones (guard_spots).
func _build_graveyard(s: Sites, site: DungeonSite) -> void:
	var wall := Prop.new()
	wall.kind = "graveyard_wall"
	wall.rect = site.rect(GRAVEYARD_WALL)
	wall.column = wall.rect.position
	wall.height = site.height
	wall.dir = -site.dir  # the gate
	s.props.append(wall)
	var crypt := Prop.new()
	crypt.kind = "crypt"
	crypt.column = site.at(CRYPT_FRONT, 0)
	crypt.height = site.height
	crypt.dir = site.dir
	s.props.append(crypt)
	for f in GRAVE_ROWS:
		for a in GRAVE_COLUMNS:
			var grave := Prop.new()
			grave.kind = "grave"
			grave.column = site.at(f, a)
			grave.height = site.height
			grave.dir = site.dir
			# the headstone's shape: 0 rounded, 1 a cross, 2 a tall pointed one, 3 a broken one
			grave.rect = Rect2i(TerrainGenerator.hash_of(grave.column.x, grave.column.y) % 4, 0, 0, 0)
			s.props.append(grave)
			site.graves.append(grave.column)
	for t: Array in [["dead_tree", -16, -15], ["dead_tree", 12, 14], ["dead_tree", -16, 15], ["grave_lamp", -19, -3],
			["grave_lamp", -19, 3], ["grave_lamp", CRYPT_FRONT - 1, -4], ["grave_lamp", CRYPT_FRONT - 1, 4]]:
		var prop := Prop.new()
		prop.kind = t[0]
		prop.column = site.at(t[1], t[2])
		prop.height = site.height
		prop.dir = site.dir
		s.props.append(prop)
	# guards: ghouls in graves along the path, archers behind headstones further in
	var h := TerrainGenerator.hash_of(site.yard.x, site.yard.y)
	var ghouls := 0
	var archers := 0
	for i in site.graves.size():
		var g := (i * 7 + h) % site.graves.size()
		var f: int = GRAVE_ROWS[g / GRAVE_COLUMNS.size()]
		var a: int = GRAVE_COLUMNS[g % GRAVE_COLUMNS.size()]
		if f >= 0 and archers < 2:
			site.guard_spots.append(site.at(f + 3, a))
			site.guard_kinds.append(1)
			archers += 1
		elif f < 0 and ghouls < 4 and absi(a) < 12:
			site.guard_spots.append(site.graves[g])
			site.guard_kinds.append(0)
			ghouls += 1
		if ghouls >= 4 and archers >= 2:
			break


## The dungeon entrances within a distance (columns) of a column.
func dungeons_near(gen: TerrainGenerator, column: Vector2i, distance: float) -> Array[DungeonSite]:
	var result: Array[DungeonSite] = []
	for s in sites_around(gen, column):
		for site in s.dungeons:
			if Vector2(site.yard - column).length() <= distance:
				result.append(site)
	return result


## A dungeon entrance by its id, or null.
func dungeon_by_id(gen: TerrainGenerator, id: String) -> DungeonSite:
	var parts := id.split("_")
	if parts.size() != 3:
		return null
	for site in sites(gen, Vector2i(parts[0].to_int(), parts[1].to_int())).dungeons:
		if site.id == id:
			return site
	return null


func _build_village(gen: TerrainGenerator, s: Sites) -> void:
	var regions := gen.regions
	var r := s.region
	var count := config.house_count.x + regions.hash_of(r.x, r.y, 60) % (config.house_count.y - config.house_count.x + 1)
	var roof := config.roof_colors[regions.hash_of(r.x, r.y, 61) % config.roof_colors.size()]
	var square := Vector2(s.capital) + Vector2(0.5, 0.5)
	# streets: 3 or 4 winding lanes out of the square
	var lanes := 3 + regions.hash_of(r.x, r.y, 62) % 2
	var turn := float(regions.hash_of(r.x, r.y, 63) % 1000) / 1000.0 * TAU
	for k in lanes:
		var jitter := (float(regions.hash_of(r.x, r.y, 64 + k) % 1000) / 1000.0 - 0.5) * 0.7
		var dir := Vector2.from_angle(turn + TAU * k / lanes + jitter)
		var a := square + dir * (config.square_radius - 2)
		var b := square + dir * (config.village_radius + 30)
		s.streets.append(RoadNet.winding(a, b, regions.hash_of(r.x, r.y, 66 + k), 26.0, 9.0))
	var taken: Array[Rect2i] = []
	var tries := 0
	# houses along the streets, facing them
	for k in s.streets.size():
		var street := s.streets[k]
		var along := float(config.square_radius + 6)
		var side := 1.0
		while along < config.village_radius - 8 and s.houses.size() < count:
			tries += 1
			var h := regions.hash_of(r.x, r.y, 100 + tries)
			var size := _house_size(h)
			var at := _point_along(street, along)
			var tangent := (_point_along(street, along + 2.0) - at).normalized()
			var normal := tangent.orthogonal() * side
			var reach := (absf(normal.x) * size.x + absf(normal.y) * size.y) * 0.5
			var center := at + normal * (STREET_HALF + 2.5 + reach + float(h % 3))
			var rect := Rect2i(Vector2i(center) - size / 2, size)
			if _fits(s, rect, taken):
				var door := Vector2i(roundi(-normal.x), 0) if absf(normal.x) > absf(normal.y) else Vector2i(0, roundi(-normal.y))
				_add_house(s, rect, door, h, roof)
				taken.append(rect)
				if (h >> 44) % 3 == 0:
					_add_garden(s, rect, door, taken)
			side = -side
			along += float(mini(size.x, size.y)) * 0.6 + 4.0
	# not enough room along the streets: fill in around the square
	while s.houses.size() < count and tries < count * 30:
		tries += 1
		var h := regions.hash_of(r.x, r.y, 100 + tries)
		var angle := TAU * float(h % 1000) / 1000.0
		var away := config.square_radius + 10 + float((h >> 10) % 1000) / 1000.0 * (config.village_radius - config.square_radius - 22)
		var size := _house_size(h)
		var center := s.capital + Vector2i(Vector2.from_angle(angle) * away)
		var rect := Rect2i(center - size / 2, size)
		if not _fits(s, rect, taken):
			continue
		taken.append(rect)
		var to_square := s.capital - center
		var door := Vector2i(signi(to_square.x), 0) if absi(to_square.x) > absi(to_square.y) else Vector2i(0, signi(to_square.y))
		_add_house(s, rect, door, h, roof)
	_add_props(gen, s, taken)


func _house_size(h: int) -> Vector2i:
	var size_range := config.house_size.y - config.house_size.x + 1
	return Vector2i(config.house_size.x + (h >> 20) % size_range, config.house_size.x + (h >> 25) % size_range)


## A house may stand here: inside the village, off the square and the streets, apart from other houses.
func _fits(s: Sites, rect: Rect2i, taken: Array[Rect2i]) -> bool:
	for other in taken:
		if other.grow(3).intersects(rect):
			return false
	var corners: Array[Vector2i] = [rect.position, rect.end, Vector2i(rect.position.x, rect.end.y), Vector2i(rect.end.x, rect.position.y)]
	for corner in corners:
		var d := Vector2(corner - s.capital).length()
		if d >= config.village_radius - 4 or d < config.square_radius + 3:
			return false
	var points: Array[Vector2] = [Vector2(rect.get_center())]
	for corner in corners:
		points.append(Vector2(corner))
	for p in points:
		if p.distance_to(_nearest_on(s.streets, p)) < STREET_HALF + 1.5:
			return false
	return true


func _add_house(s: Sites, rect: Rect2i, door: Vector2i, h: int, roof: Color) -> void:
	var house := House.new()
	house.rect = rect
	house.floor_height = s.capital_height
	house.door = door
	house.kind = HALL if maxi(rect.size.x, rect.size.y) >= config.house_size.y - 1 and (h >> 31) % 3 == 0 \
		else (TOWNHOUSE if (h >> 33) % 3 == 0 else COTTAGE)
	house.wall_height = config.wall_height.x + (h >> 30) % (config.wall_height.y - config.wall_height.x + 1)
	if house.kind == TOWNHOUSE:
		house.wall_height += 4
	elif house.kind == HALL:
		house.wall_height -= 1
	house.wall = config.wall_colors[(h >> 34) % config.wall_colors.size()]
	# most roofs of a village share a colour, some differ
	house.roof = roof if (h >> 37) % 4 else config.roof_colors[(h >> 39) % config.roof_colors.size()]
	house.chimney = (h >> 42) % 3 == 0 or house.kind == TOWNHOUSE
	house.shutters = config.shutter_colors[(h >> 45) % config.shutter_colors.size()]
	house.flowers = (h >> 40) % 2 == 0
	s.houses.append(house)


## A fenced garden beside a house (on the side away from the door), when there is room.
func _add_garden(s: Sites, rect: Rect2i, door: Vector2i, taken: Array[Rect2i]) -> void:
	var size := Vector2i(7, 7)
	var side := Vector2i(door.y, door.x)  # beside the house, along the street
	var at := rect.get_center() + Vector2i(side.x * (rect.size.x / 2 + 5), side.y * (rect.size.y / 2 + 5))
	var garden := Rect2i(at - size / 2, size)
	if not _fits(s, garden, taken):
		return
	taken.append(garden)
	s.gardens.append(garden)
	var fence := Prop.new()
	fence.kind = "fence"
	fence.rect = garden.grow(1)
	fence.column = fence.rect.position
	fence.height = s.capital_height
	s.props.append(fence)


## A well and a market stall by the square, lamps along the streets, barrels and crates by some doors.
func _add_props(gen: TerrainGenerator, s: Sites, taken: Array[Rect2i]) -> void:
	var r := s.region
	var regions := gen.regions
	var angle := float(regions.hash_of(r.x, r.y, 90) % 1000) / 1000.0 * TAU
	var well := Prop.new()
	well.kind = "well"
	well.column = s.capital + Vector2i(Vector2.from_angle(angle) * (config.square_radius * 0.55))
	well.height = s.capital_height
	s.props.append(well)
	var stall := Prop.new()
	stall.kind = "stall"
	stall.column = s.capital + Vector2i(Vector2.from_angle(angle + PI * 0.8) * (config.square_radius * 0.6))
	stall.height = s.capital_height
	stall.color = config.roof_colors[regions.hash_of(r.x, r.y, 91) % config.roof_colors.size()]
	s.props.append(stall)
	# the enchanter's table, on the other side of the square
	s.enchanter = s.capital + Vector2i(Vector2.from_angle(angle - PI * 0.6) * (config.square_radius * 0.75))
	for k in s.streets.size():
		var street := s.streets[k]
		var along := float(config.square_radius + 4)
		var side := 1.0
		while along < config.village_radius - 6:
			var at := _point_along(street, along)
			var tangent := (_point_along(street, along + 2.0) - at).normalized()
			var spot := Vector2i(at + tangent.orthogonal() * side * (STREET_HALF + 1.0))
			var clear := true
			for rect in taken:
				clear = clear and not rect.grow(1).has_point(spot)
			if clear:
				var lamp := Prop.new()
				lamp.kind = "lamp"
				lamp.column = spot
				lamp.height = s.capital_height
				s.props.append(lamp)
			side = -side
			along += 17.0
	for i in s.houses.size():
		var house := s.houses[i]
		var h := regions.hash_of(r.x, r.y, 200 + i)
		if h % 2 != 0:
			continue
		var door := house.door_column()
		var beside := Vector2i(house.door.y, house.door.x) * (3 + h % 2)
		var thing := Prop.new()
		thing.kind = "barrel" if (h >> 3) % 2 == 0 else "crate"
		thing.column = door - house.door + beside
		thing.height = s.capital_height
		s.props.append(thing)


## The point a distance along a line (columns), clamped to its ends.
static func _point_along(line: PackedVector2Array, distance: float) -> Vector2:
	var left := distance
	for i in line.size() - 1:
		var piece := line[i].distance_to(line[i + 1])
		if left <= piece:
			return line[i].lerp(line[i + 1], left / maxf(piece, 0.001))
		left -= piece
	return line[line.size() - 1]
