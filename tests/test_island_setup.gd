extends SceneTree

var failures = 0
var path = "res://.local/origin-%d.json" % Time.get_ticks_usec()

func _initialize() -> void: call_deferred("run")

func expect(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func check_generation() -> void:
	var rolled = {}
	for world_seed in range(256):
		var points = IslandOrigin.from_seed(world_seed)
		expect(IslandOrigin.valid(points) and points == IslandOrigin.from_seed(world_seed),"Invalid or unstable seed allocation")
		rolled[str(points)] = true
	expect(rolled.size() == 19,"Random generator missed a legal starting profile")
	for invalid in [[],[2,2],[2,2,1],[4,4,4],[-1,3,4],[5,1,0],[2.0,2,2],{"funds":6}]:
		expect(Simulation.create_world(42,invalid).is_empty(),"Invalid investment reached a playable world")
	var classic = Simulation.create_world(42,IslandOrigin.CLASSIC)
	expect(classic.regions[0].farm == 52 and classic.regions[1].power == 26 and classic.treasury == 250,"Classic baseline changed")
	var profiles = 0
	for fields in 5:
		for grid in 5:
			var points = [fields,grid,6-fields-grid]
			if not IslandOrigin.valid(points): continue
			profiles += 1
			var game = GameSession.new(42,points)
			expect(game.state.rng == classic.rng and game.state.regions[0].access == classic.regions[0].access,"Investing rerolled geography or the event stream")
			var expected = Simulation.starting_forecast(42,points)
			var next = Simulation.step(game.state,[],true).state
			expect(expected == {"harvest":next.regions[0].last_output.food,"power":next.report.produced.energy,"treasury":game.state.treasury},"Starting forecast diverged from the first turn")
			expect(game.state.history[0] == Simulation.metrics(game.state) and GameSession.valid_state(game.state),"Invalid turn-zero history")
			for turn in 10:
				if turn == 0: expect(game.queue_command(Catalog.market_road_order(true)).is_empty(),"First road unavailable")
				if turn == 1:
					expect(game.queue_command({"type":"project","region":1,"project":"power"}).is_empty(),"Town plant unavailable")
					expect(game.queue_command({"type":"security","action":"food_pact"}).is_empty(),"Peaceful food deal unavailable")
				if turn == 2:
					expect(game.queue_command({"type":"trade","value":"food"}).is_empty(),"Food imports unavailable")
					expect(game.queue_command({"type":"tax","value":30}).is_empty(),"Sustainable budget policy unavailable")
				if not game.state.event.is_empty(): game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
				expect(game.advance().is_empty(),"Campaign stalled")
				if turn == 5: expect(Simulation.island_results(game.state).size() == 3,"Opening goals unreachable")
			expect(game.state.has("prosperity_turn") and not game.state.security.war,"No peaceful fair on island 42 with " + str(points))
	expect(profiles == 19,"Incomplete profile coverage")

func check_legacy_save() -> void:
	var old = GameSession.new(77,IslandOrigin.CLASSIC)
	old.save_path = path
	old.state.erase("origin")
	old.queue_command({"type":"project","project":"power","region":1})
	for turn in 4:
		if not old.state.event.is_empty(): old.queue_command({"type":"event","id":old.state.event.id,"choice":"wait"})
		old.advance()
	var expected = old.state.duplicate(true)
	expect(old.save_game().is_empty() and old.load_game().is_empty() and old.state == expected,"0.27 save was regenerated")
	for region in old.state.regions: region.erase("built")
	expect(old.save_game().is_empty() and old.load_game().is_empty(),"Could not load older capacity-only save")
	expect(old.state.regions[1].built.power == 1,"Inferred a building from the new seed profile")

func check_menu() -> void:
	var game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = path
	root.add_child(game)
	game.title_screen.request_new()
	var setup = game.island_setup
	setup.edit_button.pressed.emit()
	var donor = setup.points.find(setup.points.max())
	var receiver = setup.points.find(setup.points.min())
	if receiver == donor: receiver = (donor+1)%3
	setup.minus[donor].pressed.emit()
	expect(setup.play_button.disabled,"An unspent point allowed an underfunded start")
	var draft = setup.points.duplicate()
	root.size = Vector2i(320,740)
	for i in 2: await process_frame
	root.size = Vector2i(740,360)
	for i in 2: await process_frame
	expect(game.island_setup == setup and setup.points == draft and setup.editing,"Resize discarded the draft")
	setup.plus[receiver].pressed.emit()
	var chosen = setup.points.duplicate()
	var first_turn = Simulation.starting_forecast(setup.world_seed,chosen)
	for i in setup.FORECAST_KEYS.size():
		var key = setup.FORECAST_KEYS[i]
		var change = first_turn[key] - setup.initial_forecast[key]
		var indicator = setup.change_labels[i]
		expect(indicator.visible == (change != 0),"Wrong visibility for starting forecast change")
		if change != 0:
			expect(indicator.text == ("+" if change > 0 else "−") + str(absi(change)),"Incorrect signed starting forecast change")
	setup.play_button.pressed.emit()
	expect(setup.confirm.visible,"Existing save replacement skipped confirmation")
	setup.confirm.get_ok_button().pressed.emit()
	expect(game.playing and game.session.state.origin.points == chosen,"Edited island did not start")
	var active = game.session
	active.queue_command(Catalog.market_road_order(false))
	var original_state = active.state.duplicate(true)
	var original_plan = active.queued.duplicate(true)
	var saved_bytes = FileAccess.get_file_as_bytes(path)
	game.open_utility("menu")
	game.seed_text = "72"
	game.new_world()
	expect(game.island_setup.world_seed == 72,"In-game new world ignored the requested code")
	game.island_setup.reroll()
	expect(game.island_setup.world_seed != 72 and game.island_setup.points == IslandOrigin.from_seed(game.island_setup.world_seed),"Reroll lost its world code")
	game.island_setup.request_start()
	game.island_setup.confirm.get_cancel_button().pressed.emit()
	expect(is_instance_valid(game.island_setup),"Cancelling overwrite discarded the editor")
	game.island_setup.dismissed.emit()
	expect(game.session == active and active.state == original_state and active.queued == original_plan,"Cancelling changed the active turn")
	expect(FileAccess.get_file_as_bytes(path) == saved_bytes,"Browsing drafts wrote to the save")
	game.new_world()
	game.island_setup.request_start()
	game.island_setup.confirm.get_ok_button().pressed.emit()
	expect(game.session.state.seed == 72 and game.session.queued.is_empty(),"In-game replacement leaked the old plan")
	var previous = GameSession.new()
	previous.save_path = path+".bak"
	expect(previous.load_game().is_empty() and previous.state == original_state and previous.queued == original_plan,"Replacement lost the last active campaign backup")
	var restored = GameSession.new()
	restored.save_path = path
	expect(restored.load_game().is_empty() and restored.state == game.session.state,"New origin lost on reload")
	game.free()
	# Starting a new island from the title must also keep the last readable old save.
	var damaged = FileAccess.open(path,FileAccess.WRITE)
	damaged.store_string("{")
	damaged.close()
	game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = path
	root.add_child(game)
	game.title_screen.request_new()
	game.island_setup.request_start()
	game.island_setup.confirm.get_ok_button().pressed.emit()
	expect(game.playing and previous.load_game().is_empty() and previous.state == original_state,"Replacing a damaged primary discarded the good backup")
	game.free()

func run() -> void:
	check_generation()
	check_legacy_save()
	await check_menu()
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(path+suffix)
	print("ISLAND_SETUP_TESTS: 19 profiles, 256 seeds, ",failures," failures")
	quit(1 if failures else 0)
