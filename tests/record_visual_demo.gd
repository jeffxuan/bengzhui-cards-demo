extends SceneTree

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const MATCH_STATE := preload("res://scripts/core/match_state.gd")
const MATCH_COMMAND := preload("res://scripts/core/match_command.gd")
const FPS := 24
const SEED := 4603
const ROSTER: Array[String] = ["q", "ginger", "maddy", "signal"]

var frame_index := 0
var output_dir := ""
var audio_cues: Array[Dictionary] = []
var capture_start_us := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	output_dir = OS.get_environment("BENGZHUI_RECORD_DIR")
	if output_dir.is_empty():
		push_error("Set BENGZHUI_RECORD_DIR to an existing directory.")
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	var main: Control = MAIN_SCENE.instantiate() as Control
	root.add_child(main)
	await process_frame
	var catalog: RefCounted = main.get("catalog") as RefCounted
	var rules: Dictionary = main.get("rules") as Dictionary
	var args := OS.get_cmdline_user_args()
	var scenarios: Array[String] = []
	if "--signature-effects" in args:
		scenarios = ["poison_strike", "poison_block", "shockwave"]
	elif "--status-effects" in args:
		scenarios = ["poison_strike", "blood_surge", "poison_burst", "poison_response"]
	elif "--spell-effects" in args:
		scenarios = ["firebolt", "chaos", "fire_block", "fire_response"]
	elif "--shot-effects" in args:
		scenarios = ["sniper", "rapid_fire", "shot_block", "shot_response"]
	elif "--blade-effects" in args:
		scenarios = ["hit", "heavy", "armor", "response"]
	elif "--combat-effects" in args:
		scenarios = ["shockwave", "armor", "response"]
	if not scenarios.is_empty():
		await _record_combat_effects(main, rules, catalog, scenarios)
		return
	var ai: RefCounted = main.get("ai_controller") as RefCounted
	var probe: RefCounted = MATCH_STATE.new(rules, catalog, ROSTER, SEED)
	probe.call("drain_events")
	var commands: Array[Dictionary] = []
	var hit_indices: Array[int] = []
	for _step: int in 250:
		if bool(probe.get("finished")) or hit_indices.size() >= 4:
			break
		var actor_id: int = _required_actor(probe)
		var command: Dictionary = ai.call("choose_command", probe, actor_id) as Dictionary
		if command.is_empty() or not bool(probe.call("submit_command", command)):
			push_error("Failed to prepare replay at command %d." % commands.size())
			quit(1)
			return
		commands.append(command)
		var events: Array[Dictionary] = probe.call("drain_events") as Array[Dictionary]
		for event: Dictionary in events:
			if String(event.get("type", "")) == "damage" and int((event.get("payload", {}) as Dictionary).get("amount", 0)) > 0:
				hit_indices.append(commands.size() - 1)
				break
	if hit_indices.is_empty():
		push_error("No real damage event found in the fixed-seed match.")
		quit(1)
		return
	var start_index: int = maxi(0, hit_indices[0] - 4)
	var end_index: int = mini(commands.size(), hit_indices[min(2, hit_indices.size() - 1)] + 1)
	var state: RefCounted = MATCH_STATE.new(rules, catalog, ROSTER, SEED)
	state.call("drain_events")
	for index: int in start_index:
		state.call("submit_command", commands[index])
		state.call("drain_events")
	main.set("ai_running", true)
	(main.get("settings") as Dictionary)["reduced_motion"] = false
	main.set("state", state)
	main.set("selected_character_id", "q")
	main.call("_build_match_screen")
	main.call("_refresh_match_ui")
	await _capture_seconds(1.0)
	# Dedicated Q showcase: the storm cloud is a skill cue, not a generic lightning hit.
	var board: BoardView3D = main.get("board_view") as BoardView3D
	board.show_match_event({"type": "skill_used", "payload": {"player_id": 0, "target_id": 1, "skill_id": "q_thunderstorm"}})
	board.call("_spawn_skeleton_flash", 1)
	await _capture_seconds(1.15)
	for index: int in range(start_index, end_index):
		if not bool(state.call("submit_command", commands[index])):
			push_error("Replay diverged at command %d." % index)
			quit(1)
			return
		var events: Array[Dictionary] = (state.get("recent_events") as Array[Dictionary]).duplicate(true)
		for event: Dictionary in events:
			var event_type: String = String(event.get("type", ""))
			if event_type in ["card_played", "skill_used", "damage", "defeated", "board_collapsed"]:
				audio_cues.append({"frame": frame_index, "type": event_type, "amount": int((event.get("payload", {}) as Dictionary).get("amount", 0))})
		main.call("_collect_events")
		main.call("_refresh_match_ui")
		var hold: float = 0.72 if _has_damage(events) else (0.40 if _has_card(events) else 0.18)
		await _capture_seconds(hold)
	await _capture_seconds(1.0)
	var metadata := {"fps": FPS, "frames": frame_index, "seed": SEED, "first_hit_command": hit_indices[0], "start_command": start_index, "end_command": end_index, "audio_cues": audio_cues}
	var metadata_file: FileAccess = FileAccess.open(output_dir.path_join("recording.json"), FileAccess.WRITE)
	metadata_file.store_string(JSON.stringify(metadata, "  "))
	metadata_file.close()
	print("RECORDING_OK: frames=%d hits=%d commands=%d-%d" % [frame_index, hit_indices.size(), start_index, end_index])
	quit(0)


func _record_combat_effects(main: Control, rules: Dictionary, catalog: RefCounted, scenarios: Array[String]) -> void:
	var settings: Dictionary = main.get("settings")
	var audio := AudioEffectRecord.new()
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.add_bus_effect(bus, audio)
	for reduce_motion: bool in [false, true]:
		for scenario: String in scenarios:
			var match_state := MATCH_STATE.new(rules, catalog, ["k", "signal", "maddy", "ginger"], SEED)
			if not match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.SWITCH_PROFESSION, 0, {"profession": ""})):
				_fail_combat_recording("Opening profession choice rejected.")
				return
			match_state.drain_events()
			var players: Array[Dictionary] = match_state.players
			players[0]["position"] = Vector2i(7, 7)
			players[1]["position"] = Vector2i(8, 7)
			players[2]["position"] = Vector2i(9, 7)
			players[3]["position"] = Vector2i(6, 6)
			var shot := scenario in ["sniper", "rapid_fire", "shot_block", "shot_response"]
			var spell := scenario in ["firebolt", "chaos", "fire_block", "fire_response"]
			var status_attack := scenario in ["poison_strike", "poison_block", "blood_surge", "poison_burst", "poison_response"]
			if shot:
				players[1]["position"] = Vector2i(9, 6) if scenario == "sniper" else Vector2i(9, 9)
				players[2]["position"] = Vector2i(10, 6)
			elif spell:
				players[1]["position"] = Vector2i(9, 7) if scenario == "chaos" else Vector2i(9, 8)
				players[2]["position"] = Vector2i(10, 5)
			elif status_attack:
				players[1]["position"] = Vector2i(9, 8)
				players[2]["position"] = Vector2i(10, 5)
			for player: Dictionary in players:
				player["armor"] = 0
				player["hand"] = []
			var card_id := "shockwave_new#001" if scenario == "shockwave" else "slash_new#001"
			if shot:
				card_id = "sniper_new#001" if scenario == "sniper" else "rapid_fire_new#001"
			elif spell:
				card_id = "chaos_wave_new#001" if scenario == "chaos" else "blazing_blast_new#001"
			elif status_attack:
				card_id = "blood_surge_new#001" if scenario == "blood_surge" else "poisoned_strike_new#001"
			elif scenario == "heavy":
				card_id = "berserker_blow_new#001"
			players[0]["hand"] = [card_id]
			players[0]["stamina"] = 3
			players[0]["mana"] = 3
			var blocked := scenario in ["armor", "shot_block", "fire_block", "poison_block"]
			var countered := scenario in ["response", "shot_response", "fire_response", "poison_response"]
			if blocked:
				players[1]["armor"] = 1
			elif countered:
				players[1]["hand"] = ["heavenly_sense_new#001"]
			elif scenario == "chaos":
				players[1]["armor"] = 2
			elif scenario == "poison_burst":
				players[1]["statuses"]["poison"] = 3
			settings["reduced_motion"] = reduce_motion
			main.set("state", match_state)
			main.set("selected_character_id", "k")
			main.call("_build_match_screen")
			main.call("_refresh_match_ui")
			var board := main.get("board_view") as BoardView3D
			var contacts: Array[int] = []
			var wave_contacts: Array[int] = []
			var releases: Array[String] = []
			board.weapon_impact.connect(func(event: Dictionary) -> void: contacts.append(int(event["payload"]["target_id"])))
			board.shockwave_impact.connect(func(event: Dictionary) -> void: wave_contacts.append(int(event["payload"]["target_id"])))
			board.projectile_released.connect(func(visual: String) -> void: releases.append(visual))
			if frame_index == 0:
				audio.set_recording_active(true)
				capture_start_us = Time.get_ticks_usec()
			await _capture_seconds(0.40)
			var target_id := -1 if scenario == "shockwave" else 1
			var previous_health := int(players[1]["health"])
			if not match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.PLAY_CARD, 0, {"card_id": card_id, "target_id": target_id})):
				_fail_combat_recording("%s play rejected: %s" % [scenario, match_state.last_error])
				return
			main.call("_collect_events")
			main.call("_refresh_match_ui")
			if countered:
				await _capture_seconds(0.44)
				if not match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.RESPOND, 1, {"card_id": "heavenly_sense_new#001"})):
					_fail_combat_recording("Response rejected: %s" % match_state.last_error)
					return
				main.call("_collect_events")
				main.call("_refresh_match_ui")
			print("COMBAT_CUE: %s reduced=%s frame=%d" % [scenario, reduce_motion, frame_index])
			if scenario in ["poison_strike", "poison_block", "shockwave"]:
				if not is_instance_valid(board.storm_cut_in) or not board.storm_cut_in.visible or board.storm_cut_in.get("static_cue") != reduce_motion:
					_fail_combat_recording("Signature cards need a compact announcement in both motion modes.")
					return
			if scenario != "shockwave" and scenario != "poison_burst" and not countered and not reduce_motion:
				if board.weapon_hits.size() != 1 or not board.feedback.is_empty() or not contacts.is_empty():
					_fail_combat_recording("The weapon cue should precede its hit feedback.")
					return
				await _capture_seconds(0.35 if status_attack else 0.24)
				if contacts != [1]:
					_fail_combat_recording("Expected one contact from %s, got %s." % [scenario, str(contacts)])
					return
			if shot or spell or status_attack:
				var expected_releases: Array[String] = []
				if not reduce_motion and not countered:
					if status_attack:
						expected_releases.append("blood_surge" if scenario == "blood_surge" else "poison_strike")
					elif spell:
						expected_releases.append("chaos" if scenario == "chaos" else "firebolt")
					else:
						expected_releases.append("sniper" if scenario == "sniper" else "rapid_fire")
				if releases != expected_releases:
					_fail_combat_recording("Projectile release count diverged: %s." % str(releases))
					return
			if spell:
				var statuses: Dictionary = players[1]["statuses"]
				var expected_status := "confusion" if scenario == "chaos" else "scorch"
				if int(statuses.get(expected_status, 0)) != (0 if countered else 1):
					_fail_combat_recording("Resolved spell status diverged.")
					return
				if scenario == "chaos" and int(players[1]["armor"]) != 2:
					_fail_combat_recording("Chaos must keep the target's armor intact.")
					return
			var captions := board.feedback.map(board._impact_caption)
			match scenario:
				"hit", "heavy", "sniper", "rapid_fire", "firebolt", "chaos", "poison_strike", "blood_surge":
					var amount: int = {"heavy": 2, "sniper": 3}.get(scenario, 1)
					if captions != ["−%d" % amount] or int(players[1]["health"]) != previous_health - amount:
						_fail_combat_recording("Weapon hit result diverged.")
						return
				"shockwave":
					if board.shockwaves.size() != (0 if reduce_motion else 1) or players[3]["position"] != Vector2i(5, 5):
						_fail_combat_recording("Shockwave motion or knockback diverged.")
						return
					if not reduce_motion:
						if not board.feedback.is_empty() or not wave_contacts.is_empty() or board.shockwave_hits.size() < 3:
							_fail_combat_recording("Shockwave damage and collision feedback must wait for contact.")
							return
						await _capture_seconds(0.42)
						if wave_contacts != [1, 3, 2] or not board.shockwave_hits.is_empty():
							_fail_combat_recording("The wave must reach nearer targets before the outer ring.")
							return
				"armor", "shot_block", "fire_block", "poison_block":
					if captions != ["护甲格挡"] or players[1]["armor"] != 0:
						_fail_combat_recording("Armor block feedback diverged.")
						return
					if scenario == "poison_block" and int(players[1]["statuses"].get("poison", 0)) != 1:
						_fail_combat_recording("The block must preserve the card's separately applied poison.")
						return
				"response", "shot_response", "fire_response", "poison_response":
					if captions != ["响应抵消"] or board.feedback[0]["position"] != players[1]["position"] or not board.weapon_hits.is_empty():
						_fail_combat_recording("Response feedback lost the protected target.")
						return
				"poison_burst":
					if captions != ["−1", "中毒爆发 −3"] or int(players[1]["health"]) != previous_health - 4 or players[1]["statuses"].has("poison"):
						_fail_combat_recording("Poison burst must follow the direct hit and clear the stacks.")
						return
					if not reduce_motion and contacts != [1]:
						_fail_combat_recording("Poison burst must not duplicate the projectile impact.")
						return
			if reduce_motion and (not board.weapon_hits.is_empty() or not contacts.is_empty()):
				_fail_combat_recording("Reduced motion must show immediate feedback without a swing.")
				return
			await _capture_seconds(1.18)
			while bool(main.get("play_visual_running")):
				await process_frame
			if scenario in ["poison_strike", "blood_surge"]:
				var status := "poison" if scenario == "poison_strike" else "bleed"
				if int(players[1]["statuses"].get(status, 0)) != 1 or not match_state.submit_command(MATCH_COMMAND.make(MATCH_COMMAND.END_TURN, 0)):
					_fail_combat_recording("Could not advance to the status tick.")
					return
				main.call("_collect_events")
				main.call("_refresh_match_ui")
				var expected_tick := "中毒 −1" if status == "poison" else "流血 −1"
				if board.feedback.map(board._impact_caption) != [expected_tick] or int(players[1]["health"]) != previous_health - 2 or not board.weapon_hits.is_empty():
					_fail_combat_recording("Turn-start damage must have its own feedback without replaying the attack.")
					return
				await _capture_seconds(0.92)
	audio.set_recording_active(false)
	var recording := audio.get_recording()
	if recording == null or recording.save_to_wav(output_dir.path_join("combat.wav")) != OK:
		_fail_combat_recording("Game audio capture failed.")
		return
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	print("COMBAT_RECORDING_OK: frames=%d" % frame_index)
	main.queue_free()
	await process_frame
	await process_frame
	quit(0)


func _fail_combat_recording(message: String) -> void:
	push_error(message)
	quit(1)


func _capture_seconds(seconds: float) -> void:
	for _frame: int in maxi(1, int(ceil(seconds * FPS))):
		if capture_start_us > 0:
			var deadline := capture_start_us + int(float(frame_index) * 1_000_000.0 / FPS)
			await process_frame
			while Time.get_ticks_usec() < deadline:
				await process_frame
			RenderingServer.force_draw(false)
		else:
			await create_timer(1.0 / float(FPS)).timeout
			await process_frame
		var image: Image = root.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("Viewport capture failed at frame %d." % frame_index)
			quit(1)
			return
		var save_result := image.save_jpg(output_dir.path_join("%05d.jpg" % frame_index), 0.95) if capture_start_us > 0 else image.save_png(output_dir.path_join("%05d.png" % frame_index))
		if save_result != OK:
			_fail_combat_recording("Could not save frame %d." % frame_index)
			return
		frame_index += 1


func _has_damage(events: Array[Dictionary]) -> bool:
	for event: Dictionary in events:
		if String(event.get("type", "")) == "damage":
			return true
	return false


func _has_card(events: Array[Dictionary]) -> bool:
	for event: Dictionary in events:
		if String(event.get("type", "")) in ["card_played", "skill_used"]:
			return true
	return false


func _required_actor(state: RefCounted) -> int:
	for field: String in ["pending_action", "pending_discard", "pending_skill_discard", "pending_skill_choice"]:
		var pending: Dictionary = state.get(field) as Dictionary
		if not pending.is_empty():
			return int(pending.get("responder_id", pending.get("player_id", -1)))
	return int((state.call("current_player") as Dictionary).get("id", -1))
