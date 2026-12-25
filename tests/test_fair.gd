extends SceneTree

var failures = 0

func expect(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _initialize() -> void: call_deferred("run")

func play_to_fair() -> GameSession:
	var game = GameSession.new(42)
	expect(not game.queue_command({"type":"fair_seating","value":"visitors"}).is_empty(),"Bookings opened before the fair")
	for turn in Catalog.MAX_TURNS:
		if turn == 0: game.queue_command(Catalog.market_road_order(true))
		if turn == 1:
			game.queue_command({"type":"project","region":1,"project":"power"})
			game.queue_command({"type":"security","action":"food_pact"})
		if turn == 2:
			game.queue_command({"type":"trade","value":"food"})
			game.queue_command({"type":"tax","value":30})
		if not game.state.event.is_empty(): game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
		expect(game.advance().is_empty(),"Could not advance through the fair goals")
		expect(not game.state.report.has("ferry_open") and game.state.report.exports.services == 0,"Visitors came before the fair opened")
		if game.state.has("prosperity_turn"): break
	expect(game.state.has("prosperity_turn"),"Peaceful opening did not reach the fair")
	return game

func settled_quarter(state: Dictionary, first: String) -> Dictionary:
	var orders = [{"country":0,"turn":state.turn,"command_id":"seats","type":"fair_seating","value":first}]
	if not state.event.is_empty(): orders.append({"country":0,"turn":state.turn,"command_id":"event","type":"event","id":state.event.id,"choice":"wait"})
	var result = Simulation.step(state,orders,false)
	expect(result.ok,"Booking stopped a valid quarter")
	var r = result.state.report
	expect(r.produced.services == r.used.services+r.exports.services+r.closing.services,"A service was sold twice")
	var receipts = 0
	for entry in r.ledger:
		if entry.reason != "fair_visitors": continue
		expect(entry.from == "external" and entry.to == "firms","Guest paid the wrong account")
		receipts += entry.amount
	expect(receipts == r.exports.services*Catalog.VISITOR_FARE,"Fare mismatch")
	var total = 0
	for account in ["treasury","firms","households","external"]: total += result.state[account]-state[account]
	expect(total == 0,"Tickets created money")
	expect(GameSession.valid_state(result.state),"Fair produced an unreadable save")
	return result.state

func test_capacity(opening: Dictionary) -> void:
	var base = opening.duplicate(true)
	base.stocks.fuel = 200
	base.households = 500
	base.shocks = []
	for i in 3:
		var r = base.regions[i]
		r.access = 100
		r.condition = 100
		r.education = 50
		r.power = 80
		r.service = [4,8,8][i]
	var home = settled_quarter(base,"residents")
	var booked = settled_quarter(base,"visitors")
	expect(home.report.services_sold == 20 and home.report.exports.services == 0,"Residents lost priority")
	expect(booked.report.services_sold == 14 and booked.report.exports.services == 6,"Guest seats did not displace real demand")
	expect(booked.wellbeing < home.wellbeing,"Displaced local purchases did not affect well-being")
	base.regions[2].service = 30
	for rule in Catalog.FAIR_SEATING:
		var plenty = settled_quarter(base,rule)
		expect(plenty.report.services_sold == 30 and plenty.report.exports.services == 6,"Spare capacity failed to serve both groups")
	base.households = 0
	base.firms = 0
	base.support_limit = 0
	var poor = settled_quarter(base,"residents")
	expect(poor.report.services_sold == 0 and poor.report.exports.services == 6,"Unsold places or household wallet were miscounted")
	for region in base.regions: region.service = 0
	expect(settled_quarter(base,"visitors").report.exports.services == 0,"Sold nonexistent seats")

func check_map(saved: GameSession) -> void:
	saved.tutorial_enabled = false
	if not saved.state.event.is_empty(): saved.queue_command({"type":"event","id":saved.state.event.id,"choice":"wait"})
	expect(saved.save_game().is_empty(),"Could not save the post-fair map fixture")
	var settings = ConfigFile.new()
	settings.set_value("start","language","en")
	settings.set_value("start","intro_mode",2)
	settings.save(GameText.settings_path(saved.save_path))
	root.size = Vector2i(320,740)
	var ui = preload("res://ui/main.tscn").instantiate()
	ui.session.save_path = saved.save_path
	root.add_child(ui)
	ui.title_screen.resume_game.emit()
	expect(ui.world_map.ferry_button.visible and ui.world_map.ferry_guests == saved.state.report.exports.services,"Map lost landed guests after continuing")
	ui.world_map.ferry_button.pressed.emit()
	var before = ui.session.queued.duplicate(true)
	var committed = ui.session.state.duplicate(true)
	var other = ui.map_area.find_child("FairChoiceOther",true,false)
	expect(other.accessibility_name.contains("local tickets") and not ui.session.tutorial_enabled,"Ferry forecast lost its language or enabled training")
	other.pressed.emit()
	root.size = Vector2i(740,360)
	for i in 6: await process_frame
	expect(ui.session.preview().fair_seating == "residents" and ui.session.state == committed,"Folding committed or discarded the choice")
	ui.map_area.find_child("FairChoiceOther",true,false).pressed.emit()
	expect(ui.session.queued == before,"Restoring current booking erased another order")
	ui.free()

func run() -> void:
	var game = play_to_fair()
	game.save_path = "res://.local/ferry-test-%d.json" % Time.get_ticks_usec()
	expect(game.save_game().is_empty() and game.load_game().is_empty(),"Could not continue a fair without booking data")
	var opening = game.state.duplicate(true)
	test_capacity(opening)
	expect(not game.queue_command({"type":"fair_seating","value":"invalid"}).is_empty(),"Invalid booking rule accepted")
	if not game.state.event.is_empty(): game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
	for rule in ["visitors","residents","visitors"]:
		expect(game.queue_command({"type":"fair_seating","value":rule}).is_empty(),"Could not change bookings")
	expect(game.queued.filter(func(c): return c.type == "fair_seating").size() == 1,"Bookings stacked")
	var predicted = game.forecast().planned
	expect(game.state == opening and not game.state.has("fair_seating"),"Preview changed the current quarter")
	expect(game.save_game().is_empty() and game.load_game().is_empty() and game.preview().fair_seating == "visitors","Lost pending booking on reload")
	expect(game.advance().is_empty() and game.state.report == predicted.report,"Booking preview missed the real outcome")
	expect(game.save_game().is_empty() and game.load_game().is_empty() and game.state.fair_seating == "visitors","Lost active policy on reload")
	var war = game.state.duplicate(true)
	war.security.war = true
	war.security.army = 24
	war.security.elapsed = 3
	var closed = settled_quarter(war,"visitors")
	expect(not closed.report.ferry_open and closed.report.exports.services == 0 and not closed.security.war,"A ferry sailed in the final wartime quarter")
	var resumed = settled_quarter(closed,"visitors")
	expect(resumed.report.ferry_open and resumed.report.exports.services > 0,"Passenger service failed to resume in peace")
	await check_map(game)
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(game.save_path+suffix)
	print("FAIR_TESTS: ",failures," failures")
	quit(1 if failures else 0)
