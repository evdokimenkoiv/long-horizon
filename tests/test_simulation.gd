extends SceneTree

var failures = 0
var checks = 0

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func no_cost_event(s: Dictionary, suffix: int = 0) -> Array:
	if s.event.is_empty():
		return []
	return [{"country": 0, "turn": int(s.turn), "type": "event", "id": s.event.id, "choice": "wait", "command_id": "event:%d:%d" % [s.turn, suffix]}]

func _init() -> void:
	call_deferred("run")

func check_market_orders() -> void:
	var game = GameSession.new(42)
	for i in range(2): game.advance()
	game.state.stocks.food = 0
	for r in game.state.regions: r.farm = 0
	game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
	game.queue_command({"type":"market_order","market":true})
	game.queue_command({"type":"trade","value":"food","market":true})
	expect(game.queued.size() == 3, "Import erased the independent one-off purchase")
	var start = game.state.duplicate(true)
	var orders = game.queued.duplicate(true)
	var baseline = Simulation.step(start,[orders[0]],false)
	expect(game.advance().is_empty(), "Import choice blocked the event answer")
	var effect = game.state.report.market_effect
	expect(effect.action == "market_package" and effect.difference > 0 and effect.difference == game.state.report.food_sold-baseline.state.report.food_sold, "Wrong combined market attribution")
	expect(Simulation.step(start,orders).state == game.state, "Market effect lost on replay")
	game = GameSession.new(42)
	game.queue_command({"type":"tax","value":10,"market":true})
	expect(game.advance().is_empty() and game.state.report.market_effect.difference == 0, "Tax cut credited for food people could already buy")
	game.advance()
	expect(not game.state.report.has("market_effect"), "Stale market result on a later turn")

func check_market_projection() -> void:
	var game = GameSession.new(42)
	game.state.households = 110
	game.state.firms = 0
	game.state.support_limit = 0
	var payout = {"type":"market_payout","market":true}
	var opening = game.state.duplicate(true)
	payout.outlook = game.market_projection(payout)
	expect(payout.outlook == {"food":0,"bought":1,"treasury":-1}, "Cash assistance misrepresented as a shipment")
	var order = {"type":"market_order","market":true}
	var supply = game.market_projection(order)
	expect(supply.food == 1 and supply.bought == 0 and supply.treasury == -1, "Food supply confused with affordable purchases")
	expect(game.state == opening and game.queued.is_empty() and game.next_id == 1, "Viewing alternatives changed the game")
	game.queue_command(payout)
	game.queue_command({"type":"support","value":35})
	expect(game.advance().is_empty(), "Could not execute modified plan")
	var effect = game.state.report.market_effect
	expect(effect.outlook.bought == 1 and effect.actual.bought == 0, "Later plan change erased the original forecast")
	expect(effect.reasons.bought.contains("всю нужную еду") and not effect.reasons.has("food"), "Satisfied demand mistaken for a shortage")
	game.advance()
	var event = game.state.event.duplicate(true)
	var rng = game.state.rng
	var conditional = game.market_projection(order)
	expect(Simulation.valid_market_trends(conditional) and game.state.event == event and game.state.rng == rng and game.queued.is_empty(), "Conditional preview answered the event or advanced RNG")
	game.queue_command(order)
	expect(not game.advance().is_empty(), "Conditional preview bypassed event decision")

func check_market_explanation() -> void:
	var game = GameSession.new(42)
	game.state.stocks.food = 0
	game.state.firms = 0
	game.state.households = 0
	for r in game.state.regions: r.farm = 0
	var c = {"market":true,"type":"market_order"}
	var estimate = game.market_estimate(c)
	c.outlook = estimate.actual
	c.forecast_evidence = estimate.evidence
	game.queue_command(c)
	game.queue_command({"type":"support","value":0})
	expect(game.advance().is_empty(), "Could not exercise the affordability cap")
	var effect = game.state.report.market_effect
	expect(effect.actual.food == 1 and effect.actual.bought == 0 and effect.reasons.bought.contains("не хватило денег"), "Unsold food not linked to purchasing power")
	game = GameSession.new(42)
	game.state.firms = 0
	c = {"market":true,"type":"trade","value":"food"}
	estimate = game.market_estimate(c)
	c.outlook = estimate.actual
	c.forecast_evidence = estimate.evidence
	game.queue_command(c)
	game.queue_command({"type":"project","region":0,"project":"power"})
	expect(game.advance().is_empty(), "Could not fund suppliers through a project")
	effect = game.state.report.market_effect
	expect(effect.actual.food == 1 and effect.reasons.food.contains("границы"), "Increased imports not explained")
	expect(effect.reasons.has("treasury") and effect.reasons.treasury.contains("налог"), "Missing treasury driver")

func run() -> void:
	var start_time = Time.get_ticks_msec()
	check_market_orders()
	check_market_projection()
	check_market_explanation()
	var original = Simulation.create_world(42)
	expect(original == Simulation.create_world(42), "Same seed differs")
	expect(original != Simulation.create_world(43), "Different seeds identical")
	var project = {"country": 0, "turn": 0, "type": "project", "project": "power", "region": 0, "command_id": "build"}
	var started = Simulation.step(original, [project])
	expect(started.ok, "Project rejected")
	expect(original == Simulation.create_world(42), "Step mutated source")
	expect(started.state.regions[0].power == original.regions[0].power, "Project acts instantly")
	expect(started.state.projects[0].remaining == 2, "Project delay wrong")
	var built = started.state
	for i in range(2):
		built = Simulation.step(built, no_cost_event(built)).state
	expect(built.regions[0].power == original.regions[0].power + 24, "Power completion failed")
	expect(built.projects.is_empty(), "Completed project remains")
	expect(started.state.regions[0].built.power == 0 and built.regions[0].built.power == 1, "Map shows unbuilt capacity")
	expect(built.regions[0].extra_energy == 0 and built.report.news[0].contains("Станция готова"), "Completion incorrectly lights the city")
	var lit = Simulation.step(built,no_cost_event(built)).state
	expect(lit.regions[0].extra_energy > 0 and lit.report.news[0].contains("зажглись"), "Actual extra generation not shown")
	var dry = lit.duplicate(true)
	dry.stocks.fuel = 0
	dry.firms = 0
	var unlit = Simulation.step(dry,no_cost_event(dry)).state
	expect(unlit.regions[0].extra_energy == 0 and unlit.regions[0].built.power == 1 and unlit.report.news[0].contains("погасли"), "Fuel shortage did not extinguish the lights")
	var old = built.duplicate(true)
	for r in old.regions:
		r.erase("built")
		r.erase("extra_energy")
	var old_file = "res://.local/pre-atlas-save.json"
	var legacy_file = FileAccess.open(old_file,FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({"schema":1,"state":old,"queued":[],"next_id":2}))
	legacy_file.close()
	var legacy_session = GameSession.new(7)
	legacy_session.save_path = old_file
	expect(legacy_session.load_game().is_empty() and legacy_session.state.regions[0].built == built.regions[0].built, "Old saves lost completed infrastructure")
	var roundtrip = GameSession.new(0)
	roundtrip.state = lit
	roundtrip.journal = IslandChronicle.initial(lit)
	roundtrip.save_path = "res://.local/powered-atlas-save.json"
	expect(roundtrip.save_game().is_empty() and roundtrip.load_game().is_empty() and roundtrip.state == lit,"Lit city did not survive save/load")
	expect(not Simulation.step(original, [project, project]).ok, "Duplicate command executed")
	expect(not Simulation.step(started.state, [project]).ok, "Stale command executed")
	var alien = project.duplicate()
	alien.country = 1
	expect(not Simulation.step(original, [alien]).ok, "Foreign country command accepted")
	var poor = original.duplicate(true)
	poor.treasury = 0
	expect(not Simulation.step(poor, [project]).ok, "Unfunded project accepted")
	var materials_missing = original.duplicate(true)
	materials_missing.stocks.materials = 0
	expect(not Simulation.step(materials_missing, [project]).ok, "Project without materials accepted")
	var dark = original.duplicate(true)
	for region in dark.regions:
		region.power = 0
	var dark_result = Simulation.step(dark).state
	expect(dark_result.report.produced.food == 0 and dark_result.report.produced.materials == 0, "Production ignored electricity")
	var event_state = Simulation.step(Simulation.step(original).state).state
	expect(not event_state.event.is_empty(), "Scheduled event missing")
	expect(not Simulation.step(event_state).ok, "Unanswered event was skipped")
	var answered = Simulation.step(event_state, no_cost_event(event_state))
	expect(answered.ok, "Event answer failed")
	expect(not Simulation.step(answered.state, no_cost_event(event_state)).ok, "Event reward could be replayed")
	var future_before = original.duplicate(true)
	var future = Simulation.epilogue(original)
	expect(original == future_before, "Epilogue modified live state")
	expect(future.points[0].turn == 20 and future.points[1].turn == 40, "Epilogue horizon incorrect")
	expect(future == Simulation.epilogue(original), "Epilogue is not reproducible")
	test_budget_v2(original)
	test_explanations_v3(original)

	var session = GameSession.new(7)
	session.save_path = "res://.local/test-campaign.json"
	expect(session.queue_command({"type": "project", "project": "school", "region": 1}).is_empty(), "Queue failed")
	expect(session.queue_command({"type": "tax", "value": 10}).is_empty(), "Tax queue failed")
	expect(session.queue_command({"type": "tax", "value": 30}).is_empty() and session.queued.size() == 2, "Policy replacement failed")
	var live_before = session.state.duplicate(true)
	var queued_before = session.queued.duplicate(true)
	expect(session.save_game().is_empty(), "Save failed")
	var restored = GameSession.new(9)
	restored.save_path = session.save_path
	expect(restored.load_game().is_empty(), "Load failed")
	expect(restored.state == live_before and restored.queued == queued_before, "Save round trip mismatch")
	expect(session.advance().is_empty() and restored.advance().is_empty(), "Advance after restore failed")
	expect(session.state == restored.state, "Save/load changes future")
	# Valid backup must survive a truncated primary file.
	expect(restored.save_game().is_empty(), "Backup save failed")
	var corrupt = FileAccess.open(session.save_path, FileAccess.WRITE)
	corrupt.store_string("{truncated")
	corrupt.close()
	var recovery = GameSession.new(99)
	recovery.save_path = session.save_path
	expect(recovery.load_game().is_empty(), "Backup recovery failed")
	expect(recovery.state.turn == 0 and recovery.queued == queued_before, "Backup contents incorrect")
	var malformed = original.duplicate(true)
	malformed.regions = [1,2,3]
	expect(not GameSession.valid_state(malformed), "Malformed regions accepted")
	malformed = original.duplicate(true)
	malformed.stocks.fuel = -10
	expect(not GameSession.valid_state(malformed), "Negative inventory accepted")
	malformed = original.duplicate(true)
	malformed.version = 900
	expect(not GameSession.valid_state(malformed), "Unknown rules accepted")
	var invalid_path = "res://.local/invalid-campaign.json"
	corrupt = FileAccess.open(invalid_path, FileAccess.WRITE)
	corrupt.store_string(JSON.stringify({"schema":1,"state":malformed,"queued":[],"next_id":1}))
	corrupt.close()
	recovery.save_path = invalid_path
	var unchanged = recovery.state.duplicate(true)
	expect(not recovery.load_game().is_empty() and recovery.state == unchanged, "Invalid load replaced campaign")

	# Long runs exercise depletion, debt cap, event cycles and all stock/cash invariants.
	for seed_value in range(1, 101):
		var a = Simulation.create_world(seed_value)
		var b = Simulation.create_world(seed_value)
		var money = int(a.treasury) + int(a.firms) + int(a.households) + int(a.external)
		for turn in range(120):
			var orders = no_cost_event(a)
			if turn == 0:
				orders.append({"country":0,"turn":0,"type":"trade","value":["balanced","food","exports"][seed_value % 3],"command_id":"trade"})
			var first = Simulation.step(a, orders)
			var second = Simulation.step(b, orders)
			expect(first.ok and second.ok, "Stress step failed")
			a = first.state
			b = second.state
			expect(a == b, "Replay mismatch seed %d turn %d" % [seed_value, turn])
			expect(int(a.treasury) + int(a.firms) + int(a.households) + int(a.external) == money, "Money created without counterparty")
			expect(a.treasury >= 0 and a.firms >= 0 and a.households >= 0 and a.debt <= 300, "Financial invariant failed")
			expect(a.report.treasury_open + a.report.taxes - a.report.upkeep - a.report.support - a.report.interest - a.report.command_spending + a.report.manual_borrowed + a.report.borrowed - a.report.repaid == a.treasury, "Treasury reconciliation failed")
			for good in Catalog.GOODS:
				expect(a.stocks[good] >= 0, "Negative stock " + good)
				var opening = 0 if good in ["energy", "services"] else int(a.report.opening[good])
				var expected = opening + int(a.report.imports[good]) + int(a.report.produced[good]) - int(a.report.exports[good]) - int(a.report.used[good])
				expect(expected == int(a.stocks[good]), "Goods accounting mismatch: " + good)
	print("TESTS: %d checks, %d failures, %d ms; 100 seeds x 120 turns with replay" % [checks, failures, Time.get_ticks_msec() - start_time])
	quit(0 if failures == 0 else 1)

func test_budget_v2(original: Dictionary) -> void:
	var session = GameSession.new(42)
	session.state.treasury = 0
	var money_before = session.state.treasury + session.state.firms + session.state.households + session.state.external
	expect(session.queue_command({"type":"borrow", "amount":100}).is_empty(), "Manual loan rejected")
	expect(session.queue_command({"type":"project", "project":"power", "region":0}).is_empty(), "Borrowing cannot fund project")
	expect(session.queue_command({"type":"support", "value":0}).is_empty(), "Support policy rejected")
	var live = session.state.duplicate(true)
	var queued = session.queued.duplicate(true)
	var forecast = session.forecast()
	expect(forecast.ok and session.state == live and session.queued == queued, "Forecast mutated campaign")
	expect(forecast.planned.report.manual_borrowed == 100 and forecast.planned.report.command_spending == 90, "Loan mixed with income or project cost")
	expect(forecast.planned.report.interest_due == 5, "Manual loan timing wrong")
	expect(session.advance().is_empty(), "Funded plan failed")
	expect(session.state.report == forecast.planned.report, "Forecast differs from actual report")
	var s = session.state
	expect(s.treasury + s.firms + s.households + s.external == money_before, "Loan generated money without lender")
	var treasury_delta = 0
	for e in s.report.ledger:
		if e.to == "treasury": treasury_delta += e.amount
		if e.from == "treasury": treasury_delta -= e.amount
	expect(treasury_delta == s.report.balance and s.treasury == live.treasury + treasury_delta, "Ledger misses command spending")
	for good in ["materials", "equipment"]:
		var r = s.report
		expect(r.opening[good] + r.command_stock_delta[good] + r.imports[good] + r.produced[good] - r.used[good] - r.exports[good] == r.closing[good], "Project goods absent from report")
	expect(not session.queue_command({"type":"borrow", "amount":301}).is_empty(), "Debt cap bypassed")
	expect(not session.queue_command({"type":"borrow", "amount":-1}).is_empty(), "Negative loan accepted")
	expect(not session.queue_command({"type":"repay", "amount":101}).is_empty(), "Overpayment accepted")
	session = GameSession.new(42)
	session.state.debt = 50
	expect(session.queue_command({"type":"repay", "amount":50}).is_empty(), "Repayment rejected")
	forecast = session.forecast()
	expect(forecast.planned.debt == 0 and forecast.planned.report.repaid == 50 and forecast.planned.report.interest_due == 0, "Repayment does not remove interest")
	var household_poor = original.duplicate(true)
	household_poor.households = 0
	household_poor.firms = 0
	household_poor.support_limit = 35
	var supported = Simulation.step(household_poor).state
	household_poor.support_limit = 0
	var unsupported = Simulation.step(household_poor).state
	expect(supported.report.food_sold > unsupported.report.food_sold, "Support arrives after purchases")
	var broke = original.duplicate(true)
	broke.treasury = 0
	broke.firms = 0
	var emergency = Simulation.step(broke).state
	expect(emergency.report.borrowed == 16, "Emergency credit not covering upkeep")
	broke.auto_credit = false
	var unfunded = Simulation.step(broke).state
	expect(unfunded.report.borrowed == 0 and unfunded.report.unmet == 16, "Disabled emergency credit still borrows")
	expect(unfunded.regions[0].condition == original.regions[0].condition-3, "Unfunded upkeep not reflected")
	session = GameSession.new(42)
	session.state = Simulation.step(original).state
	var rng_before = session.state.rng
	forecast = session.forecast()
	expect(forecast.planned.event.is_empty() and forecast.planned.rng == rng_before and session.state.rng == rng_before, "Forecast revealed next event or consumed RNG")
	session.advance()
	expect(not session.state.event.is_empty() and session.state.report == forecast.planned.report, "Event boundary changes forecast accounting")
	expect(not session.forecast().ok, "Unanswered event silently assumed")
	session.queue_command({"type":"event", "id":session.state.event.id, "choice":"help"})
	forecast = session.forecast()
	expect(forecast.ok and forecast.baseline.report.command_spending == forecast.planned.report.command_spending, "Event answer differs between alternatives")
	session.queued.clear()
	session.state.treasury = 0
	session.queue_command({"type":"borrow", "amount":100})
	session.queue_command({"type":"event", "id":session.state.event.id, "choice":"help"})
	forecast = session.forecast()
	expect(forecast.ok and not forecast.baseline_available and forecast.planned.report.manual_borrowed == 100, "Loan-funded event has no honest forecast")
	# A real v1-shaped file, migrated without overwriting its original bytes.
	var legacy = original.duplicate(true)
	legacy.version = 1
	legacy.erase("support_limit")
	legacy.erase("auto_credit")
	var path = "res://.local/migration-v1.json"
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"state":legacy,"queued":[],"next_id":1}))
	file.close()
	session = GameSession.new(8)
	session.save_path = path
	expect(session.load_game().is_empty(), "Legacy save failed to migrate")
	expect(session.state.version == Catalog.RULES_VERSION and session.state.support_limit == 35 and session.state.auto_credit, "Legacy policy not preserved")
	expect(FileAccess.file_exists(path+".rules-v1.json") and JSON.parse_string(FileAccess.get_file_as_string(path)).state.version == 1, "Migration overwrote original")
	expect(session.save_game().is_empty(), "Migrated save cannot be written")
	var copy = GameSession.new(9)
	copy.save_path = path
	expect(copy.load_game().is_empty() and copy.state == session.state, "Migrated save roundtrip failed")

func test_explanations_v3(original: Dictionary) -> void:
	var explain = preload("res://ui/explanations.gd")
	var source = original.duplicate(true)
	for region in source.regions: region.condition = 55
	var before = source.duplicate(true)
	var maintained = Simulation.epilogue(source, true)
	expect(source == before, "Maintenance scenario mutated live state")
	expect(maintained == Simulation.epilogue(source, true), "Maintenance scenario is not reproducible")
	expect(maintained.repairs > 0 and maintained.repair_spending == maintained.repairs * 35, "Repairs not funded or accounted")
	expect(Simulation.epilogue(source).repairs == 0, "Default scenario silently repairs")
	var no_resources = source.duplicate(true)
	no_resources.stocks.equipment = 0
	no_resources.stocks.materials = 0
	for region in no_resources.regions: region.industry = 0
	expect(Simulation.epilogue(no_resources, true).repairs == 0, "Scenario builds without materials")
	var state = original.duplicate(true)
	for i in range(12):
		state = Simulation.step(state,no_cost_event(state)).state
		var r = state.report
		expect(r.food_sold == mini(r.food_need,mini(r.food_available,r.food_affordable)), "Food explanation differs from purchases")
		expect(r.services_sold == mini(r.service_need,mini(r.service_available,r.service_affordable)), "Service explanation differs from purchases")
		if r.energy_available >= r.energy_need:
			for line in state.log:
				expect(not line.contains("Нехватка ограничивает"), "False energy warning")
	var fixture = {"food_sold":2,"food_need":10,"food_available":20,"food_affordable":2}
	expect(explain.needs(fixture,"food").contains("не могут их оплатить"), "Money shortage hidden")
	fixture.food_available = 2
	expect(explain.needs(fixture,"food").contains("и товаров, и денег"), "Combined shortage hidden")
	fixture.food_affordable = 20
	expect(explain.needs(fixture,"food").contains("Еды доступно меньше"), "Supply shortage hidden")
	fixture.erase("food_available")
	expect(explain.needs(fixture,"food").contains("После хода станет понятно"), "Legacy report invents a cause")
	var legacy = GameSession.new(42)
	legacy.state = state
	for key in ["food_available","food_affordable","service_available","service_affordable"]: legacy.state.report.erase(key)
	legacy.save_path = "res://.local/v2-compatible.json"
	expect(legacy.save_game().is_empty(), "v2-shaped save failed")
	var loaded = GameSession.new(1)
	loaded.save_path = legacy.save_path
	expect(loaded.load_game().is_empty() and loaded.state == legacy.state, "v2 save incompatible with v3 UI")
