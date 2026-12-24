extends SceneTree
const Security = preload("res://core/security.gd")
const Mood = preload("res://ui/country_mood.gd")
var checks = 0
var failures = 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(message)

func _init() -> void:
	call_deferred("run")

func commands(s: Dictionary, action: String = "") -> Array:
	var result = []
	if not action.is_empty(): result.append({"country":0,"turn":s.turn,"type":"security","action":action,"command_id":"security:%d" % s.turn})
	if not s.event.is_empty(): result.append({"country":0,"turn":s.turn,"type":"event","id":s.event.id,"choice":"wait","command_id":"event:%d" % s.turn})
	return result

func advance(s: Dictionary, action: String = "") -> Dictionary:
	var result = Simulation.step(s,commands(s,action))
	expect(result.ok,"Valid security decision rejected: "+action)
	return result.state if result.ok else s

func reconcile(s: Dictionary) -> void:
	var r = s.report
	expect(s.treasury+s.firms+s.households+s.external == 2200+s.history.front().treasury,"Security created money")
	expect(r.treasury_open+r.taxes-r.upkeep-r.support-r.interest-r.command_spending+r.manual_borrowed+r.borrowed-r.repaid == s.treasury,"Security costs missing from treasury")
	for good in Catalog.GOODS:
		var opening = 0 if good in ["energy","services"] else r.opening[good]+r.command_stock_delta[good]
		expect(opening+r.imports[good]+r.produced[good]-r.used[good]-r.exports[good] == r.closing[good],"Security goods missing: "+good)
	expect(Security.valid(s.security),"Security state invalid")

func bilateral():
	for target in NeighbourDeals.PARTNERS:
		var other = "academy" if target=="harbor" else "harbor"
		var buyer = GameSession.new(42)
		var deal = {"type":"security","action":"purchase","partner":target}
		var old = buyer.state.duplicate(true)
		expect(buyer.queue_command(deal).is_empty(),"No warehouse deal")
		var planned = buyer.preview()
		expect(planned.neighbours[target].cash==old.neighbours[target].cash+100 and planned.treasury==old.treasury-100,"Wrong warehouse payment")
		expect(planned.stocks.materials==old.stocks.materials+24 and planned.stocks.equipment==old.stocks.equipment+4,"Lost warehouse goods")
		expect(Security.relation(planned,target)==66 and Security.relation(planned,other)==62,"Wrong deal reaction")
		planned.security.army = 24
		expect(not Security.validate(planned,"campaign",target).is_empty(),"Loot after purchase")
		expect(buyer.advance().is_empty() and buyer.state.security.cooldown==8,"Purchase failed")
		reconcile(buyer.state)
		expect(not buyer.queue_command(deal).is_empty(),"Double sale")
		var game = GameSession.new(42)
		game.state.security.relations = 40
		var talk = {"type":"security","action":"talk","partner":target}
		expect(game.queue_command({"type":"security","action":"talk","partner":other}).is_empty(),"First target")
		expect(game.queue_command(talk).is_empty() and game.queued.size()==1,"Cannot change target")
		expect(game.state.security.relations==40,"Forecast mutated old save")
		var preview = game.preview()
		expect(Security.relation(preview,target)==55 and Security.relation(preview,other)==43,"Direct response and observer")
		expect(NeighbourDeals.validate(preview,NeighbourDeals.CARGO[target],target)=="","Trade still blocked")
		expect(NeighbourDeals.validate(preview,NeighbourDeals.CARGO[other],other)!="","Other partner followed blindly")
		var saved = GameSession.from_transfer(game.transfer_code())
		expect(saved!=null and saved.queued==game.queued,"Lost queued target")
		var forecast = saved.forecast()
		expect(saved.advance()=="" and forecast.planned.security==saved.state.security,"Target preview mismatch")
		expect(saved.state.report.relation_changes[target]==15 and saved.state.report.relation_changes[other]==3,"Map deltas")
		expect(GameSession.from_transfer(saved.transfer_code()).state.security==saved.state.security,"Ties lost")
		var invalid = saved.state.duplicate(true)
		invalid.security.ties[target]=101
		expect(not GameSession.valid_state(invalid),"Impossible relations")
		expect(not game.queue_command({"type":"security","action":"talk","partner":"ghost"}).is_empty(),"Unknown partner")
		var s = Simulation.create_world(42)
		s.security.army = 36
		var order = commands(s,"campaign")
		order[0].partner = target
		var war = Simulation.step(s,order,false).state
		expect(Security.relation(war,target)==25 and Security.relation(war,other)==48 and war.security.opponent==target,"War effect")
		var peace = advance(war,"ceasefire")
		expect(Security.relation(peace,target)==35 and Security.relation(peace,other)==52 and not peace.security.has("opponent"),"Ceasefire effect")
		var trade = Simulation.create_world(42)
		var good = NeighbourDeals.CARGO[target]
		NeighbourDeals.sign(trade,good,target)
		trade.stocks[good] = 100
		var ok = advance(trade)
		expect(Security.relation(ok,target)==62 and Security.relation(ok,other)==61,"Delivery spillover")
		var missed = trade.duplicate(true)
		missed.stocks[good] = 0
		for region in missed.regions: region.industry = 0
		var late = advance(missed)
		expect(Security.relation(late,target)==56 and Security.relation(late,other)==58,"Miss spillover")
		var cap = Simulation.create_world(42)
		cap.security.relations = 99
		Security.react(cap,target,"gift")
		expect(cap.security.ties=={"academy":100,"harbor":100},"Relation overflow")

func recovery():
	for duration in range(1,5):
		var g = GameSession.new(42)
		g.state.security.army = 36
		g.state.security.discipline = 100
		g.state.trade = "exports"
		g.state.stocks.materials = 160
		for n in range(1,duration+1):
			var orders = commands(g.state,"campaign" if n==1 else "")
			var result = Simulation.step(g.state,orders)
			expect(result.ok,"Blocked campaign")
			g.state = result.state
			reconcile(g.state)
			expect(g.state.report.war_turn==n and g.state.get("damage",[]).size()==n-1,"Bad damage stage")
			if n>1:
				expect(g.state.report.damage_added==Simulation.Recovery.KEYS[n-2],"Missing effect")
				expect(g.state.report.relation_changes.harbor==-2,"Missing trust penalty")
				expect(g.state.report.map_changes.any(func(x):return x.id.begins_with("damage:")),"Missing damage marker")
			if n<4: expect(g.queue_command({"type":"rebuild","key":"workers"})!="","Rebuilt during campaign")
		if duration<4: g.state = advance(g.state,"ceasefire")
		var state = g.state
		expect(state.get("damage",[]).size()==duration-1,"Peace erased damage")
		for kind in ["services","materials"]:
			var reference = state.duplicate(true)
			reference.erase("damage")
			var ratio = 90 if duration>=(2 if kind=="services" else 3) else 100
			expect(Simulation.factor(state,kind)==Simulation.factor(reference,kind)*ratio/100,"Production penalty")
		if duration==4:
			var clean = state.duplicate(true)
			clean.erase("damage")
			expect(advance(state).report.material_price==advance(clean).report.material_price-1,"Export discount")
			var bad = state.duplicate(true)
			bad.damage.append("buyers")
			expect(not GameSession.valid_state(bad),"Bad save accepted")
		for key in ["buyers","tools","workers"]:
			if key not in g.state.get("damage",[]): continue
			var action = {"type":"rebuild","key":key}
			if not g.state.event.is_empty(): g.queue_command({"type":"event","id":g.state.event.id,"choice":"wait"})
			var before = g.state.duplicate(true)
			expect(g.queue_command(action)=="" and g.state==before,"Premature repair")
			expect(g.queue_command({"type":"rebuild","key":"workers"})!="","Two repairs")
			var restored = GameSession.from_transfer(g.transfer_code())
			expect(restored!=null and restored.queued==g.queued,"Lost recovery plan")
			if not restored: return
			g = restored
			var next = g.forecast()
			expect(g.advance()=="" and next.planned.report==g.state.report,"Recovery forecast diverged")
			expect(g.state.report.rebuilt==key and g.state.report.relation_changes.academy==2,"No recovery benefit")
			expect(g.queue_command(action)!="","Repeated recovery")
			reconcile(g.state)
		expect(not g.state.has("damage"),"Recovery incomplete")
		expect(g.state.has("prewar") and Simulation.Recovery.gap(g.state,"harbor")>0,"Repair erased trust deficit")
		var healed = g.state.duplicate(true)
		healed.treasury = 120
		for i in 3:
			if not healed.has("prewar"): break
			healed = advance(healed,"talk")
		expect(healed.report.get("trust_restored",false) and not healed.has("prewar"),"Trust milestone missing")

func run() -> void:
	recovery()
	bilateral()
	var source = Simulation.create_world(42)
	test_food_pact(source)
	test_island_challenge(source)
	var before = source.duplicate(true)
	var recruit = advance(source,"recruit")
	expect(source == before,"Recruitment mutated source")
	expect(recruit.security.army == 12 and recruit.report.security_upkeep == 2,"Army or upkeep wrong")
	expect(recruit.report.command_spending == 35 and recruit.report.command_stock_delta.equipment == -2,"Recruitment cost lost")
	reconcile(recruit)
	expect(not Security.validate(source,"campaign").is_empty(),"War without army allowed")
	expect(not Security.validate(source,"ceasefire").is_empty(),"Ceasefire in peace allowed")
	var poor = source.duplicate(true)
	poor.treasury = 0
	expect(not Security.validate(poor,"recruit").is_empty(),"Free recruitment")
	poor = source.duplicate(true); poor.stocks.equipment = 0
	expect(not Security.validate(poor,"recruit").is_empty(),"Recruitment without equipment")
	var trained = advance(recruit,"train")
	expect(trained.security.discipline > recruit.security.discipline,"Training has no effect")
	var diplomatic = advance(advance(source,"talk"),"talk")
	expect(diplomatic.security.relations == 90,"Negotiations do not affect relations")
	diplomatic.event = {}; diplomatic.trade = "exports"; diplomatic.stocks.materials = 100
	var trade = advance(diplomatic)
	for e in trade.report.ledger:
		if e.reason == "material_export": expect(e.amount == trade.report.exports.materials*5,"Diplomatic export price wrong")
	var army = source.duplicate(true)
	army.security.army = 36; army.security.discipline = 100
	var war = advance(army,"campaign")
	expect(war.security.war and war.security.relations == 25,"War not started")
	expect(war.report.security_upkeep == 18,"Campaign upkeep missing")
	expect(war.report.imports.fuel < advance(army).report.imports.fuel,"War does not restrict imports")
	expect(war.report.produced.food < advance(army).report.produced.food,"War does not restrict production")
	reconcile(war)
	var stopped = advance(war,"ceasefire")
	expect(not stopped.security.war and stopped.security.cooldown > 0,"Ceasefire failed")
	expect(stopped.report.security_upkeep < war.report.security_upkeep,"Peace retains campaign surcharge")
	var future_source = war.duplicate(true)
	Simulation.epilogue(war,true)
	expect(war == future_source,"Wartime epilogue modified campaign")
	for i in range(3): war = advance(war); reconcile(war)
	expect(not war.security.war and war.security.progress >= 55,"Prepared campaign cannot succeed")
	expect(war.report.imports.materials == 24 and war.report.imports.equipment == 4,"Spoils missing or repeated")
	var after = advance(war,"reintegrate")
	expect(after.security.army == war.security.army-12 and after.report.security_upkeep < war.report.security_upkeep,"Reintegration not reducing army and cost")
	expect(after.report.imports.materials == 0,"Spoils granted twice")
	var weak = source.duplicate(true); weak.security.army = 24; weak.security.discipline = 40
	weak = advance(weak,"campaign")
	for i in range(3): weak = advance(weak)
	expect(not weak.security.war and weak.security.progress < 55 and weak.report.imports.materials == 0,"Unprepared campaign incorrectly rewarded")
	var disorder = source.duplicate(true); disorder.security.army = 12; disorder.security.discipline = 20
	var damaged = advance(disorder)
	expect(damaged.regions[0].condition == disorder.regions[0].condition-4,"Undisciplined army has no peace cost")
	var border = source.duplicate(true); border.turn = 3; border.security.relations = 20
	expect(advance(border).regions[0].condition == border.regions[0].condition-7,"Hostile border risk missing")
	border.security.army = 24; border.security.discipline = 100
	expect(advance(border).regions[0].condition == border.regions[0].condition-1,"Defence does not deter raid")
	var session = GameSession.new(42)
	expect(session.queue_command({"type":"security","action":"recruit"}).is_empty(),"Security queue rejected")
	expect(session.queue_command({"type":"security","action":"talk"}).is_empty() and session.queued.size() == 2,"Negotiation erased recruitment")
	var forecast = session.forecast()
	expect(forecast.ok and session.state == source,"Security forecast changed live state")
	session.advance()
	var observed = session.state.duplicate(true)
	expect(observed.erase("sign") and not forecast.planned.has("sign"),"A new observation must appear only after execution")
	expect(observed == forecast.planned,"Security forecast differs from execution")
	session.state = future_source; session.queued.clear(); session.save_path = "res://.local/security-save.json"
	expect(session.save_game().is_empty(),"Wartime save failed")
	var copy = GameSession.new(3); copy.save_path = session.save_path
	expect(copy.load_game().is_empty() and copy.state == future_source,"War not preserved by load")
	var legacy = source.duplicate(true); legacy.version = 2; legacy.erase("security")
	var path = "res://.local/security-migration-v2.json"
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"state":legacy,"queued":[],"next_id":1})); file.close()
	copy.save_path = path
	expect(copy.load_game().is_empty() and copy.state.security == Security.initial(),"v2 migration failed")
	expect(copy.state.version == Catalog.RULES_VERSION and JSON.parse_string(FileAccess.get_file_as_string(path)).state.version == 2,"Migration overwrote original")
	expect(FileAccess.file_exists(path+".rules-v2.json"),"Migration archive missing")
	var invalid = source.duplicate(true); invalid.security.army = 900
	expect(not GameSession.valid_state(invalid),"Invalid military save accepted")
	var happy = source.duplicate(true); happy.wellbeing = 90
	for r in happy.regions: r.condition = 90
	expect(Mood.assess(happy).score >= 70,"Healthy country never smiles")
	happy.debt = 300
	expect(Mood.assess(happy).score < 40 and Mood.assess(happy).reason == "Казна и долг","Smile hides debt crisis")
	# Exercise mixed peaceful and military decisions under economic constraints, with replay.
	for seed_value in range(12):
		var s = Simulation.create_world(seed_value)
		for turn_index in range(40):
			var actions = Security.ACTIONS.keys()
			var action = actions[(turn_index+seed_value)%actions.size()]
			if not Security.validate(s,action).is_empty(): action = ""
			var snapshot = s.duplicate(true)
			var a = advance(s,action)
			var b = Simulation.step(s,commands(s,action))
			expect(b.ok and a == b.state and s == snapshot,"Military replay not deterministic or mutates source")
			reconcile(a)
			s = a
	print("SECURITY_TESTS: ",checks," checks, ",failures," failures")
	quit(0 if failures == 0 else 1)

func test_island_challenge(source: Dictionary) -> void:
	var s = source.duplicate(true)
	s.island_results = {"roads":2,"power":4,"port":1}
	s.turn = 4
	s.stocks.food = 900
	s.tax = 30
	var second = advance(advance(s))
	expect(second.stable_quarters == 2 and not second.has("prosperity_turn"),"Victory awarded before three quarters")
	var hungry = second.duplicate(true)
	hungry.stocks.food = 0
	for r in hungry.regions: r.farm = 0
	var stopped = advance(hungry)
	expect(stopped.stable_quarters == 0 and stopped.fair_stage == 2 and stopped.report.fair_delay == "Семьям не хватило еды","Interrupted fair lost its lights or delay reason")
	var fighting = second.duplicate(true)
	fighting.security.army = 36
	expect(advance(fighting,"campaign").stable_quarters == 0,"War counted as a peaceful quarter")
	var orders = commands(second)
	orders.append({"type":"borrow","amount":50,"turn":second.turn,"country":0,"command_id":"loan"})
	expect(Simulation.step(second,orders).state.stable_quarters == 3,"Affordable borrowing reset a sustainable quarter")
	var won = advance(second)
	expect(won.fair_stage == 3 and won.prosperity_turn == 7 and advance(won).prosperity_turn == 7,"Win missing or awarded twice")
	var invalid = won.duplicate(true)
	invalid.stable_quarters = 2
	expect(not GameSession.valid_state(invalid),"Invalid win accepted in save")

func test_food_pact(source: Dictionary) -> void:
	var pact = advance(source,"food_pact")
	expect(pact.report.pact_food == 12 and pact.report.imports.food == 12,"Contract did not reach food stocks")
	expect(pact.security.relations == 62 and pact.security.pact_turns == 2,"First contract delivery or term wrong")
	expect(pact.report.ledger.any(func(e): return e.reason == "pact_food" and e.from == "firms" and e.to == "external" and e.amount == 24),"Contract payer or price wrong")
	expect(not Security.validate(pact,"food_pact").is_empty(),"Overlapping contract accepted")
	reconcile(pact)
	var saved = GameSession.new(42)
	saved.state = pact
	saved.save_path = "res://.local/pact-roundtrip.json"
	expect(saved.save_game().is_empty() and saved.load_game().is_empty() and saved.state == pact,"Contract lost on save")
	var end = advance(advance(saved.state))
	expect(not end.security.has("pact_turns") and end.security.relations == 66 and end.report.pact_food > 0,"Contract ended early or late")
	expect(not advance(end).report.has("pact_food") and Security.validate(end,"food_pact").is_empty(),"Contract renewed itself or cannot be renewed")
	var mixed = source.duplicate(true)
	mixed.trade = "food"
	mixed = advance(mixed,"food_pact")
	expect(mixed.report.imports.food == 34,"Ordinary and contract imports not both accounted for")
	reconcile(mixed)
	var constrained = source.duplicate(true)
	constrained.firms = 41
	expect(advance(constrained,"food_pact").report.pact_food == 2,"Partial payment ignored")
	constrained.firms = 0
	var missed = advance(constrained,"food_pact")
	expect(missed.report.pact_food == 0 and missed.security.relations == 60 and missed.security.pact_turns == 2,"Missed delivery created food, goodwill or extra time")
	var interrupted = pact.duplicate(true)
	interrupted.security.army = 36
	interrupted = advance(interrupted,"campaign")
	expect(interrupted.report.pact_food == 0 and not interrupted.security.has("pact_turns") and not Security.validate(interrupted,"food_pact").is_empty(),"War left trade route open")
	var hostile = source.duplicate(true)
	hostile.security.relations = 59
	expect(not Security.validate(hostile,"food_pact").is_empty(),"Hostile neighbour signed without negotiations")
