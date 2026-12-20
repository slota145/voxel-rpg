class_name ItemBase
extends Resource
## A kind of item (GDD 8): a one- or two-handed sword, axe or hammer, a shield, a helmet... Its numbers at
## level 1, where it is worn, what it is made of and how it looks. Data files: data/loot/items/*.tres.

## Where an item is worn. One-handed weapons may also go into the OFFHAND (fighting with two weapons).
enum Slot { WEAPON, OFFHAND, HEAD, CHEST, HANDS, FEET, AMULET, RING }

@export var id := ""
@export var name_key := ""
@export var slot := Slot.WEAPON
## Look and kind: sword, axe, hammer, shield, helmet, hood, plate, leather, robe, gloves, gauntlets, boots,
## greaves, amulet, ring.
@export var kind := ""
@export var two_handed := false
## Chance weight among items that drop.
@export var weight := 1.0

@export_group("Weapon")
## Damage of one light hit at item level 1.
@export var damage := 0.0
## Swing speed (1 = normal, less = slower).
@export var speed := 1.0
## Extra reach of the swings (m).
@export var reach := 0.0

@export_group("Protection")
## Armour at item level 1 (less damage taken).
@export var armor := 0.0
## Health at item level 1 (armour and jewellery).
@export var health := 0.0
## Stamina (armour and jewellery; grows slowly with the item level).
@export var stamina := 0.0
## Shields: part of a blocked hit that still goes through (lower is better).
@export_range(0.0, 1.0) var block := 0.2

@export_group("Materials")
## What it is made of, main first: ore, leather, wood, cloth, gem (salvaging gives these, by item level).
@export var materials: PackedStringArray = []


func is_weapon() -> bool:
	return slot == Slot.WEAPON


func is_shield() -> bool:
	return kind == "shield"
