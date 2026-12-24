extends SceneTree

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const MATCH_STATE := preload("res://scripts/core/match_state.gd")
const MATCH_COMMAND := preload("res://scripts/core/match_command.gd")
const FPS := 24
const SEED := 4603
const ROSTER: Array[String] = ["q", "ginger", "maddy", "signal"]

var frame_index := 0
var output_dir := ""
var audio_record: AudioEffectRecord
var audio_bus := -1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	output_dir = OS.get_environment("BENGZHUI_RECORD_DIR")
	if output_dir.is_empty():
		push_error("Set BENGZHUI_RECORD_DIR to an existing directory.")
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	var main := MAIN_SCENE.instantiate() as Control
	root.add_child(main)
	await process_frame
	var catalog: RefCounted = main.get("catalog") as RefCounted
	var rules: Dictionary = main.get("rules") as Dictionary
	var ai: RefCounted = main.get("ai_controller") as RefCounted
	var state: RefCounted = MATCH_STATE.new(rules, catalog, ROSTER, SEED)
	state.call("drain_events")
	var response_found := false
	for _step: int in 220:
		if bool(state.get("finished")):
			break
		var actor := _required_actor(state)
		var command: Dictionary = ai.call("choose_command", state, actor) as Dictionary
		if command.is_empty() or not bool(state.call("submit_command", command)):
			push_error("Golden flow preparation failed at actor %d: %s" % [actor, state.get("last_error")])
			quit(1)
			return
		state.call("drain_events")
		var pending: Dictionary = state.get("pending_action") as Dictionary
		if not pending.is_empty() and int(pending.get("responder_id", -1)) == 0:
			response_found = true
			break
	if not response_found:
		push_error("Could not reach a real human response window in the fixed-seed flow.")
		quit(1)
		return
	main.set("state", state)
	main.set("selected_character_id", "q")
	(main.get("settings") as Dictionary)["reduced_motion"] = false
	main.call("_build_match_screen")
	main.call("_refresh_match_ui")
	_start_audio_capture()
	await _capture_seconds(1.35)

	# Resolve the real response window by choosing the explicit no-response command.
	var response_command: Dictionary = {}
	for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
		var payload: Dictionary = command.get("payload", {}) as Dictionary
		if String(command.get("type", "")) == MATCH_COMMAND.RESPOND and String(payload.get("card_id", "")).is_empty():
			response_command = command
			break
	if response_command.is_empty():
		for command: Dictionary in state.call("legal_commands", 0) as Array[Dictionary]:
			if String(command.get("type", "")) == MATCH_COMMAND.RESPOND:
				response_command = command
				break
	if response_command.is_empty() or not bool(state.call("submit_command", response_command)):
		push_error("Could not resolve the real response window.")
		quit(1)
		return
	main.call("_collect_events")
	main.call("_refresh_match_ui")
	await _capture_seconds(1.65)

	# Let the real state machine advance until a human turn becomes active.
	for _step: int in 20:
		if bool(state.get("finished")):
			break
		var pending: Dictionary = state.get("pending_action") as Dictionary
		if pending.is_empty() and int((state.call("current_player") as Dictionary).get("id", -1)) == 0:
			# Hold the real handoff banner before the next decision modal appears.
			main.call("_refresh_turn_phase")
			await _capture_seconds(0.92)
			main.call("_refresh_match_ui")
			await _capture_seconds(1.10)
			break
		var actor := _required_actor(state)
		var command: Dictionary = ai.call("choose_command", state, actor) as Dictionary
		if command.is_empty() or not bool(state.call("submit_command", command)):
			break
		main.call("_collect_events")
		var next_pending: Dictionary = state.get("pending_action") as Dictionary
		var next_owner := int((state.call("current_player") as Dictionary).get("id", -1))
		if next_pending.is_empty() and next_owner == 0:
			main.call("_refresh_turn_phase")
			await _capture_seconds(0.92)
			main.call("_refresh_match_ui")
			await _capture_seconds(1.10)
			break
		main.call("_refresh_match_ui")
		await _capture_seconds(0.32)
	await _capture_seconds(0.65)
	_stop_audio_capture()
	print("GOLDEN_FLOW_RECORDING_OK: frames=%d response_window=true" % frame_index)
	quit(0)

func _start_audio_capture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	audio_bus = AudioServer.get_bus_index("Master")
	if audio_bus < 0:
		return
	audio_record = AudioEffectRecord.new()
	AudioServer.add_bus_effect(audio_bus, audio_record)
	audio_record.set_recording_active(true)

func _stop_audio_capture() -> void:
	if audio_record == null or audio_bus < 0:
		return
	audio_record.set_recording_active(false)
	var recording := audio_record.get_recording()
	if recording != null:
		recording.save_to_wav(output_dir.path_join("golden_flow.wav"))
	AudioServer.remove_bus_effect(audio_bus, AudioServer.get_bus_effect_count(audio_bus) - 1)

func _capture_seconds(seconds: float) -> void:
	for _frame: int in maxi(1, int(ceil(seconds * FPS))):
		await create_timer(1.0 / float(FPS)).timeout
		await process_frame
		var image: Image = root.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("Golden flow capture failed at frame %d." % frame_index)
			quit(1)
			return
		if image.save_png(output_dir.path_join("%05d.png" % frame_index)) != OK:
			push_error("Could not save golden flow frame %d." % frame_index)
			quit(1)
			return
		frame_index += 1

func _required_actor(match_state: RefCounted) -> int:
	for field: String in ["pending_action", "pending_discard", "pending_skill_discard", "pending_skill_choice"]:
		var pending: Dictionary = match_state.get(field) as Dictionary
		if not pending.is_empty():
			return int(pending.get("responder_id", pending.get("player_id", -1)))
	return int((match_state.call("current_player") as Dictionary).get("id", -1))
