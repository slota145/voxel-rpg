class_name Legend
extends Resource
## A legendary item (GDD 8): a fixed name and kind of item with a unique effect that sometimes happens on a hit.
## Data files: data/loot/legends/*.tres.

## SHOCKWAVE: a ring of force spreads from the hit; LIGHTNING: a beam of lightning shoots ahead;
## PHANTOM_AXE: a ghostly axe sweeps a circle around the player.
enum Effect { SHOCKWAVE, LIGHTNING, PHANTOM_AXE }

@export var id := ""
@export var name_key := ""
## Translation key of the effect's description (one %d: the chance in percent).
@export var description_key := ""
@export var base: ItemBase
@export var effect := Effect.SHOCKWAVE
## Chance per swing that hits something.
@export_range(0.0, 1.0) var chance := 0.2
## Damage of the effect as a part of the weapon's hit, and its size (m: radius or length).
@export var power := 1.0
@export var size := 4.0
@export var color := Color(1.0, 0.6, 0.15)
