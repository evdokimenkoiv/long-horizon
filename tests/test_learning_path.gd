extends SceneTree

var checks = 0
var failures = 0
func expect(ok: bool, why: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(why)
func _initialize(): call_deferred("run")

func run():
	for seed_value in 64:
		var game = GameSession.new(seed_value,null,true)
		for turn in 12:
			var before = game.state.duplicate(true)
			var level = LearningPath.level(before)
			if turn == 0: game.queue_command(Catalog.market_road_order(true))
			if turn == 1: game.queue_command({"type":"project","project":"power","region":1})
			if turn == 2: game.queue_command({"type":"security","action":"food_pact"})
			if turn == 3:
				game.queue_command({"type":"tax","value":30})
				game.queue_command({"type":"trade","value":"food"})
			if not game.state.event.is_empty(): game.queue_command({"type":"event","id":game.state.event.id,"choice":"wait"})
			var forecast = game.forecast()
			expect(forecast.ok and game.state == before,"Forecast mutated learning world")
			expect(game.advance().is_empty(),"Learning turn failed")
			expect(game.state.report == forecast.planned.report,"Learning forecast invented a result")
			expect(LearningPath.level(game.state) >= level and LearningPath.level(game.state) <= level+1,"Chapters skipped or relocked")
			if game.state.turn < 4: expect(game.state.event.is_empty() and not game.state.has("sign"),"Crisis interrupted first delivery")
			expect(GameSession.valid_state(game.state),"Progression broke the save")
			var loaded = GameSession.from_transfer(game.transfer_code())
			expect(loaded != null and loaded.state == game.state,"Transfer lost progression")
			expect(LearningPath.available(game.state,"market_order"),"Food rescue was locked")
		expect(LearningPath.level(game.state) == 3,"Full strategy never opened")
	var beginner = GameSession.new(42,null,true)
	expect(not LearningPath.available(beginner.state,"school") and not LearningPath.available(beginner.state,"security"),"Complex choices flooded first turn")
	beginner.state.treasury = 20
	expect(LearningPath.available(beginner.state,"budget"),"Money tools locked during shortage")
	beginner.state.security.war = true
	expect(LearningPath.available(beginner.state,"security"),"Peace tools locked during war")
	beginner.state.security.war = false
	beginner.full_controls = true
	var resumed = GameSession.from_transfer(beginner.transfer_code())
	expect(resumed != null and resumed.full_controls,"Expanded controls lost on transfer")
	var old = JSON.parse_string(GameSession.new(42).serialized_game())
	old.state.version = 4
	var migrated = GameSession.decode_save(JSON.stringify(old))
	expect(not migrated.is_empty() and not migrated.state.has("learning_stage") and LearningPath.available(migrated.state,"security"),"Existing campaign was relocked")
	old.state.learning_stage = -1
	expect(GameSession.decode_save(JSON.stringify(old)).is_empty(),"Invalid stage accepted")
	await check_controls()
	print("LEARNING_PATH_TESTS: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func check_controls():
	for language in ["ru","en"]:
		GameText.set_language(language)
		for dim in [Vector2i(320,568),Vector2i(374,873),Vector2i(740,824),Vector2i(896,414),Vector2i(1280,800)]:
			root.size = dim
			var ui = preload("res://ui/main.tscn").instantiate()
			ui.set_script(preload("res://tests/test_mobile_layout.gd").MobileWindow)
			ui.session.save_path = "res://.local/learning-ui.json"
			root.add_child(ui)
			var game = GameSession.new(42,null,true)
			game.save_path = ui.session.save_path
			ui.enter_game(game)
			GameText.set_language(language)
			ui.render()
			expect(not is_instance_valid(ui.find_child("Goal_power",true,false)),"Power shown beside the first harvest")
			for phase in 4:
				game.state.learning_stage = phase
				ui.render()
				ui.open_utility("journey")
				for i in 5: await process_frame
				var card = ui.future_overlay.get_meta("utility_card")
				expect(ui.get_global_rect().grow(1).encloses(card.get_global_rect()),"Journey card overflows screen")
				ui.close_future()
				ui.selected_region = 1
				ui.narrow_page = 1
				ui.project_list = true
				ui.render()
				for i in 4: await process_frame
				for b in ui.main_scroll.find_children("*","Button",true,false):
					if b.icon:
						expect(b.get_minimum_size().x < dim.x-24,"Project art expanded a card beyond the viewport")
			ui.free()
