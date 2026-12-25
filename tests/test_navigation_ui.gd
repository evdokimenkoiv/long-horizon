extends "res://tests/test_touch_course_ui.gd"

var profiles_checked = 0
var captures = "--navigation-captures" in OS.get_cmdline_user_args()

func snap(tag: String):
	if not captures: return
	await frames(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v41-nav-"+context+"-"+tag+".png")

func goal_count(expected: int, phase: String):
	var p = game.find_child("GoalProgress",true,false)
	expect(p is Label and not p is BaseButton,"Progress is an ambiguous page button")
	expect(p.get_meta("phase") == phase,"Progress has the wrong phase")
	var expected_copy = GameText.format("Готово: %d из 3" if phase == "building" else "Ходов подряд: %d из 3",expected)
	expect(p.text == expected_copy,"Displayed progress did not match completed outcomes: "+p.text)

func inspect_card():
	await frames(12)
	var card = game.future_overlay.get_meta("utility_card")
	expect(game.get_global_rect().grow(1).encloses(card.get_global_rect()),"Sheet exceeded the viewport")
	var scroll = card.find_child("SheetScroll",true,false)
	var content = scroll.get_child(0)
	expect(scroll.size.y-content.get_combined_minimum_size().y <= 3,"Sheet has unnecessary empty space")
	expect(card.get_global_rect().encloses(game.find_child("SheetClose",true,false).get_global_rect()),"Sheet close is not reachable")
	scan(card)
	await inspect_scroll(scroll,"Navigation sheet")

func flow(dim: Vector2i, language: String):
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	root.size = dim
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(MobileWindow)
	var path = "res://.local/navigation-"+("native-" if captures else "headless-")+context+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2); prefs.set_value("start","language",language)
	prefs.set_value("course","offered",true)
	prefs.set_value("sound","music",0); prefs.set_value("sound","effects",0)
	prefs.save(GameText.settings_path(path))
	root.add_child(game); await frames()
	var s = GameSession.new(42,null,true); s.save_path = path
	game.enter_game(s); await frames(10)
	var before = s.state.duplicate(true)
	goal_count(0,"building")
	await snap("map-start")
	await tap("OpenCountry")
	for page in 2:
		await tap("CountryTab_%d" % page)
		await inspect_card()
		expect(game.find_child("CountryTab_%d" % page,true,false).button_pressed,"Current country tab is not marked")
		expect(game.find_child("CountryChoices",true,false).columns == (2 if dim.x >= 620 else 1),"Category-dependent grid")
		for forbidden in ["CountrySound","CountryMenu","MenuSave","MenuTab_0"]:
			expect(game.future_overlay.find_child(forbidden,true,false) == null,"Settings leaked into game navigation")
		await snap("country-%d" % page)
	# Folding keeps the selected category and uses the same rule on every page.
	root.size = Vector2i(740,824) if dim.x < 620 else Vector2i(374,873)
	await frames(12)
	expect(game.country_page == 1 and game.overlay_kind == "country","Fold lost category")
	expect(game.find_child("CountryChoices",true,false).columns == (2 if root.size.x >= 620 else 1),"Fold retained old columns")
	await inspect_card()
	root.size = dim; await frames(12)
	await tap("SheetClose")
	await tap("OpenMenu")
	for page in 2:
		await tap("MenuTab_%d" % page)
		await inspect_card()
		expect(game.find_child("MenuTab_%d" % page,true,false).button_pressed,"Current system tab is not marked")
		expect(game.find_child("SystemChoices",true,false).columns == (2 if dim.x >= 620 else 1),"System grid differs from country")
		for forbidden in ["CountryAction_0","CountryGoals","CountryAlbum","StartCourse"]:
			expect(game.future_overlay.find_child(forbidden,true,false) == null,"Game actions leaked into system menu")
		await snap("menu-%d" % page)
	if dim == Vector2i(374,873):
		await tap("MapGuidance")
		var saved = GameSession.new(42); saved.save_path = path
		expect(saved.load_game().is_empty() and not saved.tutorial_enabled,"Guidance setting was not saved")
		expect(saved.state == before and saved.queued.is_empty(),"Saving a preference changed gameplay")
		await tap("MapGuidance")
		expect(saved.load_game().is_empty() and saved.tutorial_enabled,"Guidance could not be restored")
	await tap("SheetClose")
	await tap("OpenGoals")
	await inspect_card(); await snap("goals-start")
	expect(s.tutorial_enabled and s.state == before and s.queued.is_empty(),"Navigation changed guidance, time or the world")
	# Goal cards navigate; tapping one never silently buys a project.
	await tap("GoalOpen_roads")
	expect(game.choosing_road and s.queued.is_empty(),"Road goal did not open a preview")
	game.choosing_road = false; game.render(); await frames()
	goal_count(0,"building")
	# Execute real orders. Plans and ongoing construction do not earn a tick.
	expect(s.queue_command(Catalog.market_road_order(true)).is_empty(),"Road plan rejected")
	game.render(); await frames(); goal_count(0,"building")
	expect(IslandGoals.status(s,"roads") == "В плане · ещё не выполнено","Plan presented as completed")
	await settle(); goal_count(1,"building")
	await snap("one-complete")
	expect(s.queue_command({"type":"project","region":1,"project":"power"}).is_empty(),"Power plan rejected")
	expect(s.queue_command({"type":"security","action":"food_pact"}).is_empty(),"Food plan rejected")
	game.render(); await frames(); goal_count(1,"building")
	await settle(); goal_count(2,"building")
	expect(IslandGoals.status(s,"power") == GameText.format("Строится · осталось ходов: %d",2),"Power counted before construction finished")
	await settle(); goal_count(2,"building")
	await settle(); goal_count(2,"building")
	expect(IslandGoals.status(s,"power") == "Построена · ждём электричество","Built station incorrectly promised electricity this turn")
	await settle()
	expect(Simulation.island_results(s.state).size() == 3,"Expected road, light and delivered food")
	expect(game.find_child("GoalProgress",true,false).get_meta("phase") == "stability","Preparation never advanced to the three-turn challenge")
	await tap("OpenGoals"); await inspect_card(); await snap("goals-stability")
	for key in IslandGoals.NAMES:
		expect(game.find_child("GoalOpen_"+key,true,false).disabled,"Completed goal invites another purchase")
	await tap("SheetClose")
	# Legacy saves with guidance off retain that preference: Goals does not toggle it.
	s.tutorial_enabled = false; game.render(); await frames()
	var old_world = s.state.duplicate(true)
	await tap("OpenGoals"); await tap("SheetClose")
	expect(not s.tutorial_enabled and s.state == old_world,"Goal button changed the saved guidance mode")
	game.free(); await frames()
	profiles_checked += 1
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(path+suffix)

func run():
	for language in ["ru","en"]:
		for dim in PROFILES+[Vector2i(568,320),Vector2i(740,320)]:
			if "--navigation-short" in OS.get_cmdline_user_args() and dim.y != 320: continue
			if "--navigation-fold" in OS.get_cmdline_user_args() and dim != Vector2i(374,873): continue
			await flow(dim,language)
	# Stage labels explain a reset and a won/continued game without stale 1/3.
	var state = GameSession.new(42).state
	state.island_results = {"roads":1,"power":5,"port":2}
	state.prosperity_turn = 9
	expect(IslandGoals.progress(state).phase == "won","Won game retains a preparation counter")
	state.erase("prosperity_turn"); state.stable_quarters = 2
	expect(IslandGoals.progress(state).count == 2,"Stable streak missing")
	state.stable_quarters = 0
	expect(IslandGoals.progress(state).count == 0,"Broken streak retained old progress")
	state.prosperity_turn = state.turn
	IslandChapter.choose(state,"harvest")
	expect(IslandGoals.progress(state).phase == "chapter","New chapter keeps the old fair goal")
	root.get_node("GameAudio").queue_free(); await frames(8)
	print("NAVIGATION_UI: ",profiles_checked," profiles, ",clicks," touch taps, ",surfaces," sheets, ",failures," failures")
	quit(1 if failures else 0)
