class_name InventoryScreen
extends Control
## The bag (GDD 8, 9): what the character wears (8 places) and its numbers on the left, the bag (30 places)
## in the middle, the chosen item's details, its enchant slots and what can be done with it on the right.
## Other tabs list the materials from salvaged items, the enchant collection and the legend book (legends ever
## found). Opening it pauses the game (like the map). Built and drawn in code.
## At the enchanter (open(true)) enchants can be put into item slots for materials and essence, taken out, and
## raised a level on the enchants tab; elsewhere the slots only show what is in them.
## Tapping a chosen item again wears it (from the bag) or takes it off (from the worn places).

signal closed

const BACKGROUND := Color(0.07, 0.09, 0.16, 0.96)
const CELL := 76.0
const COLUMNS := 6
const GOOD := Color(0.5, 0.9, 0.45)
const BAD := Color(1.0, 0.45, 0.35)
const MUTED := Color(0.65, 0.7, 0.82)
const LEGEND_TEXT := Color(1.0, 0.7, 0.3)
const ENCHANT_TEXT := Color(0.6, 0.8, 1.0)
## Order of the worn places on screen (two columns).
const SLOT_ORDER: Array[ItemBase.Slot] = [ItemBase.Slot.WEAPON, ItemBase.Slot.OFFHAND, ItemBase.Slot.HEAD,
	ItemBase.Slot.CHEST, ItemBase.Slot.HANDS, ItemBase.Slot.FEET, ItemBase.Slot.AMULET, ItemBase.Slot.RING]
## What an empty worn place shows (faded).
const SLOT_KIND := {ItemBase.Slot.WEAPON: "sword", ItemBase.Slot.OFFHAND: "shield", ItemBase.Slot.HEAD: "helmet",
	ItemBase.Slot.CHEST: "plate", ItemBase.Slot.HANDS: "gloves", ItemBase.Slot.FEET: "boots",
	ItemBase.Slot.AMULET: "amulet", ItemBase.Slot.RING: "ring"}
const SLOT_KEYS := ["SLOT_WEAPON", "SLOT_OFFHAND", "SLOT_HEAD", "SLOT_CHEST", "SLOT_HANDS", "SLOT_FEET",
	"SLOT_AMULET", "SLOT_RING"]

var inventory: Inventory
var combat: CombatConfig
var level: CharacterLevel
## Chosen bag place, or -1; chosen worn place (ItemBase.Slot), or -1.
var selected_bag := -1
var selected_slot := -1

var _slot_cells: Dictionary = {}  # slot -> Cell
var _bag_cells: Array[Cell] = []
var _stats: RichTextLabel
var _details: RichTextLabel
var _message: Label
var _count: Label
var _equip: Button
var _offhand: Button
var _unequip: Button
var _salvage: Button
var _salvage_common: Button
var _close: Button
var _items_tab: Button
var _materials_tab: Button
var _enchants_tab: Button
var _legends_tab: Button
var _title: Label
var _items_page: Control
var _materials_page: Control
var _materials_list: GridContainer
var _enchants_page: HBoxContainer
var _enchants_list: VBoxContainer
## What the enchant pointed at or chosen on the collection tab is (and its Upgrade).
var _collection_card: EnchantCard
var _collection_pick := ""
var _legends_page: ScrollContainer
var _legends_list: RichTextLabel
## The chosen item's enchant slots (a square each) and, for the slot being filled, the enchants to choose.
var _slots_row: HFlowContainer
var _details_scroll: ScrollContainer
var _choices_row: HFlowContainer
## What the enchant pointed at or chosen on the items tab is, and what can be done with it.
var _card: EnchantCard
## Enchants worn (their chance) and woken set bonuses, under the character's numbers.
var _stats_icons: HFlowContainer
## Enchant slot being filled, or -1; the enchant chosen to go there ("" none).
var picking := -1
var _choice := ""
## What the items card's action does: "put", "take" or "".
var _card_mode := ""
## Opened at the enchanter: slots can be filled (for a price) and enchants raised.
var at_enchanter := false
var _confirm_salvage := false
var _enchant_message := ""


## One place in the bag or on the character: an item picture with a frame in its rarity colour.
class Cell:
	extends Button
	var item: Item
	var config: LootConfig
	var empty_kind := ""
	var chosen := false

	func _init() -> void:
		custom_minimum_size = Vector2(CELL, CELL)
		focus_mode = Control.FOCUS_ALL
		var none := StyleBoxEmpty.new()
		for style in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(style, none)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.13, 0.16, 0.26) if not is_hovered() else Color(0.18, 0.22, 0.34))
		var frame := Color(0.25, 0.29, 0.4)
		if item:
			frame = item.rarity.color
			draw_rect(r.grow(-3), Color(item.rarity.color, 0.12))
			ItemIcons.draw(self, item.base.kind, r.grow(-8), ItemModels.main_color(item, config),
				item.legend.color if item.legend else ItemModels.second_color(item, config), item.is_two_handed())
			var font := get_theme_default_font()
			var text := str(item.level)
			draw_string_outline(font, Vector2(6, size.y - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, ItemIcons.OUTLINE)
			draw_string(font, Vector2(6, size.y - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		elif not empty_kind.is_empty():
			ItemIcons.draw(self, empty_kind, r.grow(-14), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.12))
		draw_rect(r.grow(-1), frame, false, 3.0 if item else 2.0)
		if chosen:
			draw_rect(r.grow(-1), Color.WHITE, false, 4.0)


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

	# top bar: title, tabs, close
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	rows.add_child(bar)
	_title = Label.new()
	_title.text = "BAG_TITLE"
	_title.theme_type_variation = &"HeaderLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(_title)
	_items_tab = _button(bar, "BAG_TAB_ITEMS", show_page.bind(false))
	_materials_tab = _button(bar, "BAG_TAB_MATERIALS", show_page.bind(true))
	_enchants_tab = _button(bar, "BAG_TAB_ENCHANTS", show_enchants_page)
	_legends_tab = _button(bar, "BAG_TAB_LEGENDS", show_legends_page)
	_close = _button(bar, "BAG_CLOSE", close)

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(pages)
	_items_page = HBoxContainer.new()
	_items_page.add_theme_constant_override("separation", 18)
	_items_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(_items_page)
	_build_items_page()
	_materials_page = ScrollContainer.new()
	_materials_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(_materials_page)
	_materials_list = GridContainer.new()
	_materials_list.columns = 3
	_materials_list.add_theme_constant_override("h_separation", 28)
	_materials_list.add_theme_constant_override("v_separation", 10)
	_materials_page.add_child(_materials_list)
	_materials_page.hide()
	# the collection: sets of enchant squares on the left, what the chosen one is on the right
	_enchants_page = HBoxContainer.new()
	_enchants_page.add_theme_constant_override("separation", 18)
	_enchants_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(_enchants_page)
	var list_scroll := ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 1.6
	_enchants_page.add_child(list_scroll)
	_enchants_list = VBoxContainer.new()
	_enchants_list.add_theme_constant_override("separation", 10)
	_enchants_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(_enchants_list)
	var card_panel := PanelContainer.new()
	card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enchants_page.add_child(card_panel)
	var card_scroll := ScrollContainer.new()
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_panel.add_child(card_scroll)
	_collection_card = EnchantCard.new()
	_collection_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collection_card.acted.connect(_on_collection_act)
	card_scroll.add_child(_collection_card)
	_enchants_page.hide()
	_legends_page = ScrollContainer.new()
	_legends_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_legends_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(_legends_page)
	_legends_list = _rich(_legends_page)
	_legends_list.fit_content = true
	_legends_list.scroll_active = false
	_legends_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legends_page.hide()
	hide()


func _build_items_page() -> void:
	# worn places and the character's numbers
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	_items_page.add_child(left)
	var worn := GridContainer.new()
	worn.columns = 4
	worn.add_theme_constant_override("h_separation", 6)
	worn.add_theme_constant_override("v_separation", 6)
	left.add_child(worn)
	for slot in SLOT_ORDER:
		var cell := Cell.new()
		cell.empty_kind = SLOT_KIND[slot]
		cell.tooltip_text = SLOT_KEYS[slot]
		cell.pressed.connect(_on_slot_pressed.bind(slot))
		worn.add_child(cell)
		_slot_cells[slot] = cell
	_stats = _rich(left)
	_stats.custom_minimum_size = Vector2(4 * CELL + 18, 0)
	_stats.fit_content = true
	_stats.scroll_active = false
	_stats_icons = HFlowContainer.new()
	_stats_icons.add_theme_constant_override("h_separation", 6)
	_stats_icons.add_theme_constant_override("v_separation", 6)
	_stats_icons.custom_minimum_size = Vector2(4 * CELL + 18, 0)
	left.add_child(_stats_icons)

	# the bag
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 10)
	_items_page.add_child(middle)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	middle.add_child(grid)
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 12)
	middle.add_child(under)
	_count = Label.new()
	_count.theme_type_variation = &"MutedLabel"
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	under.add_child(_count)
	_salvage_common = _button(under, "BAG_SALVAGE_COMMON", salvage_common)
	_salvage_common.add_theme_font_size_override("font_size", 20)
	for i in 30:
		var cell := Cell.new()
		cell.pressed.connect(_on_bag_pressed.bind(i))
		grid.add_child(cell)
		_bag_cells.append(cell)

	# the chosen item
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_page.add_child(right)
	# the details, the enchant slots and the actions scroll together (narrow phone screens)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_details_scroll = scroll
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	_details = _rich(box)
	_details.fit_content = true
	_details.scroll_active = false
	_message = Label.new()
	_message.add_theme_color_override("font_color", BAD)
	_message.add_theme_font_size_override("font_size", 20)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message)
	_slots_row = HFlowContainer.new()
	_slots_row.add_theme_constant_override("h_separation", 8)
	_slots_row.add_theme_constant_override("v_separation", 8)
	box.add_child(_slots_row)
	_choices_row = HFlowContainer.new()
	_choices_row.add_theme_constant_override("h_separation", 8)
	_choices_row.add_theme_constant_override("v_separation", 8)
	box.add_child(_choices_row)
	_card = EnchantCard.new()
	_card.acted.connect(_on_card_act)
	box.add_child(_card)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	box.add_child(actions)
	_equip = _button(actions, "BAG_EQUIP", equip_selected.bind(false))
	_offhand = _button(actions, "BAG_EQUIP_OFFHAND", equip_selected.bind(true))
	_unequip = _button(actions, "BAG_UNEQUIP", unequip_selected)
	_salvage = _button(actions, "BAG_SALVAGE", salvage_selected)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 60)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _rich(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = false
	r.scroll_active = true
	r.add_theme_font_size_override("normal_font_size", 20)
	r.add_theme_font_size_override("bold_font_size", 26)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(r)
	return r


func setup(character_inventory: Inventory, combat_config: CombatConfig, character_level: CharacterLevel) -> void:
	inventory = character_inventory
	combat = combat_config
	level = character_level
	for cell: Cell in _slot_cells.values():
		cell.config = inventory.config
	for cell in _bag_cells:
		cell.config = inventory.config
	inventory.changed.connect(refresh)


func is_open() -> bool:
	return visible


## Opens the bag; at the enchanter (enchanter = true) enchants can be put in and raised.
func open(enchanter := false) -> void:
	if visible:
		return
	at_enchanter = enchanter
	_title.text = "ENCHANTER_TITLE" if enchanter else "BAG_TITLE"
	picking = -1
	_choice = ""
	_collection_pick = ""
	_collection_card.clear()
	show()
	show_page(false)
	selected_bag = -1
	selected_slot = -1
	_message.text = ""
	if inventory.item_count() > 0:
		select_bag(inventory.bag.find(inventory.bag.filter(func(i: Variant) -> bool: return i != null)[0]))
	else:
		select_slot(ItemBase.Slot.WEAPON)
	refresh()
	_close.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("inventory") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()


func show_page(materials: bool) -> void:
	_set_page(1 if materials else 0)


## The enchant collection: every enchant found, its level and copies towards the next one.
func show_enchants_page() -> void:
	_set_page(2)


## The legend book: every legend, found ones with their effect, the rest as riddles.
func show_legends_page() -> void:
	_set_page(3)


func _set_page(page: int) -> void:
	_items_page.visible = page == 0
	_materials_page.visible = page == 1
	_enchants_page.visible = page == 2
	_legends_page.visible = page == 3
	_items_tab.disabled = page == 0
	_materials_tab.disabled = page == 1
	_enchants_tab.disabled = page == 2
	_legends_tab.disabled = page == 3
	if page == 1:
		_fill_materials()
	if page == 2:
		_fill_enchants()
	if page == 3:
		_fill_legends()


func select_bag(index: int) -> void:
	selected_bag = index
	selected_slot = -1
	picking = -1
	_choice = ""
	_card.clear()
	_confirm_salvage = false
	_message.text = ""
	refresh()


func select_slot(slot: int) -> void:
	selected_slot = slot
	selected_bag = -1
	picking = -1
	_choice = ""
	_card.clear()
	_confirm_salvage = false
	_message.text = ""
	refresh()


func _on_bag_pressed(index: int) -> void:
	if index == selected_bag and inventory.bag[index] != null:
		equip_selected(false)  # a second tap wears it
	else:
		select_bag(index)


func _on_slot_pressed(slot: int) -> void:
	if slot == selected_slot and inventory.worn(slot as ItemBase.Slot) != null:
		unequip_selected()
	else:
		select_slot(slot)


func selected_item() -> Item:
	if selected_bag >= 0:
		return inventory.bag[selected_bag]
	if selected_slot >= 0:
		return inventory.worn(selected_slot as ItemBase.Slot)
	return null


func equip_selected(to_offhand: bool) -> void:
	if selected_bag < 0:
		return
	var problem := inventory.equip_problem(selected_bag, level.level, to_offhand)
	if not problem.is_empty():
		_message.text = tr(problem) % inventory.bag[selected_bag].required_level() if problem == "EQUIP_LEVEL" else tr(problem)
		return
	var item: Item = inventory.bag[selected_bag]
	inventory.equip(selected_bag, level.level, to_offhand)
	# keep looking at the item that was put on
	for slot: int in inventory.equipped:
		if inventory.equipped[slot] == item:
			select_slot(slot)


func unequip_selected() -> void:
	if selected_slot < 0 or inventory.worn(selected_slot as ItemBase.Slot) == null:
		return
	var item := inventory.worn(selected_slot as ItemBase.Slot)
	if not inventory.unequip(selected_slot as ItemBase.Slot):
		_message.text = tr("EQUIP_BAG_FULL")
		return
	select_bag(inventory.bag.find(item))


## Salvages the chosen bag item; rare and better ones ask to press again.
func salvage_selected() -> void:
	if selected_bag < 0 or inventory.bag[selected_bag] == null:
		return
	var item: Item = inventory.bag[selected_bag]
	if inventory.config.rarities.find(item.rarity) >= 2 and not _confirm_salvage:
		_confirm_salvage = true
		_salvage.text = tr("BAG_SALVAGE_SURE")
		return
	var gained := inventory.salvage(selected_bag)
	_message.text = ""
	select_bag(-1)
	_details.text = _gained_text(gained)


func salvage_common() -> void:
	var before := inventory.materials.duplicate()
	var count := inventory.salvage_common()
	if count == 0:
		_message.text = tr("BAG_NO_COMMON")
		return
	var gained := {}
	for id: String in inventory.materials:
		var diff := int(inventory.materials[id]) - int(before.get(id, 0))
		if diff > 0:
			gained[id] = diff
	select_bag(-1)
	_details.text = _gained_text(gained)


func _gained_text(gained: Dictionary) -> String:
	var text := "[b]%s[/b]\n" % tr("BAG_SALVAGED")
	for id: String in gained:
		text += "[color=#%s]+%d %s[/color]\n" % [GOOD.to_html(false), gained[id], tr(LootConfig.material_key(id))]
	return text


func refresh() -> void:
	if inventory == null:
		return
	for slot: int in _slot_cells:
		var cell: Cell = _slot_cells[slot]
		cell.item = inventory.worn(slot as ItemBase.Slot)
		cell.chosen = slot == selected_slot
		cell.queue_redraw()
	for i in _bag_cells.size():
		var cell := _bag_cells[i]
		cell.item = inventory.bag[i] if i < inventory.bag.size() else null
		cell.chosen = i == selected_bag
		cell.queue_redraw()
	_count.text = tr("BAG_COUNT") % [inventory.item_count(), inventory.bag.size()]
	var stats := PlayerStats.compute(level.level, inventory, combat)
	_stats.text = _stats_text(stats)
	_fill_stats_icons(stats)
	var item := selected_item()
	_details.text = _item_text(item) if item else "[color=#%s]%s[/color]" % [MUTED.to_html(false),
		tr(SLOT_KEYS[selected_slot]) + "\n" + tr("BAG_EMPTY_SLOT") if selected_slot >= 0 else tr("BAG_PICK")]
	var in_bag := selected_bag >= 0 and item != null
	_equip.visible = in_bag
	_offhand.visible = in_bag and item.base.is_weapon() and not item.is_two_handed()
	_salvage.visible = in_bag
	_salvage.text = tr("BAG_SALVAGE")
	_unequip.visible = selected_slot >= 0 and item != null
	if picking >= 0:
		for b: Button in [_equip, _offhand, _salvage, _unequip]:
			b.visible = false
	_fill_slots(item)
	if _materials_page.visible:
		_fill_materials()
	if _enchants_page.visible:
		_fill_enchants()
	if _legends_page.visible:
		_fill_legends()


func _stats_text(s: PlayerStats) -> String:
	var lines: Array[String] = [
		"[b]%s[/b]" % tr("STATS_TITLE"),
		tr("STATS_DAMAGE") % roundi(s.weapon_damage),
		tr("STATS_SPEED") % roundi(s.attack_speed * 100.0),
		tr("STATS_HEALTH") % roundi(s.max_health),
		tr("STATS_STAMINA") % roundi(s.max_stamina),
		tr("STATS_ARMOR") % [roundi(s.armor), roundi(s.reduction(combat, level.level) * 100.0)],
	]
	if not s.enchants.is_empty() or not s.sets.is_empty():
		lines.append("\n[b]%s[/b]" % tr("STATS_ENCHANTS"))
	return "\n".join(lines)


## The enchants worn (a square each, its chance in the corner) and the woken set bonuses.
func _fill_stats_icons(s: PlayerStats) -> void:
	for child in _stats_icons.get_children():
		_stats_icons.remove_child(child)
		child.queue_free()
	for entry in s.sets:
		var es: EnchantSet = entry.set
		var tile := _tile(_stats_icons, 50.0, _fill_bonus_card.bind(_card, es))
		tile.set_bonus = es
		tile.pressed.connect(_card.pin.bind(_fill_bonus_card.bind(_card, es)))
	for entry in s.enchants:
		var e: Enchant = entry.enchant
		var tile := _tile(_stats_icons, 50.0, _fill_worn_card.bind(e, int(entry.level), float(entry.chance)))
		tile.enchant = e
		tile.level = int(entry.level)
		tile.caption = "%d%%" % roundi(float(entry.chance) * 100.0)
		tile.pressed.connect(_card.pin.bind(_fill_worn_card.bind(e, int(entry.level), float(entry.chance))))


func _item_text(item: Item) -> String:
	var t := "[b][color=#%s]%s[/color][/b]\n" % [item.rarity.color.to_html(false), item.display_name()]
	var kind := tr(SLOT_KEYS[item.base.slot])
	if item.base.is_weapon():
		kind = tr("ITEM_KIND_TWO_HANDED") if item.is_two_handed() else tr("ITEM_KIND_ONE_HANDED")
	t += "[color=#%s]%s · %s[/color]\n" % [MUTED.to_html(false), tr(item.rarity.name_key), kind]
	var level_color := BAD if item.required_level() > level.level else MUTED
	t += "[color=#%s]%s[/color]\n\n" % [level_color.to_html(false), tr("ITEM_LEVEL") % item.level]
	if item.base.is_weapon():
		t += tr("ITEM_DAMAGE") % roundi(item.damage(combat)) + "\n"
		t += tr("ITEM_SPEED") % roundi(item.base.speed * 100.0) + "\n"
	if item.base.armor > 0.0:
		t += tr("ITEM_ARMOR") % roundi(item.armor(combat)) + "\n"
	if item.base.health > 0.0:
		t += tr("ITEM_HEALTH") % roundi(item.health(combat)) + "\n"
	if item.base.stamina > 0.0:
		t += tr("ITEM_STAMINA") % roundi(item.stamina()) + "\n"
	if item.base.is_shield():
		t += tr("ITEM_BLOCK") % roundi((1.0 - item.base.block) * 100.0) + "\n"
	if item.legend and item.legend.enchant:
		var e := item.legend.enchant
		t += "\n[color=#%s]★ %s V[/color]\n[color=#%s]%s[/color]\n" % [LEGEND_TEXT.to_html(false), tr(e.name_key),
			MUTED.to_html(false), tr(e.description_key) % roundi(e.chance_at(Enchant.MAX_LEVEL) * 100.0)]
	for es in _full_sets(item):
		t += "\n[color=#%s]%s[/color]\n[color=#%s]%s[/color]\n" % [es.color.lightened(0.2).to_html(false),
			tr("ITEM_SET_BONUS") % tr(es.bonus_key), MUTED.to_html(false), tr(es.description_key)]
	if selected_bag >= 0:
		t += _comparison(item) + "\n"
	if item.slot_count() > 0:
		t += "\n[b]%s[/b]" % (tr("ITEM_SLOTS" if at_enchanter else "ITEM_SLOTS_VIEW") % item.slot_count())
	return t


## The sets whose bonus an item wakes (three different enchants of the set in its slots).
func _full_sets(item: Item) -> Array[EnchantSet]:
	var result: Array[EnchantSet] = []
	for es in inventory.config.sets:
		var ids := {}
		for id in item.enchants:
			var e := inventory.config.enchant(id) if id != "" else null
			if e and e.set_id == es.id:
				ids[id] = true
		if ids.size() >= PlayerStats.SET_SIZE and es.has_bonus():
			result.append(es)
	return result


## How the character's numbers would change after wearing the chosen bag item.
func _comparison(item: Item) -> String:
	var problem := inventory.equip_problem(selected_bag, 1 << 20)
	if not problem.is_empty():
		return ""
	var trial := Inventory.from_dict(inventory.config, inventory.to_dict())
	trial.equip(selected_bag, 1 << 20)
	var now := PlayerStats.compute(level.level, inventory, combat)
	var then := PlayerStats.compute(level.level, trial, combat)
	var parts: Array[String] = []
	parts.append(_diff("STATS_SHORT_DAMAGE", then.weapon_damage - now.weapon_damage))
	parts.append(_diff("STATS_SHORT_SPEED", (then.attack_speed - now.attack_speed) * 100.0))
	parts.append(_diff("STATS_SHORT_HEALTH", then.max_health - now.max_health))
	parts.append(_diff("STATS_SHORT_STAMINA", then.max_stamina - now.max_stamina))
	parts.append(_diff("STATS_SHORT_ARMOR", then.armor - now.armor))
	parts = parts.filter(func(p: String) -> bool: return not p.is_empty())
	var worn := inventory.worn(item.base.slot)
	var t := "\n[color=#%s]%s[/color]\n" % [MUTED.to_html(false),
		tr("BAG_INSTEAD") % worn.display_name() if worn else tr("BAG_AFTER")]
	t += ", ".join(parts) if not parts.is_empty() else "[color=#%s]%s[/color]" % [MUTED.to_html(false), tr("BAG_NO_CHANGE")]
	return t


func _diff(key: String, value: float) -> String:
	var v := roundi(value)
	if v == 0:
		return ""
	return "[color=#%s]%s %s%d[/color]" % [(GOOD if v > 0 else BAD).to_html(false), tr(key), "+" if v > 0 else "", v]


# --- enchants ---

## A square for each enchant slot of the chosen item; pressing one (at the enchanter) lists the enchants that
## can go there, as squares too. Pointing at any of them shows what it is on the card below.
func _fill_slots(item: Item) -> void:
	for row: Control in [_slots_row, _choices_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	if item == null:
		_card.clear()
		return
	for i in item.slot_count():
		var id := item.enchants[i]
		var e := inventory.config.enchant(id) if id != "" else null
		var tile := _tile(_slots_row, 72.0, _fill_slot_card.bind(i))
		tile.enchant = e
		tile.empty = e == null
		tile.can_fill = at_enchanter
		tile.level = inventory.enchant_level(id) if e else 0
		tile.toggle_mode = true
		tile.set_pressed_no_signal(i == picking)
		tile.pressed.connect(pick_slot.bind(i))
	if picking >= 0 and picking < item.slot_count():
		var any := false
		for e in inventory.config.enchants:
			if inventory.enchant_problem(item, picking, e.id).is_empty() and e.id != item.enchants[picking]:
				var cost := inventory.place_cost(item, e.id)
				var tile := _tile(_choices_row, 64.0, _fill_choice_card.bind(e.id))
				tile.enchant = e
				tile.level = inventory.enchant_level(e.id)
				tile.dim = not inventory.can_pay(cost)
				tile.chosen = e.id == _choice
				tile.pressed.connect(choose_enchant.bind(e.id))
				any = true
		if not any and item.enchants[picking] == "":
			var none := Label.new()
			none.text = "ENCHANT_NONE_FIT"
			none.theme_type_variation = &"MutedLabel"
			none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			none.custom_minimum_size = Vector2(260, 0)
			_choices_row.add_child(none)
	_card.refill()


## A square with an enchant picture in a row; pointing at it previews `filler` on its card.
func _tile(parent: Control, side: float, filler: Callable) -> EnchantTile:
	var tile := EnchantTile.new(side)
	var card := _collection_card if _enchants_page.is_ancestor_of(parent) else _card
	tile.pointed.connect(func(_t: EnchantTile) -> void: card.preview(filler))
	tile.left.connect(func(_t: EnchantTile) -> void: card.unpreview())
	parent.add_child(tile)
	return tile


## The card's text about an enchant: its name and level, set and what it fits, what it does (at its level, or
## at I when not found), and copies towards the next level.
func _enchant_bbcode(e: Enchant, lvl: int) -> String:
	var t := "[b][color=#%s]%s %s[/color][/b]\n" % [e.color.lightened(0.25).to_html(false), tr(e.name_key),
		Enchant.roman(lvl) if lvl > 0 else ""]
	var about: Array[String] = []
	if e.set_id != "":
		about.append(tr("SET_" + e.set_id.to_upper()))
	about.append(tr("ENCHANT_FITS_WEAPON" if e.fits == Enchant.Fits.WEAPON else "ENCHANT_FITS_ARMOR"))
	t += "[color=#%s]%s[/color]\n" % [MUTED.to_html(false), " · ".join(about)]
	t += tr(e.description_key) % roundi(e.chance_at(maxi(lvl, 1)) * 100.0)
	if lvl > 0:
		var copies := inventory.enchant_copies(e.id)
		t += "\n[color=#%s]%s[/color]" % [MUTED.to_html(false), tr("ENCHANTS_COPIES") % [copies.x, copies.y]
			if lvl < Enchant.MAX_LEVEL else tr("ENCHANTS_MAX")]
	return t


## The items card: an enchant slot of the chosen item (what is in it; at the enchanter it can be taken out).
func _fill_slot_card(slot: int) -> void:
	var item := selected_item()
	if item == null or slot >= item.slot_count():
		_card.clear()
		return
	var id := item.enchants[slot]
	var e := inventory.config.enchant(id) if id != "" else null
	_card_mode = ""
	if e == null:
		_card.hint("[color=#%s]%s[/color]" % [MUTED.to_html(false),
			tr("ENCHANT_CHOOSE") if at_enchanter and slot == picking else tr("ENCHANT_EMPTY_SLOT").capitalize()])
		return
	var take := at_enchanter and slot == picking
	if take:
		_card_mode = "take"
	_card.fill(e, null, inventory.enchant_level(id), true, _enchant_bbcode(e, inventory.enchant_level(id)),
		tr("ENCHANT_TAKE_OUT") if take else "")


## The items card: an enchant that can go into the slot being filled, with its price and Put in.
func _fill_choice_card(id: String) -> void:
	var item := selected_item()
	var e := inventory.config.enchant(id)
	if item == null or e == null:
		_card.clear()
		return
	var cost := inventory.place_cost(item, id)
	var lvl := inventory.enchant_level(id)
	_card_mode = "put"
	_card.fill(e, null, lvl, true, _enchant_bbcode(e, lvl) + "\n[color=#%s]%s[/color] %s" % [MUTED.to_html(false),
		tr("ENCHANT_PRICE"), _cost_rich(cost)], tr("ENCHANT_PUT"), inventory.can_pay(cost))


## The items card: an enchant worn, with its chance from everything worn.
func _fill_worn_card(e: Enchant, lvl: int, chance: float) -> void:
	_card_mode = ""
	_card.fill(e, null, lvl, true, _enchant_bbcode(e, lvl) + "\n[color=#%s]%s[/color]" % [GOOD.to_html(false),
		tr("ENCHANT_WORN_CHANCE") % roundi(chance * 100.0)])


## A card about a set bonus: its name and what it does.
func _fill_bonus_card(card: EnchantCard, es: EnchantSet) -> void:
	if card == _card:
		_card_mode = ""
	var found := 0
	for other in inventory.config.enchants:
		if other.set_id == es.id and inventory.enchant_level(other.id) > 0:
			found += 1
	card.fill(null, es, 0, true, "[b][color=#%s]%s[/color][/b]\n[color=#%s]%s · %s[/color]\n%s\n[color=#%s]%s[/color]" % [
		es.color.lightened(0.25).to_html(false), tr(es.bonus_key), MUTED.to_html(false), tr(es.name_key),
		tr("SET_FOUND") % found, tr(es.description_key), MUTED.to_html(false), tr("SETS_HOW")])


func _on_card_act() -> void:
	match _card_mode:
		"put":
			put_enchant(_choice)
		"take":
			take_out_enchant()


## Chooses an enchant slot of the chosen item to fill (again: closes the choice). Only at the enchanter.
func pick_slot(slot: int) -> void:
	_choice = ""
	if not at_enchanter:
		picking = -1
		refresh()
		_card.pin(_fill_slot_card.bind(slot))
		_message.text = tr("ENCHANT_AT_ENCHANTER")
		return
	_message.text = ""
	picking = -1 if picking == slot else slot
	refresh()
	if picking >= 0:
		_card.pin(_fill_slot_card.bind(slot))
		_scroll_to_choices()
	else:
		_card.clear()


## Chooses an enchant to go into the slot being filled: the card shows it with its price and Put in.
func choose_enchant(id: String) -> void:
	if picking < 0:
		return
	_choice = id
	_message.text = ""
	refresh()
	_card.pin(_fill_choice_card.bind(id))
	_scroll_to_choices()


## Scrolls the item panel down to the enchants to choose from (they sit under the details).
func _scroll_to_choices() -> void:
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(_details_scroll):
		_details_scroll.scroll_vertical = int(_details_scroll.get_v_scroll_bar().max_value)


## Puts an enchant from the collection into the slot being filled, paying the enchanter.
func put_enchant(id: String) -> void:
	var item := selected_item()
	if item == null or not at_enchanter or picking < 0:
		return
	var slot := picking
	var problem := inventory.enchant_item(item, picking, id)
	if problem.is_empty():
		picking = -1
		_choice = ""
		Sfx.play(self, "shrine", null, -8.0)
	refresh()
	if problem.is_empty():
		_card.pin(_fill_slot_card.bind(slot))
	_message.text = tr(problem) if not problem.is_empty() else ""


func take_out_enchant() -> void:
	if not at_enchanter or picking < 0:
		return
	var slot := picking
	inventory.remove_enchant(selected_item(), picking)
	picking = -1
	_choice = ""
	refresh()
	_card.pin(_fill_slot_card.bind(slot))


## Raises an enchant one level for materials (at the enchanter).
func upgrade(id: String) -> void:
	if not at_enchanter:
		return
	var problem := inventory.upgrade_enchant(id)
	if problem.is_empty():
		Sfx.play(self, "level_up", null, -6.0)
	refresh()
	_enchant_message = tr(problem) if not problem.is_empty() else ""
	_fill_enchants()
	_collection_card.refill()
	_enchant_message = ""


## Shows what an enchant is on the collection card (and, at the enchanter, its Upgrade).
func inspect_enchant(id: String) -> void:
	_collection_card.pin(_fill_collection_card.bind(id))


func _fill_collection_card(id: String) -> void:
	var e := inventory.config.enchant(id)
	if e == null:
		_collection_card.clear()
		return
	_collection_pick = id
	var lvl := inventory.enchant_level(id)
	if lvl == 0:
		var t := "[b][color=#%s]%s[/color][/b]\n[color=#%s]%s[/color]" % [MUTED.to_html(false), tr("ENCHANT_UNKNOWN"),
			MUTED.to_html(false), tr(("SET_" + e.set_id.to_upper()) if e.set_id != "" else "ENCHANTS_OTHER")]
		_collection_card.fill(e, null, 0, false, t)
		return
	var t := _enchant_bbcode(e, lvl)
	var cost := inventory.upgrade_cost(id)
	var can_upgrade := at_enchanter and not cost.is_empty()
	if can_upgrade:
		t += "\n\n[color=#%s]%s[/color] %s" % [MUTED.to_html(false), tr("ENCHANTS_UPGRADE_COST") % Enchant.roman(lvl + 1),
			_cost_rich(cost)]
	elif not at_enchanter and lvl < Enchant.MAX_LEVEL:
		t += "\n\n[color=#%s]%s[/color]" % [MUTED.to_html(false), tr("ENCHANTS_UPGRADE_AT_ENCHANTER")]
	if not _enchant_message.is_empty():
		t += "\n[color=#%s]%s[/color]" % [BAD.to_html(false), _enchant_message]
	_collection_card.fill(e, null, lvl, true, t, tr("ENCHANTS_UPGRADE") if can_upgrade else "", inventory.can_pay(cost))


func _on_collection_act() -> void:
	if _collection_pick != "":
		upgrade(_collection_pick)


## The collection card (tests).
func collection_card() -> EnchantCard:
	return _collection_card


## The items card (tests).
func enchant_card() -> EnchantCard:
	return _card


## A price as text: "Iron ore ×3 · Uncommon essence ×1".
func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in cost:
		parts.append("%s ×%d" % [tr(LootConfig.material_key(id)), int(cost[id])])
	return " · ".join(parts)


## The same with what the character lacks in red (BBCode).
func _cost_rich(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for id: String in cost:
		var enough := int(inventory.materials.get(id, 0)) >= int(cost[id])
		parts.append("[color=#%s]%s ×%d[/color] [color=#%s](%d)[/color]" % [(GOOD if enough else BAD).to_html(false),
			tr(LootConfig.material_key(id)), int(cost[id]), MUTED.to_html(false), int(inventory.materials.get(id, 0))])
	return " · ".join(parts)


## The enchants tab: set by set, a header with the set bonus's square and a square for each of its enchants
## (found ones with their level and copies towards the next one, the rest as question marks); then the
## enchants of no set. Pointing at a square (or tapping it) shows what it is on the card on the right.
func _fill_enchants() -> void:
	for child in _enchants_list.get_children():
		_enchants_list.remove_child(child)
		child.queue_free()
	_line(_enchants_list, "[b]%s[/b]\n[color=#%s]%s · %s[/color]" % [tr("ENCHANTS_TITLE"), MUTED.to_html(false),
		tr("ENCHANTS_FOUND") % [inventory.enchants.size(), inventory.config.enchants.size()],
		tr("ENCHANTS_UPGRADE_HERE" if at_enchanter else "ENCHANTS_UPGRADE_AT_ENCHANTER")])
	var shown := {}
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 18)
	_enchants_list.add_child(grid)
	for es in inventory.config.sets:
		var members: Array[Enchant] = []
		for e in inventory.config.enchants:
			if e.set_id == es.id:
				members.append(e)
				shown[e] = true
		if members.is_empty():
			continue
		var found := members.filter(func(e: Enchant) -> bool: return inventory.enchant_level(e.id) > 0).size()
		# a set: its name, its bonus and how many found; the bonus's square, then its enchants' squares
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(box)
		var about := "%s · %d/%d" % [tr(es.bonus_key), found, members.size()] if es.has_bonus() \
			else tr("SET_HEADER_SOON") % ["", found]
		_line(box, "[color=#%s][b]%s[/b][/color]\n[color=#%s]%s[/color]" % [es.color.lightened(0.25).to_html(false),
			tr(es.name_key), MUTED.to_html(false), about])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		if es.has_bonus():
			var bonus := _tile(row, 60.0, _fill_bonus_card.bind(_collection_card, es))
			bonus.set_bonus = es
			bonus.dim = found < PlayerStats.SET_SIZE
			bonus.pressed.connect(_collection_card.pin.bind(_fill_bonus_card.bind(_collection_card, es)))
			bonus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(8, 0)
			row.add_child(gap)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(flow)
		_fill_collection_row(flow, members, 72.0)
	var rest: Array[Enchant] = []
	for e in inventory.config.enchants:
		if not shown.has(e):
			rest.append(e)
	if not rest.is_empty():
		_line(_enchants_list, "[color=#%s][b]%s[/b][/color]" % [MUTED.to_html(false), tr("ENCHANTS_OTHER")])
		var flow := HFlowContainer.new()
		_enchants_list.add_child(flow)
		_fill_collection_row(flow, rest, 72.0)
	if not _collection_card.visible:
		_collection_card.hint("[color=#%s]%s[/color]" % [MUTED.to_html(false), tr("ENCHANT_CARD_HINT")])


func _fill_collection_row(flow: HFlowContainer, enchants: Array[Enchant], side: float) -> void:
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	for e in enchants:
		var lvl := inventory.enchant_level(e.id)
		var tile := _tile(flow, side, _fill_collection_card.bind(e.id))
		tile.enchant = e
		tile.known = lvl > 0
		tile.level = lvl
		tile.chosen = e.id == _collection_pick and _collection_card.visible
		if lvl > 0 and lvl < Enchant.MAX_LEVEL:
			var copies := inventory.enchant_copies(e.id)
			tile.progress = float(copies.x) / maxf(1.0, float(copies.y))
		tile.pressed.connect(_pick_collection.bind(e.id))


func _pick_collection(id: String) -> void:
	_collection_pick = id
	inspect_enchant(id)
	for tile in _enchants_list.find_children("*", "EnchantTile", true, false):
		var t := tile as EnchantTile
		t.chosen = t.enchant != null and t.enchant.id == id and t.set_bonus == null
		t.queue_redraw()


## A block of BBCode text as tall as its lines.
func _line(parent: Control, text: String) -> RichTextLabel:
	var r := _rich(parent)
	r.fit_content = true
	r.scroll_active = false
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.text = text
	return r


## Everything the enchants tab says, as plain text, with the names and levels of its squares (tests).
func enchants_text() -> String:
	var t := ""
	for r in _enchants_list.find_children("*", "RichTextLabel", true, false):
		t += (r as RichTextLabel).get_parsed_text() + "\n"
	for tile in _enchants_list.find_children("*", "EnchantTile", true, false):
		t += (tile as EnchantTile).describe() + "\n"
	return t


func _fill_legends() -> void:
	var all := inventory.config.legends
	var t := "[b]%s[/b]\n[color=#%s]%s[/color]\n\n" % [tr("LEGENDS_TITLE"), MUTED.to_html(false),
		tr("LEGENDS_FOUND") % [inventory.legends_found.size(), all.size()]]
	for l in all:
		var kind := tr(l.base.name_key) if l.base else ""
		if not inventory.legends_found.has(l.id):
			t += "[color=#%s]? ? ?[/color]  [color=#%s]%s[/color]\n\n" % [MUTED.to_html(false), MUTED.to_html(false),
				tr("LEGENDS_UNKNOWN") % kind]
			continue
		t += "[color=#%s][b]★ %s[/b][/color]  [color=#%s]%s[/color]\n" % [LEGEND_TEXT.to_html(false), tr(l.name_key),
			MUTED.to_html(false), kind]
		if l.enchant:
			t += "[color=#%s]%s V[/color] – %s\n" % [l.enchant.color.lightened(0.2).to_html(false), tr(l.enchant.name_key),
				tr(l.enchant.description_key) % roundi(l.enchant.chance_at(Enchant.MAX_LEVEL) * 100.0)]
		t += "\n"
	_legends_list.text = t


func _fill_materials() -> void:
	for child in _materials_list.get_children():
		child.queue_free()
	var ids: Array = inventory.materials.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _material_order(a) < _material_order(b))
	if ids.is_empty():
		var none := Label.new()
		none.text = "BAG_NO_MATERIALS"
		none.theme_type_variation = &"MutedLabel"
		_materials_list.add_child(none)
		return
	for id: String in ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(28, 28)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = _material_color(id)
		row.add_child(swatch)
		var label := Label.new()
		label.text = "%s × %d" % [tr(LootConfig.material_key(id)), int(inventory.materials[id])]
		label.add_theme_font_size_override("font_size", 22)
		row.add_child(label)
		_materials_list.add_child(row)


## Materials by family and tier, essences last by rarity.
func _material_order(id: String) -> int:
	if id.begins_with("essence_"):
		return 1000 + inventory.config.rarities.find(inventory.config.rarity(id.trim_prefix("essence_")))
	var cut := id.rfind("_")
	return inventory.config.families.find(id.substr(0, cut)) * 100 + int(id.substr(cut + 1))


func _material_color(id: String) -> Color:
	if id.begins_with("essence_"):
		var rarity := inventory.config.rarity(id.trim_prefix("essence_"))
		return rarity.color if rarity else Color.WHITE
	var cut := id.rfind("_")
	return inventory.config.tier_color(id.substr(0, cut), int(id.substr(cut + 1)))


## Screen position of a bag place (tests and screenshots).
func bag_cell(index: int) -> Control:
	return _bag_cells[index]


func slot_cell(slot: ItemBase.Slot) -> Control:
	return _slot_cells[slot]
