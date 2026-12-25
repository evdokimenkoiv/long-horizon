extends SceneTree

class MobileWindow extends "res://ui/main.gd":
	func mobile_display() -> bool: return true
	func mobile_density() -> float: return 1.0
	func safe_pixel_rect() -> Rect2i: return Rect2i(get_window().position,get_window().size)

const PROFILES = [Vector2i(320,568),Vector2i(374,873),Vector2i(740,824),Vector2i(896,414),Vector2i(768,1024),Vector2i(1280,800)]
var failures = 0
var clicks = 0
var context = ""
var game
var capture = "--chapter-captures" in OS.get_cmdline_user_args()

func _initialize(): call_deferred("run")

func expect(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		if failures <= 30: push_error(context+" "+message)
	return ok

func frames(n=4):
	for i in n: await process_frame

func snap(tag: String):
	if not capture: return
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v48-"+context+"-"+tag+".png")

func tap(name: String):
	var target = game.find_child(name,true,false)
	if not expect(is_instance_valid(target) and target.is_visible_in_tree(),"Missing "+name): return
	var ancestor = target.get_parent()
	while ancestor != game and ancestor != null:
		if ancestor is ScrollContainer: ancestor.ensure_control_visible(target)
		ancestor = ancestor.get_parent()
	await frames()
	var rect: Rect2 = target.get_global_rect()
	if not expect(game.get_global_rect().grow(1).encloses(rect),"Unreachable "+name+str(rect)): return
	expect(rect.size.y >= 44 and rect.size.x >= 44,"Small touch target "+name)
	for down in [true,false]:
		var input = InputEventMouseButton.new()
		input.position = rect.get_center(); input.global_position = input.position
		input.button_index = MOUSE_BUTTON_LEFT; input.pressed = down
		root.push_input(input,true)
		await process_frame
	clicks += 1
	await frames()

func scan(parent: Node):
	for n in parent.get_children():
		if n is Control and n.is_visible_in_tree():
			if n is Label and n.autowrap_mode != TextServer.AUTOWRAP_OFF:
				expect(n.get_global_rect().end.x <= game.get_global_rect().end.x+2,"Horizontal text overflow "+n.text)
			if n is Label or n is Button:
				expect(n.get_theme_font_size("font_size") >= 14,"Tiny text "+n.text)
				if TranslationServer.get_locale() == "en": expect(RegEx.create_from_string("[А-Яа-яЁё]").search(n.atr(n.text)) == null,"Untranslated "+n.text)
		scan(n)

func settle():
	if not game.session.state.event.is_empty(): game.session.queue_command({"type":"event","id":game.session.state.event.id,"choice":"wait"})
	var error = game.session.advance()
	expect(error.is_empty(),error)
	game.render()
	await frames()

func scenario_for_trade(pair):
	var copy = GameSession.from_transfer(pair.transfer_code())
	copy.state.security.erase("ties"); copy.state.security.relations = 44
	return copy

func flow(dim: Vector2i, language: String):
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	root.size = dim
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(MobileWindow)
	var path = "res://.local/chapter-ui-"+context+("-native" if capture else "")+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2); prefs.set_value("start","language",language)
	prefs.set_value("sound","music",0); prefs.set_value("sound","effects",0)
	prefs.save(GameText.settings_path(path))
	root.add_child(game)
	await frames()
	var sample = preload("res://tests/test_community.gd")
	for answer in [1,2]:
		var town = sample.opening(42)
		town.save_path = path
		town.state.stocks.food = 130
		sample.quiet(town)
		game.enter_game(town)
		await frames()
		await tap("Idea_food")
		scan(game.future_overlay)
		await snap("idea64")
		await tap("Option_"+str(answer))
		scan(game.future_overlay)
		await snap("preview64"+str(answer))
		await tap("IdeaConfirm")
		expect(not town.state.has("ideas"),"Decision applied early")
		await settle()
		await tap("Idea_food")
		scan(game.future_overlay)
		await snap("result64"+str(answer))
		expect(town.state.get("ideas",{}).get("food",{}).get("support")== (answer==1),"Wrong outcome")
		await tap("Option_"+str(3-answer))
		expect(not game.future_overlay.find_child("IdeaConfirm",true,false),"Rewrite past")
		game.close_future()
		for n in 3: await settle()
		await tap("Idea_food")
		expect(game.idea_page==3,"Missing follow-up")
		scan(game.future_overlay)
		await snap("later65"+str(answer))
		await tap("IdeaOrigin")
		expect(game.idea_page==answer,"Wrong cause")
		await snap("origin65"+str(answer))
		await tap("IdeaLater")
		expect(game.idea_page==3 and town.state.ideas.food.result==14,"Timeline changed")
		game.close_future()
		await frames()
		var changes = game.world_map.changes
		var pos = changes.items.find_custom(func(c):return c.id=="initiative_result:food")
		expect(pos>=0,"Timeline missing on map")
		if pos>=0:
			changes.next_item(pos-changes.index)
			game.open_utility("changes")
			await frames()
			await tap("MapIdeaOrigin")
			expect(game.overlay_kind=="initiative" and game.idea_page==3 and game.idea_key=="food","Wrong story from map")
			game.close_future()
		if answer==1:
			await tap("Idea_food")
			await tap("IdeaNext")
			expect(game.idea_key=="dryer" and game.idea_page==0,"Wrong sequel")
			scan(game.future_overlay)
			await snap("chain66")
			await tap("PreviewVenture")
			expect(not game.future_overlay.find_child("VentureConfirm",true,false),"Early venture")
			scan(game.future_overlay)
			await snap("preview67")
			await tap("Source_dryer")
			await tap("IdeaCause")
			expect(game.idea_key=="food" and game.idea_page==3,"Missing parent")
			await tap("IdeaNext")
			await tap("Option_1")
			await tap("IdeaConfirm")
			for n in 4: await settle()
			await tap("Idea_dryer")
			scan(game.future_overlay)
			await snap("winter66")
			await tap("IdeaStart")
			expect(game.idea_key=="food" and game.idea_page==3,"Missing first success")
			await tap("IdeaNext")
			await tap("IdeaOrigin")
			await tap("IdeaCause")
			await tap("IdeaNext")
			expect(game.idea_key=="dryer" and game.idea_page==3,"Broken timeline")
			game.close_future()
		else:
			await tap("Idea_food")
			expect(not game.future_overlay.find_child("IdeaNext",true,false),"Refusal unlocked sequel")
			game.close_future()
	for i in 3:
		var town = sample.prepare_business(i)
		town.save_path = path
		game.enter_game(town)
		await frames()
		var ventures = Simulation.Ideas.Ventures
		var key = ventures.IDS[i]
		var tile = "Venture_"+key
		await tap(tile)
		scan(game.future_overlay)
		await snap(key+"67")
		for cause in ventures.PAIRS[i]:
			await tap("Source_"+cause)
			expect(game.idea_key==cause and game.idea_page==3,"Missing source "+cause)
			await tap("Related_"+key)
		var marker = "Enterprise_"+key
		expect(not game.find_child(marker,true,false).visible,"Unbuilt venture visible")
		await tap("VentureConfirm")
		expect(not town.state.has("ventures"),"Premature start")
		await settle()
		await tap(marker)
		expect(game.overlay_kind=="initiative" and game.idea_key==key,"Wrong enterprise")
		scan(game.future_overlay)
		await snap(key+"67open")
		expect(not game.future_overlay.find_child("VentureConfirm",true,false),"Repeated launch")
		await tap("Boost_"+ventures.BOOST[i])
		expect(game.idea_key==ventures.BOOST[i] and game.idea_page==3,"Missing boost")
		game.close_future()
		await settle()
		await tap(tile)
		scan(game.future_overlay)
		await snap(key+"67final")
		var pin = game.find_child(marker,true,false)
		expect(pin.visible and pin.info.grown,"Missing expansion")
		game.close_future()
	var postwar = sample.prepare_business(0)
	postwar.save_path = path
	game.enter_game(postwar)
	await frames()
	postwar.queue_command({"type":"borrow","amount":230})
	postwar.queue_command({"type":"security","action":"recruit"})
	postwar.queue_command({"type":"initiative","key":"fruit_trade","support":true})
	await settle()
	postwar.queue_command({"type":"security","action":"recruit"})
	postwar.queue_command({"type":"island_goal","value":"trade"})
	await settle()
	for n in range(1,5):
		if IslandChapter.needs_choice(postwar.state): postwar.queue_command({"type":"chapter_choice","choice":"pass"})
		if n==1: expect(postwar.queue_command({"type":"security","action":"campaign","partner":"harbor"})=="","Campaign")
		await settle()
		game.food_scene.finish()
		await tap("RecoveryEntry")
		scan(game.future_overlay)
		await snap("war"+str(n))
		if n==2:
			await tap("OfferPeace")
			expect(game.diplomatic_action=="ceasefire","Wrong offer")
		game.close_future()
	for key in ["buyers","tools","workers"]:
		await tap("RecoveryEntry")
		await tap("Repair_"+key)
		expect(postwar.queued.any(func(c):return c.type=="rebuild" and c.key==key),"Plan "+key)
		await settle()
		game.food_scene.finish()
		await snap(key+"map")
		await tap("RecoveryEntry")
		scan(game.future_overlay)
		await snap(key)
		if key=="workers":
			await tap("RestoreTrust")
			expect(game.diplomatic_action=="talk","Wrong peace action")
		game.close_future()
	expect(not postwar.state.has("damage"),"Incomplete recovery")
	var build = sample.opening(42)
	build.save_path = path
	sample.quiet(build)
	game.enter_game(build)
	await frames()
	await tap("Archipelago")
	await tap("JointOpen")
	for key in ["grid","port","college","bridge"]:
		await tap("Build_"+key)
		scan(game.future_overlay)
	await snap("joint")
	await tap("JointConfirm")
	await settle()
	await tap("Archipelago")
	expect(game.find_child("Route_bridge",true,false).phase=="building","No bridge crane")
	await snap("crane62")
	await tap("Route_bridge")
	expect(game.overlay_kind=="joint" and game.joint_choice=="bridge","Wrong project")
	game.close_future()
	await settle()
	expect(build.state.get("joint",{}).get("bridge")==0,"Bridge not finished")
	preload("res://ui/diplomacy.gd").open(game,"campaign")
	await frames()
	scan(game.future_overlay)
	expect(game.future_overlay.find_child("JointRisk",true,false)!=null,"Missing shared losses")
	await snap("joint-risk")
	game.close_future()
	# Four active routes on the same island, then real combat and ceasefire orders.
	build.state.joint = {"bridge":0,"grid":0,"college":0,"port":0}
	build.state.treasury = 140
	build.state.security.army = 36
	game.map_motion = true
	for stage in ["live","war","peace","still"]:
		if stage=="war" or stage=="peace":
			var order = {"type":"security","action":"campaign","partner":"harbor"} if stage=="war" else {"type":"security","action":"ceasefire"}
			expect(build.queue_command(order)=="","Security order failed")
			await settle()
		if stage=="still": game.map_motion = false
		if stage in ["war","peace"]:
			expect(build.state.crossing.key=="port","Wrong story")
			await tap("CrossingEntry")
			expect(game.overlay_kind=="crossing","Story did not open")
			await frames()
			scan(game.future_overlay)
			await snap(stage+"63")
			if stage=="peace":
				await tap("Memory_1")
				expect(game.crossing_page==1,"War memory lost")
				await tap("Memory_3")
				expect(game.crossing_page==3,"Reunion lost")
			if stage=="war":
				await tap("CrossingHelp")
				expect(game.diplomatic_action=="ceasefire","Missing path to peace")
			game.close_future()
			await frames()
		await tap("Archipelago")
		scan(game.future_overlay)
		for id in build.state.joint:
			var route = game.find_child("Route_"+id,true,false)
			expect(route.phase==("paused" if stage=="war" else "open"),"Wrong phase "+id)
			expect(route.is_processing()==(stage in ["live","peace"]),"Motion "+stage)
			if stage=="peace": expect(route.just_resumed,"Missing welcome back")
			expect(route.size.x>=118,"Route too narrow "+str(route.size))
		if stage=="war": expect(not game.future_overlay.find_child("SeaPlan",true,false),"Trade offer during war")
		var truck = game.find_child("Route_bridge",true,false)
		var previous = truck.clock
		await frames()
		expect((truck.clock!=previous)==(stage in ["live","peace"]),"Wrong clock "+stage)
		await snap(stage+"62")
		if stage=="live":
			await tap("Route_port")
			expect(game.joint_choice=="port","Wrong port")
		game.close_future()
		await frames()
	game.map_motion = true
	var fruit = sample.opening(42)
	fruit.save_path = path
	fruit.state.treasury = 170
	fruit.state.security.army = 36
	fruit.state.stocks.food = 240
	game.enter_game(fruit)
	await frames()
	for order in [{"type":"contract","partner":"harbor","value":"food"},{"type":"security","action":"campaign","partner":"harbor"},{"type":"security","action":"ceasefire"}]:
		expect(fruit.queue_command(order)=="","Fruit campaign setup")
		await settle()
	await tap("CrossingEntry")
	await snap("fruit63")
	scan(game.future_overlay)
	await tap("CrossingHelp")
	expect(game.selected_partner=="harbor" and game.diplomatic_action=="talk","Wrong peace talks")
	await tap("DiplomacyConfirm")
	await settle()
	await tap("CrossingEntry")
	await tap("CrossingHelp")
	expect(game.overlay_kind=="deals","No route back to market")
	await tap("Contract_food")
	await tap("SignOffer")
	await settle()
	await tap("CrossingEntry")
	scan(game.future_overlay)
	await snap("fruitBack63")
	expect(fruit.state.crossing.back==15,"Wrong fruit delivery date")
	game.close_future()
	var council = sample.opening(42,11)
	council.save_path = path
	sample.quiet(council)
	game.enter_game(council)
	await frames()
	await tap("Archipelago")
	await snap("dispute"); scan(game.future_overlay)
	await tap("Leader_0")
	await snap("captain"); scan(game.future_overlay)
	await tap("Leader_1")
	await tap("Leader_2")
	await tap("SeaPlan")
	await snap("split"); scan(game.future_overlay)
	await tap("Deal_coast_first")
	await snap("priority"); scan(game.future_overlay)
	await tap("Deal_school_first")
	await tap("Deal_wait")
	await tap("Deal_mediate")
	await snap("charter"); scan(game.future_overlay)
	expect(council.preview().treasury==council.state.treasury,"Preview spent money")
	await tap("ConfirmDeal")
	expect(council.preview().treasury==council.state.treasury-10,"Mediation charged early or ignored")
	await settle()
	await tap("Archipelago")
	await snap("routes60"); scan(game.future_overlay)
	expect(council.state.sea.routes.size()==2,"Shared ship did not depart")
	await tap("Leader_0")
	await snap("barter"); scan(game.future_overlay)
	await tap("Leader_1")
	await snap("class60"); scan(game.future_overlay)
	await tap("SeaPlan")
	expect(council.preview().regions[1].education==council.state.regions[1].education+4,"No lesson")
	game.close_future()
	var negotiator = sample.opening(42,6)
	negotiator.save_path = path
	game.enter_game(negotiator)
	await frames()
	await tap("Visit_academy")
	await tap("Contract_equipment")
	await snap("offer"); scan(game.future_overlay)
	await tap("TrialOffer")
	await snap("trial"); scan(game.future_overlay)
	await tap("SignOffer")
	await settle()
	expect(not negotiator.state.academy.has("active"),"Trial repeated")
	negotiator.state.stocks.equipment = 0
	negotiator.state.stocks.materials = 0
	for r in negotiator.state.regions: r.industry = 0
	game.render()
	await frames()
	await tap("Visit_academy")
	await tap("Contract_equipment")
	await tap("TrialOffer")
	await snap("risk71"); scan(game.future_overlay)
	await tap("SignOffer")
	await settle()
	negotiator.state.stocks.equipment = 40
	game.render()
	await frames()
	await tap("Visit_academy")
	await snap("miss"); scan(game.future_overlay)
	await tap("Contract_equipment")
	await snap("retry"); scan(game.future_overlay)
	await tap("FullOffer")
	await tap("SignOffer")
	await settle()
	await settle()
	await tap("Visit_academy")
	await snap("bonus"); scan(game.future_overlay)
	await tap("Contract_equipment")
	await snap("earned"); scan(game.future_overlay)
	game.close_future()
	var coast = sample.opening(42,6)
	coast.save_path = path
	coast.state.stocks.food = 0
	coast.state.stocks.materials = 120
	for r in coast.state.regions: r.farm = 0
	game.enter_game(coast)
	await frames()
	await snap("map71")
	await tap("Visit_harbor")
	await tap("Contract_food")
	await snap("counter"); scan(game.future_overlay)
	await tap("CounterOffer")
	expect(game.offer_key=="materials" and game.offer_trial,"No alternative")
	await tap("SignOffer")
	await settle()
	expect(coast.state.partner.history.back().ok,"Broken alternative")
	var guilds = sample.opening(42,11)
	sample.quiet(guilds)
	guilds.queue_command({"type":"islands","choice":"split"})
	guilds.advance()
	guilds.save_path = path
	sample.quiet(guilds)
	game.enter_game(guilds)
	await frames()
	await tap("Archipelago")
	await tap("Leagues")
	await tap("League_1")
	await snap("denied"); scan(game.future_overlay)
	await tap("League_0")
	await snap("invite"); scan(game.future_overlay)
	await tap("JoinLeague")
	await settle()
	expect(guilds.state.report.get("league_cargo",{}).get("food")==3,"Missing league cargo")
	await tap("Archipelago")
	await tap("Leagues")
	await tap("League_0")
	await snap("joined"); scan(game.future_overlay)
	game.close_future()
	await settle()
	await tap("Archipelago")
	await snap("idea")
	await tap("Quay_0")
	await snap("offer"); scan(game.future_overlay)
	await tap("BuildLeague")
	await settle()
	await tap("Archipelago")
	await snap("built")
	game.close_future()
	await settle()
	expect(guilds.state.report.get("league_cargo",{}).get("food")==5,"No larger delivery")
	await tap("Archipelago")
	await snap("prosper"); scan(game.future_overlay)
	await tap("Quay_0")
	await snap("receipt"); scan(game.future_overlay)
	game.close_future()
	var festival = sample.festival_world()
	festival.save_path = path
	game.enter_game(festival)
	await frames()
	var untouched = festival.state.duplicate(true)
	await tap("Archipelago")
	await snap("map")
	await tap("NextGeneration")
	for child in 3:
		await tap("Child_"+str(child))
		await snap("future"+str(child)); scan(game.future_overlay)
	game.back_utility()
	await frames()
	expect(is_instance_valid(game.find_child("SeaChart",true,false)),"Lost archipelago")
	game.close_future()
	game.show_epilogue()
	await frames()
	await tap("NextGeneration")
	await tap("Child_1")
	game.close_future()
	expect(untouched==festival.state,"Story changed campaign")
	var parents = sample.opening(42,20)
	parents.save_path = path
	game.enter_game(parents)
	await frames()
	game.show_epilogue()
	await frames()
	var parents_snapshot = parents.serialized_game()
	await tap("Inheritance")
	await snap("compare"); scan(game.future_overlay)
	await tap("YearsBudget")
	await snap("budget"); scan(game.future_overlay)
	await tap("YearsBudget")
	await tap("Advisor_1")
	expect(parents.serialized_game()==parents_snapshot,"Preview changed parents")
	await tap("StartHeirs")
	await snap("heirs"); scan(game.future_overlay)
	expect(game.session.state.has("heirs"),"No handover")
	var archive = GameSession.from_transfer(game.session.parent_code())
	expect(archive!=null and archive.state==parents.state,"Parent save unavailable")
	await tap("StartFamily")
	await settle()
	await snap("map")
	await tap("Family_0")
	await snap("asya"); scan(game.future_overlay)
	await tap("StartFamily")
	await settle()
	await tap("OpenGoals")
	await tap("Advisor_2")
	await snap("yan"); scan(game.future_overlay)
	await tap("StartFamily")
	await settle()
	await tap("OpenGoals")
	await snap("after"); scan(game.future_overlay)
	game.close_future()
	var islands = sample.opening(42,11)
	islands.save_path = path
	sample.quiet(islands)
	game.enter_game(islands)
	await frames()
	await tap("Archipelago")
	await snap("pairs73-chart")
	await tap("PairStatus")
	await snap("pairs73-pairs"); scan(game.future_overlay)
	await tap("SeaPlan")
	await tap("PairForecast")
	await snap("pairs73-share"); scan(game.future_overlay)
	game.back_utility()
	await frames()
	await tap("Deal_school_first")
	await tap("PairForecast")
	await snap("pairs73-snub"); scan(game.future_overlay)
	game.back_utility()
	await frames()
	await tap("ConfirmDeal")
	await settle()
	await tap("Archipelago")
	await snap("pairs73-after")
	await tap("PairStatus")
	await snap("pairs73-afterpairs"); scan(game.future_overlay)
	await tap("Support_0")
	await snap("pairs73-fund"); scan(game.future_overlay)
	await tap("ConfirmSupport")
	await settle()
	expect(islands.state.sea.event=="fund_harbor","Missing mediation")
	game.close_future()
	var exchange = sample.opening(42,11)
	exchange.save_path = path
	sample.quiet(exchange)
	exchange.state.stocks.equipment = 40
	game.enter_game(exchange)
	await frames()
	await tap("Archipelago")
	await tap("VoicesResult")
	await snap("values"); scan(game.future_overlay)
	game.back_utility()
	await frames()
	await tap("SeaPlan")
	await tap("Deal_school_first")
	await snap("proposal"); scan(game.future_overlay)
	await tap("VoicesPreview")
	await snap("voices-priority"); scan(game.future_overlay)
	expect(game.voice_rows[0].key=="school_first","Wrong dispute")
	game.back_utility()
	await frames()
	await tap("ConfirmDeal")
	await tap("Visit_academy")
	await tap("Contract_equipment")
	await tap("VoicesPreview")
	await snap("teo"); scan(game.future_overlay)
	expect(game.voice_rows[0].key=="academy_ok","Wrong delivery")
	game.back_utility()
	await frames()
	await tap("SignOffer")
	await settle()
	await tap("Archipelago")
	await snap("voices-receipt"); scan(game.future_overlay)
	await tap("VoicesResult")
	await snap("first"); scan(game.future_overlay)
	await tap("NextVoice")
	await snap("second"); scan(game.future_overlay)
	expect(game.voice_rows[game.voice_index].key=="academy_ok","Missing second decision")
	game.close_future()
	var demo = sample.opening(42,6)
	sample.quiet(demo)
	demo.state.security.relations = 40
	demo.save_path = path
	game.enter_game(demo)
	await frames()
	await tap("Visit_harbor")
	await tap("Diplomacy")
	await snap("talk"); scan(game.future_overlay)
	await tap("Target_academy")
	await tap("Target_purchase")
	await snap("purchase"); scan(game.future_overlay)
	expect(game.find_child("DiplomacyConfirm",true,false).disabled,"Purchase without trust")
	await tap("Target_campaign")
	await snap("risk"); scan(game.future_overlay)
	await tap("Target_talk")
	expect(game.find_child("Reaction_academy",true,false).text=="40 → 55","Wrong negotiation target")
	expect(game.find_child("Reaction_harbor",true,false).text=="40 → 43","Observer prediction")
	await tap("DiplomacyConfirm")
	expect(demo.state.security.relations==40,"Talk spent before settlement")
	await settle()
	expect(demo.state.security.ties=={"academy":55,"harbor":43},"Diplomacy preview mismatch")
	await snap("reactions")
	var early = sample.opening(42,6)
	sample.quiet(early)
	early.save_path = path
	game.enter_game(early)
	await frames()
	await snap("warning")
	await tap("Visit_harbor")
	await tap("TradePage_1")
	await snap("forecast"); scan(game.future_overlay)
	game.close_future()
	await tap("AidRequest")
	await tap("Aid_gift")
	await snap("prevent"); scan(game.future_overlay)
	await tap("AidConfirm")
	await settle()
	expect(Simulation.Neighbours.outlook(early.state,"harbor").eta<0,"Gift did not prevent shortage")
	await tap("Visit_harbor")
	await tap("TradePage_1")
	await snap("rescued"); scan(game.future_overlay)
	game.close_future()
	var island = sample.opening(42,8)
	island.save_path = path
	game.enter_game(island)
	await frames()
	await tap("AidRequest")
	if not island.state.event.is_empty():
		await tap("AidAnswer")
		await tap("Answer_wait")
		await tap("AidRequest")
	await tap("Aid_gift")
	await snap("send"); scan(game.future_overlay)
	await tap("AidPurchase")
	await snap("safe"); scan(game.future_overlay)
	await tap("AidConfirm")
	expect(island.forecast().planned.report.food_sold==60 and island.state.treasury==67,"Purchase included or spent too early")
	await tap("AidRequest")
	await tap("AidPurchase")
	await tap("SheetClose")
	await tap("AidRequest")
	await tap("AidPurchase")
	expect(island.queued.any(func(c):return c.type=="market_order"),"Preview erased planned purchase")
	await tap("Aid_sell")
	await snap("sale"); scan(game.future_overlay)
	await tap("Aid_half")
	await tap("AidConfirm")
	await tap("AidRequest")
	await tap("Aid_gift")
	await tap("AidConfirm")
	await settle()
	await frames(56)
	await snap("sailing")
	await tap("AidReceipt")
	await snap("sent"); scan(game.future_overlay)
	game.close_future()
	sample.shortage(island)
	await settle()
	await tap("Relief_harbor")
	await snap("returned"); scan(game.future_overlay)
	game.close_future()
	var pair = preload("res://tests/test_community.gd").opening(42)
	pair.save_path = path
	game.enter_game(pair)
	await frames()
	await tap("DreamPair")
	await snap("pair"); scan(game.future_overlay)
	await tap("Fund_clinic")
	expect(pair.state.treasury==67 and pair.preview().treasury==22,"Clinic plan charged early")
	await tap("DreamPair")
	await tap("DreamDeals")
	await tap("Partner_harbor")
	await snap("pier0"); scan(game.future_overlay)
	await tap("Contract_materials")
	await tap("SignOffer")
	await settle()
	await tap("DreamPair")
	await snap("half"); scan(game.future_overlay)
	game.close_future()
	await tap("Visit_harbor")
	await tap("TradePage_2")
	await snap("pier1"); scan(game.future_overlay)
	game.close_future()
	await settle()
	await tap("Visit_harbor")
	await snap("fuel"); scan(game.future_overlay)
	await tap("TradePage_2")
	expect(game.selected_partner=="harbor" and game.find_child("NeighbourScene",true,false).loads==2,"Pier not completed")
	await snap("pier2"); scan(game.future_overlay)
	game.close_future()
	await tap("DreamPair")
	await snap("sponsor"); scan(game.future_overlay)
	await tap("Fund_classes")
	await settle()
	await tap("DreamPair")
	await snap("both"); scan(game.future_overlay)
	game.close_future()
	if capture:
		await frames(65)
		await snap("bothmap")
	expect(pair.state.treasury==7 and Simulation.Community.count_done(pair.state)==2,"Missing co-funded project")
	await tap("Visit_academy")
	expect(game.selected_partner=="academy","Wrong neighbour")
	await tap("Contract_equipment")
	await tap("SignOffer")
	await settle(); await settle()
	await tap("Visit_academy")
	await snap("factory"); scan(game.future_overlay)
	await tap("TradePage_2")
	expect(game.find_child("NeighbourScene",true,false).loads==2,"Missing workshop")
	await snap("workshop2"); scan(game.future_overlay)
	game.close_future()
	var falling = scenario_for_trade(pair)
	falling.save_path = path
	game.enter_game(falling)
	await frames()
	await tap("Visit_academy")
	await snap("lost"); scan(game.future_overlay)
	game.close_future()
	var scenario = preload("res://tests/test_community.gd")
	var crisis = scenario.friends(42)
	crisis.save_path = path
	game.enter_game(crisis)
	await frames()
	scenario.shortage(crisis)
	await settle()
	await snap("aid"); scan(game.world_map)
	for id in NeighbourDeals.PARTNERS:
		await tap("Relief_"+id)
		expect(game.selected_partner==id and game.find_child("ReliefThanks",true,false)!=null,"Missing explanation for "+id)
		await snap("aid-"+id)
		scan(game.future_overlay)
		game.close_future()
	if dim.x==374:
		for id in NeighbourDeals.PARTNERS:
			var real = scenario.friends(4 if id=="harbor" else 1)
			real.save_path = path
			game.enter_game(real)
			await frames()
			while real.state.turn < (15 if id=="harbor" else 17): await settle()
			await frames(108)
			await snap("real-"+id)
			await tap("Relief_"+id)
			await frames(100)
			await snap("thanks-"+id)
			scan(game.future_overlay)
			game.close_future()
	var fresh = GameSession.new(42)
	fresh.full_controls = true
	fresh.save_path = path
	game.enter_game(fresh)
	game.open_utility("people")
	await tap("Person_1")
	await snap("wish"); scan(game.future_overlay)
	await tap("DreamAction")
	expect(game.selected_project=="school" and game.selected_region==1 and fresh.queued.is_empty(),"College shortcut spent money or selected wrong district")
	game.open_utility("people")
	await tap("Person_0")
	await tap("DreamAction")
	expect(game.choosing_road and fresh.queued.is_empty(),"Road shortcut spent money or missed preview")
	var s = preload("res://tests/test_new_chapter.gd").developed()
	s.save_path = path
	game.enter_game(s)
	await frames()
	await snap("island")
	await tap("ChapterOpen")
	expect(game.overlay_kind == "chapter","Goal sheet did not open")
	await snap("goals"); scan(game.future_overlay)
	var goal = ["harvest","science","trade","craft"][PROFILES.find(dim)%4]
	await tap("Goal_"+goal)
	expect(game.session.preview().chapter.goal == goal and not game.session.state.has("chapter"),"Goal tap did not queue exactly a preview")
	await settle()
	await snap("outlook")
	await tap("ChapterOpen")
	await snap("festival"); scan(game.future_overlay)
	await tap("Chapter_large")
	expect(game.session.preview().chapter.choice == "large","Festival tap did not select the plan")
	await settle(); await settle()
	await tap("ChapterOpen")
	await snap("neighbour"); scan(game.future_overlay)
	await tap("Chapter_food")
	expect(game.session.preview().partner.active.id == "food","Contract tap did not queue real deliveries")
	await settle(); await settle()
	await tap("ChapterOpen")
	await snap("apprentice"); scan(game.future_overlay)
	await tap("Chapter_"+ChapterPanel.RECOMMENDED[goal])
	await settle(); await settle()
	var view = game.world_map
	expect(view.landmark == ChapterPanel.RECOMMENDED[goal],"Missing investment on map")
	expect(view.reaction.moment.get("kind") == view.landmark,"Wrong investment in reaction")
	expect(view.reaction.visible,"Reaction hidden on investment turn")
	var age = view.reaction.elapsed
	view.set_regions(game.session.state,1,[])
	expect(view.reaction.elapsed == age,"Selection restarted reaction")
	for pin in view.map_buttons+view.partner_pins+[view.market_button,view.ship_button,view.ferry_button,view.resident_button,view.sign_button]:
		if pin.visible: expect(not pin.get_rect().intersects(view.reaction.get_rect()),"Reaction over button")
	if capture:
		await frames(65)
		await snap("reaction")
	await tap("ChapterOpen")
	await snap("result"); scan(game.future_overlay)
	expect(game.session.state.chapter.stage == 3,"Chapter did not resolve")
	game.close_future()
	game.open_utility("people")
	await tap("Person_1")
	expect(game.selected_person == 1,"Resident portrait selected the wrong person")
	await snap("people"); scan(game.future_overlay)
	for person in [0,2]:
		await tap("Person_"+str(person))
		var stamp = IslandPeople.achieved(game.session.state,person)
		expect(stamp > 0,"No dream for a qualified resident")
		expect(game.find_child("DreamLine",true,false).text == GameText.message(IslandPeople.RESULT[person]),"Wrong dream")
		await snap("dream"+str(person)); scan(game.future_overlay)
	game.open_utility("deals")
	await snap("deals"); scan(game.future_overlay)
	game.close_future(); game.open_budget(1)
	await frames()
	await tap("TradeRule_fuel_reserve")
	expect(TradePolicy.mode(game.session.preview(),"fuel") == "reserve","Fuel stock rule not queued")
	await snap("trade"); scan(game.main_scroll)
	game.open_utility("sound")
	await snap("sound"); scan(game.future_overlay)
	await tap("Sound_effects_25")
	await tap("HapticsToggle")
	var audio = root.get_node("GameAudio")
	expect(audio.prefs.effects == 25 and audio.prefs.haptics,"Sound preferences did not persist")
	audio.configure(GameText.settings_path(path))
	expect(audio.prefs.effects == 25 and audio.prefs.haptics,"Sound settings lost on reload")
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var count = audio.cues_played
	audio.confirm()
	expect(audio.cues_played == count and audio.paused,"Background game still played a cue")
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	audio.set_preference("effects",0)
	audio.confirm()
	expect(audio.cues_played == count,"Muted effects still played")
	game.open_utility("chapter")
	var committed = game.session.state.duplicate(true)
	var plan = game.session.queued.duplicate(true)
	root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
	await frames(8)
	expect(game.overlay_kind == "chapter" and game.session.queued == plan and game.session.state == committed,"Fold resize lost a chapter or changed the plan")
	expect(audio.cues_played == count,"Folding replayed action sounds")
	await snap("fold"); scan(game.future_overlay)
	game.close_future()
	root.size = dim
	await frames(8)
	game.album_page = 1
	game.show_epilogue()
	await frames()
	await tap("WatchFilm")
	var film = game.find_child("IslandFilm",true,false)
	if expect(is_instance_valid(film),"Film did not open"):
		scan(game.future_overlay)
		expect(film.scenes[0].turn == game.session.journal.start.turn and film.scenes.back().turn == committed.turn,"Film changed timeline")
		await snap("opening")
		await tap("FilmNext")
		var scene_index = film.index
		root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
		await frames(8)
		expect(film.index == scene_index,"Resize restarted movie")
		root.size = dim
		await frames(8)
		if film.index < film.scenes.size()-1: await tap("FilmNext")
		if capture: await frames(115)
		await snap("ending"); scan(game.future_overlay)
		await tap("FilmAlbum")
		expect(game.overlay_kind == "future" and game.session.state == committed and game.session.queued == plan,"Film changed game")
	if dim.x == 374:
		game.close_future()
		game.session.queued.clear()
		game.current_tab = 0
		game.narrow_page = 0
		for t in range(game.session.state.turn,19): await settle()
		expect(game.world_map.reaction.is_visible_in_tree() and game.world_map.reaction.moment.get("kind") == "dream" and game.world_map.reaction.moment.who==1,"Tim has no map reveal")
		if capture: await frames(70)
		await snap("tim-map")
		game.selected_person = 1
		game.open_utility("people")
		await frames()
		await snap("tim"); scan(game.future_overlay)
		expect(game.find_child("DreamLine",true,false).text == GameText.message(IslandPeople.RESULT[1]),"Missing credit to player")
		game.close_future()
		var end_game = GameSession.new(42)
		end_game.save_path = path
		for i in Catalog.MAX_TURNS-1:
			if not end_game.state.event.is_empty():
				end_game.queue_command({"type":"event","id":end_game.state.event.id,"choice":"wait"})
			if not expect(end_game.advance().is_empty(),"Cannot reach final turn"): break
		game.enter_game(end_game)
		game.map_motion = language != "en"
		if not end_game.state.event.is_empty():
			end_game.queue_command({"type":"event","id":end_game.state.event.id,"choice":"wait"})
		game.next_turn()
		await frames()
		var ending = game.find_child("IslandFilm",true,false)
		if expect(is_instance_valid(ending),"Missing automatic finale"):
			expect(ending.is_processing() == game.map_motion,"Reduced motion ignored")
			var timeline = ending.scenes.duplicate(true)
			if game.map_motion:
				for i in timeline.size(): ending._process(3.0)
				expect(ending.index == timeline.size()-1 and not ending.is_processing(),"Film failed to finish")
			else:
				await frames()
				expect(ending.index == 0,"Reduced motion changed scene")
			await snap("final"); scan(game.future_overlay)
			var loaded = GameSession.new()
			loaded.save_path = path
			expect(loaded.load_game().is_empty() and preload("res://ui/island_finale.gd").storyboard(loaded) == timeline,"Film changed after loading")
	game.free(); await frames()
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(path+suffix)

func check_dreams():
	var source = GameSession.new(42)
	source.state.households = 1500
	source.state.stocks.food = 180
	source.state.regions[0].farm = 100
	var original = source.state.duplicate(true)
	expect(source.queue_command({"type":"project","region":0,"project":"roads"}).is_empty(),"Road rejected")
	expect(source.forecast().ok and source.state == original and not source.preview().has("dreams"),"A plan earned a gift")
	expect(source.advance().is_empty() and not source.state.has("dreams"),"Construction earned a gift before opening")
	var before = source.state.duplicate(true)
	var delay = Simulation.step(before,[],false,true)
	expect(delay.ok and not delay.state.has("dreams"),"Without a road the gift should wait")
	expect(source.advance().is_empty() and IslandPeople.achieved(source.state,0)==2,"Harvest missed opening turn")
	expect(GameSession.valid_state(source.state),"Stamp invalidated save")
	var fake = source.state.duplicate(true)
	fake.dreams.pie = 1
	expect(not GameSession.valid_state(fake),"Stamp before road")
	fake.dreams = {"model":2}
	expect(not GameSession.valid_state(fake),"No graduates")
	fake.dreams = {"flags":2}
	expect(not GameSession.valid_state(fake),"No fair")
	var r = source.state.duplicate(true)
	r.dreams = {}
	r.report.food_sold = r.report.food_need-1
	IslandPeople.record_dreams(r)
	expect(r.dreams.is_empty(),"Food not bought")
	r.report.food_sold += 1
	r.report.peaceful_quarter = false
	IslandPeople.record_dreams(r)
	expect(r.dreams.is_empty(),"Party during war")
	r.report.peaceful_quarter = true
	r.regions[0].last_output.food = 0
	IslandPeople.record_dreams(r)
	expect(r.dreams.is_empty(),"Imported food without a harvest")
	var grown = preload("res://tests/test_new_chapter.gd").developed()
	for i in 3:
		if not grown.state.event.is_empty(): grown.queue_command({"type":"event","id":grown.state.event.id,"choice":"wait"})
		expect(grown.advance().is_empty(),"Dream turn failed")
		expect(IslandPeople.achieved(grown.state,1)==(11 if i==2 else -1),"Club opened before graduates")
		expect(IslandPeople.achieved(grown.state,2)==9,"Ferry date changed")
	var loaded = GameSession.from_transfer(grown.transfer_code())
	expect(loaded != null and loaded.state.dreams == grown.state.dreams,"Lost dreams on transfer")
	var s = grown.state.duplicate(true)
	s.dreams.erase("flags")
	s.report.exports.services = 0
	IslandPeople.record_dreams(s)
	expect(IslandPeople.achieved(s,2)<0,"Decorated empty ferry")
	s.report.exports.services = 2
	s.report.services_sold = s.report.service_need-1
	IslandPeople.record_dreams(s)
	expect(IslandPeople.achieved(s,2)<0,"No room for locals")
	s.report.services_sold += 1
	IslandPeople.record_dreams(s)
	expect(IslandPeople.achieved(s,2)==s.turn,"Missed recovery")
	s.turn = 19
	expect(IslandPeople.dream_line(s,1)==IslandPeople.LATER[1],"Tim missed his model")
	s.dreams.erase("model")
	expect(IslandPeople.dream_line(s,1)==IslandPeople.WISH[1],"Time alone created a model")

func check_results():
	check_dreams()
	var state_test = GameSession.new().state
	var Street = preload("res://ui/island_street.gd")
	state_test.report = {"energy_ratio":100,"food_sold":60,"food_need":60,"services_sold":30,"service_need":30}
	state_test.wellbeing = 90
	state_test.regions[0].built.roads = 1
	var before = Street.view(state_test)
	expect(before.lively and before.music and not before.sailing,"Wrong street activity before fair")
	state_test.prosperity_turn = 8
	expect(Street.view(state_test).sailing,"Missing boat")
	state_test.security.war = true
	var war = Street.view(state_test)
	expect(war.quiet and not war.sailing and not war.music,"Festivities during war")
	state_test.security.war = false
	state_test.report.energy_ratio = 30
	expect(Street.view(state_test).quiet,"Outage ignored")
	state_test.report.energy_ratio = 100
	state_test.report.food_sold = 20
	expect(Street.view(state_test).quiet,"Shortage ignored")
	state_test.report.food_sold = 60
	expect(Street.view(state_test).lively and Street.view(state_test).level == war.level,"Recovery lost buildings")
	for person in 3:
		state_test.turn = 0
		expect(IslandPeople.family(state_test,person) == -1,"Family prematurely introduced")
		state_test.turn = IslandPeople.FAMILY_START[person]+3
		expect(IslandPeople.family_news(state_test)==person,"Wrong family news")
		state_test.turn = 20
		expect(IslandPeople.family(state_test,person) == 2,"Missing family chapter")
	var scene = preload("res://ui/island_reaction.gd")
	var report = {"market_effect":{"difference":0},"food_need":60,"food_sold":35,"food_available":70,"food_affordable":35}
	var state = {"report":report}
	expect(scene.choose(state,0,0) == scene.beat(0,"money",false),"Unsold food mistaken for shortage")
	report.food_available = 35
	report.food_affordable = 70
	expect(scene.choose(state,0,0) == scene.beat(0,"food",false),"Shortage mistaken for lack of money")
	report.market_effect.difference = 5
	expect(scene.choose(state,0,0) == scene.beat(0,"food"),"More purchases ignored")
	report.map_changes = [MapChanges.cue("request:port",2,"family","port","","",1)]
	expect(scene.choose(state,0,0) == scene.beat(2,"port"),"Wrong neighbour thanked player")
	state.report = {"ferry_open":true,"exports":{"services":0}}
	expect(scene.choose(state,0,0).is_empty(),"Celebrated an empty ferry")
	state.report.exports.services = 4
	expect(scene.choose(state,0,0) == scene.beat(2,"family") and scene.choose(state,0,4).is_empty(),"Repeated first arrival")
	state.report = {"peaceful_quarter":false}
	expect(scene.choose(state,2,0) == scene.beat(2,"shield",false),"Conflict mistaken for a food shortage")

func run():
	check_results()
	for language in ["ru","en"]:
		for dim in PROFILES: await flow(dim,language)
	# Let the native mixer release looping playback before terminating the tree.
	var audio = root.get_node("GameAudio")
	if DisplayServer.get_name() != "headless":
		for player in audio.layers + [audio.effects]:
			player.stream_paused = false
			player.stop()
		await frames()
		var until = Time.get_ticks_msec()+300
		while Time.get_ticks_msec()<until: await process_frame
	audio.queue_free()

	await frames(8)
	print("CHAPTER_UI_TESTS: ",PROFILES.size()*2," profiles, ",clicks," clicks, ",failures," failures")
	quit(1 if failures else 0)
