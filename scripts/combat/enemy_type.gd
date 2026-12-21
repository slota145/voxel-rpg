class_name EnemyType
extends Resource
## One kind of enemy (GDD 7): its numbers at level 1, how it moves and attacks, how it looks.
## Data files: data/enemies/*.tres; biomes list which enemies live in them (Biome.enemies).

## How it attacks. Every attack is announced on the ground first (a telegraph) for windup seconds.
## LEAP: jumps onto the spot where the player stood; CHARGE: runs along a line;
## SLAM: hits the ground around itself; THROW: throws a spear along a line (from afar).
enum Attack { LEAP, CHARGE, SLAM, THROW }

@export var id := ""
## Translation key of its name.
@export var name_key := ""
@export var attack := Attack.LEAP

@export_group("Numbers")
@export var health := 40.0
@export var damage := 12.0
## Experience multiplier (stronger kinds give more).
@export var xp_factor := 1.0
## Walking speed, m/s.
@export var speed := 3.0
## Notices the player this close (m), attacks from this close (m).
@export var notice_range := 13.0
@export var attack_range := 3.0
## Radius of the hit area (LEAP, SLAM) or half the width of the charge line (CHARGE), m.
@export var hit_radius := 1.6
## CHARGE: length of the run (m) and its speed (m/s).
@export var charge_length := 9.0
@export var charge_speed := 15.0
## Seconds: the telegraph before the hit, being open to hits after it, and the rest before the next attack.
@export var windup := 0.8
@export var recover := 0.9
@export var cooldown := 1.2
## Light hits do not interrupt its attacks (only heavy ones and parries do).
@export var steady := false
## How many come together (min, max).
@export var group := Vector2i(1, 3)
## Others in the same camp (EnemyTypes): members take turns (this kind first), e.g. goblin stabbers with spear
## throwers. Typed as Resource: a script naming itself in its own exports is never freed.
@export var camp_mix: Array[Resource] = []
## Keeps this far (m) from the player while waiting to attack (throwers); 0 = comes close.
@export var keep_away := 0.0
## THROW: speed of the spear (m/s).
@export var projectile_speed := 18.0
## THROW: what flies: "spear", "stone" (a slingshot's pebble) or "dynamite".
@export var projectile := "spear"
## Animals: never attack, run away from the player.
@export var flees := false
## Its own way of fighting (EnemyKinds): "" (as above), "chief" (DynamiteChief), "burrow" (Burrower: digs under
## the ground and bursts up under the player), "great_worm" (GreatWorm, the farm's boss), "shield" (ShieldSkeleton:
## a shield in front), "ghoul" (Ghoul: waits in a grave), "colossus" (BoneColossus, the necropolis' boss).
@export var behaviour := ""
## Share of damage its armour stops when hit from the front (a beetle's shell), 0..1.
@export_range(0.0, 1.0) var front_armor := 0.0

@export_group("Burrowing")
## Speed under the ground (m/s), how long the warning circle shows before it bursts up, the circle's radius (m)
## and how long it stays up before digging in again (s).
@export var burrow_speed := 5.0
@export var burrow_windup := 0.9
@export var burrow_radius := 1.4
@export var surface_time := 3.2

@export_group("Drops")
## Whether it may leave items (LootRoller.drop); animals leave only materials.
@export var drops_items := true
## Materials it leaves: family -> Vector2i(min, max) (tier from its level).
@export var drops := {}
## Chance of leaving those materials.
@export_range(0.0, 1.0) var drops_chance := 1.0

@export_group("Look")
## Model: gloop, tusker, golem, goblin, hare, kobold, kobold_chief, mimic, beetle, larva, worm, great_worm, skeleton,
## ghoul, colossus
## ("" = by attack, as the first enemies).
@export var model := ""
## Size of the body (m); the model is built from boxes in code (EnemyView).
@export var size := 1.0
@export var color := Color(0.4, 0.8, 0.5)
@export var alt_color := Color(0.3, 0.6, 0.4)
@export var detail_color := Color(0.95, 0.95, 0.9)
