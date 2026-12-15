extends SceneTree

const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const LocalizationScript = preload("res://scripts/ui/localization.gd")
const VIEWPORT_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440)
]

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var original_settings: Dictionary = SaveServiceScript.load_settings().duplicate(true)
	var english_mode: bool = OS.get_cmdline_user_args().has("--language=en")
	var original_replay_exists: bool = FileAccess.file_exists(ProjectSettings.globalize_path(SaveServiceScript.REPLAY_PATH))
	var original_replay_contents: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path(SaveServiceScript.REPLAY_PATH)) if original_replay_exists else ""
	var packed_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_expect(packed_scene != null, "Main scene must load.")
	if packed_scene == null:
		_finish()
		return
	for viewport_size: Vector2i in VIEWPORT_SIZES:
		root.size = viewport_size
		var main: Control = packed_scene.instantiate() as Control
		root.add_child(main)
		await process_frame
		await process_frame
		var language := "en" if english_mode else "zh_CN"
		(main.get("settings") as Dictionary)["language"] = language
		LocalizationScript.set_language(language)
		main.call("_set_text_scale", 1.35)
		main.call("_show_character_select", "对局存档已损坏，无法读取。 副本已保留为 resume_match.json.invalid。")
		await process_frame
		await process_frame
		var notice_label: Label = _find_label_containing(main, "resume_match.json.invalid")
		var scaled_start_button: Button = main.get("start_button") as Button
		_expect(notice_label != null and notice_label.is_visible_in_tree() and _inside_viewport(notice_label, viewport_size), "Corrupt-save feedback must remain visible at maximum text scale at %s." % str(viewport_size))
		_expect(scaled_start_button != null and _inside_viewport(scaled_start_button, viewport_size), "Recovery feedback must leave the start command on-screen at %s (rect %s)." % [str(viewport_size), str(scaled_start_button.get_global_rect() if scaled_start_button != null else Rect2())])
		main.call("_set_text_scale", float(original_settings.get("text_scale", 1.0)))
		main.call("_show_character_select")
		await process_frame
		await process_frame
		_expect(main.get("screen_root") != null, "Character selection must render at %s." % str(viewport_size))
		_expect(_count_buttons(main) >= 10, "Character selection must expose the roster and commands at %s." % str(viewport_size))
		_expect(_is_visible_enabled_button(root.gui_get_focus_owner()), "Character selection must give keyboard focus to a visible enabled button at %s." % str(viewport_size))
		var start_button: Button = main.get("start_button") as Button
		_expect(start_button != null, "Start command must exist at %s." % str(viewport_size))
		var armor_label := "Starting armor 1" if english_mode else "开局护甲 1"
		main.call("_select_character", "zc")
		_expect(armor_label in String((main.get("character_detail_label") as Label).text), "Z&C's starting armor must be visible in character selection at %s." % str(viewport_size))
		main.call("_select_character", "shya")
		var shya_detail: String = (main.get("character_detail_label") as Label).text
		_expect(("Shatterlight" if english_mode else "碎光") in shya_detail and "耀眼闪光" not in shya_detail, "Character selection must display Shya's revised skill.")
		if english_mode:
			for character_id: String in main.get("CHARACTER_ORDER") as Array:
				main.call("_select_character", character_id)
				_check_english_surface(main.get("character_detail_label") as Label)
		(main.get("settings") as Dictionary)["tutorial_seen"] = true
		for guardian: String in ["lenny", "aegis"]:
			main.call("_select_character", guardian)
			var detail := String((main.get("character_detail_label") as Label).text)
			_expect(("Guardian" if english_mode else "守护者") in detail, "Guardian class must be localized")
			start_button.pressed.emit()
			await process_frame
			var game: RefCounted = main.get("state")
			if game.get("profession_choice_pending"):
				main.call("_submit_profession_choice", "")
			await process_frame
			_expect(game.players[0].character_id == guardian and (main.get("skills_button") as Button).text.ends_with("1"), guardian + " must start with its own active skill")
			var model: Node3D = main.board_view.player_models[0]
			_expect(model.scene_file_path.ends_with("Knight.glb"), guardian + " must use the knight")
			main.call("_show_character_select")
			await process_frame
			start_button = main.get("start_button")
		main.call("_select_character", "k")
		_expect(armor_label in String((main.get("character_detail_label") as Label).text), "K's starting armor must be visible in character selection at %s." % str(viewport_size))
		var roster: Array[String] = main.call("_match_roster", "k", 4603) as Array[String]
		_expect(roster[0] == "k" and roster.size() == 4 and roster == main.call("_match_roster", "k", 4603) and roster != main.call("_match_roster", "k", 4604), "The human seat and varied seed-dependent opponents must be reproducible.")
		(main.get("settings") as Dictionary)["tutorial_seen"] = true
		start_button.pressed.emit()
		await process_frame
		await process_frame
		var phase: Label = main.get("turn_phase_label") as Label
		_expect(phase.text == "你的回合 · 准备" and (main.get("end_turn_button") as Button).disabled, "Choosing a class must show turn preparation and block ending the turn.")
		main.call("_submit_profession_choice", "")
		await process_frame
		await process_frame
		var board: Control = main.get("board_view") as Control
		var drawer: Control = main.get("detail_drawer") as Control
		_expect(not drawer.visible, "The detail drawer must start closed.")
		main.call("_toggle_drawer", "market")
		_expect(drawer.visible and (main.get("market_box") as Control).is_visible_in_tree(), "The shared market must open on demand.")
		main.call("_toggle_drawer", "")
		var hand_band: Control = main.get("hand_band") as Control
		var hand_box: HBoxContainer = main.get("hand_box") as HBoxContainer
		var skill_box: VBoxContainer = main.get("skill_box") as VBoxContainer
		var end_turn: Button = main.get("end_turn_button") as Button
		var audio_feedback: Node = main.get("audio_feedback") as Node
		_expect(board != null and board.size.x >= 360.0 and board.size.y >= 360.0, "Board must remain usable at %s." % str(viewport_size))
		_expect(board != null and board.focus_mode == Control.FOCUS_ALL, "Board must accept keyboard focus at %s." % str(viewport_size))
		_expect(hand_band != null and hand_band.size.y >= 140.0, "Hand band must keep its height at %s (actual %s)." % [str(viewport_size), str(hand_band.size if hand_band != null else Vector2.ZERO)])
		_expect(hand_band != null and hand_band.get_global_rect().end.y <= float(viewport_size.y), "Hand band must remain inside %s (rect %s)." % [str(viewport_size), str(hand_band.get_global_rect() if hand_band != null else Rect2())])
		_expect(hand_band.is_ancestor_of(main.get("action_hint_label")), "The next action must be visible beside the hand.")
		var resources: GridContainer = main.get("resources_box") as GridContainer
		var resource_titles: Array[String] = []
		for chip: Node in resources.get_children():
			resource_titles.append((chip.get_child(0) as Label).text)
		_expect(resource_titles == ["生命", "体力", "法力", "护甲", "金币"], "All five resources need visible text labels.")
		_expect(end_turn != null and end_turn.is_visible_in_tree(), "End-turn command must remain visible at %s." % str(viewport_size))
		_expect(phase.text == "你的回合 · 可行动" and not end_turn.disabled, "Finishing class selection must show that the human can act.")
		_expect(String((main.get("skills_button") as Button).text).begins_with("技能 ") and _has_button_containing(skill_box, "可发动"), "Available skills must be identified on the HUD and in the drawer.")
		_expect(audio_feedback != null and audio_feedback.get_child_count() == 6, "Audio feedback channels must be ready at %s." % str(viewport_size))
		_expect(_has_suit_and_rank_button(hand_box), "The opening hand must visibly show a suit symbol and A-10/J/Q/K rank at %s." % str(viewport_size))
		_expect(_has_hand_card_with_details(hand_box), "Hand cards must show title, category, suit, cost and range at %s." % str(viewport_size))
		if english_mode:
			_check_english_surface(main)
		board.call("show_match_event", {"type": "damage", "payload": {"target_id": 1, "amount": 2}})
		_expect((board.get("feedback") as Array).size() == 1, "Damage must create board feedback at %s." % str(viewport_size))
		if viewport_size == VIEWPORT_SIZES[0] and DisplayServer.get_name() != "headless" and not OS.get_environment("BENGZHUI_UI_CAPTURE").is_empty():
			var capture_delay: float = float(OS.get_environment("BENGZHUI_UI_CAPTURE_DELAY")) if not OS.get_environment("BENGZHUI_UI_CAPTURE_DELAY").is_empty() else 0.10
			await create_timer(capture_delay).timeout
			await process_frame
			root.get_texture().get_image().save_png(OS.get_environment("BENGZHUI_UI_CAPTURE"))
		_test_board_projection(board, main.get("state") as RefCounted, viewport_size)
		_expect(_has_button_containing(skill_box, "每回合限1次"), "K's once-per-turn skill limit must be visible at %s." % str(viewport_size))
		_expect(_has_button_containing(skill_box, "本局每职业限1次"), "K's per-profession match limit must be visible at %s." % str(viewport_size))
		_expect(root.gui_get_focus_owner() == board or _is_visible_enabled_button(root.gui_get_focus_owner()), "Match HUD must retain a usable keyboard focus target at %s." % str(viewport_size))
		_test_board_keyboard(board, main, viewport_size)
		main.call("_unhandled_key_input", _key_event(KEY_ESCAPE))
		await process_frame
		await process_frame
		var modal_layer: ColorRect = main.get("modal_layer") as ColorRect
		_expect(bool(main.get("settings_open")) and modal_layer != null and modal_layer.is_visible_in_tree(), "Escape must open settings at %s." % str(viewport_size))
		_expect(root.gui_get_focus_owner() is HSlider, "Settings must focus the first keyboard-adjustable control at %s." % str(viewport_size))
		if english_mode:
			var match_state: RefCounted = main.get("state") as RefCounted
			var snapshot: Dictionary = (match_state.call("deterministic_snapshot") as Dictionary).duplicate(true)
			main.call("_set_language", 0)
			_expect(TranslationServer.translate("结束回合") == "结束回合", "Settings must restore Chinese immediately.")
			main.call("_set_language", 1)
			_expect(TranslationServer.translate("结束回合") == "End turn", "Settings must restore English immediately.")
			_expect(SaveServiceScript.load_settings().get("language") == "en", "Language choice must be saved.")
			_expect(match_state.call("deterministic_snapshot") == snapshot, "Live language switching must preserve the complete match state.")
		main.call("_unhandled_key_input", _key_event(KEY_ESCAPE))
		await process_frame
		await process_frame
		_expect(not bool(main.get("settings_open")), "A second Escape must close settings at %s." % str(viewport_size))
		main.call("_set_text_scale", 1.35)
		main.call("_set_reduced_motion", true)
		main.call("_build_match_screen")
		main.call("_refresh_match_ui")
		await process_frame
		await process_frame
		board = main.get("board_view") as Control
		hand_band = main.get("hand_band") as Control
		end_turn = main.get("end_turn_button") as Button
		_expect(is_equal_approx(float((main.get("settings") as Dictionary).get("text_scale", 0.0)), 1.35), "Maximum text scale must remain applied at %s." % str(viewport_size))
		_expect(bool((main.get("settings") as Dictionary).get("reduced_motion", false)), "Reduced-motion mode must remain enabled at %s." % str(viewport_size))
		_expect(board != null and board.size.x >= 360.0 and board.size.y >= 360.0, "Board must remain usable at maximum text scale at %s." % str(viewport_size))
		_expect(hand_band != null and _inside_viewport(hand_band, viewport_size), "Hand band must remain on-screen at maximum text scale at %s (rect %s)." % [str(viewport_size), str(hand_band.get_global_rect() if hand_band != null else Rect2())])
		_expect(end_turn != null and end_turn.is_visible_in_tree() and _inside_viewport(end_turn, viewport_size), "End-turn control must remain on-screen at maximum text scale at %s (rect %s)." % [str(viewport_size), str(end_turn.get_global_rect() if end_turn != null else Rect2())])
		_expect(_inside_viewport(main.get("turn_phase_label") as Label, viewport_size), "Turn phase must remain visible at maximum text scale at %s." % str(viewport_size))
		main.call("_open_debug_info")
		await process_frame
		if english_mode:
			_check_english_surface(main)
		var modal_description: Label = main.get("modal_description") as Label
		_expect(modal_description != null and modal_description.text.contains("种子"), "Debug panel must expose the match seed at %s." % str(viewport_size))
		main.call("_close_debug_info")
		await process_frame
		main.call("_open_tutorial")
		await process_frame
		if english_mode:
			_check_english_surface(main)
		var modal_actions: VBoxContainer = main.get("modal_actions") as VBoxContainer
		var tutorial_close: Button = modal_actions.get_child(0) as Button
		tutorial_close.pressed.emit()
		await process_frame
		skill_box = main.get("skill_box") as VBoxContainer
		main.call("_toggle_drawer", "combat")
		var skill_button: Button = _first_enabled_button(skill_box)
		_expect(skill_button != null, "At least one starting skill must be usable at %s." % str(viewport_size))
		if skill_button != null:
			skill_button.pressed.emit()
			await process_frame
		if viewport_size == VIEWPORT_SIZES[0]:
			_test_turn_handoff(main)
		SaveServiceScript.save_settings(original_settings)
		main.queue_free()
		await process_frame
	_restore_replay(original_replay_exists, original_replay_contents)
	_finish()


func _test_turn_handoff(main: Control) -> void:
	var match_state: RefCounted = main.get("state")
	var human: Dictionary = match_state.call("player", 0)
	var hand: Array = human["hand"]
	# Use real end-turn and discard commands; pause the AI to observe the handoff.
	main.set("ai_running", true)
	hand.resize(1)
	hand[0] = "iron_body_new#001"
	human["health"] = 2
	hand.append(hand[0])
	match_state.set("pending_skill_discard", {})
	match_state.set("pending_skill_choice", {})
	main.call("_refresh_match_ui")
	(main.get("end_turn_button") as Button).pressed.emit()
	var phase: Label = main.get("turn_phase_label") as Label
	var title: Label = main.get("modal_title") as Label
	var end_turn: Button = main.get("end_turn_button") as Button
	_expect(phase.text == "正在结束你的回合" and end_turn.disabled and title.text == "回合结束 · 弃牌", "Over-limit discards must show that the human turn is still ending.")
	main.call("_toggle_discard_selection", 0)
	main.call("_confirm_discard")
	var opponent_name := String((match_state.call("current_player") as Dictionary).get("name", ""))
	var expected_phase := TranslationServer.translate("%s 的回合") % TranslationServer.translate(opponent_name)
	_expect(phase.text == expected_phase and end_turn.disabled and int(main.get("turn_owner_id")) != 0, "Confirming the final discard must show the opponent taking the turn.")
	var active_seat_text := TranslationServer.translate("%s · 行动中") % TranslationServer.translate(opponent_name)
	var active_seats := 0
	for seat: Button in (main.get("opponents_box") as HBoxContainer).get_children():
		if seat.visible and active_seat_text in seat.text:
			active_seats += 1
	_expect(active_seats == 1, "Exactly one visible opponent must be marked as taking the turn.")
	_expect(main.get("turn_cue") == null, "Reduced motion must preserve the handoff text without animating it.")
	_expect((main.get("skills_button") as Button).text == "技能 0", "The active-skill counter must clear when the turn passes.")


func _check_english_surface(node: Node) -> void:
	if node is Control and (node as Control).is_visible_in_tree():
		if node is Label or node is Button or node is RichTextLabel:
			var source := String(node.get("text"))
			var translated := String(TranslationServer.translate(source))
			var cjk := RegEx.create_from_string("[\\x{3400}-\\x{9fff}]")
			_expect(cjk.search(translated) == null, "Visible English UI must not contain untranslated text: " + translated)
	for child: Node in node.get_children():
		_check_english_surface(child)


func _count_buttons(node: Node) -> int:
	var count: int = 1 if node is Button else 0
	for child: Node in node.get_children():
		count += _count_buttons(child)
	return count


func _test_board_keyboard(board: Control, main: Control, viewport_size: Vector2i) -> void:
	if board == null:
		return
	var match_state: RefCounted = main.get("state") as RefCounted
	var human_position: Vector2i = (match_state.call("player", 0) as Dictionary).get("position", Vector2i.ZERO) as Vector2i
	var selected_players: Array[int] = []
	var selected_cells: Array[Vector2i] = []
	board.player_selected.connect(func(player_id: int) -> void: selected_players.append(player_id))
	board.cell_selected.connect(func(position: Vector2i) -> void: selected_cells.append(position))
	board.call("set_keyboard_cell", human_position)
	board.grab_focus()
	board.call("_gui_input", _key_event(KEY_ENTER))
	_expect(selected_players == [0], "Enter must activate the player under the board cursor at %s." % str(viewport_size))
	var empty_position: Vector2i = _first_empty_board_cell(match_state)
	board.call("set_keyboard_cell", empty_position)
	board.call("_gui_input", _key_event(KEY_ENTER))
	_expect(selected_cells == [empty_position], "Enter must activate an empty board cell at %s." % str(viewport_size))
	var before_move: Vector2i = board.get("keyboard_cell") as Vector2i
	board.call("_gui_input", _key_event(KEY_RIGHT))
	var expected_x: int = mini(before_move.x + 1, int(match_state.get("board_size")) - 1)
	_expect((board.get("keyboard_cell") as Vector2i).x == expected_x, "Arrow keys must move the board cursor at %s." % str(viewport_size))
	var target_ids: Array[int] = [1]
	board.call("set_interactions", main.get("move_commands") as Dictionary, target_ids)
	board.call("focus_selection")
	var opponent_position: Vector2i = (match_state.call("player", 1) as Dictionary).get("position", Vector2i.ZERO) as Vector2i
	_expect(root.gui_get_focus_owner() == board and board.get("keyboard_cell") == opponent_position, "Target selection must focus the first legal player at %s." % str(viewport_size))
	main.call("_refresh_interactions")


func _test_board_projection(board: Control, match_state: RefCounted, viewport_size: Vector2i) -> void:
	if not board is BoardView3D:
		return
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(7, 7), Vector2i(14, 14)]
	for player_value: Variant in match_state.get("players") as Array:
		var player_state: Dictionary = player_value as Dictionary
		if bool(player_state.get("alive", false)):
			cells.append(player_state.get("position", Vector2i.ZERO) as Vector2i)
	for cell: Vector2i in cells:
		var world_position: Vector3 = board.call("_world_position", cell) as Vector3
		var screen_position: Vector2 = board.call("_screen_position", world_position) as Vector2
		_expect(board.call("_cell_at", screen_position) == cell, "3D pointer must select projected cell %s at %s." % [str(cell), str(viewport_size)])


func _first_empty_board_cell(match_state: RefCounted) -> Vector2i:
	var occupied: Array[Vector2i] = []
	for player_value: Variant in match_state.get("players") as Array:
		var player_state: Dictionary = player_value as Dictionary
		if bool(player_state.get("alive", false)):
			occupied.append(player_state.get("position", Vector2i.ZERO) as Vector2i)
	var grid_size: int = int(match_state.get("board_size"))
	for y: int in grid_size:
		for x: int in grid_size:
			var position: Vector2i = Vector2i(x, y)
			if not occupied.has(position):
				return position
	return Vector2i.ZERO


func _first_enabled_button(node: Node) -> Button:
	for child: Node in node.get_children():
		if child is Button and not (child as Button).disabled:
			return child as Button
	return null


func _has_button_containing(node: Node, needle: String) -> bool:
	if node is Button and (node as Button).text.contains(needle):
		return true
	for child: Node in node.get_children():
		if _has_button_containing(child, needle):
			return true
	return false


func _has_suit_and_rank_button(node: Node) -> bool:
	var identity_pattern := RegEx.new()
	identity_pattern.compile("^[♠♥♣♦] (A|[2-9]|10|J|Q|K) · ")
	for child: Node in node.get_children():
		if child is Button and identity_pattern.search((child as Button).text) != null:
			return true
	return false


func _has_hand_card_with_details(node: Node) -> bool:
	for child: Node in node.get_children():
		if child is HandCard:
			if child.find_child("Identity", true, false) != null and child.find_child("CardTitle", true, false) != null and child.find_child("CardArt", true, false) is TextureRect and child.find_child("CardEffect", true, false) != null and child.find_child("CardRange", true, false) != null:
				return true
	return false


func _find_label_containing(node: Node, needle: String) -> Label:
	if node is Label and (node as Label).text.contains(needle):
		return node as Label
	for child: Node in node.get_children():
		var match_label: Label = _find_label_containing(child, needle)
		if match_label != null:
			return match_label
	return null


func _key_event(keycode: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func _is_visible_enabled_button(node: Control) -> bool:
	return node is Button and not (node as Button).disabled and node.is_visible_in_tree()


func _inside_viewport(control: Control, viewport_size: Vector2i) -> bool:
	var rect: Rect2 = control.get_global_rect()
	return rect.position.x >= -0.5 and rect.position.y >= -0.5 and rect.end.x <= float(viewport_size.x) + 0.5 and rect.end.y <= float(viewport_size.y) + 0.5


func _restore_replay(existed: bool, contents: String) -> void:
	var absolute_path: String = ProjectSettings.globalize_path(SaveServiceScript.REPLAY_PATH)
	if not existed:
		SaveServiceScript.clear_replay()
		return
	var file: FileAccess = FileAccess.open(absolute_path, FileAccess.WRITE)
	if file == null:
		failures.append("UI smoke could not restore the original replay file.")
		return
	file.store_string(contents)
	file.close()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("UI_SMOKE_OK: keyboard, accessibility settings, and layout passed at three target resolutions.")
		quit(0)
		return
	for failure: String in failures:
		push_error("UI FAILURE: %s" % failure)
	quit(1)
