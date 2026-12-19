class_name WorldRegions
extends RefCounted
## The world split into regions (GDD 5.2), a pure function of the seed: nothing about regions is saved.
## Regions are cells around centres scattered on a grid of config.region_size columns (with wiggly borders).
## Each region has a biome chosen by its climate, a level range growing with the distance from the start
## and a made-up name. Read-only after creation (except a locked cache), so worker threads may use it.

## One region's facts.
class Region:
	extends RefCounted
	## Grid cell of the region's centre: its unique id within the world.
	var id: Vector2i
	## Centre in columns.
	var center: Vector2
	var biome: Biome
	## Ring of levels: 0 around the start, then further out.
	var ring := 0
	var level_min := 1
	var level_max := 10
	## Made-up name (same in every language); shown as tr(biome.name_key) % name.
	var name := ""

	func display_name() -> String:
		return TranslationServer.translate(biome.name_key) % name


## Biome values blended across a region border, at one column.
class Mix:
	extends RefCounted
	## The region the column belongs to.
	var region: Vector2i
	## Its biome (the one the column belongs to, not blended).
	var biome: Biome
	var hill_scale := 1.0
	var mountain_amount := 0.0
	var tree_density := 0.0
	var grass_color := Color.WHITE
	var grass_alt_color := Color.WHITE


const TABLE_RADIUS := 32
const TABLE_SIZE := TABLE_RADIUS * 2

var config: RegionConfig
var world_seed: int

var _warp_x := FastNoiseLite.new()
var _warp_z := FastNoiseLite.new()
var _rugged := FastNoiseLite.new()
var _moisture := FastNoiseLite.new()
var _start_region: Vector2i
## Centres and biome numbers of the regions within TABLE_RADIUS grid cells of the start, worked out once
## (finding the region of a column is the hottest path of terrain generation). Farther ones are computed each time.
var _centers := PackedVector2Array()
var _biomes := PackedByteArray()
var _cache: Dictionary = {}
var _mutex := Mutex.new()


func _init(seed_value: int, region_config: RegionConfig = null) -> void:
	world_seed = seed_value
	config = region_config if region_config else load("res://data/regions/default.tres")
	var base := ((seed_value ^ (seed_value >> 32)) & 0x7fffffff) + 101
	for pair: Array in [[_warp_x, base, config.warp_frequency], [_warp_z, base + 1, config.warp_frequency],
			[_rugged, base + 2, config.climate_frequency], [_moisture, base + 3, config.climate_frequency]]:
		var noise: FastNoiseLite = pair[0]
		noise.seed = pair[1]
		noise.frequency = pair[2]
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 2
	_start_region = Vector2i(1 << 30, 0)
	_centers.resize(TABLE_SIZE * TABLE_SIZE)
	_biomes.resize(TABLE_SIZE * TABLE_SIZE)
	for j in TABLE_SIZE:
		for i in TABLE_SIZE:
			_centers[j * TABLE_SIZE + i] = _compute_center(Vector2i(i - TABLE_RADIUS, j - TABLE_RADIUS))
	_start_region = region_at(0, 0)
	for j in TABLE_SIZE:
		for i in TABLE_SIZE:
			_biomes[j * TABLE_SIZE + i] = _compute_biome(Vector2i(i - TABLE_RADIUS, j - TABLE_RADIUS))


## Id of the region a column belongs to.
func region_at(x: int, z: int) -> Vector2i:
	var p := _warped(x, z)
	var g := Vector2i(floori(p.x / config.region_size), floori(p.y / config.region_size))
	var best := g
	var best_d := INF
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var id := g + Vector2i(dx, dz)
			var d := p.distance_squared_to(center_of(id))
			if d < best_d:
				best_d = d
				best = id
	return best


## Biome values at a column, blended with nearby regions close to their borders:
## a neighbour weighs 1 right at the border (half and half) and fades to 0 at config.blend_width from it.
func mix_at(x: int, z: int) -> Mix:
	var p := _warped(x, z)
	var g := Vector2i(floori(p.x / config.region_size), floori(p.y / config.region_size))
	var ids: Array[Vector2i] = []
	var centers := PackedVector2Array()
	var dists := PackedFloat32Array()
	var first := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var id := g + Vector2i(dx, dz)
			var c := center_of(id)
			ids.append(id)
			centers.append(c)
			dists.append(p.distance_squared_to(c))
			if dists[dists.size() - 1] < dists[first]:
				first = dists.size() - 1
	var b1 := biome_of(ids[first])
	var mix := Mix.new()
	mix.region = ids[first]
	mix.biome = b1
	var total := 1.0
	var hills := b1.hill_scale
	var mountains := b1.mountain_amount
	var trees := b1.tree_density
	var grass := b1.grass_color
	var grass_alt := b1.grass_alt_color
	for k in ids.size():
		if k == first:
			continue
		# distance from the border with this neighbour (the line halfway between both centres)
		var gap := maxf(centers[first].distance_to(centers[k]), 1.0)
		var to_border := (dists[k] - dists[first]) / (2.0 * gap)
		if to_border >= config.blend_width:
			continue
		var w := 1.0 - smoothstep(0.0, config.blend_width, to_border)
		var b := biome_of(ids[k])
		total += w
		hills += b.hill_scale * w
		mountains += b.mountain_amount * w
		trees += b.tree_density * w
		grass += b.grass_color * w
		grass_alt += b.grass_alt_color * w
	mix.hill_scale = hills / total
	mix.mountain_amount = mountains / total
	mix.tree_density = trees / total
	mix.grass_color = grass / total
	mix.grass_alt_color = grass_alt / total
	return mix


## Centre of a region in columns.
func center_of(id: Vector2i) -> Vector2:
	var i := id.x + TABLE_RADIUS
	var j := id.y + TABLE_RADIUS
	if i >= 0 and j >= 0 and i < TABLE_SIZE and j < TABLE_SIZE and not _centers.is_empty():
		return _centers[j * TABLE_SIZE + i]
	return _compute_center(id)


func _compute_center(id: Vector2i) -> Vector2:
	var size := float(config.region_size)
	var jx := (_hash01(id.x, id.y, 1) - 0.5) * 2.0 * config.jitter
	var jz := (_hash01(id.x, id.y, 2) - 0.5) * 2.0 * config.jitter
	return Vector2((id.x + 0.5 + jx) * size, (id.y + 0.5 + jz) * size)


## Biome of a region, from its climate (the region around the start is always a meadow).
func biome_of(id: Vector2i) -> Biome:
	var i := id.x + TABLE_RADIUS
	var j := id.y + TABLE_RADIUS
	if i >= 0 and j >= 0 and i < TABLE_SIZE and j < TABLE_SIZE and _biomes.size() == TABLE_SIZE * TABLE_SIZE:
		return config.biomes[_biomes[j * TABLE_SIZE + i]]
	return config.biomes[_compute_biome(id)]


func _compute_biome(id: Vector2i) -> int:
	if id == _start_region:
		return 0
	var c := center_of(id)
	var rugged := _rugged.get_noise_2d(c.x, c.y) * 0.5 + 0.5
	if rugged > config.mountains_above:
		return 2
	var moisture := _moisture.get_noise_2d(c.x, c.y) * 0.5 + 0.5
	return 1 if moisture > config.forest_above else 0


## Everything about a region (cached).
func region(id: Vector2i) -> Region:
	_mutex.lock()
	var cached: Region = _cache.get(id)
	_mutex.unlock()
	if cached:
		return cached
	var r := Region.new()
	r.id = id
	r.center = center_of(id)
	r.biome = biome_of(id)
	r.ring = 0 if id == _start_region else floori(r.center.length() / config.ring_width)
	var levels := levels_for_ring(r.ring)
	r.level_min = levels.x
	r.level_max = levels.y
	r.name = _name(id)
	_mutex.lock()
	_cache[id] = r
	_mutex.unlock()
	return r


func start_region() -> Vector2i:
	return _start_region


func levels_for_ring(ring: int) -> Vector2i:
	var bands := config.level_bands
	if ring < bands.size():
		return bands[ring]
	var low := bands[bands.size() - 1].y + (ring - bands.size()) * config.endgame_step
	return Vector2i(low, low + config.endgame_width)


## Level of the land at a column: from the bottom of its region's range near the start side of the ring
## to the top at its far side, so the danger grows smoothly while walking away from the start.
func level_at(x: int, z: int) -> int:
	var r := region(region_at(x, z))
	var t := clampf((Vector2(x, z).length() - r.ring * config.ring_width) / config.ring_width, 0.0, 1.0)
	return clampi(r.level_min + roundi(t * (r.level_max - r.level_min)), r.level_min, r.level_max)


func _warped(x: int, z: int) -> Vector2:
	return Vector2(x + _warp_x.get_noise_2d(x, z) * config.warp_amount, z + _warp_z.get_noise_2d(x, z) * config.warp_amount)


func _name(id: Vector2i) -> String:
	return make_name(_hash(id.x, id.y, 11))


## A made-up name glued from the config's syllables, chosen by a number.
func make_name(number: int) -> String:
	var starts := config.name_starts
	var middles := config.name_middles
	var ends := config.name_ends
	var text: String = starts[number % starts.size()]
	text += middles[_hash(number, 1, 12) % middles.size()]
	text += ends[_hash(number, 2, 13) % ends.size()]
	return text.capitalize()


## A random-looking number for a region (or any two numbers) and a salt; same input, same number.
func hash_of(x: int, z: int, salt: int) -> int:
	return _hash(x, z, salt)


func _hash(x: int, z: int, salt: int) -> int:
	# splitmix-style mixing: neighbouring regions and salts give unrelated numbers
	var h := world_seed + x * 0x632BE59BD9B4E019 + z * 0x7F4A7C15 + salt * 0x165667B1
	h = (h ^ (h >> 30)) * -4658895280553007687
	h = (h ^ (h >> 27)) * -7723592293110705685
	return (h ^ (h >> 31)) & 0x7fffffffffff


func _hash01(x: int, z: int, salt: int) -> float:
	return float(_hash(x, z, salt) % 100000) / 100000.0
