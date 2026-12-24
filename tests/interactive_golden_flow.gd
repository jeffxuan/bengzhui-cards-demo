extends SceneTree

const MAIN_SCENE := preload("res://scenes/Main.tscn")
const MATCH_STATE := preload("res://scripts/core/match_state.gd")
const MATCH_COMMAND := preload("res://scripts/core/match_command.gd")
const SEED := 4603
const ROSTER: Array[String] = ["q", "ginger", "maddy", "signal"]

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := MAIN_SCENE.instantiate() as Control
	root.add_child(main)
	# Let Main._ready finish its normal catalog, theme, and character-select setup
	# before replacing it with the deterministic battle state for this live demo.
	for _frame: int in 3:
		await process_frame
	var catalog: RefCounted = main.get("catalog") as RefCounted
	var rules: Dictionary = main.get("rules") as Dictionary
	var ai: RefCounted = main.get("ai_controller") as RefCounted
	var state: RefCounted = MATCH_STATE.new(rules, catalog, ROSTER, SEED)
	state.call("drain_events")
	for _step: int in 220:
		if bool(state.get("finished")):
			break
		var actor := _required_actor(state)
		var command: Dictionary = ai.call("choose_command", state, actor) as Dictionary
		if command.is_empty() or not bool(state.call("submit_command", command)):
			push_error("Interactive golden flow setup failed at actor %d: %s" % [actor, state.get("last_error")])
			quit(1)
			return
		state.call("drain_events")
		var pending: Dictionary = state.get("pending_action") as Dictionary
		if not pending.is_empty() and int(pending.get("responder_id", -1)) == 0:
			break
	var pending_action: Dictionary = state.get("pending_action") as Dictionary
	if pending_action.is_empty() or int(pending_action.get("responder_id", -1)) != 0:
		push_error("Interactive golden flow did not reach the human response window.")
		quit(1)
		return
	main.set("state", state)
	main.set("selected_character_id", "q")
	(main.get("settings") as Dictionary)["reduced_motion"] = false
	main.call("_build_match_screen")
	main.call("_refresh_match_ui")
	await process_frame
	main.call("_refresh_match_ui")
	print("INTERACTIVE_GOLDEN_FLOW_READY: response_window=true")

func _required_actor(match_state: RefCounted) -> int:
	for field: String in ["pending_action", "pending_discard", "pending_skill_discard", "pending_skill_choice"]:
		var pending: Dictionary = match_state.get(field) as Dictionary
		if not pending.is_empty():
			return int(pending.get("responder_id", pending.get("player_id", -1)))
	return int((match_state.call("current_player") as Dictionary).get("id", -1))
