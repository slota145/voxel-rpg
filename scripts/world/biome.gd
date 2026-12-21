class_name Biome
extends Resource
## One biome (GDD 5.2): how its land looks and grows. Data files: data/biomes/*.tres.
## Regions near each other blend these numbers across their border, so the land changes smoothly.

## Short id used in code and tests (meadow, forest, mountains...).
@export var id := ""
## Translation key of the region name pattern, e.g. REGION_NAME_FOREST = "Las %s" / "%s Forest".
@export var name_key := ""

@export_group("Land")
## Multiplies the hills of the terrain (0 = flat, 1 = normal).
@export var hill_scale := 1.0
## How mountainous the biome is (0 = mountains are rare, 1 = mountains almost everywhere).
@export_range(0.0, 1.0) var mountain_amount := 0.0

@export_group("Colours")
@export var grass_color := Color(0.42, 0.76, 0.3)
@export var grass_alt_color := Color(0.55, 0.8, 0.3)

@export_group("Trees")
## Chance (0..1) that a tree grows in one tree spot (TreePlanter.SPOT columns wide) on grass.
@export_range(0.0, 1.0) var tree_density := 0.0
@export var canopy_color := Color(0.25, 0.55, 0.22)
@export var canopy_alt_color := Color(0.32, 0.62, 0.25)
@export var trunk_color := Color(0.45, 0.3, 0.18)
## Tree size range: trunk height and canopy radius in blocks.
@export var trunk_height := Vector2i(5, 8)
@export var canopy_radius := Vector2i(3, 4)
## Chance (0..1) that a tree is a giant: a thick trunk and a crown of several block balls.
@export_range(0.0, 1.0) var giant_chance := 0.0
@export var giant_trunk_height := Vector2i(24, 30)
@export var giant_canopy_radius := Vector2i(9, 11)

@export_group("Plants")
## Chance (0..1) that a grass column near the player has a grass tuft or a flower on it.
@export_range(0.0, 1.0) var flora_density := 0.0
## Part (0..1) of those plants that are flowers.
@export_range(0.0, 1.0) var flower_chance := 0.0
@export var flower_colors: Array[Color] = []
## Butterflies and glowing motes flying around the player here (Critters).
@export_range(0, 20) var butterflies := 0
@export_range(0, 20) var motes := 0

@export_group("Enemies")
## Enemy kinds living here (EnemyCamps picks one per camp; a kind listed twice comes twice as often).
@export var enemies: Array[EnemyType] = []
## Animals living here (critters that run away, like hares): their own scattered groups.
@export var animals: Array[EnemyType] = []

@export_group("Gathering")
## Kinds of gathering spots growing here (GatherSpots picks by tier and weight).
@export var gather: Array[GatherType] = []
## Chance that a gathering cell (GatherSpots.CELL columns) holds a spot.
@export_range(0.0, 1.0) var gather_chance := 0.0

@export_group("Dungeons")
## Dungeons whose entrances stand in this biome (one per region at most), see RegionPlaces.DungeonSite.
@export var dungeons: Array[DungeonType] = []
