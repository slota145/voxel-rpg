class_name SaveStore
extends RefCounted
## Characters and worlds on disk. Every character is its own file (characters/<id>.json) and every world
## is its own file (worlds/<id>.json), so a character can enter any world (GDD 5.1).
## Progress of one character in one world (discovered map, later shrines...) is its own file too:
## progress/<world id>_<character id>.json; deleting a world or a character deletes its progress.
## Pure logic: no nodes, testable headless (tests pass their own root folder).
##
## Rules for the save format:
## - store identifiers, never translated text (names typed by the player are fine),
## - 64-bit numbers (seeds) are stored as strings, because JSON keeps numbers as doubles,
## - bump FORMAT when the layout changes and migrate in _migrate().

const FORMAT := 1
const MAX_NAME_LENGTH := 24
const CHARACTERS := "characters"
const WORLDS := "worlds"
const PROGRESS := "progress"

var root: String


func _init(root_dir := "user://saves") -> void:
	root = root_dir


# --- characters ---

func list_characters() -> Array[Dictionary]:
	return _list(CHARACTERS)


## Creates a character; returns its data, or {} when the name is invalid.
func create_character(char_name: String) -> Dictionary:
	var clean := clean_name(char_name)
	if clean.is_empty():
		return {}
	var data := {
		"format": FORMAT,
		"id": _new_id(CHARACTERS),
		"name": clean,
		"level": 1,
		"created": _now(),
		"last_played": 0,
	}
	return data if _write(CHARACTERS, data) else {}


func load_character(id: String) -> Dictionary:
	return _read(CHARACTERS, id)


func save_character(data: Dictionary) -> bool:
	return _write(CHARACTERS, data)


func delete_character(id: String) -> bool:
	_delete_progress(func(file: String) -> bool: return file.ends_with("_%s.json" % id))
	return _delete(CHARACTERS, id)


# --- worlds ---

func list_worlds() -> Array[Dictionary]:
	return _list(WORLDS)


## Creates a world; an empty seed text means a random seed. Returns its data, or {} when the name is invalid.
func create_world(world_name: String, seed_text := "") -> Dictionary:
	var clean := clean_name(world_name)
	if clean.is_empty():
		return {}
	var data := {
		"format": FORMAT,
		"id": _new_id(WORLDS),
		"name": clean,
		"seed": str(seed_from_text(seed_text)),
		"seed_text": seed_text.strip_edges(),
		"created": _now(),
		"last_played": 0,
	}
	return data if _write(WORLDS, data) else {}


func load_world(id: String) -> Dictionary:
	return _read(WORLDS, id)


func save_world(data: Dictionary) -> bool:
	return _write(WORLDS, data)


func delete_world(id: String) -> bool:
	_delete_progress(func(file: String) -> bool: return file.begins_with("%s_" % id))
	return _delete(WORLDS, id)


# --- progress of a character in a world ---

## What a character achieved in a world: discovered map and shrines (empty when nothing yet).
func load_progress(world_id: String, character_id: String) -> WorldProgress:
	var path := _progress_path(world_id, character_id)
	if path.is_empty() or not FileAccess.file_exists(path):
		return WorldProgress.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_warning("Broken progress file: %s" % path)
		return WorldProgress.new()
	return WorldProgress.from_dict(data)


func save_progress(world_id: String, character_id: String, progress: WorldProgress) -> bool:
	var path := _progress_path(world_id, character_id)
	if path.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(root.path_join(PROGRESS))
	var data := progress.to_dict()
	data["format"] = FORMAT
	if not _write_file(path, data):
		return false
	progress.mark_saved()
	return true


func _progress_path(world_id: String, character_id: String) -> String:
	if not _valid_id(world_id) or not _valid_id(character_id):
		return ""
	return root.path_join(PROGRESS).path_join("%s_%s.json" % [world_id, character_id])


func _delete_progress(matches: Callable) -> void:
	var dir := root.path_join(PROGRESS)
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		if matches.call(file):
			DirAccess.remove_absolute(dir.path_join(file))


## World seed as a number (stored as a string, see the header).
static func world_seed(world: Dictionary) -> int:
	return int(str(world.get("seed", "0")))


## Marks a character or a world as just played (lists show recently played first).
func touch(kind: String, id: String) -> void:
	var data := _read(kind, id)
	if not data.is_empty():
		data["last_played"] = _now()
		_write(kind, data)


# --- helpers ---

## Trims spaces, removes control characters and limits the length. Empty result = invalid name.
static func clean_name(text: String) -> String:
	var out := ""
	for c in text.strip_edges():
		if c.unicode_at(0) >= 32:
			out += c
	return out.strip_edges().left(MAX_NAME_LENGTH).strip_edges()


## Seed from the player's text: empty = random, a whole number = that number, other text = its hash
## (so "Smocza Dolina" always gives the same world).
static func seed_from_text(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		return (randi() << 31) ^ randi()
	if t.is_valid_int():
		return t.to_int()
	return t.hash()


func _dir(kind: String) -> String:
	return root.path_join(kind)


func _path(kind: String, id: String) -> String:
	return _dir(kind).path_join(id + ".json")


func _list(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(_dir(kind)):
		return out
	for file in DirAccess.get_files_at(_dir(kind)):
		if file.get_extension() == "json":
			var data := _read(kind, file.get_basename())
			if not data.is_empty():
				out.append(data)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.last_played) != int(b.last_played):
			return int(a.last_played) > int(b.last_played)
		return int(a.created) > int(b.created) or (int(a.created) == int(b.created) and str(a.id) < str(b.id)))
	return out


func _read(kind: String, id: String) -> Dictionary:
	if not _valid_id(id):
		return {}
	var path := _path(kind, id)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or str(data.get("id", "")) != id:
		push_warning("Broken save file: %s" % path)
		return {}
	return _migrate(data)


func _write(kind: String, data: Dictionary) -> bool:
	var id := str(data.get("id", ""))
	if not _valid_id(id):
		return false
	DirAccess.make_dir_recursive_absolute(_dir(kind))
	return _write_file(_path(kind, id), data)


## Writes through a temporary file, so a crash mid-write never leaves a half-written save.
func _write_file(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK


func _delete(kind: String, id: String) -> bool:
	if not _valid_id(id) or not FileAccess.file_exists(_path(kind, id)):
		return false
	return DirAccess.remove_absolute(_path(kind, id)) == OK


func _new_id(kind: String) -> String:
	while true:
		var id := "%x%04x" % [_now(), randi() % 0x10000]
		if not FileAccess.file_exists(_path(kind, id)):
			return id
	return ""


static func _valid_id(id: String) -> bool:
	return not id.is_empty() and id.is_valid_hex_number()


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _migrate(data: Dictionary) -> Dictionary:
	# FORMAT 1 is the first one; future versions upgrade older files here.
	return data
