class_name DevMenu
extends Control
## The developer menu (developer mode in Options, then Developer in the pause menu): shortcuts for trying the
## game out, sorted into tabs: Items, Character, Enemies and animals, Materials, World. The game stays paused
## while it is open; Back (Esc / the Android back button) returns to the pause menu. Built in code; the work
## itself is done by DevTools.

signal closed

const BACKGROUND := Color(0.07, 0.09, 0.16)
const ROW_HEIGHT := 60.0
const NAME_WIDTH := 230.0
const MUTED := Color(0.65, 0.7, 0.82)
const GOOD := Color(0.5, 0.9, 0.45)
const BAD := Color(1.0, 0.45, 0.35)
const TABS := ["DEV_TAB_ITEMS", "DEV_TAB_CHARACTER", "DEV_TAB_ENEMIES", "DEV_TAB_MATERIALS", "DEV_TAB_WORLD"]
## Teleport button text per biome id (others show the id).
const BIOME_KEYS := {"meadow": "DEV_BIOME_MEADOW", "forest": "DEV_BIOME_FOREST", "mountains": "DEV_BIOME_MOUNTAINS"}

var tools: DevTools
## Shown tab (index in TABS).
var tab := 0

var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _message: Label
var _back: Button
## Buttons and switches by their text key (tests press them).
var _buttons: Dictionary = {}

# items
var _base: OptionButton
var _rarity: OptionButton
var _legend: OptionButton
var _item_level: Stepper
# character
var _char_level: Stepper
var _char_info: Label
# enemies
var _enemy: OptionButton
var _enemy_level: Stepper
var _enemy_count: Stepper
# materials
var _material: OptionButton
var _material_ids := PackedStringArray()


## A number with − and + buttons (big steps on the outer ones).
class Stepper:
	extends HBoxContainer
	signal value_changed(value: int)
	var value := 1
	var low := 1
	var high := 60
	var _label: Label

	func _init(start: int, min_value: int, max_value: int, big_step: int) -> void:
		low = min_value
		high = max_value
		add_theme_constant_override("separation", 8)
		for step: int in [-big_step, -1]:
			_step_button("%+d" % step, step)
		_label = Label.new()
		_label.custom_minimum_size = Vector2(80, 0)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_label)
		for step: int in [1, big_step]:
			_step_button("%+d" % step, step)
		set_value(start)

	func _step_button(text: String, step: int) -> void:
		var b := Button.new()
		b.text = text
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(70, ROW_HEIGHT)
		b.pressed.connect(func() -> void: set_value(value + step, true))
		add_child(b)

	func set_value(v: int, notify := false) -> void:
		value = clampi(v, low, high)
		_label.text = str(value)
		if notify:
			value_changed.emit(value)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = BACKGROUND
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	margin.add_child(rows)

	# top bar: title and back
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	rows.add_child(bar)
	var title := Label.new()
	title.text = "DEV_TITLE"
	title.theme_type_variation = &"HeaderLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	_back = _button(bar, "DEV_BACK", close)

	# categories
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	rows.add_child(tab_row)
	var group := ButtonGroup.new()
	for i in TABS.size():
		var b := _button(tab_row, TABS[i], show_tab.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.append(b)

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(pages)
	for i in TABS.size():
		var scroll := ScrollContainer.new()
		scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		pages.add_child(scroll)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 12)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		_pages.append(scroll)

	_message = Label.new()
	_message.custom_minimum_size = Vector2(0, 34)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_message)
	hide()


## Fills the tabs (once the world is there).
func setup(dev_tools: DevTools) -> void:
	tools = dev_tools
	_build_items(_page(0))
	_build_character(_page(1))
	_build_enemies(_page(2))
	_build_materials(_page(3))
	_build_world(_page(4))


func _page(i: int) -> VBoxContainer:
	return _pages[i].get_child(0) as VBoxContainer


# --- tabs ---

func _build_items(page: VBoxContainer) -> void:
	var loot := tools.world.loot_config
	_base = _choice(_row(page, "DEV_ITEM_KIND"))
	for b in loot.bases:
		_base.add_item(b.name_key)
	_rarity = _choice(_row(page, "DEV_ITEM_RARITY"))
	for r in loot.rarities:
		_rarity.add_item(r.name_key)
	_legend = _choice(_row(page, "DEV_ITEM_LEGEND"))
	_legend.add_item("DEV_NONE")
	for l in loot.legends:
		_legend.add_item(l.name_key)
	_item_level = Stepper.new(1, 1, DevTools.MAX_LEVEL, 10)
	_row(page, "DEV_LEVEL").add_child(_item_level)
	var actions := _flow(page)
	_button(actions, "DEV_ITEM_CREATE", create_item)
	_button(actions, "DEV_ITEM_RANDOM", random_items)
	_button(actions, "DEV_ITEM_LEGENDS", all_legends)
	_button(actions, "DEV_ITEM_EMPTY", empty_bag)
	_button(actions, "DEV_ENCHANT_FIND", find_enchant)
	_button(actions, "DEV_ENCHANTS_ALL", all_enchants)
	_button(actions, "DEV_ENCHANTER_OPEN", open_enchanter)
	_hint(page, "DEV_ITEM_HINT")


func _build_character(page: VBoxContainer) -> void:
	_char_info = Label.new()
	_char_info.add_theme_color_override("font_color", MUTED)
	page.add_child(_char_info)
	_char_level = Stepper.new(1, 1, DevTools.MAX_LEVEL, 10)
	_char_level.value_changed.connect(_on_char_level)
	_row(page, "DEV_CHAR_LEVEL").add_child(_char_level)
	var actions := _flow(page)
	_button(actions, "DEV_CHAR_XP_SMALL", add_xp.bind(100))
	_button(actions, "DEV_CHAR_XP_BIG", add_xp.bind(1000))
	_button(actions, "DEV_CHAR_HEAL", heal)
	_switch(page, "DEV_CHAR_GOD", tools.set_invulnerable)
	_switch(page, "DEV_CHAR_STAMINA", tools.set_endless_stamina)


func _build_enemies(page: VBoxContainer) -> void:
	_enemy = _choice(_row(page, "DEV_ENEMY_KIND"))
	for type in tools.enemy_types():
		_enemy.add_item(type.name_key)
	_enemy_level = Stepper.new(1, 1, DevTools.MAX_LEVEL, 10)
	_row(page, "DEV_LEVEL").add_child(_enemy_level)
	_enemy_count = Stepper.new(1, 1, 10, 5)
	_row(page, "DEV_ENEMY_COUNT").add_child(_enemy_count)
	var actions := _flow(page)
	_button(actions, "DEV_ENEMY_SUMMON", summon)
	_button(actions, "DEV_ENEMY_REMOVE", remove_enemies)
	_switch(page, "DEV_ENEMY_OFF", set_enemies_off)


func _build_materials(page: VBoxContainer) -> void:
	_material_ids = tools.material_ids()
	_material = _choice(_row(page, "DEV_MATERIAL"))
	for id in _material_ids:
		_material.add_item(LootConfig.material_key(id))
	var actions := _flow(page)
	for amount: int in [1, 10, 100]:
		var b := _button(actions, "DEV_MATERIAL_ADD", add_material.bind(amount))
		b.text = tr("DEV_MATERIAL_ADD") % amount
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_buttons["DEV_MATERIAL_ADD_%d" % amount] = b
	var more := _flow(page)
	_button(more, "DEV_MATERIAL_REGROW", regrow_spots)
	_button(more, "DEV_MATERIAL_CLEAR", clear_materials)


func _build_world(page: VBoxContainer) -> void:
	var actions := _flow(page)
	_button(actions, "DEV_WORLD_SHRINES", discover_shrines)
	_button(actions, "DEV_WORLD_REVEAL", reveal_map)
	var label := Label.new()
	label.text = "DEV_WORLD_TELEPORT"
	page.add_child(label)
	var places := _flow(page)
	for id in tools.biome_ids():
		_button(places, BIOME_KEYS.get(id, id), teleport_to_biome.bind(id))
	_button(places, "DEV_WORLD_START", teleport_to_start)
	_button(places, "DEV_WORLD_ENCHANTER", teleport_to_enchanter)
	_button(places, "DEV_WORLD_HARBOR", teleport_to_harbor)
	var sea_label := Label.new()
	sea_label.text = "DEV_SEA_SUMMON"
	page.add_child(sea_label)
	var foes := _flow(page)
	for type in tools.sea_types():
		_button(foes, type.name_key, summon_at_sea.bind(type))


# --- opening ---

func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	show()
	_message.text = ""
	var lvl := tools.world.level.level
	_item_level.set_value(lvl)
	_enemy_level.set_value(lvl)
	_refresh_character()
	show_tab(tab)


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func show_tab(i: int) -> void:
	if i != tab:
		_message.text = ""
	tab = clampi(i, 0, TABS.size() - 1)
	for j in _pages.size():
		_pages[j].visible = j == tab
		_tabs[j].set_pressed_no_signal(j == tab)
	_tabs[tab].grab_focus()


func button(key: String) -> Button:
	return _buttons.get(key)


func message() -> String:
	return _message.text


# --- actions ---

func create_item() -> void:
	var loot := tools.world.loot_config
	var legend: Legend = null
	if _legend.selected > 0:
		legend = loot.legends[_legend.selected - 1]
	var item := tools.create_item(loot.bases[_base.selected], loot.rarities[_rarity.selected], _item_level.value, legend)
	if item:
		_say(tr("DEV_ITEM_CREATED") % item.display_name(), item.rarity.color)
	else:
		_say(tr("LOOT_BAG_FULL"), BAD)


func random_items() -> void:
	_say_count(tools.random_items(5, _item_level.value), 5)


func all_legends() -> void:
	_say_count(tools.all_legends(_item_level.value), tools.world.loot_config.legends.size())


## A random enchant found, as if an enemy left it (a copy raises its level).
func find_enchant() -> void:
	var loot := tools.world.loot_config
	var e: Enchant = loot.enchants[tools.rng.randi() % loot.enchants.size()]
	tools.world.find_enchant(e)
	_say("%s %s" % [tr(e.name_key), Enchant.roman(tools.world.inventory.enchant_level(e.id))], GOOD)


## Every enchant into the collection at level V.
func all_enchants() -> void:
	_say(tr("DEV_ENCHANTS_ADDED") % tools.all_enchants(Enchant.MAX_LEVEL), GOOD)


func _say_count(added: int, wanted: int) -> void:
	if added < wanted:
		_say(tr("DEV_ITEMS_ADDED_FULL") % added, BAD)
	else:
		_say(tr("DEV_ITEMS_ADDED") % added, GOOD)


func empty_bag() -> void:
	_say(tr("DEV_ITEM_EMPTIED") % tools.empty_bag(), GOOD)


func set_item_choice(base_id: String, rarity_id: String, legend_id := "", level := 1) -> void:
	var loot := tools.world.loot_config
	_base.select(maxi(0, loot.bases.find(loot.base(base_id))))
	_rarity.select(maxi(0, loot.rarities.find(loot.rarity(rarity_id))))
	_legend.select(loot.legends.find(loot.legend(legend_id)) + 1 if legend_id != "" else 0)
	_item_level.set_value(level)


func _on_char_level(value: int) -> void:
	tools.set_level(value)
	_refresh_character()
	_say(tr("DEV_CHAR_LEVEL_SET") % value, GOOD)


func set_character_level(value: int) -> void:
	_char_level.set_value(value, true)


func add_xp(amount: int) -> void:
	tools.add_xp(amount)
	_refresh_character()
	_say(tr("COMBAT_XP") % amount, GOOD)


func heal() -> void:
	tools.heal()
	_say(tr("DEV_CHAR_HEALED"), GOOD)


func _refresh_character() -> void:
	var lvl := tools.world.level
	_char_level.set_value(lvl.level)
	_char_info.text = tr("DEV_CHAR_INFO") % [lvl.level, lvl.xp, lvl.xp_to_next()]


func set_enemy_choice(type_id: String, level: int, count: int) -> void:
	var types := tools.enemy_types()
	for i in types.size():
		if types[i].id == type_id:
			_enemy.select(i)
	_enemy_level.set_value(level)
	_enemy_count.set_value(count)


func summon() -> void:
	var types := tools.enemy_types()
	if types.is_empty():
		return
	var type := types[_enemy.selected]
	var list := tools.summon(type, _enemy_level.value, _enemy_count.value)
	_say(tr("DEV_ENEMY_SUMMONED") % [list.size(), tr(type.name_key)], GOOD)


func remove_enemies() -> void:
	tools.remove_enemies()
	_say(tr("DEV_ENEMY_REMOVED"), GOOD)


func set_enemies_off(on: bool) -> void:
	tools.set_enemies_off(on)


func add_material(amount: int) -> void:
	var id := _material_ids[_material.selected]
	tools.add_material(id, amount)
	_say(tr("GATHER_GAINED") % [amount, tr(LootConfig.material_key(id))], GOOD)


func select_material(id: String) -> void:
	_material.select(maxi(0, _material_ids.find(id)))


func regrow_spots() -> void:
	tools.regrow_spots()
	_say(tr("DEV_MATERIAL_REGROWN"), GOOD)


func clear_materials() -> void:
	tools.clear_materials()
	_say(tr("DEV_MATERIAL_CLEARED"), GOOD)


func discover_shrines() -> void:
	_say(tr("DEV_WORLD_SHRINES_FOUND") % tools.discover_shrines(), GOOD)


func reveal_map() -> void:
	tools.reveal_map()
	_say(tr("DEV_WORLD_REVEALED"), GOOD)


func teleport_to_biome(id: String) -> void:
	if not tools.teleport_to_biome(id):
		_say(tr("DEV_WORLD_NO_BIOME"), BAD)


func teleport_to_start() -> void:
	tools.teleport_to_start()


func teleport_to_enchanter() -> void:
	if not tools.teleport_to_enchanter():
		_say(tr("DEV_WORLD_NO_ENCHANTER"), BAD)


func teleport_to_harbor() -> void:
	if not tools.teleport_to_harbor():
		_say(tr("DEV_WORLD_NO_HARBOR"), BAD)


## A sea enemy at the character's level in front of the ship.
func summon_at_sea(type: EnemyType) -> void:
	if tools.summon_at_sea(type, tools.world.level.level):
		_say(tr("DEV_ENEMY_SUMMONED") % [1, tr(type.name_key)], GOOD)
	else:
		_say(tr("DEV_SEA_NOT_SAILING"), BAD)


func open_enchanter() -> void:
	tools.open_enchanter()


# --- building blocks ---

func _say(text: String, color: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)


func _row(page: VBoxContainer, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	var label := Label.new()
	label.text = key
	label.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	row.add_child(label)
	return row


func _choice(row: HBoxContainer) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(320, ROW_HEIGHT)
	o.fit_to_longest_item = false
	row.add_child(o)
	return o


func _flow(page: VBoxContainer) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	page.add_child(flow)
	return flow


func _hint(page: VBoxContainer, key: String) -> void:
	var label := Label.new()
	label.text = key
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", MUTED)
	page.add_child(label)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	parent.add_child(b)
	_buttons[text] = b
	return b


func _switch(page: VBoxContainer, key: String, action: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = key
	c.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	c.toggled.connect(action)
	page.add_child(c)
	_buttons[key] = c
	return c


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
