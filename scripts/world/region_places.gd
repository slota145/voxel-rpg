class_name RegionPlaces
extends RefCounted
## Places of each region (GDD 5.3), a pure function of the seed like the terrain: the capital village
## (a stone square with a shrine, houses around it, paths) and fast travel shrines.
## Places are found on the raw land (TerrainGenerator.raw_height_at); the generator then flattens the ground
## under them. Worked out once per region and kept (with a lock: worker threads build terrain at the same time).
## Positions in columns, heights in blocks.

## A house of a village: a box of walls on a stone foundation with a stepped roof along its longer side.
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

	## Column in front of the door (where the path starts).
	func door_column() -> Vector2i:
		var c := rect.get_center()
		var half := rect.size / 2
		return c + Vector2i(door.x * (half.x + 1), door.y * (half.y + 1))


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

	func has_capital() -> bool:
		return capital != Vector2i.MAX


var config: RegionConfig
var _sites: Dictionary = {}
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
	return raw


## What covers the ground of a column: "square", "path", "pad" or "" (plain land). Used for top colours.
func ground_at(gen: TerrainGenerator, region: Vector2i, x: int, z: int) -> String:
	var s := sites(gen, region)
	var p := Vector2(x, z)
	if s.has_capital():
		var d := p.distance_to(Vector2(s.capital))
		if d < config.square_radius:
			return "square"
		if d < config.village_radius:
			var square := Vector2(s.capital)
			for house in s.houses:
				if _segment_distance(p, square, Vector2(house.door_column())) < 1.6:
					return "path"
	for shrine in s.shrines:
		if not shrine.capital and p.distance_to(Vector2(shrine.column)) < config.shrine_pad:
			return "pad"
	return ""


## True when a tree must not grow at a column (in a village or on a shrine's pad).
func keeps_clear(gen: TerrainGenerator, region: Vector2i, column: Vector2i) -> bool:
	var s := sites(gen, region)
	var p := Vector2(column)
	if s.has_capital() and p.distance_to(Vector2(s.capital)) < config.village_radius + 10:
		return true
	for shrine in s.shrines:
		if p.distance_to(Vector2(shrine.column)) < config.shrine_pad + 6:
			return true
	return false


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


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


func _build_village(gen: TerrainGenerator, s: Sites) -> void:
	var regions := gen.regions
	var r := s.region
	var count := config.house_count.x + regions.hash_of(r.x, r.y, 60) % (config.house_count.y - config.house_count.x + 1)
	var roof := config.roof_colors[regions.hash_of(r.x, r.y, 61) % config.roof_colors.size()]
	var taken: Array[Rect2i] = []
	var tries := 0
	while s.houses.size() < count and tries < count * 12:
		tries += 1
		var h := regions.hash_of(r.x, r.y, 100 + tries)
		var angle := TAU * float(h % 1000) / 1000.0
		var away := config.square_radius + 10 + float((h >> 10) % 1000) / 1000.0 * (config.village_radius - config.square_radius - 22)
		var size_range := config.house_size.y - config.house_size.x + 1
		var size := Vector2i(config.house_size.x + (h >> 20) % size_range, config.house_size.x + (h >> 25) % size_range)
		var center := s.capital + Vector2i(Vector2.from_angle(angle) * away)
		var rect := Rect2i(center - size / 2, size)
		var fits := true
		for other in taken:
			fits = fits and not other.grow(3).intersects(rect)
		for corner: Vector2i in [rect.position, rect.end, Vector2i(rect.position.x, rect.end.y), Vector2i(rect.end.x, rect.position.y)]:
			fits = fits and Vector2(corner - s.capital).length() < config.village_radius - 4
		if not fits:
			continue
		taken.append(rect)
		var house := House.new()
		house.rect = rect
		house.floor_height = s.capital_height
		house.wall_height = config.wall_height.x + (h >> 30) % (config.wall_height.y - config.wall_height.x + 1)
		var to_square := s.capital - center
		if absi(to_square.x) > absi(to_square.y):
			house.door = Vector2i(signi(to_square.x), 0)
		else:
			house.door = Vector2i(0, signi(to_square.y))
		house.wall = config.wall_colors[(h >> 34) % config.wall_colors.size()]
		# most roofs of a village share a colour, some differ
		house.roof = roof if (h >> 37) % 4 else config.roof_colors[(h >> 39) % config.roof_colors.size()]
		house.chimney = (h >> 42) % 3 == 0
		s.houses.append(house)
