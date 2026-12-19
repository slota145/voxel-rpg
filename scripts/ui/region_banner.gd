class_name RegionBanner
extends VBoxContainer
## The name and levels of a region, shown for a few seconds at the top of the screen when the player enters it
## (and other short news, like a discovered shrine).

const FADE_IN := 0.5
const HOLD := 3.0
const FADE_OUT := 1.0

var _name: Label
var _levels: Label
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	_name = Label.new()
	_name.theme_type_variation = &"HeaderLabel"
	_name.add_theme_font_size_override("font_size", 52)
	_name.add_theme_constant_override("outline_size", 10)
	_name.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.16, 0.85))
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_name)
	_levels = Label.new()
	_levels.add_theme_constant_override("outline_size", 8)
	_levels.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.16, 0.85))
	_levels.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_levels.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_levels)
	modulate.a = 0.0


## Shows a region's name and levels, then fades out.
func show_region(region: WorldRegions.Region) -> void:
	show_message(region.display_name(), tr("REGION_LEVELS") % [region.level_min, region.level_max])


## Shows any title and line under it (already translated), then fades out.
func show_message(title: String, subtitle: String) -> void:
	_name.text = title
	_levels.text = subtitle
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_IN)
	_tween.tween_interval(HOLD)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT)


func shown_text() -> String:
	return _name.text
