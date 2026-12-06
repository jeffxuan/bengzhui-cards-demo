extends SceneTree

const MainScreen := preload("res://scripts/Main.gd")
const Match := preload("res://scripts/core/match_state.gd")
const Command := preload("res://scripts/core/match_command.gd")
const Cues := preload("res://scripts/ui/card_effect_cues.gd")

const ROSTER: Array[String] = ["k", "signal", "maddy", "ginger"]
const FIXTURES := [
	["iron_body_new#001", "guard", 1, -1],
	["rally_new#001", "heal", 0, -1],
	["scout_new#001", "draw", 2, -1],
	["digging_new#001", "coin", 2, -1],
	["calm_mind_new#001", "resource", 1, -1],
	["cleaver_new#001", "weapon", 0, -1],
	["thorn_armor_new#001", "armor", 0, -1],
	["gold_magnet_new#001", "accessory", 0, -1],
	["trek_new#001", "move", 0, -1],
	["tactical_retreat_new#001", "move", 0, -1],
	["slash_new#001", "strike", 0, 1],
	["swift_attack_new#001", "strike", 0, 1],
]
const VIDEO_CARDS := ["iron_body_new#001", "rally_new#001", "scout_new#001", "cleaver_new#001", "tactical_retreat_new#001", "swift_attack_new#001"]
var capture_frame := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := MainScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	var match_state := Match.new(main.rules, main.catalog, ROSTER, 4603)
	if not match_state.submit_command(Command.make(Command.SWITCH_PROFESSION, 0)):
		_fail("Opening profession command failed.")
		return
	match_state.drain_events()
	main.state = match_state
	main.settings["reduced_motion"] = false
	main._build_match_screen()
	main._refresh_match_ui()
	await process_frame
	var board := main.board_view as BoardView3D
	var catalog := main.catalog as ContentCatalog
	var gun_output := OS.get_environment("BENGZHUI_GUN_CAPTURE_DIR")
	if not gun_output.is_empty():
		var recorded := await _verify_gun_areas(main, board, match_state, gun_output)
		main.queue_free()
		await process_frame
		if recorded:
			print("GUN_AREA_RECORDING_OK: %d frames." % capture_frame)
		quit(0 if recorded else 1)
		return
	var used_index := {}
	var copies := 0
	for definition: Dictionary in catalog.staged_cards:
		var card_id: String = definition["id"]
		var expected := Cues.family_for(definition, board.card_cue_index)
		for instance_id: String in catalog.staged_instance_ids_for_card(card_id):
			board.card_cues.clear()
			board.show_card_activation({"player_id": 0}, catalog.resolve_card(instance_id))
			if expected.is_empty() or board.card_cues.size() != 1 or board.card_cues[0]["family"] != expected:
				_fail("Card instance missed its play cue: %s." % instance_id)
				return
			copies += 1
		if definition["category"] != "equipment":
			used_index[card_id] = expected
	var mapped_count := 0
	for group: String in Cues.CARD_FAMILIES.values():
		mapped_count += group.split(" ").size()
	if mapped_count != used_index.size() or used_index.size() != board.card_cue_index.size():
		_fail("Card cue groups contain duplicate or obsolete IDs.")
		return

	var output := OS.get_environment("BENGZHUI_CUE_CAPTURE_DIR")
	for reduce_motion: bool in [false, true]:
		board.set_reduced_motion(reduce_motion)
		main.settings["reduced_motion"] = reduce_motion
		for fixture: Array in FIXTURES:
			var card_id: String = fixture[0]
			var family: String = fixture[1]
			var amount: int = fixture[2]
			var target_id: int = fixture[3]
			board.card_cues.clear()
			match_state.players[0]["hand"] = [card_id]
			match_state.players[0]["position"] = Vector2i(7, 7)
			match_state.players[0]["last_action_direction"] = [1, 0]
			match_state.players[0]["health"] = 4
			match_state.players[0]["armor"] = 0
			match_state.players[0]["equipment"] = {}
			match_state.players[0]["equipment_copies"] = {}
			match_state.players[0]["equipment_durability"] = {}
			match_state.players[0]["mana"] = 0 if family == "resource" else 2
			match_state.players[0]["stamina"] = 2
			match_state.players[0]["turn_category_uses"] = {}
			match_state.players[1]["position"] = Vector2i(9, 7)
			match_state.players[1]["hand"] = []
			main._refresh_match_ui()
			var payload := {"card_id": card_id, "target_id": 0 if target_id < 0 else target_id}
			var legal := match_state.legal_commands(0).filter(func(command: Dictionary) -> bool:
				return command["type"] == Command.PLAY_CARD and command["payload"].get("card_id") == card_id
			)
			if not legal.is_empty():
				payload = legal[0]["payload"]
			if not match_state.submit_command(Command.make(Command.PLAY_CARD, 0, payload)):
				_fail("Fixture could not play %s: %s." % [card_id, match_state.last_error])
				return
			main._collect_events()
			main._refresh_match_ui()
			if not board.card_cues.any(func(cue: Dictionary) -> bool: return cue["family"] == family and int(cue["amount"]) == amount):
				_fail("Live play failed to produce %s cue (%d) for %s in motion mode %s: %s." % [family, amount, card_id, not reduce_motion, board.card_cues])
				return
			if card_id in ["tactical_retreat_new#001", "swift_attack_new#001"]:
				var destination := Vector2i(5, 7) if family == "move" else Vector2i(9, 7)
				if not board.card_cues.any(func(cue: Dictionary) -> bool: return cue["family"] == family and cue["resolved"] and cue["origin"] == Vector2i(7, 7) and cue["position"] == destination):
					_fail("Effect must connect the actual origin and destination for %s." % card_id)
					return
			if not output.is_empty() and DisplayServer.get_name() != "headless" and not reduce_motion:
				if card_id in VIDEO_CARDS:
					await _capture_clip(output)
				else:
					await create_timer(0.19).timeout
					RenderingServer.force_draw(false)
					root.get_texture().get_image().save_png(output.path_join("%s.png" % family))
			while main.play_visual_running or not main.pending_card_visuals.is_empty():
				await process_frame
	var areas_ok := await _verify_gun_areas(main, board, match_state, "")
	main.queue_free()
	await process_frame
	if not areas_ok:
		quit(1)
		return
	print("CARD_CUES_OK: %d card definitions, %d copies, %d live-play cases in each motion mode." % [catalog.staged_cards.size(), copies, FIXTURES.size()])
	quit(0)


func _verify_gun_areas(main: MainScreen, board: BoardView3D, state: Match, output: String) -> bool:
	var contacts: Array[int] = []
	board.gun_area_impact.connect(func(event: Dictionary) -> void: contacts.append(int(event["payload"]["target_id"])))
	for style: String in ["scatter", "suppress"]:
		for mode: String in ["normal", "reduced", "toggle"]:
			board.feedback.clear()
			contacts.clear()
			board.set_reduced_motion(mode == "reduced")
			main.settings["reduced_motion"] = mode == "reduced"
			var players := state.players
			var card_id := style + "_new#001"
			players[0]["hand"] = [card_id]
			players[0]["stamina"] = 1
			players[0]["mana"] = 1
			players[0]["turn_category_uses"] = {}
			players[0]["position"] = Vector2i(7, 7)
			players[1]["position"] = Vector2i(11, 7) if style == "scatter" else Vector2i(11, 10)
			players[2]["position"] = Vector2i(8, 7) if style == "scatter" else Vector2i(12, 11)
			players[3]["position"] = Vector2i(8, 8) if style == "scatter" else Vector2i(13, 10)
			for id: int in range(1, 4):
				players[id]["health"] = 5
				players[id]["armor"] = 0
				players[id]["hand"] = []
			main._refresh_match_ui()
			if mode == "normal" and not output.is_empty():
				await _capture_clip(output, 7)
			var options := state.legal_commands(0).filter(func(command: Dictionary) -> bool:
				var payload: Dictionary = command["payload"]
				return command["type"] == Command.PLAY_CARD and payload.get("card_id") == card_id and (style == "scatter" or payload.get("position") == [11, 10])
			)
			if options.is_empty() or not state.submit_command(options[0]):
				push_error("Could not play the area card %s." % card_id)
				return false
			main._collect_events()
			if style == "scatter":
				if not board.gun_area_waves.is_empty():
					push_error("Scatter started before its direction was chosen.")
					return false
				var choices := state.legal_commands(0).filter(func(command: Dictionary) -> bool:
					return command["type"] == Command.SKILL_CHOICE and command["payload"].get("value") == "right"
				)
				if choices.is_empty() or not state.submit_command(choices[0]):
					push_error("Could not confirm Scatter's direction.")
					return false
				main._collect_events()
			main._refresh_match_ui()
			var expected_health := 4 if style == "scatter" else 3
			if int(players[1]["health"]) != expected_health or int(players[2]["health"]) != expected_health or int(players[3]["health"]) != 5:
				push_error("The chosen footprint did not match actual damage for %s." % style)
				return false
			var expected_order := [2, 1] if style == "scatter" else [1, 2]
			if mode == "reduced":
				if not board.gun_area_waves.is_empty() or not board.gun_area_hits.is_empty() or board.feedback.size() != 2 or not contacts.is_empty():
					push_error("Reduced motion must display both damage results immediately.")
					return false
			else:
				var footprint := Rect2i(8, 7, 5, 1) if style == "scatter" else Rect2i(10, 9, 3, 3)
				if board.gun_area_waves.size() != 1 or board.gun_area_waves[0]["footprint"] != footprint or board.gun_area_hits.size() != 2 or not board.feedback.is_empty():
					push_error("The area wave must carry its confirmed footprint and queue each hit.")
					return false
				if mode == "toggle":
					board.set_reduced_motion(true)
				elif not output.is_empty():
					await _capture_clip(output)
				else:
					var deadline := Time.get_ticks_msec() + 750
					while not board.gun_area_hits.is_empty() and Time.get_ticks_msec() < deadline:
						await process_frame
				var labels_expired := mode == "normal" and not output.is_empty()
				if contacts != expected_order or not board.gun_area_hits.is_empty() or (not labels_expired and board.feedback.size() != 2):
					push_error("Expected %s contacts for %s (%s), saw %s." % [expected_order, style, mode, contacts])
					return false
			while main.play_visual_running or not main.pending_card_visuals.is_empty():
				await process_frame
	return true


func _capture_clip(output: String, frame_count: int = 23) -> void:
	var started := Time.get_ticks_msec()
	for frame: int in frame_count:
		var deadline := started + int(float(frame) * 1000.0 / 24.0)
		await process_frame
		while Time.get_ticks_msec() < deadline:
			await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg(output.path_join("%04d.jpg" % capture_frame), 0.94)
		capture_frame += 1


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
