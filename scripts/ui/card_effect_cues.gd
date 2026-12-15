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
	"strike": Color("ff936e"),
	"impact": Color("ffa45b"),
	"shot": Color("7fe3ff"),
	"element": Color("cfa6ff"),
	"guard": Color("f6d28b"),
	"response": Color("e2bfff"),
	"heal": Color("8eeea0"),
	"cleanse": Color("a6f2fa"),
	"resource": Color("7ecfff"),
	"draw": Color("ffe09e"),
	"exchange": Color("ff988c"),
	"move": Color("8cf2df"),
	"coin": Color("ffd45c"),
	"arcane": Color("c4a4ff"),
	"weapon": Color("ffad78"),
	"armor": Color("f6d58e"),
	"accessory": Color("d5a6ff"),
	"discard": Color("e39696"),
	"status": Color("d5b2ff"),
	"scorch": Color("ff9d5c"),
	"poison": Color("b4f57a"),
	"bleed": Color("ff8ea6"),
	"paralyze": Color("9ce8ff"),
	"hidden": Color("bfc7e8"),
	"confusion": Color("e2adff"),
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
	var fade := 1.0 - smoothstep(0.46, 1.0, age)
	var travel := 1.0 - pow(1.0 - age, 3.0)
	var alpha := fade if resolved else fade * 0.85
	var burst := smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.18, 0.62, age))
	if burst > 0.01:
		canvas.draw_circle(chest, lerpf(10.0, 38.0, travel), Color(color, burst * 0.24), true, -1.0, true)
	match family:
		"strike", "shot", "element":
			if resolved and not origin.is_equal_approx(chest):
				_contact(canvas, origin, chest, family, color, age)
			else:
				_ring(canvas, ground, 16.0 + travel * 36.0, color, alpha * 0.85)
				_ring(canvas, ground, 8.0 + travel * 22.0, Color.WHITE, alpha * 0.50)
				_sparks(canvas, chest, color, travel, alpha, 9)
		"impact":
			_ring(canvas, ground, 14.0 + travel * 68.0, color, alpha)
			_ring(canvas, ground, 8.0 + travel * 46.0, color.lightened(0.35), alpha * 0.78)
			_sparks(canvas, ground, color, travel, alpha, 14)
		"guard", "armor":
			_armor(canvas, ground, chest, color, age, alpha, family == "armor")
		"heal", "cleanse", "resource":
			_energy(canvas, ground, chest, color, age, alpha, family == "cleanse")
		"draw", "discard", "exchange":
			if resolved:
				_cards(canvas, ground, chest, origin, color, age, alpha, family == "discard", clampi(amount, 1, 5))
			else:
				_ring(canvas, ground, 16.0 + travel * 32.0, color, alpha * 0.80)
				_sparks(canvas, chest, color, travel, alpha, 7)
		"weapon", "accessory":
			var reach := lerpf(68.0, 12.0, smoothstep(0.0, 0.62, age))
			_ring(canvas, ground, lerpf(46.0, 26.0, smoothstep(0.0, 0.65, age)), color, alpha * 0.90)
			for fragment: int in 8:
				var angle := float(fragment) * TAU / 8.0 + age * (2.4 if family == "weapon" else 5.8)
				var ray := Vector2.from_angle(angle)
				var tip := chest + ray * reach
				_shard(canvas, tip, ray, 22.0 if family == "weapon" else 13.0, 5.2, color, alpha)
				_streak(canvas, tip + ray * 26.0, tip, color, 7.2, alpha)
			_sparks(canvas, chest, color, smoothstep(0.22, 0.92, age), alpha * smoothstep(0.18, 0.36, age), 12)
		"coin":
			_ring(canvas, ground, 12.0 + travel * 42.0, color, alpha * 0.65)
			for index: int in 8:
				var angle := TAU * float(index) / 8.0 + 0.2
				var arc := Vector2(cos(angle), sin(angle) * 0.36) * (14.0 + travel * 48.0)
				var coin := ground + arc + Vector2.UP * (sin(age * PI) * (32.0 + index % 3 * 14.0))
				var width := 2.4 + absf(cos(age * 14.0 + index)) * 5.2
				canvas.draw_set_transform(coin, age * (2.4 if index % 2 == 0 else -2.4), Vector2(width / 7.5, 1.0))
				canvas.draw_circle(Vector2.ZERO, 7.5, Color(color, alpha), true, -1.0, true)
				canvas.draw_circle(Vector2.ZERO, 5.5, Color(color.darkened(0.45), alpha), false, 1.6, true)
				canvas.draw_circle(Vector2(-1.8, -1.8), 1.8, Color(1.0, 0.99, 0.88, alpha), true, -1.0, true)
				canvas.draw_set_transform(Vector2.ZERO)
		"move":
			if resolved and not origin.is_equal_approx(chest):
				for index: int in 5:
					var side := (chest - origin).normalized().orthogonal() * float(index - 2) * 8.0
					_streak(canvas, origin.lerp(chest, age * 0.58) + side, chest + side, color, 6.2, alpha)
				_ring(canvas, ground, 12.0 + travel * 36.0, color, alpha * 0.72)
				_sparks(canvas, ground, color, travel, alpha, 10)
			else:
				for index: int in 5:
					var offset := float(index - 2) * 12.0
					_streak(canvas, ground + Vector2(offset * 1.45, 22), chest + Vector2(offset, -travel * 34.0), color, 5.2, alpha)
		"response":
			_ring(canvas, ground, 52.0 - travel * 34.0, color, alpha)
			_ring(canvas, ground, 22.0 + travel * 28.0, Color.WHITE, alpha * 0.55)
			_sparks(canvas, chest, color, 1.0 - travel, alpha, 10)
		"poison":
			_ring(canvas, ground, 12.0 + travel * 34.0, color, alpha * 0.60)
			for index: int in 9:
				var ray := Vector2.from_angle(float(index) * TAU / 9.0)
				var drop := ground + ray * (12.0 + travel * 30.0) + Vector2.UP * age * 42.0
				var radius := 3.8 + travel * (3.8 + index % 3)
				canvas.draw_circle(drop, radius, Color(color.darkened(0.42), alpha * 0.62), true, -1.0, true)
				canvas.draw_circle(drop, radius, Color(color, alpha), false, 2.0, true)
		_:
			_ring(canvas, ground, 16.0 + travel * 40.0, color, alpha * 0.88)
			_sparks(canvas, chest, color, travel, alpha, 11)


static func _contact(canvas: CanvasItem, origin: Vector2, target: Vector2, family: String, color: Color, age: float) -> void:
	var heading := (target - origin).normalized()
	var cross := heading.orthogonal()
	var cut := 1.0 - smoothstep(0.08, 0.68, age)
	var scatter := 1.0 - pow(1.0 - age, 3.0)
	var start := target.lerp(origin, 1.0 - age * 0.65)
	if family == "strike":
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for sample: int in 15:
			var t := float(sample) / 14.0
			var angle := lerpf(-1.35, 1.35, t)
			var radius := 32.0 + scatter * 26.0
			var pt := target + heading * (cos(angle) * radius - 22.0) + cross * sin(angle) * radius
			outer.append(pt)
			inner.append(pt - heading * (4.0 + sin(t * PI) * 16.0))
		inner.reverse()
		var crescent := outer.duplicate()
		crescent.append_array(inner)
		canvas.draw_colored_polygon(crescent, Color(color, cut * 0.62))
		canvas.draw_polyline(outer, Color(color, cut * 0.85), 14.0, true)
		canvas.draw_polyline(outer, Color(1.0, 0.97, 0.88, cut), 4.8, true)
		_streak(canvas, start, target - heading * 10.0, color, 7.0, cut * 0.78)
	else:
		var mid := start.lerp(target, 0.5) + cross * (16.0 if family == "element" else 0.0)
		_streak(canvas, start, mid, color, 12.0, cut)
		_streak(canvas, mid, target, color, 12.0, cut)
		canvas.draw_circle(target, lerpf(18.0, 42.0, scatter), Color(color, cut * 0.30), true, -1.0, true)
	_ring(canvas, target + Vector2(0, 14), 12.0 + scatter * 38.0, color, cut * 0.72)
	_sparks(canvas, target, color, scatter, 1.0 - age, 12)


static func _armor(canvas: CanvasItem, ground: Vector2, chest: Vector2, color: Color, age: float, alpha: float, equipment: bool) -> void:
	var fit := smoothstep(0.02, 0.50, age)
	_ring(canvas, ground, lerpf(56.0 if equipment else 18.0, 32.0 if equipment else 56.0, fit), color, alpha)
	_ring(canvas, ground, lerpf(24.0, 46.0, fit), Color.WHITE, alpha * 0.45)
	for side: float in [-1.0, 1.0]:
		var edge := chest + Vector2(side * lerpf(62.0, 4.0, fit), lerpf(16.0, -4.0, fit))
		var plate := PackedVector2Array([
			edge + Vector2(side * 19, -32),
			edge + Vector2(side * 34, -15),
			edge + Vector2(side * 28, 14),
			edge + Vector2(side * 8, 29),
			edge + Vector2(0, 15),
			edge + Vector2(0, -20)
		])
		canvas.draw_colored_polygon(plate, Color(color.darkened(0.42), alpha * 0.68))
		plate.append(plate[0])
		canvas.draw_polyline(plate, Color(color, alpha), 3.6, true)
		canvas.draw_polyline(plate, Color(1.0, 0.97, 0.88, alpha * 0.72), 1.4, true)
	_sparks(canvas, chest, color, fit, alpha * fit, 10)


static func _energy(canvas: CanvasItem, ground: Vector2, chest: Vector2, color: Color, age: float, alpha: float, expanding: bool) -> void:
	var rise := 1.0 - pow(1.0 - age, 2.2)
	_ring(canvas, ground, lerpf(16.0, 62.0, rise), color, alpha * 0.92)
	var pillar_width := lerpf(32.0, 12.0, rise)
	var pillar := PackedVector2Array([
		ground + Vector2(-pillar_width, 4),
		ground + Vector2(pillar_width, 4),
		chest + Vector2(pillar_width * 0.65, -48.0 * rise),
		chest + Vector2(-pillar_width * 0.65, -48.0 * rise)
	])
	canvas.draw_colored_polygon(pillar, Color(color, alpha * 0.24))
	for ray: int in 10:
		var angle := float(ray) * TAU / 10.0 + age * 3.4
		var anchor := ground.lerp(chest + Vector2.UP * 38.0, rise)
		var radius := lerpf(16.0, 64.0, rise) if expanding else lerpf(44.0, 14.0, rise)
		var offset := Vector2(cos(angle), sin(angle) * 0.42) * radius
		var tip := anchor + offset
		_streak(canvas, tip + Vector2(-offset.x * 0.34, 18.0 + ray % 3 * 10.0), tip, color, 6.4, alpha * 0.90)
		_shard(canvas, tip, Vector2.UP, 8.5, 3.8, color, alpha)


static func _cards(canvas: CanvasItem, ground: Vector2, chest: Vector2, origin: Vector2, color: Color, age: float, alpha: float, discard: bool, count: int) -> void:
	_ring(canvas, ground, 14.0 + age * 38.0, color, alpha * 0.60)
	for card: int in count:
		var travel := clampf(0.08 + age * 1.42 - float(card) * 0.12, 0.0, 1.0)
		if travel <= 0.0 or travel >= 1.0:
			continue
		var lateral := (float(card) - float(count - 1) * 0.5) * 28.0
		var far := ground + Vector2(lateral, 48.0)
		if not origin.is_equal_approx(chest):
			far = origin + Vector2(lateral * 0.25, 12.0)
		var from := chest if discard else far
		var to := far if discard else chest
		var center := from.lerp(to, travel) + Vector2.UP * (sin(travel * PI) * (46.0 + card % 2 * 20.0))
		var turn := (travel - 0.5) * (2.2 + float(card) * 0.24)
		var corners := PackedVector2Array()
		for point: Vector2 in [Vector2(-10, -15), Vector2(10, -15), Vector2(10, 15), Vector2(-10, 15), Vector2(-10, -15)]:
			corners.append(center + point.rotated(turn))
		canvas.draw_colored_polygon(corners, Color(color.darkened(0.55), alpha * 0.95))
		canvas.draw_polyline(corners, Color(color.lightened(0.35), alpha), 2.5, true)
		_streak(canvas, center - (to - from).normalized() * 28.0, center, color, 4.6, alpha * 0.72)


static func _ring(canvas: CanvasItem, ground: Vector2, radius: float, color: Color, alpha: float) -> void:
	var contour := PackedVector2Array()
	for segment: int in 33:
		var angle := TAU * float(segment) / 32.0
		contour.append(ground + Vector2(cos(angle), sin(angle) * 0.44) * radius)
	canvas.draw_polyline(contour, Color(color, alpha * 0.36), 11.0, true)
	canvas.draw_polyline(contour, Color(color.lightened(0.35), alpha), 3.2, true)


static func _sparks(canvas: CanvasItem, center: Vector2, color: Color, travel: float, alpha: float, count: int) -> void:
	for spark: int in count:
		var ray := Vector2.from_angle(float(spark) * TAU / count + 0.24)
		var tip := center + ray * (14.0 + travel * float(32 + spark % 3 * 14))
		_streak(canvas, tip - ray * (7.0 + 12.0 * alpha), tip, color, 4.4, alpha)


static func _shard(canvas: CanvasItem, center: Vector2, axis: Vector2, length: float, width: float, color: Color, alpha: float) -> void:
	var side := axis.orthogonal() * width
	var points := PackedVector2Array([center + axis * length, center + side, center - axis * length, center - side])
	canvas.draw_colored_polygon(points, Color(color, alpha * 0.88))
	canvas.draw_line(points[0], points[2], Color(1.0, 0.98, 0.90, alpha), 2.2, true)


static func _streak(canvas: CanvasItem, start: Vector2, tip: Vector2, color: Color, width: float, alpha: float) -> void:
	if alpha <= 0.0 or start.is_equal_approx(tip):
		return
	canvas.draw_line(start, tip, Color(color, alpha * 0.42), width * 1.35, true)
	canvas.draw_line(start, tip, Color(color.lightened(0.45), alpha * 0.85), width * 0.65, true)
	canvas.draw_line(start, tip, Color(1.0, 0.98, 0.92, alpha), maxf(1.4, width * 0.28), true)
