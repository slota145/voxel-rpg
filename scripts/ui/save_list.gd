extends Screen
## The character list and the world list (one script, two scenes: character_select.tscn, world_select.tscn).
## Rows are big buttons (finger-friendly); creating and deleting happen in panels over the list
## (the create panel sits at the top, so the phone keyboard does not cover it).

enum Kind { CHARACTERS, WORLDS }

@export var kind := Kind.CHARACTERS

var _selected := ""

@onready var _title: Label = %Title
@onready var _list: VBoxContainer = %List
@onready var _empty: Label = %Empty
@onready var _details: Label = %Details
@onready var _new: Button = %New
@onready var _delete: Button = %Delete
@onready var _next: Button = %Next
@onready var _back: Button = %Back
@onready var _create_panel: Control = %CreatePanel
@onready var _create_title: Label = %CreateTitle
@onready var _name_edit: LineEdit = %NameEdit
@onready var _seed_row: Control = %SeedRow
@onready var _seed_edit: LineEdit = %SeedEdit
@onready var _create_error: Label = %CreateError
@onready var _create_ok: Button = %CreateOk
@onready var _create_cancel: Button = %CreateCancel
@onready var _confirm_panel: Control = %ConfirmPanel
@onready var _confirm_text: Label = %ConfirmText
@onready var _confirm_yes: Button = %ConfirmYes
@onready var _confirm_no: Button = %ConfirmNo


func _ready() -> void:
	var worlds := kind == Kind.WORLDS
	_title.text = "WORLDS_TITLE" if worlds else "CHARACTERS_TITLE"
	_new.text = "WORLDS_NEW" if worlds else "CHARACTERS_NEW"
	_next.text = "WORLDS_ENTER" if worlds else "CHARACTERS_NEXT"
	_empty.text = "WORLDS_EMPTY" if worlds else "CHARACTERS_EMPTY"
	_create_title.text = "WORLDS_CREATE_TITLE" if worlds else "CHARACTERS_CREATE_TITLE"
	_name_edit.placeholder_text = "WORLDS_NAME_HINT" if worlds else "CHARACTERS_NAME_HINT"
	_name_edit.max_length = SaveStore.MAX_NAME_LENGTH
	_seed_row.visible = worlds
	_new.pressed.connect(open_create)
	_delete.pressed.connect(_ask_delete)
	_next.pressed.connect(confirm_selection)
	_back.pressed.connect(go_back)
	_create_ok.pressed.connect(submit_create)
	_create_cancel.pressed.connect(_close_panels)
	_name_edit.text_submitted.connect(func(_t: String) -> void: submit_create())
	_confirm_yes.pressed.connect(delete_selected)
	_confirm_no.pressed.connect(_close_panels)
	_close_panels()
	refresh(Game.world_id if worlds else Game.character_id)


## Rebuilds the rows and selects the given id (or the first row).
func refresh(select_id := "") -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var items := _items()
	for item in items:
		var row := Button.new()
		row.name = "Row_" + str(item.id)
		row.custom_minimum_size = Vector2(0, 76)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # player-typed names
		row.text = str(item.name)
		row.set_meta("id", str(item.id))
		row.pressed.connect(select.bind(str(item.id)))
		_list.add_child(row)
	_empty.visible = items.is_empty()
	var ids := items.map(func(i: Dictionary) -> String: return str(i.id))
	select(select_id if select_id in ids else (ids[0] if not ids.is_empty() else ""))


func select(id: String) -> void:
	_selected = id
	for row in _list.get_children():
		row.theme_type_variation = &"SelectedRow" if row.get_meta("id") == id else &""
	var item := _load(id)
	_details.text = _describe(item)
	_delete.disabled = item.is_empty()
	_next.disabled = item.is_empty()


func selected_id() -> String:
	return _selected


func open_create() -> void:
	_close_panels()
	_name_edit.text = ""
	_seed_edit.text = ""
	_create_error.text = ""
	_create_panel.show()
	_name_edit.grab_focus()


func submit_create() -> void:
	var data: Dictionary
	if kind == Kind.WORLDS:
		data = Game.saves.create_world(_name_edit.text, _seed_edit.text)
	else:
		data = Game.saves.create_character(_name_edit.text)
	if data.is_empty():
		_create_error.text = tr("ERROR_NAME_EMPTY")
		return
	_close_panels()
	refresh(str(data.id))


func delete_selected() -> void:
	if kind == Kind.WORLDS:
		Game.saves.delete_world(_selected)
	else:
		Game.saves.delete_character(_selected)
	_close_panels()
	refresh()


## "Next" on the character list, "Enter the world" on the world list.
func confirm_selection() -> void:
	if _load(_selected).is_empty():
		return
	if kind == Kind.WORLDS:
		Game.world_id = _selected
		Game.enter_world()
	else:
		Game.character_id = _selected
		Game.change_scene(Game.WORLDS)


func go_back() -> void:
	if _create_panel.visible or _confirm_panel.visible:
		_close_panels()
	elif kind == Kind.WORLDS:
		Game.change_scene(Game.CHARACTERS)
	else:
		Game.change_scene(Game.MAIN_MENU)


func _ask_delete() -> void:
	var item := _load(_selected)
	if item.is_empty():
		return
	_close_panels()
	var question := "WORLDS_DELETE_CONFIRM" if kind == Kind.WORLDS else "CHARACTERS_DELETE_CONFIRM"
	_confirm_text.text = tr(question) % str(item.name)
	_confirm_panel.show()
	_confirm_no.grab_focus()


func _close_panels() -> void:
	_create_panel.hide()
	_confirm_panel.hide()


func _items() -> Array[Dictionary]:
	return Game.saves.list_worlds() if kind == Kind.WORLDS else Game.saves.list_characters()


func _load(id: String) -> Dictionary:
	if id.is_empty():
		return {}
	return Game.saves.load_world(id) if kind == Kind.WORLDS else Game.saves.load_character(id)


func _describe(item: Dictionary) -> String:
	if item.is_empty():
		return ""
	var lines: PackedStringArray = [str(item.name)]
	if kind == Kind.WORLDS:
		lines.append(tr("WORLDS_SEED") % str(item.seed))
	else:
		lines.append(tr("CHARACTERS_LEVEL") % int(item.level))
	lines.append(tr("CREATED_AT") % _date(int(item.created)))
	if int(item.last_played) > 0:
		lines.append(tr("LAST_PLAYED_AT") % _date(int(item.last_played)))
	return "\n".join(lines)


static func _date(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_datetime_string_from_unix_time(unix + bias, true).left(16)
