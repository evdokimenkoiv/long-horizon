extends SceneTree

var failures = 0
var checks = 0

func expect(ok: bool, reason: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)

func _initialize(): call_deferred("run")

func fiscal_world(tax: int) -> GameSession:
	var game = GameSession.new(42)
	game.state.turn = 3
	game.state.island_results = {"roads":1,"power":2,"port":3}
	game.state.tax = tax
	for region in game.state.regions:
		region.condition = 100
		region.access = 100
		region.education = 100
		region.power = 80
	return game

func run():
	var classic = GameSession.new(42)
	var learning = GameSession.new(42,null,true)
	expect(classic.state.stocks.food == 95 and learning.state.stocks.food == 0,"Opening changed existing/free-play reserves")
	expect(learning.state.history[0].food == 0 and GameSession.valid_state(learning.state),"Opening history or save is inconsistent")
	var before = learning.state.duplicate(true)
	var estimate = learning.road_delivery_preview()
	expect(learning.state == before and learning.queued.is_empty(),"Looking at the road spent money or advanced the world")
	expect(estimate.in_baskets > 0,"The first road acceleration has no visible benefit")
	var coached = preload("res://ui/first_moves.gd").tip(GameSession.new(2,null,true))
	expect(coached.get("action") == "food_pact","Power-limited island still advertises an ineffective first road")
	for fast in [false,true]:
		var branch = GameSession.new(42,null,true)
		branch.queue_command(Catalog.market_road_order(fast))
		branch.advance()
		var expected: Dictionary = estimate.early if fast else estimate.ordinary
		expect(TurnPresentation.food(branch.state.report) == TurnPresentation.food(expected),"Visual preview differs from real purchases")
		var frame = TurnPresentation.food(branch.state.report)
		expect(frame.bought <= frame.available and frame.bought <= frame.need,"Scene invented food or purchases")
		if fast:
			var without = Simulation.step(before,[],false).state.report
			expect(TurnPresentation.food(branch.state.report.road_effect) == TurnPresentation.food(without),"Road benefit includes an unrelated change")
			expect(GameSession.valid_state(branch.state),"Road comparison broke saving")
	var stocked = GameSession.new(42)
	stocked.queue_command(Catalog.market_road_order(true))
	stocked.advance()
	expect(stocked.state.report.road_effect.food_sold == stocked.state.report.food_sold,"Stocked market falsely celebrates extra purchases")
	var poor = GameSession.new(42)
	poor.state.firms = 0
	poor.state.households = 0
	poor.state.support_limit = 0
	poor.advance()
	expect(TurnPresentation.food(poor.state.report).reason == "money","Full stall and empty wallet were confused with a supply shortage")
	var funded = fiscal_world(30)
	funded.queue_command({"type":"borrow","amount":100})
	expect(funded.queue_command({"type":"project","region":1,"project":"power"}).is_empty(),"Loan must fund an actual project")
	expect(funded.advance().is_empty(),"Funded investment failed")
	expect(funded.state.report.manual_borrowed == 100 and funded.state.report.interest_due > 0,"Loan/interest disappeared")
	expect(Simulation.budget_ready(funded.state.report) and funded.state.stable_quarters == 1,"Affordable investment loan blocked fair progress")
	var deficit = fiscal_world(10)
	deficit.state.treasury = 10000
	deficit.queue_command({"type":"borrow","amount":100})
	expect(deficit.queue_command({"type":"project","region":1,"project":"power"}).is_empty(),"Deficit fixture lost its investment")
	deficit.advance()
	expect(deficit.state.report.food_sold == deficit.state.report.food_need,"Deficit fixture failed for an unrelated food reason")
	expect(not Simulation.budget_ready(deficit.state.report) and deficit.state.stable_quarters == 0,"Reserves or a fresh loan disguised an operating deficit")
	var old = JSON.parse_string(classic.serialized_game())
	old.state.version = 3
	var converted = GameSession.decode_save(JSON.stringify(old))
	expect(not converted.is_empty() and converted.state.version == Catalog.RULES_VERSION and converted.state.stocks.food == 95,"Version 3 campaign failed to migrate intact")
	var resumed = GameSession.decode_save(learning.serialized_game())
	expect(resumed.state == learning.state,"Learning opening changed on save/load")
	var timeline = TurnPresentation.upcoming(funded.state,[])
	expect(timeline.size() == 1 and timeline[0].kind == "power" and timeline[0].turns == 2,"Timeline gives a false completion date: "+str(timeline))
	await check_story_resize()
	print("PRESENTATION_TESTS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func check_story_resize():
	var save_path = "res://.local/story-test-%d.json" % Time.get_ticks_usec()
	var prefs = ConfigFile.new()
	prefs.set_value("start","map_motion",false)
	prefs.set_value("start","intro_mode",2)
	prefs.save(GameText.settings_path(save_path))
	root.size = Vector2i(374,873)
	var ui = preload("res://ui/main.tscn").instantiate()
	ui.set_script(preload("res://tests/test_mobile_layout.gd").MobileWindow)
	ui.session.save_path = save_path
	root.add_child(ui)
	var game = GameSession.new(42,null,true)
	game.save_path = save_path
	ui.enter_game(game)
	ui.queue(Catalog.market_road_order(true))
	ui.next_turn()
	for i in 5: await process_frame
	expect(ui.food_scene.time == ui.food_scene.LENGTH and not ui.food_scene.replay.visible and not ui.world_map.story_busy,"Disabled step-by-step mode still animates or hides the next event")
	ui.map_motion = true
	ui.render()
	ui.food_scene.replay.pressed.emit()
	var scene = ui.food_scene
	var frame = scene.frame.duplicate(true)
	var state = ui.session.state.duplicate(true)
	var token = scene.token
	for dim in [Vector2i(740,824),Vector2i(824,740),Vector2i(374,873)]:
		var age = scene.time
		root.size = dim
		for i in 5: await process_frame
		expect(ui.food_scene == scene and scene.frame == frame and scene.token == token and scene.time >= age,"Folding replaced or rewound the delivery")
		expect(ui.session.state == state,"Replaying or folding executed a turn")
	scene.finish()
	expect(ui.world_map.sign_button.visible,"The next event did not return after delivery")
	ui.free()
	for suffix in ["",".bak",".settings.cfg"]:
		if FileAccess.file_exists(save_path+suffix): DirAccess.remove_absolute(save_path+suffix)
