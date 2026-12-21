class_name Enchant
extends Resource
## An enchant (GDD 8): an effect that sometimes happens (on a hit, for now), put into an item's enchant slot.
## Its level (I..V) belongs to the character's collection (Inventory.enchants); legendary items carry their
## own enchant, always at level V. The same enchant in several slots adds up its chances (see PlayerStats).
## Data files: data/loot/enchants/*.tres.

## SHOCKWAVE: a ring of force spreads from the hit; LIGHTNING: lightning jumps from enemy to enemy (a chain);
## PHANTOM_AXE: a ghostly axe sweeps a circle around the player; STORM_RING: a ring of lightning spreads around
## the hit enemy and comes back, pulling enemies in; SKY_BOLT: a bolt from the sky on an enemy nearby
## (charged ones first); IGNITE: sets the hit enemy on fire; PHOENIX: a fiery bird flies ahead, setting
## enemies and the ground on fire; FIRE_TORNADO: a tornado of fire wanders over the fight; REND: claws tear the
## hit enemy, making it bleed; LEECH: drains life from the hit enemy to the player (more from bleeding ones);
## BLOOD_ERUPTION: a bleeding enemy bursts, spreading its bleeding around; ICE_SPIKES: ice spikes burst from the
## ground around the player; CRYSTAL_WAVE: a cone of crystals grows from the hit enemy away from the player;
## BLIZZARD: a snowstorm over the hit enemy's spot.
## Armour: THORNS: thorns burst out of the armour at the attacker; SECOND_WIND: leaves and blossoms heal the
## player and tie enemies around in vines; BLOOM: a great flower opens around the player, pushing enemies
## away and rooting them; RIPOSTE: a ghostly steel blade strikes back at the attacker; STEEL_WHIRL: blades
## whirl around the rolling player; DEFLECT: the blow bounces off as a steel wave ahead (a thrown spear flies
## back); QUAKE: stone blocks burst out of the ground around the player as the roll ends; STONE_SKIN: stone
## plates cover the player, cutting the damage taken; STONE_CIRCLE: a ring of stone pillars rises around the
## player, pushing enemies out and keeping them out; LIGHT_BARRIER: a dome of light soaks up damage and
## flashes when it breaks; BLINDING_FLASH: the shield flashes light ahead; LIGHT_TRAIL: a shining copy of the
## player is left behind and bursts into light.
enum Effect { SHOCKWAVE, LIGHTNING, PHANTOM_AXE, STORM_RING, SKY_BOLT, IGNITE, PHOENIX, FIRE_TORNADO, REND, LEECH,
	BLOOD_ERUPTION, ICE_SPIKES, CRYSTAL_WAVE, BLIZZARD, THORNS, SECOND_WIND, BLOOM, RIPOSTE, STEEL_WHIRL, DEFLECT,
	QUAKE, STONE_SKIN, STONE_CIRCLE, LIGHT_BARRIER, BLINDING_FLASH, LIGHT_TRAIL }
## What it may go into: weapons (effects on a hit) or armour (shields too); jewellery takes both.
enum Fits { WEAPON, ARMOR }
## When it may happen: a hit on an enemy (weapons), a roll, a block or parry, a blow taken, health falling low.
enum Trigger { HIT, ROLL, BLOCK, STRUCK, LOW_HEALTH }

const MAX_LEVEL := 5
const ROMAN := ["", "I", "II", "III", "IV", "V"]

@export var id := ""
@export var name_key := ""
## Translation key of the effect's description (one %d: the chance in percent).
@export var description_key := ""
@export var fits := Fits.WEAPON
@export var effect := Effect.SHOCKWAVE
@export var trigger := Trigger.HIT
## Chance each time its trigger comes (a swing that hits, a roll, a block...), at level V (lower levels: CHANCE_AT).
@export_range(0.0, 1.0) var chance := 0.2
## Damage of the effect as a part of the weapon's hit at level V (lower levels: POWER_AT), and its size
## (m: radius or length).
@export var power := 1.0
@export var size := 4.0
@export var color := Color(1.0, 0.6, 0.15)
## The set it belongs to ("storm", "fire"...; "" = none yet): its key is SET_<ID>.
@export var set_id := ""
## How many (chain jumps) and how long it lasts (s; tornado, burning ground).
@export var count := 1
@export var duration := 0.0
## The state it leaves on enemies (EnemyStatus): "shock", "chill", "entangle", "crack", "daze" or "glare"
## (status_power stacks),
## "burn" or "bleed"
## (doing status_power of a weapon hit over EnemyStatus.BURN_TIME / BLEED_TIME); "" = none.
@export var status := ""
@export var status_power := 0.0
## Part of the damage it does that heals the player (Pijawka; twice as much from bleeding enemies).
@export var heal := 0.0
## How much it shields the player: Kamienna Skóra – part of the damage cut; Bariera Światła – part of full
## health soaked up (both at level V; lower levels POWER_AT).
@export var guard := 0.0
## Seconds before it can happen again (at least PlayerCombat.ENCHANT_GAP; Drugi Oddech: a long wait).
@export var cooldown := 0.0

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
