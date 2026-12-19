extends Screen
## "What's new" and "Roadmap": shows docs/CHANGELOG.md or docs/ROADMAP.md (Game.info_doc chooses).
## The documents are written in Polish; the window title and buttons follow the chosen language.

@onready var _title: Label = %Title
@onready var _text: RichTextLabel = %Text
@onready var _back: Button = %Back


func _ready() -> void:
	var roadmap := Game.info_doc == "roadmap"
	_title.text = "MENU_ROADMAP" if roadmap else "MENU_CHANGELOG"
	var bbcode := MarkdownDoc.load_bbcode(Game.ROADMAP_PATH if roadmap else Game.CHANGELOG_PATH)
	_text.text = bbcode if not bbcode.is_empty() else tr("INFO_MISSING")
	_back.pressed.connect(go_back)
	_back.grab_focus.call_deferred()


func go_back() -> void:
	Game.change_scene(Game.MAIN_MENU)
