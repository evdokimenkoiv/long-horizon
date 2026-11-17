extends SceneTree

var failures = 0
var checks = 0
var path = "res://.local/event-signs-%d.json" % Time.get_ticks_usec()

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func opening(code: int) -> GameSession:
	var game = GameSession.new(code)
	var rng = game.state.rng
	expect(not game.forecast().planned.has("sign"),"Turn-zero forecast disclosed a sign")
	expect(game.advance().is_empty(),"Could not start island")
	expect(game.state.rng == rng and not game.state.sign.has("hit"),"Observation consumed RNG or revealed the outcome")
	return game

func prepare(game: GameSession, choice: String) -> String:
	return game.queue_command({"type":"prepare_sign","id":game.state.sign.id,"choice":choice})

func round_trip(game: GameSession) -> void:
	game.save_path = path
	expect(game.save_game().is_empty(),"Could not save")
	var copy = GameSession.new(99)
	copy.save_path = path
	expect(copy.load_game().is_empty() and copy.state == game.state and copy.queued == game.queued,"Lost warning, plan or settled receipt on load")

func play(code: int, choice: String, hit: bool, late = "wait") -> Dictionary:
	var game = opening(code)
	var key: String = game.state.sign.id
	var base = game.state.duplicate(true)
	if choice:
		expect(prepare(game,choice).is_empty(),"Early choice unavailable")
		expect(game.state == base,"Selecting a response altered the world")
	round_trip(game)
	var preview = game.forecast().planned
	expect(preview.rng == base.rng and preview.event.is_empty() and not preview.report.has("sign_result"),"Preview revealed hidden weather")
	expect(game.advance().is_empty() and game.state.report == preview.report,"First turn forecast accounting changed")
	expect(game.state.sign.hit == hit and game.state.sign.choice == choice,"Outcome changed with the decision")
	var paid: int = EventSigns.COST[key] if choice == "protect" else 0
	expect(game.state.report.command_spending == paid,"Incorrect early charge")
	var sales = game.state.report.ledger.filter(func(e): return e.reason == "grain_sale")
	if choice == "sell":
		expect(sales == [{"from":"external","to":"firms","amount":Catalog.GRAIN_UNITS*2,"reason":"grain_sale"}],"Wrong payee or price for the neighbour's grain")
		expect(game.state.report.command_stock_delta.food == -Catalog.GRAIN_UNITS,"Sold grain was still available to families")
	else:
		expect(sales.is_empty() and game.state.report.command_stock_delta.food == 0,"Grain was lost without a sale")
	expect(game.state.shocks.is_empty() == (not hit or choice not in ["stock","sell"]),"Shock started at the wrong time")
	expect(not prepare(game,"protect").is_empty(),"Accepted a second preparation after the decision")
	var arrived = game.state.duplicate(true)
	if not game.state.event.is_empty():
		expect((game.state.event.id == key) == hit,"Cleared sign still delivered a weather event")
		expect(game.queue_command({"type":"event","id":game.state.event.id,"choice":late}).is_empty(),"Late response unavailable")
	else:
		expect(hit and choice != "","Unanswered event was swallowed")
	round_trip(game)
	preview = game.forecast().planned
	expect(game.advance().is_empty() and game.state.report == preview.report,"Settled harvest differed from the known forecast")
	var receipt: Dictionary = game.state.report.sign_result
	var acted = choice
	if hit and choice == "": acted = "late" if late == "help" else "stock"
	expect(receipt.id == key and receipt.hit == hit and receipt.choice == acted and not game.state.has("sign"),"Lost the outcome")
	expect(EventSigns.on_map(game.state,[]).stage == "result" and GameSession.valid_state(game.state),"Outcome missing on the map or save")
	round_trip(game)
	var settled = game.state.duplicate(true)
	expect(game.advance().is_empty() and not game.state.report.has("sign_result"),"Stale result overlay")
	return {"arrived":arrived,"settled":settled,"next":game.state}

func _initialize() -> void:
	var game = opening(42)
	expect(game.state.sign.id == "harvest","Missing introductory river on island 42")
	expect(prepare(game,"protect").is_empty() and prepare(game,"sell").is_empty() and game.queued.size() == 1,"Changing one's mind stacked the two decisions")
	expect(game.preview().treasury == game.state.treasury,"Cancelled irrigation still charged")
	var duplicate = game.queued[0].duplicate()
	duplicate.command_id = "duplicate"
	expect(not Simulation.step(game.state,[game.queued[0],duplicate]).ok,"Duplicate preparation accepted")
	game.queued.clear()
	game.state.stocks.food = Catalog.GRAIN_UNITS-1
	expect(not prepare(game,"sell").is_empty(),"Sold unavailable grain")
	game.state.stocks.food = 100
	game.state.security.war = true
	expect(not prepare(game,"sell").is_empty(),"Sold grain to an enemy")
	game.state.treasury = 0
	expect(not prepare(game,"protect").is_empty() and prepare(game,"stock").is_empty(),"Unfunded protection or no free choice")
	var irrigated = play(42,"protect",true)
	var kept = play(42,"stock",true)
	var sold = play(42,"sell",true)
	var late = play(42,"",true,"help")
	expect(irrigated.settled.regions[0].last_output.food > kept.settled.regions[0].last_output.food,"Irrigation did not protect actual field output")
	expect(kept.settled.regions[0].last_output.food == sold.settled.regions[0].last_output.food,"Selling grain changed crop yield")
	expect(late.settled.regions[0].last_output.food == irrigated.settled.regions[0].last_output.food and late.settled.report.command_spending == 28,"Late irrigation charged incorrectly or failed to protect")
	expect(irrigated.settled.report.command_spending == 0 and kept.settled.shocks[0].remaining == 1 and kept.next.shocks.is_empty(),"Wrong duration or double charge")
	var grid = play(1,"protect",true)
	var outage = play(1,"stock",true)
	expect(grid.settled.report.produced.energy > outage.settled.report.produced.energy and outage.settled.shocks.is_empty(),"Grid warning did not affect actual generation for one turn")
	var calm = play(4,"stock",false)
	var unnecessary = play(4,"protect",false)
	expect(calm.settled.report.produced.food == unnecessary.settled.report.produced.food,"Prep awarded a fictitious harvest in a calm season")
	var legacy = opening(42)
	legacy.state.erase("sign")
	expect(GameSession.valid_state(legacy.state) and legacy.advance().is_empty() and legacy.state.event.id == "export","Existing v0.29 event stream was rerolled")
	var corrupt = calm.settled.duplicate(true)
	corrupt.report.sign_result.choice = "late"
	expect(not GameSession.valid_state(corrupt),"Save contains impossible late protection from an event that never happened")
	var later = 0
	for seed_value in 60:
		var run = GameSession.new(seed_value)
		for turn in Catalog.MAX_TURNS:
			if not run.state.event.is_empty(): run.queue_command({"type":"event","id":run.state.event.id,"choice":"wait"})
			expect(run.advance().is_empty() and GameSession.valid_state(run.state),"Invalid seeded campaign")
			if run.state.has("sign") and run.state.sign.due == run.state.turn+1:
				expect(run.state.sign.due < Catalog.MAX_TURNS,"Warning arrived too late to play")
				if run.state.turn > 1: later += 1
				expect(run.state.sign.due != 5,"Warning collides with the first trade visit")
	expect(later > 0,"No warnings after the island's opening")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("EVENT_SIGN_TESTS: %d checks, %d later observations, %d failures" % [checks,later,failures])
	quit(1 if failures else 0)
