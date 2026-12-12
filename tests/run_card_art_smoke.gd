extends SceneTree
## Art coverage and layout checks use the same HandCard component as the game.

const CatalogScript = preload("res://scripts/core/content_catalog.gd")
const CardScript = preload("res://scripts/ui/hand_card.gd")
const ArtScript = preload("res://scripts/ui/card_art.gd")
const LocalizationScript = preload("res://scripts/ui/localization.gd")
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var catalog := CatalogScript.new()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/card_art/manifest.json")) as Dictionary
	var entries: Array = manifest.get("cards", []) as Array
	_expect(entries.size() == 32, "Exactly 32 supplied illustrations must be registered.")
	var seen: Dictionary = {}
	for entry: Dictionary in entries:
		var logical_id := String(entry["card_id"])
		_expect(not seen.has(logical_id), "Duplicate art mapping: " + logical_id)
		seen[logical_id] = true
		var instances := catalog.staged_instance_ids_for_card(logical_id)
		_expect(not instances.is_empty(), "Art must map to a real card: " + logical_id)
		if instances.is_empty():
			continue
		var first := ArtScript.for_definition(catalog.resolve_card(instances[0]))
		_expect(first != null, "Texture must load: " + logical_id)
		_expect(first == ArtScript.for_definition(catalog.resolve_card(instances.back())), "Suit/rank copies must share art: " + logical_id)
	_expect(ArtScript.for_definition({"id": "rally_new"}) == null, "Unillustrated entries must not shift subsequent art mappings.")
	for language: String in ["zh_CN", "en"]:
		LocalizationScript.set_language(language)
		for card_definition: Dictionary in catalog.staged_cards:
			var logical_id := String(card_definition["id"])
			var definition := catalog.staged_card_instance(logical_id, 0)
			var preview: HandCard = CardScript.new() as HandCard
			preview.configure(definition, "♠ A", "体1 法0", "距离 1", false, 1.35, true)
			root.add_child(preview)
			await process_frame
			await process_frame
			preview.size = preview.custom_minimum_size
			await process_frame
			var content := preview.get_node("CardContent") as Control
			var footer := preview.find_child("CardRange", true, false) as Control
			var effect := preview.find_child("CardEffect", true, false) as Label
			_expect(preview.size.y < 660, "Expanded card must fit screen: " + logical_id)
			_expect(effect.size.y > 12 and effect.get_global_rect().end.y <= footer.get_global_rect().position.y, "Full effect must remain readable: " + logical_id)
			_expect(content.get_global_rect().encloses(footer.get_global_rect()), "Full effect must not push range outside card: " + logical_id)
			preview.queue_free()
			await process_frame
			var compact: HandCard = CardScript.new() as HandCard
			compact.configure(definition, _identity(definition), "", "距离 1", false, 1.35)
			root.add_child(compact)
			await process_frame
			await process_frame
			var compact_footer := compact.find_child("CardRange", true, false) as Control
			_expect(compact_footer.get_global_rect().end.y <= compact.get_global_rect().end.y, "Hand card must contain its footer: " + logical_id)
			compact.queue_free()
			await process_frame
	await _gallery(catalog)
	if failures.is_empty():
		print("CARD_ART_OK: 32 mappings, shared copy art, all %d cards in Chinese/English compact/full layout at 1.35x passed." % catalog.staged_cards.size())
		quit(0)
	else:
		for message: String in failures:
			push_error(message)
		quit(1)


func _gallery(catalog: RefCounted) -> void:
	var directory := OS.get_environment("BENGZHUI_ART_CAPTURE_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	LocalizationScript.set_language("zh_CN")
	var page := ColorRect.new()
	page.color = Color("0e131b")
	page.size = Vector2(1280, 720)
	root.add_child(page)
	var title := Label.new()
	title.text = "崩坠牌局 · 手绘卡面"
	title.position = Vector2(32, 22)
	title.add_theme_font_override("font", CardScript.CARD_FONT)
	title.add_theme_font_size_override("font_size", 28)
	page.add_child(title)
	var ids: Array[String] = ["slash_new", "crossfire_new", "tusk_new", "iron_body_new", "cleaver_new", "thorn_armor_new", "zero_day_bomb_new", "lost_path_new"]
	for index: int in ids.size():
		var card: HandCard = CardScript.new() as HandCard
		var definition := catalog.call("staged_card_instance", ids[index], 0) as Dictionary
		card.configure(definition, _identity(definition), "", "自身" if String(definition.get("target", "self")) == "self" else "距离%d" % int(definition.get("range", 1)), false, 1.0)
		card.position = Vector2(32 + (index % 4) * 198, 90 + floori(float(index) / 4.0) * 268)
		card.size = Vector2(180, 242)
		page.add_child(card)
	var sample: HandCard = CardScript.new() as HandCard
	sample.configure(catalog.call("staged_card_instance", "crowbar_new", 0) as Dictionary, "♦ K", "体0 法0", "自身", false, 1.0, true)
	sample.position = Vector2(872, 100)
	page.add_child(sample)
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(directory.path_join("card-art-gallery.png"))
	page.queue_free()
	await process_frame


func _identity(definition: Dictionary) -> String:
	var symbols := {"spades": "♠", "hearts": "♥", "diamonds": "♦", "clubs": "♣"}
	var rank := int(definition.get("rank", 0))
	return "%s %s" % [String(symbols.get(String(definition.get("suit", "")), "")), String({1: "A", 11: "J", 12: "Q", 13: "K"}.get(rank, str(rank)))]


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
