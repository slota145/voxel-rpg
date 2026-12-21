class_name DungeonType
extends Resource
## One kind of dungeon (GDD 5.3): who lives in it, its boss, how many rooms it has, what its chests give and
## how it looks. Data files: data/dungeons/*.tres; biomes list the dungeons found in them (Biome.dungeons).
## The entrance stands in the world (RegionPlaces.DungeonSite); the inside is a separate map put together
## from the seed (DungeonLayout).

@export var id := ""
## Translation key of its name.
@export var name_key := ""
## On the surface, built into the world (the farm: fields, then the boss); otherwise under ground, a separate map
## behind an entrance (the mine; the necropolis under a graveyard).
@export var surface := false

@export_group("Enemies")
## Who lives in the rooms (taken in turns, the first one most often).
@export var enemies: Array[EnemyType] = []
## Who stands guard in front of the entrance.
@export var guards: Array[EnemyType] = []
@export var guard_count := 3
## Enemies in a room (min, max).
@export var room_enemies := Vector2i(3, 5)
@export var boss: EnemyType
## A chest that bites (GDD 5.3): looks almost like the others.
@export var mimic: EnemyType
## Small fry the boss lets out (the farm's larvae).
@export var minions: Array[EnemyType] = []

@export_group("Rooms")
## Rooms between the entrance hall and the boss's room (min, max).
@export var rooms := Vector2i(3, 5)
## Seconds of play after which a cleared dungeon (and its opened chests) comes back.
@export var reset_time := 1800.0

@export_group("Chests")
## Chests in an ordinary room (min, max).
@export var room_chests := Vector2i(0, 1)
## Chance that a chest is a mimic (at most one in a dungeon).
@export_range(0.0, 1.0) var mimic_chance := 0.3
## Items in a room chest (min, max), a mimic and the boss's chest.
@export var chest_items := Vector2i(1, 2)
@export var mimic_items := 2
## Material family a chest also gives (2-4 of the dungeon's tier).
@export var chest_material := "ore"
@export var boss_items := 2
## Lowest rarity (index in the loot config's rarities) of the best item of a mimic and of the boss's chest.
@export var mimic_rarity := 1
@export var boss_rarity := 2
## Chance of an enchant in a room chest, a mimic and the boss's chest.
@export_range(0.0, 1.0) var chest_enchant := 0.08
@export_range(0.0, 1.0) var mimic_enchant := 0.2
@export_range(0.0, 1.0) var boss_enchant := 0.4
## Enchant sets (ids) this dungeon favours, and the share of its enchants that come from them.
@export var enchant_sets: Array[String] = []
@export_range(0.0, 1.0) var set_share := 0.5

@export_group("Look")
## How the inside is built and looks (DungeonLayout, DungeonMesher): "mine" (ragged rock, timber, rails, lanterns,
## glowing ore) or "crypt" (straight stone walls, pillars, tombs, burial niches, candles, stone arches); on the
## surface "crypt" also means a walled graveyard with a crypt over the stairs down (RegionPlaces).
@export var style := "mine"
@export var rock_color := Color(0.46, 0.45, 0.47)
@export var rock_alt_color := Color(0.38, 0.37, 0.4)
@export var floor_color := Color(0.46, 0.38, 0.3)
@export var timber_color := Color(0.45, 0.3, 0.17)
## Raised floor (stacks of crates in a mine, stone platforms in a crypt) and the lights' colour.
@export var platform_color := Color(0.62, 0.45, 0.27)
@export var light_color := Color(1.0, 0.72, 0.42)
## Glowing veins and crystals in the walls (a crypt: runes in the burial niches).
@export var vein_colors: PackedColorArray = [Color(1.0, 0.55, 0.15), Color(0.3, 0.9, 1.0)]
