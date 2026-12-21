class_name WorldProgress
extends RefCounted
## What one character achieved in one world (GDD 5.1): the discovered map and shrines, the shrine to come back to,
## cleared dungeons and opened chests (GDD 5.3: they come back after a while of play).
## Saved by SaveStore (progress/<world>_<character>.json). Pure data.

var exploration := ExplorationMap.new()
## Ids of discovered shrines (RegionPlaces.Shrine.id) -> true.
var shrines: Dictionary = {}
## The shrine the character comes back to after falling in a fight: the last one discovered, visited
## or travelled to ("" = none yet: back to the start).
var last_shrine := ""
## Gathered spots (GatherSpots.Spot.id) -> when they grow back (Unix time, seconds).
var gathered: Dictionary = {}
## Seconds played in this world (dungeons reset by it).
var play_time := 0.0
## Dungeons (RegionPlaces.DungeonSite.id) -> {"cleared": play time when the boss fell (absent: not cleared),
## "chests": {chest id: play time when opened}}.
var dungeons: Dictionary = {}
var _dirty := false
var _unsaved_time := 0.0


func has_shrine(id: String) -> bool:
	return shrines.has(id)


## Marks a shrine as discovered; returns false when it already was.
func discover_shrine(id: String) -> bool:
	if shrines.has(id):
		return false
	shrines[id] = true
	last_shrine = id
	_dirty = true
	return true


## Remembers the shrine to come back to; returns false when it already was the one.
func set_last_shrine(id: String) -> bool:
	if last_shrine == id:
		return false
	last_shrine = id
	_dirty = true
	return true


## True when a spot was gathered and has not grown back yet.
func is_gathered(id: String, now: float) -> bool:
	return gathered.has(id) and float(gathered[id]) > now


## Marks a spot as gathered until a time (Unix seconds).
func set_gathered(id: String, until: float) -> void:
	gathered[id] = until
	_dirty = true


## Counts time played (saved now and then).
func add_play_time(seconds: float) -> void:
	play_time += seconds
	_unsaved_time += seconds
	if _unsaved_time >= 60.0:
		_unsaved_time = 0.0
		_dirty = true


## What is still done in a dungeon: {"cleared": the boss fell less than reset seconds of play ago,
## "opened": ids of chests opened less than reset seconds ago}.
func dungeon_state(id: String, reset: float) -> Dictionary:
	var entry: Dictionary = dungeons.get(id, {})
	var cleared := entry.has("cleared") and play_time - float(entry["cleared"]) < reset
	var opened: Array[String] = []
	var chests: Dictionary = entry.get("chests", {})
	for chest: String in chests:
		if play_time - float(chests[chest]) < reset:
			opened.append(chest)
	return {"cleared": cleared, "opened": opened}


func mark_chest_opened(id: String, chest: String) -> void:
	var entry: Dictionary = dungeons.get(id, {})
	var chests: Dictionary = entry.get("chests", {})
	chests[chest] = play_time
	entry["chests"] = chests
	dungeons[id] = entry
	_dirty = true


func mark_dungeon_cleared(id: String) -> void:
	var entry: Dictionary = dungeons.get(id, {})
	entry["cleared"] = play_time
	dungeons[id] = entry
	_dirty = true


## True when something changed since the last save.
func is_dirty() -> bool:
	return _dirty or exploration.dirty


func mark_saved() -> void:
	_dirty = false
	exploration.dirty = false


func to_dict() -> Dictionary:
	var ids := shrines.keys()
	ids.sort()
	var now := Time.get_unix_time_from_system()
	var still := {}
	for id: String in gathered:
		if float(gathered[id]) > now:
			still[id] = gathered[id]  # spots that grew back are forgotten
	gathered = still
	return {"exploration": exploration.to_dict(), "shrines": ids, "last_shrine": last_shrine, "gathered": still.duplicate(),
		"play_time": play_time, "dungeons": dungeons.duplicate(true)}


static func from_dict(data: Dictionary) -> WorldProgress:
	var p := WorldProgress.new()
	var map: Variant = data.get("exploration", {})
	if map is Dictionary:
		p.exploration = ExplorationMap.from_dict(map)
	var ids: Variant = data.get("shrines", [])
	if ids is Array:
		for id: Variant in ids:
			p.shrines[str(id)] = true
	p.last_shrine = str(data.get("last_shrine", ""))
	var spots: Variant = data.get("gathered", {})
	if spots is Dictionary:
		for id: Variant in spots:
			p.gathered[str(id)] = float(spots[id])
	p.play_time = float(data.get("play_time", 0.0))
	var dungeons: Variant = data.get("dungeons", {})
	if dungeons is Dictionary:
		for id: Variant in dungeons:
			var entry: Variant = dungeons[id]
			if not entry is Dictionary:
				continue
			var clean := {}
			if entry.has("cleared"):
				clean["cleared"] = float(entry["cleared"])
			var chests: Variant = entry.get("chests", {})
			if chests is Dictionary:
				var opened := {}
				for chest: Variant in chests:
					opened[str(chest)] = float(chests[chest])
				clean["chests"] = opened
			p.dungeons[str(id)] = clean
	return p
