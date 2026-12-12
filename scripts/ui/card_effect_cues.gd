extends RefCounted

# The cue describes the card being played. Damage, recovery and other confirmed
# outcomes still use their own match events.
const CARD_FAMILIES := {
	"strike": "slash_new crossfire_new berserker_blow_new berserker_charge_new relentless_assault_new bloodbath_new frenzy_new precision_stab_new swift_attack_new hunt_new assassination_new annihilate_new assassinate_new one_dollar_new",
	"impact": "tusk_new hand_repel_new body_slam_new shockwave_new demolition_new",
	"shot": "sniper_new rapid_fire_new armor_piercing_shot_new close_shot_new scatter_new suppress_new cover_fire_new aim_new skirmish_new",
	"element": "thunder_strike_new blazing_blast_new chaos_wave_new vampire_bite_new blood_surge_new poisoned_strike_new thunderstorm_new dragon_breath_new blood_river_new neutralize_new element_resonance_new secret_struggle_new",
	"guard": "iron_body_new blood_guard_new counterstrike_new armament_new defensive_line_new fortify_new guard_new mountain_still_new iron_wall_new",
	"response": "heavenly_sense_new shrug_off_new",
	"heal": "rally_new feast_new overdraft_new holy_spring_guardian_new",
	"cleanse": "purify_new rapid_healing_new antidote_new",
	"resource": "hearty_meal_new calm_mind_new sacrifice_new mana_flow_new",
	"draw": "planning_new mad_thought_new rummage_new hasten_new scout_new recursion_new greedy_grip_new planning_ambitionist_new",
	"exchange": "soul_drain_new barrier_break_new armor_break_new last_resort_new swap_new consume_new exclusive_new balance_new",
	"move": "ghost_step_new momentum_new explore_new trek_new tomb_robbery_new tactical_retreat_new",
	"coin": "digging_new gold_panning_new",
	"arcane": "endgame_new fallen_power_new death_fight_new decoy_new sleepless_new prayer_new echo_new gaze_new endgame_ambitionist_new",
}

const COLORS := {
	"strike": Color("ffa989"),
	"impact": Color("ffb278"),
	"shot": Color("a7e9ff"),
	"element": Color("d2baff"),
	"guard": Color("f3d5a2"),
	"response": Color("e6cbff"),
	"heal": Color("aee9a8"),
	"cleanse": Color("c6f1f5"),
	"resource": Color("a5dbff"),
	"draw": Color("f6e2bc"),
	"exchange": Color("ffaaa2"),
	"move": Color("aeece2"),
	"coin": Color("ffcf72"),
	"arcane": Color("c6b2fb"),
	"weapon": Color("ffbb92"),
	"armor": Color("f6d5a8"),
	"accessory": Color("d5b4ff"),
	"discard": Color("d8a4a3"),
	"status": Color("d5b8f8"),
	"scorch": Color("ffae74"),
	"poison": Color("caef9e"),
	"bleed": Color("ffa4b5"),
	"paralyze": Color("b5eaff"),
	"hidden": Color("c3c9e3"),
	"confusion": Color("e2b9ff"),
}


const EQUIPMENT_SLOTS := ["weapon", "armor", "accessory"]


static func build_card_index() -> Dictionary:
	var index := {}
	for family: String in CARD_FAMILIES:
		for card_id: String in String(CARD_FAMILIES[family]).split(" "):
			index[card_id] = family
	return index


static func family_for(definition: Dictionary, index: Dictionary) -> String:
	if definition.get("category") == "equipment":
		var slot := String(definition.get("slot", ""))
		return slot if slot in EQUIPMENT_SLOTS else ""
	var card_id := String(definition.get("card_id", definition.get("id", "")))
	return String(index.get(card_id, ""))


static func draw_cue(canvas: CanvasItem, ground: Vector2, chest: Vector2, origin: Vector2, family: String, age: float, resolved: bool, amount: int) -> void:
	var color: Color = COLORS.get(family, COLORS["arcane"])
	var fade := 1.0 - smoothstep(0.40, 1.0, age)
	var travel := 1.0 - pow(1.0 - age, 3.0)
	var alpha := fade if resolved else fade * 0.72
	match family:
		"strike", "shot", "element":
			if resolved and not origin.is_equal_approx(chest):
				_contact(canvas, origin, chest, family, color, age)
			else:
				_ring(canvas, ground, 10.0 + travel * 21.0, color, alpha * 0.60)
				_sparks(canvas, chest, color, travel, alpha, 5)
		"impact":
			_ring(canvas, ground, 9.0 + travel * 50.0, color, alpha)
			_ring(canvas, ground, 4.0 + travel * 34.0, color, alpha * 0.62)
			_sparks(canvas, ground, color, travel, alpha, 11)
		"guard", "armor":
			_armor(canvas, ground, chest, color, age, alpha, family == "armor")
		"heal", "cleanse", "resource":
			_energy(canvas, ground, chest, color, age, alpha, family == "cleanse")
		"draw", "discard", "exchange":
			if resolved:
				_cards(canvas, ground, chest, origin, color, age, alpha, family == "discard", clampi(amount, 1, 5))
			else:
				_ring(canvas, ground, 12.0 + travel * 22.0, color, alpha * 0.64)
		"weapon", "accessory":
			var reach := lerpf(53.0, 10.0, smoothstep(0.0, 0.68, age))
			for fragment: int in 6:
				var angle := float(fragment) * TAU / 6.0 + age * (1.8 if family == "weapon" else 5.4)
				var ray := Vector2.from_angle(angle)
				var tip := chest + ray * reach
				_shard(canvas, tip, ray, 18.0 if family == "weapon" else 9.0, 4.0, color, alpha)
				_streak(canvas, tip + ray * 21.0, tip, color, 5.8, alpha)
			_sparks(canvas, chest, color, smoothstep(0.26, 0.90, age), alpha * smoothstep(0.23, 0.42, age), 8)
		"coin":
			for index: int in 6:
				var angle := TAU * float(index) / 6.0
				var arc := Vector2(cos(angle), sin(angle) * 0.32) * (11.0 + travel * 37.0)
				var coin := ground + arc + Vector2.UP * (sin(age * PI) * (25.0 + index % 3 * 11.0))
				var width := 2.0 + absf(cos(age * 12.0 + index)) * 4.0
				canvas.draw_set_transform(coin, age * (2.0 if index % 2 == 0 else -2.0), Vector2(width / 6.0, 1))
				canvas.draw_circle(Vector2.ZERO, 6.0, Color(color, alpha), true, -1.0, true)
				canvas.draw_circle(Vector2.ZERO, 4.5, Color(color.darkened(0.45), alpha), false, 1.3, true)
				canvas.draw_set_transform(Vector2.ZERO)
		"move":
			if resolved and not origin.is_equal_approx(chest):
				for index: int in 3:
					var side := (chest - origin).normalized().orthogonal() * float(index - 1) * 9.0
					_streak(canvas, origin.lerp(chest, age * 0.65) + side, chest + side, color, 5.1, alpha)
				_sparks(canvas, ground, color, travel, alpha, 7)
			else:
				for index: int in 4:
					var offset := float(index) * 12.0 - 18.0
					_streak(canvas, ground + Vector2(offset * 1.45, 19), chest + Vector2(offset, -travel * 24.0), color, 4.0, alpha)
		"response":
			_ring(canvas, ground, 36.0 - travel * 25.0, color, alpha)
			_sparks(canvas, chest, color, 1.0 - travel, alpha, 6)
		"poison":
			for index: int in 7:
				var ray := Vector2.from_angle(float(index) * TAU / 7.0)
				var drop := ground + ray * (10.0 + travel * 23.0) + Vector2.UP * age * 32.0
				var radius := 3.0 + travel * (3.0 + index % 3)
				canvas.draw_circle(drop, radius, Color(color.darkened(0.42), alpha * 0.51), true, -1.0, true)
				canvas.draw_circle(drop, radius, Color(color, alpha), false, 1.6, true)
		_:
			_ring(canvas, ground, 13.0 + travel * 25.0, color, alpha * 0.73)
			_sparks(canvas, chest, color, travel, alpha, 8)


static func _contact(canvas: CanvasItem, origin: Vector2, target: Vector2, family: String, color: Color, age: float) -> void:
	var heading := (target - origin).normalized()
	var cross := heading.orthogonal()
	var cut := 1.0 - smoothstep(0.06, 0.57, age)
	var scatter := 1.0 - pow(1.0 - age, 3.0)
	var start := target.lerp(origin, 1.0 - age * 0.7)
	if family == "strike":
		var arc := PackedVector2Array()
		for sample: int in 13:
			var angle := lerpf(-1.20, 1.20, float(sample) / 12.0)
			var radius := 24.0 + scatter * 19.0
			arc.append(target + heading * (cos(angle) * radius - 18.0) + cross * sin(angle) * radius)
		canvas.draw_polyline(arc, Color(color, cut * 0.63), 13.0, true)
		canvas.draw_polyline(arc, Color(1.0, 0.95, 0.83, cut), 4.0, true)
		_streak(canvas, start, target - heading * 10.0, color, 5.0, cut * 0.65)
	else:
		var kink := target if family == "shot" else start.lerp(target, 0.53) + cross * 11.0
		_streak(canvas, start, kink, color, 8.5, cut)
		_streak(canvas, kink, target, color, 8.5, cut)
	_sparks(canvas, target, color, scatter, 1.0 - age, 8)


static func _armor(canvas: CanvasItem, ground: Vector2, chest: Vector2, color: Color, age: float, alpha: float, equipment: bool) -> void:
	var fit := smoothstep(0.02, 0.54, age)
	_ring(canvas, ground, lerpf(42.0 if equipment else 15.0, 27.0 if equipment else 42.0, fit), color, alpha)
	for side: float in [-1.0, 1.0]:
		var edge := chest + Vector2(side * lerpf(48.0, 4.0, fit), lerpf(14.0, -3.0, fit))
		var plate := PackedVector2Array([edge + Vector2(side * 15, -25), edge + Vector2(side * 27, -12), edge + Vector2(side * 22, 11), edge + Vector2(side * 6, 23), edge + Vector2(0, 12), edge + Vector2(0, -16)])
		canvas.draw_colored_polygon(plate, Color(color.darkened(0.45), alpha * 0.55))
		plate.append(plate[0])
		canvas.draw_polyline(plate, Color(color, alpha), 2.7, true)
	_sparks(canvas, chest, color, fit, alpha * fit, 6)


static func _energy(canvas: CanvasItem, ground: Vector2, chest: Vector2, color: Color, age: float, alpha: float, expanding: bool) -> void:
	var rise := 1.0 - pow(1.0 - age, 2.0)
	_ring(canvas, ground, lerpf(12.0, 47.0, rise), color, alpha * 0.86)
	for ray: int in 8:
		var angle := float(ray) * TAU / 8.0 + age * 2.8
		var anchor := ground.lerp(chest + Vector2.UP * 26.0, rise)
		var radius := lerpf(13.0, 51.0, rise) if expanding else lerpf(35.0, 12.0, rise)
		var offset := Vector2(cos(angle), sin(angle) * 0.40) * radius
		var tip := anchor + offset
		_streak(canvas, tip + Vector2(-offset.x * 0.34, 13.0 + ray % 3 * 8.0), tip, color, 5.2, alpha * 0.84)
		_shard(canvas, tip, Vector2.UP, 6.0, 2.9, color, alpha)


static func _cards(canvas: CanvasItem, ground: Vector2, chest: Vector2, origin: Vector2, color: Color, age: float, alpha: float, discard: bool, count: int) -> void:
	for card: int in count:
		var travel := clampf(0.09 + age * 1.41 - float(card) * 0.12, 0.0, 1.0)
		if travel <= 0.0 or travel >= 1.0:
			continue
		var lateral := (float(card) - float(count - 1) * 0.5) * 22.0
		var far := ground + Vector2(lateral, 39.0)
		if not origin.is_equal_approx(chest):
			far = origin + Vector2(lateral * 0.25, 10.0)
		var from := chest if discard else far
		var to := far if discard else chest
		var center := from.lerp(to, travel) + Vector2.UP * (sin(travel * PI) * (37.0 + card % 2 * 17.0))
		var turn := (travel - 0.5) * (2.0 + float(card) * 0.22)
		var corners := PackedVector2Array()
		for point: Vector2 in [Vector2(-8, -12), Vector2(8, -12), Vector2(8, 12), Vector2(-8, 12), Vector2(-8, -12)]:
			corners.append(center + point.rotated(turn))
		canvas.draw_colored_polygon(corners, Color(color.darkened(0.58), alpha * 0.91))
		canvas.draw_polyline(corners, Color(color.lightened(0.29), alpha), 2.0, true)
		_streak(canvas, center - (to - from).normalized() * 21.0, center, color, 3.4, alpha * 0.62)


static func _ring(canvas: CanvasItem, ground: Vector2, radius: float, color: Color, alpha: float) -> void:
	var contour := PackedVector2Array()
	for segment: int in 29:
		var angle := TAU * float(segment) / 28.0
		contour.append(ground + Vector2(cos(angle), sin(angle) * 0.44) * radius)
	canvas.draw_polyline(contour, Color(color, alpha * 0.33), 8.0, true)
	canvas.draw_polyline(contour, Color(color.lightened(0.29), alpha), 2.6, true)


static func _sparks(canvas: CanvasItem, center: Vector2, color: Color, travel: float, alpha: float, count: int) -> void:
	for spark: int in count:
		var ray := Vector2.from_angle(float(spark) * TAU / count + 0.24)
		var tip := center + ray * (10.0 + travel * float(23 + spark % 3 * 11))
		_streak(canvas, tip - ray * (5.0 + 9.0 * alpha), tip, color, 3.3, alpha)


static func _shard(canvas: CanvasItem, center: Vector2, axis: Vector2, length: float, width: float, color: Color, alpha: float) -> void:
	var side := axis.orthogonal() * width
	var points := PackedVector2Array([center + axis * length, center + side, center - axis * length, center - side])
	canvas.draw_colored_polygon(points, Color(color, alpha * 0.82))
	canvas.draw_line(points[0], points[2], Color(color.lightened(0.48), alpha), 1.7, true)


static func _streak(canvas: CanvasItem, start: Vector2, tip: Vector2, color: Color, width: float, alpha: float) -> void:
	if alpha <= 0.0 or start.is_equal_approx(tip):
		return
	canvas.draw_line(start, tip, Color(color, alpha * 0.43), width, true)
	canvas.draw_line(start, tip, Color(color.lightened(0.53), alpha), width * 0.32, true)
