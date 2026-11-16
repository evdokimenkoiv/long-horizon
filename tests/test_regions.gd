extends SceneTree

var failures = 0

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func turn(s: Dictionary) -> Dictionary:
	var result = Simulation.step(s,[],false)
	expect(result.ok,"Regional simulation failed")
	return result.state

func _initialize() -> void:
	var grid = Simulation.Grid.dispatch([0,4,25],[14,20,5])
	expect(grid.served == [8,14,5] and grid.sent == [0,0,19] and grid.loss == 1,"Dispatch must serve home first, then divide available imports")
	grid = Simulation.Grid.dispatch([99,4,25],[14,4,5])
	expect(grid.sent == [0,0,0] and grid.loss == 0,"Idle lines wasted power")
	grid = Simulation.Grid.dispatch([0,0,0],[10,10,10])
	expect(grid.served == [0,0,0] and grid.loss == 0,"Idle stations created power")
	var s = Simulation.create_world(42)
	s.regions[1].power = 0
	var without = turn(s)
	s.regions[2].power += 24
	s.regions[2].built.power = 1
	var connected = turn(s)
	expect(connected.regions[2].grid_out > 0 and connected.regions[1].grid_gain > 0,"Port plant failed to power city")
	expect(connected.regions[1].last_output.materials > without.regions[1].last_output.materials,"Imported power did not help city production")
	expect(connected.island_results.has("power") and connected.regions[1].built.power == 0,"City light mission ignored imported power")
	var school = GameSession.new(42)
	school.save_path = "res://.local/regions-cohort.json"
	expect(school.queue_command({"type":"project","region":1,"project":"school"}).is_empty(),"School could not be queued")
	school.state = Simulation.step(school.state,school.queued,false).state
	school.queued.clear()
	for i in range(3): school.state = turn(school.state)
	expect(school.state.study_turns == 2 and school.state.get("graduates",0) == 0,"Cohort should depart upon opening")
	school.state = turn(school.state)
	expect(school.save_game().is_empty() and school.load_game().is_empty() and school.state.study_turns == 1,"Cohort lost on save/load")
	school.state = turn(school.state)
	expect(school.state.report.graduate_return and school.state.graduates == 1,"Graduates did not return on time")
	var no_greenhouse = school.state.duplicate(true)
	no_greenhouse.graduates = 0
	var harvest = turn(school.state)
	expect(harvest.graduates == 1 and harvest.study_turns == 0,"Single college duplicated cohort")
	expect(harvest.regions[0].last_output.food > turn(no_greenhouse).regions[0].last_output.food,"Greenhouse did not produce extra food")
	test_grain_ship()
	test_road_crews()
	print("REGION_TESTS: ",failures," failures")
	quit(0 if failures == 0 else 1)

func test_road_crews() -> void:
	var game = GameSession.new(42)
	var road = {"type":"project","project":"roads","region":0,"extra_crew":true}
	game.state.treasury = 79
	expect(not game.queue_command(road).is_empty() and game.queued.is_empty(),"Extra crew exceeded the available budget")
	game.state.treasury = 80
	expect(game.queue_command(road).is_empty() and game.preview().treasury == 0,"Second crew did not reserve its full price")
	game.save_path = "res://.local/road-crews.json"
	expect(game.save_game().is_empty() and game.load_game().is_empty(),"Crew order lost on reload")
	expect(game.advance().is_empty() and game.state.regions[0].built.roads == 1 and game.state.report.command_spending == 80,"Expedited road did not open for the quoted cost")
	var standard = GameSession.new(42)
	road.erase("extra_crew")
	standard.queue_command(road)
	standard.advance()
	expect(standard.state.projects[0].remaining == 1 and standard.state.report.command_spending == 60,"Legacy road order changed")
	standard.advance()
	expect(standard.state.regions[0].access == game.state.regions[0].access,"Second crew changed the quality of the road")

func test_grain_ship() -> void:
	var game = GameSession.new(42)
	game.state.turn = 4
	game.state.stocks.food = 150
	game.state = Simulation.step(game.state).state
	expect(game.state.event == Catalog.GRAIN_OFFER,"Peaceful port did not receive offer")
	var offer = {"type":"event","id":"grain_ship","choice":"help"}
	var before = game.state.duplicate(true)
	expect(game.queue_command(offer).is_empty() and game.preview().stocks.food == before.stocks.food-8,"Reserve preview failed")
	expect(game.state == before,"Preview spent food")
	expect(game.queue_command({"type":"event","id":"grain_ship","choice":"wait"}).is_empty() and game.preview().stocks.food == before.stocks.food,"Declining sold grain")
	expect(game.queue_command(offer).is_empty() and game.advance().is_empty(),"Could not accept offer")
	expect(game.state.report.ledger.any(func(e): return e.reason == "grain_sale" and e.amount == 16 and e.to == "firms"),"Grain proceeds lost")
	game.save_path = "res://.local/grain-contract.json"
	expect(game.save_game().is_empty() and game.load_game().is_empty(),"Grain contract did not survive reload")
	var tomorrow = turn(game.state)
	expect(not tomorrow.report.has("ship_return"),"Equipment delivered early")
	var returned = turn(tomorrow)
	expect(returned.report.imports.equipment == 3 and not returned.has("ship_due") and turn(returned).report.imports.equipment == 0,"Equipment delivery missing or duplicated")
	tomorrow.security.war = true
	tomorrow.security.army = 24
	var delayed = turn(tomorrow)
	expect(delayed.has("ship_due") and delayed.report.imports.equipment == 0,"Delivery ignored war")
	delayed.security.war = false
	expect(turn(delayed).report.imports.equipment == 3,"Trade did not resume")
