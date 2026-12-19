class_name RegionConfig
extends Resource
## How the world is split into regions (GDD 5.2). Data file: data/regions/default.tres.
## Units: columns (one column = one block = 0.5 m).

@export_group("Shape")
## Average region width in columns (2400 columns = 1.2 km).
@export var region_size := 2400
## How far region centres may move from a regular grid (0 = grid, 0.5 = fully random).
@export_range(0.0, 0.5) var jitter := 0.35
## Borders wiggle: noise frequency (per column) and how far a border can move, in columns.
@export var warp_frequency := 0.0012
@export var warp_amount := 350.0
## Width of the strip (columns) where two regions' land blends into each other.
@export var blend_width := 160.0

@export_group("Levels")
## Level ranges by distance from the start: ring 0 (regions around the start) gets the first range, and so on.
@export var level_bands: Array[Vector2i] = [Vector2i(1, 10), Vector2i(10, 20), Vector2i(20, 30), Vector2i(30, 40),
	Vector2i(40, 50), Vector2i(50, 55), Vector2i(55, 60)]
## End-game regions beyond the last band: each further ring starts this many levels higher and is this wide.
@export var endgame_step := 3
@export var endgame_width := 5
## Distance (columns) between rings of levels, measured to the region's centre.
@export var ring_width := 3600.0

@export_group("Climate")
## Biomes to choose from. Order matters for the rules below: [meadow, forest, mountains].
@export var biomes: Array[Biome] = []
## Regions this rugged (0..1) are mountains; noise frequency of ruggedness and moisture (per column).
@export var mountains_above := 0.62
@export var climate_frequency := 0.00025
## Regions this moist (0..1) are forests, drier ones meadows.
@export var forest_above := 0.5

@export_group("Names")
## Region names are glued from syllables: one start, maybe a middle, one end (e.g. "Val" + "d" + "ren").
@export var name_starts: PackedStringArray = []
@export var name_middles: PackedStringArray = []
@export var name_ends: PackedStringArray = []
