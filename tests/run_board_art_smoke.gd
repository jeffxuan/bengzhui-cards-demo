extends SceneTree

const MainScreen := preload("res://scripts/Main.gd")
const Match := preload("res://scripts/core/match_state.gd")
const Command := preload("res://scripts/core/match_command.gd")
const Localize := preload("res://scripts/ui/localization.gd")
const TRAP := Vector2i(6, 8)
const EVENT := Vector2i(7, 7)
const OUTER := Vector2i(1, 10)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := MainScreen.new()
	root.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	main.settings["text_scale"] = 1.0
	main.settings["reduced_motion"] = true
	Localize.set_language("zh_CN")
	main._set_text_scale(1.0)
	var match_state := Match.new(main.rules, main.catalog, ["k", "shya", "ginger", "signal"], 4603)
	if not match_state.submit_command(Command.make(Command.SWITCH_PROFESSION, 0)):
		_fail("Unable to start the capture match.")
		return
	match_state.drain_events()
	match_state.wealth_tiles.assign([Vector2i(4, 5), Vector2i(9, 5), Vector2i(5, 11)])
	match_state.trap_tiles.assign([TRAP, Vector2i(6, 6), OUTER, Vector2i(9, 9)])
	match_state.event_tiles.assign([EVENT, Vector2i(5, 6), Vector2i(10, 5), Vector2i(4, 10)])
	match_state.players[0]["position"] = TRAP
	match_state.players[1]["position"] = EVENT
	match_state.players[2]["position"] = OUTER
	match_state.players[3]["position"] = Vector2i(10, 6)
	match_state.players[0]["hand"] = ["slash_new#001", "iron_body_new#001", "shockwave_new#001", "thunderstorm_new#001"]
	main.state = match_state
	main._build_match_screen()
	main._refresh_match_ui()
	var board := main.board_view as BoardView3D
	if not board.use_legacy_board_art:
		if not _matching_tile(board, TRAP, "trap") or not _matching_tile(board, EVENT, "event"):
			_fail("Special tile meshes must remain visible under a player.")
			return
		if board.tile_props.has(_key(TRAP)) or board.tile_props.has(_key(EVENT)):
			_fail("Special tiles must not need stand-alone props.")
			return
	var output := OS.get_environment("BENGZHUI_BOARD_CAPTURE_DIR")
	if not await _capture(output, "occupied"):
		return
	main._select_card("slash_new#001")
	if not board.target_ids.has(1) or not board.range_cells.has(EVENT):
		_fail("The attack preview must cover the occupied event tile.")
		return
	if not await _capture(output, "targeting"):
		return
	main._cancel_aim()
	match_state.players[2]["alive"] = false
	match_state._collapse_board()
	main._collect_events()
	main._refresh_match_ui()
	if match_state.active_bounds().size != Vector2i(11, 11) or (board.tile_nodes[_key(OUTER)]["floor"] as Node3D).visible:
		_fail("The eliminated outer area must hide its tile meshes.")
		return
	if not board.use_legacy_board_art:
		if not _matching_tile(board, TRAP, "trap") or not _matching_tile(board, EVENT, "event"):
			_fail("Collapsing the edge must preserve interior special tile meshes.")
			return
	if not await _capture(output, "collapsed"):
		return
	main.queue_free()
	await process_frame
	print("BOARD_ART_OK: occupied special tiles, attack targeting and 15→11 collapse.")
	quit(0)


func _matching_tile(board: BoardView3D, cell: Vector2i, expected: String) -> bool:
	var visual := board.tile_nodes[_key(cell)]["floor"] as MeshInstance3D
	return visual.visible and visual.mesh != null and visual.mesh == board.board_tile_meshes[expected]


func _key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]


func _capture(directory: String, filename: String) -> bool:
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return true
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(directory.path_join(filename + ".png"))
	if error != OK:
		_fail("Could not save board capture: " + filename)
		return false
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
