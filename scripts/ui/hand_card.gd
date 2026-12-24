class_name HandCard
extends Button

const CardArtScript = preload("res://scripts/ui/card_art.gd")
const CardEffectCues = preload("res://scripts/ui/card_effect_cues.gd")
const CARD_FONT = preload("res://assets/third_party/noto_sans_sc/NotoSansSC-Variable.ttf")
const ICON_SHADER = preload("res://shaders/card_icon.gdshader")
const CATEGORY_COLORS := {
	"attack": Color("e06c62"), "defense": Color("7eb3e0"),
	"奇异": Color("b98ee0"), "skill": Color("6fc4b4"),
	"response": Color("8cbbe6"), "equipment": Color("e0bc68")
}
const SUIT_COLORS := {"hearts": Color("f48b84"), "diamonds": Color("f0c27b"), "clubs": Color("a9d9a2"), "spades": Color("d5dce8")}
const CARD_STOCK := Color("171a22")
const CARD_EDGE := Color("b08a58")
const CARD_FOCUS := Color("ffe09e")
const FALLBACK_ICONS := {
	"impact": "move", "element": "zap", "guard": "shield",
	"heal": "heart", "move": "move", "coin": "coins", "draw": "scroll-text"
}

static var cue_index := CardEffectCues.build_card_index()

var resting_rotation: float = 0.0
var selected: bool = false
var reduced_motion: bool = false
var pose_tween: Tween
var spacing_tween: Tween
var home_x := 0.0


func arrange(shift: float, restore: bool) -> void:
	if spacing_tween != null:
		spacing_tween.kill()
	if reduced_motion:
		return
	if restore:
		_refresh_pose()
	var parent := get_parent() as HBoxContainer
	var spacing := parent.get_theme_constant("separation")
	var span := parent.get_child_count() * (size.x + spacing) - spacing
	home_x = maxf(0, (parent.size.x - span) * 0.5) + get_index() * (size.x + spacing)
	var x := clampf(home_x + shift, 0, maxf(0, parent.size.x - size.x))
	spacing_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	spacing_tween.tween_property(self, "position:x", x, 0.15)
var definition_data: Dictionary = {}
var identity_text: String = ""
var cost_text: String = ""
var target_text: String = ""
var is_reserved: bool = false
var text_scale: float = 1.0
var detailed: bool = false
var category_accent: Color = Color("aebccc")


func _ready() -> void:
	if not detailed and get_parent() is HBoxContainer:
		resized.connect(_refresh_pose.bind(true), CONNECT_DEFERRED)
	mouse_entered.connect(_refresh_pose)
	mouse_exited.connect(_refresh_pose)
	focus_entered.connect(_refresh_pose)
	focus_exited.connect(_refresh_pose)
	if detailed:
		(get_node("CardContent") as VBoxContainer).minimum_size_changed.connect(_fit_details)
		_fit_details.call_deferred()


func _fit_details() -> void:
	var content := get_node("CardContent") as VBoxContainer
	custom_minimum_size.y = maxf(430, content.get_combined_minimum_size().y + 18)


func set_pose(angle: float, is_selected: bool, motion_reduced: bool) -> void:
	resting_rotation = angle
	selected = is_selected
	reduced_motion = motion_reduced
	pivot_offset = Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y * 0.90)
	var normal := get_theme_stylebox("normal") as StyleBoxFlat
	if normal != null:
		normal.border_color = CARD_FOCUS if selected else (category_accent.lerp(CARD_EDGE, 0.45) if not disabled else Color("53473e"))
		normal.set_border_width_all(2 if selected else 1)
		normal.shadow_size = 14 if selected else 6
		normal.shadow_color = Color(category_accent.r, category_accent.g, category_accent.b, 0.48) if selected else Color(0.0, 0.0, 0.0, 0.48)
		normal.shadow_offset = Vector2(0, 0 if selected else 4)
	_refresh_pose(true)


func _refresh_pose(immediate: bool = false) -> void:
	if pose_tween != null and pose_tween.is_running():
		pose_tween.kill()
	var hovered: bool = is_hovered() or has_focus()
	var raised: bool = selected or hovered
	var active_lift: bool = raised and not disabled
	var arc := clampf(absf(resting_rotation) / deg_to_rad(2.4), 0, 1)
	var target_scale := Vector2.ONE * (1.0 if raised or reduced_motion or detailed else 0.97 - 0.045 * arc * arc)
	var target_rotation: float = 0.0 if raised or reduced_motion else resting_rotation
	pivot_offset = size * Vector2(0.5, 0.82)
	z_index = 6 if hovered else (4 if selected else 0)
	var normal := get_theme_stylebox("normal") as StyleBoxFlat
	if normal != null and not detailed:
		normal.shadow_size = 16 if active_lift else 6
		normal.shadow_color = Color(CARD_FOCUS.r, CARD_FOCUS.g, CARD_FOCUS.b, 0.34) if active_lift else Color(0.0, 0.0, 0.0, 0.48)
	if immediate or reduced_motion:
		scale = target_scale
		rotation = target_rotation
		return
	pose_tween = create_tween().set_parallel(true)
	pose_tween.set_trans(Tween.TRANS_BACK if active_lift else Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	pose_tween.tween_property(self, "scale", target_scale, 0.16 if active_lift else 0.14)
	pose_tween.tween_property(self, "rotation", target_rotation, 0.15)


func configure(definition: Dictionary, identity: String, cost: String, range_text: String, reserved: bool, ui_scale: float, expanded: bool = false) -> void:
	definition_data = definition
	identity_text = identity
	cost_text = cost
	target_text = range_text
	is_reserved = reserved
	text_scale = ui_scale
	detailed = expanded
	custom_minimum_size = Vector2(320, 430) if detailed else Vector2(154, lerpf(176, 196, clampf((text_scale - 1.0) / 0.35, 0.0, 1.0)))
	clip_contents = true
	clip_text = true
	autowrap_mode = TextServer.AUTOWRAP_OFF
	# Accessible button text remains available without being drawn twice.
	var category := String(definition.get("category", "skill"))
	var accent: Color = CATEGORY_COLORS.get(category, Color("aebccc")) as Color
	category_accent = accent
	var tinted_stock := CARD_STOCK.lerp(accent, 0.09)
	for state_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = tinted_stock
		style.border_color = accent.lerp(CARD_EDGE, 0.45)
		style.shadow_size = 12 if detailed else 6
		style.shadow_color = Color(accent.r, accent.g, accent.b, 0.32) if detailed else Color(0.0, 0.0, 0.0, 0.48)
		style.shadow_offset = Vector2(0, 4)
		match state_name:
			"hover":
				style.bg_color = tinted_stock.lightened(0.11)
				style.border_color = CARD_FOCUS
				style.shadow_size = 16
				style.shadow_color = Color(CARD_FOCUS.r, CARD_FOCUS.g, CARD_FOCUS.b, 0.35)
				style.shadow_offset = Vector2(0, 2)
			"pressed":
				style.bg_color = tinted_stock.darkened(0.16)
				style.border_color = CARD_FOCUS
			"disabled":
				style.bg_color = Color("1d1715")
				style.border_color = Color("52453c")
				style.shadow_size = 2
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.border_color = CARD_FOCUS
				style.shadow_size = 0
		style.set_border_width_all(2 if state_name in ["hover", "pressed", "focus"] or detailed else 1)
		style.set_corner_radius_all(9 if detailed else 8)
		style.set_content_margin_all(0)
		add_theme_stylebox_override(state_name, style)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		add_theme_color_override(color_name, Color.TRANSPARENT)
	var accent_strip := ColorRect.new()
	accent_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent_strip.color = accent
	accent_strip.anchor_right = 1.0
	accent_strip.offset_bottom = 4.0 if detailed else 4.0
	add_child(accent_strip)
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8 if detailed else 8
	content.offset_top = 8 if detailed else 6
	content.offset_right = -8 if detailed else -8
	content.offset_bottom = -8 if detailed else -6
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6 if detailed else 3)
	add_child(content)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 4 if detailed else 3)
	content.add_child(header)
	var cost_data: Dictionary = definition.get("cost", {}) as Dictionary
	for resource: String in ["stamina", "mana"]:
		var value := int(cost_data.get(resource, 0))
		var orb := PanelContainer.new()
		orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var orb_style := StyleBoxFlat.new()
		var res_color := Color("e7bb86") if resource == "stamina" else Color("8ec4f2")
		orb_style.bg_color = Color("171210").lerp(res_color, 0.18 if value > 0 else 0.05)
		orb_style.border_color = res_color if value > 0 else Color("54483f")
		orb_style.set_border_width_all(1)
		orb_style.set_corner_radius_all(6)
		orb_style.content_margin_left = 4 if detailed else 3
		orb_style.content_margin_right = 5 if detailed else 4
		orb_style.content_margin_top = 1
		orb_style.content_margin_bottom = 1
		orb.add_theme_stylebox_override("panel", orb_style)
		header.add_child(orb)
		var orb_row := HBoxContainer.new()
		orb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		orb_row.add_theme_constant_override("separation", 2)
		orb.add_child(orb_row)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/third_party/lucide/%s.svg" % ("swords" if resource == "stamina" else "zap")) as Texture2D
		icon.custom_minimum_size = Vector2(16, 16) if detailed else Vector2(11, 11)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.material = _icon_material(res_color if value > 0 else Color("8a7c70"))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		orb_row.add_child(icon)
		orb_row.add_child(_label(str(value), 12 if detailed else 11, Color("fff3de") if value > 0 else Color("9c9084")))
	var badge := _label(identity if not identity.is_empty() else "", 14 if detailed else 13, SUIT_COLORS.get(String(definition.get("suit", "none")), Color("d4dbe2")) as Color)
	badge.name = "Identity"
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(badge)
	var title_plate := PanelContainer.new()
	title_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("ebd0a4").lerp(accent, 0.08)
	paper.border_color = accent.lerp(Color("9a764c"), 0.55)
	paper.border_width_bottom = 2 if detailed else 1
	paper.corner_radius_top_left = 4
	paper.corner_radius_top_right = 4
	paper.content_margin_left = 5
	paper.content_margin_right = 5
	paper.content_margin_top = 1
	paper.content_margin_bottom = 1
	title_plate.add_theme_stylebox_override("panel", paper)
	content.add_child(title_plate)
	var title := _label(String(definition.get("name", "未知卡牌")), 15 if detailed else 15, Color("241712"))
	title.name = "CardTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.max_lines_visible = 2 if detailed else 1
	title_plate.add_child(title)
	var illustration := PanelContainer.new()
	illustration.name = "Illustration"
	illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	illustration.custom_minimum_size.y = 148 if detailed else 46
	illustration.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var field := StyleBoxFlat.new()
	field.bg_color = Color("161211").lerp(accent, 0.16)
	field.border_color = accent.darkened(0.45)
	field.set_border_width_all(1)
	field.corner_radius_bottom_left = 4
	field.corner_radius_bottom_right = 4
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
		art.material = _icon_material(accent.lightened(0.18))
		field.set_content_margin_all(8 if not detailed else 42)
	illustration.add_child(art)
	var type_label := _label(_category_name(category), 10, accent.lightened(0.16))
	type_label.name = "CardCategory"
	type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_label.visible = detailed
	content.add_child(type_label)
	var description := _label(String(definition.get("description", definition.get("source_text", ""))), 11 if detailed else 10, Color("f0e5d4"))
	description.name = "CardEffect"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if detailed else TextServer.OVERRUN_TRIM_ELLIPSIS
	description.max_lines_visible = -1 if detailed else 2
	if detailed:
		var localized_effect := String(TranslationServer.translate(description.text))
		var effect_font := description.get_theme_font("font")
		description.custom_minimum_size.y = effect_font.get_multiline_string_size(localized_effect, HORIZONTAL_ALIGNMENT_LEFT, 294, description.get_theme_font_size("font_size")).y + 4
	content.add_child(description)
	var footer := _label(("保留" + " · " if reserved else "") + ("" if detailed else _category_name(category) + " · ") + range_text, 10, accent.lightened(0.24))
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
