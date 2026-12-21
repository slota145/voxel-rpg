class_name EnchantCard
extends VBoxContainer
## What an enchant (or a set bonus) is: its picture, name and level, what it does, and one thing to do with it
## (put it in, take it out, raise its level). The screen pins what was chosen last (pin) and shows what is
## pointed at for a moment (preview); when the pointer leaves, the pinned one comes back (unpreview).

## The action button was pressed (the screen knows what it does from what it pinned).
signal acted

var icon: EnchantTile
var text: RichTextLabel
var action: Button
var _pinned := Callable()
var _previewing := false


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	icon = EnchantTile.new(64.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.focus_mode = Control.FOCUS_NONE
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(icon)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_font_size_override("bold_font_size", 24)
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(text)
	action = Button.new()
	action.custom_minimum_size = Vector2(0, 60)
	action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	action.pressed.connect(func() -> void: acted.emit())
	add_child(action)
	clear()


## Fills the card: an enchant (or set bonus, or nothing) for the picture, BBCode text, and the action's text
## ("" hides it).
func fill(enchant: Enchant, bonus: EnchantSet, level: int, known: bool, bbcode: String, action_text := "",
		action_on := true) -> void:
	show()
	icon.visible = enchant != null or bonus != null
	icon.enchant = enchant
	icon.set_bonus = bonus
	icon.level = level
	icon.known = known
	icon.queue_redraw()
	text.text = bbcode
	action.visible = not action_text.is_empty()
	action.text = action_text
	action.disabled = not action_on


## Only a line of text (a hint), no picture or action.
func hint(bbcode: String) -> void:
	fill(null, null, 0, true, bbcode)


func clear() -> void:
	hide()
	_pinned = Callable()


## Shows something and keeps it: `filler` fills the card (and fills it again after a preview).
func pin(filler: Callable) -> void:
	_pinned = filler
	_previewing = false
	filler.call()


## Shows something for as long as it is pointed at.
func preview(filler: Callable) -> void:
	_previewing = true
	filler.call()


## The pointer left: back to what was pinned (or nothing).
func unpreview() -> void:
	if not _previewing:
		return
	_previewing = false
	if _pinned.is_valid():
		_pinned.call()
	else:
		hide()


## Fills the pinned thing again (after a change).
func refill() -> void:
	if _pinned.is_valid():
		_pinned.call()
