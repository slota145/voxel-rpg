class_name GatherType
extends Resource
## One kind of gathering spot (GDD 9): a rock with ore, a young tree to cut, a plant to pick.
## Holding the gather button next to it for gather_time seconds gives its material; then it grows back.
## Data files: data/gathering/*.tres; biomes list which kinds grow in them (Biome.gather).

@export var id := ""
## Translation key of its name.
@export var name_key := ""
## Look and the player's move: ore (a pickaxe), wood (a hatchet), herb (picking by hand).
@export var kind := "ore"
## Material it gives: a family (LootConfig.families) and its tier (1 = levels 1-10).
@export var family := "ore"
@export_range(1, 6) var tier := 1
## How many it gives (min, max).
@export var amount := Vector2i(2, 3)
## Seconds of holding the button.
@export var gather_time := 2.0
## Seconds (real time) until it grows back after gathering.
@export var respawn := 600.0
## Chance weight among the kinds of its biome.
@export var weight := 1.0
