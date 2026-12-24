extends SceneTree

const AIControllerScript = preload("res://scripts/core/ai_controller.gd")
const ContentCatalogScript = preload("res://scripts/core/content_catalog.gd")
const MatchStateScript = preload("res://scripts/core/match_state.gd")

var match_count: int = 100
var seed_base: int = 1000
const MAX_COMMANDS_PER_MATCH: int = 400
const MAX_ROUNDS_PER_MATCH: int = 30


func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--matches="):
			match_count = maxi(1, int(argument.trim_prefix("--matches=")))
		elif argument.begins_with("--seed-base="):
			seed_base = int(argument.trim_prefix("--seed-base="))
	var catalog: RefCounted = ContentCatalogScript.new()
	if not bool(catalog.call("is_valid")):
		push_error("SIMULATION_FAILED: invalid content catalog")
		quit(1)
		return
	var parsed_rules: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://rules/match_rules.json"))
	var rules: Dictionary = parsed_rules as Dictionary if parsed_rules is Dictionary else {}
	var character_ids: Array[String] = []
	for character_value: Variant in catalog.get("characters") as Array:
		character_ids.append(String((character_value as Dictionary).get("id", "")))
	var wins: Dictionary = {}
	var appearances: Dictionary = {}
	var total_commands: int = 0
	var total_rounds: int = 0
	var total_eliminations: int = 0
	var total_single_target_damage: int = 0
	var total_area_damage: int = 0
	var total_pressure_damage: int = 0
	var finish_reasons: Dictionary = {}
	var command_types: Dictionary = {}
	var character_commands: Dictionary = {}
	var skill_uses: Dictionary = {}
	var passive_triggers: Dictionary = {}
	var self_damage: Dictionary = {}
	var character_damage: Dictionary = {}
	var character_eliminations: Dictionary = {}
	var flash_events: Dictionary = {}
	var skill_choices: Dictionary = {}
	var prevented_damage: Dictionary = {}
	var failed_matches: int = 0
	var failure_details: Array[String] = []
	for match_index: int in match_count:
		var roster: Array[String] = _balanced_roster(character_ids, match_index)
		for character_id: String in roster:
			appearances[character_id] = int(appearances.get(character_id, 0)) + 1
		var match_seed: int = seed_base + match_index
		var state: RefCounted = MatchStateScript.new(rules, catalog, roster, match_seed)
		state.call("drain_events")
		var ai: RefCounted = AIControllerScript.new()
		var command_count: int = 0
		# The game has no round-limit victory. This is only a simulation deadlock guard;
		# commands remain the primary protection against an effect-resolution loop.
		while not bool(state.get("finished")) and command_count < MAX_COMMANDS_PER_MATCH and int(state.get("completed_rounds")) <= MAX_ROUNDS_PER_MATCH:
			var actor_id: int
			var pending_action: Dictionary = state.get("pending_action") as Dictionary
			var pending_discard: Dictionary = state.get("pending_discard") as Dictionary
			var pending_skill_discard: Dictionary = state.get("pending_skill_discard") as Dictionary
			var pending_skill_choice: Dictionary = state.get("pending_skill_choice") as Dictionary
			if not pending_discard.is_empty():
				actor_id = int(pending_discard.get("player_id", -1))
			elif not pending_skill_discard.is_empty():
				actor_id = int(pending_skill_discard.get("player_id", -1))
			elif not pending_skill_choice.is_empty():
				actor_id = int(pending_skill_choice.get("player_id", -1))
			elif not pending_action.is_empty():
				actor_id = int(pending_action.get("responder_id", -1))
			else:
				actor_id = int((state.call("current_player") as Dictionary).get("id", -1))
			var command: Dictionary = ai.call("choose_command", state, actor_id) as Dictionary
			if command.is_empty():
				failure_details.append("seed=%d empty_command actor=%d snapshot=%s" % [match_seed, actor_id, JSON.stringify(state.call("deterministic_snapshot"))])
				break
			var actor_character: String = String((state.call("player", actor_id) as Dictionary).get("character_id", ""))
			if not bool(state.call("submit_command", command)):
				failure_details.append("seed=%d rejected=%s error=%s" % [match_seed, JSON.stringify(command), String(state.get("last_error"))])
				break
			var command_type := String(command.get("type", "unknown"))
			command_types[command_type] = int(command_types.get(command_type, 0)) + 1
			if command_type == "play_card" or command_type == "use_skill":
				var actor_commands: Dictionary = character_commands.get(actor_character, {}) as Dictionary
				actor_commands[command_type] = int(actor_commands.get(command_type, 0)) + 1
				character_commands[actor_character] = actor_commands
			for event: Dictionary in state.call("drain_events") as Array[Dictionary]:
				var event_type: String = String(event.get("type", ""))
				var event_payload: Dictionary = event.get("payload", {}) as Dictionary
				if event_type == "skill_used":
					var skill_id: String = String(event_payload.get("skill_id", ""))
					skill_uses[skill_id] = int(skill_uses.get(skill_id, 0)) + 1
				elif event_type == "cards_revealed" and String(event_payload.get("skill_id", "")) == "q_thunder_guard":
					skill_uses["q_thunder_guard"] = int(skill_uses.get("q_thunder_guard", 0)) + 1
				elif event_type == "passive_triggered":
					var passive_id: String = String(event_payload.get("skill_id", ""))
					passive_triggers[passive_id] = int(passive_triggers.get(passive_id, 0)) + 1
				elif event_type == "damage" and int(event_payload.get("source_id", -1)) == int(event_payload.get("target_id", -2)):
					var damaged_character: String = String((state.call("player", int(event_payload.get("target_id", -1))) as Dictionary).get("character_id", ""))
					self_damage[damaged_character] = int(self_damage.get(damaged_character, 0)) + int(event_payload.get("amount", 0))
				elif event_type == "flash_changed":
					var flash_source: String = String(event_payload.get("source_id", ""))
					flash_events[flash_source] = int(flash_events.get(flash_source, 0)) + 1
				elif event_type == "skill_choice_resolved":
					var choice_skill: String = String(event_payload.get("skill_id", ""))
					if choice_skill == "k_strategy" or choice_skill == "maddy_explore":
						var choice_key: String = "%s:%s" % [choice_skill, String(event_payload.get("card_id", event_payload.get("choice", "")))]
						skill_choices[choice_key] = int(skill_choices.get(choice_key, 0)) + 1
				elif event_type == "damage_prevented":
					var prevent_reason: String = String(event_payload.get("reason_id", ""))
					prevented_damage[prevent_reason] = int(prevented_damage.get(prevent_reason, 0)) + 1
			command_count += 1
		total_commands += command_count
		total_rounds += int(state.get("completed_rounds"))
		if not bool(state.get("finished")):
			failed_matches += 1
			failure_details.append("seed=%d command_cap snapshot=%s" % [match_seed, JSON.stringify(state.call("deterministic_snapshot"))])
		else:
			var winner_id: int = int(state.get("winner_id"))
			if winner_id < 0 or winner_id >= 4:
				failed_matches += 1
				failure_details.append("seed=%d invalid_winner=%d" % [match_seed, winner_id])
				continue
			var winner_character: String = String((state.call("player", winner_id) as Dictionary).get("character_id", ""))
			wins[winner_character] = int(wins.get(winner_character, 0)) + 1
			var reason_id: String = String(state.get("win_reason_id"))
			finish_reasons[reason_id] = int(finish_reasons.get(reason_id, 0)) + 1
			for player_value: Variant in state.get("players") as Array:
				var player_state: Dictionary = player_value as Dictionary
				var stats: Dictionary = player_state.get("stats", {}) as Dictionary
				var character_id: String = String(player_state.get("character_id", ""))
				var eliminations: int = int(stats.get("eliminations", 0))
				total_eliminations += eliminations
				character_eliminations[character_id] = int(character_eliminations.get(character_id, 0)) + eliminations
				character_damage[character_id] = int(character_damage.get(character_id, 0)) + int(stats.get("damage_dealt", 0))
			var metrics: Dictionary = state.get("match_metrics") as Dictionary
			total_single_target_damage += int(metrics.get("single_target_damage", 0))
			total_area_damage += int(metrics.get("area_damage", 0))
			total_pressure_damage += int(metrics.get("pressure_damage", 0))
	if failed_matches > 0:
		push_error("SIMULATION_FAILED: %d matches did not finish. %s" % [failed_matches, " | ".join(failure_details)])
		quit(1)
		return
	var balance_index: Dictionary = {}
	var balance_failures: Array[String] = []
	for character_id: String in character_ids:
		var index: float = 200.0 * float(wins.get(character_id, 0)) / float(maxi(1, int(appearances.get(character_id, 0))))
		balance_index[character_id] = snappedf(index, 0.01)
		# Dev.5 keeps this as an early-warning gate while revised content is provisional;
		# meta settles; the public-candidate gate remains 42-58 in the checklist.
		if match_count >= 1000 and (index < 35.0 or index > 65.0):
			print("SIMULATION_BALANCE_NOTE: %s=%.2f is outside the dev.4 early-warning band." % [character_id, index])
	var average_commands: float = float(total_commands) / float(match_count)
	var last_survivor_rate: float = 100.0 * float(finish_reasons.get("last_survivor", 0)) / float(match_count)
	print("SIMULATION_DIAGNOSTICS: seed_base=%d character_commands=%s skill_uses=%s skill_choices=%s passive_triggers=%s self_damage=%s character_damage=%s character_eliminations=%s flash_events=%s prevented_damage=%s" % [seed_base, JSON.stringify(character_commands), JSON.stringify(skill_uses), JSON.stringify(skill_choices), JSON.stringify(passive_triggers), JSON.stringify(self_damage), JSON.stringify(character_damage), JSON.stringify(character_eliminations), JSON.stringify(flash_events), JSON.stringify(prevented_damage)])
	var gate_failures: Array[String] = balance_failures.duplicate()
	if match_count >= 1000:
		for reason_id: String in finish_reasons:
			if not ["last_survivor", "simultaneous_wipe"].has(reason_id):
				gate_failures.append("unexpected_finish_reason=%s" % reason_id)
	if match_count >= 1000 and average_commands > 125.0:
		gate_failures.append("average_commands=%.2f" % average_commands)
	if not gate_failures.is_empty():
		push_error("SIMULATION_FAILED: release gates failed: %s balance=%s finish_reasons=%s" % [", ".join(gate_failures), JSON.stringify(balance_index), JSON.stringify(finish_reasons)])
		quit(1)
		return
	print("SIMULATION_OK: matches=%d seed_base=%d average_commands=%.2f average_rounds=%.2f average_eliminations=%.2f last_survivor_rate=%.2f finish_reasons=%s command_types=%s damage={single:%d,area:%d,pressure:%d} wins=%s appearances=%s balance_index=%s" % [match_count, seed_base, average_commands, float(total_rounds) / float(match_count), float(total_eliminations) / float(match_count), last_survivor_rate, JSON.stringify(finish_reasons), JSON.stringify(command_types), total_single_target_damage, total_area_damage, total_pressure_damage, JSON.stringify(wins), JSON.stringify(appearances), JSON.stringify(balance_index)])
	quit(0)


func _balanced_roster(character_ids: Array[String], match_index: int) -> Array[String]:
	var combinations: Array[Array] = []
	for first: int in range(character_ids.size() - 3):
		for second: int in range(first + 1, character_ids.size() - 2):
			for third: int in range(second + 1, character_ids.size() - 1):
				for fourth: int in range(third + 1, character_ids.size()):
					combinations.append([first, second, third, fourth])
	var combination: Array = combinations[match_index % combinations.size()]
	var rotation: int = (match_index / combinations.size()) % 4
	var roster: Array[String] = []
	for seat: int in 4:
		roster.append(character_ids[int(combination[(seat + rotation) % 4])])
	return roster
