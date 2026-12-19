extends "res://tests/test_base.gd"
## Characters and worlds as separate files: create, list, load, delete, names, seeds, broken files.

const ROOT := "user://test_save_store"


func run() -> void:
	remove_tree(ROOT)
	var store := SaveStore.new(ROOT)

	check(store.list_characters().is_empty() and store.list_worlds().is_empty(), "empty store has no saves")

	var aria := store.create_character("  Aria  ")
	check(aria.get("name") == "Aria" and int(aria.get("level")) == 1, "character created with a trimmed name")
	check(FileAccess.file_exists(ROOT + "/characters/%s.json" % aria.id), "character is its own file")
	check(store.create_character("   ").is_empty(), "empty name refused")
	check(store.create_character("\n\t").is_empty(), "name of control characters refused")
	var long_name := store.create_character("x".repeat(100))
	check(str(long_name.name).length() == SaveStore.MAX_NAME_LENGTH, "long name shortened")
	check(SaveStore.clean_name("Bo\u0007rys") == "Borys", "control characters removed from names")

	var vale := store.create_world("Smocza Dolina", "Smocza Dolina")
	check(FileAccess.file_exists(ROOT + "/worlds/%s.json" % vale.id), "world is its own file")
	check(SaveStore.world_seed(vale) == "Smocza Dolina".hash(), "text seed gives a stable number")
	var numbered := store.create_world("Numer", "12345")
	check(SaveStore.world_seed(numbered) == 12345, "number seed used as it is")
	var big := store.create_world("Duże", "9007199254740993")
	check(SaveStore.world_seed(store.load_world(big.id)) == 9007199254740993, "64-bit seed survives saving")
	var r1 := store.create_world("Los 1")
	var r2 := store.create_world("Los 2")
	check(SaveStore.world_seed(r1) != SaveStore.world_seed(r2), "empty seed is random")
	check(str(r1.seed_text) == "", "random seed keeps an empty seed text")

	check(store.list_characters().size() == 2, "two characters listed")
	check(store.list_worlds().size() == 5, "five worlds listed")
	var loaded := store.load_character(aria.id)
	check(loaded.get("name") == "Aria", "character loads back")
	loaded["level"] = 7
	check(store.save_character(loaded) and int(store.load_character(aria.id).level) == 7, "character saves changes")
	check(DirAccess.get_files_at(ROOT + "/characters").size() == 2, "no temporary files left after saving")

	store.touch(SaveStore.WORLDS, numbered.id)
	check(store.list_worlds()[0].id == numbered.id, "recently played world listed first")

	check(store.delete_world(vale.id), "world deleted")
	check(store.load_world(vale.id).is_empty() and store.list_worlds().size() == 4, "deleted world is gone")
	check(not store.delete_world(vale.id), "deleting twice fails safely")
	check(store.load_character(aria.id).get("name") == "Aria", "deleting a world keeps characters")

	check(store.load_character("../settings").is_empty(), "ids with paths refused")
	check(not store.delete_character("../../x"), "delete with a path refused")
	var f := FileAccess.open(ROOT + "/characters/abc.json", FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	check(store.list_characters().size() == 2, "broken file skipped in the list")

	remove_tree(ROOT)
