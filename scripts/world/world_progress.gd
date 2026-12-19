class_name WorldProgress
extends RefCounted
## What one character achieved in one world (GDD 5.1): the discovered map and the discovered shrines.
## Saved by SaveStore (progress/<world>_<character>.json). Pure data.

var exploration := ExplorationMap.new()
## Ids of discovered shrines (RegionPlaces.Shrine.id) -> true.
var shrines: Dictionary = {}
var _dirty := false


func has_shrine(id: String) -> bool:
	return shrines.has(id)


## Marks a shrine as discovered; returns false when it already was.
func discover_shrine(id: String) -> bool:
	if shrines.has(id):
		return false
	shrines[id] = true
	_dirty = true
	return true


## True when something changed since the last save.
func is_dirty() -> bool:
	return _dirty or exploration.dirty


func mark_saved() -> void:
	_dirty = false
	exploration.dirty = false


func to_dict() -> Dictionary:
	var ids := shrines.keys()
	ids.sort()
	return {"exploration": exploration.to_dict(), "shrines": ids}


static func from_dict(data: Dictionary) -> WorldProgress:
	var p := WorldProgress.new()
	var map: Variant = data.get("exploration", {})
	if map is Dictionary:
		p.exploration = ExplorationMap.from_dict(map)
	var ids: Variant = data.get("shrines", [])
	if ids is Array:
		for id: Variant in ids:
			p.shrines[str(id)] = true
	return p
