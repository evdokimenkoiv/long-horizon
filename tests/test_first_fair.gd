extends "res://tests/test_navigation_edges.gd"

func snap(tag: String):
	await frames(9)
	if is_instance_valid(game.future_overlay): scan(game.future_overlay)
	if not captures: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/fair47-"+context+"-"+tag+".png")

func flow(dim: Vector2i, language: String):
	root.size = dim
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(AuditWindow)
	var path = "res://.local/fair47-"+context+str(Time.get_ticks_usec())+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2)
	prefs.set_value("start","language",language)
	prefs.save(GameText.settings_path(path))
	root.add_child(game)
	await frames()
	for world in [2,42]:
		var fresh = GameSession.new(world,null,true)
		fresh.save_path = path
		game.enter_game(fresh)
		prefs.set_value("course","offered",true)
		prefs.save(GameText.settings_path(path))
		game.offer_course()
		expect(not game.first_coach,"Forced new lesson on old save")
		game.offer_course(true)
		await snap("start"+str(world))
		expect(game.first_coach and not is_instance_valid(game.play_course),"First choice hidden by slides")
		await tap("FirstAction")
		if world == 2:
			expect(fresh.queued.size()==1 and fresh.queued[0].get("action")=="food_pact","No port order")
			await tap("CoachSkip")
			game.offer_course(true)
			expect(not game.first_coach and fresh.queued.size()==1,"Skipping changed plan")
			await tap("NextTurn")
			expect(fresh.state.report.get("pact_food",0)>0,"No first shipment")
			continue
		expect(game.choosing_road and fresh.queued.is_empty(),"Road selection executed early")
		await tap("TwoCrews")
		await snap("road")
		await tap("NextTurn")
		await snap("plan")
		expect(fresh.queued.size()==1 and fresh.state.turn==0,"Order not planned")
		await tap("NextTurn")
		await snap("delivery")
	var g = game.session
	g.queue_command({"type":"project","region":1,"project":"power"})
	g.queue_command({"type":"security","action":"food_pact"})
	await settle()
	game.current_tab = 1
	game.narrow_page = 2
	game.render()
	await frames()
	for amount in [0,15,35]:
		var btn = game.find_child("support_"+str(amount),true,false)
		expect(btn.size.x>=44 and btn.size.y>=44,"Tiny support control")
	game.narrow_page = 0
	g.queue_command({"type":"trade","channel":"food","enabled":true})
	g.queue_command({"type":"tax","value":30})
	game.render()
	await frames()
	for i in 6:
		if not g.state.event.is_empty():
			var previous = g.state.turn
			await tap("NextTurn")
			await snap("event")
			expect(game.overlay_kind=="answer","Event did not open")
			await tap("Answer_wait")
			expect(g.state.turn==previous and not is_instance_valid(game.future_overlay),"Event spent a turn")
		if g.state.turn == 5:
			var before = g.serialized_game()
			await tap("CompareRoutes")
			await snap("routes")
			await tap("Route_trade")
			await android_back()
			expect(g.serialized_game() == before and game.overlay_kind == "routes","Preview changed the island")
			await tap("Route_families")
			await snap("aid")
			await tap("RouteConfirm")
			expect(g.state.turn==5 and g.preview().get("flexible_support",false),"Route not queued")
			expect(g.forecast().ok,"Route dropped the event response")
		await tap("NextTurn")
		if g.state.turn in [5,6,7]:
			expect(game.world_map.fair_lamps == g.state.turn-5,"Wrong lamp count")
			await snap("lights"+str(g.state.turn))
	await snap("win")
	expect(g.state.has("prosperity_turn") and game.overlay_kind=="celebration","No fair celebration")
	await tap("FairResults")
	await android_back()
	expect(game.overlay_kind=="celebration","Lost celebration")
	await tap("FairChapter")
	expect(game.overlay_kind=="chapter" and g.queued.is_empty(),"Chapter selected automatically")
	game.close_future()
	var reset = g.state.duplicate(true)
	reset.erase("prosperity_turn")
	reset.stable_quarters = 0
	reset.fair_stage = 2
	game.world_map.set_regions(reset,0,[])
	expect(game.world_map.fair_lamps==0 and game.world_map.fair_ready,"Reset left stale lights")
	game.free()
	await frames()
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(path+suffix)

func run():
	for lang in ["ru","en"]:
		for dim in [Vector2i(374,873),Vector2i(320,568),Vector2i(740,824),Vector2i(568,320)]:
			await flow(dim,lang)
	var audio = root.get_node("GameAudio")
	if DisplayServer.get_name() != "headless":
		for player in audio.layers + [audio.effects]:
			player.stream_paused = false
			player.stop()
		await frames()
		var until = Time.get_ticks_msec()+300
		while Time.get_ticks_msec()<until: await process_frame
	audio.queue_free()
	await frames()
	print("FIRST_FAIR: ",clicks," taps, ",swipes," swipes, ",failures," failures")
	quit(1 if failures else 0)
