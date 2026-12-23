extends SceneTree
const MobileWindow = preload("res://tests/test_mobile_layout.gd").MobileWindow
var game
var checks = 0
var clicks = 0
var failures = 0
var captured = 0
var context = ""
var path = "res://.local/map-changes-%d.json" % Time.get_ticks_usec()
var capture = "--map-captures" in OS.get_cmdline_user_args()

func _initialize(): call_deferred("run")
func frames(n=4):
	for i in n: await process_frame
func expect(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		if failures < 20: push_error(context+" · "+message)
func tap(target):
	expect(is_instance_valid(target) and target.is_visible_in_tree(),"Missing control")
	if not is_instance_valid(target) or not target.is_visible_in_tree(): return
	var parent = target.get_parent()
	while parent != null and parent != game:
		if parent is ScrollContainer: parent.ensure_control_visible(target)
		parent = parent.get_parent()
	await frames()
	var rect = target.get_global_rect()
	expect(game.get_global_rect().grow(1).encloses(rect),"Control outside screen: "+str(target.name))
	for pressed in [true,false]:
		var event = InputEventMouseButton.new()
		event.position = rect.get_center(); event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT; event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	clicks += 1
	await frames()

func snap(name):
	if not capture: return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v36-"+name+".png")
	captured += 1

func run():
	for dimension in [Vector2i(320,568),Vector2i(374,873),Vector2i(740,824),Vector2i(896,414),Vector2i(1280,800)]:
		root.size = dimension
		context = "%dx%d" % [dimension.x,dimension.y]
		var prefs = ConfigFile.new()
		prefs.set_value("start","intro_mode",2)
		prefs.set_value("start","map_motion",false)
		prefs.set_value("start","language","en" if dimension.x == 1280 else "ru")
		prefs.save(GameText.settings_path(path))
		game = preload("res://ui/main.tscn").instantiate()
		game.set_script(MobileWindow)
		game.session.save_path = path
		root.add_child(game)
		var session = GameSession.new(42)
		session.save_path = path
		game.enter_game(session)
		game.open_budget(1)
		await frames()
		await tap(game.find_child("FoodImportToggle",true,false))
		await tap(game.find_child("MaterialExportToggle",true,false))
		expect(game.session.preview().trade == "both" and game.session.queued.size() == 2,"Trade toggles replace each other")
		await snap(context+"-trade")
		game.narrow_page = 0; game.render()
		game.next_turn()
		await frames()
		game.food_scene.finish()
		expect(game.world_map.ship_age == 2.0 and not game.world_map.is_processing(),"Motion disabled but ship still travelling")
		game.world_map.ship_age = 1.2
		game.world_map.queue_redraw()
		expect(game.world_map.incoming.food > 0 and game.world_map.outgoing > 0,"Map lost one side of trade")
		await snap(context+"-flows")
		await tap(game.world_map.changes.button)
		expect(game.overlay_kind == "changes" and is_instance_valid(game.future_overlay),"Map marker did not open its cause")
		await snap(context+"-cause")
		await tap(game.find_child("NextMapChange",true,false))
		var selection: String = game.world_map.changes.current().id
		var saved = game.session.state.duplicate(true)
		for dim in [Vector2i(374,873),Vector2i(740,824),Vector2i(824,740),dimension]:
			root.size = dim
			await frames(7)
			expect(game.overlay_kind == "changes" and game.world_map.changes.current().id == selection,"Folding lost the selected reason")
			expect(game.session.state == saved,"Folding executed a decision")
		game.close_future()
		var scenarios = []
		for event in Catalog.events()+[Catalog.GRAIN_OFFER]:
			for answer in ["help","wait"]: scenarios.append({"event":event,"answer":answer})
		for scenario in scenarios:
			var event: Dictionary = scenario.event
			var answer: String = scenario.answer
			var fresh = GameSession.new(42)
			fresh.save_path = path
			fresh.state.event = event.duplicate(true)
			game.session = fresh
			game.narrow_page = 0; game.current_tab = 0; game.render()
			await frames()
			await tap(game.world_map.changes.button)
			expect(game.world_map.changes.current().id == "choice:"+event.id,"Wrong pending event on map")
			if dimension.x == 374 and answer == "help": await snap("event-"+event.id+"-choice")
			await tap(game.find_child("MapEventHelp" if answer == "help" else "MapEventWait",true,false))
			expect(game.session.queued.any(func(c): return c.type == "event" and c.id == event.id and c.choice == answer),"Map event answer did not reach plan")
			var forecast = game.session.forecast()
			game.next_turn()
			await frames()
			game.food_scene.finish()
			game.world_map.ship_age = 1.2
			game.world_map.queue_redraw()
			expect(game.session.state.report == forecast.planned.report,"Map choice differs from preview")
			expect(game.world_map.changes.items.any(func(c): return c.id == "event:"+event.id),"Actual event result disappeared from map")
			if event.id == "grain_ship": expect(game.world_map.outgoing_food == (8 if answer == "help" else 0),"Grain shipment has the wrong direction or appeared after refusal")
			if dimension.x == 374:
				await snap("event-"+event.id+"-"+answer+"-result")
				await tap(game.world_map.changes.button)
				await snap("event-"+event.id+"-"+answer+"-explanation")
				game.close_future()
		var combat = GameSession.new(42)
		combat.save_path = path
		combat.state.security.war = true; combat.state.security.army = 40
		combat.state.security.elapsed = 3; combat.state.security.progress = 55
		expect(combat.advance().is_empty() and combat.state.report.imports.equipment == 4,"Military warehouse fixture did not end campaign")
		game.session = combat; game.render()
		expect(game.world_map.incoming.equipment == 0,"Military warehouse gains shown as a civilian delivery")
		game.free()
	for suffix in ["",".bak",".settings.cfg"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("MAP_CHANGES_TESTS: ",checks," checks, ",clicks," clicks, ",captured," captures, ",failures," failures")
	quit(1 if failures else 0)
