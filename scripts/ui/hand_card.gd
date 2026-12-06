class_name HandCard
extends Button

const CardArtScript = preload("res://scripts/ui/card_art.gd")
const CardEffectCues = preload("res://scripts/ui/card_effect_cues.gd")
const CARD_FONT = preload("res://assets/third_party/noto_sans_sc/NotoSansSC-Variable.ttf")
const ICON_SHADER = preload("res://shaders/card_icon.gdshader")
const CATEGORY_COLORS := {
	"attack": Color("d57d70"), "defense": Color("9ebbd9"),
	"奇异": Color("baa0cd"), "skill": Color("83b9ae"),
	"response": Color("9ebbd9"), "equipment": Color("d3b578")
}
const SUIT_COLORS := {"hearts": Color("f0938d"), "diamonds": Color("eac38d"), "clubs": Color("b9d5b3"), "spades": Color("d5dce6")}
const CARD_STOCK := Color("30231d")
const CARD_EDGE := Color("957150")
const CARD_FOCUS := Color("f8d29b")
const FALLBACK_ICONS := {
	"impact": "move", "element": "zap", "guard": "shield",
	"heal": "heart", "move": "move", "coin": "coins", "draw": "scroll-text"
}

static var cue_index := CardEffectCues.build_card_index()

var resting_rotation: float = 0.0
var selected: bool = false
var reduced_motion: bool = false
var pose_tween: Tween
var definition_data: Dictionary = {}
var identity_text: String = ""
var cost_text: String = ""
var target_text: String = ""
var is_reserved: bool = false
var text_scale: float = 1.0
var detailed: bool = false


func _ready() -> void:
	mouse_entered.connect(_refresh_pose)
	mouse_exited.connect(_refresh_pose)
	focus_entered.connect(_refresh_pose)
	focus_exited.connect(_refresh_pose)
	if detailed:
		(get_node("CardContent") as VBoxContainer).minimum_size_changed.connect(_fit_details)
		_fit_details.call_deferred()


func _fit_details() -> void:
	var content := get_node("CardContent") as VBoxContainer
	custom_minimum_size.y = maxf(430, content.get_combined_minimum_size().y + 16)


func set_pose(angle: float, is_selected: bool, motion_reduced: bool) -> void:
	resting_rotation = angle
	selected = is_selected
	reduced_motion = motion_reduced
	pivot_offset = custom_minimum_size * 0.5
	var normal := get_theme_stylebox("normal") as StyleBoxFlat
	normal.border_color = CARD_FOCUS if selected else CARD_EDGE
	normal.set_border_width_all(2 if selected else 1)
	_refresh_pose(true)


func _refresh_pose(immediate: bool = false) -> void:
	if pose_tween != null and pose_tween.is_running():
		pose_tween.kill()
	var raised: bool = selected or is_hovered() or has_focus()
	var target_scale: Vector2 = Vector2.ONE * (1.035 if raised and not disabled else 1.0)
	var target_rotation: float = 0.0 if raised else resting_rotation
	z_index = 3 if raised else 0
	if immediate or reduced_motion:
		scale = target_scale
		rotation = target_rotation
		return
	pose_tween = create_tween().set_parallel(true)
	pose_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	pose_tween.tween_property(self, "scale", target_scale, 0.18)
	pose_tween.tween_property(self, "rotation", target_rotation, 0.18)


func configure(definition: Dictionary, identity: String, cost: String, range_text: String, reserved: bool, ui_scale: float, expanded: bool = false) -> void:
	definition_data = definition
	identity_text = identity
	cost_text = cost
	target_text = range_text
	is_reserved = reserved
	text_scale = ui_scale
	detailed = expanded
	custom_minimum_size = Vector2(320, 430) if detailed else Vector2(144, lerpf(166, 190, clampf((text_scale - 1.0) / 0.35, 0.0, 1.0)))
	clip_contents = true
	clip_text = true
	autowrap_mode = TextServer.AUTOWRAP_OFF
	# Accessible button text remains available without being drawn twice.
	var category := String(definition.get("category", "skill"))
	var accent: Color = CATEGORY_COLORS.get(category, Color("aebccc")) as Color
	for state_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = CARD_STOCK
		style.border_color = CARD_EDGE
		match state_name:
			"hover":
				style.bg_color = Color("49352a")
				style.border_color = CARD_FOCUS
			"pressed":
				style.bg_color = Color("251a16")
				style.border_color = CARD_FOCUS
			"disabled":
				style.border_color = Color("6e5c4b")
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.border_color = CARD_FOCUS
		style.set_border_width_all(2 if state_name == "focus" else 1)
		style.set_corner_radius_all(7)
		style.set_content_margin_all(0)
		add_theme_stylebox_override(state_name, style)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		add_theme_color_override(color_name, Color.TRANSPARENT)
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 7
	content.offset_top = 7
	content.offset_right = -7
	content.offset_bottom = -8
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 2 if not detailed else 6)
	add_child(content)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 3)
	content.add_child(header)
	var cost_data: Dictionary = definition.get("cost", {}) as Dictionary
	for resource: String in ["stamina", "mana"]:
		var icon := TextureRect.new()
		icon.texture = load("res://assets/third_party/lucide/%s.svg" % ("swords" if resource == "stamina" else "zap")) as Texture2D
		icon.custom_minimum_size = Vector2(13, 13) if not detailed else Vector2(18, 18)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.material = _icon_material(Color("e7bb86") if resource == "stamina" else Color("9dbde3"))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(icon)
		header.add_child(_label(str(int(cost_data.get(resource, 0))), 12, Color("f0e8d9")))
	var badge := _label(identity if not identity.is_empty() else "", 14, SUIT_COLORS.get(String(definition.get("suit", "none")), Color("d4dbe2")) as Color)
	badge.name = "Identity"
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(badge)
	var title_plate := PanelContainer.new()
	title_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("e7cb9f")
	paper.border_color = Color("a88356")
	paper.border_width_bottom = 1
	paper.corner_radius_top_left = 3
	paper.corner_radius_top_right = 3
	paper.content_margin_left = 4
	paper.content_margin_right = 4
	title_plate.add_theme_stylebox_override("panel", paper)
	content.add_child(title_plate)
	var title := _label(String(definition.get("name", "未知卡牌")), 15, Color("2b1d17"))
	title.name = "CardTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.max_lines_visible = 2
	title_plate.add_child(title)
	var illustration := PanelContainer.new()
	illustration.name = "Illustration"
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	illustration.custom_minimum_size.y = 150 if detailed else 36
	illustration.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var field := StyleBoxFlat.new()
	field.bg_color = Color("1a1716").lerp(accent, 0.12)
	field.border_color = CARD_EDGE.darkened(0.35)
	field.border_width_bottom = 1
	field.corner_radius_bottom_left = 3
	field.corner_radius_bottom_right = 3
	field.set_content_margin_all(2)
	illustration.add_theme_stylebox_override("panel", field)
	content.add_child(illustration)
	var art := TextureRect.new()
	art.name = "CardArt"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = CardArtScript.for_definition(definition)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if art.texture == null:
		var family := CardEffectCues.family_for(definition, cue_index)
		var fallback := "sparkles"
		if category == "attack" or family == "weapon":
			fallback = "swords"
		elif category == "defense" or family == "armor":
			fallback = "shield"
		var icon_name := String(FALLBACK_ICONS.get(family, fallback))
		art.texture = load("res://assets/third_party/lucide/%s.svg" % icon_name) as Texture2D
		art.material = _icon_material(accent.lightened(0.12))
		field.set_content_margin_all(12 if not detailed else 45)
	illustration.add_child(art)
	var type_label := _label(_category_name(category), 10, accent)
	type_label.name = "CardCategory"
	type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_label.visible = detailed
	content.add_child(type_label)
	var description := _label(String(definition.get("description", definition.get("source_text", ""))), 11, Color("eee4d4"))
	description.name = "CardEffect"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if detailed else TextServer.OVERRUN_TRIM_ELLIPSIS
	description.max_lines_visible = -1 if detailed else 1
	if detailed:
		var localized_effect := String(TranslationServer.translate(description.text))
		var effect_font := description.get_theme_font("font")
		description.custom_minimum_size.y = effect_font.get_multiline_string_size(localized_effect, HORIZONTAL_ALIGNMENT_LEFT, 294, description.get_theme_font_size("font_size")).y + 4
	content.add_child(description)
	var footer := _label(("保留" + " · " if reserved else "") + ("" if detailed else _category_name(category) + " · ") + range_text, 10, accent.lightened(0.18))
	footer.name = "CardRange"
	footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(footer)


func _make_custom_tooltip(_for_text: String) -> Object:
	var preview := HandCard.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.focus_mode = Control.FOCUS_NONE
	preview.configure(definition_data, identity_text, cost_text, target_text, is_reserved, text_scale, true)
	preview.add_theme_font_override("font", get_theme_font("font"))
	return preview


func _label(value: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var factor := 1.28 if detailed else 1.0
	result.add_theme_font_size_override("font_size", int(round(font_size * factor * text_scale)))
	result.add_theme_color_override("font_color", color)
	var card_font := FontVariation.new()
	card_font.base_font = CARD_FONT
	card_font.variation_opentype = {0x77676874: 650.0 if font_size >= 14 else 500.0}
	card_font.variation_embolden = 0.25
	result.add_theme_font_override("font", card_font)
	return result


func _icon_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ICON_SHADER
	material.set_shader_parameter("ink", color)
	return material


func _category_name(category: String) -> String:
	return {"attack": "攻击", "defense": "防御牌", "奇异": "奇异牌", "skill": "技能", "response": "响应", "equipment": "装备"}.get(category, "卡牌") as String
