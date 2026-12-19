extends Screen
## Main menu: Play, Options, What's new, Roadmap, Quit; version in the corner and the update bar.
## The update bar appears only in an exported game (Updater.enabled): the menu checks for a new build
## by itself, and the button downloads the game pack (a few MB instead of the whole app).

@onready var _play: Button = %Play
@onready var _options: Button = %Options
@onready var _changelog: Button = %Changelog
@onready var _roadmap: Button = %Roadmap
@onready var _quit: Button = %Quit
@onready var _version: Label = %Version
@onready var _update_bar: Control = %UpdateBar
@onready var _update_note: Label = %UpdateNote
@onready var _update_button: Button = %UpdateButton


func _ready() -> void:
	_play.pressed.connect(Game.change_scene.bind(Game.CHARACTERS))
	_options.pressed.connect(Game.change_scene.bind(Game.OPTIONS))
	_changelog.pressed.connect(_open_info.bind("changelog"))
	_roadmap.pressed.connect(_open_info.bind("roadmap"))
	_quit.pressed.connect(get_tree().quit)
	_update_button.pressed.connect(_on_update_pressed)
	_version.text = Game.version_label()
	Updater.state_changed.connect(_on_update_state)
	_on_update_state(Updater.state)
	if Updater.enabled and Updater.state == "idle":
		Updater.check()
	_play.grab_focus.call_deferred()


func _process(_delta: float) -> void:
	if Updater.state == "downloading":
		_update_note.text = tr("UPDATE_DOWNLOADING") % roundi(Updater.progress() * 100.0)


func go_back() -> void:
	get_tree().quit()


func _open_info(doc: String) -> void:
	Game.info_doc = doc
	Game.change_scene(Game.INFO)


func _on_update_pressed() -> void:
	match Updater.state:
		"available":
			Updater.download()
		"ready":
			get_tree().quit()  # the new version loads on the next start
		"need_full":
			OS.shell_open(Updater.full_download_url())
		"error", "up_to_date":
			Updater.check()


func _on_update_state(state: String) -> void:
	_update_bar.visible = Updater.enabled and state not in ["idle", "up_to_date"]
	_update_button.visible = state not in ["checking", "downloading"]
	match state:
		"checking":
			_update_note.text = tr("UPDATE_CHECKING")
		"available":
			_update_note.text = tr("UPDATE_AVAILABLE") % int(Updater.remote.get("build", 0))
			_update_button.text = tr("UPDATE_DOWNLOAD")
		"ready":
			_update_note.text = tr("UPDATE_READY")
			_update_button.text = tr("UPDATE_CLOSE_GAME")
		"need_full":
			_update_note.text = tr("UPDATE_NEED_FULL")
			_update_button.text = tr("UPDATE_GET_FULL")
		"error":
			_update_note.text = tr("UPDATE_ERROR")
			_update_button.text = tr("UPDATE_RETRY")
		_:
			_update_note.text = ""
