class_name TerrainGenerator
extends RefCounted
## The world's terrain as a pure function of the seed: height and colour of every block column,
## shaped by the biomes of the world's regions (WorldRegions), flattened under villages and shrines
## (RegionPlaces) and dotted with trees (TreePlanter).
## The terrain is never changed by the player (GDD 4), so nothing about it is saved.
## Read-only after creation, so worker threads may call it at the same time.
## Coordinates: column (x, z) in blocks; heights in blocks (1 block = config.block_size metres).

var config: TerrainConfig
var world_seed: int
var regions: WorldRegions
var places: RegionPlaces

var _continents := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _mountains := FastNoiseLite.new()
var _mountain_mask := FastNoiseLite.new()
var _patches := FastNoiseLite.new()


func _init(seed_value: int, terrain_config: TerrainConfig = null, region_config: RegionConfig = null) -> void:
	world_seed = seed_value
	config = terrain_config if terrain_config else load("res://data/terrain/default.tres")
	regions = WorldRegions.new(seed_value, region_config)
	places = RegionPlaces.new(regions.config)
	var base := (seed_value ^ (seed_value >> 32)) & 0x7fffffff
	_setup(_continents, base, config.continent_frequency, 5, FastNoiseLite.FRACTAL_FBM)
	_setup(_hills, base + 1, config.hill_frequency, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_mountains, base + 2, config.mountain_frequency, 4, FastNoiseLite.FRACTAL_RIDGED)
	_setup(_mountain_mask, base + 3, config.mountain_mask_frequency, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_patches, base + 4, config.patch_frequency, 2, FastNoiseLite.FRACTAL_FBM)


static func _setup(noise: FastNoiseLite, seed_value: int, frequency: float, octaves: int, fractal: int) -> void:
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = octaves


## Height of the column's top in blocks (the top face is at height * block_size metres).
func height_at(x: int, z: int) -> int:
	var c := continent_at(x, z)
	if c < 0.0:
		return _sea_floor(c)
	var mix := regions.mix_at(x, z)
	# villages and shrines stand on exactly their own level; around them the land eases back
	return roundi(places.flatten(self, mix.region, x, z, _terrace(_land_height(x, z, c, mix))))


## Height before villages and shrines flatten the ground (used to find their places), not terraced.
func raw_height_at(x: int, z: int) -> float:
	var c := continent_at(x, z)
	if c < 0.0:
		return _sea_floor(c)
	return _land_height(x, z, c, regions.mix_at(x, z))


func _sea_floor(c: float) -> int:
	return config.sea_level - 1 - int(minf(1.0, -c / 0.25) * config.ocean_depth)


func _land_height(x: int, z: int, c: float, mix: WorldRegions.Mix) -> float:
	var sea := config.sea_level
	var inland := smoothstep(0.0, config.coast_width, c)
	var h := sea + 1.0 + inland * config.plains_height
	h += (_hills.get_noise_2d(x, z) * 0.5 + 0.5) * config.hill_height * mix.hill_scale * inland
	# mountain biomes lower the bar for the mountain noise, so mountains cover most of them
	var bar := 0.45 - 0.9 * mix.mountain_amount
	var mask := smoothstep(bar, bar + 0.4, _mountain_mask.get_noise_2d(x, z)) * inland
	if mask > 0.0:
		var ridge := _mountains.get_noise_2d(x, z) * 0.5 + 0.5
		h += ridge * ridge * config.mountain_height * mask
	return h


func _terrace(h: float) -> int:
	var step := float(config.terrace_step)
	var terraced := floorf(h / step) * step + step * smoothstep(0.75, 1.0, fposmod(h, step) / step)
	return roundi(lerpf(h, terraced, config.terrace_strength))


## Land/sea value: below 0 is sea, above 0 land; the start area is pushed towards land.
func continent_at(x: int, z: int) -> float:
	var c := _continents.get_noise_2d(x, z) * 1.6 + 0.05
	var d := Vector2(x, z).length() / config.start_land_radius
	return c + config.start_land_bonus * (1.0 - smoothstep(0.5, 1.0, d))


## Colour of a column's top face. max_drop: the biggest height difference to a lower neighbour.
## mix: the biome values at the column, when the caller already has them.
func top_color(x: int, z: int, height: int, max_drop: int, mix: WorldRegions.Mix = null) -> Color:
	var above := height - config.sea_level
	var color: Color
	if above <= 0:
		color = config.seabed_color
	elif above <= 1:
		color = config.sand_color
	elif above >= config.snow_height:
		color = config.snow_color
	elif above >= config.rock_height or max_drop >= config.cliff_steepness:
		color = config.rock_color
	else:
		if mix == null:
			mix = regions.mix_at(x, z)
		var rc := regions.config
		match places.ground_at(self, mix.region, x, z):
			"square", "pad":
				# cobbles: stones of 2x2 columns in two shades
				var stone := rc.square_color.darkened(0.07) if ((x >> 1) + (z >> 1)) % 2 == 0 else rc.square_color
				return _jitter(stone, x, z)
			"street", "street_mid":
				var cobble := rc.street_color.darkened(0.08) if (x + z * 3) % 4 == 0 else rc.street_color
				return _jitter(cobble, x, z)
			"road":
				return _jitter(rc.road_color.darkened(0.06), x, z)
			"road_mid":
				return _jitter(rc.road_color.lightened(0.05), x, z)
			"path", "path_mid":
				return _jitter(rc.path_color, x, z)
			"garden":
				return _jitter(rc.crop_color if x % 2 == 0 else rc.garden_color, x, z)
			"yard":
				# trodden earth with gravel
				var gravel := smoothstep(-0.1, 0.4, _patches.get_noise_2d(x * 3, z * 3))
				return _jitter(rc.path_color.darkened(0.12).lerp(config.rock_color, gravel * 0.6), x, z)
			"rock":
				return _jitter(config.rock_color, x, z)
		var patch := smoothstep(-0.2, 0.3, _patches.get_noise_2d(x, z))
		color = mix.grass_color.lerp(mix.grass_alt_color, patch)
	return _jitter(color, x, z)


## True when the top is grass (trees grow there, walls under it are dirt).
static func is_grass(color: Color) -> bool:
	return color.g > color.r and color.g > color.b


## Colour of a column's side below its top block: dirt under grass, otherwise the same material.
func side_color(x: int, z: int, top: Color) -> Color:
	var base := top
	if is_grass(top):
		base = config.dirt_color
	return _jitter(base, x, z * 7 + 3).darkened(0.08)


func _jitter(color: Color, x: int, z: int) -> Color:
	var j := (float(hash_of(x, z) % 1000) / 1000.0 - 0.5) * 2.0 * config.color_jitter
	return Color(color.r + j, color.g + j, color.b + j)


## A random-looking number from two integers (same input, same number).
static func hash_of(x: int, z: int) -> int:
	var h := (x * 73856093) ^ (z * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


## Start position: the land column nearest to the world centre with flat ground around it.
func find_spawn() -> Vector2i:
	for radius in range(0, 2000, 4):
		for i in maxi(1, radius * 2):
			var angle := TAU * i / maxi(1, radius * 2)
			var p := Vector2i(roundi(cos(angle) * radius), roundi(sin(angle) * radius))
			if _good_spawn(p):
				return p
	return Vector2i.ZERO


func _good_spawn(p: Vector2i) -> bool:
	var h := height_at(p.x, p.y)
	if h <= config.sea_level + 1:
		return false
	if not TreePlanter.trees_in(self, Rect2i(p - Vector2i(8, 8), Vector2i(17, 17))).is_empty():
		return false  # never start inside a tree
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if absi(height_at(p.x + d.x, p.y + d.y) - h) > 1:
			return false
	return true


## A high, dry, not snowy column in the nearest region of a biome (on land), or Vector2i.MAX
## (developer teleports, screenshots).
func find_biome(biome: String) -> Vector2i:
	var best_id := Vector2i.MAX
	for z in range(-4, 5):
		for x in range(-4, 5):
			var id := Vector2i(x, z)
			var c := regions.center_of(id)
			if regions.biome_of(id).id == biome and continent_at(int(c.x), int(c.y)) > 0.3:
				if best_id == Vector2i.MAX or c.length() < regions.center_of(best_id).length():
					best_id = id
	if best_id == Vector2i.MAX:
		return best_id
	var center := Vector2i(regions.center_of(best_id))
	var best := center
	var best_h := -1000
	for z in range(-600, 601, 40):
		for x in range(-600, 601, 40):
			var p := center + Vector2i(x, z)
			var h := height_at(p.x, p.y)
			if h > best_h and h < config.sea_level + config.snow_height - 8:
				best_h = h
				best = p
	return best
