extends Control

const PORTRAIT := preload("res://assets/skill_art/q_thunderstorm_gemini.jpg")
const BRASS := Color("d2a876")
const INK := Color("fff0da")
const STATIC_HOLD := 0.62

var compact := false
var static_cue := false
var usable_width := 0.0
var caption := ""
var typeface: Font
var elapsed := 0.0
var duration := 0.0
var accent := BRASS
var symbol: Texture2D
var artwork: Texture2D
var subtitle := ""


func play(label_text: String, label_font: Font, side_width: float, seconds: float, short: bool, still: bool = false, tint: Color = BRASS, icon: Texture2D = null, portrait: Texture2D = PORTRAIT, detail: String = "") -> void:
	caption = label_text
	typeface = label_font
	usable_width = side_width
	compact = short
	static_cue = still
	elapsed = 0.0
	duration = STATIC_HOLD if still else seconds
	accent = tint
	symbol = icon
	artwork = portrait
	subtitle = detail
	show()
	set_process(true)
	queue_redraw()


func stop() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		stop()
	else:
		queue_redraw()


func _draw() -> void:
	if typeface == null or elapsed >= duration:
		return
	var progress := clampf(elapsed / 0.09, 0.0, 1.0)
	if not subtitle.is_empty() and not compact:
		_draw_illustrated_banner(progress)
		return
	var slide := 0.0 if static_cue else -48.0 * pow(1.0 - progress, 3.0)
	var opacity := 1.0 if static_cue else minf(1.0, (duration - elapsed) / 0.085)
	var width := minf(300.0, usable_width)
	var height := width * 0.67
	if compact:
		width = minf(width, 220.0)
		height = 48.0
	var start := Vector2(14.0 + slide, maxf(18.0, (size.y - height) * 0.39))
	var edge := Vector2(width, 0.0)
	var bottom := Vector2(0.0, height)
	var bevel := minf(28.0, width * 0.12)
	var right_top := start + edge
	var right_bottom := start + edge + bottom - Vector2(bevel, 0.0)
	var shape := PackedVector2Array([start, right_top, right_bottom, start + bottom])
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2(1.0 - bevel / width, 1.0), Vector2.DOWN])
	if not compact:
		draw_colored_polygon(shape, Color(1.0, 1.0, 1.0, opacity), uv, artwork)
	else:
		draw_colored_polygon(shape, Color(0.10, 0.065, 0.06, 0.94 * opacity))
	var text_top := start + Vector2(0.0, height - 46.0)
	if not compact:
		var text_edge := right_bottom.lerp(right_top, 46.0 / height)
		draw_colored_polygon(PackedVector2Array([text_top, text_edge, right_bottom, start + bottom]), Color(0.105, 0.060, 0.055, 0.88 * opacity))
	draw_polyline(PackedVector2Array([start, right_top, right_bottom, start + bottom]), Color(accent, opacity), 1.3, true)
	var text_x := 15.0
	if symbol != null:
		draw_circle(start + Vector2(25.0, 24.0), 12.0, Color(accent, opacity), true, -1.0, true)
		draw_texture_rect(symbol, Rect2(start + Vector2(17.0, 16.0), Vector2(16.0, 16.0)), false, Color(1.0, 1.0, 1.0, opacity))
		text_x = 45.0
	var available := width - bevel - text_x - 8.0
	var text_size := 22
	while text_size > 12 and typeface.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x > available:
		text_size -= 1
	draw_string(typeface, text_top + Vector2(text_x, 24.0 + text_size * 0.27), caption, HORIZONTAL_ALIGNMENT_LEFT, available, text_size, Color(INK, opacity))


func _draw_illustrated_banner(progress: float) -> void:
	var width := minf(usable_width, clampf(size.y * 0.87, 220.0, 480.0))
	var height := width * 0.67
	var slide := 72.0 * pow(1.0 - progress, 3.0)
	var opacity := minf(1.0, (duration - elapsed) / 0.13)
	var start := Vector2(14.0 - slide, maxf(12.0, (size.y - height) * 0.43))
	var top_right := start + Vector2(width, 0)
	var bottom_right := start + Vector2(width - 48.0, height)
	var bottom_left := start + Vector2(0, height)
	var shape := PackedVector2Array([start, top_right, bottom_right, bottom_left])
	var bottom_u := 1.0 - 48.0 / width
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2(bottom_u, 0.90), Vector2(0, 0.90)])
	draw_colored_polygon(shape, Color(1, 1, 1, opacity), uv, artwork)
	var band_left := bottom_left - Vector2(0, 67)
	var band_right := bottom_right.lerp(top_right, 67.0 / height)
	var band := PackedVector2Array([band_left, band_right, bottom_right, bottom_left])
	var fade := PackedColorArray([Color(0.16, 0.044, 0.032, 0.74 * opacity), Color(0.16, 0.044, 0.032, 0.74 * opacity), Color(0.07, 0.022, 0.02, opacity), Color(0.07, 0.022, 0.02, opacity)])
	draw_polygon(band, fade)
	draw_line(top_right, bottom_right, Color(accent, opacity * 0.7), 1.5, true)
	draw_line(bottom_left, bottom_left + Vector2(width * 0.34, 0), Color(accent, opacity), 2.0, true)
	var text_width := width - 64.0
	var title_size := 30 if width >= 300.0 else 23
	while title_size > 15 and typeface.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > text_width:
		title_size -= 1
	draw_string(typeface, band_left + Vector2(16, 30), caption, HORIZONTAL_ALIGNMENT_LEFT, text_width, title_size, Color(INK, opacity))
	draw_string(typeface, band_left + Vector2(16, 53), subtitle, HORIZONTAL_ALIGNMENT_LEFT, text_width, 15, Color(accent.lightened(0.36), opacity))
