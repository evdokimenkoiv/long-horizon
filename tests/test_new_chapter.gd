extends SceneTree

var failures = 0
var checks = 0

func _initialize(): call_deferred("run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30: push_error(message)

static func developed(seed_value: int = 42) -> GameSession:
	var game = GameSession.new(seed_value)
	var s = game.state
	s.turn = 8; s.treasury = 1000; s.firms = 3000; s.households = 2000
	s.stocks.food = 180; s.stocks.fuel = 200; s.stocks.materials = 120
	s.tax = 30; s.support_limit = 15
	s.stable_quarters = 3; s.fair_stage = 3; s.prosperity_turn = 8
	s.island_results = {"roads":1,"power":4,"port":5}
	for r in s.regions:
		r.access = 100; r.condition = 100; r.education = 60
		r.power = 80; r.service = 25
	s.regions[0].farm = 110
	s.regions[0].built.roads = 1
	s.regions[1].built.school = 1
	return game

func answer_event(game: GameSession):
	if not game.state.event.is_empty():
		var command = {"type":"event","id":game.state.event.id,"choice":"help"}
		if not game.plan_error(game.proposed_plan(command)).is_empty(): command.choice = "wait"
		expect(game.queue_command(command).is_empty(),"Event answer rejected")

func advance(game: GameSession) -> bool:
	answer_event(game)
	var source = game.state.duplicate(true)
	var projection = game.forecast()
	expect(game.state == source,"Forecast mutated the state")
	var error = game.advance()
	if not error.is_empty(): expect(false,error); return false
	var r = game.state.report
	var delta = 0
	for account in ["treasury","households","firms","external"]: delta += game.state[account]-source[account]
	expect(delta == 0,"Money was created by a new chapter/deal")
	for good in ["food","fuel","materials","equipment"]:
		expect(r.opening[good]+r.command_stock_delta[good]+r.imports[good]+r.produced[good]-r.exports[good]-r.used[good] == r.closing[good],"Stock mismatch: "+good)
	expect(r.produced.services == r.used.services+r.exports.services+r.closing.services,"Seats were sold twice")
	expect(GameSession.valid_state(game.state),"New features produced an invalid save at "+str(game.state.turn))
	if projection.ok:
		for key in ["food_sold","services_sold","imports","exports","balance"]: expect(r[key] == projection.planned.report[key],"Visible forecast disagreed: "+key)
	for cue in r.map_changes: expect(MapChanges.valid(cue),"Invalid map cue "+str(cue))
	return true

func test_trade():
	var g = GameSession.new(42)
	for good in ["food","fuel"]:
		expect(g.queue_command({"type":"trade_rule","channel":good,"value":"reserve"}).is_empty(),"Stock rule rejected")
		g.queue_command({"type":"trade_rule","channel":good,"value":"fixed"})
		g.queue_command({"type":"trade_rule","channel":good,"value":"reserve"})
	expect(g.queued.size() == 2,"Stock rules replaced the other channel or stacked")
	g.queue_command({"type":"trade","channel":"food","enabled":true})
	g.queue_command({"type":"trade","channel":"exports","enabled":true})
	g.state.stocks.food = 200; g.state.stocks.fuel = 200
	advance(g)
	expect(g.state.report.imports.food == 0 and g.state.report.imports.fuel == 0,"Full warehouses still triggered imports")
	expect(g.state.report.exports.materials > 0,"Stock targets disabled exports")
	g.state.stocks.food = 110
	g.queue_command({"type":"security","action":"food_pact"})
	advance(g)
	expect(g.state.report.imports.food == 12,"Food pact was ignored when calculating target")
	var s = Simulation.create_world(8)
	s.trade = "food"; s.trade_rules = {"food":"reserve","fuel":"reserve"}
	s.stocks.food = 0; s.stocks.fuel = 0; s.firms = 7
	var r = Simulation.step(s,[],false).state.report
	expect(r.imports.fuel == 3 and r.imports.food == 0,"Target imports spent nonexistent money")
	s.firms = 500; s.shocks = [{"kind":"imports","factor":50,"remaining":2}]
	r = Simulation.step(s,[],false).state.report
	expect(r.imports.fuel <= 9 and r.imports.food <= 11,"Stock target bypassed a closed route")

func test_deals():
	var g = developed()
	g.queue_command({"type":"contract","value":"food"})
	advance(g)
	expect(g.state.report.contract.ok and g.state.partner.met == 1,"First promise not remembered")
	expect(g.state.stocks.food >= 60,"Contract emptied residents' reserve")
	expect(not g.queue_command({"type":"contract","value":"materials"}).is_empty(),"Active obligations could be silently replaced")
	advance(g)
	expect(g.state.partner.met == 2 and not g.state.partner.has("active"),"Two-delivery contract did not close")
	expect(NeighbourDeals.validate(g.state,"equipment").is_empty(),"Reliability did not unlock machinery orders")
	expect(IslandPeople.stage(g.state,0) == 3,"Mira missed actual exports")
	var poor = developed()
	poor.state.stocks.food = 60
	for r in poor.state.regions: r.farm = 0
	poor.queue_command({"type":"contract","value":"food"})
	advance(poor)
	expect(poor.state.report.food_sold == poor.state.report.food_need and poor.state.report.contract.units == 0,"Promise took food away from residents")
	expect(poor.state.partner.missed == 1 and poor.state.partner.reputation == 38,"Missed promise was not remembered")
	poor.state.security.war = true; poor.state.security.army = 24; poor.state.security.elapsed = 3
	advance(poor)
	expect(poor.state.report.contract.war and not poor.state.report.contract.ok and not poor.state.security.war,"End of war retrospectively sent goods")
	var trusted = developed().state
	trusted.turn = 11; trusted.security.relations = 20; trusted.security.army = 0
	trusted.partner = NeighbourDeals.initial(); trusted.partner.reputation = 80; trusted.partner.met = 4; trusted.partner.last_delivery = 11
	var protected = Simulation.step(trusted,[],false).state
	var same = trusted.duplicate(true); same.partner.last_delivery = 1
	var exposed = Simulation.step(same,[],false).state
	expect(protected.regions[0].condition == exposed.regions[0].condition+6,"Recent mutual trade did not deter the raid, or stale trade did")
	trusted.security.relations = 80
	expect(NeighbourDeals.terms(trusted,"food").price == 4,"Reliable partners did not get the better price")
	var m = developed()
	m.queue_command({"type":"trade","value":"exports"})
	m.queue_command({"type":"contract","value":"materials"})
	advance(m)
	var revenue = 0
	for entry in m.state.report.ledger:
		if entry.reason in ["material_export","contract:materials"]: revenue += entry.amount
	expect(m.state.report.material_revenue == revenue and m.state.report.exports.materials == 28,"Two buyers were merged at the wrong price")

func test_chapters():
	for goal in IslandChapter.GOALS:
		for seed_value in range(1,9):
			var g = developed(seed_value)
			expect(g.queue_command({"type":"island_goal","value":goal}).is_empty(),"Goal rejected after fair")
			advance(g)
			expect(IslandChapter.needs_choice(g.state),"Festival did not appear on schedule")
			var snapshot = g.state.duplicate(true)
			expect(not g.advance().is_empty() and g.state == snapshot,"Unanswered dilemma was silently chosen")
			g.queue_command({"type":"chapter_choice","choice":"large"})
			advance(g)
			expect(g.state.report.command_spending == 12 and g.state.report.exports.services <= 6,"Festival was free or attracted visitors early")
			advance(g)
			expect(g.state.chapter.outcomes[0].ok and g.state.report.exports.services == 12,"Prepared festival failed with sufficient real services")
			g.queue_command({"type":"chapter_choice","choice":"food"})
			advance(g); advance(g)
			expect(g.state.chapter.outcomes[1].ok,"Linked contract did not use real deliveries")
			g.queue_command({"type":"chapter_choice","choice":{"harvest":"greenhouse","science":"lab","trade":"bridges","craft":"workshop"}[goal]})
			if goal == "trade": g.state.regions[2].condition = 60
			advance(g)
			expect(IslandChapter.unit_energy(g.state)==2,"Automation applied too soon")
			var without_bridges = 0
			if goal == "trade":
				expect(g.state.regions[2].condition==59,"Bridges repaired too soon")
				answer_event(g)
				var control = g.state.duplicate(true)
				control.chapter.choice = "greenhouse"
				without_bridges = Simulation.step(control,g.queued).state.regions[2].condition
			advance(g)
			if goal == "science": expect(g.state.regions[1].education >= 68,"Lab did not teach students")
			if goal == "trade": expect(g.state.regions[2].condition==without_bridges+15,"Missing bridge repairs")
			if goal == "craft":
				expect(g.state.report.unit_energy==2 and IslandChapter.unit_energy(g.state)==1,"Bad automation timing")
				var next = Simulation.step(g.state,IslandChronicle.quiet_orders(g.state))
				expect(next.ok and next.state.report.unit_energy==1 and next.state.report.workshop_capacity==6,"Automation did not reach production")
			for j in 3:
				if g.state.chapter.won: break
				advance(g)
			expect(g.state.chapter.won,"Goal not attainable: "+goal+str(seed_value))
			expect(IslandPeople.stage(g.state,1) == 3,"Apprenticeship not visible in Lena's story")
			var decoded = GameSession.decode_save(g.serialized_game())
			expect(not decoded.is_empty() and decoded.state == g.state,"Completed goal lost on reload")
	var late = developed()
	late.state.turn = 20
	late.queue_command({"type":"island_goal","value":"craft"})
	advance(late)
	expect(late.state.turn == 21 and Simulation.turn_limit(late.state) == 32,"Finished legacy campaign could not continue")
	var inherited = JSON.parse_string(late.serialized_game())
	inherited.state.erase("chapter"); inherited.state.turn = 20; inherited.state.version = 7
	inherited.state.erase("dreams") # The synthetic turn-20 save predates dream stamps.
	inherited.erase("journal"); inherited.erase("alternative") # Rules 7 did not have snapshots.
	inherited.state.report = {}; inherited.state.event = {}; inherited.state.erase("sign")
	var migrated = GameSession.decode_save(JSON.stringify(inherited))
	expect(not migrated.is_empty() and migrated.migrated_from == 7 and migrated.state.version == Catalog.RULES_VERSION,"Rules-7 migration failed")
	late.state.turn = 31; late.state.event = {}; late.state.erase("sign")
	late.queue_command({"type":"chapter_choice","choice":"pass"})
	advance(late)
	expect(late.state.turn == 32,"Last turn left the chapter blocked")
	var before = late.state.duplicate(true)
	var future = Simulation.epilogue(late.state)
	expect(future.points.size() == 2 and late.state == before,"Epilogue changed a real chapter or failed at the horizon")
	var invalid = before.duplicate(true); invalid.chapter.greenhouses = 1
	expect(not GameSession.valid_state(invalid),"Forged unfinished greenhouse accepted")

func test_pending_saves():
	var g = developed()
	g.queue_command({"type":"island_goal","value":"harvest"})
	g.queue_command({"type":"trade_rule","channel":"fuel","value":"reserve"})
	var loaded = GameSession.decode_save(g.serialized_game())
	expect(not loaded.is_empty() and loaded.queued == g.queued and not g.state.has("chapter"),"Queued goal/rule committed during transfer")
	advance(g)
	g.queue_command({"type":"chapter_choice","choice":"later"})
	loaded = GameSession.decode_save(g.serialized_game())
	expect(not loaded.is_empty() and loaded.queued == g.queued,"Pending dilemma failed to transfer")
	advance(g)
	expect(g.state.chapter.due == 12,"Delay did not buy one actual preparation turn")
	var started = g.state.chapter.due
	advance(g)
	expect(g.state.chapter.due == started and g.state.chapter.outcomes.is_empty(),"Delayed festival resolved too early")
	g.state.security.war = true; g.state.security.army = 24
	advance(g)
	expect(not g.state.chapter.outcomes[0].ok and g.state.report.exports.services == 0,"War did not cancel guest arrival")
	var deficit = developed()
	deficit.queue_command({"type":"island_goal","value":"craft"})
	advance(deficit)
	deficit.queue_command({"type":"chapter_choice","choice":"small"})
	advance(deficit)
	for region in deficit.state.regions: region.upkeep = 100
	advance(deficit)
	var r = deficit.state.report
	expect(r.food_sold == r.food_need and r.services_sold == r.service_need and r.exports.services == 6,"Budget-only failure fixture did not serve everyone")
	expect(not deficit.state.chapter.outcomes[0].ok and deficit.state.chapter.outcomes[0].detail.contains("налоги не покрыли"),"Festival blamed missing seats for a budget deficit")

func test_cycles_and_legacy():
	var g = developed()
	g.queue_command({"type":"island_goal","value":"trade"})
	g.queue_command({"type":"trade","channel":"exports","enabled":true})
	for phase in [0,0,1,1,0,0,-1,-1,0]:
		if IslandChapter.needs_choice(g.state):
			g.queue_command({"type":"chapter_choice","choice":"pass"})
		expect(IslandChapter.cycle(g.preview()) == phase,"Price signal disagrees with next turn")
		if not advance(g): return
		var r = g.state.report
		expect(r.visitor_fare == 3+phase and r.material_price == 4+phase,"Wrong trade cycle")
		var income = 0
		for entry in r.ledger:
			if entry.reason == "fair_visitors": income += entry.amount
		expect(income == r.exports.services*r.visitor_fare,"Wrong ferry revenue")
	expect(not g.state.chapter.won,"Skipped deliveries counted as fulfilled")
	var before = g.serialized_game()
	for maintenance in [false,true]:
		var projection = Simulation.epilogue(g.state,maintenance)
		expect(projection.legacy.size()==2,"Missing future year")
		for i in 2:
			var r = projection.scenes[i].report
			var year = projection.legacy[i]
			expect(year.size()==4 and year[3]==[r.food_sold==r.food_need,Simulation.budget_ready(r),r.peaceful_quarter],"Legacy not based on played quarters")
	expect(g.serialized_game()==before,"Future mutated campaign")
	var legacy = developed()
	legacy.queue_command({"type":"island_goal","value":"craft"})
	advance(legacy)
	for key in ["cycles","steady","skill_target","deliveries_start"]: legacy.state.chapter.erase(key)
	expect(GameSession.valid_state(legacy.state) and IslandChapter.cycle(legacy.state,2)==0,"Old chapter changed")
	var malformed = g.state.duplicate(true)
	malformed.chapter.steady = 4
	expect(not GameSession.valid_state(malformed),"Invalid steady count loaded")

func run():
	test_cycles_and_legacy()
	test_trade()
	test_deals()
	test_chapters()
	test_pending_saves()
	test_natural_openings()
	print("NEW_CHAPTER_TESTS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func test_natural_openings():
	# Ordinary seed 42, no altered money, geography, output or random draws.
	# The food route invests borrowed capital; the workshop route uses revenues.
	for goal in IslandChapter.GOALS:
		var g = GameSession.new(42)
		for t in 20:
			if t == 0: g.queue_command(Catalog.market_road_order(true))
			if t == 1:
				g.queue_command({"type":"project","region":1,"project":"power"})
				g.queue_command({"type":"security","action":"food_pact"})
			if t == 2:
				g.queue_command({"type":"trade","value":"both"})
				g.queue_command({"type":"tax","value":30})
				g.queue_command({"type":"trade_rule","channel":"fuel","value":"reserve"})
			if IslandChapter.available(g.state):
				g.queue_command({"type":"island_goal","value":goal})
				if goal == "harvest": g.queue_command({"type":"borrow","amount":125})
			if IslandChapter.needs_choice(g.state):
				g.queue_command({"type":"chapter_choice","choice":["small","food",{"harvest":"greenhouse","science":"lab","trade":"bridges","craft":"workshop"}[goal]][g.state.chapter.stage]})
			if not g.state.event.is_empty():
				var c = {"type":"event","id":g.state.event.id,"choice":"help"}
				if not g.plan_error(g.proposed_plan(c)).is_empty() or g.state.event.kind == "opportunity": c.choice = "wait"
				g.queue_command(c)
			if t >= 3:
				var s = g.preview()
				for r in s.regions:
					if s.projects.any(func(p): return p.region == r.id): continue
					var key = ""
					if r.condition < (90 if r.id == 0 else 80): key = "repair"
					elif r.id == 0 and r.access < 95: key = "roads"
					elif goal == "harvest" and r.id == 0 and r.built.school == 0: key = "school"
					elif goal == "craft" and r.id == 1 and r.built.school == 0: key = "school"
					elif r.id == 1 and r.built.power < 2: key = "power"
					elif goal == "craft" and r.id == 2 and r.built.school == 0: key = "school"
					if key != "": g.queue_command({"type":"project","region":r.id,"project":key})
			# Keep the actual event choice above; advance() otherwise selects help.
			var error = g.advance()
			expect(error.is_empty(),"Natural campaign blocked: "+error)
			if not error.is_empty(): break
			expect(GameSession.valid_state(g.state),"Natural campaign did not survive a save")
			if g.state.get("chapter",{}).get("won",false): break
		expect(g.state.get("chapter",{}).get("won",false),"No unmodified seed-42 path for "+goal)
