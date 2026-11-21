extends SceneTree
var checks = 0
var failures = 0

func expect(ok: bool, detail: String):
	checks += 1
	if not ok:
		failures += 1
		if failures < 20: push_error(detail)

func orders(s: Dictionary, choices: Array) -> Array:
	var result = []
	for i in choices.size():
		var c = choices[i].duplicate(true)
		c.country = 0; c.turn = s.turn; c.command_id = str(i)
		result.append(c)
	return result

func step(s: Dictionary, choices: Array = []) -> Dictionary:
	var result = Simulation.step(s,orders(s,choices),false)
	expect(result.ok,"Valid turn rejected: "+str(choices))
	return result.get("state",s)

func audit(before: Dictionary, s: Dictionary):
	expect(GameSession.valid_state(s),"A completed campaign cannot be saved")
	var r: Dictionary = s.report
	for good in Catalog.GOODS:
		var opening = 0 if good in ["energy","services"] else r.opening[good]+r.command_stock_delta[good]
		expect(opening+r.imports[good]+r.produced[good]-r.used[good]-r.exports[good] == r.closing[good],"Lost stock: "+good)
	expect(s.treasury+s.firms+s.households+s.external == before.treasury+before.firms+before.households+before.external,"Created money")
	for change in r.map_changes: expect(MapChanges.valid(change),"Invalid map result "+str(change))

func _initialize():
	check_trade()
	check_orders()
	check_events()
	check_maintenance()
	check_power_and_road()
	check_migration()
	check_campaigns()
	print("ECONOMY_INTEGRITY_TESTS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func check_trade():
	var game = GameSession.new(42)
	for channel in ["food","exports"]:
		expect(game.queue_command({"type":"trade","channel":channel,"enabled":true}).is_empty(),"Independent trade direction rejected")
	expect(game.queued.size() == 2 and game.preview().trade == "both","Trade directions replace each other")
	var original = game.state.duplicate(true)
	var forecast = game.forecast()
	expect(game.state == original and game.advance().is_empty(),"Trade preview mutated state")
	expect(game.state.report == forecast.planned.report and game.state.report.imports.food == 22 and game.state.report.exports.materials == 20,"Combined shipments or forecast wrong")
	audit(original,game.state)
	game.queue_command({"type":"trade","channel":"food","enabled":false})
	expect(game.preview().trade == "exports","Stopping food imports stopped exports")
	game.queue_command({"type":"trade","channel":"food","enabled":true,"market":true})
	expect(game.preview().trade == "both","Market import erased exports")
	var copy = GameSession.from_transfer(game.transfer_code())
	expect(copy != null and copy.preview() == game.preview(),"Trade plan did not transfer")
	game.queue_command({"type":"trade","channel":"exports","enabled":false})
	expect(game.preview().trade == "food","Stopping exports stopped imports")
	game.queue_command({"type":"trade","channel":"food","enabled":false})
	expect(game.preview().trade == "balanced","Trade could not be turned off")

func check_orders():
	var game = GameSession.new(42)
	game.state.security.relations = 50
	expect(game.queue_command({"type":"security","action":"talk"}).is_empty(),"Talk rejected")
	expect(game.queue_command({"type":"security","action":"food_pact"}).is_empty(),"Pact discarded the talks it depended on")
	expect(game.queued.size() == 2 and game.advance().is_empty() and game.state.report.pact_food == 12,"Talk and contract did not execute together")
	game = GameSession.new(42)
	game.state.security.war = true; game.state.security.army = 36
	game.queue_command({"type":"security","action":"ceasefire"})
	expect(game.queue_command({"type":"security","action":"reintegrate"}).is_empty(),"Reintegration erased the ceasefire")
	expect(game.advance().is_empty() and not game.state.security.war and game.state.security.army == 24 and game.state.report.security_upkeep == 4,"Peaceful demobilisation did not reduce costs")
	expect(game.state.security.cooldown == 8,"Ceasefire consumed a quarter of the promised pause immediately")
	game = GameSession.new(42)
	game.state.households = 0; game.state.firms = 0; game.state.stocks.food = 0
	for r in game.state.regions: r.farm = 0
	game.queue_command({"type":"market_payout","market":true})
	game.queue_command({"type":"market_order","market":true})
	expect(game.queued.size() == 2,"Cash and food aid replaced one another")
	var forecast = game.forecast()
	expect(game.advance().is_empty() and game.state.report == forecast.planned.report,"Combined aid differs from forecast")
	expect(game.state.report.food_sold == 10 and game.state.report.market_effect.action == "market_package","Combined aid did not get food into baskets")
	var s = Simulation.create_world(42)
	s.event = Catalog.events().filter(func(e): return e.id == "port")[0]
	var buy = {"type":"market_order"}
	var event = {"type":"event","id":"port","choice":"wait"}
	var first = step(s,[buy,event]); var second = step(s,[event,buy])
	expect(first.report.command_stock_delta.food == 5 and first.report.command_spending == 15,"One-off purchase bypassed border limits")
	expect(first.stocks == second.stocks and first.treasury == second.treasury,"Click order changed an identical border decision")
	s.event = {}; s.security.army = 36
	var war = {"type":"security","action":"campaign"}
	first = step(s,[buy,war]); second = step(s,[war,buy])
	expect(first.report.command_stock_delta.food == 5 and first.stocks == second.stocks,"Purchase bypassed wartime limits through click order")

func check_events():
	for e in Catalog.events()+[Catalog.GRAIN_OFFER]:
		expect(MapChanges.EVENTS.has(e.id),"Event has no map vocabulary: "+e.id)
		for choice in ["help","wait"]:
			var s = Simulation.create_world(42)
			s.event = e.duplicate(true)
			var choices = MapChanges.on_map(s)
			expect(choices[0].get("choice",false) and choices[0].id == "choice:"+e.id,"Map treats pending event as completed")
			var result = step(s,[{"type":"event","id":e.id,"choice":choice}])
			audit(s,result)
			expect(result.report.map_changes.any(func(c): return c.id == "event:"+e.id),"Response has no map result")
			if choice == "help" and e.id in ["training","exchange"]:
				var payment = result.report.ledger.filter(func(entry): return entry.reason == "event:"+e.id)[0]
				expect(payment.to == ("firms" if e.id == "training" else "external"),"Education paid the wrong provider")
			for i in 3: result = step(result)
			expect(result.shocks.is_empty(),"Temporary event never ended")
	var game = GameSession.new(42)
	game.state.event = Catalog.events().filter(func(e): return e.id == "export")[0]
	game.state.stocks.materials = Catalog.MATERIAL_RESERVE
	var original = game.state.duplicate(true)
	expect(not game.queue_command({"type":"event","id":"export","choice":"help"}).is_empty() and game.state == original and game.queued.is_empty(),"Empty export mission took money")
	game.state.stocks.materials += 4
	game.queue_command({"type":"event","id":"export","choice":"help"})
	expect(game.preview().stocks.materials == Catalog.MATERIAL_RESERVE,"Special export stole the building reserve")

func check_maintenance():
	var s = Simulation.create_world(42)
	s.treasury = 18; s.firms = 0; s.debt = 100; s.support_limit = 0; s.auto_credit = false
	s.security.army = 12
	for r in s.regions: r.condition = 80
	var result = step(s)
	expect(result.report.unpaid_interest == 5 and result.report.unpaid_upkeep == 0,"Unpaid interest mixed with maintenance")
	expect(result.regions[0].condition == 79 and result.security.discipline == 69,"Unpaid interest damaged paid roads or paid soldiers")
	expect(result.interest_arrears == 5 and Simulation.total_debt(result) == 105,"Unpaid interest vanished")
	var next = result.duplicate(true)
	next.treasury = 18; next.firms = 0; next.event = {}
	next = step(next)
	expect(next.report.interest_due == 10 and next.interest_arrears == 10,"Arrears did not carry into the next bill")
	next.treasury = 100; next.firms = 0; next.event = {}
	next = step(next,[{"type":"repay","amount":100}])
	expect(next.debt == 0 and next.interest_arrears == 10,"Principal repayment erased unpaid interest")
	next.treasury = 100; next.event = {}
	next = step(next)
	expect(next.report.interest_due == 10 and next.interest_arrears == 0,"Funded arrears were not settled")
	var saved = GameSession.new(42)
	saved.state = result
	expect(GameSession.decode_save(saved.serialized_game()).state.interest_arrears == 5,"Save lost arrears")
	s.treasury = 0
	result = step(s)
	expect(result.regions[0].condition == 77 and result.security.discipline == 61,"Unfunded upkeep lost its real consequences")

func check_power_and_road():
	var s = Simulation.create_world(42)
	s.firms = 0; s.stocks.fuel = 3
	for r in s.regions: r.power = 40; r.condition = 100
	var result = step(s)
	expect(result.regions.all(func(r): return r.used_fuel == 1 and r.generated_energy == 10),"Region iteration order monopolises scarce fuel")
	audit(s,result)
	s = Simulation.create_world(42)
	s.treasury = 80; s.firms = 0; s.households = 0; s.stocks.food = 0
	var fast = step(s,[Catalog.market_road_order(true)])
	# Independently model a slow completion with the same paid workforce: pay
	# the second crew's 20 coins, then order a normal 60-coin two-turn road.
	var slow = s.duplicate(true)
	slow.treasury -= 20; slow.firms += 20
	slow = step(slow,[Catalog.market_road_order(false)])
	for key in ["food_available","food_affordable","food_sold","food_need"]:
		expect(fast.report.road_effect[key] == slow.report[key],"Road comparison counted construction wages as delivery benefit: "+key)
	s.stocks.materials = 5
	result = step(s,[{"type":"project","project":"repair","region":0}])
	expect(not result.report.map_changes.any(func(c): return c.id == "production:equipment" and c.tone == -1),"Map falsely blamed energy when builders used all materials")

func check_migration():
	var game = GameSession.new(42)
	game.state.version = 6
	game.state.regions[0].built.repair = 3
	game.state.regions[0].built.power = 1
	game.state.regions[0].upkeep = 5
	var decoded = GameSession.decode_save(game.serialized_game())
	expect(not decoded.is_empty() and decoded.state.version == Catalog.RULES_VERSION and decoded.state.regions[0].upkeep == 5,"Rules 6 migration removed the old repair surcharge a second time")
	game.state = decoded.state
	expect(GameSession.decode_save(game.serialized_game()).state == game.state,"Rules 7 migration is not idempotent")

func check_campaigns():
	for seed_value in 32:
		var game = GameSession.new(seed_value,null,seed_value%2 == 0)
		for turn in 20:
			if turn == 0:
				game.queue_command({"type":"trade","channel":"food","enabled":true})
				game.queue_command({"type":"trade","channel":"exports","enabled":true})
			if turn == 1: game.queue_command(Catalog.market_road_order(true))
			if turn == 3: game.queue_command({"type":"project","project":"power","region":1})
			if turn == 6:
				game.queue_command({"type":"security","action":"talk"})
				game.queue_command({"type":"security","action":"food_pact"})
			if not game.state.event.is_empty(): game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
			var before = game.state.duplicate(true)
			var prediction = game.forecast()
			expect(prediction.ok and game.state == before and game.advance().is_empty(),"Mixed campaign failed")
			expect(game.state.report == prediction.planned.report,"Map/economy report disagrees with prediction")
			audit(before,game.state)
