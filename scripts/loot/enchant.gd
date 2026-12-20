class_name Enchant
extends Resource
## An enchant (GDD 8): an effect that sometimes happens (on a hit, for now), put into an item's enchant slot.
## Its level (I..V) belongs to the character's collection (Inventory.enchants); legendary items carry their
## own enchant, always at level V. The same enchant in several slots adds up its chances (see PlayerStats).
## Data files: data/loot/enchants/*.tres.

## SHOCKWAVE: a ring of force spreads from the hit; LIGHTNING: a beam of lightning shoots ahead;
## PHANTOM_AXE: a ghostly axe sweeps a circle around the player.
enum Effect { SHOCKWAVE, LIGHTNING, PHANTOM_AXE }
## What it may go into: weapons (effects on a hit) or armour (shields too); jewellery takes both.
enum Fits { WEAPON, ARMOR }

const MAX_LEVEL := 5
const ROMAN := ["", "I", "II", "III", "IV", "V"]

@export var id := ""
@export var name_key := ""
## Translation key of the effect's description (one %d: the chance in percent).
@export var description_key := ""
@export var fits := Fits.WEAPON
@export var effect := Effect.SHOCKWAVE
## Chance per swing that hits something, at level V (lower levels: CHANCE_AT).
@export_range(0.0, 1.0) var chance := 0.2
## Damage of the effect as a part of the weapon's hit at level V (lower levels: POWER_AT), and its size
## (m: radius or length).
@export var power := 1.0
@export var size := 4.0
@export var color := Color(1.0, 0.6, 0.15)

## Part of the level V chance and power at levels I..V.
const CHANCE_AT := [0.0, 0.4, 0.55, 0.7, 0.85, 1.0]
const POWER_AT := [0.0, 0.7, 0.775, 0.85, 0.925, 1.0]


func chance_at(level: int) -> float:
	return chance * float(CHANCE_AT[clampi(level, 1, MAX_LEVEL)])


func power_at(level: int) -> float:
	return power * float(POWER_AT[clampi(level, 1, MAX_LEVEL)])


## Whether it can go into a kind of item: weapons take weapon enchants, armour and shields armour ones,
## jewellery both.
func fits_item(base: ItemBase) -> bool:
	if base.slot == ItemBase.Slot.AMULET or base.slot == ItemBase.Slot.RING:
		return true
	return (fits == Fits.WEAPON) == base.is_weapon()


static func roman(level: int) -> String:
	return ROMAN[clampi(level, 0, MAX_LEVEL)]
