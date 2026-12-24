class_name AudioFeedback
extends Node

const CHANNEL_COUNT := 6
const ACCEPTED_SOUND := preload("res://assets/third_party/kenney_audio/ui/click1.ogg")
const REJECTED_SOUND := preload("res://assets/third_party/kenney_audio/ui/click5.ogg")
const SOFT_SOUNDS: Array[AudioStream] = [
	preload("res://assets/third_party/kenney_audio/impact/impactSoft_medium_000.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactSoft_medium_001.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactSoft_medium_002.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactSoft_medium_003.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactSoft_medium_004.ogg")
]
const METAL_SOUNDS: Array[AudioStream] = [
	preload("res://assets/third_party/kenney_audio/impact/impactMetal_light_000.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactMetal_light_001.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactMetal_light_002.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactMetal_light_003.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactMetal_light_004.ogg")
]
const HEAVY_SOUNDS: Array[AudioStream] = [
	preload("res://assets/third_party/kenney_audio/impact/impactWood_heavy_000.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactWood_heavy_001.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactWood_heavy_002.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactWood_heavy_003.ogg"),
	preload("res://assets/third_party/kenney_audio/impact/impactWood_heavy_004.ogg")
]

var channels: Array[AudioStreamPlayer] = []
var channel_cursor := 0
var sound_cursors: Dictionary = {"soft": 0, "metal": 0, "heavy": 0}


func _ready() -> void:
	for _index: int in CHANNEL_COUNT:
		var channel := AudioStreamPlayer.new()
		channel.bus = "Master"
		add_child(channel)
		channels.append(channel)


func _exit_tree() -> void:
	for channel: AudioStreamPlayer in channels:
		channel.stop()
		channel.stream = null
	channels.clear()


func play_match_event(event: Dictionary) -> void:
	var event_type := String(event.get("type", ""))
	var payload := event.get("payload", {}) as Dictionary
	match event_type:
		"command_rejected":
			_play(REJECTED_SOUND)
		"skill_used":
			if payload.get("skill_id") == "ginger_power":
				_play_variant("heavy", HEAVY_SOUNDS, -5.0, 0.72)
				_play_variant("soft", SOFT_SOUNDS, -12.0, 0.90)
			else:
				_play_variant("soft", SOFT_SOUNDS)
		"card_played", "event_drawn", "event_resolved", "market_bought", "response_played":
			_play_variant("soft", SOFT_SOUNDS)
		"dragon_breath_released":
			_play_variant("heavy", HEAVY_SOUNDS, -8.0, 0.68)
		"shockwave_released":
			_play_variant("heavy", HEAVY_SOUNDS, -9.0, 0.63)
		"gun_area_released":
			if payload.get("style") == "suppress":
				_play_variant("heavy", HEAVY_SOUNDS, -9.0, 0.75)
			else:
				_play_variant("metal", METAL_SOUNDS, -10.0, 1.40)
		"action_canceled":
			_play_variant("metal", METAL_SOUNDS, -10.0, 1.48)
		"damage":
			if payload.get("cause", "") == "collision":
				return
			if int(payload.get("amount", 0)) > 0:
				# A short low thump gives every landed hit a readable contact point.
				# The event-specific layers below still provide the weapon identity.
				_play_variant("heavy", HEAVY_SOUNDS, -16.0, 1.08)
				if payload.get("cause", "") == "poison_burst":
					_play_variant("heavy", HEAVY_SOUNDS, -8.0, 0.69)
					_play_variant("soft", SOFT_SOUNDS, -10.0, 1.46)
				elif payload.get("cause", "") == "poison" or payload.get("weapon_visual") == "poison_strike":
					_play_variant("soft", SOFT_SOUNDS, -9.0, 1.29)
				elif payload.get("cause", "") == "bleed" or payload.get("weapon_visual") == "blood_surge":
					_play_variant("soft", SOFT_SOUNDS, -11.0, 0.73)
				elif payload.get("weapon_visual") == "ginger_charge":
					_play_variant("heavy", HEAVY_SOUNDS, -2.0, 0.87)
					_play_variant("soft", SOFT_SOUNDS, -8.0, 1.21)
				elif payload.get("weapon_visual") == "firebolt":
					_play_variant("heavy", HEAVY_SOUNDS, -9.0, 0.77)
					_play_variant("soft", SOFT_SOUNDS, -10.0, 1.10)
				elif payload.get("weapon_visual") == "chaos":
					_play_variant("metal", METAL_SOUNDS, -10.0, 0.70)
					_play_variant("soft", SOFT_SOUNDS, -14.0, 1.48)
				elif bool(payload.get("area", false)):
					_play_variant("metal", METAL_SOUNDS, -11.0, 0.92)
				else:
					_play_variant("soft", SOFT_SOUNDS, -10.0, 0.80)
					_play_variant("metal", METAL_SOUNDS, -2.0, 0.92)
			elif int(payload.get("armor_blocked", 0)) > 0:
				_play_variant("metal", METAL_SOUNDS, -3.0, 1.15)
			else:
				_play_variant("metal", METAL_SOUNDS, -8.0, 1.25)
		"defeated", "board_collapsed", "match_finished":
			_play_variant("heavy", HEAVY_SOUNDS, -1.0, 0.85)
		"duel_pressure_changed":
			_play(ACCEPTED_SOUND)


func play_confirmation() -> void:
	_play(ACCEPTED_SOUND)


func play_turn_handoff(is_your_turn: bool) -> void:
	if is_your_turn:
		_play(METAL_SOUNDS[0], -10.0, 1.45)
		_play_variant("soft", SOFT_SOUNDS, -17.0, 1.72)
		_play(ACCEPTED_SOUND, -19.0, 1.08)
	else:
		_play(SOFT_SOUNDS[0], -11.0, 0.70)
		_play_variant("metal", METAL_SOUNDS, -19.0, 0.82)


func play_response_window() -> void:
	# Three small layers read as alert, reveal, then a soft settle.
	_play(ACCEPTED_SOUND, -18.0, 1.18)
	_play_variant("metal", METAL_SOUNDS, -11.0, 1.32)
	_play_variant("soft", SOFT_SOUNDS, -17.0, 0.82)


func play_draw() -> void:
	_play_variant("soft", SOFT_SOUNDS, -9.0, 1.18)


func play_collision() -> void:
	_play_variant("heavy", HEAVY_SOUNDS, -2.0, 1.05)


func play_projectile_release(visual: String) -> void:
	match visual:
		"sniper":
			_play_variant("heavy", HEAVY_SOUNDS, -7.0, 0.88)
			_play_variant("metal", METAL_SOUNDS, -12.0, 1.40)
		"rapid_fire":
			_play_variant("soft", SOFT_SOUNDS, -4.0, 1.48)
			_play_variant("metal", METAL_SOUNDS, -15.0, 1.66)
		"firebolt":
			_play_variant("soft", SOFT_SOUNDS, -12.0, 0.66)
		"chaos":
			_play_variant("metal", METAL_SOUNDS, -17.0, 1.16)
		"blood_surge":
			_play_variant("soft", SOFT_SOUNDS, -15.0, 0.86)
		"poison_strike":
			_play_variant("metal", METAL_SOUNDS, -18.0, 1.65)


func play_thunderstorm() -> void:
	_play_variant("heavy", HEAVY_SOUNDS, -3.0, 0.72)
	_play_variant("metal", METAL_SOUNDS, -8.0, 1.24)


func _play_variant(group: String, streams: Array[AudioStream], volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var cursor := int(sound_cursors.get(group, 0))
	_play(streams[cursor % streams.size()], volume_db, pitch)
	sound_cursors[group] = cursor + 1


func _play(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if channels.is_empty() or DisplayServer.get_name() == "headless":
		return
	var channel := channels[channel_cursor % channels.size()]
	channel_cursor += 1
	channel.stream = stream
	channel.volume_db = volume_db
	channel.pitch_scale = pitch
	channel.play()
