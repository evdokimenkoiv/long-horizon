extends "res://tests/test_chapter_ui.gd"

func scan(parent: Node):
	if parent is Label and parent.is_visible_in_tree() and parent.text.length() > 8:
		expect(parent.size.x >= parent.get_theme_font_size("font_size")*3,"Text collapsed to a column of letters: "+parent.text)
	super.scan(parent)

func settle():
	var turn: int = game.session.state.turn
	if not game.session.state.event.is_empty(): game.session.queue_command({"type":"event","id":game.session.state.event.id,"choice":"wait"})
	game.render()
	await frames()
	await tap("NextTurn")
	expect(game.session.state.turn == turn+1,"Real turn button did not execute exactly once")

func snap(tag: String):
	if not capture: return
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v48life-"+context+"-"+tag+".png")

func life_flow(dim: Vector2i, language: String):
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	root.size = dim
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(MobileWindow)
	var path = "res://.local/life-ui-"+context+("-native" if capture else "")+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2); prefs.set_value("start","language",language)
	prefs.set_value("sound","music",0); prefs.set_value("sound","effects",0)
	prefs.save(GameText.settings_path(path))
	root.add_child(game)
	await frames()
	var s = preload("res://tests/test_new_chapter.gd").developed()
	s.state.requests = {"next":1,"done":[],"skipped":[],"last_turn":-10,"active":{"id":"market","offered":8,"accepted":false,"education":60,"progress":0}}
	s.save_path = path
	game.enter_game(s)
	await frames(8)
	for i in 1000:
		if not game.world_map.story_busy: break
		await process_frame
	await tap("ResidentPortrait")
	expect(game.overlay_kind == "request","Portrait did not open resident request")
	await snap("request"); scan(game.future_overlay)
	var real_forecast = game.forecast_result
	for lacks_money in [true,false]:
		game.forecast_result = real_forecast.duplicate(true)
		var report = game.forecast_result.planned.report
		report.food_affordable = 0 if lacks_money else report.food_need
		report.food_available = report.food_need if lacks_money else 0
		game.forecast_result.planned.requests = {"done":[]}
		game.session.queue_command({"type":"resident_request","choice":"accept"})
		game.open_utility("request")
		await frames()
		expect((game.find_child("RequestCash",true,false)!=null)==lacks_money,"Cash suggested for an empty stall")
		var delivery = game.find_child("RequestFood",true,false)!=null or game.find_child("RequestOrder",true,false)!=null
		expect(delivery!=lacks_money,"More food suggested for an empty wallet")
		scan(game.future_overlay)
		game.close_future()
		game.session.queued.clear()
	game.forecast_result = real_forecast
	game.open_utility("request")
	await frames()
	await tap("RequestSkip")
	await tap("ResidentPortrait")
	await tap("RequestAccept")
	expect(game.session.queued.filter(func(c): return c.type=="resident_request").size()==1,"Reconsidering duplicated response")
	expect(game.session.preview().requests.active.accepted and not game.session.state.requests.active.accepted,"Request acceptance not queued")
	await snap("measures"); scan(game.future_overlay)
	await tap("RequestWait")
	expect(game.session.state.requests.active.progress == 1,"Sufficient food still demanded unnecessary spending")
	game.open_utility("request")
	await frames()
	expect(game.find_child("ResidentReply",true,false).text == GameText.message(ResidentRequests.reply(game.session.state,game.session.state.requests.active)),"Resident missed first basket")
	await snap("halfway")
	await tap("RequestWait")
	expect(game.session.state.requests.done.size() == 1,"Request did not resolve through purchases")
	await snap("result")
	for i in 1000:
		if not game.world_map.story_busy: break
		await process_frame
	expect(game.world_map.request_mark.text == "✓" and game.world_map.portrait_owner()==0,"No thanks on map")
	await tap("ResidentPortrait")
	expect(game.overlay_kind=="people" and game.selected_person==0,"Wrong resident thanked player")
	expect(game.find_child("ResidentThanks",true,false).text == GameText.message(ResidentRequests.THANKS[0]),"Missing thanks")
	await snap("thanks"); scan(game.future_overlay)
	await tap("Person_1")
	expect(game.find_child("ResidentThanks",true,false)==null,"Another resident claimed the memory")
	game.close_future()
	game.open_utility("deals")
	await tap("Partner_academy")
	await snap("academy"); scan(game.future_overlay)
	await tap("Contract_equipment")
	await tap("SignOffer")
	game.open_utility("deals")
	await tap("Partner_harbor")
	await tap("Contract_food")
	await tap("SignOffer")
	expect(game.session.queued.count({}) == 0 and game.session.queued.filter(func(c): return c.type == "contract").size() == 2,"Neighbour selection overwrote a contract")
	await settle(); await settle()
	await snap("routes")
	game.open_utility("deals"); await frames(); scan(game.future_overlay)
	game.close_future()
	game.show_epilogue()
	await frames()
	expect(game.find_child("AlbumTurn",true,false).text == GameText.format("Ход %d из %d",[game.session.state.turn,Simulation.turn_limit(game.session.state)]),"Ending hardcoded campaign duration")
	await snap("album"); scan(game.future_overlay)
	await tap("Album_0")
	await snap("before"); scan(game.future_overlay)
	await tap("Album_2")
	expect(game.find_child("LegacyYear",true,false)!=null,"Legacy not visible")
	await snap("future"); scan(game.future_overlay)
	var future_copy = game.session.serialized_game()
	for detail in ["FutureRules","FutureWhy"]:
		await tap(detail)
		await snap(detail); scan(game.future_overlay)
		var opened = game.future_overlay
		root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
		await frames(8)
		expect(game.future_overlay == opened,"Fold closed the future explanation")
		scan(game.future_overlay)
		await tap("FutureBack")
		expect(game.overlay_kind == "future" and game.album_page == 2,"Explanation did not return to selected future")
		expect(game.session.serialized_game() == future_copy,"Future explanation changed the game or plan")
		root.size = dim; await frames(8)
	await tap("AlbumMaintain_0")
	await tap("AlbumYear_1")
	var before = game.session.serialized_game()
	var sheet = game.future_overlay
	root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
	await frames(8)
	expect(game.future_overlay == sheet and game.album_page == 2 and not game.album_maintain and game.album_year == 1,"Fold reset future selection")
	expect(game.session.serialized_game() == before,"Viewing future changed main campaign")
	scan(game.future_overlay)
	await snap("fold-future")
	root.size = dim
	await frames(8)
	await tap("Album_1")
	var checkpoint: int = game.session.journal.moments.size()-1
	await tap("TryMoment_"+str(checkpoint))
	expect(game.main_campaign != null and not game.session.alternative.is_empty(),"Trial did not start")
	var main_copy = game.main_campaign.serialized_game()
	var main_bytes = FileAccess.get_file_as_bytes(path)
	await snap("trial")
	await tap("TrialCompare")
	scan(game.future_overlay)
	await tap("Compare_0")
	await tap("Compare_1")
	game.close_future()
	game.queue({"type":"tax","value":10})
	for i in game.session.alternative.horizon: await settle()
	game.open_utility("compare")
	await frames()
	await snap("comparison"); scan(game.future_overlay)
	root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
	await frames(8)
	expect(game.session.alternative.steps == game.session.alternative.horizon,"Fold advanced or reset trial")
	await tap("ReturnMain")
	expect(game.main_campaign == null and game.session.serialized_game() == main_copy,"Return lost original decisions")
	expect(FileAccess.get_file_as_bytes(path) == main_bytes,"Trial overwrote main save")
	game.free(); await frames()
	for suffix in ["",".bak",".settings.cfg",".experiment",".experiment.bak"]: DirAccess.remove_absolute(path+suffix)

func run():
	capture = "--life-captures" in OS.get_cmdline_user_args()
	var profiles = [Vector2i(896,414),Vector2i(1280,800)] if "--life-landscape" in OS.get_cmdline_user_args() else PROFILES
	for language in ["ru","en"]:
		for dim in profiles: await life_flow(dim,language)
	var audio = root.get_node("GameAudio")
	if DisplayServer.get_name() != "headless":
		# Allow the audio mixer to release looped streams even with accelerated frames.
		for player in audio.layers:
			player.stream_paused = false
			player.stop()
		await frames()
		var until = Time.get_ticks_msec()+300
		while Time.get_ticks_msec()<until: await process_frame
	audio.queue_free()
	await frames(8)
	print("ISLAND_LIFE_UI_TESTS: ",profiles.size()*2," profiles, ",clicks," clicks, ",failures," failures")
	quit(1 if failures else 0)
