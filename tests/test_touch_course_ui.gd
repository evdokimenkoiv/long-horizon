extends "res://tests/test_chapter_ui.gd"

var swipes = 0
var surfaces = 0
var course_steps = 0
var native_capture = "--touch-captures" in OS.get_cmdline_user_args()

func snap(tag: String):
	if not native_capture: return
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v41-"+context+"-"+tag+".png")

func finger_at(point: Vector2, down: bool, index=0, canceled=false, viewport=null):
	var e = InputEventScreenTouch.new()
	e.index = index; e.position = point; e.pressed = down; e.canceled = canceled
	if viewport != null and viewport != root: viewport.push_input(e,true)
	else: Input.parse_input_event(e)
	await frames(2)

func tap(name: String):
	var target = game.find_child(name,true,false)
	if not expect(is_instance_valid(target) and target.is_visible_in_tree(),"Missing "+name): return
	var rect: Rect2 = target.get_global_rect()
	expect(game.get_global_rect().grow(1).encloses(rect),"Unreachable touch target "+name+str(rect))
	expect(rect.size.x >= 44 and rect.size.y >= 44,"Small touch target "+name)
	await finger_at(rect.get_center(),true)
	await finger_at(rect.get_center(),false)
	clicks += 1
	await frames(4)

func swipe(scroll: ScrollContainer, direction=-1.0, start=Vector2.INF, stop_inertia=true):
	var rect = scroll.get_global_rect().intersection(game.get_global_rect())
	var point: Vector2 = rect.position+Vector2(rect.size.x*.4,rect.size.y*(.8 if direction < 0 else .2)) if start == Vector2.INF else start
	var distance = minf(170,rect.size.y*.55)
	var viewport = scroll.get_viewport()
	await finger_at(point,true,0,false,viewport)
	for i in 12:
		var e = InputEventScreenDrag.new()
		e.index = 0; e.relative = Vector2(0,direction*distance/12); point += e.relative
		e.position = point; e.velocity = e.relative*30
		if viewport != root: viewport.push_input(e,true)
		else: Input.parse_input_event(e)
		await frames(2)
	await finger_at(point,false,0,false,viewport)
	await frames(4)
	if is_instance_valid(scroll) and stop_inertia: scroll.cancel_gesture()
	swipes += 1

func inspect_scroll(scroll: ScrollContainer, name: String):
	await frames(5)
	expect(scroll is TouchScroll,name+" has no touch scrolling")
	surfaces += 1
	var original = game.session.state.duplicate(true)
	var plan = game.session.queued.duplicate(true)
	var room = scroll.get_v_scroll_bar().max_value-scroll.get_v_scroll_bar().page
	if room <= 2: return
	var presses = [0]
	for b in scroll.find_children("*","BaseButton",true,false):
		b.pressed.connect(func(): presses[0] += 1)
	var original_id = scroll.get_instance_id()
	await swipe(scroll)
	if not expect(is_instance_valid(scroll) and scroll.get_instance_id() == original_id,name+" swipe clicked an action"): return
	expect(scroll.scroll_vertical >= minf(8,room),name+" did not scroll with a finger: "+str(scroll.scroll_vertical)+" / "+str(room))
	var bottom = scroll.scroll_vertical
	await swipe(scroll,1.0)
	expect(scroll.scroll_vertical < bottom,name+" did not scroll back")
	expect(game.session.state == original and game.session.queued == plan,name+" swipe changed the island or plan")
	expect(presses[0] == 0,name+" swipe pressed a button")

func interrupted_gestures():
	game.open_utility("menu"); await frames()
	var scroll = game.future_overlay.find_child("SheetScroll",true,false)
	var button = scroll.find_children("*","Button",true,false)[0]
	var at = button.get_global_rect().get_center()
	var press_count = [0]
	for b in scroll.find_children("*","BaseButton",true,false): b.pressed.connect(func(): press_count[0] += 1)
	# Horizontal swipe out and back is not a tap, even at the same release point.
	await finger_at(at,true)
	for dx in [24,-24]:
		var e = InputEventScreenDrag.new()
		at.x += dx; e.index = 0; e.position = at; e.relative = Vector2(dx,0)
		Input.parse_input_event(e); await frames(2)
	await finger_at(at,false)
	expect(press_count[0] == 0 and game.overlay_kind == "menu","Horizontal swipe became a tap")
	# Use a long settings surface for the inertia/cancellation check.
	game.open_utility("privacy"); await frames()
	scroll = game.future_overlay.find_child("SheetScroll",true,false)
	# The existing gesture tests below require a scrollable surface even on tablets.
	var spacer = Control.new(); spacer.custom_minimum_size.y = game.size.y*2
	scroll.get_child(0).add_child(spacer); await frames()
	button = scroll.find_children("*","Button",true,false)[0]
	button.pressed.connect(func(): press_count[0] += 1)
	await swipe(scroll,-1.0,Vector2.INF,false)
	var stopping_at = scroll.get_global_rect().get_center()
	for b in scroll.find_children("*","BaseButton",true,false):
		if b.is_visible_in_tree() and scroll.get_global_rect().encloses(b.get_global_rect()):
			stopping_at = b.get_global_rect().get_center()
			break
	await finger_at(stopping_at,true)
	await finger_at(stopping_at,false)
	expect(press_count[0] == 0 and scroll.speed == 0 and game.overlay_kind == "privacy","Stopping inertia activated a button")
	scroll.cancel_gesture(); scroll.scroll_vertical = 0; await frames()
	at = button.get_global_rect().get_center()
	await finger_at(at,true)
	await finger_at(at+Vector2(20,0),true,1)
	await finger_at(at,false)
	await finger_at(at+Vector2(20,0),false,1)
	expect(press_count[0] == 0 and scroll.finger == -1,"Two fingers activated a button")
	# Fold during a held gesture: cancel the gesture, retain the sheet and plan.
	var dim = root.size
	var plan = game.session.queued.duplicate(true)
	var state = game.session.state.duplicate(true)
	await finger_at(at,true)
	root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
	await frames(8)
	await finger_at(at,false)
	expect(press_count[0] == 0 and game.overlay_kind == "privacy","Fold released a held action")
	expect(game.session.state == state and game.session.queued == plan,"Fold gesture changed the plan")
	root.size = dim; await frames(8)
	game.close_future()
	# A deferred island rebuild must not cover a live sheet or steal its taps.
	var saved_game = game.session
	game.session = GameSession.new(42)
	game.session.state.event = Catalog.GRAIN_OFFER.duplicate(true)
	game.render(); await frames()
	var map_scroll = game.find_child("MapScroll",true,false)
	for i in 8:
		if map_scroll.get_global_rect().encloses(game.world_map.changes.button.get_global_rect()): break
		await swipe(map_scroll)
	await tap("MapChangeButton")
	expect(game.overlay_kind == "changes" and is_instance_valid(game.future_overlay) and game.narrow_page == 0,"Map pin tap also selected a district")
	game.render(); await frames()
	var answer = game.find_child("MapEventHelp",true,false)
	var sheet_scroll = game.future_overlay.find_child("SheetScroll",true,false)
	for i in 8:
		if sheet_scroll.get_global_rect().encloses(answer.get_global_rect()): break
		await swipe(sheet_scroll)
	await tap("MapEventHelp")
	expect(game.session.queued.size() == 1 and game.session.queued[0].get("id") == "grain_ship","Reflow put the island over the event sheet")
	game.close_future(); game.session = saved_game; game.render(); await frames()

func inspect_course():
	await frames(8)
	var c = game.play_course
	expect(is_instance_valid(c),"Course missing")
	if not is_instance_valid(c): return
	expect(game.get_global_rect().grow(1).encloses(c.card.get_global_rect()),"Course clipped "+str(c.step))
	expect(c.copy.size.x >= 220 and c.copy.get_line_count() <= 7,"Course copy became a narrow column")
	var focus = c.highlight.get_global_rect().intersection(game.get_global_rect())
	expect(focus.has_area(),"Course focus is outside the screen at "+str(c.step))
	scan(c)
	course_steps += 1

func flow(dim: Vector2i, language: String):
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	root.size = dim
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(MobileWindow)
	var path = "res://.local/touch-course-"+("native-" if native_capture else "headless-")+context+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2); prefs.set_value("start","language",language)
	prefs.set_value("sound","music",0); prefs.set_value("sound","effects",0)
	prefs.set_value("course","offered",true)
	prefs.save(GameText.settings_path(path))
	root.add_child(game); await frames()
	game.title_screen.open_settings(); await frames()
	await inspect_scroll(game.title_screen.settings_sheet.find_children("*","ScrollContainer",true,false)[0],"Title settings")
	game.open_island_setup(42,true); await frames()
	await inspect_scroll(game.island_setup.find_children("*","ScrollContainer",true,false)[0],"Island setup")
	game.cancel_island_setup()
	var s = preload("res://tests/test_new_chapter.gd").developed()
	s.save_path = path
	game.enter_game(s); await frames()
	await interrupted_gestures()
	game.open_utility("country")
	for page in 2:
		await tap("CountryTab_%d" % page)
		var scroll = game.future_overlay.find_child("SheetScroll",true,false)
		expect(game.future_overlay.find_child("CountryChoices",true,false).columns == (2 if dim.x >= 620 else 1),"Country category changed the grid")
		for forbidden in ["CountrySound","CountryMenu","MenuSound","MenuSave"]:
			expect(game.future_overlay.find_child(forbidden,true,false) == null,"System action inside the country menu")
		await inspect_scroll(scroll,"Country page "+str(page))
		scan(game.future_overlay)
		if page == 0: await snap("country")
	await tap("StartCourse")
	await inspect_course()
	await tap("CourseSkip")
	expect(not is_instance_valid(game.play_course),"Course skip failed")
	for kind in ["menu","goals","details","people","deals","sound","journey","privacy","transfer","future","future_rules","future_why","replay","plan","licenses"]:
		if kind == "future": game.album_page = 2
		game.open_utility(kind); await frames()
		await inspect_scroll(game.future_overlay.find_child("SheetScroll",true,false),kind)
		if kind == "menu": await snap("menu-scroll")
		if kind in ["future_rules","future_why"]: await snap(kind)
	game.close_future()
	game.show_guide(); await frames()
	await inspect_scroll(game.future_overlay.find_children("*","ScrollContainer",true,false)[0],"Reference")
	game.close_future()
	for tab in 4:
		game.current_tab = tab; game.narrow_page = tab+1; game.render(); await frames()
		await inspect_scroll(game.main_scroll,"Inspector %d" % tab)
	game.narrow_page = 0; game.render(); await frames()
	await inspect_scroll(game.find_child("MapScroll",true,false),"Map")
	game.show_mood(); await frames()
	await inspect_scroll(game.report_scroll,"Explanations")
	var brief = game.report_content.text
	# Details are an explicit disclosure and remain touch-scrollable.
	for i in 12:
		if game.report_scroll.get_global_rect().encloses(game.report_more.get_global_rect()): break
		await swipe(game.report_scroll)
	expect(game.report_scroll.get_global_rect().encloses(game.report_more.get_global_rect()),"Calculation button cannot be reached by swiping")
	var more = game.report_more.get_global_rect().get_center()
	# Window.push_input bypasses Input's touch-to-mouse emulation. Send the
	# paired pointer events used by BaseButton in this separate dialog viewport.
	for down in [true,false]:
		await finger_at(more,down,0,false,game.report_more.get_viewport())
		var pointer = InputEventMouseButton.new()
		pointer.position = more; pointer.global_position = more
		pointer.button_index = MOUSE_BUTTON_LEFT; pointer.pressed = down
		game.report_more.get_viewport().push_input(pointer,true)
		await frames(3)
	expect(game.report_content.text.length() > brief.length() and not game.report_more.visible,"Calculation disclosure did not open")
	await inspect_scroll(game.report_scroll,"Detailed explanation")
	game.show_resource("fuel"); await frames()
	expect(game.report_more.visible and game.report_content.text != brief,"New explanation retained old expanded calculation")
	game.report_dialog.hide()
	# Read-only course: Next/Back/Skip cannot spend or advance the real island.
	var world = game.session.state.duplicate(true)
	var plan = game.session.queued.duplicate(true)
	game.start_course(); await frames()
	for i in 8:
		await inspect_course()
		if i in [0,6]: await snap("course-%d" % i)
		if i == 2:
			root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
			await inspect_course()
			expect(game.play_course.step == i,"Fold lost course step")
			root.size = dim; await frames(8)
		await tap("CourseNext")
	expect(not is_instance_valid(game.play_course),"Course did not finish")
	expect(game.session.state == world and game.session.queued == plan,"Tour buttons mutated the island")
	game.offer_course(); await frames()
	expect(not is_instance_valid(game.play_course),"Completed/skipped course was forced again")
	# New player can try the real plan and end turn while the coach is present.
	var fresh = GameSession.new(42,null,true); fresh.save_path = path
	game.enter_game(fresh)
	game.start_course(); await frames()
	await tap("CourseNext"); await tap("CourseNext")
	expect(game.choosing_road,"Course did not show real road preview")
	await snap("course-preview")
	await tap("NextTurn")
	await frames()
	expect(game.session.queued.size() == 1 and game.play_course.step == 3,"Real order did not lead to plan explanation")
	await tap("CourseNext")
	await tap("NextTurn")
	expect(game.session.state.turn == 1 and game.play_course.step == 5,"Real turn did not lead to result explanation")
	await snap("course-result")
	await tap("CourseSkip")
	# Returning to the app resumes the saved island and offers the course once.
	game.open_title()
	var settings = ConfigFile.new()
	settings.load(GameText.settings_path(path))
	settings.erase_section("course")
	settings.save(GameText.settings_path(path))
	game.continue_from_title(); await frames()
	expect(is_instance_valid(game.play_course) and game.play_course.step == 0,"First entry did not offer the tour")
	await tap("CourseSkip")
	game.open_title(); game.continue_from_title(); await frames()
	expect(not is_instance_valid(game.play_course) and game.session.state.turn == 1,"Skipped tour repeated or resume lost the island")
	game.free(); await frames()
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(path+suffix)

func run():
	var quick_language = "en" if "--touch-english" in OS.get_cmdline_user_args() else "ru"
	for language in ["ru","en"]:
		for dim in PROFILES:
			if "--touch-quick" in OS.get_cmdline_user_args() and (dim != Vector2i(374,873) or language != quick_language): continue
			await flow(dim,language)
	root.get_node("GameAudio").queue_free(); await frames(8)
	print("TOUCH_COURSE_UI: ",surfaces," surfaces, ",swipes," swipes, ",clicks," touch taps, ",course_steps," course steps, ",failures," failures")
	quit(1 if failures else 0)
