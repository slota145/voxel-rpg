extends Node
## Game-wide state (autoload "Game"): saves, settings, the chosen character and world, screen changes.

const MAIN_MENU := "res://scenes/main_menu.tscn"
const CHARACTERS := "res://scenes/character_select.tscn"
const WORLDS := "res://scenes/world_select.tscn"
const OPTIONS := "res://scenes/options.tscn"
const INFO := "res://scenes/info_screen.tscn"
const WORLD := "res://scenes/world.tscn"

## Documents shown in the "What's new" and "Roadmap" windows (packed into exports, see export_presets.cfg).
const CHANGELOG_PATH := "res://docs/CHANGELOG.md"
const ROADMAP_PATH := "res://docs/ROADMAP.md"

## Languages in Options (code: name in that language, deliberately not translated).
const LANGUAGES := {"pl": "Polski", "en": "English"}
## Graphics quality presets (Options): view distance in metres and sun shadows.
const QUALITY := {
	"low": {"view": 160.0, "shadows": false, "glow": false},
	"medium": {"view": 320.0, "shadows": true},
	"high": {"view": 640.0, "shadows": true},
}

var saves := SaveStore.new()
var settings_path := "user://settings.cfg"
var settings := ConfigFile.new()
## Chosen character and world ids ("" = none).
var character_id := ""
var world_id := ""
## Which document the info screen shows: "changelog" or "roadmap".
var info_doc := "changelog"


func _ready() -> void:
	if Updater.pack_loaded:
		reload_translations()
	load_settings()
	get_tree().node_added.connect(_on_node_added)


## Loads the translations again, from the downloaded update pack: the engine loads them at start, before the
## Updater mounts the pack, so texts added after the installed build would show as raw keys.
func reload_translations() -> void:
	var fresh: Array[Translation] = []
	for path: String in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
		var t := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Translation
		if t:
			fresh.append(t)
	if fresh.is_empty():
		return
	TranslationServer.clear()
	for t in fresh:
		TranslationServer.add_translation(t)


## Every button clicks softly when pressed.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(func() -> void: Sfx.play(node, "click", null, -6.0, 0.03))


func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## "0.1.0 (build 42)" in the current language.
func version_label() -> String:
	if Updater.build > 0:
		return tr("VERSION_BUILD") % [version(), Updater.build]
	return tr("VERSION") % version()


func change_scene(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)


# --- settings ---

func load_settings() -> void:
	settings = ConfigFile.new()
	settings.load(settings_path)  # a missing file just means defaults
	set_language(str(settings.get_value("game", "language", default_language())))
	set_sound(sound_on())


## Sound effects on or off (the master bus is muted).
func sound_on() -> bool:
	return bool(settings.get_value("game", "sound", true))


func set_sound(on: bool) -> void:
	settings.set_value("game", "sound", on)
	AudioServer.set_bus_mute(0, not on)


## Camera over the right shoulder instead of straight behind the character.
func shoulder_camera() -> bool:
	return bool(settings.get_value("game", "shoulder_camera", false))


func set_shoulder_camera(on: bool) -> void:
	settings.set_value("game", "shoulder_camera", on)


func save_settings() -> void:
	settings.save(settings_path)


func language() -> String:
	return TranslationServer.get_locale().substr(0, 2)


func set_language(code: String) -> void:
	if not LANGUAGES.has(code):
		code = default_language()
	TranslationServer.set_locale(code)
	settings.set_value("game", "language", code)


func quality() -> String:
	var q := str(settings.get_value("graphics", "quality", default_quality()))
	return q if QUALITY.has(q) else default_quality()


func set_quality(q: String) -> void:
	settings.set_value("graphics", "quality", q if QUALITY.has(q) else default_quality())


## Developer mode: a Developer button in the pause menu (DevMenu: spawning items, enemies, materials...).
func dev_mode() -> bool:
	return bool(settings.get_value("game", "dev_mode", false))


func set_dev_mode(on: bool) -> void:
	settings.set_value("game", "dev_mode", on)


## Phones start with the light preset.
static func default_quality() -> String:
	return "low" if OS.has_feature("mobile") else "medium"


## Touch controls in the world: on phones, or on PC with the --touch argument (testing with the mouse).
static func touch_controls() -> bool:
	return OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()


## The system language if the game has it, otherwise English.
static func default_language() -> String:
	var system := OS.get_locale_language()
	return system if LANGUAGES.has(system) else "en"


# --- chosen character and world ---

func character() -> Dictionary:
	return saves.load_character(character_id) if not character_id.is_empty() else {}


func world() -> Dictionary:
	return saves.load_world(world_id) if not world_id.is_empty() else {}


## Enters the chosen world with the chosen character.
func enter_world() -> void:
	if character().is_empty() or world().is_empty():
		return
	saves.touch(SaveStore.CHARACTERS, character_id)
	saves.touch(SaveStore.WORLDS, world_id)
	change_scene(WORLD)
