class_name EnemyType
extends Resource
## One kind of enemy (GDD 7): its numbers at level 1, how it moves and attacks, how it looks.
## Data files: data/enemies/*.tres; biomes list which enemies live in them (Biome.enemies).

## How it attacks. Every attack is announced on the ground first (a telegraph) for windup seconds.
## LEAP: jumps onto the spot where the player stood; CHARGE: runs along a line;
## SLAM: hits the ground around itself.
enum Attack { LEAP, CHARGE, SLAM }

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

@export_group("Look")
## Size of the body (m); the model is built from boxes in code (EnemyView).
@export var size := 1.0
@export var color := Color(0.4, 0.8, 0.5)
@export var alt_color := Color(0.3, 0.6, 0.4)
@export var detail_color := Color(0.95, 0.95, 0.9)
