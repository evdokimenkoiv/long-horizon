extends SceneTree

var checks = 0
var failures = 0
func _initialize(): call_deferred("run")
func expect(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(why)
func step(s: Dictionary, orders: Array = []) -> Dictionary:
	var commands = []
	for input in orders:
		var c = input.duplicate(true)
		c.country = 0
		c.turn = s.turn
		c.command_id = "audit:%d:%d" % [s.turn,commands.size()]
		commands.append(c)
	if not s.event.is_empty() and not commands.any(func(c): return c.type == "event"):
		commands.append({"country":0,"turn":s.turn,"command_id":"audit:event","type":"event","id":s.event.id,"choice":"wait"})
	var outcome = Simulation.step(s,commands,false)
	expect(outcome.ok,"Causal scenario could not advance")
	return outcome.get("state",{})

func check_trade():
	var s = Simulation.create_world(42)
	s.regions[1].power = 200
	s.stocks.fuel = 100
	s.stocks.materials = 20
	s.partner = NeighbourDeals.initial()
	s.academy = NeighbourDeals.initial()
	for p in [s.partner,s.academy]:
		p.met = 2
		p.reputation = 65
		p.last_delivery = s.turn
	s.security.relations = 45
	var with_both = step(s)
	expect(with_both.report.fuel_price==1 and with_both.report.produced.equipment==6 and with_both.report.get("partner_machine",false),"Partnership did not reach production")
	expect(with_both.report.used.materials==12,"Free machinery inputs")
	for id in NeighbourDeals.PARTNERS:
		var low = s.duplicate(true)
		NeighbourDeals.view(low,id).reputation = 64
		var r = step(low).report
		expect(r.fuel_price==(2 if id=="harbor" else 1),"Wrong partner blocked fuel")
		expect(r.produced.equipment==(5 if id=="academy" else 6),"Wrong partner blocked assembly")
		low = s.duplicate(true)
		low.security.war = true
		expect(NeighbourDeals.benefit_turns(low,id)==0,"Partners during war")
		low.security.war = false
		low.turn = 3
		expect(NeighbourDeals.benefit_turns(low,id)==0,"Benefit never expired")
	var cold = s.duplicate(true)
	cold.security.relations = 44
	var alone = step(cold)
	expect(alone.report.fuel_price==2 and alone.report.produced.equipment==5,"Diplomatic threshold ignored")
	var restored = step(cold,[{"type":"security","action":"talk"}])
	expect(restored.report.fuel_price==1 and restored.report.produced.equipment==6,"Talks did not restore trade")
	s.stocks.materials = 10
	var limited = step(s)
	expect(limited.report.produced.equipment==5 and not limited.report.has("partner_machine"),"Phantom extra machine")

func run():
	check_trade()
	check_factory()
	check_repairs_and_migration()
	check_import_events()
	check_timing_and_explanations()
	check_campaigns()
	print("CAUSAL_LOGIC_TESTS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func check_factory():
	var world = Simulation.create_world(42)
	for r in world.regions: r.power = 0
	var dark = step(world)
	expect(dark.report.produced.energy == 0 and dark.report.produced.equipment == 0,"Factory manufactured without electricity")
	expect(dark.report.used.materials == 0,"Unpowered assembly consumed materials")
	world.regions[1].power = 200
	world.stocks.materials = 6
	var lit = step(world)
	expect(lit.report.produced.equipment == 3 and lit.report.used.materials == 6,"Factory exceeded opening materials or failed with power")
	expect(lit.regions[1].last_output.equipment == 3 and lit.report.used.energy >= 6,"Assembly missing from town or energy report")
	world.stocks.materials = 0
	var empty = step(world)
	expect(empty.report.produced.materials > 0 and empty.report.produced.equipment == 0,"New material output fed itself in the same quarter")
	var next = step(empty)
	expect(next.report.produced.equipment > 0,"Stored materials did not reach assembly on the next turn")
	world.stocks.materials = 80
	world.regions[1].power = 10
	var rationed = step(world)
	expect(rationed.report.produced.equipment < 5,"Assembly ignored power rationing")
	world.stocks.materials = 0
	var no_assembly = step(world)
	for good in ["food","materials","services"]:
		expect(no_assembly.report.produced[good] == rationed.report.produced[good],"Assembly silently displaced essential production")

func check_repairs_and_migration():
	var world = Simulation.create_world(42)
	for index in 3:
		world.treasury = 250
		world.regions[0].condition = 60
		var before = world.duplicate(true)
		world = step(world,[{"type":"project","project":"repair","region":0}])
		expect(world.regions[0].condition == 79 and world.regions[0].upkeep == 0,"Repair created a recurring building or ignored wear")
		expect(world.report.command_spending == 35 and world.report.command_stock_delta.materials == -5 and world.report.command_stock_delta.equipment == -1,"Repair stopped paying its quoted one-off costs")
		expect(world.report.upkeep == 16 and before.regions[0].built.repair == index,"Repair changed past state or future upkeep")
	var legacy = GameSession.new(42)
	legacy.state.version = 5
	legacy.state.regions[0].built = {"roads":1,"power":1,"school":1,"repair":3}
	legacy.state.regions[0].upkeep = 15
	var bytes = legacy.serialized_game()
	var migrated = GameSession.decode_save(bytes)
	expect(not migrated.is_empty() and migrated.migrated_from == 5,"Rules 5 did not migrate")
	expect(migrated.state.regions[0].upkeep == 12 and migrated.state.regions[0].built.repair == 3,"Migration lost buildings or retained repair surcharge")
	legacy.state = migrated.state
	var again = GameSession.decode_save(legacy.serialized_game())
	expect(again.state == legacy.state and not again.has("migrated"),"Migration repeated its upkeep correction")
	for id in Catalog.LEGACY_EVENT_COPY:
		var old = GameSession.new(42)
		old.state.version = 5
		old.state.event = Catalog.events().filter(func(e): return e.id == id)[0]
		for field in Catalog.LEGACY_EVENT_COPY[id]: old.state.event[field] = Catalog.LEGACY_EVENT_COPY[id][field]
		var updated = GameSession.decode_save(old.serialized_game())
		expect(not updated.is_empty() and updated.state.event == Catalog.events().filter(func(e): return e.id == id)[0],"Pending legacy port event was lost")
		old.state.event.cost = 999
		expect(GameSession.decode_save(old.serialized_game()).is_empty(),"Migration accepted a forged event price")
	# Text-only revisions must also load in current-rules saves, including a
	# queued response and an older event inside the island's timeline.
	for event in Catalog.events():
		var old = GameSession.new(42)
		old.state.event = event.duplicate(true)
		for key in Catalog.PREVIOUS_EVENT_COPY[event.id]: old.state.event[key] = Catalog.PREVIOUS_EVENT_COPY[event.id][key]
		old.journal.start = old.state.duplicate(true)
		expect(old.queue_command({"type":"event","id":event.id,"choice":"wait"}).is_empty(),"Old event cannot be answered")
		var updated = GameSession.decode_save(old.serialized_game())
		expect(not updated.is_empty() and updated.state.event == event and updated.queued == old.queued,"Copy revision lost event or planned answer")
		expect(GameSession.valid_state(updated.journal.start),"Copy revision lost historical event")
		old.state.event.body += " forged"
		expect(GameSession.decode_save(old.serialized_game()).is_empty(),"Copy migration accepted arbitrary event text")
	var path = "res://.local/rules5-audit-%d.json" % Time.get_ticks_usec()
	var f = FileAccess.open(path,FileAccess.WRITE)
	f.store_string(bytes)
	f.close()
	legacy.save_path = path
	expect(legacy.load_game().is_empty() and FileAccess.get_file_as_string(path+".rules-v5.json") == bytes,"Migration failed to archive the original save")
	for suffix in ["",".rules-v5.json"]: DirAccess.remove_absolute(path+suffix)

func check_import_events():
	for id in ["port","fuel"]:
		var world = Simulation.create_world(42)
		world.trade = "food"
		world.event = Catalog.events().filter(func(e): return e.id == id)[0]
		var wait = step(world,[{"type":"event","id":id,"choice":"wait"}])
		var help = step(world,[{"type":"event","id":id,"choice":"help"}])
		expect(world.event.body.contains("еды и топлива"),"Port card hides its food-supply effect")
		expect(wait.report.imports.food == 11 and wait.report.imports.fuel == 9,"Port interruption disagrees with its stated half-capacity effect")
		expect(help.report.imports.food == 22 and help.report.imports.fuel == 18,"Paid reroute failed to preserve supplies")
		expect(help.report.command_spending == world.event.cost,"Rerouting charged a different cost")
		for turn in world.event.duration:
			wait = step(wait)
		expect(wait.report.imports.food == 22 and wait.report.imports.fuel == 18,"Temporary interruption never expired")

func check_timing_and_explanations():
	var game = GameSession.new(42,null,true)
	game.queue_command(Catalog.market_road_order(true))
	game.advance()
	expect(game.state.report.learning_reason == "road" and not LearningPath.explanation(game.state).is_empty(),"Road unlock has no stated cause")
	var idle = GameSession.new(42,null,true)
	for i in 2: idle.advance()
	expect(idle.state.report.learning_reason == "time" and LearningPath.explanation(idle.state).contains("со временем"),"Time unlock pretends the player completed a task")
	var world = Simulation.create_world(42)
	world = step(world,[{"type":"project","project":"power","region":1}])
	for i in 2: world = step(world)
	expect(world.regions[1].built.power == 1 and world.regions[1].extra_energy == 0,"A newly built plant generated before the promised first production turn")
	world = step(world)
	expect(world.regions[1].extra_energy > 0,"Completed plant never supplied electricity")

func check_campaigns():
	for tutorial in [false,true]:
		for code in 48:
			var game = GameSession.new(code,null,tutorial)
			for turn in Catalog.MAX_TURNS:
				if turn == 0: game.queue_command(Catalog.market_road_order(true))
				if turn == 1:
					game.queue_command({"type":"project","project":"power","region":1})
					game.queue_command({"type":"security","action":"food_pact"})
				if turn == 2:
					game.queue_command({"type":"tax","value":30})
					game.queue_command({"type":"trade","value":"food"})
				if not game.state.event.is_empty(): game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
				var original = game.state.duplicate(true)
				var forecast = game.forecast()
				expect(forecast.ok and game.state == original,"Forecast mutated a campaign")
				expect(game.advance().is_empty(),"A valid economic campaign stalled")
				expect(game.state.report == forecast.planned.report,"Displayed plan and actual accounting diverged without an intervening decision")
				expect(GameSession.valid_state(game.state),"A completed turn cannot be saved")
				expect(game.state.report.used.materials == game.state.report.produced.equipment*2,"Equipment created or lost input materials")
				expect(game.state.report.produced.equipment == game.state.regions[1].last_output.equipment,"Country and town assembly totals disagree")
				expect(game.state.treasury+game.state.households+game.state.firms+game.state.external == original.treasury+original.households+original.firms+original.external,"Money appeared without a payer")
