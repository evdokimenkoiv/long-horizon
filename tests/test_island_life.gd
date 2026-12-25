extends SceneTree

var checks = 0
var failures = 0

func _initialize(): call_deferred("run")

func expect(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		if failures <= 35: push_error(message)

func developed(seed_value: int = 42) -> GameSession:
	return preload("res://tests/test_new_chapter.gd").developed(seed_value)

func advance(g: GameSession):
	if not g.state.event.is_empty() and not g.queued.any(func(c): return c.type == "event"):
		expect(g.queue_command({"type":"event","id":g.state.event.id,"choice":"wait"}).is_empty(),"Cannot answer event")
	var before = g.state.duplicate(true)
	var e = g.advance()
	expect(e.is_empty(),"Advance: "+e)
	if e: return
	expect(GameSession.valid_state(g.state),"Invalid live state at "+str(g.state.turn))
	var money = 0
	for k in ["treasury","firms","households","external"]: money += g.state[k]-before[k]
	expect(money == 0,"Money created or lost")
	for k in ["food","fuel","materials","equipment"]:
		var r = g.state.report
		expect(r.opening[k]+r.command_stock_delta[k]+r.imports[k]+r.produced[k]-r.used[k]-r.exports[k] == r.closing[k],"Goods do not reconcile: "+k)
	for cue in g.state.report.map_changes: expect(MapChanges.valid(cue),"Invalid map cue")

func request(g: GameSession, id: String, accepted = false, progress = 0):
	var index = ResidentRequests.IDS.find(id)
	g.state.requests = {"next":index+1,"done":[],"skipped":ResidentRequests.IDS.slice(0,index),"last_turn":-10,"active":{"id":id,"offered":g.state.turn,"accepted":accepted,"education":g.state.regions[1].education,"progress":progress}}

func negotiations():
	for id in NeighbourDeals.PARTNERS:
		var g = developed()
		var goods = NeighbourDeals.CARGO[id]
		var normal = NeighbourDeals.OFFERS[goods].price
		var other = "academy" if id=="harbor" else "harbor"
		var order = {"type":"contract","partner":id,"value":goods}
		g.state.stocks.equipment = 60
		g.state.stocks.materials = 300
		expect(g.queue_command(order).is_empty(),"Sign full offer")
		advance(g)
		expect(NeighbourDeals.view(g.state,id).active.price==normal,"Price moved mid-contract")
		advance(g)
		expect(NeighbourDeals.terms(g.state,goods,id).price==normal+1,"No premium after two trips")
		expect(NeighbourDeals.premium(NeighbourDeals.view(g.state,other))==0,"Premium crossed islands")
		order.trial = true
		expect(g.queue_command(order).is_empty(),"No single shipment")
		var saved = GameSession.from_transfer(g.transfer_code())
		expect(saved!=null and saved.queued==g.queued,"Lost compromise on transfer")
		advance(saved)
		var p = NeighbourDeals.view(saved.state,id)
		expect(not p.has("active") and p.history.back().price==normal and p.history.back().trial,"Trial repeated or price wrong")
		expect(GameSession.from_transfer(saved.transfer_code())!=null,"Invalid single receipt")
		var bad = order.duplicate()
		bad.trial = 1
		expect(not saved.queue_command(bad).is_empty(),"Non-bool trial accepted")
	var poor = developed()
	var trial = {"type":"contract","value":"equipment","partner":"academy","trial":true}
	poor.state.stocks.equipment = 0
	poor.state.stocks.materials = 0
	for r in poor.state.regions: r.industry = 0
	expect(poor.queue_command(trial).is_empty(),"Cannot try risky deal")
	advance(poor)
	expect(NeighbourDeals.terms(poor.state,"equipment","academy").price==8,"Short load did not lower price")
	expect(NeighbourDeals.premium(NeighbourDeals.view(poor.state))==0,"Miss crossed islands")
	poor.state.stocks.equipment = 30
	expect(poor.queue_command(trial).is_empty(),"Cannot rebuild trust")
	advance(poor)
	expect(poor.state.academy.history.back().price==7 and NeighbourDeals.terms(poor.state,"equipment","academy").price==9,"Trust not restored")
	poor.state.turn = Simulation.turn_limit(poor.state)-1
	expect(NeighbourDeals.validate(poor.state,"equipment","academy",true)=="" and NeighbourDeals.validate(poor.state,"equipment","academy")!="","Wrong final turn limit")

func neighbours():
	negotiations()
	for seed_value in range(1,31):
		var g = developed(seed_value)
		g.state.stocks.equipment = 30
		expect(g.queue_command({"type":"contract","value":"food","partner":"harbor"}).is_empty(),"Harbor contract")
		expect(g.queue_command({"type":"contract","value":"equipment","partner":"academy"}).is_empty(),"Academy contract")
		expect(g.queued.size() == 2,"One neighbour displaced the other")
		var education = g.state.regions[1].education
		advance(g)
		expect(g.state.partner.met == 1 and g.state.academy.met == 1,"Two real contracts not settled")
		expect(g.state.regions[1].education == education+2,"Teachers did not grant skills")
		expect(g.state.report.contracts.size() == 2,"Second neighbour absent from report")
		expect(g.state.report.map_changes.any(func(c): return c.id == "teachers"),"Teaching not visible")
		advance(g)
		expect(g.state.partner.reputation == 66 and g.state.academy.reputation == 66,"Wrong individual trust")
		advance(g)
		expect(g.state.report.fuel_price == 1,"Recent fulfilled trade did not lower fuel cost")
		for entry in g.state.report.ledger:
			if entry.reason == "fuel_import": expect(entry.amount == g.state.report.imports.fuel,"Fuel discounted only in UI")
		for expected in [1,1,2]:
			advance(g)
			expect(g.state.report.fuel_price == expected,"Fuel discount duration is not three turns")
		var saved = GameSession.from_transfer(g.transfer_code())
		expect(saved != null and saved.state == g.state and saved.journal == g.journal,"Neighbours/journal lost during transfer")
	var poor = developed()
	poor.state.stocks.equipment = 4
	poor.state.stocks.materials = 0
	poor.state.firms = 0
	poor.state.households = 0
	for r in poor.state.regions: r.industry = 0
	poor.queue_command({"type":"contract","value":"equipment","partner":"academy"})
	var education = poor.state.regions[1].education
	advance(poor)
	expect(poor.state.academy.missed == 1 and poor.state.regions[1].education == education,"Missing cargo still granted teaching")
	expect(NeighbourDeals.view(poor.state).reputation == 50,"Academy failure changed harbor trust")
	var war = developed()
	war.state.security.army = 24
	war.queue_command({"type":"contract","value":"food","partner":"harbor"})
	war.queue_command({"type":"contract","value":"equipment","partner":"academy"})
	war.queue_command({"type":"security","action":"campaign"})
	advance(war)
	expect(war.state.partner.missed == 1 and war.state.academy.missed == 1,"War did not block both routes")
	expect(war.state.report.exports.food == 0 and war.state.report.exports.equipment == 0,"War shipped cargo")
	var expired = developed().state
	expired.partner = NeighbourDeals.initial(); expired.partner.met = 2; expired.partner.reputation = 66; expired.partner.last_delivery = expired.turn-3
	expect(NeighbourDeals.fuel_price(expired) == 2,"Old trade gave perpetual cheap fuel")

func requests():
	var g = developed()
	request(g,"market")
	var neutral = g.state.duplicate(true)
	g.queue_command({"type":"resident_request","choice":"accept"})
	var preview = g.preview()
	for k in ["stocks","treasury","firms","households","wellbeing"]: expect(preview[k] == neutral[k],"Accepting a request created rewards")
	expect(not g.state.requests.active.accepted,"Request mutated before the turn")
	advance(g); advance(g)
	expect(g.state.requests.done.size() == 1 and not g.state.requests.has("active"),"Real food purchases did not complete request")
	expect(g.state.report.map_changes.any(func(c): return c.id == "request:market"),"Request completion has no map result")
	var hungry = developed()
	request(hungry,"market",true,1)
	hungry.state.firms = 0; hungry.state.households = 0; hungry.state.treasury = 0; hungry.state.support_limit = 0
	advance(hungry)
	expect(hungry.state.requests.active.progress == 0,"Full stall mistaken for family purchases")
	expect(ResidentRequests.reply(hungry.state,hungry.state.requests.active).contains("денег"),"Missed affordability")
	var skipped = developed()
	request(skipped,"market")
	skipped.queue_command({"type":"resident_request","choice":"skip"})
	advance(skipped)
	expect(skipped.state.requests.skipped == ["market"] and not skipped.state.requests.has("active"),"Optional skip failed")
	var student = developed()
	student.state.regions[1].built.school = 0
	request(student,"study")
	student.queue_command({"type":"resident_request","choice":"accept"})
	student.queue_command({"type":"contract","value":"equipment","partner":"academy"})
	advance(student); advance(student)
	expect(student.state.requests.done.any(func(d): return d.id == "study"),"Teaching exchange did not fulfil study ambition")
	expect(IslandPeople.stage(student.state,1) == 1 and IslandPeople.story(student.state,1).contains("преподавателей"),"Resident claims a college exists after visiting teachers")
	expect(ResidentRequests.memory(student.state,1)==student.state.turn,"No memory of studies")
	var cap = developed()
	cap.state.regions[1].education = 99
	request(cap,"study",true)
	cap.queue_command({"type":"contract","value":"equipment","partner":"academy"})
	advance(cap)
	expect(cap.state.regions[1].education == 100 and cap.state.requests.done.size() == 1,"Study ambition impossible at skill cap")
	var host = developed()
	request(host,"welcome",true)
	advance(host); advance(host)
	expect(host.state.requests.done.any(func(d): return d.id == "welcome"),"Welcoming real guests did not fulfil request")
	expect(ResidentRequests.memory(host.state,2)==host.state.turn,"No ferry memory")
	var crowded = developed()
	request(crowded,"welcome",true,1)
	for r in crowded.state.regions: r.service = 1
	advance(crowded)
	expect(crowded.state.requests.active.progress == 0,"No seats still satisfied host")

func alternatives():
	var main = GameSession.new(42)
	main.save_path = "res://.local/life-main.json"
	main.queue_command(Catalog.market_road_order(true))
	advance(main)
	main.queue_command({"type":"tax","value":30})
	var original = main.serialized_game()
	expect(main.save_game().is_empty(),"Cannot preserve main save")
	var disk = FileAccess.get_file_as_bytes(main.save_path)
	var trial = main.start_alternative(0)
	trial.queue_command(Catalog.market_road_order(false))
	advance(trial)
	expect(trial.state.regions[0].built.roads == 0 and trial.alternative.baseline.regions[0].built.roads == 1,"Alternative did not change road timing")
	expect(trial.state.turn == trial.alternative.baseline.turn,"Comparison at different times")
	advance(trial); advance(trial)
	expect(not trial.advance().is_empty(),"Trial ran beyond its horizon")
	expect(trial.save_game().is_empty(),"Trial save failed")
	expect(main.serialized_game() == original and FileAccess.get_file_as_bytes(main.save_path) == disk,"Experiment overwrote main state, plan or file")
	var decoded = GameSession.decode_save(trial.serialized_game())
	expect(not decoded.is_empty(),"Experiment save is invalid")
	expect(GameSession.from_transfer(trial.transfer_code()) == null,"Trial can overwrite main via transfer")
	for seed_value in range(1,26):
		var g = developed(seed_value)
		g.queue_command({"type":"tax","value":20})
		advance(g)
		var a = g.start_alternative(0)
		a.queue_command({"type":"tax","value":20})
		for i in 3:
			advance(a)
			expect(a.state == a.alternative.baseline,"Identical decisions diverged in experiment")
		var b = g.start_alternative(0)
		b.queue_command({"type":"tax","value":10})
		for i in 3:
			advance(b)
			expect(b.state.event == b.alternative.baseline.event and b.state.get("sign",{}) == b.alternative.baseline.get("sign",{}),"Different policies rerolled external conditions")
	var late = developed()
	late.state.turn = 19
	late.queue_command({"type":"tax","value":20})
	advance(late)
	expect(late.start_alternative(0).alternative.horizon == 1,"Trial escaped final campaign turn")
	var broken = JSON.parse_string(main.serialized_game())
	broken.journal.moments[0].before.treasury = -1
	expect(GameSession.decode_save(JSON.stringify(broken)).is_empty(),"Corrupt checkpoint accepted")
	var legacy = JSON.parse_string(main.serialized_game())
	legacy.erase("journal"); legacy.erase("alternative"); legacy.state.version = 8
	var migrated = GameSession.decode_save(JSON.stringify(legacy))
	expect(not migrated.is_empty() and migrated.state.version == Catalog.RULES_VERSION and migrated.queued.size() == 1,"Rules 8 migration lost the queued plan")

func run():
	neighbours(); requests(); alternatives()
	print("ISLAND_LIFE_TESTS: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
