class_name TerrainConfig
extends Resource
## Terrain generation parameters (data, not code): data/terrain/default.tres.
## Units: "blocks" for heights, "columns" for horizontal distances (one column = one block wide).

@export_group("Scale")
## Size of one block in metres (the character is about 3-4 blocks tall).
@export var block_size := 0.5
## Height of the sea surface in blocks; columns at or below it are under water.
@export var sea_level := 0

@export_group("Continents")
## Frequency of the land/sea noise (per column): lower = bigger continents and seas.
@export var continent_frequency := 0.0007
## How much land is guaranteed around the start (0 = none, 1 = strong).
@export var start_land_bonus := 0.6
## Radius of the guaranteed land around the start, in columns.
@export var start_land_radius := 500.0
## Continent value above which the coast ends and inland begins.
@export var coast_width := 0.3
## Depth of the open sea below sea level, in blocks.
@export var ocean_depth := 24

@export_group("Land")
## Height of flat inland areas above the sea, in blocks.
@export var plains_height := 6.0
@export var hill_frequency := 0.012
@export var hill_height := 10.0
@export var mountain_frequency := 0.004
@export var mountain_mask_frequency := 0.0015
@export var mountain_height := 70.0
## Terrace step in blocks and how strongly heights snap to terraces (0 = smooth slopes, 1 = sharp steps).
@export var terrace_step := 4
@export_range(0.0, 1.0) var terrace_strength := 0.55

@export_group("Colours")
@export var grass_color := Color(0.42, 0.76, 0.3)
@export var grass_alt_color := Color(0.55, 0.8, 0.3)
@export var dirt_color := Color(0.58, 0.39, 0.24)
@export var sand_color := Color(0.93, 0.85, 0.6)
@export var seabed_color := Color(0.72, 0.66, 0.48)
@export var rock_color := Color(0.55, 0.55, 0.6)
@export var snow_color := Color(0.95, 0.97, 1.0)
## Heights (blocks above sea) where bare rock and snow start.
@export var rock_height := 45
@export var snow_height := 70
## Height difference to a neighbour (blocks) that makes a top face rocky (cliffs).
@export var cliff_steepness := 4
## Random brightness change per column (the voxel "texture").
@export var color_jitter := 0.03
## Size of the patches of the two grass colours (frequency per column).
@export var patch_frequency := 0.03
