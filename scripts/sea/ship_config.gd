class_name ShipConfig
extends Resource
## Numbers of the player's ship (data/sea/ship.tres): how it sails, its hull and its guns.
## Health and damage are at level 1 and grow with the character's level (CombatConfig.level_scale).

@export_group("Sailing")
## Top speed under full sail and when backing off (m/s), and how fast the speed changes (m/s per second).
@export var speed := 11.0
@export var back_speed := 2.5
@export var acceleration := 2.6
## Fastest turn (radians per second) and how quickly the rudder answers.
@export var turn_speed := 0.75
@export var rudder_speed := 1.6
## The sails go up or down this fast (part of full sail per second).
@export var sail_speed := 0.7
## Depth of water the hull needs (m).
@export var draft := 1.0

@export_group("Hull")
@export var hull := 220.0
## Part of the hull repaired per second after this many seconds without a hit.
@export var repair := 0.02
@export var repair_delay := 10.0
## Seconds before a sunk ship waits at its harbour again.
@export var return_time := 60.0

@export_group("Guns")
## Damage of one ball; one side fires as many as ShipModel has guns there.
@export var ball_damage := 18.0
## Seconds to load one side again.
@export var reload := 2.6
@export var ball_speed := 32.0
@export var range_min := 9.0
@export var range_max := 46.0
## How far (radians) the guns turn from straight sideways.
@export var gun_arc := 0.6
## The aim is drawn to an enemy within this angle (radians).
@export var assist := 0.2
