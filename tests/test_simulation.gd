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

func run() -> void:
	var start_time = Time.get_ticks_msec()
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
			for good in Catalog.GOODS:
				expect(a.stocks[good] >= 0, "Negative stock " + good)
				var opening = 0 if good in ["energy", "services"] else int(a.report.opening[good])
				var expected = opening + int(a.report.imports[good]) + int(a.report.produced[good]) - int(a.report.exports[good]) - int(a.report.used[good])
				expect(expected == int(a.stocks[good]), "Goods accounting mismatch: " + good)
	print("TESTS: %d checks, %d failures, %d ms; 100 seeds x 120 turns with replay" % [checks, failures, Time.get_ticks_msec() - start_time])
	quit(0 if failures == 0 else 1)
