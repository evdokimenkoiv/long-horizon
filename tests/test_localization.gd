extends SceneTree

var failures = 0
var visited = 0
var game
var cyrillic = RegEx.create_from_string("[А-Яа-яЁё]")
var path = "res://.local/locale-test-%d.json" % Time.get_ticks_usec()

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func english(value: String) -> void:
	if value != "Русский":
		expect(not cyrillic.search(value), "Untranslated text: " + value)

func inspect_screen(node: Node) -> void:
	for control in node.find_children("*","Control",true,false):
		if not control.is_visible_in_tree(): continue
		if control is Label or control is Button or control is RichTextLabel:
			english(control.atr(control.text))
			var font_key = "normal_font" if control is RichTextLabel else "font"
			expect(control.get_theme_font(font_key).get_font_name() == GameText.FACE.get_font_name(), "Different font on " + str(control.get_path()))
			visited += 1
		english(control.atr(control.tooltip_text))
		english(control.atr(control.accessibility_name))
		if control is OptionButton:
			for i in control.item_count: english(control.atr(control.get_item_text(i)))

func wait_layout() -> void:
	for i in 3: await process_frame

func contrast(ink: Color, paper: Color) -> float:
	var fg = ink.srgb_to_linear().get_luminance()
	var bg = paper.srgb_to_linear().get_luminance()
	return (maxf(fg,bg) + 0.05) / (minf(fg,bg) + 0.05)

func run() -> void:
	var settings = ConfigFile.new()
	settings.set_value("course","offered",true)
	settings.set_value("start","language","ru")
	settings.set_value("start","intro_mode",2)
	settings.save(GameText.settings_path(path))
	game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = path
	root.add_child(game)
	var menu = game.title_screen
	menu.open_settings()
	menu.language_choice.select(1)
	menu.seed_field.text = "42"
	menu.save_settings()
	expect(TranslationServer.get_locale() == "en", "Title did not apply English")
	inspect_screen(menu)
	var letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	letters += "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя"
	for char_value in letters:
		expect(GameText.FACE.has_char(char_value.unicode_at(0)), "Missing letter " + char_value)
	root.size = Vector2i(320,740)
	await wait_layout()
	menu.request_new()
	var setup = game.island_setup
	for editing in [false,true]:
		if editing: setup.edit_button.pressed.emit()
		for i in 8: await process_frame
		inspect_screen(setup)
		var screen = Rect2(Vector2.ZERO,game.size).grow(1)
		expect(screen.encloses(setup.sheet.get_global_rect()) and screen.encloses(setup.play_button.get_global_rect()),"Island setup exceeded the cover screen")
		var scroll_area = setup.body.get_parent().get_global_rect().grow(1)
		for summary in setup.summary_labels:
			expect(scroll_area.encloses(summary.get_global_rect()),"Starting forecast is clipped in English")
	game.island_setup.play_button.pressed.emit()
	for state_name in ["normal","disabled","hover","pressed"]:
		var style = game.theme.get_stylebox(state_name,"Button")
		var color_name = "font_color" if state_name == "normal" else ("font_%s_color" % state_name)
		expect(contrast(game.theme.get_color(color_name,"Button"),style.bg_color) >= 4.5, "Button contrast: " + state_name)
	for pair in [[game.INK,game.PAPER],[game.MUTED,game.PAPER],[game.GREEN,Color("cfeada")],[game.WARNING_INK,Color("d9e6dc")],[game.PAPER,Color("184e53")]]:
		expect(contrast(pair[0],pair[1]) >= 4.5, "Text contrast: " + str(pair))
	root.size = Vector2i(320,740)
	await wait_layout()
	inspect_screen(game)
	expect(game.world_map.badge_text(0) == "Fields", "Narrow map label")
	game.open_road_preview()
	await wait_layout()
	inspect_screen(game)
	expect(game.food_scene.tr(game.food_scene.caption).contains("crew"), "Road scene forecast")
	game.extra_road_crew = true
	game.confirm_market_road()
	var state = game.session.state.duplicate(true)
	var queued = game.session.queued.duplicate(true)
	game.open_utility("menu")
	game.future_overlay.find_child("MenuTab_1",true,false).pressed.emit()
	game.future_overlay.find_child("Language",true,false).item_selected.emit(0)
	expect(TranslationServer.get_locale() == "ru" and game.world_map.badge_text(0) == "Поля", "Return to Russian")
	game.future_overlay.find_child("Language",true,false).item_selected.emit(1)
	expect(game.session.state == state and game.session.queued == queued, "Language switch changed the planned turn")
	game.close_future()
	game.next_turn()
	expect(game.session.state.turn == 1 and game.session.state.regions[0].built.roads == 1, "English road order did not run")
	for entry in game.session.state.log + game.session.state.report.news: english(GameText.message(entry))
	inspect_screen(game)
	game.session.tutorial_enabled = false
	for i in 4:
		game.current_tab = i
		game.narrow_page = i+1
		game.render()
		await wait_layout()
		inspect_screen(game)
	for i in 4:
		game.open_budget(i)
		inspect_screen(game)
	for item in ["energy","services","fuel","materials","equipment","food"]:
		game.show_resource(item)
		english(game.report_content.text)
		game.report_dialog.hide()
	game.show_mood()
	english(game.report_content.text)
	game.report_dialog.hide()
	for kind in ["country","menu","details","plan"]:
		game.open_utility(kind)
		inspect_screen(game.future_overlay)
		game.close_future()
	for status in ["Мало еды","Мало денег"]:
		game.world_map.market.food = status
		game.open_utility("market")
		inspect_screen(game.future_overlay)
		game.close_future()
	game.show_guide()
	inspect_screen(game.future_overlay)
	game.close_future()
	game.show_epilogue()
	inspect_screen(game.future_overlay)
	game.close_future()
	game.session.save_game()
	var saved = game.session.state.duplicate(true)
	game.free()
	game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = path
	root.add_child(game)
	expect(TranslationServer.get_locale() == "en", "Language did not survive restart")
	inspect_screen(game.title_screen)
	game.continue_from_title()
	expect(game.session.state == saved, "Could not continue the same save in English")
	# Old saves contain the original rendered sentences, including compound news.
	var future = GameSession.new(42)
	for turn in 20:
		if turn == 0:
			future.queue_command(Catalog.market_road_order(true))
			future.queue_command({"type":"project","region":1,"project":"power"})
			future.queue_command({"type":"security","action":"talk"})
			future.queue_command({"type":"tax","value":30})
			future.queue_command({"type":"support","value":15})
		if turn == 1: future.queue_command({"type":"security","action":"food_pact"})
		if not future.state.event.is_empty():
			future.queue_command({"type":"event","id":future.state.event.id,"choice":"wait"})
		expect(future.advance().is_empty(), "Could not advance fixture")
		for line in future.state.report.news + future.state.log: english(GameText.message(line))
	for spec in Catalog.events()+[Catalog.GRAIN_OFFER]:
		for key in ["title","body","help","wait"]: english(GameText.message(spec[key]))
	expect(visited > 150, "Too few visible UI elements inspected")
	game.free()
	for suffix in ["",".bak",".settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("LOCALIZATION_TESTS: %d visible controls, %d failures" % [visited,failures])
	quit(1 if failures else 0)
