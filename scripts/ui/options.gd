extends Screen
## Options: language, graphics quality (view distance, shadows), sound, camera, developer mode and updates.
## Opened from the main menu, or from the pause menu during the game (in_game: Back closes it there).

## Emitted when the options opened in the game close.
signal closed

var in_game := false

@onready var _language: OptionButton = %Language
@onready var _quality: OptionButton = %Quality
@onready var _sound: CheckButton = %Sound
@onready var _shoulder: CheckButton = %Shoulder
@onready var _dev_mode: CheckButton = %DevMode
@onready var _update_note: Label = %UpdateNote
@onready var _check: Button = %CheckUpdates
@onready var _version: Label = %Version
@onready var _back: Button = %Back


func _ready() -> void:
	var codes: Array = Game.LANGUAGES.keys()
	for i in codes.size():
		_language.add_item(Game.LANGUAGES[codes[i]], i)
		_language.set_item_metadata(i, codes[i])
		if codes[i] == Game.language():
			_language.select(i)
	_language.item_selected.connect(_on_language_selected)
	var presets: Array = Game.QUALITY.keys()
	for i in presets.size():
		_quality.add_item("QUALITY_" + str(presets[i]).to_upper(), i)
		_quality.set_item_metadata(i, presets[i])
		if presets[i] == Game.quality():
			_quality.select(i)
	_quality.item_selected.connect(_on_quality_selected)
	_sound.button_pressed = Game.sound_on()
	_sound.toggled.connect(func(on: bool) -> void:
		Game.set_sound(on)
		Game.save_settings())
	_shoulder.button_pressed = Game.shoulder_camera()
	_shoulder.toggled.connect(func(on: bool) -> void:
		Game.set_shoulder_camera(on)
		Game.save_settings())
	_dev_mode.button_pressed = Game.dev_mode()
	_dev_mode.toggled.connect(func(on: bool) -> void:
		Game.set_dev_mode(on)
		Game.save_settings())
	_check.pressed.connect(Updater.check)
	_check.visible = Updater.enabled
	_back.pressed.connect(go_back)
	Updater.state_changed.connect(_on_update_state)
	_refresh_texts()
	_back.grab_focus.call_deferred()


func go_back() -> void:
	Game.save_settings()
	if in_game:
		closed.emit()
		queue_free()
		return
	Game.change_scene(Game.MAIN_MENU)


func _on_language_selected(index: int) -> void:
	Game.set_language(str(_language.get_item_metadata(index)))
	Game.save_settings()
	_refresh_texts()


func _on_quality_selected(index: int) -> void:
	Game.set_quality(str(_quality.get_item_metadata(index)))
	Game.save_settings()


## Texts built from parts are not re-translated by Godot on a language change, so they are refreshed here.
func _refresh_texts() -> void:
	_version.text = Game.version_label()
	if Updater.commit:
		_version.text += " · " + Updater.commit
	_on_update_state(Updater.state)


func _on_update_state(state: String) -> void:
	if not Updater.enabled:
		_update_note.text = tr("UPDATE_ONLY_EXPORTED")
		return
	match state:
		"checking":
			_update_note.text = tr("UPDATE_CHECKING")
		"up_to_date":
			_update_note.text = tr("UPDATE_UP_TO_DATE")
		"available", "downloading", "ready", "need_full":
			_update_note.text = tr("UPDATE_SEE_MENU")
		"error":
			_update_note.text = tr("UPDATE_ERROR")
		_:
			_update_note.text = ""
