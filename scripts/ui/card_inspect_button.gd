extends Button
## Compact list/market entries share the hand's full illustrated tooltip.

const CardScript = preload("res://scripts/ui/hand_card.gd")
var preview_definition: Dictionary = {}
var preview_identity: String = ""
var preview_range: String = ""
var preview_scale: float = 1.0


func set_card_preview(definition: Dictionary, identity: String, range_text: String, ui_scale: float) -> void:
	preview_definition = definition
	preview_identity = identity
	preview_range = range_text
	preview_scale = ui_scale
	icon = CardScript.CardArtScript.for_definition(definition)
	add_theme_constant_override("icon_max_width", 42)
	expand_icon = true


func _make_custom_tooltip(_for_text: String) -> Object:
	var preview: HandCard = CardScript.new() as HandCard
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.focus_mode = Control.FOCUS_NONE
	preview.configure(preview_definition, preview_identity, "", preview_range, false, preview_scale, true)
	return preview
