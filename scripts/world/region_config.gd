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

@export_group("Places")
## The capital village: radius of the flattened ground and of the stone square in its middle (columns).
@export var village_radius := 70
@export var square_radius := 16
## Width of the strip around flattened places where the ground eases back into the land (columns).
@export var flatten_blend := 40
## Number of houses (a range) and their size in columns.
@export var house_count := Vector2i(8, 13)
@export var house_size := Vector2i(8, 13)
## Wall height of houses in blocks.
@export var wall_height := Vector2i(6, 8)
@export var wall_colors: PackedColorArray = [Color(0.93, 0.88, 0.76), Color(0.86, 0.74, 0.56), Color(0.78, 0.62, 0.45)]
@export var roof_colors: PackedColorArray = [Color(0.75, 0.3, 0.22), Color(0.3, 0.42, 0.68), Color(0.45, 0.33, 0.25),
	Color(0.32, 0.55, 0.35)]
@export var foundation_color := Color(0.55, 0.55, 0.58)
@export var square_color := Color(0.7, 0.68, 0.62)
@export var path_color := Color(0.66, 0.52, 0.36)
@export var street_color := Color(0.62, 0.58, 0.52)
@export var road_color := Color(0.7, 0.56, 0.38)
@export var garden_color := Color(0.45, 0.3, 0.18)
@export var crop_color := Color(0.45, 0.75, 0.25)
@export var shutter_colors: PackedColorArray = [Color(0.25, 0.45, 0.7), Color(0.3, 0.55, 0.35), Color(0.7, 0.3, 0.25),
	Color(0.85, 0.65, 0.25)]
## Fast travel shrines outside the capital, per region; their pads (radius in columns) and spacing (columns).
@export var shrines_per_region := 5
@export var shrine_pad := 5
@export var shrine_spacing := 300
