extends "res://tests/test_touch_course_ui.gd"

class AuditWindow extends "res://ui/main.gd":
	var exit_requests = 0
	func mobile_display() -> bool: return true
	func mobile_density() -> float: return 1.0
	func safe_pixel_rect() -> Rect2i: return Rect2i(get_window().position,get_window().size)
	func request_app_exit() -> void: exit_requests += 1

var captures = "--review-captures" in OS.get_cmdline_user_args()
var profiles_checked = 0

func snap(tag: String):
	if not captures: return
	await frames(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v42-"+context+"-"+tag+".png")

func tap(name: String):
	var target = game.find_child(name,true,false)
	if not expect(is_instance_valid(target),"Missing "+name): return
	var parent = target.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			for i in 14:
				if parent.get_global_rect().grow(1).encloses(target.get_global_rect()): break
				await swipe(parent,-1.0 if target.get_global_rect().end.y > parent.get_global_rect().end.y else 1.0)
		parent = parent.get_parent()
	await super.tap(name)

func android_back(expected_exits: int = 0):
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(8)
	expect(game.exit_requests == expected_exits,"Android Back requested an unexpected exit")

func key(code: Key):
	for down in [true,false]:
		var event = InputEventKey.new(); event.keycode = code; event.pressed = down
		root.push_input(event,true)
		await frames(2)

func bounds():
	await frames(10)
	var screen = game.get_global_rect().grow(1)
	for name in ["OpenCountry","OpenMenu","NextTurn"]:
		var target = game.find_child(name,true,false)
		expect(target and screen.encloses(target.get_global_rect()),"Overflow after resize: "+name)
	if is_instance_valid(game.future_overlay) and game.future_overlay.has_meta("utility_card"):
		expect(screen.encloses(game.future_overlay.get_meta("utility_card").get_global_rect()),"Sheet overflow")
		scan(game.future_overlay)

func flow(dim: Vector2i, language: String):
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	root.size = dim
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(AuditWindow)
	var path = "res://.local/navigation-edges-"+("native-" if captures else "headless-")+context+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2); prefs.set_value("start","language",language)
	prefs.set_value("course","offered",true)
	prefs.set_value("sound","music",0); prefs.set_value("sound","effects",0)
	prefs.save(GameText.settings_path(path))
	root.add_child(game); await frames()
	var s = GameSession.new(42,null,true); s.save_path = path
	game.enter_game(s); await frames()
	expect(not quit_on_go_back,"Android still uses automatic exit on Back")
	var untouched = s.serialized_game()
	# In-category and sub-menu navigation retain selection and do not buy or advance.
	await tap("OpenMenu"); await tap("MenuTab_1"); await tap("MenuSound")
	await tap("Sound_effects_25")
	expect(game.utility_history.size() == 1,"Changing sound inserted a duplicate history entry")
	await android_back()
	expect(game.overlay_kind == "menu" and game.menu_page == 1,"Back from sound lost Settings")
	await key(KEY_ESCAPE)
	expect(not is_instance_valid(game.future_overlay),"Escape did not close the root menu")
	await tap("OpenCountry"); await tap("CountryGoals")
	game.show_text("Энергия","Энергия"); await frames()
	await android_back()
	expect(not game.report_dialog.visible and game.overlay_kind == "goals","Back skipped the top explanation")
	await android_back()
	expect(game.overlay_kind == "country" and game.country_page == 0,"Goals did not return to Country")
	await tap("CountryTab_1"); await tap("CountryEconomy")
	expect(game.overlay_kind == "guide","Economy reference missing")
	for control in game.content_margin.find_children("*","Control",true,false):
		expect(control.focus_mode == Control.FOCUS_NONE,"Keyboard can reach gameplay behind the reference")
	for i in 12:
		await key(KEY_TAB)
		var focus = root.gui_get_focus_owner()
		expect(focus != null and game.future_overlay.is_ancestor_of(focus),"Tab escaped the modal reference")
	await tap("GuideBack")
	expect(game.overlay_kind == "country" and game.country_page == 1,"Reference lost the parent category")
	await android_back()
	game.select_region(0); await frames(); await android_back()
	expect(game.narrow_page == 0,"Back did not return from the district to the map")
	game.open_road_preview(); await frames(); await android_back()
	expect(not game.choosing_road and not is_instance_valid(game.future_overlay),"Back did not cancel the road preview")
	game.start_course(); await frames(); await android_back()
	expect(not is_instance_valid(game.play_course),"Back did not skip the course")
	game.open_island_setup(17,true); await frames()
	game.island_setup.request_start(); await frames()
	expect(game.island_setup.confirm.visible,"New island lacks replacement confirmation")
	await android_back()
	expect(is_instance_valid(game.island_setup) and not game.island_setup.confirm.visible,"Back skipped the confirmation layer")
	await android_back(); await android_back()
	expect(not is_instance_valid(game.island_setup) and not is_instance_valid(game.future_overlay),"Setup cancellation did not return through the menu")
	expect(s.serialized_game() == untouched,"Read-only navigation changed world, plan or preferences")
	if dim == Vector2i(374,873):
		# Both endpoints were previously classed as 'narrow', so no reflow ran.
		for next_size in [Vector2i(820,900),Vector2i(600,900),Vector2i(759,900),Vector2i(760,900),Vector2i(740,824),Vector2i(740,600),Vector2i(740,320)]:
			root.size = next_size; await bounds()
			if next_size == Vector2i(600,900): await snap("resize")
		root.size = dim; await frames(10)
	# A queued goal opens its plan, not a second order.
	expect(s.queue_command(Catalog.market_road_order(true)).is_empty(),"Road plan failed")
	game.render(); await frames()
	var pending = s.queued.duplicate(true)
	await tap("OpenGoals"); await tap("GoalOpen_roads")
	expect(game.overlay_kind == "plan" and s.queued == pending,"Queued road did not open its plan")
	await android_back(); expect(game.overlay_kind == "goals","Plan lost its Goals parent")
	await android_back()
	await settle()
	s.queue_command({"type":"borrow","amount":150})
	s.queue_command({"type":"project","region":1,"project":"power"})
	s.queue_command({"type":"security","action":"food_pact"})
	for i in 3: await settle()
	var built = s.serialized_game()
	expect(s.state.regions[1].built.power == 1 and s.state.regions[1].extra_energy == 0,"Power fixture has already generated")
	var previous_selection: String = game.selected_project
	await tap("OpenGoals"); await tap("GoalOpen_power")
	expect(game.overlay_kind == "goal_power" and game.selected_project == previous_selection,"Built station offered another project")
	await bounds(); await snap("power")
	await tap("GoalPowerWhy"); await android_back()
	expect(game.overlay_kind == "goal_power","Power explanation lost the station card")
	await android_back(); await android_back()
	expect(s.serialized_game() == built,"Checking a built station changed the plan")
	# The system menu remains a system menu in an alternative, without main-save actions.
	s.queue_command({"type":"tax","value":30})
	var original = s.serialized_game()
	game.begin_alternative(0); await frames()
	var main_file = FileAccess.get_file_as_bytes(path)
	var trial = game.session.serialized_game()
	game.menu_page = 0
	await tap("OpenMenu")
	expect(game.overlay_kind == "menu","Menu opened comparison instead of settings")
	for forbidden in ["MenuSave","MenuLoad","MenuTransfer","MenuNewWorld"]:
		expect(game.future_overlay.find_child(forbidden,true,false) == null,"Experiment exposes main-save action "+forbidden)
	await snap("trial-menu")
	await tap("MenuTab_1"); await tap("MenuSound"); await android_back()
	var other = 1 if language == "ru" else 0
	game.future_overlay.find_child("Language",true,false).item_selected.emit(other); await frames()
	var settings = ConfigFile.new(); settings.load(GameText.settings_path(path))
	expect(settings.get_value("start","language") == GameText.LANGUAGES[other],"Trial language was written to an orphan settings file")
	game.future_overlay.find_child("Language",true,false).item_selected.emit(1-other); await frames()
	expect(game.session.serialized_game() == trial and FileAccess.get_file_as_bytes(path) == main_file,"Trial settings changed the main save or simulation")
	await tap("MenuTab_0"); await tap("MenuReturnMain")
	expect(game.main_campaign == null and game.session.serialized_game() == original,"Return from trial lost the main plan")
	# Loading older saves resets navigation derived from a different island.
	var old = GameSession.new(42); old.save_path = path; old.tutorial_enabled = false
	old.queue_command({"type":"tax","value":30})
	expect(old.save_game().is_empty(),"Old-save fixture failed")
	game.goal_focus = "port"; game.selected_region = 2; game.selected_security = "campaign"
	game.ferry_expanded = true; game.start_course(); await frames()
	game.load_game(); await frames()
	expect(game.session.state == old.state and game.session.queued == old.queued and not game.session.tutorial_enabled,"Load changed the old save")
	expect(game.goal_focus == "" and game.selected_region == 0 and game.selected_security == "" and not game.ferry_expanded and not is_instance_valid(game.play_course),"Old navigation survived loading")
	# Unfinished goals at the turn limit lead to results, while a won fair can still start a chapter.
	var ended = GameSession.new(42,null,true); ended.save_path = path
	for i in Catalog.MAX_TURNS:
		if not ended.state.event.is_empty(): ended.queue_command({"type":"event","id":ended.state.event.id,"choice":"wait"})
		expect(ended.advance().is_empty(),"Ending fixture failed")
	game.enter_game(ended); await frames()
	await tap("OpenGoals"); await bounds(); await snap("ended")
	expect(IslandGoals.progress(ended.state).phase == "ended","Finished game still asks to build")
	for goal in IslandGoals.NAMES: expect(game.find_child("GoalOpen_"+goal,true,false).disabled,"Ended goal is actionable")
	await tap("GoalResults")
	expect(game.overlay_kind == "future","Ended goal did not open results")
	await android_back(); expect(game.overlay_kind == "goals","Results lost the end-goals parent")
	await android_back()
	var chapter = preload("res://tests/test_new_chapter.gd").developed()
	chapter.save_path = path
	chapter.queue_command({"type":"island_goal","value":"harvest"})
	for i in 80:
		if chapter.state.has("chapter") and chapter.state.turn >= Simulation.turn_limit(chapter.state): break
		if not chapter.state.event.is_empty(): chapter.queue_command({"type":"event","id":chapter.state.event.id,"choice":"wait"})
		if IslandChapter.needs_choice(chapter.state): chapter.queue_command({"type":"chapter_choice","choice":"small" if chapter.state.chapter.stage == 0 else "pass"})
		if not expect(chapter.advance().is_empty(),"Could not reach the chapter ending"): break
	game.enter_game(chapter); await frames()
	await tap("OpenGoals"); await bounds()
	expect(IslandGoals.progress(chapter.state).caption == "Глава завершена","Unfinished chapter still asks to continue")
	expect(game.future_overlay.find_child("ChapterResults",true,false) != null,"Chapter ending has no results action")
	expect(game.future_overlay.find_children("Chapter_*","Button",true,false).is_empty(),"Chapter ending still offers a decision")
	await tap("ChapterResults"); await android_back()
	expect(game.overlay_kind == "goals","Chapter results lost the goals parent")
	await android_back()
	game.open_title(); await frames()
	game.title_screen.open_settings(); await frames(); await android_back()
	expect(not game.title_screen.settings_sheet.visible,"Back did not close title settings")
	await android_back(1)
	game.free(); await frames()
	profiles_checked += 1
	for suffix in ["",".bak",".tmp",".settings.cfg",".experiment",".experiment.bak",".experiment.settings.cfg"]: DirAccess.remove_absolute(path+suffix)

func run():
	for language in ["ru","en"]:
		for dim in [Vector2i(320,568),Vector2i(374,873),Vector2i(740,824),Vector2i(568,320)]:
			if "--review-quick" in OS.get_cmdline_user_args() and dim != Vector2i(374,873): continue
			await flow(dim,language)
	var extended = preload("res://tests/test_new_chapter.gd").developed()
	while extended.state.turn < Catalog.MAX_TURNS:
		if not extended.state.event.is_empty(): extended.queue_command({"type":"event","id":extended.state.event.id,"choice":"wait"})
		extended.advance()
	expect(IslandChapter.available(extended.state) and IslandGoals.progress(extended.state).phase == "won","Turn limit hid an earned new chapter")
	root.get_node("GameAudio").queue_free(); await frames()
	print("NAVIGATION_EDGES: ",profiles_checked," profiles, ",clicks," touch taps, ",swipes," swipes, ",failures," failures")
	quit(1 if failures else 0)
