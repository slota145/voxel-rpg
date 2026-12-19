class_name CharacterLevel
extends RefCounted
## A character's level and experience (GDD 6): gaining experience, levelling up, the loss on death.
## Stored in the character's save ("level", "xp"). Pure data.

var config: CombatConfig
var level := 1
## Experience gathered towards the next level.
var xp := 0


func _init(combat_config: CombatConfig, start_level := 1, start_xp := 0) -> void:
	config = combat_config
	level = maxi(1, start_level)
	xp = clampi(start_xp, 0, config.xp_to_next(level) - 1)


static func from_character(combat_config: CombatConfig, character: Dictionary) -> CharacterLevel:
	return CharacterLevel.new(combat_config, int(character.get("level", 1)), int(character.get("xp", 0)))


## Writes the level and experience into a character's save data.
func write_to(character: Dictionary) -> void:
	character["level"] = level
	character["xp"] = xp


func xp_to_next() -> int:
	return config.xp_to_next(level)


## Adds experience; returns how many levels were gained.
func add_xp(amount: int) -> int:
	var gained := 0
	xp += maxi(amount, 0)
	while xp >= config.xp_to_next(level):
		xp -= config.xp_to_next(level)
		level += 1
		gained += 1
	return gained


## The death penalty: loses part of the experience towards the next level, never a level. Returns the loss.
func lose_on_death() -> int:
	var loss := mini(xp, floori(config.xp_to_next(level) * config.death_xp_loss))
	xp -= loss
	return loss
