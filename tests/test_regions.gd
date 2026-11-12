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
	print("REGION_TESTS: ",failures," failures")
	quit(0 if failures == 0 else 1)
