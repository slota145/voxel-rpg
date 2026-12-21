class_name EnchantSet
extends Resource
## A set of enchants (GDD 8): three enchants with the same set_id on one item wake its bonus (SetBonuses).
## Its numbers mean different things for each bonus (see SetBonuses); the bonus grows with the levels of the
## three enchants (their mean Enchant.POWER_AT). Data files: data/loot/sets/*.tres.

@export var id := ""
## Translation keys: the set ("Zestaw: Burza"), its bonus ("Oko Burzy") and what the bonus does.
@export var name_key := ""
@export var bonus_key := ""
@export var description_key := ""
@export var color := Color(1, 1, 1)
## How much of something wakes it (charge stacks, kills...), and how many (drops, chill stacks...).
@export var trigger := 0
@export var count := 0
## How long it lasts (s), how strong (a part of a weapon hit), how far it reaches (m).
@export var duration := 0.0
@export var power := 0.0
@export var size := 0.0
## Part of the player's health it heals (Krwawy Wir: per drop; Pożerające Korzenie: per drain; Anielskie
## Skrzydła: per second).
@export var heal := 0.0
## Part of the damage taken it takes off (Stalowa Łuska: per scale).
@export var guard := 0.0
## Stacks of the set's state its hits leave (Skalny Pancerz's shards, Anielskie Skrzydła's feathers).
@export var stacks := 0
## How much faster the player runs and rolls (a part; Anielskie Skrzydła).
@export var speed := 0.0


## Whether its bonus is made already (new sets get theirs in a later step: no key yet).
func has_bonus() -> bool:
	return not bonus_key.is_empty()
