extends SceneTree

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const MATCH_STATE := preload("res://scripts/core/match_state.gd")
const MATCH_COMMAND := preload("res://scripts/core/match_command.gd")
const EVENT_DECK := preload("res://scripts/core/event_deck.gd")


class FixtureScreen extends "res://scripts/Main.gd":
	func _after_state_change() -> void:
		_refresh_match_ui()
		_restore_match_focus.call_deferred()

	func _match_roster(character_id: String, _match_seed: int) -> Array[String]:
		return [character_id, "q", "shya", "signal"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	if OS.get_cmdline_user_args().has("--ginger-only"):
		var passed := await _verify_ginger_assault()
		if passed:
			print("GINGER_ASSAULT_OK")
		quit(0 if passed else 1)
		return
	var main: Control = MAIN_SCENE.instantiate() as Control
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings") as Dictionary
	settings["reduced_motion"] = false
	var match_state: RefCounted = MATCH_STATE.new(main.get("rules") as Dictionary, main.get("catalog") as RefCounted, ["k", "q", "shya", "ginger"], 4603)
	match_state.call("drain_events")
	main.set("state", match_state)
	main.call("_build_match_screen")
	main.call("_refresh_match_ui")
	await process_frame
	if not bool(match_state.call("submit_command", MATCH_COMMAND.make(MATCH_COMMAND.SWITCH_PROFESSION, 0, {"profession": ""}))):
		push_error("Cannot complete opening profession choice.")
		quit(1)
		return
	match_state.call("drain_events")
	main.call("_refresh_match_ui")
	await process_frame
	await process_frame
	await process_frame
	var motion_layer: Control = main.get("card_motion_layer") as Control
	var hand_scroll: ScrollContainer = main.get("hand_scroll") as ScrollContainer
	var hand_box: HBoxContainer = main.get("hand_box") as HBoxContainer
	if hand_box.size.x > hand_scroll.size.x and hand_scroll.scroll_horizontal <= 0:
		push_error("Draw animation must scroll new cards into view.")
		quit(1)
		return
	if motion_layer.get_child_count() < 1:
		push_error("Draw animation did not create a flying card.")
		quit(1)
		return
	await _capture("draw")
	await create_timer(0.35).timeout
	var catalog: RefCounted = main.get("catalog") as RefCounted
	var card_id: String = (catalog.call("staged_instance_ids_for_card", "slash_new") as Array[String])[0]
	main.call("_queue_play_visual", {"type": "card_played", "payload": {"player_id": 0, "target_id": 1, "card_id": card_id}})
	main.call("_animate_played_cards")
	if motion_layer.get_child_count() < 1:
		push_error("Play animation did not create a flying card.")
		quit(1)
		return
	await create_timer(0.09).timeout
	await _capture("play")
	await create_timer(0.20).timeout
	var reveal := motion_layer.get_node_or_null("PlayedCardReveal") as Control
	var played_card := reveal.get_node("PlayedCard") as HandCard if reveal != null else null
	if played_card == null or not played_card.detailed or (played_card.find_child("CardArt", true, false) as TextureRect).texture == null:
		push_error("Played card must show full effects and illustration while resolving.")
		quit(1)
		return
	if not Rect2(Vector2.ZERO, Vector2(root.size)).encloses(played_card.get_global_rect()):
		push_error("Played card must fit the viewport.")
		quit(1)
		return
	await _capture("play-readable")
	var response_id: String = (catalog.call("staged_instance_ids_for_card", "heavenly_sense_new") as Array[String])[0]
	main.call("_queue_play_visual", {"type": "response_played", "payload": {"player_id": 1, "card_id": response_id}})
	main.call("_animate_played_cards")
	if (main.get("pending_card_visuals") as Array).size() != 1:
		push_error("Concurrent public plays must queue rather than overlap.")
		quit(1)
		return
	await create_timer(0.60).timeout
	reveal = motion_layer.get_node_or_null("PlayedCardReveal") as Control
	played_card = reveal.get_node("PlayedCard") as HandCard if reveal != null else null
	if played_card == null or String(played_card.definition_data.get("card_id", "")) != "heavenly_sense_new":
		push_error("AI responses must reveal their own card after the previous play.")
		quit(1)
		return
	await _capture("opponent-response")
	await create_timer(0.95).timeout
	var board: BoardView3D = main.get("board_view") as BoardView3D
	board.show_match_event({"type": "damage", "payload": {"source_id": 0, "target_id": 1, "amount": 2}})
	var debris_count: int = 0
	for child: Node in board.world_root.get_children():
		if child is RigidBody3D:
			debris_count += 1
	if debris_count < 8:
		push_error("Damage impact must create physics-driven debris.")
		quit(1)
		return
	await create_timer(0.08).timeout
	await _capture("impact")
	board.show_match_event({"type": "skill_used", "payload": {"player_id": 1, "skill_id": "q_thunderstorm"}})
	if not board.storm_feedback.is_empty():
		push_error("Selecting Q's discard payment must not spawn lightning on the caster.")
		quit(1)
		return
	board.show_match_event({"type": "thunderstorm_struck", "payload": {"source_id": 1, "target_ids": [0, 1, 2]}})
	if board.storm_feedback.map(func(item: Dictionary) -> int: return item["player_id"]) != [0, 2]:
		push_error("Q's lightning must track the affected enemy instead of the caster.")
		quit(1)
		return
	board.show_match_event({"type": "damage", "payload": {"source_id": 1, "target_id": 0, "kind": "lightning", "position": match_state.players[0]["position"], "amount": 2}})
	board.show_match_event({"type": "damage", "payload": {"source_id": 1, "target_id": 2, "kind": "lightning", "position": match_state.players[2]["position"], "amount": 0, "armor_blocked": 2}})
	var storm_found := false
	for child: Node in board.world_root.get_children():
		if child.name == "StormCloud":
			storm_found = true
			break
	if not storm_found:
		push_error("Lightning impact must create a storm cloud feedback layer.")
		quit(1)
		return
	await _capture("storm-cloud")
	await create_timer(BoardView3D.STORM_IMPACT_AT + BoardView3D.STORM_SKELETON_DELAY + 0.04).timeout
	if board.skeleton_feedback.map(func(item: Dictionary) -> int: return item["player_id"]) != [0]:
		push_error("The skeleton flash must appear only on the target that lost health.")
		quit(1)
		return
	await create_timer(0.49).timeout
	for child: Node in board.world_root.get_children():
		if child is RigidBody3D:
			push_error("Impact debris must be removed after feedback completes.")
			quit(1)
			return
	board.show_match_event({"type": "thunderstorm_struck", "payload": {"source_id": 1, "target_ids": [0]}})
	if not bool(board.storm_cut_in.get("compact")) or not board.presenting_thunderstorm(1):
		push_error("A repeat Thunderstorm must use the compact announcement.")
		quit(1)
		return
	settings["reduced_motion"] = true
	board.set_reduced_motion(true)
	board.show_match_event({"type": "thunderstorm_struck", "payload": {"source_id": 1, "target_ids": [0]}})
	if board.presenting_thunderstorm(1) or not board.storm_feedback.is_empty() or not board.storm_cut_in.visible or not bool(board.storm_cut_in.get("static_cue")):
		push_error("Reduced motion must show a static Thunderstorm title without delaying resolution.")
		quit(1)
		return
	board.show_match_event({"type": "damage", "payload": {"source_id": 0, "target_id": 1, "amount": 2}})
	for child: Node in board.world_root.get_children():
		if child is RigidBody3D:
			push_error("Reduced motion must not create physics debris.")
			quit(1)
			return
	main.call("_queue_play_visual", {"type": "card_played", "payload": {"player_id": 0, "target_id": 1, "card_id": card_id}})
	main.call("_animate_played_cards")
	await process_frame
	await process_frame
	reveal = motion_layer.get_node_or_null("PlayedCardReveal") as Control
	if reveal == null or reveal.modulate.a != 1.0 or not bool(main.get("play_visual_running")):
		push_error("Reduced motion must preserve an immediately readable static card reveal.")
		quit(1)
		return
	await create_timer(0.95).timeout
	if motion_layer.get_child_count() != 0 or bool(main.get("play_visual_running")):
		push_error("Completed reveals must release their visual cards and AI wait state.")
		quit(1)
		return
	settings["reduced_motion"] = false
	board.set_reduced_motion(false)
	var players: Array = match_state.get("players") as Array
	players[0]["position"] = Vector2i(7, 7)
	players[1]["position"] = Vector2i(8, 7)
	players[0]["hand"] = [card_id, "slash_new#002"]
	players[0]["stamina"] = 3
	players[1]["hand"] = [response_id]
	players[1]["health"] = 1
	main.call("_refresh_match_ui")
	await create_timer(0.25).timeout
	main.call("_select_card", card_id)
	if not board.target_ids.has(1) or board.range_cells.is_empty():
		push_error("Choosing a hand card must preview the target and range on the board.")
		quit(1)
		return
	await _capture("targeting")
	main.call("_on_board_player_selected", 3)
	if bool(main.get("settings_open")) or not board.target_ids.has(1):
		push_error("An invalid unit click must retain aiming instead of opening the battle history.")
		quit(1)
		return
	var attack := MATCH_COMMAND.make(MATCH_COMMAND.PLAY_CARD, 0, {"card_id": card_id, "target_id": 1})
	var response := MATCH_COMMAND.make(MATCH_COMMAND.RESPOND, 1, {"card_id": response_id})
	if not bool(match_state.call("submit_command", attack)) or not bool(match_state.call("submit_command", response)) or int(players[1]["health"]) != 1:
		push_error("The target must be able to negate the first slash.")
		quit(1)
		return
	var finishing_attack := MATCH_COMMAND.make(MATCH_COMMAND.PLAY_CARD, 0, {"card_id": "slash_new#002", "target_id": 1})
	if not bool(match_state.call("submit_command", finishing_attack)) or int(match_state.get("collapse_count")) != 1:
		push_error("Eliminating the opponent must trigger the first collapse.")
		quit(1)
		return
	main.call("_collect_events")
	main.call("_refresh_match_ui")
	await create_timer(0.15).timeout
	var fallen_tile: Node3D = (board.tile_nodes["0:0"] as Dictionary)["holder"] as Node3D
	if not fallen_tile.visible or fallen_tile.position.y >= 0.0:
		push_error("The first collapsed ring must visibly sink.")
		quit(1)
		return
	await _capture("collapse")
	await create_timer(0.22).timeout
	if fallen_tile.visible:
		push_error("Collapsed tiles must clear after their animation.")
		quit(1)
		return
	await _capture("after-collapse")
	while bool(main.get("play_visual_running")):
		await process_frame
	if not await _verify_tactical_aim(main):
		quit(1)
		return
	main.queue_free()
	await process_frame
	if not await _verify_direction_and_opening():
		quit(1)
		return
	if not await _verify_thunderstorm_ranks():
		quit(1)
		return
	if not await _verify_ginger_assault():
		quit(1)
		return
	if not await _verify_reclaim_board_selection():
		quit(1)
		return
	if not await _verify_pilot_board_selection():
		quit(1)
		return
	print("CARD_MOTION_OK: draw, target previews, knockback, rank payment, first-turn guidance, responses, impact, collapse and reduced motion passed.")
	quit(0)


func _verify_tactical_aim(main: Control) -> bool:
	var match_state: RefCounted = MATCH_STATE.new(main.get("rules") as Dictionary, main.get("catalog") as RefCounted, ["ginger", "q", "k", "signal"], 4603)
	var players: Array = match_state.get("players") as Array
	players[0]["position"] = Vector2i(6, 7)
	players[1]["position"] = Vector2i(7, 7)
	players[2]["position"] = Vector2i(8, 8)
	players[3]["position"] = Vector2i(12, 13)
	var suppress_id := "suppress_new#001"
	players[0]["hand"] = [suppress_id, "slash_new#001", "rally_new#003"]
	match_state.call("drain_events")
	main.set("state", match_state)
	main.call("_build_match_screen")
	main.call("_refresh_match_ui")
	await process_frame
	await process_frame
	var board := main.get("board_view") as BoardView
	var hand := main.get("hand_box") as HBoxContainer
	var suppress_card := hand.get_child(0) as HandCard
	var display_cost: Dictionary = suppress_card.definition_data.get("cost", {}) as Dictionary
	if display_cost != {"stamina": 3, "mana": 1}:
		push_error("Suppress must display its full resource drain in the hand.")
		return false
	suppress_card.grab_focus()
	var inspect_key := InputEventKey.new()
	inspect_key.keycode = KEY_I
	inspect_key.pressed = true
	main.call("_unhandled_key_input", inspect_key)
	if not is_instance_valid(main.get("inspected_card")):
		push_error("The focused card must open a detailed preview with I.")
		return false
	suppress_card = null
	await _capture("inspect")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	main.call("_unhandled_key_input", escape)
	if bool(main.get("settings_open")) or not (match_state.get("command_log") as Array).is_empty():
		push_error("Inspecting with the keyboard must not submit a command.")
		return false
	main.call("_select_card", suppress_id)
	board.set_keyboard_cell(Vector2i(7, 7))
	var hint := main.get("action_hint_label") as Label
	if board.range_cells.size() != 9 or board.target_ids != [1, 2] or "基础伤害 4" not in hint.text:
		push_error("Suppress must preview the nine affected cells and exclude its caster.")
		return false
	await _capture("area-preview")
	main.call("_unhandled_key_input", escape)
	if not board.aim_cells.is_empty() or not (match_state.get("command_log") as Array).is_empty():
		push_error("Escape must clear targeting without paying for the card.")
		return false
	main.call("_select_card", suppress_id)
	var selected_cells: Array[Vector2i] = []
	board.cell_selected.disconnect(Callable(main, "_on_board_cell_selected"))
	board.cell_selected.connect(func(cell: Vector2i) -> void: selected_cells.append(cell))
	board._activate_cell(Vector2i(7, 7))
	var selected_command: Dictionary = (main.get("aimed_cells") as Dictionary).get(Vector2i(7, 7), {}) as Dictionary
	if selected_cells != [Vector2i(7, 7)] or not bool(match_state.call("submit_command", selected_command)):
		push_error("Confirming an occupied cell must target the tile rather than open character history.")
		return false
	return true


func _verify_direction_and_opening() -> bool:
	var main := FixtureScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	main.settings["tutorial_seen"] = false
	main.settings["reduced_motion"] = true
	main._select_character("k")
	main._start_new_match()
	await process_frame
	var opening_draw_labels: Array[String] = []
	for child: Node in main.modal_actions.get_children():
		if child is Button and (child as Button).visible:
			opening_draw_labels.append((child as Button).text)
	if main.settings_open or opening_draw_labels.size() != 2 or not opening_draw_labels.any(func(label: String) -> bool: return "保持" in label and "基础摸 3 张" in label) or not opening_draw_labels.any(func(label: String) -> bool: return "转换" in label and "基础摸 2 张" in label):
		push_error("First launch must show the keep/switch draw comparison without opening the rules modal: %s" % str(opening_draw_labels))
		return false
	await _capture("profession-draw")
	main._submit_profession_choice("")
	if "预览路线" not in main.action_hint_label.text:
		push_error("The opening turn must explain how to preview and confirm movement.")
		return false
	var match_state := main.state
	var players: Array = match_state.get("players") as Array
	players[0]["position"] = Vector2i(7, 7)
	players[1]["position"] = Vector2i(11, 7)
	players[2]["position"] = Vector2i(7, 4)
	players[3]["position"] = Vector2i(9, 9)
	players[0]["hand"] = ["dragon_breath_new#001", "thunderstorm_new#001"]
	players[0]["stamina"] = 3
	players[0]["mana"] = 4
	main._refresh_match_ui()
	main._select_card("dragon_breath_new#001")
	await process_frame
	if not main.area_panel.visible or main.modal_layer.visible or main.board_view.range_cells.size() != 14 or main.board_view.target_ids != [1] or int(players[0]["mana"]) != 4:
		push_error("Dragon Breath must preview its row before spending mana. Panel %s, modal %s, cells %d, targets %s, mana %d." % [main.area_panel.visible, main.modal_layer.visible, main.board_view.range_cells.size(), str(main.board_view.target_ids), players[0]["mana"]])
		return false
	(main.area_actions.get_child(1) as Button).grab_focus()
	await process_frame
	if main.board_view.target_ids != [2]:
		push_error("Keyboard focus must switch Dragon Breath's preview to the column.")
		return false
	await _capture("dragon-column")
	if not main._cancel_aim() or not (players[0]["hand"] as Array).has("dragon_breath_new#001"):
		push_error("Canceling a direction preview must keep Dragon Breath in hand.")
		return false
	main._select_card("thunderstorm_new#001")
	await process_frame
	(main.area_actions.get_child(3) as Button).grab_focus()
	await process_frame
	if main.board_view.range_cells.size() != 4 or main.board_view.target_ids != [3]:
		push_error("The southeast Thunderstorm preview must cover four cells and one target.")
		return false
	await _capture("thunderstorm-southeast")
	(main.area_actions.get_child(3) as Button).pressed.emit()
	var command_log: Array = match_state.get("command_log") as Array
	var chosen: Dictionary = command_log.back() as Dictionary
	if main.area_panel.visible or (chosen.get("payload", {}) as Dictionary).get("value") != "southeast" or int(players[3]["health"]) != int(players[3]["max_health"]) - 2 or int(players[1]["health"]) != int(players[1]["max_health"]):
		push_error("Confirming Thunderstorm must submit the previewed direction and only damage its covered enemy.")
		return false
	while bool(main.get("play_visual_running")) or not (main.get("pending_card_visuals") as Array).is_empty():
		await process_frame
	if not await _verify_dragon_breath_feedback(main):
		return false
	if not await _verify_displacement_preview(main):
		return false
	if not await _verify_knockback_feedback(main):
		return false
	if not await _verify_strategy_variant(main):
		return false
	main.queue_free()
	await process_frame
	return true


func _verify_strategy_variant(main: FixtureScreen) -> bool:
	var player: Dictionary = main.state.get("players")[0]
	player["hand"] = ["slash_new#001", "calm_mind_new#001"]
	player["stamina"] = player["max_stamina"]
	player["mana"] = player["max_mana"]
	main._refresh_match_ui()
	main._toggle_drawer("combat", false)
	await process_frame
	var strategy: Button
	for child: Node in main.skill_box.get_children():
		if child is Button and (child as Button).text.begins_with("奇策"):
			strategy = child as Button
			break
	if strategy == null or strategy.disabled:
		push_error("At full resources, K must have an enabled Strategy button.")
		return false
	strategy.pressed.emit()
	await process_frame
	if not main.area_panel.visible or main.area_actions.get_child_count() != 3:
		push_error("K must be able to choose normal or exhaust Strategy without aiming at a character.")
		return false
	(main.area_actions.get_child(1) as Button).pressed.emit()
	var request: Dictionary = main.state.get("pending_skill_choice")
	if request.get("kind") != "k_strategy_card" or request.get("resolution_count") != 2 + player["max_mana"] or not player["hand"].is_empty():
		push_error("Selecting exhaust Strategy must spend the hand and open the card list with the documented repeat count.")
		return false
	await process_frame
	for child: Node in main.modal_actions.get_children():
		if child is Button and (child as Button).text == "灵魂抽取":
			(child as Button).pressed.emit()
			break
	request = main.state.get("pending_skill_choice")
	if request.get("kind") != "k_strategy_target":
		push_error("K must be able to select a copied card through the skill dialog.")
		return false
	await process_frame
	(main.modal_actions.get_child(0) as Button).pressed.emit()
	if not (main.state.get("pending_skill_choice") as Dictionary).is_empty() or player["last_strategy_record"].get("card_id") != "soul_drain_new#001":
		push_error("Selecting a target through the dialog must finish Strategy.")
		return false
	return true


func _verify_dragon_breath_feedback(main: FixtureScreen) -> bool:
	var board := main.board_view as BoardView3D
	var players: Array = main.state.get("players")
	var hits: Array[int] = []
	board.dragon_breath_impact.connect(func(event: Dictionary) -> void: hits.append(int(event["payload"]["target_id"])))
	for scenario: int in 3:
		var choice_index := mini(1, scenario)
		var reduced := scenario == 2
		board.set_reduced_motion(true)
		players[0]["position"] = Vector2i(7, 7)
		players[1]["position"] = Vector2i(12, 7)
		players[2]["position"] = Vector2i(7, 3)
		players[3]["position"] = Vector2i(4, 7)
		for player: Dictionary in players:
			player["health"] = player["max_health"]
			player["armor"] = 0
		players[0]["hand"] = ["dragon_breath_new#001"]
		players[0]["stamina"] = 3
		players[0]["mana"] = 3
		main.settings["reduced_motion"] = reduced
		main._refresh_match_ui()
		board.set_reduced_motion(reduced)
		hits.clear()
		main._select_card("dragon_breath_new#001")
		await process_frame
		(main.area_actions.get_child(choice_index) as Button).pressed.emit()
		if reduced:
			if not board.fire_waves.is_empty() or not board.fire_hits.is_empty() or players[2]["health"] != int(players[2]["max_health"]) - 2:
				push_error("Reduced motion must settle Dragon Breath without a wave or delayed hit.")
				return false
		else:
			if board.fire_waves.size() != 1 or not hits.is_empty():
				push_error("Dragon Breath must start one wave and delay its hits. Waves: %d, hits: %s, choice: %s, last error: %s." % [board.fire_waves.size(), str(hits), str(main.state.get("pending_skill_choice")), str(main.state.get("last_error"))])
				return false
			var cells: Array[Vector2i] = board.fire_waves[0]["cells"]
			if cells.size() != 14 or not cells.all(func(cell: Vector2i) -> bool: return cell.y == 7 if choice_index == 0 else cell.x == 7):
				push_error("Dragon Breath must animate only its chosen row or column.")
				return false
			var deadline := Time.get_ticks_msec() + 600
			while not board.fire_hits.is_empty() and Time.get_ticks_msec() < deadline:
				await process_frame
			var expected: Array = [3, 1] if choice_index == 0 else [2]
			if not board.fire_hits.is_empty() or hits != expected:
				push_error("Dragon Breath must show only actual damage in flame travel order. Got %s." % str(hits))
				return false
			var reveal := main.card_motion_layer.get_node("PlayedCardReveal")
			var caption := reveal.find_child("PlayedBy", true, false) as Label
			if not board.range_cells.is_empty() or caption == null or "→" in caption.text:
				push_error("The resolved wave must clear its aim and avoid an incorrect single-target caption.")
				return false
			await _capture("dragon-fire-row" if choice_index == 0 else "dragon-fire-column")
		while main.play_visual_running or not main.pending_card_visuals.is_empty():
			await process_frame
	return true


func _verify_displacement_preview(main: FixtureScreen) -> bool:
	var players: Array = main.state.get("players")
	players[0]["position"] = Vector2i(7, 7)
	players[1]["position"] = Vector2i(8, 7)
	players[2]["position"] = Vector2i(10, 7)
	players[3]["position"] = Vector2i(6, 6)
	players[0]["hand"] = ["hand_repel_new#001", "shockwave_new#001"]
	players[0]["stamina"] = 2
	players[0]["mana"] = 2
	var command_count: int = (main.state.get("command_log") as Array).size()
	main._refresh_match_ui()
	main._select_card("hand_repel_new#001")
	main.board_view.set_keyboard_cell(Vector2i(8, 7))
	await process_frame
	var repel := main.board_view.displacement_preview
	if repel.size() != 2 or repel[0]["to"] != Vector2i(9, 7) or repel[0]["blocker_id"] != 2 or "Shya" not in main.action_hint_label.text:
		push_error("Aiming Hand Repel at Q must preview the collision with Shya and both movements.")
		return false
	await _capture("hand-repel")
	main.board_view.set_keyboard_cell(Vector2i(7, 6))
	if not main.board_view.displacement_preview.is_empty() or not main._cancel_aim():
		push_error("Leaving a target must clear the knockback arrows.")
		return false
	main._select_card("shockwave_new#001")
	await process_frame
	var shock := main.board_view.displacement_preview
	if not main.area_panel.visible or shock.size() != 2 or shock[1]["to"] != Vector2i(5, 5) or (main.state.get("command_log") as Array).size() != command_count:
		push_error("Selecting Shockwave must show a diagonal forecast and wait for confirmation.")
		return false
	await _capture("shockwave")
	if not main._cancel_aim() or main.area_panel.visible or not main.board_view.displacement_preview.is_empty() or (main.state.get("command_log") as Array).size() != command_count:
		push_error("Canceling a Shockwave preview must clear the forecast without submitting a command.")
		return false
	main._select_card("shockwave_new#001")
	(main.area_actions.get_child(1) as Button).pressed.emit()
	if (main.state.get("command_log") as Array).size() != command_count + 1 or players[3]["position"] != Vector2i(5, 5):
		push_error("Confirming Shockwave must submit one command and apply its previewed displacement.")
		return false
	while main.play_visual_running or not main.pending_card_visuals.is_empty():
		await process_frame
	return true


func _verify_knockback_feedback(main: FixtureScreen) -> bool:
	var board := main.board_view as BoardView3D
	var players: Array = main.state.get("players")
	var target := board.player_nodes[1] as Node3D
	var origin := board._world_position(Vector2i(8, 7))
	var destination := board._world_position(Vector2i(9, 7))
	var contacts: Array[int] = []
	board.knockback_impact.connect(func() -> void: contacts.append(1))
	for reduce_motion: bool in [false, true]:
		board.set_reduced_motion(true)
		players[0]["position"] = Vector2i(7, 7)
		players[1]["position"] = Vector2i(8, 7)
		players[2]["position"] = Vector2i(10, 7)
		players[3]["position"] = Vector2i(6, 6)
		players[0]["hand"] = ["hand_repel_new#001"]
		players[0]["stamina"] = 3
		players[1]["hand"] = []
		players[1]["armor"] = 0
		players[1]["health"] = 6
		board.feedback.clear()
		contacts.clear()
		main.settings["reduced_motion"] = reduce_motion
		main._refresh_match_ui()
		board.set_reduced_motion(reduce_motion)
		main._select_card("hand_repel_new#001")
		main._on_board_player_selected(1)
		var direct := board.feedback.filter(func(item: Dictionary) -> bool: return item["player_id"] == 1 and not item["collision"])
		if players[1]["position"] != Vector2i(9, 7) or players[1]["health"] != 4 or direct.size() != 1 or direct[0]["position"] != Vector2i(8, 7):
			push_error("Hand Repel must record the initial hit at its original cell and settle gameplay immediately.")
			return false
		if reduce_motion:
			if target.position != destination or contacts.size() != 1 or not board.feedback.back()["collision"]:
				push_error("Reduced motion must place the actor and show the collision immediately.")
				return false
		else:
			if target.position != origin or not contacts.is_empty() or board.feedback.back()["collision"]:
				push_error("The collision effect must wait until the actor reaches the obstruction.")
				return false
			await create_timer(0.29).timeout
			if not target.position.is_equal_approx(destination) or contacts.size() != 1 or not board.feedback.back()["collision"] or board.feedback.back()["position"] != Vector2i(9, 7):
				push_error("The actor must stop at the legal destination and show the collision there once.")
				return false
			await _capture("knockback-collision")
		while main.play_visual_running or not main.pending_card_visuals.is_empty():
			await process_frame
	return true


func _verify_thunderstorm_ranks() -> bool:
	var main := FixtureScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	main.settings["text_scale"] = 1.35
	main.theme = main._build_theme(1.35)
	main.settings["reduced_motion"] = true
	var match_state := MATCH_STATE.new(main.rules, main.catalog, ["q", "k", "shya", "signal"], 4603)
	match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.SWITCH_PROFESSION, 0, {"profession": ""}))
	var offer: Dictionary = match_state.pending_skill_choice
	match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.SKILL_CHOICE, 0, {"request_id": offer["request_id"], "value": "skip"}))
	match_state.players[0]["hand"] = ["rally_new#003", "crossfire_new#003", "slash_new#001"]
	match_state.players[0]["position"] = Vector2i(7, 7)
	match_state.players[1]["position"] = Vector2i(8, 7)
	match_state.drain_events()
	main.state = match_state
	main._build_match_screen()
	main._refresh_match_ui()
	main._select_skill("q_thunderstorm")
	await process_frame
	var payment := main.modal_actions.get_child(0) as Label
	var king := main.modal_actions.get_child(1) as CheckButton
	var ten := main.modal_actions.get_child(2) as CheckButton
	var ace := main.modal_actions.get_child(3) as CheckButton
	var confirm := main.modal_actions.get_child(4) as Button
	if payment == null or king == null or ten == null or ace == null or confirm == null or not confirm.disabled:
		push_error("Thunderstorm must render a disabled confirmation and the three exact card copies.")
		return false
	king.grab_focus()
	king.button_pressed = true
	if not confirm.disabled or "♥ K (13) = 13" not in payment.text or root.gui_get_focus_owner() != king:
		push_error("Checking a card must show its numeric contribution and retain keyboard focus.")
		return false
	ten.button_pressed = true
	ace.button_pressed = true
	if not confirm.disabled or "= 24" not in payment.text:
		push_error("A rank sum above 23 must disable confirmation.")
		return false
	ace.button_pressed = false
	if confirm.disabled or "♥ K (13) + ♣ 10 = 23" not in payment.text:
		push_error("The exact sum must enable confirmation and show both suits.")
		return false
	await _capture("rank-payment")
	main.settings["reduced_motion"] = false
	var board := main.board_view as BoardView3D
	board.set_reduced_motion(false)
	var impact_count: Array[int] = []
	board.thunderstorm_impact.connect(func() -> void: impact_count.append(1))
	confirm.pressed.emit()
	if main.modal_layer.visible or not board.presenting_thunderstorm(0) or not impact_count.is_empty() or board.storm_damage.size() != 1:
		push_error("Q's paid Thunderstorm must defer visual damage and keep the rank dialog off the board during the cut-in.")
		return false
	await create_timer(0.25).timeout
	await _capture("thunder-cut-in")
	await create_timer(BoardView3D.STORM_IMPACT_AT - 0.17).timeout
	if impact_count.size() != 1 or not board.storm_damage.is_empty():
		push_error("Thunderstorm must emit one impact cue and release damage feedback on the beat.")
		return false
	await create_timer(0.085).timeout
	await _capture("thunder-strike")
	if board.presenting_thunderstorm(0):
		await board.thunderstorm_presentation_finished
	await process_frame
	var receipt := main.modal_actions.get_child(0) as Label
	var options := main.modal_actions.get_child(1) as GridContainer
	if receipt == null or options == null or "♥ K (13) + ♣ 10 = 23" not in receipt.text or options.get_child_count() != 13:
		push_error("Paying the cost must retain the rank receipt and expose all thirteen draw choices.")
		return false
	var ace_choice := options.get_child(0) as Button
	var king_choice := options.get_child(12) as Button
	if "A" not in ace_choice.text or "1" not in ace_choice.text or "K" not in king_choice.text or "13" not in king_choice.text or not Rect2(Vector2.ZERO, Vector2(root.size)).encloses(king_choice.get_global_rect()):
		push_error("Ace and King must show their draw counts and stay inside the 720p window at 1.35x.")
		return false
	await _capture("rank-choice")
	ace_choice.pressed.emit()
	if match_state.players[0].get("thunderstorm_rank") != 1:
		push_error("Choosing Ace must still submit the normal rank-1 command.")
		return false
	main.queue_free()
	await process_frame
	return true


func _verify_ginger_assault() -> bool:
	var main := FixtureScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	main.settings["reduced_motion"] = false
	var match_state := MATCH_STATE.new(main.rules, main.catalog, ["ginger", "q", "shya", "signal"], 4603)
	match_state.players[0]["position"] = Vector2i(7, 7)
	match_state.players[1]["position"] = Vector2i(8, 7)
	match_state.players[1]["armor"] = 0
	match_state.drain_events()
	main.state = match_state
	main._build_match_screen()
	main._refresh_match_ui()
	await process_frame
	var board := main.board_view as BoardView3D
	var skill: Dictionary = {}
	for command: Dictionary in match_state.legal_commands(0):
		if command["type"] == MATCH_COMMAND.USE_SKILL and match_state.skill_usage_policy(0, command["payload"]["skill_id"]).get("revised_skill_id") == "ginger_power":
			skill = command
			break
	if skill.is_empty():
		push_error("The Ginger fixture needs an adjacent target for Forceful Assault.")
		return false
	main._submit_human_command(skill)
	if not board.presenting_ginger(0) or main.modal_layer.visible or board.ginger_cut_in.get("artwork") != BoardView3D.GINGER_PORTRAIT:
		push_error("Forceful Assault must play Ginger's portrait before the max-health choice.")
		return false
	await create_timer(0.21).timeout
	await _capture("ginger-assault-cut-in")
	if board.presenting_ginger(0):
		await board.ginger_presentation_finished
	if not main.modal_layer.visible or (main.modal_actions.get_child(0) as Button).text != "维持生命上限":
		push_error("Forceful Assault must expose a named max-health choice after the cut-in.")
		return false
	(main.modal_actions.get_child(0) as Button).pressed.emit()
	var discard: Dictionary = match_state.pending_skill_discard
	var hand: Array = match_state.players[0]["hand"]
	main._submit_human_command(MATCH_COMMAND.make(MATCH_COMMAND.SKILL_DISCARD, 0, {"request_id": discard["request_id"], "card_ids": [hand[0], hand[1]]}))
	var target_request: Dictionary = match_state.pending_skill_choice
	if target_request.get("kind") != "ginger_power_target":
		push_error("Paying the two-card cost must open the target choice.")
		return false
	main._submit_human_command(MATCH_COMMAND.make(MATCH_COMMAND.SKILL_CHOICE, 0, {"request_id": target_request["request_id"], "value": 1}))
	var charge_hits := board.weapon_hits.filter(func(hit: Dictionary) -> bool: return hit["event"]["payload"].get("weapon_visual") == "ginger_charge")
	if charge_hits.size() != 1 or charge_hits[0]["event"]["payload"]["target_id"] != 1 or main.modal_layer.visible or not board.presenting_ginger(0):
		push_error("Charge feedback must track the chosen target and finish before the reward choice.")
		return false
	await create_timer(0.19).timeout
	await _capture("ginger-assault-impact")
	if board.presenting_ginger(0):
		await board.ginger_presentation_finished
	if not main.modal_layer.visible or match_state.pending_skill_choice.get("kind") != "ginger_power_reward":
		push_error("Reckless Charge must reopen its reward choice after impact.")
		return false
	main._set_reduced_motion(true)
	board.show_match_event({"type": "skill_used", "payload": {"player_id": 0, "skill_id": "ginger_power"}})
	if board.presenting_ginger(0) or not bool(board.ginger_cut_in.get("static_cue")) or not main.modal_layer.visible:
		push_error("Reduced motion must leave the reward immediately accessible.")
		return false
	main.queue_free()
	await process_frame
	return true


func _verify_pilot_board_selection() -> bool:
	var main := FixtureScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	main.settings["reduced_motion"] = true
	var match_state := MATCH_STATE.new(main.rules, main.catalog, ["ginger", "q", "shya", "signal"], 243)
	for event: Dictionary in main.catalog.get("events"):
		if event["id"] == "pilot_new":
			match_state.event_deck = EVENT_DECK.new([event], 17)
			break
	match_state.call("_draw_event", 0)
	main.state = match_state
	main._build_match_screen()
	main._after_state_change()
	await process_frame
	var board := main.board_view
	if main.modal_layer.visible or not main.area_panel.visible or root.gui_get_focus_owner() != board or not board.move_commands.has("4:0"):
		push_error("Pilot must present highlighted destinations and keyboard focus on the board.")
		return false
	var command_count := match_state.command_log.size()
	board.set_keyboard_cell(Vector2i(4, 0))
	board._activate_cell(board.keyboard_cell)
	if board.move_path_cells.size() != 4 or match_state.command_log.size() != command_count:
		push_error("The first Pilot selection must preview the route without submitting.")
		return false
	board._activate_cell(board.keyboard_cell)
	if match_state.players[0]["position"] != Vector2i(4, 0) or main.area_panel.visible:
		push_error("The second Pilot selection must confirm the move and clear the event controls.")
		return false
	main.queue_free()
	await process_frame
	return true


func _verify_reclaim_board_selection() -> bool:
	var main := FixtureScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	main.settings["reduced_motion"] = true
	var match_state := MATCH_STATE.new(main.rules, main.catalog, ["maddy", "q", "shya", "signal"], 143)
	match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.SWITCH_PROFESSION, 0, {"profession": ""}))
	match_state.players[0]["position"] = Vector2i(7, 7)
	match_state.players[0]["hand"] = ["slash_new#001"]
	match_state.players[0]["stamina"] = 3
	match_state.players[1]["position"] = Vector2i(7, 8)
	match_state.players[1]["hand"] = []
	match_state.drain_events()
	main.state = match_state
	main._build_match_screen()
	main._refresh_match_ui()
	main._select_card("slash_new#001")
	main.board_view._activate_cell(Vector2i(7, 8))
	await process_frame
	if match_state.pending_skill_choice.get("kind") != "maddy_reclaim_offer" or not main.modal_layer.visible:
		push_error("Dealing actual damage as Maddy must offer Reclaim.")
		return false
	(main.modal_actions.get_child(0) as Button).pressed.emit()
	await process_frame
	var board := main.board_view
	if main.modal_layer.visible or board.aim_cells.is_empty() or root.gui_get_focus_owner() != board:
		push_error("Accepting Reclaim must display eligible board cells.")
		return false
	var keys := board.aim_cells.keys().slice(0, 3)
	board._activate_cell(keys[0])
	if board.aim_cells.has(keys[0]) or not board.range_cells.has(keys[0]):
		push_error("Reclaim must highlight a chosen tile separately and prevent duplicate selection.")
		return false
	var command_count := match_state.command_log.size()
	board._activate_cell(keys[0])
	if match_state.command_log.size() != command_count:
		push_error("Clicking an already-chosen tile must not submit a command.")
		return false
	board._activate_cell(keys[1])
	await _capture("maddy-reclaim")
	board.set_keyboard_cell(keys[2])
	board._activate_cell(board.keyboard_cell)
	if not board.aim_cells.is_empty() or not match_state.pending_skill_choice.is_empty() or not match_state.players[0]["flags"].has("maddy_reclaim_pending_tiles"):
		push_error("A third board selection must finish Reclaim and keep its scheduled terrain change.")
		return false
	while main.play_visual_running or not main.pending_card_visuals.is_empty():
		await process_frame
	main.queue_free()
	await process_frame
	return true


func _capture(name: String) -> void:
	var directory: String = OS.get_environment("BENGZHUI_CARD_CAPTURE_DIR")
	var capture_names := OS.get_environment("BENGZHUI_CARD_CAPTURE_NAME")
	if directory.is_empty() or DisplayServer.get_name() == "headless" or (not capture_names.is_empty() and name not in capture_names.split(",")):
		return
	await process_frame
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty():
		push_error("Unable to capture the Godot frame for %s." % name)
		return
	frame.save_png(directory.path_join("%s.png" % name))
