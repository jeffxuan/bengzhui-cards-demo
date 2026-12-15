class_name CardCastVfx
extends Control
## Procedural Slay-the-Spire-2-style cast arc, spark burst, reveal halo, and live targeting arrow.

var persistent_mode: bool = false
var arcs: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []

var arrow_active: bool = false
var arrow_origin: Vector2 = Vector2.ZERO
var arrow_accent: Color = Color("e06c62")
var arrow_locked: bool = false


var aim_bounds := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 2
	set_process(true)


func set_targeting_arrow(active: bool, origin: Vector2 = Vector2.ZERO, accent: Color = Color("e06c62"), locked: bool = false) -> void:
	arrow_active = active
	arrow_origin = origin
	arrow_accent = accent
	arrow_locked = locked
	visible = active or not arcs.is_empty() or not bursts.is_empty() or not sparks.is_empty()
	queue_redraw()


func spawn_burst(center: Vector2, accent: Color, duration_ms: float = 420.0, radius: float = 115.0) -> void:
	var now := Time.get_ticks_msec()
	bursts.append({
		"center": center,
		"accent": accent,
		"start": now,
		"duration": duration_ms,
		"radius": radius
	})
	_spawn_sparks(center, accent, 16, radius * 1.15, duration_ms * 1.05)
	visible = true
	queue_redraw()


func spawn_arc(from_pos: Vector2, to_pos: Vector2, accent: Color, duration_ms: float = 360.0) -> void:
	var mid := from_pos.lerp(to_pos, 0.5)
	var delta := to_pos - from_pos
	var arch := _arc_height(delta)
	var control := mid + Vector2(0.0, -arch)
	arcs.append({
		"from": from_pos,
		"control": control,
		"to": to_pos,
		"accent": accent,
		"start": Time.get_ticks_msec(),
		"duration": duration_ms,
		"impact_sparked": false
	})
	visible = true
	queue_redraw()


func _spawn_sparks(origin: Vector2, accent: Color, count: int, spread: float, duration_ms: float) -> void:
	var now := Time.get_ticks_msec()
	for i: int in count:
		var angle := (float(i) / float(count)) * TAU + fmod(float(i * 73 + now), 31.0) * 0.018
		var speed := lerpf(0.55, 1.25, fmod(float(i * 37), 11.0) / 11.0) * spread
		sparks.append({
			"origin": origin,
			"velocity": Vector2.from_angle(angle) * speed,
			"accent": accent,
			"start": now,
			"duration": duration_ms * lerpf(0.7, 1.15, fmod(float(i * 19), 7.0) / 7.0),
			"size": lerpf(2.2, 4.6, fmod(float(i * 13), 5.0) / 5.0)
		})


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for arc: Dictionary in arcs:
		if not bool(arc.get("impact_sparked", false)) and float(now - int(arc["start"])) >= float(arc["duration"]):
			arc["impact_sparked"] = true
			_spawn_sparks(arc["to"] as Vector2, arc["accent"] as Color, 12, 72.0, 320.0)
	arcs = arcs.filter(func(item: Dictionary) -> bool: return float(now - int(item["start"])) < float(item["duration"]) + 150.0)
	bursts = bursts.filter(func(item: Dictionary) -> bool: return float(now - int(item["start"])) < float(item["duration"]))
	sparks = sparks.filter(func(item: Dictionary) -> bool: return float(now - int(item["start"])) < float(item["duration"]))
	if arcs.is_empty() and bursts.is_empty() and sparks.is_empty():
		if not persistent_mode:
			queue_free()
			return
		if not arrow_active:
			if visible:
				visible = false
			return
	queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec()
	if arrow_active:
		_draw_targeting_arrow(now)
	for burst: Dictionary in bursts:
		var age := clampf(float(now - int(burst["start"])) / float(burst["duration"]), 0.0, 1.0)
		var center: Vector2 = burst["center"]
		var accent: Color = burst["accent"]
		var max_r: float = float(burst["radius"])
		var ease_out := 1.0 - pow(1.0 - age, 3.0)
		var fade := 1.0 - smoothstep(0.25, 1.0, age)
		var r := lerpf(24.0, max_r, ease_out)
		draw_arc(center, r, 0.0, TAU, 36, Color(accent, fade * 0.36), 11.0, true)
		draw_arc(center, r, 0.0, TAU, 36, Color(accent.lightened(0.35), fade * 0.94), 3.0, true)
		draw_arc(center, r * 0.72, 0.0, TAU, 28, Color(1.0, 0.97, 0.88, fade * 0.68), 1.8, true)
		for i: int in 14:
			var angle := float(i) * TAU / 14.0 + age * 0.35
			var ray := Vector2.from_angle(angle)
			var dist := lerpf(26.0, max_r * (1.12 + 0.18 * float(i % 3)), ease_out)
			var tip := center + ray * dist
			var tail := tip - ray * (10.0 + 18.0 * fade)
			draw_line(tail, tip, Color(accent, fade * 0.55), 5.0, true)
			draw_line(tail, tip, Color(1.0, 0.98, 0.90, fade), 2.0, true)
	for arc: Dictionary in arcs:
		var elapsed := float(now - int(arc["start"]))
		var dur := float(arc["duration"])
		var accent: Color = arc["accent"]
		var from_pos: Vector2 = arc["from"]
		var control: Vector2 = arc["control"]
		var to_pos: Vector2 = arc["to"]
		var head_t := clampf(elapsed / dur, 0.0, 1.0)
		var tail_t := clampf((elapsed - dur * 0.42) / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(dur * 0.78, dur + 145.0, elapsed)
		if fade <= 0.0:
			continue
		var pts := PackedVector2Array()
		for step: int in 18:
			var t := lerpf(tail_t, head_t, float(step) / 17.0)
			pts.append(_quad_bezier(from_pos, control, to_pos, t))
		if pts.size() >= 2:
			draw_polyline(pts, Color(accent, fade * 0.34), 17.0, true)
			draw_polyline(pts, Color(accent.lightened(0.25), fade * 0.88), 6.5, true)
			draw_polyline(pts, Color(1.0, 0.98, 0.92, fade), 2.5, true)
		if head_t < 1.0:
			var tip := pts[pts.size() - 1]
			draw_circle(tip, 12.0, Color(accent, fade * 0.58), true, -1.0, true)
			draw_circle(tip, 5.5, Color(1.0, 0.98, 0.92, fade), true, -1.0, true)
		else:
			var impact_age := clampf((elapsed - dur) / 150.0, 0.0, 1.0)
			var impact_fade := 1.0 - impact_age
			var ring_r := lerpf(10.0, 48.0, 1.0 - pow(1.0 - impact_age, 3.0))
			draw_arc(to_pos, ring_r, 0.0, TAU, 24, Color(accent, impact_fade * 0.80), 4.2, true)
			draw_circle(to_pos, lerpf(18.0, 4.0, impact_age), Color(1.0, 0.98, 0.90, impact_fade * 0.88), true, -1.0, true)
	for spark: Dictionary in sparks:
		var age := clampf(float(now - int(spark["start"])) / float(spark["duration"]), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - age, 2.4)
		var fade := 1.0 - smoothstep(0.35, 1.0, age)
		var pos: Vector2 = (spark["origin"] as Vector2) + (spark["velocity"] as Vector2) * ease_out + Vector2(0.0, age * age * 26.0)
		var accent: Color = spark["accent"]
		var r: float = float(spark["size"]) * (1.0 - age * 0.45)
		draw_circle(pos, r * 2.1, Color(accent, fade * 0.42), true, -1.0, true)
		draw_circle(pos, r, Color(1.0, 0.98, 0.90, fade), true, -1.0, true)


func _draw_targeting_arrow(now: int) -> void:
	if aim_bounds.has_area() and not aim_bounds.has_point(get_global_mouse_position()):
		return
	var tip := get_local_mouse_position()
	var delta := tip - arrow_origin
	if delta.length() < 18.0:
		return
	var mid := arrow_origin.lerp(tip, 0.5)
	var arch := _arc_height(delta)
	var control := mid + Vector2(0.0, -arch)
	var pulse := 0.5 + 0.5 * sin(float(now) * 0.010)
	var base_color := Color("ff5c52").lerp(Color("ffe08c"), pulse * 0.35) if arrow_locked else arrow_accent.lerp(Color("ffe2a6"), 0.25)
	var phase := fmod(float(now) * 0.0018, 1.0)
	var segments := clampi(int(delta.length() / 20.0), 4, 22)
	for i: int in segments:
		var t := clampf((float(i) + phase) / float(segments), 0.04, 0.95)
		var pos := _quad_bezier(arrow_origin, control, tip, t)
		var tangent := (_quad_bezier(arrow_origin, control, tip, minf(0.99, t + 0.03)) - pos).normalized()
		var scale_f := lerpf(0.55, 1.12, t)
		var node_alpha := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.90, 0.99, t))
		var perp := Vector2(-tangent.y, tangent.x)
		var nose := pos + tangent * (9.0 * scale_f)
		var left := pos - tangent * (5.0 * scale_f) + perp * (6.2 * scale_f)
		var right := pos - tangent * (5.0 * scale_f) - perp * (6.2 * scale_f)
		var notch := pos - tangent * (2.0 * scale_f)
		var chevron := PackedVector2Array([nose, left, notch, right])
		draw_circle(pos, 10.5 * scale_f, Color(base_color, node_alpha * 0.22), true, -1.0, true)
		draw_colored_polygon(chevron, Color(base_color, node_alpha * 0.92))
		draw_polyline(PackedVector2Array([left, nose, right]), Color(1.0, 0.98, 0.90, node_alpha * 0.85), 1.6, true)
	# Arrowhead at cursor
	var end_tan := (tip - _quad_bezier(arrow_origin, control, tip, 0.92)).normalized()
	var end_perp := Vector2(-end_tan.y, end_tan.x)
	var head_size := 17.0 + (3.0 * pulse if arrow_locked else 0.0)
	var head := PackedVector2Array([
		tip + end_tan * 6.0,
		tip - end_tan * head_size + end_perp * (head_size * 0.68),
		tip - end_tan * (head_size * 0.55),
		tip - end_tan * head_size - end_perp * (head_size * 0.68)
	])
	draw_circle(tip, head_size * 1.05, Color(base_color, 0.28 + 0.16 * pulse), true, -1.0, true)
	draw_colored_polygon(head, base_color)
	draw_polyline(PackedVector2Array([head[1], head[0], head[3]]), Color(1.0, 0.98, 0.90, 0.95), 2.2, true)
	if arrow_locked:
		draw_arc(tip, 22.0 + 4.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.92, 0.68, 0.85), 2.2, true)


func _arc_height(delta: Vector2) -> float:
	return minf(140.0, absf(delta.x) * 0.26 + delta.length() * 0.08)


func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * p0 + 2.0 * u * t * p1 + t * t * p2
