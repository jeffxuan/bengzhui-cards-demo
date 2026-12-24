class_name BoardView3D
extends "res://scripts/ui/board_view.gd"

signal knockback_impact
signal thunderstorm_impact
signal thunderstorm_presentation_finished
signal ginger_presentation_finished
signal dragon_breath_impact(event: Dictionary)
signal weapon_impact(event: Dictionary)
signal projectile_released(visual: String)
signal gun_area_impact(event: Dictionary)
signal shockwave_impact(event: Dictionary)

const ThunderCutIn := preload("res://scripts/ui/thunder_cut_in.gd")
const GINGER_PORTRAIT := preload("res://assets/skill_art/ginger_power_gemini.jpg")
const GINGER_CUE_SECONDS := 0.68
const GINGER_CONTACT_MS := 145
const GINGER_RECOVERY_SECONDS := 0.44
const CardCues := preload("res://scripts/ui/card_effect_cues.gd")
const CARD_CUE_MS := 640.0
const VENOM_ICON := preload("res://assets/third_party/lucide/swords.svg")
const SHOCKWAVE_ICON := preload("res://assets/third_party/lucide/move.svg")

const FLOOR_SCENE := preload("res://assets/third_party/kaykit_dungeon/floor_tile_small.gltf.glb")
const FLOOR_DECORATED_SCENE := preload("res://assets/third_party/kaykit_dungeon/floor_tile_small_decorated.gltf.glb")
const FLOOR_BROKEN_A_SCENE := preload("res://assets/third_party/kaykit_dungeon/floor_tile_small_broken_A.gltf.glb")
const FLOOR_BROKEN_B_SCENE := preload("res://assets/third_party/kaykit_dungeon/floor_tile_small_broken_B.gltf.glb")
const CHEST_SCENE := preload("res://assets/third_party/kaykit_dungeon/chest_gold.glb")
const COIN_SCENE := preload("res://assets/third_party/kaykit_dungeon/coin_stack_small.gltf.glb")
const TRAP_SCENE := preload("res://assets/third_party/kaykit_dungeon/floor_tile_big_spikes.glb")
const COLUMN_SCENE := preload("res://assets/third_party/kaykit_dungeon/column.gltf.glb")
const BOARD_RAIL := preload("res://assets/board_art/table_rail.glb")
const BOARD_CORNER := preload("res://assets/board_art/table_corner.glb")
const BOARD_VELVET := preload("res://assets/third_party/poly_haven_board/velour_velvet_gray.jpg")
const BOARD_WALNUT := preload("res://assets/third_party/poly_haven_board/smoked_walnut_veneer.jpg")
const BOARD_CLOTH_SHADER := preload("res://shaders/board_velvet.gdshader")
const BOARD_TILE_SCENES := {
	"normal": preload("res://assets/board_art/tile_normal.glb"),
	"trap": preload("res://assets/board_art/tile_trap.glb"),
	"event": preload("res://assets/board_art/tile_event.glb")
}
const CHARACTER_SCENES := {
	"q": preload("res://assets/third_party/kaykit_adventurers/Mage.glb"),
	"k": preload("res://assets/third_party/kaykit_adventurers/Knight.glb"),
	"shya": preload("res://assets/third_party/kaykit_adventurers/Rogue_Hooded.glb"),
	"ginger": preload("res://assets/third_party/kaykit_adventurers/Barbarian.glb"),
	"zc": preload("res://assets/third_party/kaykit_adventurers/Rogue.glb"),
	"na1": preload("res://assets/third_party/kaykit_adventurers/Mage.glb"),
	"maddy": preload("res://assets/third_party/kaykit_adventurers/Rogue.glb"),
	"signal": preload("res://assets/third_party/kaykit_adventurers/Knight.glb"),
	"aegis": preload("res://assets/third_party/kaykit_adventurers/Knight.glb"),
	"lenny": preload("res://assets/third_party/kaykit_adventurers/Knight.glb")
}

const BOARD_HALF := 7.0
const ENAMEL := {
	"q": Color("bddfff"), "k": Color("dbb8ff"), "shya": Color("ffc3cf"),
	"ginger": Color("ffad89"), "zc": Color("c8f599"), "na1": Color("ffdcaa"),
	"maddy": Color("a6d8ce"), "signal": Color("ff927f"), "aegis": Color("82baff"),
	"lenny": Color("88ffd6")
}
var hit_times := {}
const ACTOR_SCALE := 0.38
const CAMERA_POSITION := Vector3(0.0, 14.0, 18.0)
const TABLE_CAMERA_POSITION := Vector3(0.0, 13.6, 20.0)
const KNOCKBACK_PAUSE := 0.055
const KNOCKBACK_TRAVEL := 0.145
const KNOCKBACK_RECOVER := 0.045
const STORM_IMPACT_AT := 0.48
const STORM_REVEAL_RANK_AT := 0.87
const STORM_REPEAT_IMPACT_AT := 0.30
const STORM_REPEAT_REVEAL_AT := 0.64
const STORM_SKELETON_DELAY := 0.075
const STORM_SKELETON_HOLD := 0.19
const FIRE_WAVE_STEP_MS := 36
const FIRE_WAVE_LINGER_MS := 430
const SHOCKWAVE_TRAVEL_MS := 155.0
const SHOCKWAVE_TILE_MS := 320.0
const KNOCKBACK_TRAIL_MS := 285.0
const DEFENSE_IMPACT_MS := 420.0
const BLADE_WINDUP_MS := 92
const WEAPON_TRAIL_MS := 285
const SCATTER_STEP_MS := 34
const SUPPRESS_FLIGHT_MS := 130
const SUPPRESS_EDGE_MS := 55
const GUN_DUST_MS := 295

var scene_viewport: SubViewport
var world_root: Node3D
var camera: Camera3D
var camera_home: Vector3
var use_legacy_board_art := OS.get_cmdline_user_args().has("--legacy-board-art")
var board_tile_meshes: Dictionary = {}
var tile_nodes: Dictionary = {}
var tile_overlays: Dictionary = {}
var tile_props: Dictionary = {}
var player_nodes: Dictionary = {}
var player_models: Dictionary = {}
var target_rings: Dictionary = {}
var tile_materials: Dictionary = {}
var highlight_materials: Dictionary = {}
var floor_materials: Dictionary = {}
var marker_materials: Dictionary = {}
var storm_feedback: Array[Dictionary] = []
var storm_source_id := -1
var storm_cut_in: Control
var storm_cast_seen := false
var storm_damage: Array[Dictionary] = []
var storm_sequence: Tween
var storm_released := false
var ginger_cut_in: Control
var ginger_sequence: Tween
var ginger_source_id := -1
var skeleton_feedback: Array[Dictionary] = []
var fire_waves: Array[Dictionary] = []
var fire_hits: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var shockwave_hits: Array[Dictionary] = []
var knockback_trails: Array[Dictionary] = []
var weapon_hits: Array[Dictionary] = []
var gun_area_waves: Array[Dictionary] = []
var gun_area_hits: Array[Dictionary] = []
var card_cue_index := CardCues.build_card_index()
var card_cues: Array[Dictionary] = []
var built_state: RefCounted
var camera_tween: Tween
var collapse_tiles_pending: bool = false


func _ready() -> void:
	super._ready()
	_build_scene()
	_sync_state()
	resized.connect(_resize_viewport)
	_resize_viewport()
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	_update_miniatures(now)
	var had_feedback := not feedback.is_empty()
	if not card_cues.is_empty():
		card_cues = card_cues.filter(func(cue: Dictionary) -> bool: return now - int(cue["start"]) < CARD_CUE_MS)
		queue_redraw()
	feedback = feedback.filter(func(item: Dictionary) -> bool: return now - int(item["start"]) < 650)
	if not shockwaves.is_empty():
		shockwaves = shockwaves.filter(func(wave: Dictionary) -> bool: return now - int(wave["start"]) < SHOCKWAVE_TRAVEL_MS + SHOCKWAVE_TILE_MS)
		queue_redraw()
	if not shockwave_hits.is_empty():
		for hit: Dictionary in shockwave_hits:
			if now >= int(hit["at"]):
				_show_shockwave_hit(hit["event"])
		shockwave_hits = shockwave_hits.filter(func(hit: Dictionary) -> bool: return now < int(hit["at"]))
	if not knockback_trails.is_empty():
		knockback_trails = knockback_trails.filter(func(trail: Dictionary) -> bool: return now - int(trail["start"]) < KNOCKBACK_TRAIL_MS)
		queue_redraw()
	if not fire_waves.is_empty():
		fire_waves = fire_waves.filter(func(wave: Dictionary) -> bool: return now < int(wave["end"]))
		queue_redraw()
	while not fire_hits.is_empty() and now >= int(fire_hits.front()["at"]):
		_show_dragon_breath_hit(fire_hits.pop_front()["event"])
	if not gun_area_hits.is_empty():
		for hit: Dictionary in gun_area_hits:
			if now >= int(hit["at"]):
				_show_gun_area_hit(hit["event"])
		gun_area_hits = gun_area_hits.filter(func(hit: Dictionary) -> bool: return now < int(hit["at"]))
	if not gun_area_waves.is_empty():
		gun_area_waves = gun_area_waves.filter(func(wave: Dictionary) -> bool: return now < int(wave["end"]))
		queue_redraw()
	if not weapon_hits.is_empty():
		for hit: Dictionary in weapon_hits:
			if not hit["landed"] and now >= int(hit["contact_at"]):
				hit["landed"] = true
				_land_weapon_hit(hit["event"])
		weapon_hits = weapon_hits.filter(func(hit: Dictionary) -> bool: return now < int(hit["end_at"]))
		queue_redraw()
	if storm_feedback.is_empty() and skeleton_feedback.is_empty():
		if had_feedback:
			queue_redraw()
		return
	storm_feedback = storm_feedback.filter(func(item: Dictionary) -> bool: return float(now - int(item.get("start", now))) < 2000.0)
	skeleton_feedback = skeleton_feedback.filter(func(item: Dictionary) -> bool: return now - int(item["start"]) < STORM_SKELETON_HOLD * 1000.0)
	queue_redraw()


func set_match_state(match_state: RefCounted) -> void:
	super.set_match_state(match_state)
	if world_root != null:
		_sync_state()


func set_interactions(legal_moves: Dictionary, legal_targets: Array[int]) -> void:
	super.set_interactions(legal_moves, legal_targets)
	_refresh_highlights()


func set_range_preview(cells: Array[Vector2i]) -> void:
	super.set_range_preview(cells)
	_refresh_highlights()


func set_aim_cells(cells: Dictionary) -> void:
	super.set_aim_cells(cells)
	_refresh_highlights()


func set_move_path(cells: Array[Vector2i]) -> void:
	super.set_move_path(cells)
	_refresh_highlights()


func set_keyboard_cell(position: Vector2i) -> void:
	super.set_keyboard_cell(position)
	_refresh_highlights()


func show_match_event(event: Dictionary) -> void:
	var event_type: String = String(event.get("type", ""))
	var payload: Dictionary = event.get("payload", {}) as Dictionary
	if event_type == "skill_used" and payload.get("skill_id") == "ginger_power":
		_present_ginger_power(int(payload["player_id"]))
		return
	if event_type == "gun_area_released":
		if not reduced_motion:
			var wave := payload.duplicate()
			var now := Time.get_ticks_msec()
			var last_contact := SCATTER_STEP_MS * 5 if wave["style"] == "scatter" else SUPPRESS_FLIGHT_MS + SUPPRESS_EDGE_MS
			wave["start"] = now
			wave["end"] = now + last_contact + GUN_DUST_MS
			gun_area_waves.append(wave)
			queue_redraw()
		return
	var gun_wave := _gun_wave_for_hit(event)
	if not gun_wave.is_empty():
		var contact_at := int(gun_wave["start"]) + _gun_contact_delay(gun_wave, payload["position"])
		var index := gun_area_hits.size()
		while index > 0 and int(gun_area_hits[index - 1]["at"]) > contact_at:
			index -= 1
		gun_area_hits.insert(index, {"event": event, "at": contact_at})
		return
	_show_card_result_cue(event_type, payload)
	if event_type == "shockwave_released":
		if not reduced_motion:
			var wave := payload.duplicate()
			wave["start"] = Time.get_ticks_msec()
			shockwaves.append(wave)
			_kick_camera()
			queue_redraw()
		return
	var shockwave := _shockwave_for_event(payload)
	if not shockwave.is_empty():
		var cell: Vector2i = payload.get("shockwave_from", payload.get("position", shockwave["origin"]))
		var contact_at := int(shockwave["start"]) + _shockwave_front_ms(shockwave, cell)
		if event_type == "knockback":
			var delay := maxf(0.0, float(contact_at - Time.get_ticks_msec()) / 1000.0)
			_animate_knockback(payload, delay)
			return
		if event_type == "damage":
			if payload.get("cause") == "collision":
				contact_at = maxi(contact_at, int(shockwave["start"]) + roundi(KNOCKBACK_PAUSE * 1000.0)) + roundi(KNOCKBACK_TRAVEL * 1000.0)
			shockwave_hits.append({"event": event, "at": contact_at})
			shockwave_hits.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return int(first["at"]) < int(second["at"]))
			return
	if event_type == "knockback":
		_animate_knockback(payload)
		return
	if defer_thunderstorm_damage(event):
		storm_damage.append(event)
		return
	if event_type == "dragon_breath_released":
		if not reduced_motion:
			var origin: Vector2i = payload["origin"]
			var cells: Array[Vector2i] = payload["cells"]
			var reach := 0
			for cell: Vector2i in cells:
				reach = maxi(reach, _fire_distance(origin, cell))
			var now := Time.get_ticks_msec()
			fire_waves.append({"origin": origin, "cells": cells, "source_id": payload["source_id"], "start": now, "end": now + reach * FIRE_WAVE_STEP_MS + FIRE_WAVE_LINGER_MS})
			queue_redraw()
		return
	if _is_dragon_breath_hit(event):
		var wave: Dictionary = fire_waves.back()
		var distance := _fire_distance(wave["origin"], payload["position"])
		var impact_at := int(wave["start"]) + distance * FIRE_WAVE_STEP_MS
		var insert_at := fire_hits.size()
		while insert_at > 0 and int(fire_hits[insert_at - 1]["at"]) > impact_at:
			insert_at -= 1
		fire_hits.insert(insert_at, {"at": impact_at, "event": event})
		return
	if event_type == "damage" and payload.get("cause", "") == "collision":
		if reduced_motion:
			_show_collision_damage(event)
		else:
			get_tree().create_timer(KNOCKBACK_PAUSE + KNOCKBACK_TRAVEL).timeout.connect(_show_collision_damage.bind(event))
		return
	if _uses_weapon_presentation(event):
		_begin_weapon_hit(event)
		return
	if event_type == "damage" and payload.get("cause", "") == "poison_burst":
		# The fourth stack can detonate in the same command as the strike.
		for hit: Dictionary in weapon_hits:
			var pending_payload: Dictionary = hit["event"]["payload"]
			if not hit["landed"] and pending_payload["target_id"] == payload["target_id"]:
				hit["contact_at"] = Time.get_ticks_msec()
				hit["landed"] = true
				_land_weapon_hit(hit["event"])
	super.show_match_event(event)
	if event_type == "damage" and payload.get("cause", "") in ["bleed", "poison", "poison_burst"]:
		if not reduced_motion and int(payload["amount"]) > 0:
			var target_id := int(payload["target_id"])
			if bool((state.call("player", target_id) as Dictionary)["alive"]):
				_play_actor_animation(target_id, "Hit_A")
		return
	if event_type == "action_canceled" or (event_type == "damage" and int(payload.get("amount", 0)) == 0 and int(payload.get("armor_blocked", 0)) > 0):
		return
	if event_type == "board_collapsed":
		collapse_tiles_pending = not reduced_motion
		if collapse_tiles_pending:
			_kick_camera()
		return
	if event_type == "thunderstorm_struck":
		if world_root != null:
			_present_thunderstorm(payload)
		return
	if world_root == null or reduced_motion:
		return
	if event_type not in ["damage", "healed", "defeated"]:
		return
	var player_id: int = int(payload.get("target_id", payload.get("player_id", -1)))
	if not player_nodes.has(player_id):
		return
	var amount: int = int(payload.get("amount", 0))
	var damage_kind := String(payload.get("kind", ""))
	var color := Color("e87a67") if amount > 0 else Color("9fcbe0")
	if event_type == "healed":
		color = Color("82c992")
	elif event_type == "defeated":
		color = Color("f2c76f")
	var impact_position := (player_nodes[player_id] as Node3D).position
	if payload.has("position") and event_type == "damage":
		impact_position = _world_position(payload["position"])
	_spawn_impact(impact_position, color, event_type == "defeated")
	if event_type == "damage" and amount > 0:
		_play_actor_animation(player_id, "Hit_A")
		var source_id: int = int(payload.get("source_id", -1))
		if source_id >= 0 and source_id != player_id and damage_kind != "lightning" and not bool(payload.get("area", false)):
			_play_actor_animation(source_id, "1H_Melee_Attack_Chop")
			_animate_strike(source_id, player_id)
		_kick_camera()
	elif event_type == "defeated":
		_play_actor_animation(player_id, "Death_A")


func defer_thunderstorm_damage(event: Dictionary) -> bool:
	if storm_source_id < 0 or storm_released or event["type"] != "damage":
		return false
	var payload: Dictionary = event["payload"]
	if payload.get("kind") != "lightning" or payload.get("source_id") != storm_source_id:
		return false
	return storm_feedback.any(func(item: Dictionary) -> bool: return item["player_id"] == payload.get("target_id"))


func defers_damage_feedback(event: Dictionary) -> bool:
	return defer_thunderstorm_damage(event) or _is_dragon_breath_hit(event) or _uses_weapon_presentation(event) or not _gun_wave_for_hit(event).is_empty() or (event["type"] == "damage" and not _shockwave_for_event(event["payload"]).is_empty())


func _shockwave_for_event(payload: Dictionary) -> Dictionary:
	if reduced_motion or shockwaves.is_empty() or (payload.get("cause") != "shockwave" and not payload.has("shockwave_from")):
		return {}
	var wave: Dictionary = shockwaves.back()
	return wave if wave["source_id"] == payload["source_id"] else {}


func _shockwave_front_ms(wave: Dictionary, cell: Vector2i) -> int:
	var delta: Vector2i = cell - wave["origin"]
	var distance := maxi(absi(delta.x), absi(delta.y))
	return roundi(SHOCKWAVE_TRAVEL_MS * clampf(float(distance) / maxi(int(wave["range"]), 1), 0.0, 1.0))


func _show_shockwave_hit(event: Dictionary) -> void:
	super.show_match_event(event)
	var hit: Dictionary = event["payload"]
	if hit.get("cause") != "collision":
		shockwave_impact.emit(event)
		if not reduced_motion and int(hit["amount"]) > 0:
			_play_actor_animation(int(hit["target_id"]), "Hit_A")


func _gun_wave_for_hit(event: Dictionary) -> Dictionary:
	if reduced_motion or gun_area_waves.is_empty() or event["type"] != "damage":
		return {}
	var payload: Dictionary = event["payload"]
	var wave: Dictionary = gun_area_waves.back()
	if wave["style"] == payload.get("cause") and wave["source_id"] == payload.get("source_id"):
		return wave
	return {}


func _gun_contact_delay(wave: Dictionary, cell: Vector2i) -> int:
	var center: Vector2i = wave["center"]
	if wave["style"] == "scatter":
		return absi(cell.x - center.x) * SCATTER_STEP_MS
	return SUPPRESS_FLIGHT_MS if cell == center else SUPPRESS_FLIGHT_MS + SUPPRESS_EDGE_MS


func _show_gun_area_hit(event: Dictionary) -> void:
	super.show_match_event(event)
	gun_area_impact.emit(event)
	var payload: Dictionary = event["payload"]
	if not reduced_motion and int(payload["amount"]) > 0:
		var target_id := int(payload["target_id"])
		if player_nodes.has(target_id) and (player_nodes[target_id] as Node3D).visible:
			_play_actor_animation(target_id, "Hit_A")


func _uses_weapon_presentation(event: Dictionary) -> bool:
	return not reduced_motion and event["type"] == "damage" and (event["payload"] as Dictionary).has("weapon_visual")


func _begin_weapon_hit(event: Dictionary) -> void:
	var payload: Dictionary = event["payload"]
	var visual: String = payload["weapon_visual"]
	var charge := visual == "ginger_charge"
	var spell := visual in ["firebolt", "chaos", "blood_surge", "poison_strike"]
	var target: Dictionary = state.call("player", int(payload["target_id"]))
	var delay := BLADE_WINDUP_MS
	var direction: Vector2i = payload["position"] - payload["weapon_origin"]
	if charge:
		delay = GINGER_CONTACT_MS
	elif visual != "blade":
		var distance := maxi(absi(direction.x), absi(direction.y))
		delay = clampi(80 + distance * 23, 100, 180)
		if spell:
			delay += 55
	if not bool(target["alive"]) or target["position"] != payload["position"]:
		delay = 0
	var now := Time.get_ticks_msec()
	weapon_hits.append({"event": event, "start": now, "contact_at": now + delay, "end_at": now + delay + (440 if spell else WEAPON_TRAIL_MS), "landed": delay == 0})
	var source_id := int(payload["source_id"])
	if charge:
		_hold_ginger_followup(source_id, GINGER_RECOVERY_SECONDS)
		_play_actor_animation(source_id, "1H_Melee_Attack_Chop")
		_animate_model_jolt(source_id, Vector3(direction.x, 0, direction.y).normalized() * 0.43, GINGER_CONTACT_MS / 1000.0)
	elif visual == "blade":
		_play_actor_animation(source_id, "1H_Melee_Attack_Chop")
	else:
		projectile_released.emit(visual)
		if spell:
			_play_actor_animation(source_id, "Spellcast_Shoot")
		else:
			var recoil := Vector3(direction.x, 0, direction.y).normalized()
			_animate_model_jolt(source_id, recoil * (-0.30 if visual == "sniper" else -0.17))
	if delay == 0:
		_land_weapon_hit(event)
	queue_redraw()


func _land_weapon_hit(event: Dictionary) -> void:
	super.show_match_event(event)
	weapon_impact.emit(event)
	if reduced_motion:
		return
	var payload: Dictionary = event["payload"]
	var target_id := int(payload["target_id"])
	var target: Dictionary = state.call("player", target_id)
	if int(payload["amount"]) > 0 and bool(target["alive"]):
		_play_actor_animation(target_id, "Hit_A")
		if payload["weapon_visual"] == "blade":
			_animate_strike(int(payload["source_id"]), target_id)
		else:
			var direction: Vector2i = payload["position"] - payload["weapon_origin"]
			_animate_model_jolt(target_id, Vector3(direction.x, 0, direction.y).normalized() * 0.23)
		if payload["weapon_visual"] in ["blade", "sniper", "firebolt", "ginger_charge"]:
			_kick_camera()
	if payload["weapon_visual"] == "ginger_charge" and int(payload["amount"]) > 0:
		_spawn_impact(_world_position(payload["position"]), Color("e98453"), true)


func _is_dragon_breath_hit(event: Dictionary) -> bool:
	if reduced_motion or fire_waves.is_empty() or event["type"] != "damage":
		return false
	var payload: Dictionary = event["payload"]
	var wave: Dictionary = fire_waves.back()
	return payload.get("cause") == "dragon_breath" and payload.get("source_id") == wave["source_id"]


func _fire_distance(origin: Vector2i, cell: Vector2i) -> int:
	return absi(cell.x - origin.x) + absi(cell.y - origin.y)


func _show_dragon_breath_hit(event: Dictionary) -> void:
	super.show_match_event(event)
	dragon_breath_impact.emit(event)
	if not reduced_motion and int(event["payload"]["amount"]) > 0:
		_play_actor_animation(int(event["payload"]["target_id"]), "Hit_A")


func presenting_thunderstorm(source_id: int) -> bool:
	return not reduced_motion and storm_source_id == source_id


func presenting_ginger(source_id: int) -> bool:
	return not reduced_motion and ginger_source_id == source_id


func _present_ginger_power(source_id: int) -> void:
	if ginger_cut_in == null:
		ginger_cut_in = ThunderCutIn.new()
		ginger_cut_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ginger_cut_in)
		ginger_cut_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var player: Dictionary = state.call("player", source_id)
	var caption := "%s · %s" % [String(player["name"]), LocalizationScript.text("强攻")]
	ginger_cut_in.call("play", caption, font, size.x * 0.44, GINGER_CUE_SECONDS, reduced_motion, reduced_motion, Color("e89b65"), null, GINGER_PORTRAIT, LocalizationScript.text("生命调整至 2 · 摸 2 张"))
	_hold_ginger_followup(source_id, GINGER_CUE_SECONDS)


func _hold_ginger_followup(source_id: int, duration: float) -> void:
	if reduced_motion or source_id != 0:
		return
	if ginger_sequence != null and ginger_sequence.is_valid():
		ginger_sequence.kill()
	ginger_source_id = source_id
	ginger_sequence = create_tween()
	ginger_sequence.tween_interval(duration)
	ginger_sequence.tween_callback(_finish_ginger_presentation)


func _finish_ginger_presentation() -> void:
	ginger_source_id = -1
	if ginger_cut_in != null:
		ginger_cut_in.call("stop")
	ginger_presentation_finished.emit()


func set_reduced_motion(enabled: bool) -> void:
	super.set_reduced_motion(enabled)
	if enabled and ginger_source_id >= 0:
		ginger_sequence.kill()
		_finish_ginger_presentation()
	elif enabled and ginger_cut_in != null:
		ginger_cut_in.call("stop")
	if enabled:
		hit_times.clear()
		_update_miniatures(Time.get_ticks_msec())
		shockwaves.clear()
		for hit: Dictionary in shockwave_hits:
			_show_shockwave_hit(hit["event"])
		shockwave_hits.clear()
		knockback_trails.clear()
		gun_area_waves.clear()
		for hit: Dictionary in gun_area_hits:
			_show_gun_area_hit(hit["event"])
		gun_area_hits.clear()
		for hit: Dictionary in weapon_hits:
			if not hit["landed"]:
				_land_weapon_hit(hit["event"])
		weapon_hits.clear()
		if camera_tween != null and camera_tween.is_running():
			camera_tween.kill()
			camera.position = camera_home
	if enabled and storm_source_id >= 0:
		storm_sequence.kill()
		_finish_thunderstorm_presentation()
	if enabled and world_root != null:
		for hit: Dictionary in fire_hits:
			_show_dragon_breath_hit(hit["event"])
		fire_hits.clear()
		fire_waves.clear()
		for child: Node in world_root.get_children():
			if child.has_meta("thunderstorm_cloud"):
				child.queue_free()
		storm_feedback.clear()
		skeleton_feedback.clear()
		for model: Node3D in player_models.values():
			if model.has_meta("strike_tween"):
				(model.get_meta("strike_tween") as Tween).kill()
				model.remove_meta("strike_tween")
				model.position = Vector3(0, 0.14, 0)
			model.show()
		queue_redraw()


func _present_thunderstorm(payload: Dictionary) -> void:
	var source_id := int(payload.get("source_id", -1))
	if storm_source_id >= 0:
		storm_sequence.kill()
		_finish_thunderstorm_presentation()
	storm_feedback.clear()
	var short := storm_cast_seen or reduced_motion
	var impact_at := STORM_REPEAT_IMPACT_AT if short else STORM_IMPACT_AT
	var reveal_at := STORM_REPEAT_REVEAL_AT if short else STORM_REVEAL_RANK_AT
	storm_cast_seen = true
	_play_combat_callout(LocalizationScript.text("Q · 雷暴"), impact_at, short)
	if reduced_motion:
		return
	for target_id: int in payload.get("target_ids", []) as Array:
		if target_id == source_id or not player_nodes.has(target_id):
			continue
		var position := (player_nodes[target_id] as Node3D).position
		storm_feedback.append({"player_id": target_id, "position": position, "start": Time.get_ticks_msec()})
		_spawn_storm_cloud(position, impact_at)
	if storm_feedback.is_empty():
		return
	storm_source_id = source_id
	storm_released = false
	storm_sequence = create_tween()
	storm_sequence.tween_interval(impact_at)
	storm_sequence.tween_callback(_release_thunderstorm)
	storm_sequence.tween_interval(reveal_at - impact_at)
	storm_sequence.tween_callback(_finish_thunderstorm_presentation)
	queue_redraw()


func _release_thunderstorm() -> void:
	storm_released = true
	var impact_time := Time.get_ticks_msec()
	for item: Dictionary in storm_feedback:
		item["impact_time"] = impact_time
	var hit_targets: Array[int] = []
	for event: Dictionary in storm_damage:
		super.show_match_event(event)
		var damage: Dictionary = event["payload"]
		var target_id := int(damage["target_id"])
		if int(damage["amount"]) > 0 and not hit_targets.has(target_id):
			hit_targets.append(target_id)
			_finish_thunderstorm_feedback(target_id, _world_position(damage["position"]))
	if not hit_targets.is_empty():
		_kick_camera()
	storm_damage.clear()
	thunderstorm_impact.emit()


func _finish_thunderstorm_presentation() -> void:
	for event: Dictionary in storm_damage:
		super.show_match_event(event)
	storm_damage.clear()
	storm_source_id = -1
	if storm_cut_in != null:
		storm_cut_in.call("stop")
	if reduced_motion:
		storm_feedback.clear()
	thunderstorm_presentation_finished.emit()


func _animate_knockback(payload: Dictionary, front_delay: float = 0.0) -> void:
	var player_id := int(payload["target_id"])
	var hit_obstacle := bool(payload["hit_obstacle"])
	if reduced_motion or not player_nodes.has(player_id):
		if hit_obstacle:
			knockback_impact.emit()
		return
	var actor := player_nodes[player_id] as Node3D
	if actor.has_meta("position_tween"):
		(actor.get_meta("position_tween") as Tween).kill()
	var origin := _world_position(payload["from"])
	var destination := _world_position(payload["to"])
	var obstacle := _world_position(payload["blocked_cell"])
	actor.position = origin
	var tween := actor.create_tween()
	actor.set_meta("position_tween", tween)
	actor.set_meta("knockback_destination", destination)
	var pause := maxf(KNOCKBACK_PAUSE, front_delay)
	tween.tween_interval(pause)
	var impact_pose := destination.lerp(obstacle, 0.16) if hit_obstacle else destination
	knockback_trails.append({"from": origin, "to": impact_pose, "start": Time.get_ticks_msec() + roundi((pause - KNOCKBACK_PAUSE) * 1000.0)})
	tween.tween_property(actor, "position", impact_pose, KNOCKBACK_TRAVEL).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if hit_obstacle:
		tween.tween_callback(_present_collision.bind(destination.lerp(obstacle, 0.50)))
		tween.tween_property(actor, "position", destination, KNOCKBACK_RECOVER)
	tween.tween_callback(_finish_knockback.bind(player_id, actor))


func _present_collision(position: Vector3) -> void:
	knockback_impact.emit()
	if not reduced_motion:
		_spawn_impact(position, Color("f0b378"), false)
		_kick_camera()


func _show_collision_damage(event: Dictionary) -> void:
	super.show_match_event(event)


func _finish_knockback(player_id: int, actor: Node3D) -> void:
	actor.remove_meta("knockback_destination")
	actor.visible = bool((state.call("player", player_id) as Dictionary)["alive"])


func _gui_input(event: InputEvent) -> void:
	super._gui_input(event)
	if event is InputEventMouseMotion or event is InputEventKey:
		_refresh_highlights()


func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT or what == NOTIFICATION_MOUSE_EXIT:
		_refresh_highlights()


func _draw() -> void:
	if scene_viewport == null or state == null:
		return
	draw_texture_rect(scene_viewport.get_texture(), Rect2(Vector2.ZERO, size), false)
	if outline_range or not aim_cells.is_empty():
		for cell: Vector2i in range_cells:
			var center := _world_position(cell) + Vector3(0, 0.10, 0)
			var outline := PackedVector2Array()
			for corner: Vector3 in [Vector3(-0.47, 0, -0.47), Vector3(0.47, 0, -0.47), Vector3(0.47, 0, 0.47), Vector3(-0.47, 0, 0.47)]:
				outline.append(_screen_position(center + corner))
			draw_colored_polygon(outline, Color(0.96, 0.65, 0.23, 0.20))
			outline.append(outline[0])
			draw_polyline(outline, Color(1.0, 0.80, 0.43, 0.90), 1.5, true)
	_draw_fire_waves()
	_draw_gun_area_waves()
	_draw_shockwaves()
	_draw_knockback_trails()
	_draw_weapon_hits()
	_draw_status_hits()
	_draw_defense_effects()
	_draw_card_cues()
	var player_labels := _draw_player_labels()
	_draw_displacement_preview()
	_draw_storm_feedback()
	_draw_skeleton_feedback()
	_draw_impact_labels(player_labels)


func show_card_activation(payload: Dictionary, definition: Dictionary) -> void:
	var family := CardCues.family_for(definition, card_cue_index)
	if not family.is_empty():
		_add_card_cue(int(payload.get("player_id", -1)), family, payload, false)


func announce_signature_card(player_name: String, definition: Dictionary) -> bool:
	var card_id := String(definition.get("card_id", definition.get("id", "")))
	if card_id not in ["poisoned_strike_new", "shockwave_new"] or storm_source_id >= 0:
		return false
	var venom := card_id == "poisoned_strike_new"
	var caption := "%s · %s" % [LocalizationScript.text(player_name), LocalizationScript.text(String(definition["name"]))]
	_play_combat_callout(caption, 0.54, true, Color("bada83") if venom else Color("e2b477"), VENOM_ICON if venom else SHOCKWAVE_ICON)
	return true


func _play_combat_callout(caption: String, duration: float, compact: bool, accent: Color = Color("d2a876"), icon: Texture2D = null) -> void:
	if storm_cut_in == null:
		storm_cut_in = ThunderCutIn.new()
		storm_cut_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(storm_cut_in)
		storm_cut_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var front_edge := 0.0 if use_legacy_board_art else 7.8
	var side_width := maxf(155.0, _screen_position(Vector3(-8.2, 0.0, front_edge)).x - 26.0)
	storm_cut_in.call("play", caption, font, side_width, duration, compact, reduced_motion, accent, icon)


func _show_card_result_cue(event_type: String, payload: Dictionary) -> void:
	var family := ""
	match event_type:
		"healed":
			family = "heal"
		"damage":
			if int(payload.get("amount", 0)) <= 0 or not payload.has("attack_origin") or payload.has("weapon_visual"):
				return
			if payload.get("cause", "") in ["collision", "dragon_breath"]:
				return
			if bool(payload.get("area", false)):
				if not shockwaves.is_empty():
					return
				family = "impact"
			else:
				family = "element" if payload.get("kind") in ["lightning", "fire"] else "strike"
		"armor_changed":
			family = "guard" if int(payload["amount"]) > 0 else "impact"
		"cards_drawn", "card_recovered", "cards_recovered", "planning_triggered":
			family = "draw"
		"cards_discarded", "card_zone_discarded":
			family = "discard"
		"card_transferred", "consume_resolved", "swap_resolved":
			family = "exchange"
		"resource_gained":
			family = "resource"
		"coins_gained", "wealth_collected":
			family = "coin"
		"tile_destroyed", "zero_day_bomb_exploded":
			family = "impact"
		"hunt_moved":
			family = "move"
		"movement_resolved":
			family = "move"
		"status_applied":
			family = String(payload["status"])
	if family.is_empty():
		return
	var player_id := int(payload.get("target_id" if event_type in ["card_transferred", "card_zone_discarded", "damage"] else "player_id", -1))
	var cue_payload := payload
	if family in ["discard", "exchange"]:
		cue_payload = payload.duplicate()
		cue_payload["amount"] = (payload.get("card_ids", []) as Array).size()
		if family == "exchange" and state != null:
			var origin_id := int(payload.get("player_id" if event_type == "card_transferred" else "target_id", -1))
			if origin_id >= 0:
				var from_player: Dictionary = state.call("player", origin_id)
				cue_payload["origin"] = from_player["position"]
	_add_card_cue(player_id, family, cue_payload, true)


func _add_card_cue(player_id: int, family: String, payload: Dictionary, resolved: bool) -> void:
	if state == null or player_id < 0 or player_id >= (state.get("players") as Array).size():
		return
	var player: Dictionary = state.call("player", player_id)
	var cell: Vector2i = player["position"]
	if payload.get("position") is Vector2i:
		cell = payload["position"]
	elif payload.get("position") is Array and (payload["position"] as Array).size() == 2:
		cell = Vector2i(int(payload["position"][0]), int(payload["position"][1]))
	var now := Time.get_ticks_msec()
	# Damage and healing already have their own floating combat numbers.
	var amount := int(payload.get("amount", 0)) if resolved and not payload.has("kind") and family != "heal" else 0
	var origin: Vector2i = payload.get("attack_origin", payload.get("origin", cell))
	# Combine simultaneous cues of the same kind at the same cell.
	for cue: Dictionary in card_cues:
		if cue["position"] == cell and cue["origin"] == origin and cue["family"] == family and now - int(cue["start"]) < 70:
			cue["resolved"] = bool(cue["resolved"]) or resolved
			cue["amount"] = int(cue["amount"]) + amount
			return
	card_cues.append({"position": cell, "origin": origin, "family": family, "start": now, "resolved": resolved, "amount": amount})
	if card_cues.size() > 16:
		card_cues.pop_front()
	queue_redraw()


func _draw_card_cues() -> void:
	var now := Time.get_ticks_msec()
	var used_lanes := {}
	for cue: Dictionary in card_cues:
		var cell: Vector2i = cue["position"]
		var family: String = cue["family"]
		var age := clampf(float(now - int(cue["start"])) / CARD_CUE_MS, 0.0, 1.0)
		var lane := int(used_lanes.get(cell, 0))
		used_lanes[cell] = lane + 1
		if lane >= 3:
			continue
		var ground := _screen_position(_world_position(cell) + Vector3.UP * 0.06)
		var chest := _screen_position(_world_position(cell) + Vector3.UP * 0.78)
		var origin := _screen_position(_world_position(cue["origin"]) + Vector3.UP * 0.78)
		var lane_offset := 0.0 if lane == 0 else (46.0 if lane == 1 else -46.0)
		if not reduced_motion:
			CardCues.draw_cue(self, ground, chest, origin, family, age, bool(cue["resolved"]), int(cue["amount"]))
		var amount := int(cue["amount"])
		if amount != 0:
			var prefix := String({"guard": "◈ ", "armor": "◈ ", "resource": "⚡ ", "coin": "◎ ", "draw": "❖ ", "discard": "✕ "}.get(family, ""))
			var label := "%s%+d" % [prefix, -amount if family == "discard" else amount]
			var color: Color = CardCues.COLORS.get(family, Color.WHITE)
			color.a = 1.0 if reduced_motion else 1.0 - smoothstep(0.48, 1.0, age)
			var lift := 0.0 if reduced_motion else age * 22.0
			var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
			var text_position := chest + Vector2(lane_offset - text_size.x * 0.5, -18.0 - lift)
			var pill := Rect2(text_position - Vector2(8.0, 16.0), Vector2(text_size.x + 16.0, 22.0))
			draw_rect(pill, Color(0.08, 0.06, 0.055, color.a * 0.94), true)
			draw_rect(pill, Color(color.r, color.g, color.b, color.a * 0.85), false, 1.6)
			draw_string(font, text_position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)


func _displacement_point(cell: Vector2i) -> Vector2:
	return _screen_position(_world_position(cell) + Vector3(0, 0.10, 0))


func _draw_weapon_hits() -> void:
	var now := Time.get_ticks_msec()
	for swing: Dictionary in weapon_hits:
		var elapsed := now - int(swing["contact_at"])
		var hit: Dictionary = swing["event"]["payload"]
		var lift := Vector3.UP * 0.83
		var start := _screen_position(_world_position(hit["weapon_origin"]) + lift)
		var target := _screen_position(_world_position(hit["position"]) + lift)
		var direction := (target - start).normalized()
		if direction.is_zero_approx():
			continue
		if hit["weapon_visual"] == "ginger_charge":
			_draw_ginger_charge(start, target, direction, elapsed, hit)
			continue
		if hit["weapon_visual"] in ["blood_surge", "poison_strike"]:
			_draw_status_attack(start, target, elapsed, int(swing["contact_at"]) - int(swing["start"]), hit)
			continue
		if hit["weapon_visual"] in ["firebolt", "chaos"]:
			_draw_spell(start, target, now - int(swing["start"]), int(swing["contact_at"]) - int(swing["start"]), hit)
			continue
		if hit["weapon_visual"] != "blade":
			_draw_shot(start, target, now - int(swing["start"]), int(swing["contact_at"]) - int(swing["start"]), hit)
			continue
		if elapsed < 0:
			var anticipation := 1.0 + float(elapsed) / BLADE_WINDUP_MS
			var lead := start.lerp(target, 0.44 * anticipation)
			var tail := lead - direction * (10.0 + anticipation * 15.0)
			draw_line(tail + direction.orthogonal() * 8.0, lead, Color(0.97, 0.74, 0.45, anticipation * 0.82), 2.6, true)
			continue
		var age := float(elapsed) / WEAPON_TRAIL_MS
		var blocked := int(hit["amount"]) == 0
		var fade := 1.0 - smoothstep(0.27, 0.62 if blocked else 1.0, age)
		if fade <= 0.0:
			continue
		if blocked:
			target -= direction * 23.0
		var cross := direction.orthogonal()
		var weight := 1.22 if int(hit["amount"]) >= 2 else 1.0
		var arc_span := lerpf(0.76, 1.43, smoothstep(0.0, 0.33, age))
		var edge := PackedVector2Array()
		var inner := PackedVector2Array()
		for point_index: int in 15:
			var portion := float(point_index) / 14.0
			var radians := lerpf(-arc_span, arc_span, portion)
			var reach := (4.0 + cos(radians) * 30.0) * weight
			var lift_px := sin(radians) * 49.0 * weight
			var point := target + direction * (reach - 18.0) + cross * lift_px
			edge.append(point)
			var blade_width := 1.0 + sin(PI * portion) * 20.0 * weight
			inner.append(point - direction * blade_width)
		inner.reverse()
		var crescent := edge.duplicate()
		crescent.append_array(inner)
		draw_colored_polygon(crescent, Color(0.98, 0.43, 0.16, fade * 0.79))
		draw_polyline(edge, Color(1.0, 0.70, 0.39, fade * 0.66), 9.0, true)
		draw_polyline(edge, Color(1.0, 0.96, 0.82, fade), 3.6, true)
		if blocked:
			continue
		for spark: int in 9:
			var sideways := float(spark - 4) * 0.31
			var spark_axis := direction.rotated(sideways)
			var tip := target + spark_axis * (13.0 + age * float(34 + spark % 3 * 13)) * weight
			draw_line(tip - spark_axis * (7.0 + fade * 12.0), tip, Color(1.0, 0.84, 0.59, fade), 2.1, true)


func _draw_ginger_charge(source: Vector2, target: Vector2, axis: Vector2, elapsed: int, hit: Dictionary) -> void:
	var across := axis.orthogonal()
	if elapsed < 0:
		var progress := smoothstep(0.0, 1.0, 1.0 + float(elapsed) / GINGER_CONTACT_MS)
		var front := source.lerp(target, progress)
		for lane: int in range(-1, 2):
			var shift := across * float(lane) * 8.0
			draw_line(source + shift, front + shift * 0.32, Color(0.95, 0.49, 0.25, progress * 0.75), 3.0, true)
		return
	var age := clampf(float(elapsed) / WEAPON_TRAIL_MS, 0.0, 1.0)
	var opacity := 1.0 - smoothstep(0.06, 1.0, age)
	var blocked := int(hit["amount"]) == 0
	var color := Color("edcba3") if blocked else Color("ffad71")
	var radius := lerpf(11.0, 52.0 if not blocked else 32.0, 1.0 - pow(1.0 - age, 3.0))
	draw_arc(target, radius, axis.angle() - 1.19, axis.angle() + 1.19, 20, Color(color, opacity), 3.1, true)
	for ray: int in range(-3, 4):
		var vector := axis.rotated(float(ray) * 0.31)
		var tip := target + vector * radius * (1.0 + 0.15 * float(absi(ray) % 2))
		draw_line(tip - vector * (5.0 + opacity * 15.0), tip, Color(color, opacity), 1.8, true)


func _draw_status_attack(source: Vector2, target: Vector2, elapsed: int, duration: int, hit: Dictionary) -> void:
	var poison: bool = hit["weapon_visual"] == "poison_strike"
	var axis := (target - source).normalized()
	var blocked := int(hit["amount"]) == 0
	if blocked:
		target -= axis * minf(17.0, source.distance_to(target) * 0.25)
	if elapsed < 0:
		var progress := 1.0 + float(elapsed) / maxi(1, duration)
		var tip := source.lerp(target, progress)
		var tail := source.lerp(target, maxf(0.0, progress - 0.66))
		var side := axis.orthogonal()
		if poison:
			if tail.distance_squared_to(tip) > 1.0:
				var trail := PackedVector2Array([tail + side * 3.0, tip + side * 5.0, tip - side * 5.0, tail - side * 2.0])
				draw_colored_polygon(trail, Color(0.34, 0.66, 0.19, 0.62))
			draw_line(tail, tip, Color("abd668"), 2.5, true)
			var blade := PackedVector2Array([tip + axis * 10.0, tip - axis * 13.0 + side * 5.5, tip - axis * 19.0, tip - axis * 13.0 - side * 5.5])
			draw_colored_polygon(blade, Color("e4ffc2"))
			for drop: int in 3:
				var dot := tip - axis * (15.0 + drop * 8.0) + side * (5.0 if drop % 2 == 0 else -5.0)
				draw_circle(dot, 3.8 - drop * 0.7, Color("95da55"), true, -1.0, true)
		else:
			for ribbon: float in [-1.0, 1.0]:
				var bend := tail.lerp(tip, 0.57) + side * (12.0 * ribbon * sin(progress * PI))
				var strand := PackedVector2Array([tail + side * ribbon * 6.0, bend, tip])
				draw_polyline(strand, Color(0.58, 0.05, 0.19, 0.72), 13.0, true)
				draw_polyline(strand, Color("ff8ca4"), 3.0, true)
		return
	if poison and blocked:
		var age := float(elapsed) / 240.0
		if age < 1.0:
			for spark: int in 5:
				var direction := (-axis).rotated(float(spark - 2) * 0.39)
				var point := target + direction * (4.0 + age * 27.0)
				draw_line(point, point + direction * 7.0, Color(1.0, 0.88, 0.60, 1.0 - age), 2.5, true)
		return
	_draw_status_burst(target, float(elapsed) / 440.0, poison, 0.90)


func _draw_status_hits() -> void:
	if reduced_motion:
		return
	var now := Time.get_ticks_msec()
	for effect: Dictionary in feedback:
		var cause := String(effect.get("cause", ""))
		if int(effect["amount"]) <= 0 or cause not in ["bleed", "poison", "poison_burst"]:
			continue
		var age := float(now - int(effect["start"])) / 440.0
		if age < 1.0:
			var center := _screen_position(_world_position(effect["position"]) + Vector3.UP * 0.60)
			_draw_status_burst(center, age, cause != "bleed", 1.35 if cause == "poison_burst" else 1.0)


func _draw_status_burst(center: Vector2, age: float, poison: bool, intensity: float) -> void:
	var opacity := 1.0 - smoothstep(0.18, 1.0, age)
	var spread := (1.0 - pow(1.0 - age, 2.0)) * intensity
	if poison:
		for bubble: int in 8:
			var direction := Vector2.from_angle(float(bubble) * TAU / 8.0 + 0.22)
			var rim := center + direction * (12.0 + spread * float(16 + bubble % 3 * 8)) + Vector2.UP * (age * 17.0)
			var radius := (4.3 + float(bubble % 3) * 2.4 + spread * 3.0) * intensity
			draw_circle(rim, radius, Color(0.26, 0.61, 0.17, opacity * 0.80), true, -1.0, true)
			draw_circle(rim, radius, Color(0.71, 0.97, 0.47, opacity), false, 1.8, true)
			draw_circle(rim + Vector2(-1.8, -2.3), 1.7, Color(0.91, 1.0, 0.77, opacity), true, -1.0, true)
		return
	for shard: int in 5:
		var direction := Vector2.UP.rotated(float(shard - 2) * 0.65)
		var side := direction.orthogonal()
		var tip := center + direction * (19.0 + spread * float(22 + shard % 2 * 10)) + Vector2.DOWN * (age * age * 24.0)
		var tail := tip - direction * (12.0 + opacity * 10.0)
		var width := side * (4.6 + float(shard % 2) * 2.5)
		draw_colored_polygon(PackedVector2Array([tip, tail + width, tail - direction * 6.0, tail - width]), Color(0.70, 0.07, 0.26, opacity))
		draw_line(tail - direction * 2.0, tip, Color(1.0, 0.59, 0.70, opacity), 2.6, true)


func _draw_spell(source: Vector2, target: Vector2, elapsed: int, duration: int, hit: Dictionary) -> void:
	var fire: bool = hit["weapon_visual"] == "firebolt"
	var axis := (target - source).normalized()
	if int(hit["amount"]) == 0:
		target -= axis * minf(16.0, source.distance_to(target) * 0.25)
	var tint := Color("ff9a46") if fire else Color("c99bff")
	var core := Color("fff0b3") if fire else Color("f1e4ff")
	if elapsed < duration:
		var fraction := float(elapsed) / duration
		var trail := PackedVector2Array()
		for sample: int in 9:
			var t := lerpf(maxf(0.0, fraction - 0.40), fraction, float(sample) / 8.0)
			var curve := Vector2.UP * (sin(t * PI) * 36.0) if fire else axis.orthogonal() * (sin(t * TAU * 1.7) * sin(t * PI) * 19.0)
			trail.append(source.lerp(target, t) + curve)
		if elapsed > 0:
			draw_polyline(trail, Color(tint, 0.22), 20.0 if fire else 15.0, true)
			draw_polyline(trail, Color(tint, 0.86), 7.5 if fire else 5.0, true)
		var tip := trail[trail.size() - 1]
		if fire:
			draw_circle(tip, 12.0, Color(tint, 0.90), true, -1.0, true)
			draw_circle(tip, 6.0, core, true, -1.0, true)
		else:
			_draw_chaos_shards(tip, fraction * TAU, 14.0, 1.0)
		return
	var age := clampf(float(elapsed - duration) / 440.0, 0.0, 1.0)
	var opacity := 1.0 - smoothstep(0.25, 1.0, age)
	if fire:
		_draw_firebolt_impact(target, age, opacity)
	else:
		var spread := 1.0 - pow(1.0 - age, 3.0)
		var gap := 0.12 + spread * 0.50
		var radius := lerpf(19.0, 43.0, spread)
		for fragment: int in 3:
			var angle := float(fragment) * TAU / 3.0 + age
			draw_arc(target, radius, angle + gap, angle + TAU / 3.0 - gap, 10, Color(0.68, 0.41, 0.98, opacity * 0.72), 3.0, true)
		_draw_chaos_shards(target, age * 2.1, lerpf(17.0, 49.0, spread), opacity)
		_draw_chaos_shards(target, -age * 1.8 + 0.65, lerpf(11.0, 27.0, spread), opacity * 0.58)


func _draw_firebolt_impact(center: Vector2, age: float, opacity: float) -> void:
	var feet := center + Vector2(0, 12)
	var spread := 1.0 - pow(1.0 - age, 3.0)
	var rim := PackedVector2Array()
	for step: int in 25:
		var angle := TAU * float(step) / 24.0
		rim.append(feet + Vector2(cos(angle), sin(angle) * 0.46) * lerpf(11.0, 51.0, spread))
	draw_polyline(rim, Color(1.0, 0.48, 0.17, opacity * 0.78), 3.0, true)
	for tongue: int in 5:
		var offset := float(tongue - 2)
		var base := feet + Vector2(offset * (7.0 + spread * 7.0), 2.0 - absf(offset) * 3.0)
		var height := (38.0 - absf(offset) * 10.0) * (0.81 + sin(age * PI) * 0.35)
		var tip := base + Vector2(offset * 5.0 + sin(age * 8.0 + offset) * 7.0, -height)
		var flame := PackedVector2Array([
			base + Vector2(-9, 0), base.lerp(tip, 0.35) + Vector2(-9, 0),
			base.lerp(tip, 0.68) + Vector2(-5, 0), tip,
			base.lerp(tip, 0.53) + Vector2(4, 0), base.lerp(tip, 0.24) + Vector2(8, 0),
			base + Vector2(7, 0)
		])
		draw_colored_polygon(flame, Color(0.99, 0.37, 0.12, opacity * 0.84))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-5, 0), base.lerp(tip, 0.64), base + Vector2(4, 0)]), Color(1.0, 0.87, 0.44, opacity))
	for ember: int in 10:
		var outward := Vector2.from_angle(float(ember) * TAU / 10.0)
		var dot := feet + outward * (9.0 + age * float(30 + ember % 3 * 9)) + Vector2.UP * (age * 43.0)
		draw_circle(dot, lerpf(2.7, 0.9, age), Color(1.0, 0.81, 0.38, opacity), true, -1.0, true)


func _draw_chaos_shards(center: Vector2, rotation: float, radius: float, opacity: float) -> void:
	for shard: int in 5:
		var direction := Vector2.from_angle(rotation + TAU * float(shard) / 5.0)
		var tangent := direction.orthogonal()
		var tip := center + direction * radius
		var bend := tip - direction * 10.0 + tangent * 9.0
		var tail := center + direction * (radius * 0.45) + tangent * 3.0
		var edge := PackedVector2Array([tail, bend, tip, tip - tangent * 8.0])
		draw_colored_polygon(edge, Color(0.36, 0.19, 0.58, opacity * 0.82))
		var ridge := PackedVector2Array([tail, bend, tip])
		draw_polyline(ridge, Color(0.70, 0.42, 1.0, opacity * 0.58), 6.0, true)
		draw_polyline(ridge, Color(0.92, 0.81, 1.0, opacity), 2.3, true)


func _draw_shot(source: Vector2, target: Vector2, elapsed: int, duration: int, hit: Dictionary) -> void:
	var sniper: bool = hit["weapon_visual"] == "sniper"
	var axis := (target - source).normalized()
	var side := axis.orthogonal()
	var muzzle := source + axis * minf(17.0, source.distance_to(target) * 0.32)
	var blocked := int(hit["amount"]) == 0
	if blocked:
		target -= axis * minf(17.0, muzzle.distance_to(target) * 0.35)
	var tint := Color("9eecff") if sniper else Color("ffbb67")
	var shell := Color("369dc9") if sniper else Color("df672a")
	var flash := 1.0 - smoothstep(10.0, 74.0, float(elapsed))
	if flash > 0.0:
		var spread := 16.0 if sniper else 10.0
		var flare := PackedVector2Array([
			muzzle + axis * (spread * 1.65), muzzle + axis * 4.0 + side * 5.0,
			muzzle + side * spread, muzzle - axis * 3.0 + side * 3.0,
			muzzle - axis * (spread * 0.65), muzzle - axis * 3.0 - side * 3.0,
			muzzle - side * spread, muzzle + axis * 4.0 - side * 5.0
		])
		draw_colored_polygon(flare, Color(tint, flash))
		draw_circle(muzzle, 4.0 if sniper else 3.0, Color(1.0, 0.99, 0.90, flash), true, -1.0, true)
	var trace_fade := 1.0 - smoothstep(0.0, 117.0 if sniper else 83.0, float(elapsed - duration))
	if trace_fade > 0.0:
		var tracers := 1 if sniper else 3
		for index: int in tracers:
			var fraction := 1.0 if duration == 0 else clampf(float(elapsed - index * 16) / maxi(1, duration - index * 16), 0.0, 1.0)
			if fraction <= 0.0:
				continue
			# Parallel streaks converge on the one resolved contact.
			var path_start := muzzle + side * (0.0 if sniper else float(index - 1) * 7.0)
			var tail := path_start.lerp(target, maxf(0.0, fraction - (0.90 if sniper else 0.50)))
			var tip := path_start.lerp(target, fraction)
			draw_line(tail, tip, Color(shell, trace_fade * 0.65), 10.0 if sniper else 4.0, true)
			draw_line(tail, tip, Color(tint.lerp(Color.WHITE, 0.64), trace_fade), 3.1 if sniper else 1.8, true)
	if elapsed < duration or blocked:
		return
	var impact := clampf(float(elapsed - duration) / 205.0, 0.0, 1.0)
	var opacity := 1.0 - smoothstep(0.15, 1.0, impact)
	if opacity <= 0.0:
		return
	var impact_weight := 1.22 if sniper else 0.77
	for spark: int in 7:
		var outward := axis.rotated(float(spark - 3) * 0.48)
		var reach := (12.0 + impact * float(29 + spark % 3 * 9)) * impact_weight
		var end := target + outward * reach
		draw_line(end - outward * (8.0 + opacity * 13.0) * impact_weight, end, Color(tint, opacity), 3.0 if sniper else 2.0, true)
	draw_arc(target, (9.0 + impact * 22.0) * impact_weight, -0.3, TAU - 0.3, 22, Color(shell, opacity * 0.75), 2.4, true)


func _draw_gun_area_waves() -> void:
	var now := Time.get_ticks_msec()
	for wave: Dictionary in gun_area_waves:
		var elapsed := now - int(wave["start"])
		var footprint: Rect2i = wave["footprint"]
		var scatter: bool = wave["style"] == "scatter"
		var tint := Color("ffc078") if scatter else Color("ffa56c")
		var source := _world_position(wave["origin"]) + Vector3.UP * 0.64
		var flash := 1.0 - smoothstep(15.0, 90.0, float(elapsed))
		if flash > 0.0:
			var center := _screen_position(source)
			var flare := PackedVector2Array()
			for point: int in 12:
				var radius := 22.0 if point % 2 == 0 else 5.0
				flare.append(center + Vector2.from_angle(float(point) * TAU / 12.0) * radius)
			draw_colored_polygon(flare, Color(tint, flash * 0.85))
			draw_circle(center, 5.0, Color("fff1d0", flash), true, -1.0, true)
		if scatter and footprint.has_area():
			var origin: Vector2i = wave["origin"]
			var direction := signi(footprint.position.x - origin.x)
			var reach := absi(footprint.position.x - origin.x) if direction < 0 else footprint.end.x - 1 - origin.x
			var travel := clampf(float(elapsed) / SCATTER_STEP_MS, 0.0, float(reach))
			var opacity := 1.0 - smoothstep(float(reach * SCATTER_STEP_MS), float(reach * SCATTER_STEP_MS + 110), float(elapsed))
			for streak: int in 5:
				var spread := (float(streak) - 2.0) * 0.12
				var tip := source + Vector3(travel * direction, -0.13 * travel / reach, spread)
				var tail := source + Vector3(maxf(0.0, travel - 2.7) * direction, 0, spread * 0.55)
				_draw_gun_trace(_screen_position(tail), _screen_position(tip), tint, opacity, 2.0 + float(streak % 2))
		elif not scatter:
			var center := _world_position(wave["center"]) + Vector3.UP * 0.09
			var travel := clampf(float(elapsed) / SUPPRESS_FLIGHT_MS, 0.0, 1.0)
			var opacity := 1.0 - smoothstep(float(SUPPRESS_FLIGHT_MS), float(SUPPRESS_FLIGHT_MS + 100), float(elapsed))
			var launch := _screen_position(source)
			var landing := _screen_position(center)
			var tip := launch.lerp(landing, travel) + Vector2.UP * sin(travel * PI) * 29.0
			var tail_time := maxf(0.0, travel - 0.53)
			var tail := launch.lerp(landing, tail_time) + Vector2.UP * sin(tail_time * PI) * 29.0
			_draw_gun_trace(tail, tip, tint, opacity, 6.0)
		for y: int in range(footprint.position.y, footprint.end.y):
			for x: int in range(footprint.position.x, footprint.end.x):
				var cell := Vector2i(x, y)
				var age := float(elapsed - _gun_contact_delay(wave, cell)) / GUN_DUST_MS
				if age >= 0.0 and age < 1.0:
					_draw_gun_area_contact(cell, age, tint, scatter)


func _draw_gun_trace(tail: Vector2, tip: Vector2, tint: Color, opacity: float, width: float) -> void:
	if opacity > 0.0 and not tail.is_equal_approx(tip):
		draw_line(tail, tip, Color(tint, opacity * 0.55), width * 2.8, true)
		draw_line(tail, tip, Color("fff1d0", opacity), width, true)


func _draw_gun_area_contact(cell: Vector2i, age: float, tint: Color, scatter: bool) -> void:
	var ground := _world_position(cell) + Vector3.UP * 0.10
	var center := _screen_position(ground)
	var fade := 1.0 - smoothstep(0.16, 1.0, age)
	var spread := 1.0 - pow(1.0 - age, 3.0)
	var ring := PackedVector2Array()
	for index: int in 17:
		var direction := Vector2.from_angle(float(index) * TAU / 16.0)
		var radius := lerpf(0.16, 0.47 if scatter else 0.70, spread)
		ring.append(_screen_position(ground + Vector3(direction.x * radius, 0, direction.y * radius)))
	draw_colored_polygon(ring, Color(tint, fade * (0.16 if scatter else 0.34)))
	draw_polyline(ring, Color(tint, fade * 0.74), 2.5 if scatter else 3.2, true)
	for shard: int in (4 if scatter else 6):
		var direction := Vector2.from_angle(0.21 + float(shard) * TAU / 6.0 + float(posmod(cell.x * 3 + cell.y, 5)) * 0.17)
		var tip := center + direction * (7.0 + spread * (13.0 + shard % 3 * 5.0)) + Vector2.UP * sin(age * PI) * 15.0
		var tail := tip - direction * (5.0 + fade * 7.0) + Vector2.DOWN * 4.0
		draw_line(tail, tip, Color(tint.lightened(0.35), fade), 2.2, true)


func _draw_shockwaves() -> void:
	var now := Time.get_ticks_msec()
	for wave: Dictionary in shockwaves:
		var elapsed := float(now - int(wave["start"]))
		var origin_cell: Vector2i = wave["origin"]
		var bounds: Rect2i = wave["bounds"]
		var reach := int(wave["range"])
		var footprint := Rect2i(origin_cell - Vector2i.ONE * reach, Vector2i.ONE * (2 * reach + 1)).intersection(bounds)
		for z: int in range(footprint.position.y, footprint.end.y):
			for x: int in range(footprint.position.x, footprint.end.x):
				var cell := Vector2i(x, z)
				var delta := cell - origin_cell
				var age := (elapsed - _shockwave_front_ms(wave, cell)) / SHOCKWAVE_TILE_MS
				if age < 0.0 or age >= 1.0:
					continue
				var ground := _world_position(cell) + Vector3(0, 0.12, 0)
				var direction := Vector3(delta.x, 0, delta.y).normalized()
				_draw_shockwave_tile(ground, direction, age, x * 13 + z * 29)


func _draw_shockwave_tile(ground: Vector3, direction: Vector3, age: float, variation: int) -> void:
	var opacity := 1.0 - smoothstep(0.10, 1.0, age)
	var floor_patch := PackedVector2Array()
	for corner: Vector3 in [Vector3(-0.48, 0, -0.48), Vector3(0.48, 0, -0.48), Vector3(0.48, 0, 0.48), Vector3(-0.48, 0, 0.48)]:
		floor_patch.append(_screen_position(ground + corner))
	draw_colored_polygon(floor_patch, Color(0.97, 0.56, 0.22, opacity * 0.33))
	var side := direction.cross(Vector3.UP)
	if direction.is_zero_approx():
		direction = Vector3.RIGHT
		side = Vector3.FORWARD
	var crest := ground + direction * lerpf(-0.42, 0.45, age)
	var ridge := PackedVector2Array([
		_screen_position(crest - side * 0.43),
		_screen_position(crest - side * 0.17 + Vector3.UP * 0.34),
		_screen_position(crest + side * 0.22 + Vector3.UP * 0.19),
		_screen_position(crest + side * 0.44)
	])
	draw_colored_polygon(ridge, Color(0.53, 0.28, 0.17, opacity * 0.72))
	draw_polyline(ridge, Color(1.0, 0.86, 0.62, opacity * 0.92), 2.5, true)
	for index: int in 2:
		var spread := float(posmod(variation + index * 11, 19)) / 18.0
		var drift := direction * (0.20 + age * 0.34) + side * (spread - 0.5) * 0.48
		var lift := sin(age * PI) * (0.55 + spread * 0.56)
		var chip := _screen_position(ground + drift + Vector3.UP * lift)
		var point := Vector2(3.5 + spread * 2.5, 0).rotated(age * 3.0 + spread * TAU)
		draw_colored_polygon(PackedVector2Array([chip + point, chip + point.orthogonal() * 0.7, chip - point, chip - point.orthogonal() * 0.4]), Color(1.0, 0.75, 0.47, opacity))


func _draw_knockback_trails() -> void:
	var now := Time.get_ticks_msec()
	for trail: Dictionary in knockback_trails:
		var elapsed := float(now - int(trail["start"])) - KNOCKBACK_PAUSE * 1000.0
		if elapsed < 0.0:
			continue
		var travel := clampf(elapsed / (KNOCKBACK_TRAVEL * 1000.0), 0.0, 1.0)
		if travel < 0.01:
			continue
		var opacity := smoothstep(0.0, 0.15, travel) * (1.0 - smoothstep(160.0, KNOCKBACK_TRAIL_MS - KNOCKBACK_PAUSE * 1000.0, elapsed))
		var origin: Vector3 = trail["from"]
		var destination: Vector3 = trail["to"]
		var lift := Vector3.UP * 0.19
		var start := _screen_position(origin + lift)
		var tip := _screen_position(origin.lerp(destination, 1.0 - pow(1.0 - travel, 4.0)) + lift)
		var side := (tip - start).normalized().orthogonal()
		draw_colored_polygon(PackedVector2Array([start + side * 10.0, tip, start - side * 10.0]), Color(1.0, 0.54, 0.24, opacity * 0.50))
		for offset: float in [-7.0, 0.0, 7.0]:
			draw_line(start + side * offset, tip + side * offset * 0.35, Color(1.0, 0.86, 0.65, opacity), 2.6, true)


func _draw_defense_effects() -> void:
	if reduced_motion:
		return
	var now := Time.get_ticks_msec()
	for effect: Dictionary in feedback:
		var countered: bool = effect["type"] == "action_canceled"
		if not countered and (int(effect["amount"]) != 0 or int(effect["armor_blocked"]) == 0):
			continue
		var age := float(now - int(effect["start"])) / DEFENSE_IMPACT_MS
		if age >= 1.0:
			continue
		var opacity := 1.0 - smoothstep(0.40, 1.0, age)
		var center := _screen_position(_world_position(effect["position"]) + Vector3(0, 0.75, 0))
		var toward_source := Vector2.LEFT
		if effect.has("source_position"):
			var source := _screen_position(_world_position(effect["source_position"]) + Vector3(0, 0.75, 0))
			toward_source = (source - center).normalized()
		if countered:
			_draw_counter_burst(center, toward_source, age, opacity)
			continue
		_draw_armor_break(center + toward_source * 18.0, toward_source, age, opacity)


func _draw_counter_burst(center: Vector2, toward_source: Vector2, age: float, opacity: float) -> void:
	var collapse := smoothstep(0.0, 0.48, age)
	var radius := lerpf(47.0, 9.0, collapse)
	draw_circle(center, lerpf(30.0, 17.0, collapse), Color(0.10, 0.065, 0.16, opacity * 0.76), true, -1.0, true)
	for ray: int in 6:
		var outward := Vector2.from_angle(PI * 0.19 + TAU * float(ray) / 6.0)
		var wing := outward.orthogonal() * (7.0 - collapse * 3.0)
		var tip := center + outward * radius
		var tail := tip + outward * (21.0 - collapse * 10.0)
		draw_colored_polygon(PackedVector2Array([tip, tail + wing, tail, tail - wing]), Color(0.78, 0.62, 1.0, opacity * (1.0 - collapse * 0.70)))
	if age < 0.36:
		var start := center + toward_source * lerpf(76.0, 20.0, collapse)
		var stop := center + toward_source * 17.0
		draw_line(start, stop, Color(0.95, 0.85, 1.0, opacity), 5.0, true)
	var mark := lerpf(8.0, 15.0, smoothstep(0.08, 0.38, age))
	for direction: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(center - direction * mark, center + direction * mark, Color(0.43, 0.24, 0.63, opacity), 10.0, true)
		draw_line(center - direction * mark, center + direction * mark, Color(0.98, 0.91, 1.0, opacity), 4.5, true)


func _draw_armor_break(center: Vector2, toward_source: Vector2, age: float, opacity: float) -> void:
	var split := smoothstep(0.12, 0.95, age)
	var ink := Color(1.0, 0.90, 0.66, opacity)
	for side: float in [-1.0, 1.0]:
		var offset := Vector2(side * (2.0 + split * 26.0), split * split * 16.0)
		var shell := PackedVector2Array()
		for vertex: Vector2 in [Vector2(0, -26), Vector2(side * 22, -18), Vector2(side * 18, 12), Vector2(0, 28), Vector2(side * 3, 8), Vector2(side * -2, -3)]:
			shell.append(center + offset + vertex.rotated(side * split * 0.47))
		draw_colored_polygon(shell, Color(0.26, 0.31, 0.37, opacity * 0.96))
		var bevel := PackedVector2Array([shell[0], shell[1], shell[2], shell[5]])
		draw_colored_polygon(bevel, Color(0.91, 0.81, 0.60, opacity * (0.85 - split * 0.48)))
		shell.append(shell[0])
		draw_polyline(shell, ink, 3.1, true)
	for ray: int in 9:
		var spread := float(ray - 4) * 0.37
		var outward := toward_source.rotated(spread)
		var tip := center + outward * (29.0 + split * float(33 + ray % 3 * 7))
		draw_line(tip - outward * (9.0 + opacity * 12.0), tip, ink, 2.2, true)


func _draw_fire_waves() -> void:
	var now := Time.get_ticks_msec()
	for wave: Dictionary in fire_waves:
		var origin: Vector2i = wave["origin"]
		for cell: Vector2i in wave["cells"]:
			var age := float(now - int(wave["start"]) - _fire_distance(origin, cell) * FIRE_WAVE_STEP_MS) / FIRE_WAVE_LINGER_MS
			if age < 0.0 or age >= 1.0:
				continue
			var direction := Vector2i(signi(cell.x - origin.x), signi(cell.y - origin.y))
			_draw_fire_tile(cell, direction, age)


func _draw_fire_tile(cell: Vector2i, direction: Vector2i, age: float) -> void:
	var base := _world_position(cell) + Vector3(0.0, 0.08, 0.0)
	var center := _screen_position(base)
	var step := _screen_position(base + Vector3(direction.x, 0.0, direction.y)) - center
	var lift := _screen_position(base + Vector3(0, 1, 0)) - center
	var axis := step.normalized()
	var opacity := smoothstep(0.0, 0.09, age) * (1.0 - smoothstep(0.38, 1.0, age))
	var floor_glow := PackedVector2Array()
	for corner: Vector3 in [Vector3(-0.49, 0, -0.46), Vector3(0.49, 0, -0.46), Vector3(0.49, 0, 0.46), Vector3(-0.49, 0, 0.46)]:
		floor_glow.append(_screen_position(base + corner))
	draw_colored_polygon(floor_glow, Color(0.98, 0.24, 0.06, opacity * 0.46))
	for layer: int in 3:
		var phase := age * 10.0 + float(cell.x * 3 + cell.y * 11 + layer * 5)
		var height := (0.69 + 0.22 * sin(phase)) * (1.0 - age * 0.62)
		var width := step.length() * (0.43 - 0.08 * layer)
		var anchor := center - step * (0.22 - 0.14 * layer)
		var rise := (lift + 0.54 * step) * height * (1.2 - layer * 0.22)
		var edge := rise.normalized().orthogonal() * width
		var flame := PackedVector2Array([
			anchor - edge,
			anchor - edge * 0.61 + rise * 0.47,
			anchor + rise + edge * (0.23 + 0.22 * sin(phase)),
			anchor + edge * 0.42 + rise * 0.32,
			anchor + edge
		])
		var color: Color = [Color("bd3214"), Color("ff761f"), Color("ffda72")][layer]
		color.a = opacity * (0.75 + layer * 0.09)
		draw_colored_polygon(flame, color)
	for spark: int in 3:
		var spread := float(posmod(cell.x * 17 + cell.y * 9 + spark * 13, 19)) / 19.0
		var ember := center + step * (age * (0.22 + spread) - 0.35) + lift * (0.28 + age * (0.65 + spread))
		draw_line(ember - axis * (2.0 + spread * 4.0), ember, Color(1.0, 0.69 + spread * 0.22, 0.28, opacity), 1.5, true)


func _draw_storm_feedback() -> void:
	var now := Time.get_ticks_msec()
	for item: Dictionary in storm_feedback:
		if not item.has("impact_time"):
			continue
		var player_id := int(item.get("player_id", -1))
		if not player_nodes.has(player_id):
			continue
		var position: Vector3 = item["position"]
		var cloud := _screen_position(position + Vector3(0, 2.18, 0))
		var contact := _screen_position(position + Vector3(0, 0.54, 0))
		var feet := _screen_position(position + Vector3(0, 0.1, 0))
		var impact_age := float(now - int(item["impact_time"])) / 1000.0
		var bolt_alpha := clampf(1.0 - impact_age / 0.145, 0.0, 1.0)
		if bolt_alpha > 0.0:
			var top := cloud + Vector2(5, -36)
			var joint := top.lerp(contact, 0.43) + Vector2(-17, 0)
			var bolt := PackedVector2Array([top, joint, top.lerp(contact, 0.67) + Vector2(11, -4), contact])
			draw_polyline(bolt, Color(0.35, 0.66, 1.0, bolt_alpha * 0.36), 11.0, true)
			draw_polyline(bolt, Color(0.93, 0.97, 1.0, bolt_alpha), 4.5, true)
			draw_polyline(PackedVector2Array([joint, joint + Vector2(-19, 7), joint + Vector2(-25, 23)]), Color(0.63, 0.83, 1.0, bolt_alpha * 0.9), 2.0, true)
		var ring_alpha := clampf(1.0 - impact_age / 0.40, 0.0, 1.0)
		if ring_alpha > 0.0:
			draw_circle(feet, 12.0 + impact_age * 100.0, Color(0.70, 0.90, 1.0, ring_alpha * 0.53), false, 2.0)
			for ray: int in 8:
				var direction := Vector2.from_angle(float(ray) * TAU / 8.0 + 0.19)
				var distance := 12.0 + impact_age * 116.0
				draw_line(feet + direction * distance, feet + direction * (distance + 16.0 * ring_alpha), Color(0.94, 0.96, 1.0, ring_alpha), 2.0, true)


func _spawn_skeleton_flash(player_id: int) -> void:
	if reduced_motion or not player_nodes.has(player_id):
		return
	var flash_data := {"player_id": player_id, "start": Time.get_ticks_msec(), "segments": [], "head": Vector2.ZERO}
	queue_redraw()
	if player_models.has(player_id):
		var model := player_models[player_id] as Node3D
		var skeleton: Skeleton3D = _find_model_skeleton(model)
		if skeleton != null:
			var cached_segments: Array[Array] = []
			var actor_center := _screen_position((player_nodes[player_id] as Node3D).position + Vector3(0, 0.58, 0))
			for bone_id: int in skeleton.get_bone_count():
				var parent_id := skeleton.get_bone_parent(bone_id)
				var bone_name := String(skeleton.get_bone_name(bone_id)).to_lower()
				var is_body_bone := bone_name in ["hips", "spine", "chest", "head", "upperarm.l", "upperarm.r", "lowerarm.l", "lowerarm.r", "upperleg.l", "upperleg.r", "lowerleg.l", "lowerleg.r", "foot.l", "foot.r"]
				if parent_id < 0 or not is_body_bone:
					continue
				var parent_name := String(skeleton.get_bone_name(parent_id)).to_lower()
				if parent_name == "root" or parent_name.contains("ik") or parent_name.contains("control") or parent_name.contains("slot"):
					continue
				var bone_position := _bone_screen_position(skeleton, bone_id)
				var parent_position := _bone_screen_position(skeleton, parent_id)
				if bone_position.distance_to(parent_position) >= 2.0 and bone_position.distance_to(actor_center) < 72.0 and parent_position.distance_to(actor_center) < 72.0:
					cached_segments.append([parent_position, bone_position])
			flash_data["segments"] = cached_segments
			for joint: String in ["head", "chest", "hips"]:
				var joint_id := skeleton.find_bone(joint)
				if joint_id >= 0:
					flash_data[joint] = _bone_screen_position(skeleton, joint_id)
			# The cached 2D skeleton remains visible even while the original model is hidden.
			model.visible = false
			get_tree().create_timer(STORM_SKELETON_HOLD).timeout.connect(_restore_model_after_skeleton.bind(model))
		skeleton_feedback.append(flash_data)
	queue_redraw()


func _draw_skeleton_feedback() -> void:
	var now := Time.get_ticks_msec()
	for item: Dictionary in skeleton_feedback:
		var age := float(now - int(item.get("start", now))) / 1000.0
		var player_id := int(item.get("player_id", -1))
		if not player_nodes.has(player_id) or age > STORM_SKELETON_HOLD:
			continue
		var fade := 1.0 - smoothstep(0.11, STORM_SKELETON_HOLD, age)
		var center := _screen_position((player_nodes[player_id] as Node3D).position + Vector3(0, 0.58, 0))
		var glow := Color(0.72, 0.88, 1.0, 0.12 * fade)
		var bone := Color(1.0, 0.99, 0.91, 0.98 * fade)
		var cached_segments: Array = item.get("segments", []) as Array
		if not cached_segments.is_empty():
			for segment: Array in cached_segments:
				draw_line(segment[0] as Vector2, segment[1] as Vector2, glow, 5.0, true)
				draw_line(segment[0] as Vector2, segment[1] as Vector2, bone, 2.8, true)
			var head_position: Vector2 = item.get("head", Vector2.ZERO) as Vector2
			if head_position != Vector2.ZERO:
				var skull := head_position - Vector2(0.0, 3.0)
				draw_circle(skull, 9.0, glow, true, -1.0, true)
				draw_circle(skull, 6.5, bone, true, -1.0, true)
				draw_rect(Rect2(skull + Vector2(-3.5, 3.0), Vector2(7.0, 5.0)), bone)
				for eye_x: float in [-2.6, 2.6]:
					draw_circle(skull + Vector2(eye_x, 0), 1.6, Color(0.10, 0.09, 0.13, fade), true, -1.0, true)
			if item.has("chest") and item.has("hips"):
				var chest: Vector2 = item["chest"]
				var hips: Vector2 = item["hips"]
				var torso := hips - chest
				var across := torso.normalized().orthogonal()
				for rib: int in 3:
					var spine := chest + torso * (0.18 + float(rib) * 0.19)
					var span := across * (5.0 - float(rib) * 0.65)
					draw_polyline(PackedVector2Array([spine - span, spine - span * 0.65 + torso * 0.09, spine + torso * 0.12, spine + span * 0.65 + torso * 0.09, spine + span]), bone, 1.25, true)
			continue
		# Fallback for a future character asset without a Skeleton3D.
		draw_circle(center + Vector2(0, -24), 10.0, glow, false, 7.0)
		for segment: Array in _skeleton_segments(center):
			draw_line(segment[0] as Vector2, segment[1] as Vector2, glow, 7.0, true)
		draw_circle(center + Vector2(0, -24), 7.0, bone, false, 2.4)
		for segment: Array in _skeleton_segments(center):
			draw_line(segment[0] as Vector2, segment[1] as Vector2, bone, 2.1, true)


func _find_model_skeleton(model: Node3D) -> Skeleton3D:
	if model == null:
		return null
	for node: Node in model.find_children("*", "Skeleton3D", true, false):
		return node as Skeleton3D
	return null


func _bone_screen_position(skeleton: Skeleton3D, bone_id: int) -> Vector2:
	var world_pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone_id)
	return _screen_position(world_pose.origin)


func _skeleton_segments(center: Vector2) -> Array[Array]:
	return [
		[center + Vector2(0, -17), center + Vector2(0, 17)],
		[center + Vector2(-13, -10), center + Vector2(13, -10)],
		[center + Vector2(-11, -3), center + Vector2(11, -3)],
		[center + Vector2(-9, 5), center + Vector2(9, 5)],
		[center + Vector2(-9, 14), center + Vector2(9, 14)],
		[center + Vector2(-13, -9), center + Vector2(-22, 5)],
		[center + Vector2(-22, 5), center + Vector2(-25, 18)],
		[center + Vector2(13, -9), center + Vector2(22, 5)],
		[center + Vector2(22, 5), center + Vector2(25, 18)],
		[center + Vector2(-8, 16), center + Vector2(-13, 33)],
		[center + Vector2(-13, 33), center + Vector2(-18, 47)],
		[center + Vector2(8, 16), center + Vector2(13, 33)],
		[center + Vector2(13, 33), center + Vector2(18, 47)]
	]


func _cell_at(local_position: Vector2) -> Vector2i:
	if camera == null or scene_viewport == null or state == null or size.x <= 0.0 or size.y <= 0.0:
		return Vector2i(-1, -1)
	var viewport_position := local_position * Vector2(scene_viewport.size) / size
	for player_value: Variant in state.get("players") as Array:
		var player_state: Dictionary = player_value as Dictionary
		if not bool(player_state.get("alive", false)):
			continue
		var player_cell: Vector2i = player_state.get("position", Vector2i.ZERO) as Vector2i
		var figure_center := _world_position(player_cell) + Vector3(0, 0.54, 0)
		var player_screen := camera.unproject_position(figure_center)
		var flank := camera.unproject_position(figure_center + Vector3(0.43, 0, 0))
		var head := camera.unproject_position(figure_center + Vector3(0, 0.50, 0))
		var radius := Vector2(clampf(absf(flank.x - player_screen.x), 7.0, 18.0),
			clampf(absf(head.y - player_screen.y), 7.0, 18.0))
		if ((viewport_position - player_screen) / radius).length_squared() < 1.0:
			return player_cell
	var ray_origin: Vector3 = camera.project_ray_origin(viewport_position)
	var ray_direction: Vector3 = camera.project_ray_normal(viewport_position)
	if absf(ray_direction.y) < 0.001:
		return Vector2i(-1, -1)
	var distance: float = -ray_origin.y / ray_direction.y
	if distance < 0.0:
		return Vector2i(-1, -1)
	var hit: Vector3 = ray_origin + ray_direction * distance
	var cell := Vector2i(floori(hit.x + BOARD_HALF + 0.5), floori(hit.z + BOARD_HALF + 0.5))
	var grid_size: int = int(state.get("board_size"))
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_size or cell.y >= grid_size:
		return Vector2i(-1, -1)
	return cell


func _build_scene() -> void:
	scene_viewport = SubViewport.new()
	scene_viewport.size = Vector2i(640, 480)
	scene_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene_viewport.msaa_3d = Viewport.MSAA_2X
	scene_viewport.world_3d = World3D.new()
	add_child(scene_viewport)
	world_root = Node3D.new()
	scene_viewport.add_child(world_root)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("141210")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b8c1cc")
	environment.ambient_light_energy = 0.46
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.12
	environment.glow_enabled = true
	environment.glow_intensity = 0.24
	environment.glow_hdr_threshold = 1.18
	environment.glow_bloom = 0.0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		environment.ssao_enabled = true
		environment.ssao_radius = 0.52
		environment.ssao_intensity = 1.25
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world_root.add_child(world_environment)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if use_legacy_board_art else Camera3D.PROJECTION_PERSPECTIVE
	camera.size = 11.8
	camera.fov = 30.5
	world_root.add_child(camera)
	camera_home = CAMERA_POSITION if use_legacy_board_art else TABLE_CAMERA_POSITION
	camera.position = camera_home
	camera.look_at(Vector3.ZERO if use_legacy_board_art else Vector3(0.0, -0.18, 1.6))
	camera.current = true
	var key_light := DirectionalLight3D.new()
	world_root.add_child(key_light)
	key_light.position = Vector3(-8, 16, 7)
	key_light.look_at(Vector3.ZERO)
	key_light.light_color = Color("ffe9cb")
	key_light.light_energy = 1.35
	key_light.shadow_enabled = true
	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(7, 8, 4)
	fill_light.light_color = Color("9ab6bd")
	fill_light.light_energy = 0.83
	fill_light.omni_range = 24.0
	world_root.add_child(fill_light)
	var rim := DirectionalLight3D.new()
	world_root.add_child(rim)
	rim.position = Vector3(3, 4, -12)
	rim.look_at(Vector3.ZERO)
	rim.light_color = Color("ffd3a0")
	rim.light_energy = 0.58
	_build_materials()
	_build_table()


func _build_materials() -> void:
	if not use_legacy_board_art:
		for kind: String in BOARD_TILE_SCENES:
			var asset: Node = (BOARD_TILE_SCENES[kind] as PackedScene).instantiate()
			var node := asset as MeshInstance3D
			if node == null:
				node = asset.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			board_tile_meshes[kind] = node.mesh
			asset.free()
	for kind: String in ["normal", "wealth", "event", "trap", "collapsed"]:
		var color: Color = {
			"normal": Color("303033"), "wealth": Color("55472d"),
			"event": Color("574261"), "trap": Color("613737"),
			"collapsed": Color("13171c")
		}[kind]
		tile_materials[kind] = _material(color)
	for kind: String in ["wealth", "event", "trap"]:
		var marker_color: Color = {
			"wealth": Color(0.97, 0.68, 0.17, 0.18),
			"event": Color(0.75, 0.35, 0.68, 0.22),
			"trap": Color(0.93, 0.25, 0.22, 0.25)
		}[kind]
		marker_materials[kind] = _material(marker_color, true)
	for kind: String in ["aim", "range", "move", "path", "cursor", "hover", "dim"]:
		var color: Color = {
			"dim": Color(0.02, 0.025, 0.035, 0.38),
			"aim": Color(0.96, 0.36, 0.26, 0.38),
			"range": Color(0.91, 0.52, 0.42, 0.21),
			"move": Color(0.77, 0.24, 0.44, 0.31),
			"path": Color(0.38, 0.75, 0.54, 0.50),
			"cursor": Color(1.0, 0.85, 0.45, 0.62),
			"hover": Color(0.80, 0.88, 0.96, 0.28)
		}[kind]
		var material := _material(color, true)
		if kind in ["path", "cursor", "aim"]:
			material.emission_enabled = true
			material.emission = Color(color, 1.0)
			material.emission_energy_multiplier = 0.65
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		highlight_materials[kind] = material


func _build_table() -> void:
	var underframe := MeshInstance3D.new()
	var underframe_mesh := BoxMesh.new()
	underframe_mesh.size = Vector3(16.25, 0.18, 16.25)
	underframe.mesh = underframe_mesh
	underframe.position.y = -0.55
	underframe.material_override = _material(Color("10151a"), false, 0.25)
	world_root.add_child(underframe)
	var table := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(16.0, 0.42, 16.0)
	table.mesh = slab
	table.position.y = -0.30
	table.material_override = _material(Color("20272b") if use_legacy_board_art else Color("211d1a"), false, 0.18 if use_legacy_board_art else 0.0)
	world_root.add_child(table)
	var floor_body := StaticBody3D.new()
	floor_body.position.y = -0.07
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(15.2, 0.20, 15.2)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	world_root.add_child(floor_body)
	if use_legacy_board_art:
		_build_legacy_rail()
	else:
		_build_tablecloth()
		var walnut: Dictionary = {}
		for edge: int in 4:
			var rail := BOARD_RAIL.instantiate() as Node3D
			rail.rotation.y = edge * PI * 0.5
			rail.position = rail.basis * Vector3(0, 0, 7.81)
			world_root.add_child(rail)
			for mesh: MeshInstance3D in rail.find_children("*", "MeshInstance3D", true, false):
				for surface: int in mesh.mesh.get_surface_count():
					var source := mesh.get_active_material(surface) as StandardMaterial3D
					if source == null or not source.resource_name.begins_with("Walnut"):
						continue
					if not walnut.has(source.resource_name):
						var textured := source.duplicate() as StandardMaterial3D
						textured.albedo_color = Color("67594b") if source.resource_name == "Walnut | rail" else Color("463c33")
						textured.albedo_texture = BOARD_WALNUT
						walnut[source.resource_name] = textured
					mesh.set_surface_override_material(surface, walnut[source.resource_name])
			var corner := BOARD_CORNER.instantiate() as Node3D
			corner.rotation.y = edge * PI * 0.5
			corner.position = corner.basis * Vector3(7.82, 0, 7.82)
			world_root.add_child(corner)
	for y: int in 15:
		for x: int in 15:
			_build_tile(Vector2i(x, y))


func _build_tablecloth() -> void:
	var cloth := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 70)
	cloth.mesh = plane
	cloth.position.y = -0.66
	var velvet := ShaderMaterial.new()
	velvet.shader = BOARD_CLOTH_SHADER
	velvet.set_shader_parameter("weave", BOARD_VELVET)
	cloth.material_override = velvet
	world_root.add_child(cloth)


func _build_legacy_rail() -> void:
	var rail_material := _material(Color("343c3f"), false, 0.62)
	rail_material.roughness = 0.56
	var inlay_material := _material(Color("947b58"), false, 0.66)
	inlay_material.roughness = 0.44
	for edge: int in 4:
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(16.1, 0.24, 0.27) if edge < 2 else Vector3(0.27, 0.24, 16.1)
		rail.mesh = rail_mesh
		rail.position = [Vector3(0, 0.01, -7.88), Vector3(0, 0.01, 7.88), Vector3(-7.88, 0.01, 0), Vector3(7.88, 0.01, 0)][edge]
		rail.material_override = rail_material
		world_root.add_child(rail)
		var inlay := MeshInstance3D.new()
		var inlay_mesh := BoxMesh.new()
		inlay_mesh.size = Vector3(15.75, 0.012, 0.035) if edge < 2 else Vector3(0.035, 0.012, 15.75)
		inlay.mesh = inlay_mesh
		inlay.position = rail.position + Vector3(0, 0.128, 0)
		inlay.material_override = inlay_material
		world_root.add_child(inlay)
	for x: int in [-8, 8]:
		for z: int in [-8, 8]:
			var corner: Node3D = COLUMN_SCENE.instantiate() as Node3D
			corner.position = Vector3(float(x), -0.07, float(z))
			corner.scale = Vector3.ONE * 0.92
			_tint_floor(corner)
			world_root.add_child(corner)


func _build_tile(cell: Vector2i) -> void:
	var key: String = _cell_key(cell)
	var holder := Node3D.new()
	holder.position = _world_position(cell)
	world_root.add_child(holder)
	var base := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.98, 0.14, 0.98)
	base.mesh = box
	base.position.y = -0.08
	base.material_override = tile_materials["normal"] as Material
	holder.add_child(base)
	var floor: Node3D
	if use_legacy_board_art:
		var floor_scene: PackedScene = FLOOR_SCENE
		var variation: int = (cell.x * 13 + cell.y * 29) % 19
		if variation == 0:
			floor_scene = FLOOR_DECORATED_SCENE
		elif variation == 3:
			floor_scene = FLOOR_BROKEN_A_SCENE
		elif variation == 7:
			floor_scene = FLOOR_BROKEN_B_SCENE
		floor = floor_scene.instantiate() as Node3D
		floor.scale = Vector3(0.495, 0.50, 0.495)
		floor.position.y = 0.005
		_tint_floor(floor)
	else:
		var slate_tile := MeshInstance3D.new()
		slate_tile.mesh = board_tile_meshes["normal"] as Mesh
		floor = slate_tile
		base.hide()
	holder.add_child(floor)
	var marker := MeshInstance3D.new()
	var marker_plane := PlaneMesh.new()
	marker_plane.size = Vector2(0.86, 0.86)
	marker.mesh = marker_plane
	marker.position.y = 0.048
	marker.visible = false
	holder.add_child(marker)
	var overlay := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.94, 0.94)
	overlay.mesh = plane
	overlay.position.y = 0.052
	overlay.visible = false
	holder.add_child(overlay)
	tile_nodes[key] = {"holder": holder, "base": base, "floor": floor, "marker": marker, "kind": ""}
	tile_overlays[key] = overlay


func _sync_state() -> void:
	if state == null or world_root == null:
		return
	if built_state != state:
		for player_node: Variant in player_nodes.values():
			(player_node as Node3D).queue_free()
		player_nodes.clear()
		player_models.clear()
		hit_times.clear()
		target_rings.clear()
		built_state = state
	for player_value: Variant in state.get("players") as Array:
		var player_state: Dictionary = player_value as Dictionary
		var player_id: int = int(player_state.get("id", -1))
		if not player_nodes.has(player_id):
			_build_player(player_state)
		var actor: Node3D = player_nodes[player_id] as Node3D
		var destination: Vector3 = _world_position(player_state.get("position", Vector2i.ZERO) as Vector2i)
		if actor.has_meta("knockback_destination"):
			if actor.get_meta("knockback_destination") == destination and not reduced_motion:
				continue
			(actor.get_meta("position_tween") as Tween).kill()
			actor.remove_meta("knockback_destination")
		actor.visible = bool(player_state.get("alive", false))
		if actor.position != destination:
			if actor.has_meta("position_tween"):
				(actor.get_meta("position_tween") as Tween).kill()
			if reduced_motion or actor.position == Vector3.ZERO and not actor.has_meta("placed"):
				actor.position = destination
			else:
				var movement_tween := create_tween()
				movement_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
				movement_tween.tween_property(actor, "position", destination, 0.22)
				actor.set_meta("position_tween", movement_tween)
		actor.set_meta("placed", true)
	var occupied: Array[Vector2i] = []
	for player_value: Variant in state.get("players") as Array:
		var player_state: Dictionary = player_value as Dictionary
		if bool(player_state.get("alive", false)):
			occupied.append(player_state.get("position", Vector2i.ZERO) as Vector2i)
	for y: int in 15:
		for x: int in 15:
			var cell := Vector2i(x, y)
			var key: String = _cell_key(cell)
			var kind: String = String(state.call("tile_kind", cell))
			var tile: Dictionary = tile_nodes[key] as Dictionary
			if String(tile.get("kind", "")) != kind:
				var sink := kind == "collapsed" and collapse_tiles_pending and String(tile.get("kind", "")) not in ["", "collapsed"]
				var holder := tile["holder"] as Node3D
				if kind != "collapsed":
					holder.position.y = 0.0
					holder.show()
				var floor := tile["floor"] as Node3D
				floor.visible = kind != "collapsed" or sink
				if use_legacy_board_art:
					var base := tile["base"] as MeshInstance3D
					base.material_override = tile_materials[kind] as Material
					base.visible = floor.visible
				elif kind != "collapsed":
					(floor as MeshInstance3D).mesh = board_tile_meshes.get(kind, board_tile_meshes["normal"]) as Mesh
				var marker := tile["marker"] as MeshInstance3D
				marker.visible = marker_materials.has(kind) if use_legacy_board_art else kind == "wealth"
				if marker.visible:
					marker.material_override = marker_materials[kind] as Material
				_update_prop(key, kind, holder)
				if sink:
					var sinking := holder.create_tween()
					sinking.tween_property(holder, "position:y", -0.9, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					sinking.tween_callback(holder.hide)
				tile["kind"] = kind
				tile_nodes[key] = tile
			if tile_props.has(key):
				(tile_props[key] as Node3D).visible = not occupied.has(cell)
	collapse_tiles_pending = false
	_refresh_highlights()
	queue_redraw()


func _update_prop(key: String, kind: String, holder: Node3D) -> void:
	if tile_props.has(key):
		(tile_props[key] as Node3D).queue_free()
		tile_props.erase(key)
	if not use_legacy_board_art and kind in ["event", "trap"]:
		return
	var scene: PackedScene = null
	match kind:
		"wealth": scene = COIN_SCENE
		"event": scene = CHEST_SCENE
		"trap": scene = TRAP_SCENE
	if scene == null:
		return
	var prop: Node3D = scene.instantiate() as Node3D
	prop.position.y = 0.045
	prop.scale = Vector3.ONE * {"wealth": 0.47, "event": 0.30, "trap": 0.22}[kind]
	if kind == "trap":
		_tint_floor(prop)
	holder.add_child(prop)
	tile_props[key] = prop


func _finish_miniature(model: Node3D, tint: Color) -> void:
	# Imported meshes share an atlas. Override individual surfaces, never the source resource.
	var flash := _material(Color(1, 1, 1, 0), true)
	var surfaces: Array[MeshInstance3D] = []
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		surfaces.append(part)
		var fabric := "Cape" in part.name or "Hood" in part.name or "Cloak" in part.name
		for index: int in part.mesh.get_surface_count():
			var source := part.get_active_material(index) as StandardMaterial3D
			if source == null:
				continue
			var paint := source.duplicate() as StandardMaterial3D
			paint.albedo_color *= tint if fabric else tint.lerp(Color.WHITE, 0.18)
			paint.roughness = 0.84 if fabric else 0.29 + tint.b * 0.2
			paint.metallic = 0.0 if fabric else 0.12 + tint.r * 0.18
			if part.mesh.get_surface_count() == 1:
				part.material_override = paint
			else:
				part.set_surface_override_material(index, paint)
	model.set_meta("parts", surfaces)
	model.set_meta("flash", flash)


func _add_base_detail(actor: Node3D, seat: int) -> void:
	var shadow := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.height = 0.004
	disk.top_radius = 0.49
	disk.bottom_radius = 0.49
	shadow.mesh = disk
	shadow.position.y = 0.06
	shadow.material_override = _material(Color(0, 0, 0, 0.42), true)
	actor.add_child(shadow)
	var rim := MeshInstance3D.new()
	var bevel := TorusMesh.new()
	bevel.inner_radius = 0.365
	bevel.outer_radius = 0.426
	rim.mesh = bevel
	rim.position.y = 0.134
	var enamel := _material(PLAYER_COLORS[seat], false, 0.42)
	enamel.emission_enabled = true
	enamel.emission = PLAYER_COLORS[seat]
	enamel.emission_energy_multiplier = 0.72
	rim.material_override = enamel
	actor.add_child(rim)
	var dial := Node3D.new()
	dial.name = "TurnDial"
	actor.add_child(dial)
	var inlay := _material(Color("fff0cc"), true)
	for i: int in 8:
		var rune := MeshInstance3D.new()
		var mark := BoxMesh.new()
		mark.size = Vector3(0.06, 0.018, 0.14 if i % 2 == 0 else 0.07)
		rune.mesh = mark
		rune.rotation.y = TAU * i / 8.0
		rune.position = Vector3(0, 0.14, 0.49).rotated(Vector3.UP, rune.rotation.y)
		rune.material_override = inlay
		dial.add_child(rune)


func _update_miniatures(now: int) -> void:
	if state == null:
		return
	for seat: int in player_models:
		var model: Node3D = player_models[seat]
		var dial: Node3D = player_nodes[seat].get_node("TurnDial")
		dial.visible = seat == state.get("active_player_index") and not state.get("finished")
		var time := 0.0 if reduced_motion else now * 0.001
		dial.rotation.y = time * 0.48
		var ring: Node3D = target_rings[seat]
		ring.scale = Vector3.ONE * (1.0 + 0.055 * sin(time * 5.0))
		var age := now - int(hit_times.get(seat, now - 500))
		var recoil := 0.0
		if age < 230:
			var phase := clampf((age - 50.0) / 180.0, 0.0, 1.0)
			recoil = cos(phase * 5.2) * pow(1.0 - phase, 2.0)
		var flash := model.get_meta("flash") as StandardMaterial3D
		var alpha := 0.74 * clampf(1.0 - age / 100.0, 0.0, 1.0)
		if (flash.albedo_color.a > 0) != (alpha > 0):
			for part: MeshInstance3D in model.get_meta("parts"):
				part.material_overlay = flash if alpha > 0 else null
		flash.albedo_color = Color(1, 1, 1, alpha)
		var breath := 0.018 * sin(time * 2.8) if dial.visible else 0.0
		model.scale = ACTOR_SCALE * Vector3(1 + recoil * 0.10, 1 + breath - recoil * 0.16, 1 + recoil * 0.08)
		model.rotation.x = -0.22 * recoil


func _build_player(player_state: Dictionary) -> void:
	var player_id: int = int(player_state.get("id", -1))
	var actor := Node3D.new()
	actor.name = "Player%d" % player_id
	world_root.add_child(actor)
	var pedestal := MeshInstance3D.new()
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.top_radius = 0.41
	pedestal_mesh.bottom_radius = 0.44
	pedestal_mesh.height = 0.12
	pedestal.mesh = pedestal_mesh
	pedestal.position.y = 0.08
	pedestal.material_override = _material(Color("332f30"), false, 0.55)
	actor.add_child(pedestal)
	_add_base_detail(actor, player_id)
	var character_id: String = String(player_state.get("character_id", "q"))
	var model_scene: PackedScene = CHARACTER_SCENES.get(character_id, CHARACTER_SCENES["q"]) as PackedScene
	var model: Node3D = model_scene.instantiate() as Node3D
	model.scale = Vector3.ONE * ACTOR_SCALE
	model.position.y = 0.14
	_finish_miniature(model, ENAMEL.get(character_id, Color.WHITE))
	actor.add_child(model)
	var target_ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.46
	ring_mesh.outer_radius = 0.52
	target_ring.mesh = ring_mesh
	target_ring.position.y = 0.15
	target_ring.material_override = _material(Color("ff8972"), true)
	target_ring.visible = false
	actor.add_child(target_ring)
	player_nodes[player_id] = actor
	player_models[player_id] = model
	target_rings[player_id] = target_ring
	_play_actor_animation(player_id, "Idle")


func _refresh_highlights() -> void:
	if state == null or tile_overlays.is_empty():
		return
	for y: int in 15:
		for x: int in 15:
			var cell := Vector2i(x, y)
			var key: String = _cell_key(cell)
			var overlay: MeshInstance3D = tile_overlays[key] as MeshInstance3D
			var kind: String = String((tile_nodes[key] as Dictionary).get("kind", ""))
			overlay.visible = kind != "collapsed" and (move_commands.has(key) or move_path_cells.has(cell) or not range_cells.is_empty() or aim_cells.has(cell) or hovered_cell == cell or has_focus() and keyboard_cell == cell)
			if not overlay.visible:
				continue
			var highlight := "range" if range_cells.has(cell) else "dim"
			if not target_ids.is_empty() and range_cells.size() >= 100:
				highlight = "dim"
				for seat: int in target_ids:
					if state.players[seat].position == cell:
						highlight = "aim"
						break
			if move_commands.has(key) and range_cells.is_empty(): highlight = "move"
			if aim_cells.has(cell): highlight = "aim"
			if move_path_cells.has(cell): highlight = "path"
			if hovered_cell == cell: highlight = "hover"
			if has_focus() and keyboard_cell == cell: highlight = "cursor"
			overlay.material_override = highlight_materials[highlight] as Material
	for player_id: int in target_rings:
		(target_rings[player_id] as MeshInstance3D).visible = target_ids.has(player_id)
	queue_redraw()


func _draw_player_labels() -> Array[Rect2]:
	var placed_labels: Array[Rect2] = []
	var active_id := int(state.get("active_player_index")) if not bool(state.get("finished")) else -1
	for player_value: Variant in state.get("players") as Array:
		var player_state: Dictionary = player_value as Dictionary
		if not bool(player_state.get("alive", false)):
			continue
		var player_id: int = int(player_state.get("id", -1))
		if not player_nodes.has(player_id):
			continue
		var anchor: Vector2 = _screen_position((player_nodes[player_id] as Node3D).position + Vector3(0, 1.04, 0))
		var name: String = LocalizationScript.text(String(player_state.get("name", "?")))
		var health: int = int(player_state.get("health", 0))
		var label: String = "%s  %d" % [name, health]
		var font_size := 15
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 12.0
		var actor_position: Vector3 = (player_nodes[player_id] as Node3D).position
		var foot: Vector2 = _screen_position(actor_position)
		var candidates: Array[Rect2] = [
			Rect2(anchor - Vector2(width * 0.5, 23.0), Vector2(width, 22.0)),
			Rect2(foot + Vector2(-width * 0.5, 5.0), Vector2(width, 22.0)),
			Rect2(anchor - Vector2(width + 10.0, 23.0), Vector2(width, 22.0)),
			Rect2(anchor + Vector2(10.0, -23.0), Vector2(width, 22.0))
		]
		var rect: Rect2 = candidates[0]
		for candidate: Rect2 in candidates:
			if candidate.position.x < 0.0 or candidate.position.y < 0.0 or candidate.end.x > size.x or candidate.end.y > size.y:
				continue
			var intersects := false
			for placed: Rect2 in placed_labels:
				if candidate.grow(3.0).intersects(placed):
					intersects = true
					break
			if not intersects:
				rect = candidate
				break
		placed_labels.append(rect)
		var is_acting := player_id == active_id
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("191c22")
		plate.border_color = Color("f2cd73") if is_acting else PLAYER_COLORS[player_id % PLAYER_COLORS.size()]
		plate.set_corner_radius_all(4)
		plate.set_border_width_all(1)
		draw_style_box(plate, rect)
		var life := clampf(float(health) / maxi(1, int(player_state["max_health"])), 0, 1)
		var meter := Rect2(rect.position + Vector2(5, 18), Vector2(width - 10, 2))
		draw_rect(meter, Color("563436"))
		meter.size.x *= life
		draw_rect(meter, Color("ed746c") if life <= 0.33 else Color("86d1b1"))
		if is_acting and rect.end.y + 5.0 <= size.y:
			var center := Vector2(rect.get_center().x, rect.end.y)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4, 0), center + Vector2(4, 0), center + Vector2(0, 5)]), Color("f2cd73"))
		draw_string(font, rect.position + Vector2(6, 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("f5f2e9"))
	return placed_labels


func _draw_impact_labels(placed_labels: Array[Rect2]) -> void:
	var now: int = Time.get_ticks_msec()
	for effect: Dictionary in feedback:
		var age: float = float(now - int(effect.get("start", now))) / 1000.0
		var cell: Vector2i = effect.get("position", Vector2i.ZERO) as Vector2i
		var anchor: Vector2 = _screen_position(_world_position(cell) + Vector3(0, 1.42, 0))
		var amount: int = int(effect.get("amount", 0))
		var event_type: String = String(effect.get("type", ""))
		var label := _impact_caption(effect)
		var color := Color("fa8a74") if amount > 0 else Color("a8d5ea")
		var collision := bool(effect.get("collision", false))
		var status_damage: bool = effect.get("cause", "") in ["bleed", "poison", "poison_burst"] and amount > 0
		if collision:
			label = "碰撞 −%d" % amount if amount > 0 else "碰撞抵消"
			color = Color("ffc28a")
			anchor += Vector2(26, -24)
		if event_type == "healed":
			label = "+%d" % amount
			color = Color("9bd9a8")
		elif event_type == "defeated":
			label = "击败"
			color = Color("f2c76f")
		elif event_type == "action_canceled":
			color = Color("ded0fa")
		elif amount == 0 and int(effect["armor_blocked"]) > 0:
			color = Color("f0e1bf")
		elif status_damage:
			color = Color("ff9bae") if effect["cause"] == "bleed" else Color("c4f29d")
		var full_block := amount == 0 and int(effect["armor_blocked"]) > 0
		if not reduced_motion and not collision and not status_damage and event_type != "action_canceled" and not full_block and not bool(effect.get("weapon_visual", false)) and age < 0.24:
			var center: Vector2 = _screen_position(_world_position(cell) + Vector3(0, 0.30, 0))
			var flash_alpha: float = 0.85 * (1.0 - age / 0.24)
			draw_arc(center, 12.0 + age * 100.0, 0.0, TAU, 32, Color(color.r, color.g, color.b, flash_alpha), 3.0)
			if amount > 0 and not bool(effect.get("area", false)) and effect.has("source_position") and age < 0.17:
				var source_cell: Vector2i = effect.get("source_position", Vector2i.ZERO) as Vector2i
				var source: Vector2 = _screen_position(_world_position(source_cell) + Vector3(0, 0.30, 0))
				draw_line(source, center, Color(color.r, color.g, color.b, flash_alpha * 0.27), 7.0)
				draw_line(source, center, Color(1.0, 0.92, 0.75, flash_alpha), 2.0)
		var fade: float = 1.0 if age < 0.38 else clampf(1.0 - (age - 0.38) / 0.27, 0.0, 1.0)
		var emphasized := collision or status_damage or full_block or event_type == "action_canceled"
		var font_size := 21 if emphasized else 23
		var label_height := float(font_size + 10)
		label = LocalizationScript.text(label)
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 18.0
		var float_offset: float = 0.0 if reduced_motion else minf(age * 22.0, 13.0)
		var label_position := anchor - Vector2(width * 0.5, label_height + float_offset)
		label_position.x = clampf(label_position.x, 0.0, maxf(0.0, size.x - width))
		label_position.y = clampf(label_position.y, 0.0, maxf(0.0, size.y - label_height))
		var rect := Rect2(label_position, Vector2(width, label_height))
		var row := label_height + 4.0
		for offset: Vector2 in [Vector2.ZERO, Vector2(0, -row), Vector2(-width * 0.65, -row), Vector2(width * 0.65, -row), Vector2(0, -2.0 * row), Vector2(0, row)]:
			var candidate := Rect2(label_position + offset, rect.size)
			if not Rect2(Vector2.ZERO, size).encloses(candidate):
				continue
			if not placed_labels.any(func(placed: Rect2) -> bool: return candidate.grow(2.0).intersects(placed)):
				rect = candidate
				break
		placed_labels.append(rect)
		draw_rect(rect, Color(0.04, 0.05, 0.07, fade * 0.94), true)
		if emphasized:
			draw_rect(rect, Color(color.r, color.g, color.b, fade * 0.72), false, 1.5)
		var baseline := (label_height - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
		var text_position := rect.position + Vector2(9.0, baseline)
		var text_color := Color(color.r, color.g, color.b, fade)
		draw_string_outline(font, text_position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 1, text_color)
		draw_string(font, text_position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


func _spawn_impact(position: Vector3, color: Color, large: bool) -> void:
	var center := position + Vector3(0, 0.60, 0)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.40
	ring_mesh.outer_radius = 0.48
	ring.mesh = ring_mesh
	ring.material_override = _material(Color(color.r, color.g, color.b, 0.88), true)
	ring.position = position + Vector3(0, 0.12, 0)
	ring.scale = Vector3.ONE * 0.55
	world_root.add_child(ring)
	var ring_tween := create_tween()
	ring_tween.set_parallel(true)
	ring_tween.tween_property(ring, "scale", Vector3.ONE * (2.0 if large else 1.45), 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	ring_tween.tween_property(ring, "transparency", 1.0, 0.22)
	ring_tween.finished.connect(ring.queue_free)
	for index: int in (12 if large else 8):
		var shard := RigidBody3D.new()
		shard.mass = 0.04
		shard.linear_damp = 1.6
		shard.angular_damp = 2.0
		shard.continuous_cd = true
		var shard_mesh := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.08, 0.08, 0.08) if not large else Vector3(0.12, 0.12, 0.12)
		shard_mesh.mesh = mesh
		shard_mesh.material_override = _material(color, true)
		shard.add_child(shard_mesh)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = mesh.size
		collision.shape = shape
		shard.add_child(collision)
		shard.position = center
		world_root.add_child(shard)
		var angle: float = float(index) * TAU / float(12 if large else 8)
		shard.linear_velocity = Vector3(cos(angle) * 2.8, 2.2 + float(index % 3) * 0.5, sin(angle) * 2.8)
		shard.angular_velocity = Vector3(2.0, 4.0, 3.0)
		var fade := create_tween()
		fade.tween_property(shard_mesh, "transparency", 1.0, 0.16).set_delay(0.28)
		fade.finished.connect(shard.queue_free)


func _storm_material(color: Color, transparency: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, 1.0 - transparency)
	material.emission_enabled = true
	material.emission = Color(color.r * 0.22, color.g * 0.24, color.b * 0.30)
	material.emission_energy_multiplier = 0.8
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = false
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _spawn_storm_cloud(position: Vector3, impact_at: float) -> void:
	if reduced_motion:
		return
	var cloud_root := Node3D.new()
	cloud_root.name = "StormCloud"
	cloud_root.set_meta("thunderstorm_cloud", true)
	cloud_root.position = position + Vector3(0, 2.18, 0)
	world_root.add_child(cloud_root)
	var cloud_quad := QuadMesh.new()
	cloud_quad.size = Vector2(2.70, 1.62)
	var cloud_shader := load("res://shaders/storm_cloud.gdshader") as Shader
	var cloud_shader_material := ShaderMaterial.new()
	cloud_shader_material.shader = cloud_shader
	cloud_shader_material.set_shader_parameter("intensity", 1.08)
	cloud_shader_material.set_shader_parameter("flash", 0.0)
	var cloud_surface := MeshInstance3D.new()
	cloud_surface.mesh = cloud_quad
	cloud_surface.material_override = cloud_shader_material
	cloud_surface.position = Vector3(0.0, 0.08, 0.0)
	# QuadMesh faces the camera; keep it vertical so the silhouette reads from the elevated board view.
	cloud_surface.rotation_degrees = Vector3.ZERO
	cloud_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_root.add_child(cloud_surface)
	for sprite_data: Array in [
		["res://assets/third_party/kenney_particle_pack/PNG (Transparent)/smoke_01.png", Vector3(-0.22, 0.08, 0.08), Color(0.22, 0.28, 0.38, 0.72), 0.0028],
		["res://assets/third_party/kenney_particle_pack/PNG (Transparent)/smoke_04.png", Vector3(0.24, 0.12, -0.02), Color(0.30, 0.36, 0.48, 0.55), 0.0024],
		["res://assets/third_party/kenney_particle_pack/PNG (Transparent)/light_01.png", Vector3(0.0, -0.34, 0.02), Color(0.68, 0.88, 1.0, 0.0), 0.0018]
	]:
		var sprite := Sprite3D.new()
		sprite.texture = load(String(sprite_data[0])) as Texture2D
		sprite.position = sprite_data[1] as Vector3
		sprite.modulate = sprite_data[2] as Color
		sprite.pixel_size = float(sprite_data[3])
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.no_depth_test = true
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		cloud_root.add_child(sprite)
	var cloud_light_sprite := cloud_root.get_child(cloud_root.get_child_count() - 1) as Sprite3D
	var light_pulse := cloud_root.create_tween()
	light_pulse.tween_interval(impact_at)
	light_pulse.tween_method(func(value: float) -> void:
		if is_instance_valid(cloud_shader_material):
			cloud_shader_material.set_shader_parameter("flash", value)
	, 0.0, 1.0, 0.07)
	light_pulse.tween_method(func(value: float) -> void:
		if is_instance_valid(cloud_shader_material):
			cloud_shader_material.set_shader_parameter("flash", value)
	, 1.0, 0.0, 0.18)
	light_pulse.tween_property(cloud_light_sprite, "modulate:a", 0.95, 0.08).set_delay(0.24)
	light_pulse.tween_property(cloud_light_sprite, "modulate:a", 0.08, 0.16)
	light_pulse.tween_property(cloud_light_sprite, "modulate:a", 0.9, 0.06).set_delay(0.14)
	light_pulse.tween_property(cloud_light_sprite, "modulate:a", 0.0, 0.26)
	var flash := OmniLight3D.new()
	flash.light_color = Color("d9efff")
	flash.light_energy = 0.0
	flash.omni_range = 4.2
	flash.position = Vector3(0, -0.10, 0)
	cloud_root.add_child(flash)
	var bolt := ImmediateMesh.new()
	var bolt_material := _storm_material(Color("f4fbff"))
	bolt_material.no_depth_test = true
	bolt_material.emission = Color("d7f3ff")
	bolt_material.emission_energy_multiplier = 2.8
	bolt.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, bolt_material)
	bolt.surface_set_color(Color("e9f7ff"))
	bolt.surface_add_vertex(Vector3(-0.08, -0.18, 0.0))
	bolt.surface_add_vertex(Vector3(0.10, -0.58, 0.01))
	bolt.surface_add_vertex(Vector3(-0.02, -1.04, 0.0))
	bolt.surface_add_vertex(Vector3(0.18, -1.52, 0.02))
	bolt.surface_end()
	var bolt_mesh := MeshInstance3D.new()
	bolt_mesh.mesh = bolt
	bolt_mesh.visible = false
	bolt_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_root.add_child(bolt_mesh)
	var pulse := cloud_root.create_tween()
	pulse.tween_interval(impact_at)
	pulse.tween_property(flash, "light_energy", 5.5, 0.035)
	pulse.tween_property(bolt_mesh, "visible", true, 0.0)
	pulse.tween_interval(0.055)
	pulse.tween_property(flash, "light_energy", 0.0, 0.16)
	pulse.tween_property(bolt_mesh, "visible", false, 0.0)
	var drift := cloud_root.create_tween().set_loops(2)
	drift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(cloud_root, "position", cloud_root.position + Vector3(0.12, 0.05, 0), 0.32)
	drift.tween_property(cloud_root, "position", cloud_root.position + Vector3(-0.10, -0.02, 0), 0.32)
	var fade := cloud_root.create_tween()
	fade.tween_interval(0.90)
	fade.tween_property(cloud_root, "scale", Vector3.ONE * 1.32, 0.26)
	fade.finished.connect(cloud_root.queue_free)


func _kick_camera() -> void:
	if camera_tween != null and camera_tween.is_running():
		camera_tween.kill()
	# A two-beat recoil gives the hit a contact frame before the board settles.
	camera.position = camera_home + Vector3(0.19, 0.07, 0)
	camera_tween = create_tween()
	camera_tween.tween_property(camera, "position", camera_home - Vector3(0.045, 0.018, 0), 0.055).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	camera_tween.tween_property(camera, "position", camera_home, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _animate_strike(source_id: int, target_id: int) -> void:
	if not player_nodes.has(source_id) or not player_nodes.has(target_id):
		return
	var source_actor: Node3D = player_nodes[source_id] as Node3D
	var target_actor: Node3D = player_nodes[target_id] as Node3D
	var direction: Vector3 = target_actor.position - source_actor.position
	if direction.length_squared() < 0.001:
		return
	direction = direction.normalized()
	_animate_model_jolt(source_id, direction * 0.25)
	_animate_model_jolt(target_id, direction * 0.14)


func _animate_model_jolt(player_id: int, offset: Vector3, travel: float = 0.07) -> void:
	var model := player_models.get(player_id) as Node3D
	if model == null:
		return
	if model.has_meta("strike_tween"):
		(model.get_meta("strike_tween") as Tween).kill()
	var rest := Vector3(0, 0.14, 0)
	model.position = rest
	var tween := model.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(model, "position", rest + offset, travel)
	tween.tween_property(model, "position", rest, 0.15)
	model.set_meta("strike_tween", tween)


func _play_actor_animation(player_id: int, animation_name: String) -> void:
	if animation_name == "Hit_A" and not reduced_motion:
		hit_times[player_id] = Time.get_ticks_msec()
	if not player_models.has(player_id):
		return
	var model: Node3D = player_models[player_id] as Node3D
	for animation_node: Node in model.find_children("*", "AnimationPlayer", true, false):
		var animation_player: AnimationPlayer = animation_node as AnimationPlayer
		if animation_player.has_animation(animation_name):
			animation_player.play(animation_name)
			if animation_name == "Hit_A" and not reduced_motion:
				animation_player.pause()
				var hold := animation_player.create_tween()
				hold.tween_interval(0.05)
				hold.tween_callback(func() -> void:
					if animation_player.assigned_animation == "Hit_A" and not animation_player.is_playing():
						animation_player.play()
				)
			if animation_name != "Idle":
				get_tree().create_timer(0.38).timeout.connect(_return_animation_to_idle.bind(animation_player))
			return


func _finish_thunderstorm_feedback(strike_id: int, strike_position: Vector3) -> void:
	if is_instance_valid(self) and not reduced_motion:
		get_tree().create_timer(STORM_SKELETON_DELAY).timeout.connect(_spawn_skeleton_flash.bind(strike_id))
		_spawn_impact(strike_position, Color("b9e8ff"), true)


func _restore_model_after_skeleton(model: Node3D) -> void:
	if model != null and is_instance_valid(model):
		model.visible = true


func _return_animation_to_idle(animation_player: AnimationPlayer) -> void:
	if animation_player != null and is_instance_valid(animation_player):
		animation_player.play("Idle")


func _resize_viewport() -> void:
	if scene_viewport == null:
		return
	scene_viewport.size = Vector2i(maxi(1, int(size.x)), maxi(1, int(size.y)))
	queue_redraw()


func _screen_position(world_position: Vector3) -> Vector2:
	return camera.unproject_position(world_position) * size / Vector2(scene_viewport.size)


func playfield_right() -> float:
	var front_edge := 0.0 if use_legacy_board_art else 7.8
	return _screen_position(Vector3(8.2, 0.0, front_edge)).x


func player_screen_chest(player_id: int) -> Vector2:
	if state == null or not player_nodes.has(player_id):
		return size * 0.5
	return _screen_position((player_nodes[player_id] as Node3D).position + Vector3.UP * 0.78)


func _world_position(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) - BOARD_HALF, 0.0, float(cell.y) - BOARD_HALF)


func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]


func _material(color: Color, unshaded: bool = false, metalness: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material.metallic = metalness
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _tint_floor(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		for surface: int in mesh_node.get_surface_override_material_count():
			var original: Material = mesh_node.get_active_material(surface)
			if not original is StandardMaterial3D:
				continue
			var original_id: int = original.get_instance_id()
			if not floor_materials.has(original_id):
				var tinted: StandardMaterial3D = original.duplicate() as StandardMaterial3D
				tinted.albedo_color *= Color(0.33, 0.35, 0.38)
				floor_materials[original_id] = tinted
			mesh_node.set_surface_override_material(surface, floor_materials[original_id] as Material)
	for child: Node in node.get_children():
		_tint_floor(child)
