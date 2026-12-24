class_name AIController
extends RefCounted

const MatchCommandScript = preload("res://scripts/core/match_command.gd")


func choose_command(state: RefCounted, actor_id: int) -> Dictionary:
	var commands: Array[Dictionary] = state.call("legal_commands", actor_id) as Array[Dictionary]
	if commands.is_empty():
		return {}
	var actor: Dictionary = state.call("player", actor_id) as Dictionary
	# This is a simulation-only decision budget, not a player action limit.
	# A free move does not consume a card/skill/buy decision here.
	var turn_commands := int(actor.get("turn_commands", 0))
	# This constrains simulation policy only; human players retain unlimited card and skill use.
	var non_move_limit := 3 if String(actor.get("character_id", "")) in ["k", "maddy"] else 2
	var non_move_budget_reached := turn_commands >= non_move_limit
	if non_move_budget_reached:
		for command: Dictionary in commands:
			if String(command.get("type", "")) == MatchCommandScript.END_TURN:
				return command
	if String(commands[0].get("type", "")) == MatchCommandScript.SWITCH_PROFESSION:
		return _choose_profession_command(state, commands)
	if String(commands[0].get("type", "")) == MatchCommandScript.DISCARD_CARDS:
		return _choose_discard_command(state, actor_id, commands[0].get("payload", {}) as Dictionary)
	if String(commands[0].get("type", "")) == MatchCommandScript.SKILL_DISCARD:
		return _choose_skill_discard_command(state, actor_id, commands[0].get("payload", {}) as Dictionary)
	if String(commands[0].get("type", "")) == MatchCommandScript.SKILL_CHOICE:
		var pending_choice: Dictionary = state.get("pending_skill_choice") as Dictionary
		if String(pending_choice.get("kind", "")) == "q_thunder_guard_offer":
			for command: Dictionary in commands:
				if String((command.get("payload", {}) as Dictionary).get("value", "")) == "use":
					return command.duplicate(true)
		return _choose_skill_choice_command(state, actor_id, commands, pending_choice)
	var persona: String = String((state.call("player", actor_id) as Dictionary).get("ai_persona", "control"))
	var best_command: Dictionary = commands[0]
	var best_score: float = -1000000.0
	for command: Dictionary in commands:
		var score: float = _score_command(state, actor_id, command, persona)
		if score > best_score:
			best_score = score
			best_command = command
	return best_command.duplicate(true)


func _score_command(state: RefCounted, actor_id: int, command: Dictionary, persona: String) -> float:
	var command_type: String = String(command.get("type", ""))
	var payload: Dictionary = command.get("payload", {}) as Dictionary
	match command_type:
		MatchCommandScript.RESPOND:
			return 100.0 if not String(payload.get("card_id", "")).is_empty() else 10.0
		MatchCommandScript.EVENT_CHOICE:
			return _score_event_choice(state, payload)
		MatchCommandScript.MOVE:
			return _score_move(state, actor_id, payload, persona)
		MatchCommandScript.PLAY_CARD:
			return _score_definition(state, actor_id, payload, true, persona)
		MatchCommandScript.USE_SKILL:
			return _score_definition(state, actor_id, payload, false, persona)
		MatchCommandScript.BUY:
			return 24.0 if persona == "resource" else 14.0
		MatchCommandScript.END_TURN:
			return -100.0
	return -1000.0


func _choose_profession_command(state: RefCounted, commands: Array[Dictionary]) -> Dictionary:
	var actor_id: int = int(commands[0].get("actor_id", -1))
	var character_id: String = String((state.call("player", actor_id) as Dictionary).get("character_id", ""))
	if character_id == "maddy":
		for command: Dictionary in commands:
			if String((command.get("payload", {}) as Dictionary).get("profession", "")) == "shooter":
				return command.duplicate(true)
	var alive_count := 0
	for player_value: Variant in state.get("players") as Array:
		if bool((player_value as Dictionary).get("alive", false)):
			alive_count += 1
	# This is a deck-selection heuristic, not a rule change. Staged profession
	# decks differ greatly in how many effects have been implemented so far.
	var duel_priority := {
		"shooter": 40.0,
		"arcanist": 32.0,
		"berserker": 28.0,
		"assassin": 22.0,
		"guardian": 12.0,
		"ambitionist": 6.0,
		"adventurer": -18.0,
		"": 0.0
	}
	var best_command: Dictionary = commands[0]
	var best_score := -100000.0
	for command: Dictionary in commands:
		var profession := String((command.get("payload", {}) as Dictionary).get("profession", ""))
		var score := float(duel_priority.get(profession, 0.0)) if alive_count == 2 else 0.0
		if score > best_score:
			best_score = score
			best_command = command
	return best_command.duplicate(true)


func _choose_skill_choice_command(state: RefCounted, actor_id: int, commands: Array[Dictionary], pending_choice: Dictionary) -> Dictionary:
	var kind := String(pending_choice.get("kind", ""))
	if kind == "event_recovery_pair":
		return _choose_recovery_pair(state, actor_id, commands)
	if kind == "pilot_destination":
		var actor: Dictionary = state.call("player", actor_id)
		var paths: Dictionary = pending_choice["paths"]
		var best_command: Dictionary = commands.back()
		var best_score := 0.0
		for command: Dictionary in commands:
			var value: String = command["payload"]["value"]
			if value == "skip":
				continue
			var score := _score_move(state, actor_id, {"path": paths[value]}, String(actor.get("ai_persona", "control")))
			if score > best_score:
				best_score = score
				best_command = command
		return best_command.duplicate(true)
	if kind == "surge_market_count":
		var actor: Dictionary = state.call("player", actor_id)
		var hand_limit := maxi(1, int(actor["health"]) - 2)
		var hand_count := (actor["hand"] as Array).size()
		var surplus := clampi(hand_count - maxi(2, hand_limit), 0, 2)
		return commands[surplus].duplicate(true)
	if kind == "berserker_wizard_count":
		var actor: Dictionary = state.call("player", actor_id)
		var missing_stamina := int(actor["max_stamina"]) - int(actor["stamina"])
		if int(actor["max_stamina"]) == 0:
			return commands[0].duplicate(true)
		var option_index := clampi(missing_stamina - 1, 1, commands.size() - 1)
		return commands[option_index].duplicate(true)
	if kind == "q_thunder_guard_category":
		var category_counts: Dictionary = {}
		for entry_value: Variant in pending_choice.get("revealed", []) as Array:
			var entry: Dictionary = entry_value as Dictionary
			var definition: Dictionary = (state.get("catalog") as RefCounted).call("resolve_card", String(entry.get("card_id", ""))) as Dictionary
			var category: String = String(definition.get("category", ""))
			category_counts[category] = int(category_counts.get(category, 0)) + 1
		var best_command: Dictionary = commands[0]
		var best_score := -1.0
		for command: Dictionary in commands:
			var category: String = String((command.get("payload", {}) as Dictionary).get("value", ""))
			var score := float(category_counts.get(category, 0)) + (0.2 if category == "attack" else 0.0)
			if score > best_score:
				best_score = score
				best_command = command
		return best_command.duplicate(true)
	if kind in ["k_strategy_card", "signal_frequency_copy"] or (kind == "endgame_card" and bool(pending_choice.get("virtual", false))):
		var actor: Dictionary = state.call("player", actor_id) as Dictionary
		var persona := String(actor.get("ai_persona", "control"))
		var best_command: Dictionary = commands[0]
		var best_score := -100000.0
		for command: Dictionary in commands:
			var card_id := String((command.get("payload", {}) as Dictionary).get("value", ""))
			var score := _score_definition(state, actor_id, {"card_id": card_id, "target_id": _lowest_health_enemy(state, actor_id)}, true, persona)
			if int(pending_choice.get("resolution_count", 1)) > 1:
				var definition: Dictionary = (state.get("catalog") as RefCounted).call("resolve_card", card_id) as Dictionary
				for effect_value: Variant in definition.get("effects", []) as Array:
					if effect_value is Dictionary and String((effect_value as Dictionary).get("op", "")) == "draw":
						score -= float((effect_value as Dictionary).get("amount", 0)) * 14.0
			if score > best_score:
				best_score = score
				best_command = command
		return best_command.duplicate(true)
	if kind == "signal_frequency_play":
		var best_command: Dictionary = commands[0]
		var best_health := 100000
		for command: Dictionary in commands:
			var value := String((command["payload"] as Dictionary)["value"])
			if not value.begins_with("seat:"):
				continue
			var target_id := int(value.trim_prefix("seat:"))
			if target_id < 0 or target_id == actor_id:
				continue
			var target: Dictionary = state.call("player", target_id)
			if int(target["health"]) < best_health:
				best_health = int(target["health"])
				best_command = command
		return best_command.duplicate(true)
	if kind == "signal_frequency_gift" or kind == "signal_frequency_gift_target":
		# Give Signal a card when the free attack can finish a nearby rival.
		var targets: Array = pending_choice.get("options", []) if kind.ends_with("target") else state.call("_signal_gift_targets", actor_id)
		for target_id: int in targets:
			var target: Dictionary = state.call("player", target_id)
			if int(target["health"]) + int(target["armor"]) > 2:
				continue
			if kind == "signal_frequency_gift" and commands.size() > 1:
				return commands[1].duplicate(true)
			for command: Dictionary in commands:
				if int((command["payload"] as Dictionary)["value"]) == target_id:
					return command.duplicate(true)
		return commands[0].duplicate(true)
	if kind == "k_strategy_target" or kind == "zc_frenzy_target":
		var best_target: Dictionary = commands[0]
		var lowest_health := 100000
		for command: Dictionary in commands:
			var target_id := int((command.get("payload", {}) as Dictionary).get("value", -1))
			var target: Dictionary = state.call("player", target_id) as Dictionary
			if int(target.get("health", 100000)) < lowest_health:
				lowest_health = int(target.get("health", 100000))
				best_target = command
		return best_target.duplicate(true)
	if kind == "zc_frenzy_category":
		var actor: Dictionary = state.call("player", actor_id) as Dictionary
		var category_counts: Dictionary = {}
		for zone_name: String in ["hand", "purchased_hand"]:
			for card_value: Variant in actor.get(zone_name, []) as Array:
				var definition: Dictionary = (state.get("catalog") as RefCounted).call("resolve_card", String(card_value)) as Dictionary
				var category := String(definition.get("category", ""))
				category_counts[category] = int(category_counts.get(category, 0)) + 1
		var best_category: Dictionary = commands[0]
		var smallest_count := 100000
		for command: Dictionary in commands:
			var category := String((command.get("payload", {}) as Dictionary).get("value", ""))
			var count := int(category_counts.get(category, 100000))
			if count < smallest_count:
				smallest_count = count
				best_category = command
		return best_category.duplicate(true)
	if kind == "maddy_explore_choice":
		var actor: Dictionary = state.call("player", actor_id) as Dictionary
		var missing_health := maxi(0, int(actor.get("max_health", 0)) - int(actor.get("health", 0)))
		var preferred_value := "heal" if missing_health >= 2 else "draw"
		for command: Dictionary in commands:
			if String((command.get("payload", {}) as Dictionary).get("value", "")) == preferred_value:
				return command.duplicate(true)
	return commands[0].duplicate(true)


func _choose_recovery_pair(state: RefCounted, actor_id: int, commands: Array[Dictionary]) -> Dictionary:
	var actor: Dictionary = state.call("player", actor_id)
	var catalog: RefCounted = state.get("catalog")
	var statuses: Dictionary = actor["statuses"]
	var missing_health := int(actor["max_health"]) - int(actor["health"])
	var missing_stamina := int(actor["max_stamina"]) - int(actor["stamina"])
	var missing_mana := int(actor["max_mana"]) - int(actor["mana"])
	var best_command := commands[0]
	var best_score := -1
	for command: Dictionary in commands:
		var pair := String(command["payload"]["value"]).split("|")
		var healing := 0
		var stamina := 0
		var mana := 0
		var score := 0
		for card_id: String in pair:
			var definition: Dictionary = catalog.call("resolve_card", card_id)
			for effect: Dictionary in definition["effects"]:
				var amount := int(effect.get("amount", 0))
				match effect["op"]:
					"heal":
						healing += amount
					"resource":
						if effect["resource"] == "stamina":
							stamina += amount
						elif effect["resource"] == "mana":
							mana += amount
					"remove_status":
						if statuses.has(effect["status"]):
							score += 6
		score += 4 * mini(missing_health, healing) + 2 * mini(missing_stamina, stamina) + 2 * mini(missing_mana, mana)
		if score > best_score:
			best_score = score
			best_command = command
	return best_command.duplicate(true)


func _lowest_health_enemy(state: RefCounted, actor_id: int) -> int:
	var result := -1
	var lowest_health := 100000
	for target_id: int in (state.get("players") as Array).size():
		if target_id == actor_id:
			continue
		var target: Dictionary = state.call("player", target_id) as Dictionary
		if bool(target.get("alive", false)) and int(target.get("health", 100000)) < lowest_health:
			lowest_health = int(target.get("health", 100000))
			result = target_id
	return result


func _choose_discard_command(state: RefCounted, actor_id: int, payload: Dictionary) -> Dictionary:
	var required_count: int = int(payload.get("required_count", 0))
	var hand: Array = (state.call("player", actor_id) as Dictionary).get("hand", []) as Array
	var scored: Array[Dictionary] = []
	var request: Dictionary = state.get("pending_discard")
	var catalog: RefCounted = state.get("catalog") as RefCounted
	for index: int in hand.size():
		var card_id: String = String(hand[index])
		if request.has("eligible_card_ids") and not (request["eligible_card_ids"] as Array).has(card_id):
			continue
		var definition: Dictionary = catalog.call("resolve_card", card_id) as Dictionary
		var score: float = float(definition.get("price", 0))
		if String(definition.get("category", "")) == "equipment":
			score += 4.0
		elif String(definition.get("category", "")) == "attack":
			score += 2.0
		scored.append({"id": card_id, "score": score, "index": index})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a.get("score", 0.0)) == float(b.get("score", 0.0)):
			return int(a.get("index", 0)) < int(b.get("index", 0))
		return float(a.get("score", 0.0)) < float(b.get("score", 0.0))
	)
	var selected: Array[String] = []
	for entry: Dictionary in scored.slice(0, mini(required_count, scored.size())):
		selected.append(String(entry.get("id", "")))
	return MatchCommandScript.make(MatchCommandScript.DISCARD_CARDS, actor_id, {
		"watch": state.players[actor_id]["character_id"] == "lenny" and request.get("reason_id") != "end_turn",
		"request_id": String(payload.get("request_id", "")),
		"card_ids": selected
	})


func _choose_skill_discard_command(state: RefCounted, actor_id: int, payload: Dictionary) -> Dictionary:
	var hand: Array = (state.call("player", actor_id) as Dictionary).get("hand", []) as Array
	if String(payload.get("selection_mode", "rank_sum")) == "count":
		var required_count := int(payload.get("required_count", 0))
		var selected_by_count: Array[String] = []
		for card_value: Variant in hand.slice(0, mini(required_count, hand.size())):
			selected_by_count.append(String(card_value))
		return MatchCommandScript.make(MatchCommandScript.SKILL_DISCARD, actor_id, {"request_id": String(payload.get("request_id", "")), "card_ids": selected_by_count})
	var catalog: RefCounted = state.get("catalog") as RefCounted
	var required_sum := int(payload.get("required_rank_sum", 0))
	var minimum_count := int(payload.get("minimum_count", 1))
	var selected: Array[String] = []
	var found := _find_rank_sum(hand, catalog, required_sum, minimum_count, 0, 0, [], selected, [0])
	if not found:
		selected.clear()
	return MatchCommandScript.make(MatchCommandScript.SKILL_DISCARD, actor_id, {"request_id": String(payload.get("request_id", "")), "card_ids": selected})


func _find_rank_sum(hand: Array, catalog: RefCounted, required_sum: int, minimum_count: int, index: int, current_sum: int, current: Array[String], result: Array[String], nodes: Array[int]) -> bool:
	nodes[0] += 1
	if nodes[0] > 2048:
		return false
	if current_sum == required_sum and current.size() >= minimum_count:
		result.append_array(current)
		return true
	if current_sum >= required_sum or index >= hand.size():
		return false
	for next_index: int in range(index, hand.size()):
		var card_id := String(hand[next_index])
		var rank := int(catalog.call("staged_instance_rank", card_id))
		if rank <= 0:
			continue
		current.append(card_id)
		if _find_rank_sum(hand, catalog, required_sum, minimum_count, next_index + 1, current_sum + rank, current, result, nodes):
			return true
		current.pop_back()
	return false


func _score_event_choice(state: RefCounted, payload: Dictionary) -> float:
	var pending_event: Dictionary = state.get("pending_event") as Dictionary
	var choices: Array = pending_event.get("choices", []) as Array
	var choice_index: int = int(payload.get("choice_index", -1))
	if choice_index < 0 or choice_index >= choices.size():
		return -1000.0
	var choice: Dictionary = choices[choice_index] as Dictionary
	var score: float = 20.0
	for effect_value: Variant in choice.get("effects", []) as Array:
		if not effect_value is Dictionary:
			continue
		var effect: Dictionary = effect_value as Dictionary
		var operation: String = String(effect.get("op", ""))
		var amount: float = float(effect.get("amount", 0))
		if operation == "heal" or operation == "draw" or operation == "armor":
			score += amount * 3.0
		elif operation == "coins" or operation == "resource":
			score += amount * 2.0
		elif operation == "damage" or operation == "self_damage":
			score -= amount * 4.0
	return score


func _score_move(state: RefCounted, actor_id: int, payload: Dictionary, persona: String) -> float:
	var path: Array = payload.get("path", []) as Array
	if path.is_empty():
		return -1000.0
	var destination_value: Array = path.back() as Array
	var destination: Vector2i = Vector2i(int(destination_value[0]), int(destination_value[1]))
	var board_size: int = int(state.get("board_size"))
	var center: Vector2i = Vector2i(board_size / 2, board_size / 2)
	var center_distance: int = maxi(absi(destination.x - center.x), absi(destination.y - center.y))
	var score: float = 16.0 - float(center_distance) * 0.5
	var tile_kind: String = String(state.call("tile_kind", destination))
	if tile_kind == "event":
		score += 16.0 if persona != "offense" else 9.0
	elif tile_kind == "wealth":
		score += 18.0 if persona == "resource" else 10.0
	elif tile_kind == "trap" and not bool(state.call("is_mapped_trap", actor_id, destination)):
		score -= 10.0
	var current_position: Vector2i = (state.call("player", actor_id) as Dictionary).get("position", Vector2i.ZERO) as Vector2i
	var current_nearest: int = 99
	var destination_nearest: int = 99
	for target_id: int in (state.get("players") as Array).size():
		if target_id == actor_id:
			continue
		var target: Dictionary = state.call("player", target_id) as Dictionary
		if not bool(target.get("alive", false)):
			continue
		var target_position: Vector2i = target.get("position", Vector2i.ZERO) as Vector2i
		current_nearest = mini(current_nearest, maxi(absi(current_position.x - target_position.x), absi(current_position.y - target_position.y)))
		destination_nearest = mini(destination_nearest, maxi(absi(destination.x - target_position.x), absi(destination.y - target_position.y)))
	var pursuit_weight: float = 8.0 if persona == "offense" else 5.0
	score += float(current_nearest - destination_nearest) * pursuit_weight
	var alive_count: int = 0
	for player_value: Variant in state.get("players") as Array:
		if bool((player_value as Dictionary).get("alive", false)):
			alive_count += 1
	if alive_count <= 3:
		score += 48.0 - float(destination_nearest) * 2.5
	return score - float(path.size()) * 0.05


func _score_definition(state: RefCounted, actor_id: int, payload: Dictionary, is_card: bool, persona: String) -> float:
	var definition: Dictionary
	if is_card:
		var catalog: RefCounted = state.get("catalog") as RefCounted
		definition = catalog.call("resolve_card", String(payload.get("card_id", ""))) as Dictionary
	else:
		definition = state.call("_skill_definition", actor_id, String(payload.get("skill_id", ""))) as Dictionary
	var actor: Dictionary = state.call("player", actor_id) as Dictionary
	var score: float = 15.0
	if bool((actor.get("flags", {}) as Dictionary).get("cannot_deal_damage", false)) and String(definition.get("category", "")) == "attack":
		return -150.0
	var target_id: int = int(payload.get("target_id", actor_id))
	if not is_card:
		var skill_id := String(payload.get("skill_id", ""))
		var character_id := String(actor.get("character_id", ""))
		if skill_id == "signal_frequency":
			var neighbors: Array = state.call("_enemies_in_range", actor_id, 2)
			return 28.0 if not neighbors.is_empty() and int(actor.get("stamina", 0)) >= 2 else -120.0
		if character_id == "zc" and skill_id in ["zc_madness", "zc_poison_mist", "zc_frenzy"]:
			# Frenzy is best used to finish a distant weakened opponent, otherwise it
			# competes with ordinary attacks instead of replacing them every turn.
			var lowest_enemy_id := _lowest_health_enemy(state, actor_id)
			var lowest_enemy: Dictionary = state.call("player", lowest_enemy_id) as Dictionary
			return 62.0 if int(lowest_enemy.get("health", 99)) <= 2 else 36.0
		if character_id == "k" and skill_id in ["k_brainstorm", "k_strategy"]:
			# Strategy spends all mana; keep a playable attack ahead of it.
			return 48.0 + float((actor.get("hand", []) as Array).size()) * 7.0
		if character_id == "maddy" and skill_id in ["maddy_prospect", "maddy_explore"]:
			var missing_health := maxi(0, int(actor.get("max_health", 0)) - int(actor.get("health", 0)))
			if missing_health >= 2:
				return 64.0 + float(mini(missing_health, 3)) * 4.0
			return 52.0 if (actor.get("hand", []) as Array).size() <= 2 else 34.0
	var alive_count := 0
	var has_executable_effect := false
	var has_damage_effect := false
	var estimated_damage := 0.0
	for player_value: Variant in state.get("players") as Array:
		if bool((player_value as Dictionary).get("alive", false)):
			alive_count += 1
	for effect_value: Variant in definition.get("effects", []) as Array:
		if not effect_value is Dictionary:
			continue
		var effect: Dictionary = effect_value as Dictionary
		var operation: String = String(effect.get("op", ""))
		# A staged card can be provisional while still having an implemented
		# effect. Only completely unmapped cards are dead actions for the AI.
		if operation != "provisional":
			has_executable_effect = true
		var amount: float = float(effect.get("amount", effect.get("stacks", 0)))
		if operation == "damage" or operation == "damage_missing_health":
			has_damage_effect = true
			if operation == "damage_missing_health":
				amount = mini(float(effect.get("maximum", 4)), float(maxi(0, int(actor.get("max_health", 0)) - int(actor.get("health", 0)))))
			estimated_damage += amount
			score += 22.0 + amount * (9.0 if persona == "offense" else 7.0)
			if alive_count == 2:
				score += 40.0
			if target_id >= 0:
				var target: Dictionary = state.call("player", target_id) as Dictionary
				if int(target.get("health", 99)) <= int(amount):
					score += 50.0
		elif operation == "status" or operation == "break_armor":
			score += amount * (7.0 if persona == "control" else 4.0)
		elif operation == "heal":
			var missing_health: int = maxi(0, int(actor.get("max_health", 0)) - int(actor.get("health", 0)))
			score += mini(float(missing_health), amount) * 6.0 if missing_health > 0 else -24.0
		elif operation == "armor":
			var missing_armor: int = maxi(0, 3 - int(actor.get("armor", 0)))
			score += mini(float(missing_armor), amount) * 5.0 if missing_armor > 0 else -20.0
		elif operation == "resource":
			var resource: String = String(effect.get("resource", "mana"))
			var missing_resource: int = maxi(0, int(actor.get("max_%s" % resource, 0)) - int(actor.get(resource, 0)))
			score += mini(float(missing_resource), amount) * (6.0 if persona == "resource" else 3.0) if missing_resource > 0 else -18.0
		elif operation == "draw" or operation == "coins":
			score += amount * (6.0 if persona == "resource" else 3.0)
		elif operation == "extra_move":
			score += amount * 8.0
		elif operation == "steal_card":
			score += amount * 18.0
		elif operation == "self_damage":
			score -= amount * 5.0
	if not has_executable_effect:
		score -= 160.0
		if alive_count == 2:
			score -= 50.0
	if String(definition.get("category", "")) == "equipment":
		# Equipment with no executable effect should not consume an AI command in a
		# duel. It remains fully available to human players.
		score += 10.0 if has_executable_effect else -25.0
	if alive_count == 2 and has_damage_effect:
		score += 30.0
	if String(actor.get("character_id", "")) == "ginger" and has_damage_effect and target_id != actor_id and target_id >= 0:
		var target: Dictionary = state.call("player", target_id) as Dictionary
		var target_health := int(target.get("health", 0))
		if target_health > estimated_damage and target_health - estimated_damage < int(actor.get("health", 0)):
			score -= 35.0
			if int(actor.get("health", 0)) <= 2:
				score -= 140.0
	return score
