extends Control

const AIControllerScript = preload("res://scripts/core/ai_controller.gd")
const AudioFeedbackScript = preload("res://scripts/ui/audio_feedback.gd")
const BoardViewScript = preload("res://scripts/ui/board_view_3d.gd")
const HandCardScript = preload("res://scripts/ui/hand_card.gd")
const CardCastVfxScript = preload("res://scripts/ui/card_cast_vfx.gd")
const CardInspectButtonScript = preload("res://scripts/ui/card_inspect_button.gd")
const ContentCatalogScript = preload("res://scripts/core/content_catalog.gd")
const MatchCommandScript = preload("res://scripts/core/match_command.gd")
const MatchStateScript = preload("res://scripts/core/match_state.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const LocalizationScript = preload("res://scripts/ui/localization.gd")

const COLORS: Dictionary = {
	"void": Color("090b10"),
	"table": Color("111722"),
	"surface": Color("171d27"),
	"surface_high": Color("252d39"),
	"line": Color("485465"),
	"ink": Color("f5f0e7"),
	"muted": Color("aeb8c6"),
	"primary": Color("6b3329"),
	"primary_hover": Color("b46a44"),
	"gold": Color("e6bb68"),
	"danger": Color("e8796d"),
	"success": Color("73c292")
}
const HUD_WOOD := Color("17151b")
const HUD_BRASS := Color("9b7242")
const HUD_PAPER := Color("f4dfbb")
const CHARACTER_ORDER: Array[String] = ["q", "k", "shya", "ginger", "zc", "na1", "maddy", "signal", "aegis", "lenny"]
const PASSIVE_NAMES := {"k_collapse": "沉浸坍缩", "shya_flash": "闪佑", "ginger_fist": "拳道", "zc_insect": "虫刻", "na1_gold": "金纵", "maddy_bag": "宝袋", "signal_mix": "混音", "aegis_oath": "守护誓约", "lenny_watch": "守望"}
const SKILL_ICON_NAMES: Dictionary = {
	"q_thunder_blessing": "thunder", "q_thunderstorm": "thunder", "q_thunder_guard": "shield",
	"k_collapse": "brain", "k_brain": "brain", "k_strategy": "brain",
	"shya_flash": "flash", "shya_break_flash": "flash",
	"ginger_fist": "fist", "ginger_waist": "wave", "ginger_power": "thunder",
	"zc_insect": "insect", "zc_frenzy": "insect",
	"na1_gold": "gold", "na1_foresight": "compass", "na1_endless": "gold",
	"maddy_bag": "compass", "maddy_explore": "compass", "maddy_reclaim": "compass",
	"signal_mix": "wave", "signal_frequency": "wave",
	"aegis_oath": "shield", "aegis_guard": "shield",
	"lenny_watch": "shield", "lenny_war_song": "war_song"
}
const PLAY_REVEAL_SECONDS := 0.85
const AREA_DIRECTION_NAMES := {"row": "所在行", "column": "所在列", "northwest": "左上 2×2", "northeast": "右上 2×2", "southwest": "左下 2×2", "southeast": "右下 2×2"}

var catalog: RefCounted
var ai_controller: RefCounted
var audio_feedback: AudioFeedback
var state: RefCounted
var rules: Dictionary
var settings: Dictionary
var ui_font: Font
var selected_character_id: String = "ginger"
var selected_target_commands: Array[Dictionary] = []
var aimed_cells: Dictionary = {}
var aimed_card_id: String = ""
var inspected_card: HandCard
var move_commands: Dictionary = {}
var selected_move_key: String = ""
var log_lines: Array[String] = []
var ai_running: bool = false
var settings_open: bool = false
var character_buttons: Dictionary = {}
var discard_selected_indices: Array[int] = []
var last_hand_ids: Array[String] = []
var hand_initialized: bool = false
var pending_card_visuals: Array[Dictionary] = []
var play_visual_running: bool = false

var screen_root: Control
var character_detail_label: Label
var selection_stats_box: HBoxContainer
var selection_skill_box: BoxContainer
var selection_art: TextureRect
var selection_backdrop: TextureRect
var start_button: Button
var board_view: BoardView
var area_panel: PanelContainer
var area_actions: VBoxContainer
var area_hint: Label
var turn_phase_label: Label
var turn_owner_id: int = -1
var turn_cue: Tween
var summary_label: Label
var action_hint_label: Label
var action_hint_icon: TextureRect
var action_hint_kicker: Label
var action_hint_mark: PanelContainer
var last_action_hint_text: String = ""
var feedback_banner: PanelContainer
var feedback_banner_icon: TextureRect
var feedback_banner_title: Label
var feedback_banner_detail: Label
var feedback_banner_tween: Tween
var modal_entry_tween: Tween
var resources_box: GridContainer
var status_box: HFlowContainer
var hud_status_box: HFlowContainer
var equipment_box: VBoxContainer
var equip_dock: PanelContainer
var dock_equipment_box: VBoxContainer
var dock_status_box: HFlowContainer
var dock_status_divider: Control
var skill_box: VBoxContainer
var market_box: VBoxContainer
var opponents_box: HBoxContainer
var detail_drawer: ScrollContainer
var drawer_sections: Dictionary = {}
var drawer_kind: String = ""
var last_play_button: Button
var last_play_player: int = -1
var hand_box: HBoxContainer
var hand_count_label: Label
var hand_scroll: ScrollContainer
var hand_band: Control
var targeting_arrow: CardCastVfxScript
var card_motion_layer: Control
var log_label: RichTextLabel
var skills_button: Button
var end_turn_button: Button
var modal_layer: ColorRect
var modal_title: Label
var modal_description: Label
var modal_actions: VBoxContainer
var modal_panel: PanelContainer
var modal_kicker: Label
var last_response_key: String = ""


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--export-smoke"):
		_run_export_smoke.call_deferred()
		return
	set_process_unhandled_key_input(true)
	ui_font = load("res://assets/third_party/noto_sans_sc/NotoSansSC-Variable.ttf") as Font
	var settings_result: Dictionary = SaveServiceScript.load_settings_result()
	settings = settings_result.get("settings", {}) as Dictionary
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--language="):
			settings["language"] = argument.trim_prefix("--language=")
	LocalizationScript.set_language(String(settings.get("language", "zh_CN")))
	DisplayServer.window_set_title(LocalizationScript.text("崩坠牌局"))
	theme = _build_theme(float(settings.get("text_scale", 1.0)))
	_apply_audio_settings()
	audio_feedback = AudioFeedbackScript.new() as AudioFeedback
	add_child(audio_feedback)
	catalog = ContentCatalogScript.new()
	ai_controller = AIControllerScript.new()
	rules = _load_json("res://rules/match_rules.json")
	if not bool(catalog.call("is_valid")):
		_show_fatal_error("内容校验失败：\n%s" % "\n".join(catalog.get("validation_errors") as Array[String]))
		return
	_show_character_select(String(settings_result.get("error", "")))


func _process(_delta: float) -> void:
	if action_hint_label != null and is_instance_valid(action_hint_label):
		if action_hint_label.text != last_action_hint_text:
			last_action_hint_text = action_hint_label.text
			_refresh_action_hint_visual()


func _run_export_smoke() -> void:
	LocalizationScript.set_language("en")
	if LocalizationScript.text("结束回合") != "End turn":
		push_error("EXPORT_SMOKE_FAILED: English localization is missing")
		get_tree().quit(1)
		return
	var smoke_catalog: RefCounted = ContentCatalogScript.new()
	var smoke_rules: Dictionary = _load_json("res://rules/match_rules.json")
	if not bool(smoke_catalog.call("is_valid")):
		push_error("EXPORT_SMOKE_FAILED: invalid content catalog")
		get_tree().quit(1)
		return
	var smoke_state: RefCounted = MatchStateScript.new(smoke_rules, smoke_catalog, ["q", "ginger", "maddy", "signal"], 4603)
	var smoke_ai: RefCounted = AIControllerScript.new()
	var command_count: int = 0
	while not bool(smoke_state.get("finished")) and command_count < 500:
		var actor_id: int
		var pending_action: Dictionary = smoke_state.get("pending_action") as Dictionary
		var pending_discard: Dictionary = smoke_state.get("pending_discard") as Dictionary
		var pending_skill_discard: Dictionary = smoke_state.get("pending_skill_discard") as Dictionary
		var pending_skill_choice: Dictionary = smoke_state.get("pending_skill_choice") as Dictionary
		if not pending_discard.is_empty():
			actor_id = int(pending_discard.get("player_id", -1))
		elif not pending_skill_discard.is_empty():
			actor_id = int(pending_skill_discard.get("player_id", -1))
		elif not pending_skill_choice.is_empty():
			actor_id = int(pending_skill_choice.get("player_id", -1))
		elif pending_action.is_empty():
			actor_id = int((smoke_state.call("current_player") as Dictionary).get("id", -1))
		else:
			actor_id = int(pending_action.get("responder_id", -1))
		var command: Dictionary = smoke_ai.call("choose_command", smoke_state, actor_id) as Dictionary
		if command.is_empty() or not bool(smoke_state.call("submit_command", command)):
			push_error("EXPORT_SMOKE_FAILED: command %d could not resolve" % command_count)
			get_tree().quit(1)
			return
		command_count += 1
	if not bool(smoke_state.get("finished")):
		push_error("EXPORT_SMOKE_FAILED: match exceeded the command cap")
		get_tree().quit(1)
		return
	print("EXPORT_SMOKE_OK: winner=%d reason=%s commands=%d" % [int(smoke_state.get("winner_id")), String(smoke_state.get("win_reason_id")), command_count])
	get_tree().quit(0)


func _show_character_select(message: String = "") -> void:
	_clear_screen(); state = null
	var replay_result: Dictionary = SaveServiceScript.load_replay_result()
	var background := _background(); screen_root.add_child(background)
	selection_backdrop = TextureRect.new()
	selection_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	selection_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	selection_backdrop.texture = load("res://assets/selection/heroes/%s.png" % selected_character_id) as Texture2D
	selection_backdrop.modulate = Color(1.42, 1.24, 1.06)
	selection_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selection_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(selection_backdrop)
	var shade := ColorRect.new(); shade.color = Color(0.008, 0.004, 0.002, 0.04); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; background.add_child(shade)
	var impact_tint := ColorRect.new(); impact_tint.color = Color(1.0, 0.20, 0.025, 0.08); impact_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); impact_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE; background.add_child(impact_tint)
	var top_left_fade := ColorRect.new(); top_left_fade.color = Color(0.015, 0.005, 0.002, 0.42); top_left_fade.position = Vector2(0, 0); top_left_fade.size = Vector2(490, 150); top_left_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; screen_root.add_child(top_left_fade)
	var logo := _label(tr("崩坠牌局"), 44, Color("ffe4a4")); logo.position = Vector2(34, 20); logo.size = Vector2(390, 62); logo.add_theme_color_override("font_shadow_color", Color(0.10, 0.015, 0.0, 0.95)); logo.add_theme_constant_override("shadow_offset_x", 4); logo.add_theme_constant_override("shadow_offset_y", 4); screen_root.add_child(logo)
	var logo_mark := _label("◆", 16, Color("e6b34e")); logo_mark.position = Vector2(186, 76); logo_mark.size = Vector2(32, 24); screen_root.add_child(logo_mark)
	var detail_panel := _panel(Color(0.025, 0.012, 0.008, 0.78), Color("d4a24d")); detail_panel.position = Vector2(760, 30); detail_panel.size = Vector2(480, 504); screen_root.add_child(detail_panel)
	var detail_box := VBoxContainer.new(); detail_box.add_theme_constant_override("separation", 10); detail_panel.add_child(detail_box)
	character_detail_label = _label("", 29, Color("fff0d0")); character_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; character_detail_label.custom_minimum_size.y = 52; detail_box.add_child(character_detail_label)
	selection_stats_box = HBoxContainer.new(); selection_stats_box.custom_minimum_size.y = 48; selection_stats_box.add_theme_constant_override("separation", 10); detail_box.add_child(selection_stats_box)
	for stat_data: Array in [["heart.png", "生命", "HealthValue", Color("ef5b45")], ["shield.png", "体力", "StaminaValue", Color("f2bd47")], ["zap.png", "法力", "ManaValue", Color("4a9dff")]]:
		var stat_chip := HBoxContainer.new(); stat_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stat_chip.add_theme_constant_override("separation", 6); selection_stats_box.add_child(stat_chip)
		var stat_icon := TextureRect.new(); stat_icon.texture = load("res://assets/selection/stat_icons/%s" % String(stat_data[0])) as Texture2D; stat_icon.custom_minimum_size = Vector2(30, 30); stat_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; stat_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; stat_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; stat_chip.add_child(stat_icon)
		var stat_label := _label("%s 0" % String(stat_data[1]), 19, stat_data[3]); stat_label.name = String(stat_data[2]); stat_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER; stat_chip.add_child(stat_label)
	var line := ColorRect.new(); line.color = Color("d0a05a"); line.custom_minimum_size.y = 2; detail_box.add_child(line)
	var skill_scroll := ScrollContainer.new(); skill_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; skill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; detail_box.add_child(skill_scroll)
	selection_skill_box = HBoxContainer.new(); selection_skill_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; selection_skill_box.add_theme_constant_override("separation", 10); skill_scroll.add_child(selection_skill_box)
	start_button = Button.new(); start_button.text = tr("确认出战"); start_button.custom_minimum_size.y = 78; start_button.add_theme_font_size_override("font_size", 30); start_button.pressed.connect(_start_new_match); detail_box.add_child(start_button); _style_selection_button(start_button)
	var roster := HBoxContainer.new(); roster.position = Vector2(16, 530); roster.size = Vector2(1248, 172); roster.add_theme_constant_override("separation", 5); screen_root.add_child(roster)
	var group := ButtonGroup.new(); character_buttons.clear()
	for character_id: String in CHARACTER_ORDER:
		var definition: Dictionary = catalog.call("staged_character", character_id) as Dictionary
		var button := Button.new(); button.custom_minimum_size = Vector2(0, 168); button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; button.toggle_mode = true; button.button_group = group; button.text = ""; button.tooltip_text = String(definition.get("name", character_id)); button.clip_text = true; button.add_theme_stylebox_override("normal", _style_box(Color(0.035, 0.022, 0.015, 0.82), Color("8c6a3d"), 7, 2)); button.add_theme_stylebox_override("hover", _style_box(Color(0.16, 0.08, 0.03, 0.9), Color("e3b768"), 7, 2)); button.add_theme_stylebox_override("pressed", _style_box(Color(0.28, 0.12, 0.035, 0.95), Color("ffd36d"), 7, 3))
		var portrait := TextureRect.new(); portrait.name = "Portrait"; portrait.texture = load("res://assets/selection/%s.png" % character_id) as Texture2D; portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE; button.add_child(portrait); portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); portrait.offset_left = 5; portrait.offset_right = -5; portrait.offset_top = 5; portrait.offset_bottom = -5
		roster.add_child(button); button.pressed.connect(_select_character.bind(character_id)); character_buttons[character_id] = button
	var footer := HBoxContainer.new(); footer.position = Vector2(34, 108); footer.size = Vector2(320, 42); footer.add_theme_constant_override("separation", 8); screen_root.add_child(footer)
	if not message.is_empty():
		var notice := _label(message, 13, Color("ffd08a")); notice.position = Vector2(36, 154); notice.size = Vector2(510, 42); notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; notice.z_index = 20; screen_root.add_child(notice)
	if bool(replay_result.get("ok", false)) and bool(replay_result.get("exists", false)):
		var continue_button := Button.new(); continue_button.text = tr("继续上局"); continue_button.pressed.connect(_continue_match); footer.add_child(continue_button)
	var settings_button := Button.new(); settings_button.text = tr("设置"); settings_button.pressed.connect(_open_settings); footer.add_child(settings_button)
	_select_character(selected_character_id); (character_buttons[selected_character_id] as Button).grab_focus.call_deferred()


func _show_character_select_legacy(message: String = "") -> void:
	_clear_screen()
	state = null
	var replay_result: Dictionary = SaveServiceScript.load_replay_result()
	var notices: Array[String] = []
	if not message.is_empty():
		notices.append(message)
	var replay_error: String = String(replay_result.get("error", ""))
	if not replay_error.is_empty():
		notices.append(replay_error)
	var background: ColorRect = _background()
	screen_root.add_child(background)
	selection_backdrop = TextureRect.new()
	selection_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	selection_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	selection_backdrop.modulate = Color(0.22, 0.20, 0.19)
	selection_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(selection_backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.add_child(center)
	var text_scale: float = float(settings.get("text_scale", 1.0)) if not settings.is_empty() else 1.0
	var compact_layout: bool = text_scale > 1.15 or not notices.is_empty()
	var band_height: float = 300.0 if compact_layout else 382.0
	var content: VBoxContainer = VBoxContainer.new()
	content.custom_minimum_size = Vector2(1000, 0)
	content.add_theme_constant_override("separation", 10 if compact_layout else 14)
	center.add_child(content)
	var title: Label = _label(tr("崩坠牌局"), 32 if compact_layout else 38, COLORS["ink"] as Color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var subtitle: Label = _label(tr("选择你的角色"), 16 if compact_layout else 18, COLORS["muted"] as Color)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(subtitle)
	if not notices.is_empty():
		var message_label: Label = _label("\n".join(notices), 14, COLORS["danger"] as Color)
		message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		message_label.custom_minimum_size.x = 860
		content.add_child(message_label)
	var selection_band: HBoxContainer = HBoxContainer.new()
	selection_band.custom_minimum_size = Vector2(900, band_height)
	selection_band.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_band.add_theme_constant_override("separation", 16)
	content.add_child(selection_band)
	selection_art = TextureRect.new()
	selection_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	selection_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	selection_art.custom_minimum_size = Vector2(band_height * 0.76, band_height)
	selection_band.add_child(selection_art)
	var roster_grid := HBoxContainer.new()
	var character_group: ButtonGroup = ButtonGroup.new()
	character_buttons.clear()
	roster_grid.add_theme_constant_override("separation", 8)
	content.add_child(roster_grid)
	for character_id: String in CHARACTER_ORDER:
		var character_definition: Dictionary = catalog.call("staged_character", character_id) as Dictionary
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(0, 98 if compact_layout else 112)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = character_group
		button.text = String(character_definition.get("name", character_id))
		button.clip_text = true
		button.tooltip_text = button.text + " · " + _character_professions(character_definition)
		var portrait_art := TextureRect.new()
		portrait_art.name = "Portrait"
		portrait_art.texture = load("res://assets/selection/%s.png" % character_id) as Texture2D
		portrait_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(portrait_art)
		portrait_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait_art.offset_left = 4
		portrait_art.offset_right = -4
		portrait_art.offset_top = 4
		portrait_art.offset_bottom = -30
		button.add_theme_font_size_override("font_size", 15)
		roster_grid.add_child(button)
		for style_name in ["normal", "pressed", "hover", "hover_pressed"]:
			var frame := button.get_theme_stylebox(style_name).duplicate() as StyleBox
			frame.content_margin_top = button.custom_minimum_size.y - 28
			frame.content_margin_bottom = 2
			button.add_theme_stylebox_override(style_name, frame)
		var angle := (float(character_buttons.size()) - 4.5) * 0.015
		button.resized.connect(func() -> void:
			button.pivot_offset = button.size * 0.5
			button.rotation = angle
		)
		button.pressed.connect(_select_character.bind(character_id))
		character_buttons[character_id] = button
	var detail_panel: PanelContainer = _panel(COLORS["surface"] as Color)
	detail_panel.custom_minimum_size = Vector2(416, band_height)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_band.add_child(detail_panel)
	var detail_box: VBoxContainer = VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 10)
	detail_panel.add_child(detail_box)
	var detail_scroll: ScrollContainer = ScrollContainer.new()
	detail_scroll.custom_minimum_size.y = 0
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	detail_box.add_child(detail_scroll)
	character_detail_label = _label("", 16, COLORS["ink"] as Color)
	character_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	character_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(character_detail_label)
	start_button = Button.new()
	start_button.text = tr("以此角色开始")
	start_button.icon = load("res://assets/third_party/lucide/swords.svg") as Texture2D
	start_button.custom_minimum_size.y = 46
	start_button.pressed.connect(_start_new_match)
	detail_box.add_child(start_button)
	var footer: HBoxContainer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	content.add_child(footer)
	if bool(replay_result.get("ok", false)) and bool(replay_result.get("exists", false)):
		var continue_button: Button = Button.new()
		continue_button.text = tr("继续上局")
		continue_button.icon = load("res://assets/third_party/lucide/scroll-text.svg") as Texture2D
		continue_button.pressed.connect(_continue_match)
		footer.add_child(continue_button)
	var settings_button: Button = Button.new()
	settings_button.text = tr("设置")
	settings_button.icon = load("res://assets/third_party/lucide/settings.svg") as Texture2D
	settings_button.pressed.connect(_open_settings)
	footer.add_child(settings_button)
	_select_character(selected_character_id)
	(character_buttons[selected_character_id] as Button).grab_focus.call_deferred()


func _select_character(character_id: String) -> void:
	selected_character_id = character_id
	for button_id: String in character_buttons:
		var portrait := character_buttons[button_id] as Button
		portrait.button_pressed = button_id == character_id
		portrait.modulate = Color.WHITE if portrait.button_pressed else Color(0.73, 0.73, 0.73)
		portrait.scale = Vector2.ONE * (1.07 if portrait.button_pressed else 1.0)
	var hero_texture := load("res://assets/selection/heroes/%s.png" % character_id) as Texture2D
	if hero_texture == null:
		hero_texture = (character_buttons[character_id].get_node("Portrait") as TextureRect).texture
	selection_backdrop.texture = hero_texture
	selection_backdrop.modulate = Color(1.42, 1.24, 1.06)
	if character_detail_label == null:
		return
	var character_definition: Dictionary = catalog.call("staged_character", character_id) as Dictionary
	var starting_armor: int = int(character_definition.get("starting_armor", 0))
	var armor_text: String = " · 开局护甲 %d" % starting_armor if starting_armor > 0 else ""
	var passive: Dictionary = character_definition.get("passive", {}) as Dictionary
	var skills: Array = character_definition.get("skills", []) as Array
	var skill_entries: Array[Dictionary] = []
	for skill_value: Variant in skills:
		var skill: Dictionary = skill_value as Dictionary
		skill_entries.append({"id": String(skill.get("id", "")), "line": _character_ability(String(skill.get("name", "")), String(skill.get("source_text", "")))})
	var passive_id := String(passive.get("id", ""))
	if PASSIVE_NAMES.has(passive_id):
		skill_entries.push_front({"id": passive_id, "line": _character_ability(String(passive.get("name", PASSIVE_NAMES[passive_id])), String(passive.get("source_text", "")))})
	# Keep the header compact: show skill names here for accessibility/tests;
	# full descriptions remain in the scrollable cards below.
	var skill_names: Array[String] = []
	for skill_entry: Dictionary in skill_entries:
		skill_names.append(String(skill_entry.get("line", "")).split("\n", false, 1)[0])
	var detail_title := "%s  |  %s" % [String(character_definition.get("name", character_id)), _character_professions(character_definition)]
	character_detail_label.text = "%s\n%s%s\n%s" % [detail_title, tr("生命 %d · 体力 %d · 法力 %d") % [int(character_definition.get("health", 0)), int(character_definition.get("stamina", 0)), int(character_definition.get("mana", 0))], tr(armor_text), " · ".join(skill_names)]
	character_detail_label.visible_characters = detail_title.length()
	if selection_stats_box != null:
		var health_stat := selection_stats_box.find_child("HealthValue", true, false) as Label
		var stamina_stat := selection_stats_box.find_child("StaminaValue", true, false) as Label
		var mana_stat := selection_stats_box.find_child("ManaValue", true, false) as Label
		if health_stat != null: health_stat.text = "%s %d" % [tr("生命"), int(character_definition.get("health", 0))]
		if stamina_stat != null: stamina_stat.text = "%s %d" % [tr("体力"), int(character_definition.get("stamina", 0))]
		if mana_stat != null: mana_stat.text = "%s %d" % [tr("法力"), int(character_definition.get("mana", 0))]
	if selection_skill_box != null:
		for child in selection_skill_box.get_children(): child.queue_free()
		for skill_entry: Dictionary in skill_entries:
			var skill_line := String(skill_entry.get("line", ""))
			var skill_id := String(skill_entry.get("id", ""))
			if selection_skill_box is HBoxContainer:
				var skill_panel := _panel(Color(0.10, 0.035, 0.018, 0.95), Color("d6a85a")); skill_panel.custom_minimum_size = Vector2(132, 132); skill_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var skill_column := VBoxContainer.new(); skill_column.alignment = BoxContainer.ALIGNMENT_CENTER; skill_column.add_theme_constant_override("separation", 6); skill_panel.add_child(skill_column)
				var icon_frame := PanelContainer.new(); icon_frame.custom_minimum_size = Vector2(70, 70); icon_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; icon_frame.add_theme_stylebox_override("panel", _style_box(Color("1a1512"), Color("e2b55b"), 6, 1)); skill_column.add_child(icon_frame)
				var icon := TextureRect.new(); icon.texture = load(_skill_icon_path(skill_id)) as Texture2D; icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.custom_minimum_size = Vector2(66, 66); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; icon_frame.add_child(icon)
				var skill_label := _label(skill_line.split("\n", false, 1)[0], 16, Color("f5dfba")); skill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; skill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; skill_column.add_child(skill_label); selection_skill_box.add_child(skill_panel)
			else:
				var skill_panel_legacy := _panel(Color(0.13, 0.075, 0.045, 0.95), Color("b18a50")); skill_panel_legacy.custom_minimum_size.y = 72
				var skill_row := HBoxContainer.new(); skill_row.add_theme_constant_override("separation", 12); skill_row.size_flags_vertical = Control.SIZE_EXPAND_FILL; skill_panel_legacy.add_child(skill_row)
				var icon_frame_legacy := PanelContainer.new(); icon_frame_legacy.custom_minimum_size = Vector2(58, 58); icon_frame_legacy.size_flags_vertical = Control.SIZE_SHRINK_CENTER; icon_frame_legacy.add_theme_stylebox_override("panel", _style_box(Color("1a1512"), Color("d9a84e"), 6, 1)); skill_row.add_child(icon_frame_legacy)
				var icon_legacy := TextureRect.new(); icon_legacy.texture = load(_skill_icon_path(skill_id)) as Texture2D; icon_legacy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon_legacy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon_legacy.custom_minimum_size = Vector2(52, 52); icon_legacy.mouse_filter = Control.MOUSE_FILTER_IGNORE; icon_frame_legacy.add_child(icon_legacy)
				var skill_label_legacy := _label(skill_line, 15, Color("f0dfc2")); skill_label_legacy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; skill_label_legacy.size_flags_horizontal = Control.SIZE_EXPAND_FILL; skill_label_legacy.size_flags_vertical = Control.SIZE_SHRINK_CENTER; skill_row.add_child(skill_label_legacy); selection_skill_box.add_child(skill_panel_legacy)


func _character_professions(definition: Dictionary) -> String:
	var names: Array[String] = []
	for profession: String in definition.get("professions", []) as Array:
		names.append(tr(_profession_name(profession)))
	return " / ".join(names)


func _character_ability(title: String, description: String) -> String:
	return "%s\n%s" % [tr(title), tr(description)]


func _skill_icon_path(skill_id: String) -> String:
	return _skill_icon_asset(String(SKILL_ICON_NAMES.get(skill_id, "brain")))


func _load_raw_texture(path: String) -> Texture2D:
	var image := Image.new()
	if image.load(path) == OK:
		return ImageTexture.create_from_image(image)
	return null


func _skill_icon_asset(icon_name: String) -> String:
	var gpt_path := "res://assets/selection/skill_icons_gpt/%s.png" % icon_name
	if ResourceLoader.exists(gpt_path):
		return gpt_path
	return "res://assets/selection/skill_icons/%s.svg" % icon_name


func _start_new_match() -> void:
	var match_seed: int = int(Time.get_unix_time_from_system() * 1000.0)
	state = MatchStateScript.new(rules, catalog, _match_roster(selected_character_id, match_seed), match_seed)
	log_lines.clear()
	_collect_events()
	_build_match_screen()
	_after_state_change()


func _match_roster(character_id: String, match_seed: int) -> Array[String]:
	var opponents := CHARACTER_ORDER.duplicate()
	opponents.erase(character_id)
	var roster: Array[String] = [character_id]
	var roster_rng := RandomNumberGenerator.new()
	roster_rng.seed = match_seed
	for _seat: int in range(3):
		var index := roster_rng.randi_range(0, opponents.size() - 1)
		roster.append(opponents[index])
		opponents.remove_at(index)
	return roster


func _continue_match() -> void:
	var replay_result: Dictionary = SaveServiceScript.load_replay_result()
	if not bool(replay_result.get("ok", false)) or not bool(replay_result.get("exists", false)):
		_show_character_select(String(replay_result.get("error", "未找到可继续的对局存档。")))
		return
	var replay: Dictionary = replay_result.get("document", {}) as Dictionary
	var rebuilt: Dictionary = SaveServiceScript.rebuild_match(MatchStateScript, rules, catalog, replay)
	if not bool(rebuilt.get("ok", false)):
		_show_character_select(String(rebuilt.get("error", "无法继续上局。")))
		return
	state = rebuilt.get("state") as RefCounted
	selected_character_id = String((state.call("player", 0) as Dictionary).get("character_id", "q"))
	log_lines.clear()
	log_lines.append("已从命令回放恢复对局。")
	_collect_events()
	_build_match_screen()
	_after_state_change()


func _build_match_screen() -> void:
	_clear_screen()
	turn_owner_id = -1
	last_response_key = ""
	if turn_cue != null and turn_cue.is_valid():
		turn_cue.kill()
	last_hand_ids.clear()
	hand_initialized = false
	pending_card_visuals.clear()
	play_visual_running = false
	selected_target_commands.clear()
	aimed_cells.clear()
	aimed_card_id = ""
	move_commands.clear()
	var background: ColorRect = _background()
	screen_root.add_child(background)
	var page: VBoxContainer = VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	page.add_theme_constant_override("separation", 0)
	screen_root.add_child(page)
	page.add_child(_build_top_bar())
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size.y = 360
	page.add_child(body)
	board_view = BoardViewScript.new() as BoardView
	var battle_board := board_view as BoardView3D
	battle_board.knockback_impact.connect(audio_feedback.play_collision)
	battle_board.thunderstorm_impact.connect(audio_feedback.play_thunderstorm)
	battle_board.thunderstorm_presentation_finished.connect(_reveal_thunderstorm_followup)
	battle_board.ginger_presentation_finished.connect(_reveal_ginger_followup)
	battle_board.dragon_breath_impact.connect(audio_feedback.play_match_event)
	battle_board.weapon_impact.connect(audio_feedback.play_match_event)
	battle_board.gun_area_impact.connect(audio_feedback.play_match_event)
	battle_board.shockwave_impact.connect(audio_feedback.play_match_event)
	battle_board.projectile_released.connect(audio_feedback.play_projectile_release)
	board_view.set_match_state(state)
	board_view.set_reduced_motion(bool(settings.get("reduced_motion", false)))
	board_view.cell_selected.connect(_on_board_cell_selected)
	board_view.player_selected.connect(_on_board_player_selected)
	board_view.preview_cell_changed.connect(_preview_board_cell)
	board_view.selection_cancel_requested.connect(_cancel_aim)
	body.add_child(board_view)
	board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_equip_dock(body)
	_build_drawer(body)
	_build_area_panel(body)
	_build_feedback_banner(body)
	last_play_button = CardInspectButtonScript.new() as Button
	last_play_button.name = "LastPublicPlay"
	last_play_button.visible = false
	last_play_player = -1
	last_play_button.pressed.connect(_open_last_play)
	_style_table_button(last_play_button, false)
	body.add_child(last_play_button)
	last_play_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	last_play_button.offset_left = -260
	last_play_button.offset_right = -10
	last_play_button.offset_top = 8
	last_play_button.offset_bottom = 50
	last_play_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page.add_child(_build_hand_band())
	targeting_arrow = CardCastVfxScript.new()
	targeting_arrow.persistent_mode = true
	targeting_arrow.visible = false
	screen_root.add_child(targeting_arrow)
	card_motion_layer = Control.new()
	card_motion_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_motion_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(card_motion_layer)
	_build_modal_layer()
	end_turn_button.grab_focus.call_deferred()


func _build_top_bar() -> Control:
	var panel := _panel(HUD_WOOD, HUD_BRASS)
	var panel_style: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	panel_style.corner_radius_bottom_left = 0
	panel_style.corner_radius_bottom_right = 0
	panel_style.border_width_bottom = 2
	panel_style.content_margin_left = 10
	panel_style.content_margin_right = 10
	panel_style.content_margin_top = 4
	panel_style.content_margin_bottom = 4
	panel.custom_minimum_size.y = 54
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	panel.add_child(bar)
	var phase_plate := PanelContainer.new()
	phase_plate.custom_minimum_size.x = 250
	phase_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var phase_style := _style_box(Color("202630"), HUD_BRASS.darkened(0.18), 7, 1)
	phase_style.border_width_left = 3
	phase_style.content_margin_left = 11
	phase_style.content_margin_right = 11
	phase_style.content_margin_top = 4
	phase_style.content_margin_bottom = 4
	phase_plate.add_theme_stylebox_override("panel", phase_style)
	bar.add_child(phase_plate)
	var turn := VBoxContainer.new()
	turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn.add_theme_constant_override("separation", 0)
	phase_plate.add_child(turn)
	turn_phase_label = _label("", 19, HUD_PAPER)
	turn_phase_label.add_theme_font_override("font", _hud_heading_font())
	turn_phase_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	turn.add_child(turn_phase_label)
	summary_label = _label("", 12, COLORS["muted"] as Color)
	summary_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	turn.add_child(summary_label)
	opponents_box = HBoxContainer.new()
	opponents_box.add_theme_constant_override("separation", 5)
	bar.add_child(opponents_box)
	var settings_button: Button = Button.new()
	settings_button.text = "设置"
	settings_button.tooltip_text = "设置"
	settings_button.icon = load("res://assets/third_party/lucide/settings.svg") as Texture2D
	_style_table_button(settings_button, true)
	settings_button.custom_minimum_size = Vector2(64, 44)
	settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings_button.pressed.connect(_open_settings)
	bar.add_child(settings_button)
	var debug_button: Button = Button.new()
	debug_button.text = "对局信息"
	debug_button.tooltip_text = "查看对局信息"
	debug_button.icon = load("res://assets/third_party/lucide/scroll-text.svg") as Texture2D
	_style_table_button(debug_button, true)
	debug_button.custom_minimum_size = Vector2(72, 44)
	debug_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	debug_button.pressed.connect(_open_debug_info)
	bar.add_child(debug_button)
	var help_button: Button = Button.new()
	help_button.text = "?"
	help_button.tooltip_text = "查看回合规则"
	_style_table_button(help_button, true)
	help_button.custom_minimum_size = Vector2(44, 44)
	help_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help_button.pressed.connect(_open_tutorial)
	bar.add_child(help_button)
	return panel


func _build_area_panel(body: Control) -> void:
	area_panel = _panel(COLORS["surface"] as Color, COLORS["line"] as Color)
	body.add_child(area_panel)
	area_panel.offset_left = 10
	area_panel.offset_top = 8
	area_panel.offset_right = 260
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	area_panel.add_child(content)
	area_hint = _label("", 14, COLORS["gold"] as Color)
	area_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(area_hint)
	area_actions = VBoxContainer.new()
	content.add_child(area_actions)
	area_panel.hide()


func _refresh_area_panel() -> void:
	area_panel.hide()
	board_view.outline_range = false
	board_view.set_displacement_preview([])
	if settings_open or modal_layer.visible or _required_actor_id() != 0:
		return
	if _open_self_skill_mode_selection():
		return
	var pending: Dictionary = state.get("pending_skill_choice") as Dictionary
	if _is_pilot_destination_choice():
		_clear_children(area_actions)
		area_hint.text = "飞行员 · 免费移动"
		var skip := Button.new()
		skip.text = "跳过"
		skip.pressed.connect(_submit_human_command.bind(MatchCommandScript.make(MatchCommandScript.SKILL_CHOICE, 0, {"request_id": pending["request_id"], "value": "skip"})))
		area_actions.add_child(skip)
		area_panel.show()
		return
	var committed: bool = pending.get("kind", "") == "card_area_choice"
	var card_id := String(pending.get("card_id", "")) if committed else ""
	if not committed and selected_target_commands.size() == 1:
		var payload: Dictionary = selected_target_commands[0].get("payload", {}) as Dictionary
		card_id = String(payload.get("card_id", ""))
	if card_id.is_empty():
		return
	var options: Array = state.call("card_area_options", card_id)
	if options.is_empty():
		if not committed:
			var payload: Dictionary = selected_target_commands[0]["payload"]
			if int(payload.get("target_id", -1)) == -1:
				var forecast: Array[Dictionary] = state.call("displacement_preview", 0, card_id, -1)
				if not forecast.is_empty():
					_open_displacement_confirmation(card_id, forecast)
		return
	if not drawer_kind.is_empty():
		_toggle_drawer("", false)
	_clear_children(area_actions)
	area_panel.show()
	board_view.outline_range = true
	var first_button: Button
	for option: String in options:
		var button := Button.new()
		button.text = AREA_DIRECTION_NAMES[option]
		button.mouse_entered.connect(_preview_area_direction.bind(card_id, option))
		button.focus_entered.connect(_preview_area_direction.bind(card_id, option))
		button.pressed.connect(_confirm_area_direction.bind(option))
		area_actions.add_child(button)
		if first_button == null:
			first_button = button
	if not committed:
		var cancel := Button.new()
		cancel.text = "取消出牌 · Esc"
		cancel.pressed.connect(_cancel_aim)
		area_actions.add_child(cancel)
	end_turn_button.disabled = true
	_preview_area_direction(card_id, String(options[0]))
	first_button.grab_focus.call_deferred()


func _open_self_skill_mode_selection() -> bool:
	if selected_target_commands.size() != 2:
		return false
	var variants: Dictionary = {}
	for command: Dictionary in selected_target_commands:
		var payload: Dictionary = command["payload"]
		if command["type"] != MatchCommandScript.USE_SKILL or payload.get("target_id", -1) != 0:
			return false
		variants[payload.get("variant", "")] = command
	if not variants.has("normal") or not variants.has("exhaust"):
		return false
	_clear_children(area_actions)
	area_hint.text = "选择技能发动方式"
	area_panel.show()
	var normal := Button.new()
	normal.text = "普通发动"
	normal.pressed.connect(_submit_human_command.bind(variants["normal"]))
	area_actions.add_child(normal)
	var exhaust := Button.new()
	exhaust.text = "耗尽发动"
	exhaust.pressed.connect(_submit_human_command.bind(variants["exhaust"]))
	area_actions.add_child(exhaust)
	var cancel := Button.new()
	cancel.text = "取消 · Esc"
	cancel.pressed.connect(_cancel_aim)
	area_actions.add_child(cancel)
	end_turn_button.disabled = true
	normal.grab_focus.call_deferred()
	return true


func _open_displacement_confirmation(card_id: String, forecast: Array[Dictionary]) -> void:
	if not drawer_kind.is_empty():
		_toggle_drawer("", false)
	_clear_children(area_actions)
	area_panel.show()
	board_view.outline_range = true
	board_view.set_displacement_preview(forecast)
	var targets: Array[int] = []
	for movement: Dictionary in forecast:
		targets.append(int(movement["player_id"]))
	board_view.set_interactions({}, targets)
	area_hint.text = "%s · 覆盖 %d 人" % [String((catalog.call("resolve_card", card_id) as Dictionary)["name"]), targets.size()]
	var details := _label(_displacement_details(forecast, "\n"), 13, COLORS["ink"] as Color)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	area_actions.add_child(details)
	var confirm := Button.new()
	confirm.text = "确认出牌"
	confirm.pressed.connect(_submit_human_command.bind(selected_target_commands[0]))
	area_actions.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "取消出牌 · Esc"
	cancel.pressed.connect(_cancel_aim)
	area_actions.add_child(cancel)
	end_turn_button.disabled = true
	confirm.grab_focus.call_deferred()


func _displacement_details(forecast: Array[Dictionary], separator: String) -> String:
	var details: Array[String] = []
	for movement: Dictionary in forecast:
		var name_text := String((state.call("player", int(movement["player_id"])) as Dictionary)["name"])
		if bool(movement["immune"]):
			details.append(tr("%s 免疫位移") % name_text)
		elif int(movement["collision_damage"]) > 0:
			var obstacle: String = {
				"edge": tr("棋盘边界"), "collapse": tr("崩坠区")
			}.get(movement["obstacle"], "") as String
			if int(movement["blocker_id"]) >= 0:
				obstacle = String((state.call("player", int(movement["blocker_id"])) as Dictionary)["name"])
			details.append(tr("%s 撞到%s，可能额外受 %d 点伤害") % [name_text, obstacle, int(movement["collision_damage"])])
		elif movement["from"] != movement["to"]:
			var delta: Vector2i = movement["to"] - movement["from"]
			details.append(tr("%s 后退 %d 格") % [name_text, maxi(absi(delta.x), absi(delta.y))])
	return separator.join(details)


func _preview_area_direction(card_id: String, option: String) -> void:
	if not area_panel.visible:
		return
	var preview: Dictionary = state.call("card_area_preview", 0, card_id, option)
	var targets: Array[int] = preview["target_ids"]
	board_view.set_range_preview(preview["cells"] as Array[Vector2i])
	board_view.set_interactions({}, targets)
	var definition: Dictionary = catalog.call("resolve_card", card_id)
	area_hint.text = "%s · 覆盖 %d 人" % [String(definition.get("name", "")), targets.size()]


func _confirm_area_direction(option: String) -> void:
	if not selected_target_commands.is_empty():
		_submit_human_command(selected_target_commands[0])
	var pending: Dictionary = state.get("pending_skill_choice")
	if pending.get("kind", "") == "card_area_choice" and int(pending.get("player_id", -1)) == 0:
		_submit_human_command(MatchCommandScript.make(MatchCommandScript.SKILL_CHOICE, 0, {"request_id": pending["request_id"], "value": option}))


func _build_equip_dock(body: Control) -> void:
	equip_dock = PanelContainer.new()
	equip_dock.name = "EquipDock"
	var dock_style := _style_box(Color(0.08, 0.10, 0.14, 0.96), HUD_BRASS, 8, 1)
	dock_style.content_margin_left = 9.0
	dock_style.content_margin_right = 9.0
	dock_style.content_margin_top = 8.0
	dock_style.content_margin_bottom = 8.0
	dock_style.shadow_size = 10
	dock_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	equip_dock.add_theme_stylebox_override("panel", dock_style)
	body.add_child(equip_dock)
	equip_dock.anchor_top = 1.0
	equip_dock.anchor_bottom = 1.0
	equip_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	equip_dock.offset_left = 10
	equip_dock.offset_right = 204
	equip_dock.offset_top = -156
	equip_dock.offset_bottom = -8
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	equip_dock.add_child(box)
	var title := _label("装备栏", 13, COLORS["gold"] as Color)
	title.add_theme_font_override("font", _hud_heading_font())
	box.add_child(title)
	dock_equipment_box = VBoxContainer.new()
	dock_equipment_box.add_theme_constant_override("separation", 4)
	box.add_child(dock_equipment_box)
	dock_status_divider = HSeparator.new()
	var div_line := StyleBoxLine.new()
	div_line.color = HUD_BRASS.darkened(0.3)
	dock_status_divider.add_theme_stylebox_override("separator", div_line)
	dock_status_divider.visible = false
	box.add_child(dock_status_divider)
	dock_status_box = HFlowContainer.new()
	dock_status_box.add_theme_constant_override("h_separation", 5)
	dock_status_box.add_theme_constant_override("v_separation", 4)
	dock_status_box.visible = false
	box.add_child(dock_status_box)


func _sync_equip_dock_visibility() -> void:
	if equip_dock == null or not is_instance_valid(equip_dock):
		return
	equip_dock.visible = not detail_drawer.visible and not area_panel.visible


func _build_drawer(body: Control) -> void:
	drawer_kind = ""
	drawer_sections.clear()
	detail_drawer = ScrollContainer.new()
	detail_drawer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(detail_drawer)
	detail_drawer.anchor_bottom = 1.0
	detail_drawer.offset_right = lerpf(252, 306, clampf((float(settings.get("text_scale", 1.0)) - 1.0) / 0.35, 0, 1))
	detail_drawer.follow_focus = true
	detail_drawer.hide()
	var panel: PanelContainer = PanelContainer.new()
	var drawer_style := _style_box(Color(0.12, 0.09, 0.08, 0.96), HUD_BRASS, 8, 1)
	drawer_style.shadow_size = 0
	drawer_style.content_margin_left = 8
	drawer_style.content_margin_right = 8
	drawer_style.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	panel.add_theme_stylebox_override("panel", drawer_style)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_drawer.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var close := Button.new()
	close.text = "关闭面板"
	_style_table_button(close, true)
	close.pressed.connect(_toggle_drawer.bind(""))
	box.add_child(close)
	var combat := _drawer_section(box, "combat", "角色技能")
	skill_box = VBoxContainer.new()
	skill_box.add_theme_constant_override("separation", 6)
	combat.add_child(skill_box)
	combat.add_child(_section_label("你的状态"))
	status_box = HFlowContainer.new()
	status_box.add_theme_constant_override("h_separation", 6)
	status_box.add_theme_constant_override("v_separation", 4)
	combat.add_child(status_box)
	combat.add_child(_section_label("装备栏"))
	equipment_box = VBoxContainer.new()
	equipment_box.add_theme_constant_override("separation", 5)
	combat.add_child(equipment_box)
	var market_section := _drawer_section(box, "market", "公共市场")
	market_box = VBoxContainer.new()
	market_box.add_theme_constant_override("separation", 7)
	market_section.add_child(market_box)
	var log_section := _drawer_section(box, "log", "战斗记录")
	log_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = false
	log_label.scroll_active = true
	log_label.scroll_following = true
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.custom_minimum_size.y = 200
	log_label.add_theme_color_override("default_color", COLORS["muted"] as Color)
	log_section.add_child(log_label)


func _drawer_section(parent: Control, id: String, title: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 6)
	section.add_child(_section_label(title))
	parent.add_child(section)
	drawer_sections[id] = section
	return section


func _toggle_drawer(kind: String, focus_board: bool = true) -> void:
	drawer_kind = "" if kind == drawer_kind else kind
	detail_drawer.visible = not drawer_kind.is_empty()
	for id: String in drawer_sections:
		(drawer_sections[id] as Control).visible = id == drawer_kind
	_sync_equip_dock_visibility()
	_sync_targeting_arrow(false)
	if detail_drawer.visible:
		detail_drawer.scroll_vertical = 0
		var first_button := _first_enabled_button_in(drawer_sections[drawer_kind] as Control)
		if first_button == null:
			first_button = _first_enabled_button_in(detail_drawer)
		if first_button != null:
			first_button.grab_focus()
	elif focus_board:
		board_view.grab_focus()


func _build_hand_band() -> Control:
	var panel := _panel(Color("11151e"), HUD_BRASS)
	hand_band = panel
	var text_scale := float(settings.get("text_scale", 1.0))
	panel.custom_minimum_size.y = lerpf(190, 208, clampf((text_scale - 1.0) / 0.35, 0.0, 1.0))
	var panel_style: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	panel_style.corner_radius_top_left = 0
	panel_style.corner_radius_top_right = 0
	panel_style.border_width_top = 2
	panel_style.content_margin_left = 12
	panel_style.content_margin_right = 12
	panel_style.content_margin_top = 6
	panel_style.content_margin_bottom = 6
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var resource_column := VBoxContainer.new()
	resource_column.custom_minimum_size.x = 194
	resource_column.size_flags_vertical = Control.SIZE_SHRINK_END
	resource_column.add_theme_constant_override("separation", 4)
	row.add_child(resource_column)
	resources_box = GridContainer.new()
	resources_box.columns = 3
	resources_box.add_theme_constant_override("h_separation", 6)
	resources_box.add_theme_constant_override("v_separation", 5)
	resource_column.add_child(resources_box)
	var resource_rule := HSeparator.new()
	var resource_line := StyleBoxLine.new()
	resource_line.color = HUD_BRASS.darkened(0.25)
	resource_rule.add_theme_stylebox_override("separator", resource_line)
	resource_column.add_child(resource_rule)
	hand_count_label = _label("", 13, Color("d2be9f"))
	hand_count_label.tooltip_text = "I 查看卡牌"
	resource_column.add_child(hand_count_label)
	var hud_status_title := _label("状态", 12, COLORS["gold"] as Color)
	resource_column.add_child(hud_status_title)
	hud_status_box = HFlowContainer.new()
	hud_status_box.add_theme_constant_override("h_separation", 6)
	hud_status_box.add_theme_constant_override("v_separation", 3)
	resource_column.add_child(hud_status_box)
	var hand_column: VBoxContainer = VBoxContainer.new()
	hand_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_column.add_theme_constant_override("separation", 5)
	row.add_child(hand_column)
	var hint_bar := PanelContainer.new()
	hint_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hint_style := _style_box(Color("171d27"), HUD_BRASS.darkened(0.18), 6, 1)
	hint_style.border_width_left = 3
	hint_style.content_margin_left = 8.0
	hint_style.content_margin_right = 10.0
	hint_style.content_margin_top = 3.0
	hint_style.content_margin_bottom = 3.0
	hint_bar.add_theme_stylebox_override("panel", hint_style)
	hand_column.add_child(hint_bar)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	hint_bar.add_child(hint_row)
	action_hint_mark = PanelContainer.new()
	action_hint_mark.custom_minimum_size = Vector2(29, 29)
	var mark_style := _style_box(Color("3c2a1c"), COLORS["gold"] as Color, 7, 1)
	mark_style.content_margin_left = 4.0
	mark_style.content_margin_right = 4.0
	mark_style.content_margin_top = 4.0
	mark_style.content_margin_bottom = 4.0
	action_hint_mark.add_theme_stylebox_override("panel", mark_style)
	hint_row.add_child(action_hint_mark)
	action_hint_icon = _icon_rect("res://assets/third_party/lucide/sparkles.svg", 17)
	action_hint_icon.modulate = COLORS["gold"] as Color
	action_hint_mark.add_child(action_hint_icon)
	var hint_copy := VBoxContainer.new()
	hint_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_copy.add_theme_constant_override("separation", 0)
	hint_row.add_child(hint_copy)
	action_hint_kicker = _label("NEXT", 9, COLORS["gold"] as Color)
	action_hint_kicker.add_theme_font_override("font", _hud_heading_font())
	hint_copy.add_child(action_hint_kicker)
	action_hint_label = _label("", 14, HUD_PAPER)
	action_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	action_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint_copy.add_child(action_hint_label)
	var scroll: ScrollContainer = ScrollContainer.new()
	hand_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hand_column.add_child(scroll)
	hand_box = HBoxContainer.new()
	hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_box.add_theme_constant_override("separation", 8)
	hand_box.sort_children.connect(_arrange_fan, CONNECT_DEFERRED)
	scroll.add_child(hand_box)
	var end_column: VBoxContainer = VBoxContainer.new()
	end_column.custom_minimum_size.x = 184
	end_column.size_flags_vertical = Control.SIZE_SHRINK_END
	end_column.add_theme_constant_override("separation", 6)
	row.add_child(end_column)
	skills_button = Button.new()
	skills_button.text = "技能"
	skills_button.icon = load("res://assets/third_party/lucide/sparkles.svg") as Texture2D
	skills_button.custom_minimum_size.y = 36
	_style_table_button(skills_button)
	skills_button.pressed.connect(_toggle_drawer.bind("combat"))
	end_column.add_child(skills_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	end_column.add_child(actions)
	for item: Array in [["market", "商店", "shopping-bag"], ["log", "战报", "scroll-text"]]:
		var button := Button.new()
		button.text = String(item[1])
		button.icon = load("res://assets/third_party/lucide/%s.svg" % String(item[2])) as Texture2D
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", int(12.0 * float(settings.get("text_scale", 1.0))))
		button.pressed.connect(_toggle_drawer.bind(String(item[0])))
		actions.add_child(button)
		_style_table_button(button, true)
	end_turn_button = Button.new()
	end_turn_button.text = "结束回合"
	end_turn_button.custom_minimum_size.y = 42
	end_turn_button.add_theme_font_override("font", _hud_heading_font())
	var end_normal := _style_box(Color("dfa866"), Color("ffe8bd"), 6, 1)
	end_normal.shadow_size = 6
	end_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	end_turn_button.add_theme_stylebox_override("normal", end_normal)
	end_turn_button.add_theme_stylebox_override("hover", _style_box(Color("f4cc92"), Color("fff3d6"), 6, 2))
	end_turn_button.add_theme_stylebox_override("pressed", _style_box(Color("b48148"), HUD_BRASS, 6, 1))
	end_turn_button.add_theme_stylebox_override("disabled", _style_box(Color("28201a"), Color("554334"), 6, 1))
	end_turn_button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, Color("fff1c9"), 6, 2))
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		end_turn_button.add_theme_color_override(color_name, Color("1f160f"))
	end_turn_button.add_theme_color_override("font_disabled_color", COLORS["muted"] as Color)
	end_turn_button.pressed.connect(_submit_end_turn)
	end_column.add_child(end_turn_button)
	return panel


func _build_feedback_banner(body: Control) -> void:
	feedback_banner = PanelContainer.new()
	feedback_banner.name = "CombatFeedbackBanner"
	feedback_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_banner.visible = false
	feedback_banner.anchor_left = 0.5
	feedback_banner.anchor_right = 0.5
	feedback_banner.offset_left = -190
	feedback_banner.offset_right = 190
	feedback_banner.offset_top = 14
	feedback_banner.offset_bottom = 76
	var banner_style := _style_box(Color("111722"), HUD_BRASS, 9, 1)
	banner_style.border_width_top = 3
	banner_style.shadow_size = 14
	banner_style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	banner_style.content_margin_left = 12.0
	banner_style.content_margin_right = 12.0
	banner_style.content_margin_top = 6.0
	banner_style.content_margin_bottom = 6.0
	feedback_banner.add_theme_stylebox_override("panel", banner_style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	feedback_banner.add_child(row)
	feedback_banner_icon = _icon_rect("res://assets/third_party/lucide/zap.svg", 22)
	feedback_banner_icon.custom_minimum_size = Vector2(27, 27)
	feedback_banner_icon.modulate = COLORS["gold"] as Color
	row.add_child(feedback_banner_icon)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 0)
	row.add_child(copy)
	feedback_banner_title = _label("", 17, HUD_PAPER)
	feedback_banner_title.add_theme_font_override("font", _hud_heading_font())
	copy.add_child(feedback_banner_title)
	feedback_banner_detail = _label("", 11, COLORS["muted"] as Color)
	feedback_banner_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(feedback_banner_detail)
	body.add_child(feedback_banner)
	feedback_banner.pivot_offset = Vector2(190.0, 31.0)


func _refresh_action_hint_visual() -> void:
	if action_hint_icon == null or not is_instance_valid(action_hint_icon):
		return
	var text := action_hint_label.text
	var icon_name := "sparkles"
	var accent: Color = COLORS["gold"] as Color
	if text.contains("不足") or text.contains("不可") or text.contains("取消"):
		icon_name = "shield"
		accent = COLORS["danger"] as Color
	elif text.contains("移动") or text.contains("路径"):
		icon_name = "move"
		accent = Color("8bc8f2")
	elif text.contains("目标") or text.contains("高亮") or text.contains("方向"):
		icon_name = "zap"
		accent = Color("f2c46f")
	elif text.contains("结算") or text.contains("决策"):
		icon_name = "sparkles"
		accent = Color("bca9f4")
	action_hint_icon.texture = load("res://assets/third_party/lucide/%s.svg" % icon_name) as Texture2D
	action_hint_icon.modulate = accent
	action_hint_kicker.add_theme_color_override("font_color", accent)
	var mark_style := action_hint_mark.get_theme_stylebox("panel") as StyleBoxFlat
	if mark_style != null:
		mark_style.bg_color = Color(accent.r, accent.g, accent.b, 0.18)
		mark_style.border_color = accent


func _show_feedback_banner(event: Dictionary) -> void:
	if feedback_banner == null or not is_instance_valid(feedback_banner):
		return
	var event_type := String(event.get("type", ""))
	if event_type not in ["damage", "healed", "defeated", "action_canceled", "armor_changed"]:
		return
	var payload: Dictionary = event.get("payload", {}) as Dictionary
	var amount := int(payload.get("amount", 0))
	var title := ""
	var detail := ""
	var accent: Color = COLORS["gold"] as Color
	var icon_name := "zap"
	var target_id := int(payload.get("target_id", payload.get("player_id", -1)))
	var target_name := ""
	if target_id >= 0 and state != null:
		target_name = tr(String((state.call("player", target_id) as Dictionary).get("name", "")))
	match event_type:
		"damage":
			title = tr("命中 · %d") % amount
			accent = COLORS["danger"] as Color
			icon_name = "zap"
			detail = target_name if not target_name.is_empty() else tr("目标")
		"healed":
			title = tr("恢复 · %d") % amount
			accent = COLORS["success"] as Color
			icon_name = "heart"
			detail = target_name if not target_name.is_empty() else tr("队伍")
		"defeated":
			title = tr("击败")
			accent = COLORS["gold"] as Color
			icon_name = "sparkles"
			detail = target_name
		"action_canceled":
			title = tr("行动被抵消")
			accent = Color("c8a8e9")
			icon_name = "shield"
			detail = target_name
		"armor_changed":
			title = tr("护甲") + (" +%d" % amount if amount >= 0 else " %d" % amount)
			accent = Color("d4dce9")
			icon_name = "shield"
			detail = target_name
	if title.is_empty():
		return
	feedback_banner_title.text = title
	feedback_banner_detail.text = detail
	feedback_banner_icon.texture = load("res://assets/third_party/lucide/%s.svg" % icon_name) as Texture2D
	feedback_banner_icon.modulate = accent
	var style := feedback_banner.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = accent
		style.border_width_top = 3
	feedback_banner.modulate = Color(1, 1, 1, 1)
	feedback_banner.show()
	if feedback_banner_tween != null and feedback_banner_tween.is_valid():
		feedback_banner_tween.kill()
	feedback_banner.modulate.a = 0.0
	var reduced_motion := bool(settings.get("reduced_motion", false))
	feedback_banner.scale = Vector2.ONE if reduced_motion else Vector2(0.86, 0.86)
	feedback_banner_icon.scale = Vector2.ONE if reduced_motion else Vector2(0.72, 0.72)
	feedback_banner_tween = create_tween().bind_node(feedback_banner)
	if reduced_motion:
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 1.0, 0.12)
		feedback_banner_tween.tween_interval(0.18)
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 0.0, 0.22)
	else:
		feedback_banner_tween.set_parallel(true)
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 1.0, 0.10)
		feedback_banner_tween.tween_property(feedback_banner, "scale", Vector2(1.08, 1.08), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.tween_property(feedback_banner_icon, "scale", Vector2(1.22, 1.22), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.set_parallel(false)
		feedback_banner_tween.tween_property(feedback_banner, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.tween_property(feedback_banner_icon, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.tween_interval(0.68)
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 0.0, 0.24)
	feedback_banner_tween.finished.connect(feedback_banner.hide)


func _refresh_match_ui() -> void:
	if state == null or board_view == null:
		return
	summary_label.text = String(state.call("summary"))
	_refresh_resources()
	_refresh_statuses()
	_refresh_equipment()
	_refresh_opponents()
	_refresh_hand()
	_refresh_skills()
	_refresh_market()
	_refresh_log()
	_refresh_interactions()
	_refresh_blocking_modal()
	board_view.set_match_state(state)
	_refresh_area_panel()
	_sync_equip_dock_visibility()
	_sync_targeting_arrow(false)
	_refresh_turn_phase()
	board_view.queue_redraw()
	if bool(state.get("finished")):
		action_hint_label.text = ""
	elif _required_actor_id() != 0:
		action_hint_label.text = "%s 正在决策" % String((state.call("player", _required_actor_id()) as Dictionary).get("name", "AI"))
	elif modal_layer.visible and not settings_open:
		action_hint_label.text = modal_title.text
	elif _is_pilot_destination_choice():
		action_hint_label.text = "飞行员 · 点击高亮格预览路线"
	elif area_panel.visible:
		if not board_view.displacement_preview.is_empty():
			action_hint_label.text = "预览击退 · 确认后出牌"
		else:
			action_hint_label.text = area_hint.text if area_hint.text == "选择技能发动方式" else "选择攻击方向"
	elif (board_view as BoardView3D).presenting_thunderstorm(0):
		action_hint_label.text = "雷暴正在结算"
	elif (board_view as BoardView3D).presenting_ginger(0):
		action_hint_label.text = "强攻正在结算"
	elif not aimed_cells.is_empty():
		if _is_reclaim_tile_choice():
			var request: Dictionary = state.get("pending_skill_choice")
			action_hint_label.text = "开垦 · 已选 %d/3 · 选择高亮地块" % (request.get("chosen_tiles", []) as Array).size()
		else:
			_preview_aim_cell(board_view.keyboard_cell)
	elif not selected_target_commands.is_empty():
		_preview_board_cell(board_view.keyboard_cell)
	elif int(state.get("completed_rounds")) == 0 and not move_commands.is_empty():
		action_hint_label.text = "点高亮格预览路线，再点一次移动"
	elif not move_commands.is_empty():
		action_hint_label.text = "点手牌查看射程，点高亮格预览移动"
	else:
		action_hint_label.text = "从手牌选牌，或结束回合"


func _refresh_turn_phase() -> void:
	var active: Dictionary = state.call("current_player")
	var owner := int(active.get("id", -1))
	var finished := bool(state.get("finished"))
	var pending_discard: Dictionary = state.get("pending_discard")
	var pending_choice: Dictionary = state.get("pending_skill_choice")
	var pending_action: Dictionary = state.get("pending_action")
	var choice_kind := String(pending_choice.get("kind", ""))
	var ending := String(pending_discard.get("reason_id", "")) == "end_turn" or choice_kind == "q_thunder_guard_end_decision" or bool(pending_choice.get("from_end_turn", false))
	var acting_for_us := _required_actor_id() == 0
	var phase_color := HUD_PAPER
	end_turn_button.text = "等待你的回合"
	if finished:
		turn_phase_label.text = "对局已结束"
		end_turn_button.text = "对局已结束"
	elif owner != 0:
		turn_phase_label.text = tr("%s 的回合") % tr(String(active.get("name", "AI")))
		phase_color = COLORS["muted"]
		if acting_for_us:
			turn_phase_label.text = "对手回合 · 轮到你响应" if not pending_action.is_empty() else "对手回合 · 轮到你选择"
			phase_color = COLORS["gold"]
			end_turn_button.text = "先完成选择"
	elif ending:
		turn_phase_label.text = "正在结束你的回合"
		phase_color = COLORS["gold"]
		end_turn_button.text = "正在交接"
	elif end_turn_button.disabled:
		var preparing := bool(state.get("profession_choice_pending")) or choice_kind in ["q_thunder_guard_offer", "q_thunder_guard_category", "na1_foresight_draw"]
		turn_phase_label.text = "你的回合 · 准备" if preparing else "你的回合 · 结算中"
		end_turn_button.text = "先完成选择" if acting_for_us else "等待结算"
	else:
		turn_phase_label.text = "你的回合 · 可行动"
		phase_color = HUD_PAPER
		end_turn_button.text = "结束回合"
	end_turn_button.tooltip_text = "交给下一名角色。超出手牌上限时，先选择弃牌。" if not end_turn_button.disabled else turn_phase_label.text
	if not end_turn_button.disabled:
		end_turn_button.tooltip_text += "\n" + tr("空格键")
	turn_phase_label.add_theme_color_override("font_color", phase_color)
	if not finished and turn_owner_id >= 0 and owner >= 0 and owner != turn_owner_id and (owner == 0 or turn_owner_id == 0):
		audio_feedback.play_turn_handoff(owner == 0)
		_show_turn_handoff_banner(owner == 0)
		if not bool(settings.get("reduced_motion", false)):
			if turn_cue != null and turn_cue.is_valid():
				turn_cue.kill()
			turn_phase_label.modulate.a = 0.68
			turn_cue = create_tween().bind_node(turn_phase_label)
			turn_cue.tween_property(turn_phase_label, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	turn_owner_id = owner


func _show_turn_handoff_banner(is_your_turn: bool) -> void:
	if feedback_banner == null or not is_instance_valid(feedback_banner):
		return
	feedback_banner_title.text = tr("你的回合 · 可行动") if is_your_turn else tr("对手回合 · 轮到你选择")
	feedback_banner_detail.text = tr("选择手牌、技能或移动格") if is_your_turn else tr("准备响应或观察对手行动")
	feedback_banner_icon.texture = load("res://assets/third_party/lucide/sparkles.svg" if is_your_turn else "res://assets/third_party/lucide/eye-off.svg") as Texture2D
	var accent := COLORS["gold"] as Color if is_your_turn else COLORS["muted"] as Color
	feedback_banner_icon.modulate = accent
	var style := feedback_banner.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = accent
		style.border_width_top = 3
	feedback_banner.show()
	if feedback_banner_tween != null and feedback_banner_tween.is_valid():
		feedback_banner_tween.kill()
	feedback_banner.modulate.a = 0.0
	var reduced_motion := bool(settings.get("reduced_motion", false))
	feedback_banner.scale = Vector2.ONE if reduced_motion else Vector2(0.90, 0.90)
	feedback_banner_icon.scale = Vector2.ONE if reduced_motion else Vector2(0.82, 0.82)
	feedback_banner_tween = create_tween().bind_node(feedback_banner)
	if reduced_motion:
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 1.0, 0.14)
		feedback_banner_tween.tween_interval(0.20)
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 0.0, 0.24)
	else:
		feedback_banner_tween.set_parallel(true)
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 1.0, 0.13)
		feedback_banner_tween.tween_property(feedback_banner, "scale", Vector2(1.06, 1.06), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.tween_property(feedback_banner_icon, "scale", Vector2(1.16, 1.16), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.set_parallel(false)
		feedback_banner_tween.tween_property(feedback_banner, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.tween_property(feedback_banner_icon, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		feedback_banner_tween.tween_interval(0.68)
		feedback_banner_tween.tween_property(feedback_banner, "modulate:a", 0.0, 0.24)
	feedback_banner_tween.finished.connect(feedback_banner.hide)

func _refresh_resources() -> void:
	_clear_children(resources_box)
	var human: Dictionary = state.call("player", 0) as Dictionary
	resources_box.add_child(_resource_chip("生命", "%d/%d" % [int(human.get("health", 0)), int(human.get("max_health", 0))], Color("f3a69b")))
	resources_box.add_child(_resource_chip("体力", "%d/%d" % [int(human.get("stamina", 0)), int(human.get("max_stamina", 0))], Color("e7bb86"), "体力；回合外视为0"))
	resources_box.add_child(_resource_chip("法力", "%d/%d" % [int(human.get("mana", 0)), int(human.get("max_mana", 0))], Color("9dbde3"), "法力；回合外视为0"))
	resources_box.add_child(_resource_chip("护甲", str(int(human.get("armor", 0))), Color("c5cbd4")))
	resources_box.add_child(_resource_chip("金币", str(int(human.get("coins", 0))), COLORS["gold"] as Color))


func _refresh_statuses() -> void:
	_clear_children(status_box)
	_clear_children(hud_status_box)
	if dock_status_box != null:
		_clear_children(dock_status_box)
	var human: Dictionary = state.call("player", 0) as Dictionary
	var statuses: Dictionary = human.get("statuses", {}) as Dictionary
	for status_id: String in statuses:
		var definition: Dictionary = catalog.call("status", status_id) as Dictionary
		var value := "%s ×%d" % [String(definition.get("name", status_id)), int(statuses[status_id])]
		var tip := String(definition.get("description", ""))
		var color := _status_color(status_id)
		status_box.add_child(_status_chip(_status_icon(status_id), value, tip, color))
		hud_status_box.add_child(_status_chip(_status_icon(status_id), value, tip, color))
		if dock_status_box != null:
			dock_status_box.add_child(_status_chip(_status_icon(status_id), value, tip, color))
	var modifiers: Dictionary = human.get("modifiers", {}) as Dictionary
	for modifier_id: String in modifiers:
		var modifier_name: String = "祈祷" if modifier_id == "free_cast" else "回声"
		var modifier_description: String = "下一张牌费用为0。" if modifier_id == "free_cast" else "下一张伤害牌额外造成1点伤害。"
		status_box.add_child(_status_chip("res://assets/third_party/lucide/sparkles.svg", modifier_name, modifier_description, COLORS["gold"] as Color))
		hud_status_box.add_child(_status_chip("res://assets/third_party/lucide/sparkles.svg", modifier_name, modifier_description, COLORS["gold"] as Color))
		if dock_status_box != null:
			dock_status_box.add_child(_status_chip("res://assets/third_party/lucide/sparkles.svg", modifier_name, modifier_description, COLORS["gold"] as Color))
	if int(human.get("flash", 0)) > 0:
		var flash_value := "闪光 ×%d" % int(human.get("flash", 0))
		var flash_tip := "免疫混乱；每回合第一张攻击牌伤害+1，且不获得隐匿攻击增益。"
		status_box.add_child(_status_chip("res://assets/third_party/lucide/sparkles.svg", flash_value, flash_tip, COLORS["gold"] as Color))
		hud_status_box.add_child(_status_chip("res://assets/third_party/lucide/sparkles.svg", flash_value, flash_tip, COLORS["gold"] as Color))
		if dock_status_box != null:
			dock_status_box.add_child(_status_chip("res://assets/third_party/lucide/sparkles.svg", flash_value, flash_tip, COLORS["gold"] as Color))
	var has_statuses := status_box.get_child_count() > 0
	if dock_status_box != null:
		dock_status_box.visible = has_statuses
	if dock_status_divider != null:
		dock_status_divider.visible = has_statuses
	if not has_statuses:
		var empty_label: Label = _label("无状态效果", 13, COLORS["muted"] as Color)
		status_box.add_child(empty_label)
		var hud_empty: Label = _label("无", 12, COLORS["muted"] as Color)
		hud_status_box.add_child(hud_empty)


func _make_equipment_slot_button(slot: String, equipment: Dictionary, durability: Dictionary, compact: bool) -> Button:
	var slot_name := {"weapon": "武器", "armor": "防具", "accessory": "饰品"}.get(slot, slot) as String
	var slot_icon := {"weapon": "swords", "armor": "shield", "accessory": "sparkles"}.get(slot, "shield") as String
	var card_id := String(equipment.get(slot, ""))
	var row := CardInspectButtonScript.new()
	row.custom_minimum_size.y = 36 if compact else 44
	row.focus_mode = Control.FOCUS_NONE
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.clip_text = false
	row.add_theme_font_size_override("font_size", int((12.0 if compact else 13.0) * float(settings.get("text_scale", 1.0))))
	if card_id.is_empty():
		row.disabled = true
		row.text = tr("%s · 空") % tr(slot_name)
		row.icon = load("res://assets/third_party/lucide/%s.svg" % slot_icon) as Texture2D
		row.add_theme_constant_override("icon_max_width", 14)
		var empty_style := _style_box(Color(0.09, 0.075, 0.07, 0.72), Color(0.28, 0.23, 0.19, 0.65), 6, 1)
		empty_style.content_margin_left = 8.0
		empty_style.content_margin_right = 8.0
		empty_style.content_margin_top = 4.0
		empty_style.content_margin_bottom = 4.0
		row.add_theme_stylebox_override("disabled", empty_style)
		row.add_theme_color_override("font_disabled_color", Color("b2aaa1"))
	else:
		var definition: Dictionary = state.call("equipped_definition", 0, slot) as Dictionary
		var durability_state: Dictionary = durability.get(slot, {}) as Dictionary
		var current := int(durability_state.get("current", -1))
		var maximum := int(durability_state.get("maximum", -1))
		var durability_text := tr("耐久 ∞") if maximum < 0 else tr("耐久 %d/%d") % [current, maximum]
		var badge := _card_identity_badge(definition)
		var item_name := tr(String(definition.get("name", card_id)))
		row.text = "%s · %s\n%s%s" % [tr(slot_name), item_name, (badge + " · ") if not badge.is_empty() else "", durability_text]
		row.tooltip_text = "%s\n%s\n%s" % [_card_identity_text(definition), durability_text, String(definition.get("source_text", definition.get("description", "")))]
		row.set_card_preview(definition, badge, durability_text, float(settings.get("text_scale", 1.0)))
		if row.icon == null:
			row.icon = load("res://assets/third_party/lucide/%s.svg" % slot_icon) as Texture2D
		row.add_theme_constant_override("icon_max_width", 26 if compact else 32)
		var active_style := _style_box(Color("2c2119"), COLORS["gold"] as Color, 6, 1)
		active_style.border_width_left = 3
		active_style.content_margin_left = 8.0
		active_style.content_margin_right = 8.0
		active_style.content_margin_top = 4.0
		active_style.content_margin_bottom = 4.0
		var hover_style := active_style.duplicate() as StyleBoxFlat
		hover_style.bg_color = Color("3d2e22")
		hover_style.border_color = Color("ffe4a3")
		row.add_theme_stylebox_override("normal", active_style)
		row.add_theme_stylebox_override("hover", hover_style)
		row.add_theme_stylebox_override("pressed", active_style)
		row.add_theme_color_override("font_color", HUD_PAPER)
		row.add_theme_color_override("font_hover_color", Color("fff4dc"))
	return row


func _refresh_equipment() -> void:
	_clear_children(equipment_box)
	if dock_equipment_box != null:
		_clear_children(dock_equipment_box)
	var human: Dictionary = state.call("player", 0) as Dictionary
	var equipment: Dictionary = human.get("equipment", {}) as Dictionary
	var durability: Dictionary = human.get("equipment_durability", {}) as Dictionary
	for slot: String in ["weapon", "armor", "accessory"]:
		equipment_box.add_child(_make_equipment_slot_button(slot, equipment, durability, false))
		if dock_equipment_box != null:
			dock_equipment_box.add_child(_make_equipment_slot_button(slot, equipment, durability, true))


func _refresh_opponents() -> void:
	_clear_children(opponents_box)
	var active_id := int(state.get("active_player_index"))
	var finished := bool(state.get("finished"))
	for player_id: int in range(1, 4):
		var opponent: Dictionary = state.call("player", player_id) as Dictionary
		var row: Button = Button.new()
		row.custom_minimum_size = Vector2(112, 44)
		_style_table_button(row, true)
		row.add_theme_font_size_override("font_size", int(11.5 * float(settings.get("text_scale", 1.0))))
		var alive := bool(opponent.get("alive", false))
		var is_acting := alive and not finished and player_id == active_id
		var status_color: Color = COLORS["ink"] if alive else COLORS["muted"]
		var flash_text := " · 闪光 %d" % int(opponent.get("flash", 0)) if int(opponent.get("flash", 0)) > 0 else ""
		var status_text := _opponent_status_marks(opponent)
		var name_text := tr(String(opponent.get("name", "")))
		var hp := int(opponent.get("health", 0))
		var max_hp := maxi(1, int(opponent.get("max_health", 1)))
		var health_text := tr("生命 %d/%d") % [hp, max_hp]
		var marks_inline := ""
		row.text = "%s\n%s%s" % [name_text, health_text, marks_inline] if alive else "%s\n%s" % [name_text, tr("已淘汰")]
		if is_acting:
			row.text = "%s\n%s%s" % [tr("%s · 行动中") % name_text, health_text, marks_inline]
			var acting_style := _style_box(Color("453120"), COLORS["gold"] as Color, 6, 2)
			acting_style.shadow_size = 0
			acting_style.shadow_color = Color(0.88, 0.72, 0.31, 0.28)
			row.add_theme_stylebox_override("normal", acting_style)
			row.add_theme_stylebox_override("hover", _style_box(Color("563e28"), Color("ffe39b"), 6, 2))
		elif alive and float(hp) / float(max_hp) <= 0.35:
			row.add_theme_stylebox_override("normal", _style_box(Color("2d1919"), Color("9e4a47"), 6, 1))
		row.add_theme_color_override("font_color", status_color)
		for style_name: String in ["normal", "pressed", "hover", "disabled"]:
			var compact_style := row.get_theme_stylebox(style_name).duplicate() as StyleBoxFlat
			compact_style.content_margin_top = 1
			compact_style.content_margin_bottom = 5
			compact_style.content_margin_left = 6
			compact_style.content_margin_right = 6
			row.add_theme_stylebox_override(style_name, compact_style)
		if alive:
			_health_line(row, hp, max_hp)
			if not status_text.is_empty() or not flash_text.is_empty():
				var badge := _label(status_text.strip_edges() + (" ✦" if not flash_text.is_empty() else ""), 12, HUD_PAPER)
				badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
				badge.add_theme_stylebox_override("normal", _style_box(Color("303940"), Color("52616d"), 4, 1))
				var capsule := badge.get_theme_stylebox("normal") as StyleBoxFlat
				capsule.set_content_margin_all(3)
				row.add_child(badge)
				badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
				badge.position.x -= 8
				var reserve := badge.get_combined_minimum_size().x + 9
				for style_name: String in ["normal", "pressed", "hover"]:
					(row.get_theme_stylebox(style_name) as StyleBoxFlat).content_margin_right = reserve
		row.tooltip_text = "点击查看最近5张公开出牌"
		if not status_text.is_empty():
			row.tooltip_text += "\n" + status_text.strip_edges()
		if not flash_text.is_empty():
			row.tooltip_text += "\n" + flash_text
		row.pressed.connect(_show_player_history.bind(player_id))
		opponents_box.add_child(row)


func _health_line(parent: Control, hp: int, maximum: int) -> void:
	var track := ColorRect.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.color = Color("503439")
	parent.add_child(track)
	track.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	track.offset_left = 6
	track.offset_right = -6
	track.offset_top = -6
	track.offset_bottom = -3
	var fill := ColorRect.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.color = Color("ec766b") if hp * 3 <= maximum else Color("8cc7a0")
	track.add_child(fill)
	fill.anchor_right = clampf(float(hp) / maxi(1, maximum), 0.0, 1.0)
	fill.anchor_bottom = 1


func _opponent_status_marks(opponent: Dictionary) -> String:
	var marks := ""
	var armor := int(opponent.get("armor", 0))
	if armor > 0:
		marks += "  ◈%d" % armor
	var statuses: Dictionary = opponent.get("statuses", {}) as Dictionary
	for id: String in ["paralyze", "bleed", "poison", "confusion", "hidden", "scorch"]:
		if int(statuses.get(id, 0)) > 0:
			marks += String({"paralyze": " ↯", "bleed": " ♦", "poison": " ☣", "confusion": " ?", "hidden": " ◌", "scorch": " ▲"}[id])
	return marks


func _refresh_hand() -> void:
	_clear_children(hand_box)
	var human: Dictionary = state.call("player", 0) as Dictionary
	var legal: Array[Dictionary] = state.call("legal_commands", 0) as Array[Dictionary]
	var display_hand: Array = (human.get("hand", []) as Array).duplicate()
	var purchased_count: int = (human.get("purchased_hand", []) as Array).size()
	hand_count_label.text = tr("手牌 %d 张") % display_hand.size()
	if purchased_count > 0:
		hand_count_label.text += tr(" · 保留 %d 张") % purchased_count
	display_hand.append_array(human.get("purchased_hand", []) as Array)
	var current_ids: Array[String] = []
	for value: Variant in display_hand:
		current_ids.append(String(value))
	var newly_drawn: Array[String] = []
	if hand_initialized:
		var previous: Array[String] = last_hand_ids.duplicate()
		for card_id: String in current_ids:
			if previous.has(card_id):
				previous.erase(card_id)
			else:
				newly_drawn.append(card_id)
	last_hand_ids = current_ids
	hand_initialized = true
	for card_index: int in display_hand.size():
		var card_value: Variant = display_hand[card_index]
		var card_id: String = String(card_value)
		var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
		definition = definition.duplicate()
		definition["cost"] = state.call("presentation_cost", 0, definition)
		var button: HandCard = HandCardScript.new() as HandCard
		var source_label: String = " · 商店保留" if card_index >= display_hand.size() - purchased_count else ""
		var identity_badge := _card_identity_badge(definition)
		var identity_prefix := "%s · " % identity_badge if not identity_badge.is_empty() else "旧版牌 · "
		button.text = "%s%s%s\n%s · %s" % [identity_prefix, String(definition.get("name", card_id)), source_label, _cost_text(definition), _range_text(definition, 0)]
		button.configure(definition, identity_badge, _cost_text(definition), _range_text(definition, 0), not source_label.is_empty(), float(settings.get("text_scale", 1.0)))
		button.tooltip_text = "%s\n%s\n%s · %s\n%s" % [String(definition.get("name", card_id)), _card_identity_text(definition), _cost_text(definition), _range_text(definition, 0), String(definition.get("description", ""))]
		var playable := _has_definition_command(legal, MatchCommandScript.PLAY_CARD, card_id)
		var range_preview_available := String(definition.get("category", "")) == "attack" and _required_actor_id() == 0
		button.disabled = not playable and not range_preview_available
		button.modulate = Color.WHITE if playable else (Color(0.88, 0.88, 0.90) if not button.disabled else Color(0.58, 0.58, 0.62, 0.90))
		button.set_meta("card_id", card_id)
		var selected_card: bool = false
		for target_command: Dictionary in selected_target_commands:
			var target_payload: Dictionary = target_command.get("payload", {}) as Dictionary
			if String(target_command.get("type", "")) == MatchCommandScript.PLAY_CARD and String(target_payload.get("card_id", "")) == card_id:
				selected_card = true
				break
		var fan := clampf((card_index - (display_hand.size() - 1) * 0.5) / 3.0, -1.0, 1.0)
		button.set_pose(deg_to_rad(fan * 2.4), selected_card, bool(settings.get("reduced_motion", false)))
		button.mouse_entered.connect(_arrange_fan.bind(button))
		button.mouse_exited.connect(_arrange_fan)
		button.focus_entered.connect(_arrange_fan.bind(button))
		button.focus_exited.connect(_arrange_fan)
		button.pressed.connect(_select_card.bind(card_id))
		button.gui_input.connect(_on_hand_card_input.bind(button))
		hand_box.add_child(button)
	if not newly_drawn.is_empty():
		if audio_feedback != null:
			audio_feedback.play_draw()
		if not bool(settings.get("reduced_motion", false)):
			_animate_new_cards.call_deferred(newly_drawn)


func _arrange_fan(raised: HandCard = null) -> void:
	if not is_instance_valid(hand_box) or not hand_box.is_inside_tree():
		return
	for card: HandCard in hand_box.get_children():
		var shift := 0.0
		if raised != null and absi(card.get_index() - raised.get_index()) == 1:
			shift = signf(card.get_index() - raised.get_index()) * 7.0
		card.arrange(shift, raised == null)


func _animate_new_cards(card_ids: Array[String]) -> void:
	if card_motion_layer == null or not is_instance_valid(card_motion_layer):
		return
	await get_tree().process_frame
	if card_motion_layer == null or not is_instance_valid(card_motion_layer) or bool(settings.get("reduced_motion", false)):
		return
	if hand_box.size.x > hand_scroll.size.x:
		hand_scroll.scroll_horizontal = int(hand_box.size.x - hand_scroll.size.x)
		await get_tree().process_frame
	var remaining: Array[String] = card_ids.duplicate()
	for child: Node in hand_box.get_children():
		if not child is HandCard or not remaining.has(String(child.get_meta("card_id", ""))):
			continue
		var card_id: String = String(child.get_meta("card_id", ""))
		remaining.erase(card_id)
		var card: HandCard = child as HandCard
		var destination: Vector2 = card.global_position - card_motion_layer.global_position
		var origin: Vector2 = hand_band.get_global_rect().position - card_motion_layer.global_position + Vector2(18, 16)
		var ghost: HandCard = _make_card_ghost(card_id)
		ghost.position = origin
		ghost.rotation = -0.16
		ghost.scale = Vector2.ONE * 0.42
		ghost.modulate.a = 0.0
		card.modulate.a = 0.0
		var final_modulate: Color = Color.WHITE if not card.disabled else Color(0.80, 0.82, 0.86)
		var card_ref: WeakRef = weakref(card)
		var ghost_ref: WeakRef = weakref(ghost)
		var tween: Tween = create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		var delay: float = float(card_ids.size() - remaining.size() - 1) * 0.045
		tween.tween_property(ghost, "modulate:a", 1.0, 0.04).set_delay(delay)
		tween.tween_property(ghost, "position", destination, 0.26).set_delay(delay)
		tween.tween_property(ghost, "scale", Vector2.ONE, 0.26).set_delay(delay)
		tween.tween_property(ghost, "rotation", card.rotation, 0.26).set_delay(delay)
		tween.finished.connect(_finish_new_card_animation.bind(card_ref, ghost_ref, final_modulate))
		if remaining.is_empty():
			break


func _finish_new_card_animation(card_ref: WeakRef, ghost_ref: WeakRef, final_modulate: Color) -> void:
	var live_card: HandCard = card_ref.get_ref() as HandCard
	var live_ghost: HandCard = ghost_ref.get_ref() as HandCard
	if live_card != null and is_instance_valid(live_card):
		live_card.modulate = final_modulate
	if live_ghost != null and is_instance_valid(live_ghost):
		live_ghost.queue_free()


func _queue_play_visual(event: Dictionary) -> void:
	if card_motion_layer == null or not is_instance_valid(card_motion_layer):
		return
	if String(event.get("type", "")) not in ["card_played", "response_played"]:
		return
	var payload: Dictionary = event.get("payload", {}) as Dictionary
	var card_id: String = String(payload.get("card_id", ""))
	if card_id.is_empty():
		return
	var player_id := int(payload.get("player_id", -1))
	if player_id < 0:
		return
	last_play_player = player_id
	var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
	var battle_board := board_view as BoardView3D
	if battle_board != null:
		var copied_id := String(payload.get("copied_card_id", ""))
		var copied_definition: Dictionary = catalog.call("resolve_card", copied_id) if not copied_id.is_empty() else {}
		battle_board.show_card_activation(payload, copied_definition if not copied_definition.is_empty() else definition)
	var actor: Dictionary = state.call("player", player_id) as Dictionary
	var cat_accent: Color = HandCardScript.CATEGORY_COLORS.get(String(definition.get("category", "skill")), COLORS["gold"]) as Color
	var lp_style := _style_box(Color("241a15"), HUD_BRASS, 6, 1)
	lp_style.border_width_left = 4
	lp_style.border_color = cat_accent
	lp_style.shadow_size = 8
	lp_style.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	last_play_button.add_theme_stylebox_override("normal", lp_style)
	last_play_button.text = "%s · %s" % [String(actor.get("name", "")), String(definition.get("name", card_id))]
	last_play_button.tooltip_text = "点击查看最近5张公开出牌"
	last_play_button.call("set_card_preview", definition, _card_identity_badge(definition), _range_text(definition, player_id), float(settings.get("text_scale", 1.0)))
	last_play_button.show()
	if not bool(settings.get("reduced_motion", false)):
		last_play_button.modulate = Color(1.35, 1.25, 1.05, 1.0)
		var lp_tween := create_tween().bind_node(last_play_button)
		lp_tween.tween_property(last_play_button, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if battle_board != null and battle_board.announce_signature_card(String(actor.get("name", "")), definition):
		return
	var origin := board_view.get_global_rect().get_center()
	if player_id == 0:
		for child: Node in hand_box.get_children():
			if child is HandCard and String(child.get_meta("card_id", "")) == card_id:
				origin = (child as HandCard).global_position
				break
	var target_id := int(payload.get("target_id", -1))
	var logical_id := String(definition.get("card_id", definition.get("id", "")))
	if logical_id in ["scatter_new", "suppress_new"] or not (state.call("card_area_options", card_id) as Array).is_empty():
		target_id = -1
	pending_card_visuals.append({"card_id": card_id, "source": origin, "player_id": player_id, "target_id": target_id})


func _open_last_play() -> void:
	_show_player_history(last_play_player)


func _animate_played_cards() -> void:
	if play_visual_running or card_motion_layer == null or not is_instance_valid(card_motion_layer):
		return
	play_visual_running = true
	var layer := card_motion_layer
	while not pending_card_visuals.is_empty():
		var visual: Dictionary = pending_card_visuals.pop_front() as Dictionary
		var definition: Dictionary = catalog.call("resolve_card", String(visual["card_id"])) as Dictionary
		var accent: Color = HandCardScript.CATEGORY_COLORS.get(String(definition.get("category", "skill")), COLORS["gold"]) as Color
		var reveal := Control.new()
		reveal.name = "PlayedCardReveal"
		reveal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reveal.z_index = 1
		layer.add_child(reveal)
		var actor: Dictionary = state.call("player", int(visual["player_id"])) as Dictionary
		var caption_panel := PanelContainer.new()
		caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption_panel.custom_minimum_size = Vector2(320, 32)
		var caption_style := _style_box(Color("1a120f"), accent, 6, 2)
		caption_style.content_margin_top = 3.0
		caption_style.content_margin_bottom = 3.0
		caption_style.shadow_size = 10
		caption_style.shadow_color = Color(accent.r, accent.g, accent.b, 0.42)
		caption_panel.add_theme_stylebox_override("panel", caption_style)
		reveal.add_child(caption_panel)
		var caption := _label(String(actor.get("name", "")), 17, Color("fff3dc"))
		caption.add_theme_font_override("font", _hud_heading_font())
		caption.name = "PlayedBy"
		var target_id := int(visual["target_id"])
		if target_id >= 0:
			var target: Dictionary = state.call("player", target_id) as Dictionary
			caption.text += " → " + String(target.get("name", ""))
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.custom_minimum_size.x = 320
		caption_panel.add_child(caption)
		var card: HandCard = HandCardScript.new() as HandCard
		card.name = "PlayedCard"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.focus_mode = Control.FOCUS_NONE
		card.configure(definition, _card_identity_badge(definition), _cost_text(definition), _range_text(definition, int(visual["player_id"])), false, float(settings.get("text_scale", 1.0)), true)
		card.position.y = 34
		reveal.add_child(card)
		await get_tree().process_frame
		if not is_instance_valid(layer) or layer != card_motion_layer or not is_instance_valid(reveal):
			return
		card.size = card.custom_minimum_size
		var board_rect := board_view.get_global_rect()
		var playfield_right: float = float(board_view.call("playfield_right")) + board_rect.position.x
		var available := Vector2(maxf(0.0, board_rect.end.x - playfield_right - 20), board_rect.size.y - 62)
		var factor := minf(1.0, minf(available.x / 320.0, available.y / (card.size.y + 34)))
		reveal.scale = Vector2.ONE * factor
		var destination := Vector2(playfield_right + 10 + (available.x - 320 * factor) * 0.5, board_rect.position.y + 56) - layer.global_position
		reveal.position = destination
		if bool(settings.get("reduced_motion", false)):
			await get_tree().create_timer(PLAY_REVEAL_SECONDS).timeout
		else:
			reveal.position = visual["source"] as Vector2 - layer.global_position
			reveal.scale = Vector2.ONE * (factor * 0.62)
			reveal.rotation = -0.09
			reveal.modulate.a = 0.0
			var entrance := create_tween().set_parallel(true)
			entrance.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			entrance.tween_property(reveal, "position", destination, 0.18)
			entrance.tween_property(reveal, "scale", Vector2.ONE * factor, 0.18)
			entrance.tween_property(reveal, "rotation", 0.0, 0.18)
			entrance.tween_property(reveal, "modulate:a", 1.0, 0.11)
			var card_center := destination + Vector2(160.0, 34.0 + card.size.y * 0.45) * factor
			var vfx: CardCastVfxScript = CardCastVfxScript.new()
			layer.add_child(vfx)
			vfx.spawn_burst(card_center, accent, 210.0, 84.0 * factor)
			var battle_board := board_view as BoardView3D
			if battle_board != null:
				var focus_seat := target_id if target_id >= 0 else int(visual["player_id"])
				var board_target := board_rect.position + battle_board.player_screen_chest(focus_seat) - layer.global_position
				vfx.spawn_arc(visual["source"] as Vector2 - layer.global_position, board_target, accent, 180.0)
			await get_tree().create_timer(PLAY_REVEAL_SECONDS - 0.16).timeout
			if not is_instance_valid(layer) or layer != card_motion_layer or not is_instance_valid(reveal):
				return
			var exit_tween := create_tween().set_parallel(true)
			exit_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
			exit_tween.tween_property(reveal, "position", destination + Vector2(0.0, -14.0), 0.15)
			exit_tween.tween_property(reveal, "scale", Vector2.ONE * (factor * 0.94), 0.15)
			exit_tween.tween_property(reveal, "modulate:a", 0.0, 0.15)
			await get_tree().create_timer(0.16).timeout
		if not is_instance_valid(layer) or layer != card_motion_layer or not is_instance_valid(reveal):
			return
		reveal.queue_free()
		await get_tree().process_frame
	play_visual_running = false


func _make_card_ghost(card_id: String) -> HandCard:
	var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
	var ghost: HandCard = HandCardScript.new() as HandCard
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.focus_mode = Control.FOCUS_NONE
	ghost.z_index = 0
	ghost.configure(definition, _card_identity_badge(definition), _cost_text(definition), _range_text(definition, 0), false, float(settings.get("text_scale", 1.0)))
	card_motion_layer.add_child(ghost)
	ghost.size = ghost.custom_minimum_size
	ghost.pivot_offset = ghost.size * 0.5
	return ghost


func _card_identity_text(definition: Dictionary) -> String:
	var suit_names := {"hearts": "红桃", "diamonds": "方块", "clubs": "梅花", "spades": "黑桃", "none": "无花色"}
	var suit := String(definition.get("suit", "none"))
	var rank := int(definition.get("rank", 0))
	if suit == "none" and rank <= 0:
		return "无花色 / 无点数（旧版兼容牌）"
	return "%s %s · 点数 %s" % [String(suit_names.get(suit, suit)), _suit_symbol(suit), _rank_label(rank)]


func _card_identity_badge(definition: Dictionary) -> String:
	var suit := String(definition.get("suit", "none"))
	var rank := int(definition.get("rank", 0))
	if suit == "none" or rank <= 0:
		return ""
	return "%s %s" % [_suit_symbol(suit), _rank_label(rank)]


func _suit_symbol(suit: String) -> String:
	var symbols := {"hearts": "♥", "diamonds": "♦", "clubs": "♣", "spades": "♠"}
	return String(symbols.get(suit, ""))


func _rank_label(rank: int) -> String:
	if rank <= 0:
		return ""
	var labels := {1: "A", 11: "J", 12: "Q", 13: "K"}
	return String(labels.get(rank, str(rank)))


func _skill_usage_text(policy: Dictionary) -> String:
	if String(policy.get("skill_type", "")) == "passive":
		return "自动触发"
	var limits: Array[String] = []
	var turn_limit := int(policy.get("uses_per_turn", 0))
	if turn_limit > 0:
		limits.append("每回合限%d次 · 剩余%d" % [turn_limit, int(policy.get("remaining_this_turn", turn_limit))])
	var profession_limit := int(policy.get("uses_per_profession_per_match", 0))
	if profession_limit > 0:
		limits.append("本局每职业限%d次 · 当前剩余%d" % [profession_limit, int(policy.get("remaining_for_profession", profession_limit))])
	return "不限次数" if limits.is_empty() else " / ".join(limits)


func _skill_type_text(policy: Dictionary) -> String:
	var skill_type := String(policy.get("skill_type", "standard"))
	var label := {
		"ability": "能力技",
		"breakthrough_skill": "突破技",
		"passive": "被动技",
		"standard": "技能"
	}.get(skill_type, "技能") as String
	if bool(policy.get("has_exhaust", false)):
		label += " · 可耗尽"
	return label


func _refresh_skills() -> void:
	_clear_children(skill_box)
	var human: Dictionary = state.call("player", 0) as Dictionary
	skills_button.text = "技能"
	skills_button.tooltip_text = "查看技能和发动条件"
	skills_button.remove_theme_stylebox_override("normal")
	if bool(state.get("profession_choice_pending")) and _required_actor_id() == 0:
		skill_box.add_child(_label("回合开始：选择职业", 16, COLORS["gold"] as Color))
		for profession_value: Variant in human.get("professions", []) as Array:
			var profession_id: String = String(profession_value)
			var choice: Button = Button.new()
			choice.text = "切换为%s" % _profession_name(profession_id)
			choice.tooltip_text = "本回合摸牌数量减少1张"
			choice.pressed.connect(_submit_profession_choice.bind(profession_id))
			skill_box.add_child(choice)
		var keep: Button = Button.new()
		keep.text = "保持%s" % _profession_name(String(human.get("profession", "")))
		keep.pressed.connect(_submit_profession_choice.bind(""))
		skill_box.add_child(keep)
		return
	var character_definition: Dictionary = catalog.call("character", String(human.get("character_id", ""))) as Dictionary
	var staged_character: Dictionary = catalog.call("staged_character", String(human.get("character_id", ""))) as Dictionary
	var passive: Dictionary = staged_character.get("passive", {}) as Dictionary
	if not passive.is_empty():
		var passive_button := Button.new()
		passive_button.custom_minimum_size.y = 50
		passive_button.add_theme_font_size_override("font_size", int(13 * float(settings.get("text_scale", 1.0))))
		passive_button.add_theme_color_override("font_disabled_color", Color("c0c9d3"))
		passive_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var passive_id := String(passive.get("id", ""))
		var passive_name := String(passive.get("name", {"q_thunder_blessing": "雷霆祝福", "shya_flash": "闪佑", "ginger_fist": "拳道", "zc_insect": "虫刻"}.get(passive_id, (character_definition.get("passive", {}) as Dictionary).get("name", "被动"))))
		passive_button.text = "%s · 被动技\n%s" % [passive_name, _short_text(String(passive.get("source_text", "")), 28)]
		passive_button.tooltip_text = String(passive.get("source_text", ""))
		passive_button.disabled = true
		skill_box.add_child(passive_button)
	if String(human.get("character_id", "")) == "q":
		var thunder_guard_info := Button.new()
		thunder_guard_info.custom_minimum_size.y = 58
		thunder_guard_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		thunder_guard_info.text = "雷佑 · 摸牌后可选\n正常摸牌完成后询问是否发动"
		thunder_guard_info.tooltip_text = String((catalog.call("staged_skill", "q", "q_thunder_guard") as Dictionary).get("source_text", ""))
		thunder_guard_info.disabled = true
		skill_box.add_child(thunder_guard_info)
	var legal: Array[Dictionary] = state.call("legal_commands", 0) as Array[Dictionary]
	var in_play_phase := legal.has(MatchCommandScript.make(MatchCommandScript.END_TURN, 0))
	var displayed_revised_skills: Dictionary = {}
	var available_count := 0
	var skill_source: Array = character_definition.get("skills", []) as Array
	if skill_source.is_empty():
		skill_source = staged_character.get("skills", []) as Array
	for skill_value: Variant in skill_source:
		var skill: Dictionary = skill_value as Dictionary
		var skill_id: String = String(skill.get("id", ""))
		var usage_policy: Dictionary = state.call("skill_usage_policy", 0, skill_id) as Dictionary
		var revised_skill_id := String(usage_policy.get("revised_skill_id", skill_id))
		if revised_skill_id == "q_thunder_guard" or revised_skill_id == "q_thunderstorm" or displayed_revised_skills.has(revised_skill_id):
			continue
		displayed_revised_skills[revised_skill_id] = true
		var usage_text := _skill_usage_text(usage_policy)
		var runtime_skill: Dictionary = state.call("_skill_definition", 0, skill_id)
		if not runtime_skill.is_empty():
			skill = runtime_skill
		var type_text := _skill_type_text(usage_policy)
		if skill_id == "lenny_war_song":
			type_text = _cost_text(skill)
		var button: Button = Button.new()
		button.add_theme_font_size_override("font_size", int(14 * float(settings.get("text_scale", 1.0))))
		button.custom_minimum_size.y = 66
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var available := _has_definition_command(legal, MatchCommandScript.USE_SKILL, skill_id)
		available_count += int(available)
		var availability_text := _skill_availability_text(skill_id, usage_policy, available, in_play_phase)
		button.text = "%s · %s\n%s\n%s · %s" % [String(usage_policy.get("revised_name", skill.get("name", skill_id))), type_text, availability_text, usage_text, _range_text(skill, 0)]
		button.tooltip_text = "%s\n%s" % [availability_text, String(usage_policy.get("source_text", skill.get("description", "")))]
		button.disabled = not available
		if available:
			button.add_theme_stylebox_override("normal", _style_box(Color("36271c"), COLORS["gold"] as Color, 6, 1))
			button.add_theme_stylebox_override("hover", _style_box(Color("483424"), Color("ffe5a3"), 6, 2))
		button.pressed.connect(_select_skill.bind(skill_id))
		skill_box.add_child(button)
	var definition: Dictionary = state.call("_skill_definition", 0, "q_thunderstorm")
	if not definition.is_empty():
		var staged_button := Button.new()
		staged_button.custom_minimum_size.y = 66
		staged_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var policy: Dictionary = state.call("skill_usage_policy", 0, "q_thunderstorm")
		var available := _has_definition_command(legal, MatchCommandScript.USE_SKILL, "q_thunderstorm")
		available_count += int(available)
		var availability_text := _skill_availability_text("q_thunderstorm", policy, available, in_play_phase)
		staged_button.text = "%s · %s\n%s\n%s · %s" % [String(definition.get("name", "雷暴")), "弃牌点数和23", availability_text, _skill_usage_text(policy), _range_text(definition, 0)]
		staged_button.icon = load("res://assets/third_party/lucide/sparkles.svg") as Texture2D
		staged_button.tooltip_text = "%s\n%s\n暂存技能（provisional）" % [availability_text, String(definition.get("source_text", definition.get("description", "")))]
		staged_button.disabled = not available
		if available:
			staged_button.add_theme_stylebox_override("normal", _style_box(Color("36271c"), COLORS["gold"] as Color, 6, 1))
			staged_button.add_theme_stylebox_override("hover", _style_box(Color("483424"), Color("ffe5a3"), 6, 2))
		staged_button.pressed.connect(_select_skill.bind("q_thunderstorm"))
		skill_box.add_child(staged_button)
	skills_button.text = "技能 %d" % available_count
	skills_button.tooltip_text = "当前可主动发动 %d 项技能。点击查看。" % available_count
	if available_count > 0:
		var active_skill_style := _style_box(Color("3f2e1e"), COLORS["gold"] as Color, 6, 1)
		active_skill_style.shadow_size = 6
		active_skill_style.shadow_color = Color(0.88, 0.72, 0.31, 0.28)
		skills_button.add_theme_stylebox_override("normal", active_skill_style)
	else:
		_style_table_button(skills_button)


func _skill_availability_text(skill_id: String, policy: Dictionary, available: bool, in_play_phase: bool) -> String:
	if available:
		return "可发动"
	var revised_id := String(policy.get("revised_skill_id", skill_id))
	match revised_id:
		"na1_endless", "ginger_waist":
			return "自动触发"
		"na1_foresight":
			return "摸牌时触发"
		"shya_break_flash", "maddy_reclaim":
			return "满足条件时询问"
	if bool(state.get("finished")):
		return "对局已结束"
	if int((state.call("current_player") as Dictionary).get("id", -1)) != 0:
		return "仅限你的出牌阶段"
	if not in_play_phase:
		return "完成当前结算后再使用"
	if int(policy.get("remaining_this_turn", -1)) == 0:
		return "本回合次数已用完"
	if int(policy.get("remaining_for_profession", -1)) == 0:
		return "当前职业次数已用完"
	var definition: Dictionary = state.call("_skill_definition", 0, skill_id)
	if definition.is_empty():
		return "暂不可主动使用"
	if not bool(state.call("_skill_discard_requirement_possible", 0, definition)):
		return "手牌点数无法凑到 23" if revised_id == "q_thunderstorm" else "缺少可弃置的手牌"
	if (state.call("_legal_skill_variants", 0, definition) as Array).is_empty():
		return "体力或法力不足"
	return "缺少合法目标或牌面条件"


func _refresh_market() -> void:
	_clear_children(market_box)
	var legal: Array[Dictionary] = state.call("legal_commands", 0) as Array[Dictionary]
	var market_cards: Array[String] = state.get("market") as Array[String]
	for market_index: int in market_cards.size():
		var card_id: String = market_cards[market_index]
		var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
		var button := CardInspectButtonScript.new()
		button.custom_minimum_size.y = 56
		var market_badge := _card_identity_badge(definition)
		button.text = "%s%s\n%d金币" % [(market_badge + " · ") if not market_badge.is_empty() else "旧版牌 · ", String(definition.get("name", card_id)), int(definition.get("price", 0))]
		button.tooltip_text = "%s\n%s\n%s" % [String(definition.get("name", card_id)), _card_identity_text(definition), String(definition.get("description", ""))]
		button.set_card_preview(definition, market_badge, _range_text(definition, 0), float(settings.get("text_scale", 1.0)))
		button.disabled = not _has_buy_command(legal, market_index)
		button.pressed.connect(_buy_market.bind(market_index))
		market_box.add_child(button)


func _refresh_log() -> void:
	if log_label == null:
		return
	log_label.text = "\n".join(log_lines.slice(maxi(0, log_lines.size() - 18)))


func _refresh_interactions() -> void:
	move_commands.clear()
	aimed_cells = {}
	aimed_card_id = ""
	var legal_targets: Array[int] = []
	var choosing_reclaim_tile := _is_reclaim_tile_choice()
	var choosing_frequency_tile := _is_frequency_tile_choice()
	if choosing_reclaim_tile:
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			var parts := String((command["payload"] as Dictionary)["value"]).split(":")
			aimed_cells[Vector2i(int(parts[0]), int(parts[1]))] = command
	elif choosing_frequency_tile:
		var request: Dictionary = state.get("pending_skill_choice")
		aimed_card_id = String(request["card_id"])
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			var parts := String((command["payload"] as Dictionary)["value"]).split(":")
			aimed_cells[Vector2i(int(parts[1]), int(parts[2]))] = command
	elif _is_pilot_destination_choice():
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			var destination := String((command["payload"] as Dictionary)["value"])
			if destination != "skip":
				move_commands[destination] = command
	elif selected_target_commands.is_empty():
		var legal: Array[Dictionary] = state.call("legal_commands", 0) as Array[Dictionary]
		for command: Dictionary in legal:
			if String(command.get("type", "")) != MatchCommandScript.MOVE:
				continue
			var path: Array = (command.get("payload", {}) as Dictionary).get("path", []) as Array
			if path.is_empty():
				continue
			var destination: Array = path.back() as Array
			move_commands["%d:%d" % [int(destination[0]), int(destination[1])]] = command
	else:
		for command: Dictionary in selected_target_commands:
			var payload: Dictionary = command.get("payload", {}) as Dictionary
			var position: Array = payload.get("position", []) as Array
			if position.size() >= 2:
				aimed_cells[Vector2i(int(position[0]), int(position[1]))] = command
				aimed_card_id = String(payload.get("card_id", ""))
				continue
			var target_id: int = int(payload.get("target_id", -1))
			if target_id >= 0 and not legal_targets.has(target_id):
				legal_targets.append(target_id)
	board_view.set_aim_cells(aimed_cells)
	board_view.set_interactions(move_commands, legal_targets)
	if selected_move_key.is_empty() or not move_commands.has(selected_move_key):
		selected_move_key = ""
		board_view.set_move_path([])
	else:
		var selected_path := _move_preview_path(selected_move_key)
		var selected_cells: Array[Vector2i] = []
		for step_value: Variant in selected_path:
			var step: Array = step_value as Array
			selected_cells.append(Vector2i(int(step[0]), int(step[1])))
		board_view.set_move_path(selected_cells)
	if choosing_reclaim_tile:
		var request: Dictionary = state.get("pending_skill_choice")
		var chosen_cells: Array[Vector2i] = []
		for key: String in request.get("chosen_tiles", []) as Array:
			var parts := key.split(":")
			chosen_cells.append(Vector2i(int(parts[0]), int(parts[1])))
		board_view.set_range_preview(chosen_cells)
	elif not aimed_cells.is_empty():
		board_view.set_range_preview([])
	elif selected_target_commands.is_empty():
		board_view.set_range_preview([])
	else:
		var preview_command: Dictionary = selected_target_commands[0]
		var preview_payload: Dictionary = preview_command.get("payload", {}) as Dictionary
		var preview_type: String = String(preview_command.get("type", ""))
		var preview_id: String = String(preview_payload.get("card_id", preview_payload.get("skill_id", "")))
		var preview: Dictionary = state.call("targeting_preview", 0, preview_type, preview_id) as Dictionary
		board_view.set_range_preview(preview.get("cells", []) as Array[Vector2i])
	var end_command: Dictionary = MatchCommandScript.make(MatchCommandScript.END_TURN, 0)
	end_turn_button.disabled = not (state.call("legal_commands", 0) as Array).has(end_command)


func _is_reclaim_tile_choice() -> bool:
	var request: Dictionary = state.get("pending_skill_choice")
	return request.get("kind") == "maddy_reclaim_tile" and request.get("player_id") == 0


func _is_pilot_destination_choice() -> bool:
	var request: Dictionary = state.get("pending_skill_choice")
	return request.get("kind") == "pilot_destination" and request.get("player_id") == 0


func _move_preview_path(key: String) -> Array:
	if _is_pilot_destination_choice():
		var request: Dictionary = state.get("pending_skill_choice")
		return (request["paths"] as Dictionary)[key]
	var command: Dictionary = move_commands[key]
	return (command["payload"] as Dictionary)["path"]


func _is_frequency_tile_choice() -> bool:
	var request: Dictionary = state.get("pending_skill_choice")
	var options: Array = request.get("options", [])
	return request.get("kind") == "signal_frequency_play" and request.get("player_id") == 0 and not options.is_empty() and String(options[0]).begins_with("cell:")


func _preview_board_cell(cell: Vector2i) -> void:
	if settings_open or modal_layer.visible or area_panel.visible or selected_target_commands.is_empty():
		_sync_targeting_arrow(false)
		return
	if not aimed_cells.is_empty():
		_preview_aim_cell(cell)
		return
	var forecast: Array[Dictionary] = []
	var locked_target := false
	for command: Dictionary in selected_target_commands:
		var payload: Dictionary = command["payload"]
		var target_id := int(payload.get("target_id", -1))
		if target_id >= 0 and cell == (state.call("player", target_id) as Dictionary)["position"]:
			locked_target = true
			if command["type"] == MatchCommandScript.PLAY_CARD:
				forecast = state.call("displacement_preview", 0, String(payload["card_id"]), target_id)
			break
	_sync_targeting_arrow(locked_target)
	board_view.set_displacement_preview(forecast)
	var selected_command := selected_target_commands[0]
	var payload: Dictionary = selected_command["payload"]
	var definition: Dictionary
	if selected_command["type"] == MatchCommandScript.USE_SKILL:
		definition = state.call("_skill_definition", 0, String(payload.get("skill_id", "")))
	else:
		definition = catalog.call("resolve_card", String(payload.get("card_id", "")))
	action_hint_label.text = tr("%s · 选择高亮目标") % tr(String(definition.get("name", ""))) if not definition.is_empty() else "在棋盘上选择目标"
	if not forecast.is_empty():
		action_hint_label.text = _displacement_details(forecast, " · ")


func _preview_aim_cell(cell: Vector2i) -> void:
	if aimed_cells.is_empty() or settings_open:
		_sync_targeting_arrow(false)
		return
	_sync_targeting_arrow(aimed_cells.has(cell))
	var affected_cells: Array[Vector2i] = []
	var affected_players: Array[int] = []
	var is_suppress := String(catalog.call("logical_card_id", aimed_card_id)) == "suppress_new"
	if aimed_cells.has(cell):
		if is_suppress:
			var footprint: Rect2i = state.call("suppress_footprint", cell)
			var bounds := Rect2i(Vector2i.ZERO, Vector2i.ONE * int(state.get("board_size")))
			var on_board := footprint.intersection(bounds)
			for y: int in range(on_board.position.y, on_board.end.y):
				for x: int in range(on_board.position.x, on_board.end.x):
					affected_cells.append(Vector2i(x, y))
			for player_id: int in range(1, 4):
				var player: Dictionary = state.call("player", player_id) as Dictionary
				if bool(player.get("alive", false)) and footprint.has_point(player.get("position", Vector2i.ZERO) as Vector2i):
					affected_players.append(player_id)
		else:
			affected_cells.append(cell)
	board_view.set_range_preview(affected_cells)
	board_view.set_interactions(move_commands, affected_players)
	if _is_frequency_tile_choice():
		action_hint_label.text = "制频 · 选择高亮格子"
		return
	action_hint_label.text = "选择高亮格子 · Esc 取消"
	if not affected_cells.is_empty() and is_suppress:
		var damage: int = int(state.call("suppress_base_damage_preview", 0, aimed_card_id))
		action_hint_label.text = "压制 · 覆盖 %d 人 · 基础伤害 %d · Esc 取消" % [affected_players.size(), damage]


func _sync_targeting_arrow(locked: bool = false) -> void:
	if targeting_arrow == null or not is_instance_valid(targeting_arrow):
		return
	var aiming := not selected_target_commands.is_empty() or not aimed_cells.is_empty()
	if not aiming or settings_open or bool(settings.get("reduced_motion", false)) or _required_actor_id() != 0 or (modal_layer != null and modal_layer.visible) or (area_panel != null and area_panel.visible) or (detail_drawer != null and detail_drawer.visible):
		targeting_arrow.set_targeting_arrow(false)
		return
	var card_id := aimed_card_id
	var is_skill := false
	if card_id.is_empty() and not selected_target_commands.is_empty():
		var first_cmd: Dictionary = selected_target_commands[0]
		var first_payload: Dictionary = first_cmd.get("payload", {}) as Dictionary
		if String(first_cmd.get("type", "")) == MatchCommandScript.USE_SKILL:
			is_skill = true
		else:
			card_id = String(first_payload.get("card_id", ""))
	var accent: Color = COLORS["gold"] as Color
	if not card_id.is_empty():
		var def: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
		accent = HandCardScript.CATEGORY_COLORS.get(String(def.get("category", "skill")), COLORS["gold"]) as Color
	var origin := Vector2.ZERO
	if is_skill and skills_button != null and is_instance_valid(skills_button):
		origin = skills_button.get_global_rect().get_center() - targeting_arrow.global_position
	else:
		if not card_id.is_empty() and hand_box != null:
			for child: Node in hand_box.get_children():
				if child is HandCard and String(child.get_meta("card_id", "")) == card_id:
					var card_ctrl := child as HandCard
					var card_w := card_ctrl.size.x if card_ctrl.size.x > 1.0 else card_ctrl.custom_minimum_size.x
					origin = card_ctrl.global_position + Vector2(card_w * 0.5, 16.0) - targeting_arrow.global_position
					break
		if origin == Vector2.ZERO and hand_band != null and is_instance_valid(hand_band):
			var band_rect := hand_band.get_global_rect()
			origin = band_rect.position + Vector2(band_rect.size.x * 0.5, 16.0) - targeting_arrow.global_position
	targeting_arrow.set_targeting_arrow(true, origin, accent, locked)
	targeting_arrow.aim_bounds = board_view.get_global_rect()


func _cancel_aim() -> bool:
	if state == null or settings_open or (selected_target_commands.is_empty() and selected_move_key.is_empty()):
		return false
	selected_target_commands.clear()
	selected_move_key = ""
	_refresh_match_ui()
	_restore_match_focus.call_deferred()
	return true


func _select_card(card_id: String) -> void:
	selected_move_key = ""
	board_view.set_move_path([])
	_select_definition_commands(MatchCommandScript.PLAY_CARD, "card_id", card_id)
	if selected_target_commands.is_empty():
		var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
		if String(definition.get("category", "")) == "attack":
			var preview: Dictionary = state.call("targeting_preview", 0, MatchCommandScript.PLAY_CARD, card_id) as Dictionary
			board_view.set_range_preview(preview.get("cells", []) as Array[Vector2i])
			var cost: Dictionary = state.call("presentation_cost", 0, definition) as Dictionary
			var human: Dictionary = state.call("player", 0) as Dictionary
			if int(cost.get("stamina", 0)) > int(human.get("stamina", 0)) or int(cost.get("mana", 0)) > int(human.get("mana", 0)):
				action_hint_label.text = "体力或法力不足"
			else:
				action_hint_label.text = "当前没有可用的出牌目标"


func _select_skill(skill_id: String) -> void:
	if drawer_kind == "combat":
		_toggle_drawer("", false)
	selected_move_key = ""
	board_view.set_move_path([])
	_select_definition_commands(MatchCommandScript.USE_SKILL, "skill_id", skill_id)


func _submit_profession_choice(profession_id: String) -> void:
	_submit_human_command(MatchCommandScript.make(MatchCommandScript.SWITCH_PROFESSION, 0, {"profession": profession_id}))


func _select_definition_commands(command_type: String, payload_key: String, definition_id: String) -> void:
	selected_target_commands.clear()
	for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
		var payload: Dictionary = command.get("payload", {}) as Dictionary
		if String(command.get("type", "")) == command_type and String(payload.get(payload_key, "")) == definition_id:
			selected_target_commands.append(command)
	var has_area_options := command_type == MatchCommandScript.PLAY_CARD and not (state.call("card_area_options", definition_id) as Array).is_empty()
	if has_area_options and not selected_target_commands.is_empty():
		# The direction request resolves the area independently of this legacy target.
		selected_target_commands.resize(1)
	if selected_target_commands.size() == 1:
		var only_payload: Dictionary = selected_target_commands[0].get("payload", {}) as Dictionary
		var only_target: int = int(only_payload.get("target_id", -1))
		var has_displacement := command_type == MatchCommandScript.PLAY_CARD and only_target == -1 and not (state.call("displacement_preview", 0, definition_id, -1) as Array).is_empty()
		if not has_area_options and not has_displacement and not only_payload.has("position") and (only_target == 0 or only_target == -1):
			_submit_human_command(selected_target_commands[0])
			return
	_refresh_match_ui()
	if not selected_target_commands.is_empty() and not area_panel.visible:
		board_view.focus_selection()


func _on_board_cell_selected(position: Vector2i) -> void:
	if settings_open or state == null:
		return
	var key: String = "%d:%d" % [position.x, position.y]
	if not aimed_cells.is_empty():
		if aimed_cells.has(position):
			_submit_human_command(aimed_cells[position] as Dictionary)
		else:
			action_hint_label.text = "开垦 · 请选尚未指定的普通地块" if _is_reclaim_tile_choice() else "该格不可选 · Esc 取消"
		return
	if move_commands.has(key):
		if selected_move_key == key:
			_submit_human_command(move_commands[key] as Dictionary)
			return
		selected_move_key = key
		var path := _move_preview_path(key)
		var path_cells: Array[Vector2i] = []
		var trap_count := 0
		for step_value: Variant in path:
			var step: Array = step_value as Array
			var cell := Vector2i(int(step[0]), int(step[1]))
			path_cells.append(cell)
			if String(state.call("tile_kind", cell)) == "trap" and not bool(state.call("is_mapped_trap", 0, cell)):
				trap_count += 1
		board_view.set_move_path(path_cells)
		action_hint_label.text = "路径 %d 格%s · 再次点击终点确认移动" % [path_cells.size(), " · 经过%d个陷阱" % trap_count if trap_count > 0 else ""]


func _on_board_player_selected(player_id: int) -> void:
	if settings_open or area_panel.visible:
		return
	for command: Dictionary in selected_target_commands:
		if int((command.get("payload", {}) as Dictionary).get("target_id", -1)) == player_id:
			_submit_human_command(command)
			return
	if not selected_target_commands.is_empty():
		action_hint_label.text = "该角色不可选 · Esc 取消"
	elif player_id != 0:
		_show_player_history(player_id)


func _buy_market(market_index: int) -> void:
	for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
		if String(command.get("type", "")) == MatchCommandScript.BUY and int((command.get("payload", {}) as Dictionary).get("market_index", -1)) == market_index:
			_submit_human_command(command)
			return


func _submit_end_turn() -> void:
	_submit_human_command(MatchCommandScript.make(MatchCommandScript.END_TURN, 0))


func _submit_human_command(command: Dictionary) -> void:
	selected_target_commands.clear()
	selected_move_key = ""
	board_view.set_move_path([])
	if not bool(state.call("submit_command", command)):
		log_lines.append("[color=#e2706a]%s[/color]" % String(state.get("last_error")))
	_collect_events()
	_after_state_change()


func _after_state_change() -> void:
	if state == null:
		return
	if bool(state.get("finished")):
		SaveServiceScript.clear_replay()
	elif not SaveServiceScript.save_replay(state.call("replay_document") as Dictionary):
		log_lines.append("[color=#e2706a]无法写入对局存档；请检查存储空间或目录权限。[/color]")
	_refresh_match_ui()
	_restore_match_focus.call_deferred()
	_schedule_ai()


func _restore_match_focus() -> void:
	if settings_open or screen_root == null:
		return
	if state != null and _is_pilot_destination_choice():
		board_view.focus_selection()
		return
	if state != null and _is_reclaim_tile_choice():
		if not board_view.aim_cells.has(board_view.keyboard_cell):
			board_view.focus_selection()
		else:
			board_view.grab_focus()
		return
	var current_focus := get_viewport().gui_get_focus_owner()
	if modal_layer != null and modal_layer.visible:
		if current_focus != null and modal_actions.is_ancestor_of(current_focus) and current_focus.is_visible_in_tree() and not (current_focus is Button and (current_focus as Button).disabled):
			return
		var modal_button := _first_enabled_button_in(modal_actions)
		if modal_button != null:
			modal_button.grab_focus()
			return
	if current_focus != null and is_instance_valid(current_focus) and current_focus.is_visible_in_tree():
		if not (current_focus is Button) or not (current_focus as Button).disabled:
			return
	var fallback := end_turn_button if end_turn_button != null and not end_turn_button.disabled else null
	if fallback == null:
		fallback = _first_enabled_button_in(skill_box)
	if fallback == null:
		fallback = _first_enabled_button_in(hand_box)
	if fallback != null:
		fallback.grab_focus()
	elif board_view != null:
		board_view.grab_focus()


func _first_enabled_button_in(node: Node) -> Button:
	if node == null:
		return null
	if node is Button and not (node as Button).disabled and node.is_visible_in_tree():
		return node as Button
	for child: Node in node.get_children():
		var match_button := _first_enabled_button_in(child)
		if match_button != null:
			return match_button
	return null


func _collect_events() -> void:
	if state == null:
		return
	var battle_board := board_view as BoardView3D if is_instance_valid(board_view) else null
	for event: Dictionary in state.call("drain_events") as Array[Dictionary]:
		_queue_play_visual(event)
		if audio_feedback != null and (battle_board == null or not battle_board.defers_damage_feedback(event)):
			audio_feedback.play_match_event(event)
		if board_view != null and is_instance_valid(board_view):
			board_view.show_match_event(event)
		_show_feedback_banner(event)
		var payload: Dictionary = event.get("payload", {}) as Dictionary
		var message: String = String(payload.get("message", ""))
		if not message.is_empty():
			log_lines.append(message)
	if not pending_card_visuals.is_empty():
		_animate_played_cards.call_deferred()


func _schedule_ai() -> void:
	if ai_running or state == null or bool(state.get("finished")) or _required_actor_id() == 0:
		return
	ai_running = true
	call_deferred("_run_ai_loop")


func _run_ai_loop() -> void:
	var match_state := state
	while state != null and not bool(state.get("finished")):
		var actor_id: int = _required_actor_id()
		if actor_id == 0 or actor_id < 0:
			break
		var delay: float = 0.06 if bool(settings.get("reduced_motion", false)) else 0.32
		await get_tree().create_timer(delay).timeout
		if state != match_state or state == null or bool(state.get("finished")) or _required_actor_id() != actor_id:
			break
		var command: Dictionary = ai_controller.call("choose_command", state, actor_id) as Dictionary
		if command.is_empty() or not bool(state.call("submit_command", command)):
			log_lines.append("[color=#e2706a]AI 无法提交合法命令。[/color]")
			break
		_collect_events()
		if not bool(state.get("finished")) and not SaveServiceScript.save_replay(state.call("replay_document") as Dictionary):
			log_lines.append("[color=#e2706a]无法写入对局存档；请检查存储空间或目录权限。[/color]")
		_refresh_match_ui()
	ai_running = false
	if state != match_state:
		_schedule_ai()
		return
	if state != null and bool(state.get("finished")):
		SaveServiceScript.clear_replay()
		_refresh_match_ui()
	elif _required_actor_id() == 0:
		_restore_match_focus.call_deferred()


func _required_actor_id() -> int:
	if state == null:
		return -1
	var pending_action: Dictionary = state.get("pending_action") as Dictionary
	if not pending_action.is_empty():
		return int(pending_action.get("responder_id", -1))
	var pending_discard: Dictionary = state.get("pending_discard") as Dictionary
	if not pending_discard.is_empty():
		return int(pending_discard.get("player_id", -1))
	var pending_skill_discard: Dictionary = state.get("pending_skill_discard") as Dictionary
	if not pending_skill_discard.is_empty():
		return int(pending_skill_discard.get("player_id", -1))
	var pending_skill_choice: Dictionary = state.get("pending_skill_choice") as Dictionary
	if not pending_skill_choice.is_empty():
		return int(pending_skill_choice.get("player_id", -1))
	return int((state.call("current_player") as Dictionary).get("id", -1))


func _build_modal_layer() -> void:
	modal_layer = ColorRect.new()
	modal_layer.color = Color(0.0, 0.0, 0.0, 0.68)
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_layer.visible = false
	screen_root.add_child(modal_layer)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)
	modal_panel = _panel(COLORS["surface_high"] as Color, COLORS["gold"] as Color)
	modal_panel.custom_minimum_size = Vector2(640, minf(600, get_viewport_rect().size.y - 64))
	center.add_child(modal_panel)
	var content_scroll := ScrollContainer.new()
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	modal_panel.add_child(content_scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	content_scroll.add_child(box)
	modal_kicker = _label("DECISION", 10, COLORS["gold"] as Color)
	modal_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_kicker.add_theme_font_override("font", _hud_heading_font())
	box.add_child(modal_kicker)
	modal_title = _label("", 24, COLORS["ink"] as Color)
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(modal_title)
	modal_description = _label("", 16, COLORS["muted"] as Color)
	modal_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(modal_description)
	modal_actions = VBoxContainer.new()
	modal_actions.add_theme_constant_override("separation", 8)
	box.add_child(modal_actions)


func _refresh_blocking_modal() -> void:
	if modal_layer == null or settings_open:
		return
	_clear_children(modal_actions)
	if modal_kicker != null:
		modal_kicker.text = "DECISION"
		modal_kicker.add_theme_color_override("font_color", COLORS["gold"] as Color)
	if modal_panel != null:
		modal_panel.custom_minimum_size.x = 640
		var base_style := modal_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if base_style != null:
			base_style.border_color = COLORS["gold"] as Color
			base_style.border_width_top = 1
			base_style.shadow_size = 10
	var pending_discard: Dictionary = state.get("pending_discard") as Dictionary
	var pending_skill_discard: Dictionary = state.get("pending_skill_discard") as Dictionary
	var pending_skill_choice: Dictionary = state.get("pending_skill_choice") as Dictionary
	if bool(state.get("profession_choice_pending")) and _required_actor_id() == 0:
		modal_layer.visible = true
		var human: Dictionary = state.call("player", 0) as Dictionary
		modal_title.text = "选择本回合职业"
		modal_description.text = "切换会改变职业牌库和基础攻击距离。角色技能保持原样。"
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			if String(command.get("type", "")) != MatchCommandScript.SWITCH_PROFESSION:
				continue
			var profession_id := String((command.get("payload", {}) as Dictionary).get("profession", ""))
			if profession_id == String(human.get("profession", "")):
				continue
			var button := Button.new()
			var title := "保持%s" % _profession_name(String(human.get("profession", ""))) if profession_id.is_empty() else "转换为%s" % _profession_name(profession_id)
			button.text = "%s · 基础摸 %d 张" % [title, int(state.call("profession_draw_preview", 0, profession_id))]
			button.pressed.connect(_submit_human_command.bind(command))
			modal_actions.add_child(button)
			if profession_id.is_empty():
				modal_actions.move_child(button, 0)
		return
	if not pending_skill_choice.is_empty() and _required_actor_id() == 0:
		if pending_skill_choice.get("kind", "") in ["card_area_choice", "maddy_reclaim_tile"] or _is_frequency_tile_choice() or _is_pilot_destination_choice():
			modal_layer.hide()
			return
		if pending_skill_choice.get("kind") == "q_thunderstorm_rank" and (board_view as BoardView3D).presenting_thunderstorm(0):
			modal_layer.hide()
			return
		if pending_skill_choice.get("kind") in ["ginger_power_max_health", "ginger_power_reward"] and (board_view as BoardView3D).presenting_ginger(0):
			modal_layer.hide()
			return
		modal_layer.visible = true
		var skill_id := String(pending_skill_choice.get("skill_id", ""))
		var kind := String(pending_skill_choice.get("kind", ""))
		var virtual_endgame := kind == "endgame_card" and bool(pending_skill_choice.get("virtual", false))
		modal_title.text = "结算选择"
		if kind == "q_thunderstorm_rank":
			_build_thunderstorm_rank_choice(pending_skill_choice)
			return
		modal_description.text = {"q_thunder_guard_offer": "正常摸牌已完成，是否发动【雷佑】？", "q_thunder_guard_category": "选择获得的牌类别", "card_area_choice": "选择范围攻击的结算区域。", "scatter_direction": "选择横向散射方向。", "momentum_direction": "选择目标移动的正交方向。", "k_strategy_card": "选择视为使用的奇异牌", "k_strategy_target": "选择目标", "k_brain_recover": "【巨脑】选择获得上次奇策的模拟牌，或取回全部媒介牌。", "endgame_card": "【终局】选择要当作的牌。", "endgame_target": "选择【终局】的目标。", "barrier_break_card": "【壁垒拆除】选择目标区域中要弃置的牌。", "shya_response_offer": "其他角色响应了 Shya 的牌，是否发动【碎光】赋予1闪光并摸1张？", "shya_break_offer": "是否发动【碎光】，移除目标的全部闪光？", "shya_break_consequence": "【碎光】：选择弃牌或受到等量真实伤害。", "ginger_power_target": "选择舍身突击目标", "ginger_power_reward": "选择追加效果", "zc_frenzy_category": "选择要全部弃置的手牌类别", "zc_frenzy_target": "选择本回合尚未被【狂极】命中的目标", "maddy_explore_choice": "选择【勘探】奖励", "maddy_reclaim_offer": "【开垦】本回合首次造成伤害后可发动：指定3个普通格，回合结束转化。", "maddy_reclaim_tile": "【开垦】选择一个普通格（共需指定3个）。", "na1_foresight_draw": "【远识】选择本次少摸的牌数；每少摸1张获得1枚金币。"}.get(kind, "请选择") as String
		if kind in ["crossfire_source_card", "crossfire_target_card"]:
			modal_title.text = "交锋"
			modal_description.text = "弃一张攻击牌比拼攻击力，或不弃牌。败者受到2点伤害，平手时发起者受1点、对手受2点。"
		elif skill_id == "signal_frequency":
			modal_title.text = "制频"
			modal_description.text = {
				"signal_frequency_medium": "选择置于自己牌堆顶的手牌。",
				"signal_frequency_copy": "选择要模拟的攻击牌或奇异牌。",
				"signal_frequency_play": "确认模拟出牌的目标。",
				"signal_frequency_gift": "可交一张手牌给 Signal，免费使用【一美元】。",
				"signal_frequency_gift_target": "选择【一美元】的目标。"
			}.get(kind, "请选择")
		elif virtual_endgame:
			modal_title.text = "终局"
			modal_description.text = "制频模拟的【终局】只能选择非装备牌。"
		elif skill_id == "ginger_power":
			modal_title.text = "强攻"
			if kind == "ginger_power_max_health":
				modal_description.text = "生命已调整至 2，已摸 2 张牌。选择是否降低生命上限，接着选两张手牌发动【舍身突击】。"
			elif kind == "ginger_power_reward":
				modal_description.text = "【舍身突击】造成了伤害。选择回复 1 点生命或摸 1 张牌。"
		elif kind == "surge_market_count":
			modal_title.text = "防浪涌交易市场"
			modal_description.text = "可弃置任意张牌并获得等量金币。"
		elif kind == "berserker_wizard_count":
			modal_title.text = "狂极术士"
			modal_description.text = "可弃置至少两张奇异手牌，回复等量体力。否则减少1点体力上限。"
		elif kind == "event_recovery_pair":
			modal_title.text = "木吉他的力量分析之二"
			modal_description.text = "立即无消耗使用四张恢复牌中的两张。"
		elif kind == "q_thunder_guard_end_decision" or bool(pending_skill_choice.get("from_end_turn", false)):
			modal_title.text = "回合结束 · 雷佑"
			if kind == "q_thunder_guard_end_decision":
				modal_description.text = "可以再次发动雷佑。结算或跳过后，轮到下一名角色。"
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			var value: Variant = (command.get("payload", {}) as Dictionary).get("value")
			var label: String = str(value) if value != null else "确认"
			var option_definition: Dictionary = {}
			var option_tooltip := ""
			if (virtual_endgame or kind in ["signal_frequency_medium", "signal_frequency_copy", "signal_frequency_gift"]) and value != "skip":
				option_definition = catalog.call("resolve_card", String(value))
				label = String(option_definition.get("name", value))
				if virtual_endgame or kind == "signal_frequency_copy":
					var cost: Dictionary = state.call("presentation_cost", 0, option_definition)
					label = tr("%s · 体力 %d / 法力 %d") % [tr(label), int(cost["stamina"]), int(cost["mana"])]
				else:
					var badge := _card_identity_badge(option_definition)
					label = "%s · %s" % [badge, tr(label)] if not badge.is_empty() else label
			elif kind == "signal_frequency_gift" and value == "skip":
				label = "跳过"
			elif kind == "signal_frequency_play":
				var target_id := int(String(value).trim_prefix("seat:"))
				label = "确认出牌" if target_id < 0 or target_id == 0 else String((state.call("player", target_id) as Dictionary)["name"])
			elif kind == "k_strategy_card" or kind == "endgame_card":
				label = String((catalog.call("resolve_card", String(value)) as Dictionary).get("name", value))
			elif kind == "barrier_break_card":
				var encoded := String(value)
				var parts := encoded.split("|", false, 1)
				var zone_name := {"hand": "手牌", "purchased_hand": "保留牌"}.get(String(parts[0]), String(parts[0]).trim_prefix("equipment:")) as String
				label = "%s · %s" % [zone_name, String((catalog.call("resolve_card", String(parts[1])) as Dictionary).get("name", parts[1]))]
			elif kind == "k_brain_recover":
				label = "取回全部媒介牌" if String(value) == "medium" else "获得模拟的奇异牌"
			elif kind == "shya_break_offer":
				label = "发动碎光" if String(value) == "use" else "不发动"
			elif kind == "shya_response_offer":
				label = "获1闪光并摸1张" if String(value) == "use" else "跳过"
			elif kind == "shya_break_consequence":
				label = "弃置等量手牌" if String(value) == "discard" else "受到等量真实伤害"
			elif kind.ends_with("target") and int(value) >= 0:
				label = String((state.call("player", int(value)) as Dictionary).get("name", value))
			elif kind == "ginger_power_reward":
				label = "回复1点生命" if String(value) == "heal" else "摸1张牌"
			elif kind == "ginger_power_max_health":
				label = "维持生命上限" if String(value) == "keep" else "生命上限 −1"
			elif kind == "maddy_explore_choice":
				label = {"heal": "回复1点生命", "coins": "获得2枚金币", "draw": "摸2张牌", "draw_three": "摸3张牌（事件抵消待实现）"}.get(String(value), String(value)) as String
			elif kind == "na1_foresight_draw":
				label = "少摸%d张 · 获得%d枚金币" % [int(value), int(value)]
			elif kind == "surge_market_count":
				label = "跳过" if int(value) == 0 else "弃置%d张 · 获得%d枚金币" % [int(value), int(value)]
			elif kind == "berserker_wizard_count":
				label = "减少1点体力上限" if int(value) == 0 else "弃置%d张奇异牌 · 回复%d点体力" % [int(value), int(value)]
			elif kind == "event_recovery_pair":
				var pair := String(value).split("|")
				var first: Dictionary = catalog.call("resolve_card", pair[0])
				var second: Dictionary = catalog.call("resolve_card", pair[1])
				label = "%s + %s" % [tr(String(first["name"])), tr(String(second["name"]))]
				option_tooltip = "%s\n%s" % [tr(String(first["description"])), tr(String(second["description"]))]
			elif kind == "momentum_direction":
				label = {"up": "向上", "right": "向右", "down": "向下", "left": "向左"}.get(String(value), String(value)) as String
			elif kind == "scatter_direction":
				label = {"left": "向左", "right": "向右"}.get(String(value), String(value)) as String
			elif kind == "q_thunder_guard_end_decision":
				label = "再次发动雷佑" if String(value) == "use" else "结束回合"
			elif kind == "q_thunder_guard_category":
				var category_names := {"attack": "攻击牌", "defense": "防御牌", "奇异": "奇异牌", "equipment": "装备牌", "none": "牌堆已空 · 继续"}
				label = String(category_names.get(value, value))
				var counts: Dictionary = pending_skill_choice.get("category_counts", {})
				if counts.has(value):
					label = tr("%s · %d 张") % [tr(label), int(counts[value])]
			elif kind == "q_thunder_guard_offer":
				label = "发动雷佑" if String(value) == "use" else "暂不发动"
			elif kind in ["crossfire_source_card", "crossfire_target_card"]:
				label = "不弃牌 · 攻击力 0"
				if value != "":
					option_definition = catalog.call("resolve_card", String(value))
					label = tr("%s %s · 攻击力 %d") % [_card_identity_badge(option_definition), tr(String(option_definition.name)), int(state.call("_crossfire_attack_value", value))]
			elif kind == "zc_frenzy_category":
				label = {"attack": "攻击牌", "defense": "防御牌", "奇异": "奇异牌", "equipment": "装备牌"}.get(String(value), String(value)) as String
			var button := Button.new()
			button.text = label
			if not option_definition.is_empty():
				button.tooltip_text = String(option_definition.get("description", ""))
			elif not option_tooltip.is_empty():
				button.tooltip_text = option_tooltip
			button.pressed.connect(_submit_human_command.bind(command))
			modal_actions.add_child(button)
		return
	if not pending_skill_discard.is_empty() and _required_actor_id() == 0:
		modal_layer.visible = true
		var selection_mode := String(pending_skill_discard.get("selection_mode", "rank_sum"))
		var required_sum: int = int(pending_skill_discard.get("required_rank_sum", 0))
		var minimum_count: int = int(pending_skill_discard.get("minimum_count", 1))
		var required_count: int = int(pending_skill_discard.get("required_count", 0))
		var uses_rank_sum := selection_mode == "rank_sum"
		modal_title.text = "雷暴 · 弃牌" if pending_skill_discard.get("skill_id") == "q_thunderstorm" else "技能弃牌"
		if uses_rank_sum:
			modal_description.text = "选择至少 %d 张牌，点数和须为 %d。" % [minimum_count, required_sum]
		else:
			modal_description.text = "请选择%d张牌。已选 %d/%d" % [required_count, discard_selected_indices.size(), required_count]
		var human_skill: Dictionary = state.call("player", 0) as Dictionary
		var skill_hand: Array = human_skill.get("hand", []) as Array
		var rank_total: Label
		if uses_rank_sum:
			rank_total = _rank_payment_label()
			modal_actions.add_child(rank_total)
		var skill_confirm := Button.new()
		for index: int in skill_hand.size():
			var skill_card_id := String(skill_hand[index])
			var skill_card_definition := _card_definition_for_ui(skill_card_id)
			var skill_card_button := CheckButton.new()
			var skill_badge := _card_identity_badge(skill_card_definition)
			skill_card_button.text = "%s%s" % [(skill_badge + " · ") if not skill_badge.is_empty() else "旧版牌 · ", String(skill_card_definition.get("name", skill_card_id))]
			skill_card_button.tooltip_text = "%s\n%s" % [_card_identity_text(skill_card_definition), String(skill_card_definition.get("source_text", skill_card_definition.get("description", "")))]
			skill_card_button.button_pressed = discard_selected_indices.has(index)
			if uses_rank_sum:
				skill_card_button.toggled.connect(_update_rank_discard_selection.bind(index, rank_total, skill_confirm, required_sum, minimum_count))
			else:
				skill_card_button.pressed.connect(_toggle_discard_selection.bind(index))
			modal_actions.add_child(skill_card_button)
		skill_confirm.text = "确认发动"
		if uses_rank_sum:
			_refresh_rank_payment(rank_total, skill_confirm, required_sum, minimum_count)
		else:
			skill_confirm.disabled = discard_selected_indices.size() != required_count
		skill_confirm.pressed.connect(_confirm_skill_discard)
		modal_actions.add_child(skill_confirm)
		return
	if not pending_discard.is_empty() and _required_actor_id() == 0:
		modal_layer.visible = true
		var required_count: int = int(pending_discard.get("required_count", 0))
		modal_title.text = "不息 · 选择弃牌" if pending_discard.get("reason_id") == "na1_endless" else "选择弃牌"
		if pending_discard.get("reason_id") == "surge_market_new":
			modal_title.text = "防浪涌交易市场"
		elif pending_discard.get("reason_id") == "berserker_wizard":
			modal_title.text = "狂极术士"
		modal_description.text = "请选择%d张牌弃置。已选 %d/%d" % [required_count, discard_selected_indices.size(), required_count]
		var human: Dictionary = state.call("player", 0) as Dictionary
		var hand: Array = human.get("hand", []) as Array
		for index: int in hand.size():
			var card_id: String = String(hand[index])
			if pending_discard.has("eligible_card_ids") and not (pending_discard["eligible_card_ids"] as Array).has(card_id):
				continue
			var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
			var card_button: CheckButton = CheckButton.new()
			var discard_badge := _card_identity_badge(definition)
			card_button.text = "%s%s · %s" % [(discard_badge + " · ") if not discard_badge.is_empty() else "旧版牌 · ", String(definition.get("name", card_id)), _range_text(definition, 0)]
			card_button.tooltip_text = "%s\n%s" % [_card_identity_text(definition), String(definition.get("description", ""))]
			card_button.button_pressed = discard_selected_indices.has(index)
			card_button.disabled = not card_button.button_pressed and discard_selected_indices.size() >= required_count
			card_button.pressed.connect(_toggle_discard_selection.bind(index))
			modal_actions.add_child(card_button)
		var confirm: Button = Button.new()
		confirm.text = "确认弃置 %d 张" % discard_selected_indices.size()
		if pending_discard.get("reason_id") == "end_turn":
			modal_title.text = "回合结束 · 弃牌"
			confirm.text = "确认弃牌，继续结束"
		confirm.disabled = discard_selected_indices.size() != required_count
		confirm.pressed.connect(_confirm_discard)
		modal_actions.add_child(confirm)
		if human["character_id"] == "lenny":
			var watch := Button.new()
			watch.text = "守望 · 按选择顺序放回牌顶"
			watch.tooltip_text = "守望 · 下次摸牌额外摸1张。"
			watch.disabled = confirm.disabled
			watch.pressed.connect(_confirm_discard.bind(true))
			modal_actions.add_child(watch)
		return
	if bool(state.get("finished")):
		modal_layer.visible = true
		modal_title.text = "对局结算"
		modal_description.text = String(state.call("summary"))
		var again: Button = Button.new()
		again.text = "返回角色选择"
		again.pressed.connect(_show_character_select)
		modal_actions.add_child(again)
		return
	var pending_event: Dictionary = state.get("pending_event") as Dictionary
	if not pending_event.is_empty() and _required_actor_id() == 0:
		modal_layer.visible = true
		modal_title.text = String(pending_event.get("title", "事件"))
		modal_description.text = String(pending_event.get("description", ""))
		var choices: Array = pending_event.get("choices", []) as Array
		var legal: Array[Dictionary] = state.call("legal_commands", 0) as Array[Dictionary]
		for choice_index: int in choices.size():
			var choice: Dictionary = choices[choice_index] as Dictionary
			var button: Button = Button.new()
			button.text = String(choice.get("label", ""))
			var command: Dictionary = MatchCommandScript.make(MatchCommandScript.EVENT_CHOICE, 0, {"choice_index": choice_index})
			button.disabled = not legal.has(command)
			button.pressed.connect(_submit_human_command.bind(command))
			modal_actions.add_child(button)
		return
	var pending_action: Dictionary = state.get("pending_action") as Dictionary
	if not pending_action.is_empty() and int(pending_action.get("responder_id", -1)) == 0:
		modal_layer.visible = true
		if modal_kicker != null:
			modal_kicker.text = "RESPONSE WINDOW"
			modal_kicker.add_theme_color_override("font_color", Color("c8a8e9"))
		if modal_panel != null:
			modal_panel.custom_minimum_size.x = 560
			var response_style := modal_panel.get_theme_stylebox("panel") as StyleBoxFlat
			if response_style != null:
				response_style.border_color = Color("c8a8e9")
				response_style.border_width_top = 4
				response_style.shadow_size = 18
		modal_title.text = "响应机会"
		var source: Dictionary = state.call("player", int(pending_action.get("source_id", -1))) as Dictionary
		var definition: Dictionary = pending_action.get("definition", {}) as Dictionary
		var response_key := "%s:%s" % [str(pending_action.get("source_id", "")), str(definition.get("id", definition.get("name", "")))]
		var response_is_new := response_key != last_response_key
		if response_is_new:
			last_response_key = response_key
			if audio_feedback != null:
				audio_feedback.play_response_window()
			_animate_response_window()
		else:
			modal_layer.modulate = Color.WHITE
			modal_panel.scale = Vector2.ONE
		modal_description.text = "%s 对你使用【%s】。选择一次响应，或让行动继续。" % [String(source.get("name", "")), String(definition.get("name", definition.get("id", "行动")))]
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			var card_id: String = String((command.get("payload", {}) as Dictionary).get("card_id", ""))
			var button: Button = Button.new()
			button.custom_minimum_size.y = 52
			button.icon = load("res://assets/third_party/lucide/shield.svg" if card_id.is_empty() else "res://assets/third_party/lucide/sparkles.svg") as Texture2D
			button.text = "不响应 · 让行动继续" if card_id.is_empty() else ("移除场上2个闪光并无效" if card_id == "shya_flash_negate" else "使用【%s】" % String((catalog.call("resolve_card", card_id) as Dictionary).get("name", card_id)))
			_style_table_button(button, card_id.is_empty())
			button.pressed.connect(_submit_human_command.bind(command))
			modal_actions.add_child(button)
		return
	modal_layer.visible = false
	last_response_key = ""


func _animate_response_window() -> void:
	if modal_layer == null or modal_panel == null:
		return
	if bool(settings.get("reduced_motion", false)):
		modal_layer.modulate = Color.WHITE
		modal_panel.scale = Vector2.ONE
		return
	if modal_entry_tween != null and modal_entry_tween.is_valid():
		modal_entry_tween.kill()
	modal_panel.pivot_offset = modal_panel.size * 0.5
	modal_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	modal_panel.scale = Vector2(0.90, 0.90)
	modal_entry_tween = create_tween().bind_node(modal_panel)
	modal_entry_tween.set_parallel(true)
	modal_entry_tween.tween_property(modal_layer, "modulate:a", 1.0, 0.13)
	modal_entry_tween.tween_property(modal_panel, "scale", Vector2(1.045, 1.045), 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	modal_entry_tween.set_parallel(false)
	modal_entry_tween.tween_property(modal_panel, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _toggle_discard_selection(index: int) -> void:
	if discard_selected_indices.has(index):
		discard_selected_indices.erase(index)
	else:
		discard_selected_indices.append(index)
	_refresh_blocking_modal()


func _reveal_thunderstorm_followup() -> void:
	if state == null or settings_open:
		return
	var request: Dictionary = state.get("pending_skill_choice")
	if request.get("kind") == "q_thunderstorm_rank" and request.get("player_id") == 0:
		_refresh_blocking_modal()
		_restore_match_focus.call_deferred()


func _reveal_ginger_followup() -> void:
	if state == null or settings_open:
		return
	var request: Dictionary = state.get("pending_skill_choice")
	if request.get("player_id") == 0 and request.get("kind") in ["ginger_power_max_health", "ginger_power_reward"]:
		_refresh_blocking_modal()
		action_hint_label.text = modal_title.text
		_restore_match_focus.call_deferred()


func _build_thunderstorm_rank_choice(request: Dictionary) -> void:
	modal_title.text = "雷暴 · 选择点数"
	modal_description.text = "摸取对应数量的牌，然后结束回合。"
	var paid_cards: Array = request.get("paid_card_ids", [])
	if not paid_cards.is_empty():
		var receipt := _rank_payment_label()
		receipt.text = tr("已支付 · %s") % _rank_payment_equation(paid_cards, int(catalog.call("staged_rank_sum", paid_cards)))
		modal_actions.add_child(receipt)
	var choices := GridContainer.new()
	choices.columns = 3
	choices.add_theme_constant_override("h_separation", 8)
	choices.add_theme_constant_override("v_separation", 8)
	modal_actions.add_child(choices)
	for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
		var rank := int((command["payload"] as Dictionary)["value"])
		var button := Button.new()
		button.text = tr("%s · 摸 %d 张") % [_rank_label(rank), rank]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_submit_human_command.bind(command))
		choices.add_child(button)


func _rank_payment_label() -> Label:
	var label := _label("", 18, COLORS["gold"] as Color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _rank_payment_equation(card_ids: Array, total: int) -> String:
	var terms: PackedStringArray = []
	for card_id: String in card_ids:
		var definition := _card_definition_for_ui(card_id)
		var rank := int(catalog.call("staged_instance_rank", card_id))
		var term := _card_identity_badge(definition) if rank > 0 else "0"
		if rank == 1 or rank > 10:
			term += " (%d)" % rank
		terms.append(term)
	return " + ".join(terms) + " = %d" % total


func _update_rank_discard_selection(pressed: bool, index: int, label: Label, confirm: Button, required_sum: int, minimum_count: int) -> void:
	if pressed:
		discard_selected_indices.append(index)
	else:
		discard_selected_indices.erase(index)
	_refresh_rank_payment(label, confirm, required_sum, minimum_count)


func _refresh_rank_payment(label: Label, confirm: Button, required_sum: int, minimum_count: int) -> void:
	var selected := _selected_skill_card_ids()
	var total := int(catalog.call("staged_rank_sum", selected))
	var ready := total == required_sum and selected.size() >= minimum_count
	confirm.disabled = not ready
	label.add_theme_color_override("font_color", COLORS["gold" if ready else "muted"] as Color)
	if selected.is_empty():
		label.text = "尚未选牌"
	else:
		var equation := _rank_payment_equation(selected, total)
		label.text = tr("%s · 可以发动") % equation if ready else equation


func _selected_skill_card_ids() -> Array[String]:
	var hand: Array = (state.call("player", 0) as Dictionary).get("hand", []) as Array
	var selected: Array[String] = []
	for index: int in discard_selected_indices:
		if index >= 0 and index < hand.size():
			selected.append(String(hand[index]))
	return selected


func _card_definition_for_ui(card_id: String) -> Dictionary:
	var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
	if not definition.is_empty():
		return definition
	return {"id": card_id, "name": card_id}


func _confirm_skill_discard() -> void:
	var pending_skill_discard: Dictionary = state.get("pending_skill_discard") as Dictionary
	var card_ids := _selected_skill_card_ids()
	var command := MatchCommandScript.make(MatchCommandScript.SKILL_DISCARD, 0, {"request_id": String(pending_skill_discard.get("request_id", "")), "card_ids": card_ids})
	discard_selected_indices.clear()
	_submit_human_command(command)


func _confirm_discard(watch: bool = false) -> void:
	var pending_discard: Dictionary = state.get("pending_discard") as Dictionary
	var hand: Array = (state.call("player", 0) as Dictionary).get("hand", []) as Array
	var card_ids: Array[String] = []
	for index: int in discard_selected_indices:
		if index >= 0 and index < hand.size():
			card_ids.append(String(hand[index]))
	var command: Dictionary = MatchCommandScript.make(MatchCommandScript.DISCARD_CARDS, 0, {
		"watch": watch,
		"request_id": String(pending_discard.get("request_id", "")),
		"card_ids": card_ids
	})
	discard_selected_indices.clear()
	_submit_human_command(command)


func _show_player_history(player_id: int) -> void:
	if state == null or player_id < 0:
		return
	settings_open = true
	modal_layer.visible = true
	_clear_children(modal_actions)
	var player_state: Dictionary = state.call("player", player_id) as Dictionary
	modal_title.text = "%s 的公开出牌" % String(player_state.get("name", "未知"))
	modal_description.text = "只显示最近5张已经公开打出的牌。"
	for entry_value: Variant in player_state.get("public_card_history", []) as Array:
		var entry: Dictionary = entry_value as Dictionary
		var definition: Dictionary = catalog.call("resolve_card", String(entry.get("card_id", ""))) as Dictionary
		var history_badge := _card_identity_badge(definition)
		var line: Label = _label("第%d轮 · %s%s · %s\n%s\n%s" % [int(entry.get("round", 0)), (history_badge + " · ") if not history_badge.is_empty() else "旧版牌 · ", String(definition.get("name", entry.get("card_id", ""))), _range_text(definition, player_id), _card_identity_text(definition), String(definition.get("description", ""))], 14, COLORS["ink"] as Color)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		modal_actions.add_child(line)
	if modal_actions.get_child_count() == 0:
		modal_actions.add_child(_label("暂无公开出牌记录。", 14, COLORS["muted"] as Color))
	var close_button: Button = Button.new()
	close_button.text = "返回对局"
	close_button.pressed.connect(_close_debug_info)
	modal_actions.add_child(close_button)


func _on_hand_card_input(event: InputEvent, card: HandCard) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _open_card_inspection(card):
			card.accept_event()


func _open_card_inspection(card: HandCard) -> bool:
	if modal_layer == null or modal_layer.visible or card.definition_data.is_empty():
		return false
	settings_open = true
	modal_layer.visible = true
	modal_title.text = "查看卡牌"
	modal_description.text = ""
	_clear_children(modal_actions)
	var preview := HandCardScript.new() as HandCard
	preview.configure(card.definition_data, card.identity_text, card.cost_text, card.target_text, card.is_reserved, float(settings.get("text_scale", 1.0)), true)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.focus_mode = Control.FOCUS_NONE
	modal_actions.add_child(preview)
	var close := Button.new()
	close.text = "返回对局"
	close.pressed.connect(_close_card_inspection)
	modal_actions.add_child(close)
	close.grab_focus.call_deferred()
	inspected_card = preview
	return true


func _close_card_inspection() -> void:
	inspected_card = null
	_close_debug_info()
	_restore_match_focus.call_deferred()


func _range_text(definition: Dictionary, player_id: int = -1) -> String:
	var attack := String(definition.get("category", "")) == "attack"
	var range_value := int(definition.get("local_range", definition.get("range", 0)))
	var target := String(definition.get("target", "self"))
	var splash := false
	if state != null and player_id >= 0:
		var info: Dictionary = state.call("presentation_range", player_id, definition) as Dictionary
		range_value = int(info["distance"])
		target = String(info["target"])
		splash = bool(info["splash"])
		if target != "self" and bool(info["line"]):
			return "同一行或列"
	var card_id := String(definition.get("card_id", definition.get("id", "")))
	if card_id == "dragon_breath_new":
		return "同一行或列"
	if card_id == "thunderstorm_new":
		return "象限 · 2×2"
	if card_id == "scatter_new":
		return "横排 · 1×5"
	if card_id == "suppress_new":
		return "选格 · 3×3"
	if target == "self":
		return "自身"
	if target == "empty_tile" or target == "map_tile":
		return "选格"
	if target == "all_enemies_in_range":
		var side := range_value * 2 + 1
		return "周围 %d×%d" % [side, side]
	if bool(definition.get("ignore_distance", false)) or (target == "alive" and not definition.has("local_range")) or (state != null and range_value >= int(state.get("board_size"))):
		return "单体 · 全图"
	if attack:
		return ("距离%d · 溅射3×3" if splash else "单体 · 距离%d") % range_value
	return "距离%d" % range_value


func _open_settings() -> void:
	if modal_layer == null:
		_build_modal_layer()
	settings_open = true
	modal_layer.visible = true
	modal_title.text = "设置"
	modal_description.text = "调整会立即生效并保存。"
	_clear_children(modal_actions)
	var language_row := HBoxContainer.new()
	var language_label := _label("语言 / Language", 16, COLORS["ink"] as Color)
	language_label.custom_minimum_size.x = 150
	language_row.add_child(language_label)
	var language_picker := OptionButton.new()
	language_picker.name = "LanguagePicker"
	language_picker.add_item("简体中文")
	language_picker.add_item("English")
	language_picker.selected = 1 if String(settings.get("language", "zh_CN")) == "en" else 0
	language_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_picker.item_selected.connect(_set_language)
	language_row.add_child(language_picker)
	modal_actions.add_child(language_row)
	var volume_row: HBoxContainer = HBoxContainer.new()
	var volume_label: Label = _label("主音量", 16, COLORS["ink"] as Color)
	volume_label.custom_minimum_size.x = 110
	volume_row.add_child(volume_label)
	var volume_slider: HSlider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value = float(settings.get("master_volume", 0.8))
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.value_changed.connect(_set_master_volume)
	volume_row.add_child(volume_slider)
	modal_actions.add_child(volume_row)
	var scale_row: HBoxContainer = HBoxContainer.new()
	var scale_label: Label = _label("文字缩放", 16, COLORS["ink"] as Color)
	scale_label.custom_minimum_size.x = 110
	scale_row.add_child(scale_label)
	var scale_slider: HSlider = HSlider.new()
	scale_slider.min_value = 0.85
	scale_slider.max_value = 1.35
	scale_slider.step = 0.05
	scale_slider.value = float(settings.get("text_scale", 1.0))
	scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_slider.value_changed.connect(_set_text_scale)
	scale_row.add_child(scale_slider)
	modal_actions.add_child(scale_row)
	var reduced_motion: CheckButton = CheckButton.new()
	reduced_motion.text = "减少动态效果"
	reduced_motion.button_pressed = bool(settings.get("reduced_motion", false))
	reduced_motion.toggled.connect(_set_reduced_motion)
	modal_actions.add_child(reduced_motion)
	var tutorial_button: Button = Button.new()
	tutorial_button.text = "查看回合规则"
	tutorial_button.pressed.connect(_open_tutorial)
	modal_actions.add_child(tutorial_button)
	var close_button: Button = Button.new()
	close_button.text = "保存并返回"
	close_button.pressed.connect(_close_settings)
	modal_actions.add_child(close_button)
	volume_slider.grab_focus.call_deferred()


func _open_debug_info() -> void:
	if state == null:
		return
	settings_open = true
	modal_layer.visible = true
	modal_title.text = "对局信息"
	modal_description.text = _debug_info_text()
	modal_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_clear_children(modal_actions)
	var copy_button := Button.new()
	copy_button.text = "复制调试信息"
	copy_button.icon = load("res://assets/third_party/lucide/scroll-text.svg") as Texture2D
	copy_button.pressed.connect(_copy_debug_info.bind(copy_button))
	modal_actions.add_child(copy_button)
	var close_button := Button.new()
	close_button.text = "返回对局"
	close_button.pressed.connect(_close_debug_info)
	modal_actions.add_child(close_button)
	copy_button.grab_focus.call_deferred()


func _copy_debug_info(button: Button) -> void:
	DisplayServer.clipboard_set(LocalizationScript.text(_debug_info_text()))
	button.text = "已复制调试信息"
	if audio_feedback != null:
		audio_feedback.play_confirmation()


func _close_debug_info() -> void:
	settings_open = false
	modal_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh_match_ui()


func _debug_info_text() -> String:
	if state == null:
		return ""
	var roster: Array[String] = []
	for player_value: Variant in state.get("players") as Array:
		var player_state := player_value as Dictionary
		roster.append("%s(%s)" % [String(player_state.get("name", "")), String(player_state.get("character_id", ""))])
	var snapshot: Dictionary = state.call("deterministic_snapshot") as Dictionary
	var bounds: Rect2i = state.call("active_bounds") as Rect2i
	var readiness: Dictionary = catalog.call("staged_execution_readiness") as Dictionary
	var pending_label := "技能弃牌" if not (snapshot.get("pending_skill_discard", {}) as Dictionary).is_empty() else ("弃牌" if not (snapshot.get("pending_discard", {}) as Dictionary).is_empty() else "无")
	var choice: Dictionary = snapshot.get("pending_skill_choice", {})
	if not choice.is_empty():
		pending_label = "%s (#%d)" % [choice.kind, choice.player_id]
	return "版本 %s\n规则 v%d · 内容 v%d\n种子 %d\n阵容 %s\n棋盘 %dx%d · 崩坠 %d\n胜因 %s\n命令数 %d\n待处理 %s · provisional %d\n暂存牌：可映射 %d/%d" % [
		String(ProjectSettings.get_setting("application/config/version", "未知")),
		int(rules.get("version", 0)),
		int(catalog.get("version")),
		int(state.get("seed")),
		"、".join(roster),
		bounds.size.x,
		bounds.size.y,
		int(state.get("collapse_count")),
		String(state.get("win_reason_id")) if bool(state.get("finished")) else "进行中",
		(state.get("command_log") as Array).size(),
		pending_label,
		(catalog.call("provisional_report") as Array).size(),
		(readiness.get("ready_ids", []) as Array).size(),
		int(readiness.get("total", 0))
	]


func _close_settings() -> void:
	var saved: bool = SaveServiceScript.save_settings(settings)
	settings_open = false
	if state == null:
		_show_character_select("" if saved else "设置无法保存；请检查存储空间或目录权限。")
	else:
		if not saved:
			log_lines.append("[color=#e2706a]设置无法保存；请检查存储空间或目录权限。[/color]")
		_build_match_screen()
		_refresh_match_ui()


func _set_master_volume(value: float) -> void:
	settings["master_volume"] = value
	_apply_audio_settings()


func _set_language(index: int) -> void:
	settings["language"] = "en" if index == 1 else "zh_CN"
	LocalizationScript.set_language(String(settings["language"]))
	DisplayServer.window_set_title(LocalizationScript.text("崩坠牌局"))
	# Rebuild only the presentation when closing settings; keep the live match,
	# pending choices and replay command sequence intact.
	if is_instance_valid(board_view):
		board_view.queue_redraw()
	if not SaveServiceScript.save_settings(settings):
		modal_description.text = "设置无法保存；请检查存储空间或目录权限。"


func _set_text_scale(value: float) -> void:
	settings["text_scale"] = value
	theme = _build_theme(value)


func _set_reduced_motion(enabled: bool) -> void:
	settings["reduced_motion"] = enabled
	if board_view != null and is_instance_valid(board_view):
		board_view.set_reduced_motion(enabled)


func _open_tutorial() -> void:
	if modal_layer == null:
		_build_modal_layer()
	settings_open = true
	modal_layer.visible = true
	modal_title.text = "回合规则"
	modal_description.text = "\n\n".join([
		tr("开局先保持职业，多摸一张牌。建议用 Shya 练手，造成伤害即可积累闪光，之后每回合第一张攻击牌可以增伤。"),
		tr("点手牌先看射程，再决定往哪里走。每回合可以免费移动一次，沿正交路径最多走 3 格。够得到目标时，可先攻击，再走到远离其余对手的位置。"),
		tr("体力和法力在自己的回合开始时回满，结束后归零。技能按钮的数字表示当前可主动发动的技能数，打开可查看限制。对手回合若出现响应提示，仍可按弹窗选择。"),
		tr("生命不会自动恢复。普通手牌最多保留当前生命减 2 张，最低 1 张；超出时，确认弃牌后才继续结束回合。先打用得上的护甲或治疗，再交棒。"),
		tr("最后存活者获胜。有人被击败时，棋盘从 15×15 缩至 11×11，再缩至 7×7。第 5 轮和第 7 轮起，单体伤害分别增加 1 和 2 点。"),
		tr("红框表示可达格，金框提示攻击范围和目标。点击对手可查看最近 5 张公开出牌。同时全灭按淘汰数、生命比例、伤害、护甲和手牌依次裁定。")
	])
	_clear_children(modal_actions)
	var close_button: Button = Button.new()
	close_button.text = "进入对局" if state != null else "返回角色选择"
	close_button.pressed.connect(_close_tutorial)
	modal_actions.add_child(close_button)
	close_button.grab_focus.call_deferred()


func _close_tutorial() -> void:
	settings["tutorial_seen"] = true
	var saved: bool = SaveServiceScript.save_settings(settings)
	settings_open = false
	if state == null:
		_show_character_select("" if saved else "设置无法保存；请检查存储空间或目录权限。")
	else:
		if not saved:
			log_lines.append("[color=#e2706a]设置无法保存；请检查存储空间或目录权限。[/color]")
		_refresh_match_ui()


func _apply_audio_settings() -> void:
	var volume: float = float(settings.get("master_volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.keycode == KEY_ESCAPE:
		if settings_open:
			if is_instance_valid(inspected_card):
				_close_card_inspection()
			else:
				_close_settings()
		elif _cancel_aim():
			get_viewport().set_input_as_handled()
		elif state != null and detail_drawer != null and detail_drawer.visible:
			_toggle_drawer("")
		else:
			_open_settings()
	elif key_event.keycode == KEY_I and state != null and not modal_layer.visible:
		var card := get_viewport().gui_get_focus_owner() as HandCard
		if card != null and card.get_parent() == hand_box and _open_card_inspection(card):
			get_viewport().set_input_as_handled()
	elif key_event.keycode == KEY_SPACE and state != null and not settings_open and not end_turn_button.disabled:
		_submit_end_turn()


func _build_theme(scale: float) -> Theme:
	var result: Theme = Theme.new()
	var hud_font := FontVariation.new()
	hud_font.base_font = ui_font
	hud_font.variation_opentype = {0x77676874: 500.0}
	hud_font.variation_embolden = 0.18
	result.default_font = hud_font
	result.default_font_size = int(16.0 * scale)
	result.set_color("font_color", "Label", COLORS["ink"] as Color)
	result.set_color("font_color", "Button", COLORS["ink"] as Color)
	result.set_color("font_hover_color", "Button", COLORS["ink"] as Color)
	result.set_color("font_disabled_color", "Button", Color("737b86"))
	result.set_stylebox("normal", "Button", _style_box(COLORS["surface_high"] as Color, COLORS["line"] as Color, 4, 1))
	result.set_stylebox("hover", "Button", _style_box(Color("39414e"), COLORS["primary_hover"] as Color, 4, 2))
	result.set_stylebox("pressed", "Button", _style_box(COLORS["primary"] as Color, COLORS["gold"] as Color, 4, 2))
	result.set_stylebox("focus", "Button", _style_box(Color(0, 0, 0, 0), COLORS["gold"] as Color, 4, 2))
	result.set_stylebox("disabled", "Button", _style_box(Color("1b1e24"), Color("333943"), 4, 1))
	result.set_constant("icon_max_width", "Button", int(20.0 * scale))
	result.set_color("font_color", "TooltipLabel", COLORS["ink"] as Color)
	result.set_stylebox("panel", "TooltipPanel", _style_box(COLORS["surface_high"] as Color, COLORS["line"] as Color, 4, 1))
	return result


func _style_table_button(button: Button, quiet: bool = false) -> void:
	button.add_theme_stylebox_override("normal", _style_box(HUD_WOOD if quiet else Color("39291f"), Color("523b2c") if quiet else HUD_BRASS, 4, 1))
	button.add_theme_stylebox_override("hover", _style_box(Color("453126"), HUD_BRASS, 4, 1))
	button.add_theme_stylebox_override("pressed", _style_box(Color("33231b"), HUD_PAPER, 4, 1))
	button.add_theme_stylebox_override("disabled", _style_box(HUD_WOOD, Color("523b2c"), 4, 1))


func _style_selection_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _style_box(Color("6d1918"), Color("d4a85e"), 8, 2))
	button.add_theme_stylebox_override("hover", _style_box(Color("8b2920"), Color("f1d18a"), 8, 2))
	button.add_theme_stylebox_override("pressed", _style_box(Color("4b1113"), Color("f5dfaa"), 8, 3))


func _style_box(background: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style


func _panel(background: Color, border: Color = Color("3b424d")) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style_box(background, border, 8, 1))
	return panel


func _background() -> ColorRect:
	var background: ColorRect = ColorRect.new()
	background.color = COLORS["void"] as Color
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return background


func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	var scale: float = float(settings.get("text_scale", 1.0)) if not settings.is_empty() else 1.0
	label.add_theme_font_size_override("font_size", int(float(font_size) * scale))
	label.add_theme_color_override("font_color", color)
	return label


func _section_label(text_value: String) -> Label:
	return _label(text_value, 18, COLORS["ink"] as Color)


func _hud_heading_font() -> FontVariation:
	var heading := FontVariation.new()
	heading.base_font = ui_font
	heading.variation_opentype = {0x77676874: 650.0}
	heading.variation_embolden = 0.45
	return heading


func _resource_chip(title: String, value: String, color: Color, tooltip: String = "") -> Control:
	var chip := VBoxContainer.new()
	chip.custom_minimum_size.x = 58
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.add_theme_constant_override("separation", 2)
	chip.tooltip_text = tooltip if not tooltip.is_empty() else title
	var compat_label := _label(title, 1, color)
	compat_label.visible = false
	chip.add_child(compat_label)
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 3)
	var icon_name := {"生命": "heart", "体力": "swords", "法力": "zap", "护甲": "shield", "金币": "coins"}.get(title, "sparkles") as String
	var icon := _icon_rect("res://assets/third_party/lucide/%s.svg" % icon_name, 13)
	icon.modulate = color
	title_row.add_child(icon)
	var name_label := _label(title, 11, color)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_row.add_child(name_label)
	chip.add_child(title_row)
	var badge := PanelContainer.new()
	var badge_style := _style_box(Color("0d1118").lerp(color, 0.16), color.darkened(0.26), 6, 1)
	badge_style.content_margin_left = 4.0
	badge_style.content_margin_right = 4.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	badge.add_theme_stylebox_override("panel", badge_style)
	chip.add_child(badge)
	var label := _label(value, 17, COLORS["ink"] as Color)
	label.add_theme_font_override("font", _hud_heading_font())
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(label)
	if title == "生命":
		_health_line(label, int(value.get_slice("/", 0)), int(value.get_slice("/", 1)))
	elif value.contains("/"):
		var parts := value.split("/")
		var current := int(parts[0])
		var maximum := maxi(1, int(parts[1]))
		var track := ColorRect.new()
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.color = Color(color.r, color.g, color.b, 0.16)
		track.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		track.offset_left = 5
		track.offset_right = -5
		track.offset_top = -4
		track.offset_bottom = -2
		badge.add_child(track)
		var fill := ColorRect.new()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.color = color
		fill.anchor_right = clampf(float(current) / float(maximum), 0.0, 1.0)
		fill.anchor_bottom = 1.0
		track.add_child(fill)
	return chip


func _status_chip(icon_path: String, value: String, tooltip: String, color: Color) -> Control:
	var pill := PanelContainer.new()
	pill.tooltip_text = tooltip
	var pill_style := _style_box(color.darkened(0.76), color.darkened(0.15), 10, 1)
	pill_style.content_margin_left = 7.0
	pill_style.content_margin_right = 8.0
	pill_style.content_margin_top = 2.0
	pill_style.content_margin_bottom = 2.0
	pill.add_theme_stylebox_override("panel", pill_style)
	var chip: HBoxContainer = HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	pill.add_child(chip)
	var icon: TextureRect = _icon_rect(icon_path, 13)
	icon.modulate = color
	chip.add_child(icon)
	chip.add_child(_label(value, 12, color.lightened(0.15)))
	return pill


func _status_icon(status_id: String) -> String:
	return {
		"paralyze": "res://assets/third_party/lucide/zap.svg",
		"bleed": "res://assets/third_party/lucide/heart.svg",
		"poison": "res://assets/third_party/lucide/sparkles.svg",
		"confusion": "res://assets/third_party/lucide/bot.svg",
		"hidden": "res://assets/third_party/lucide/eye-off.svg",
		"scorch": "res://assets/third_party/lucide/sparkles.svg"
	}.get(status_id, "res://assets/third_party/lucide/sparkles.svg") as String


func _status_color(status_id: String) -> Color:
	return {
		"paralyze": COLORS["gold"],
		"bleed": COLORS["danger"],
		"poison": COLORS["success"],
		"confusion": Color("d897cf"),
		"hidden": COLORS["muted"],
		"scorch": Color("e78a53")
	}.get(status_id, COLORS["ink"]) as Color


func _icon_rect(path: String, side: int) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.texture = load(path) as Texture2D
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = COLORS["ink"] as Color
	return icon


func _category_icon(category: String) -> Texture2D:
	var path: String = {
		"attack": "res://assets/third_party/lucide/swords.svg",
		"response": "res://assets/third_party/lucide/shield.svg",
		"skill": "res://assets/third_party/lucide/sparkles.svg",
		"equipment": "res://assets/third_party/lucide/shopping-bag.svg"
	}.get(category, "res://assets/third_party/lucide/scroll-text.svg") as String
	return load(path) as Texture2D


func _cost_text(definition: Dictionary) -> String:
	var cost: Dictionary = definition.get("cost", {}) as Dictionary
	return "体%d 法%d" % [int(cost.get("stamina", 0)), int(cost.get("mana", 0))]


func _short_text(value: String, maximum: int) -> String:
	var localized := LocalizationScript.text(value)
	var limit := maximum * 2 if LocalizationScript.language == "en" else maximum
	return localized if localized.length() <= limit else "%s…" % localized.left(limit - 1)


func _profession_name(profession: String) -> String:
	return {"vanguard": "先锋", "arcanist": "元素大师", "trickster": "诡术师", "stalker": "猎手", "shooter": "枪手", "assassin": "刺客", "berserker": "狂战士", "ambitionist": "野心家", "adventurer": "冒险家", "guardian": "守护者"}.get(profession, "中立") as String


func _has_definition_command(commands: Array[Dictionary], command_type: String, definition_id: String) -> bool:
	var payload_key: String = "card_id" if command_type == MatchCommandScript.PLAY_CARD else "skill_id"
	for command: Dictionary in commands:
		if String(command.get("type", "")) == command_type and String((command.get("payload", {}) as Dictionary).get(payload_key, "")) == definition_id:
			return true
	return false


func _has_buy_command(commands: Array[Dictionary], market_index: int) -> bool:
	for command: Dictionary in commands:
		if String(command.get("type", "")) == MatchCommandScript.BUY and int((command.get("payload", {}) as Dictionary).get("market_index", -1)) == market_index:
			return true
	return false


func _load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


func _clear_screen() -> void:
	pending_card_visuals.clear()
	play_visual_running = false
	targeting_arrow = null
	card_motion_layer = null
	if screen_root != null:
		remove_child(screen_root)
		screen_root.queue_free()
	screen_root = Control.new()
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen_root)
	modal_layer = null
	settings_open = false


func _clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = false
		child.queue_free()


func _show_fatal_error(message: String) -> void:
	_clear_screen()
	var background: ColorRect = _background()
	screen_root.add_child(background)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.add_child(center)
	var error_label: Label = _label(message, 18, COLORS["danger"] as Color)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.custom_minimum_size.x = 640
	center.add_child(error_label)
