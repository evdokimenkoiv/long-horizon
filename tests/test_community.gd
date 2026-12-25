extends SceneTree

const Rules = preload("res://core/community.gd")
var failures = 0

func check(ok: bool, why: String):
	if ok: return
	failures += 1
	if failures < 12: push_error(why)

static func order(key: String, cost: int) -> Dictionary:
	return {"type":"community","value":key,"cost":cost}

static func quiet(g):
	if not g.state.event.is_empty(): g.queue_command({"type":"event","id":g.state.event.id,"choice":"wait"})

static func opening(seed_id: int, turns = 10) -> GameSession:
	var g = GameSession.new(seed_id,null,true)
	for i in range(turns):
		quiet(g)
		if i==0: g.queue_command(Catalog.market_road_order(false))
		if i==1: g.queue_command({"type":"security","action":"food_pact"})
		if i==2: g.queue_command({"type":"project","region":1,"project":"power"})
		if i==6: preload("res://core/fair_routes.gd").apply(g,"families")
		if not g.advance().is_empty(): return null
	return g

func balance(g, before):
	var cash = 0
	for account in ["treasury","firms","households","external"]: cash += g.state[account]-before[account]
	check(cash==0,"Money appeared during a dream")
	check(GameSession.valid_state(g.state),"Invalid save")
	check(g.state.report.treasury_close-g.state.report.treasury_open == g.state.report.balance,"Bad treasury")

func play(g, first, partner):
	var second = "clinic" if first=="classes" else "classes"
	quiet(g)
	var before = g.state.duplicate(true)
	check(g.queue_command(order(first,45)).is_empty(),"First project rejected")
	check(not g.queue_command(order(second,45)).is_empty(),"Two projects in one turn")
	check(not g.queue_command(order(first,45)).is_empty(),"Duplicate accepted")
	var good = "materials" if partner=="harbor" else "equipment"
	check(g.queue_command({"type":"contract","partner":partner,"value":good}).is_empty(),"Contract rejected")
	var predicted = g.forecast()
	check(g.state==before and predicted.ok,"Preview changed state")
	check(g.advance().is_empty() and predicted.planned.report == g.state.report,"Forecast mismatch")
	balance(g,before)
	check(Rules.price(g.state)==45 and not g.queue_command(order(second,15)).is_empty(),"One shipment gave a discount")
	quiet(g)
	check(g.advance().is_empty(),"Delivery failed")
	check(Rules.sponsor(g.state)==partner,"Missing co-funder")
	var poor = g.state.duplicate(true)
	poor.security.erase("ties"); poor.security.relations = 44
	check(Rules.price(poor)==45,"Hostility ignored")
	poor.security.relations = 70
	poor.security.war = true
	check(Rules.price(poor)==45,"War ignored")
	poor.security.war = false
	NeighbourDeals.view(poor,partner).reputation = 64
	check(Rules.price(poor)==45,"Lost trust ignored")
	before = g.state.duplicate(true)
	quiet(g)
	check(g.queue_command(order(second,15)).is_empty(),"Second choice lost")
	var loaded = GameSession.from_transfer(g.transfer_code())
	check(loaded != null and loaded.queued==g.queued,"Pending pair lost on transfer")
	check(g.advance().is_empty(),"Cannot open both")
	balance(g,before)
	check(g.state.report.command_spending==15 and g.state.report.ledger.any(func(e): return e.reason=="partner:"+partner and e.from=="external" and e.to=="firms" and e.amount==30),"Bad payment")
	check(g.state.community[second].partner==partner and Rules.count_done(g.state)==2,"Lost first project")
	var invalid = g.state.duplicate(true)
	invalid.community[second].turn = invalid.community[first].turn
	check(not GameSession.valid_state(invalid),"Impossible dates accepted")
	check(GameSession.from_transfer(g.transfer_code())!=null,"Completed pair lost on transfer")
	for i in range(g.state.turn,20):
		quiet(g)
		check(g.advance().is_empty(),"Cannot finish campaign")
	check(Rules.count_done(g.state)==2 and Simulation.total_debt(g.state)==0,"Projects lost or debt incurred")

func neighbours():
	var g = opening(42)
	var service = g.state.regions[2].service
	var farm = g.state.regions[0].farm
	for cycle in 2:
		quiet(g)
		for id in NeighbourDeals.PARTNERS:
			check(g.queue_command({"type":"contract","partner":id,"value":NeighbourDeals.CARGO[id]}).is_empty(),"Contract refused")
			check(NeighbourDeals.progress(g.preview(),id)==2*cycle,"Plan built a dream")
		for shipment in 2:
			if shipment: quiet(g)
			var forecast = g.forecast()
			check(g.advance().is_empty() and forecast.planned.report==g.state.report,"Neighbour forecast")
			check(GameSession.valid_state(g.state),"Invalid island progress")
			for id in NeighbourDeals.PARTNERS:
				check(NeighbourDeals.progress(g.state,id)==mini(2,cycle*2+shipment+1),"Incorrect loads")
				var stories = g.state.report.map_changes.filter(func(item):return item.id=="neighbour:"+id)
				check(stories.size()==int(cycle==0 and shipment==1),"False or repeated celebration")
			var earned = cycle>0 or shipment==1
			check(g.state.regions[2].service==service+4*int(earned) and g.state.regions[0].farm==farm+5*int(earned),"Missing or duplicate benefit")
			var loaded = GameSession.from_transfer(g.transfer_code())
			check(loaded!=null and loaded.state.partner==g.state.partner and loaded.state.academy==g.state.academy,"Lost progress")
	# Isolate capacity from the normal contract payments and teaching effect.
	quiet(g)
	var control = g.state.duplicate(true)
	control.regions[2].service -= 4
	control.regions[0].farm -= 5
	var actual = Simulation.step(g.state,g.queued,false).state.report.produced
	var baseline = Simulation.step(control,g.queued,false).state.report.produced
	print("ISLAND_OUTPUT: ",baseline," -> ",actual)
	check(actual.food>baseline.food and actual.services>baseline.services,"Reward did not reach production")
	var bad = g.state.duplicate(true)
	bad.partner.dream_turn = g.state.turn+1
	check(not GameSession.valid_state(bad),"Future dream accepted")
	bad = g.state.duplicate(true)
	bad.academy.dream_loads = 3
	check(not GameSession.valid_state(bad),"Invalid progress accepted")
	var s = opening(42).state
	for i in 2:
		NeighbourDeals.sign(s,"food")
		s.stocks.food = 500
		NeighbourDeals.settle(s,{"food":0})
	check(NeighbourDeals.progress(s,"harbor")==0,"Wrong cargo counted")
	NeighbourDeals.sign(s,"materials")
	s.stocks.materials = Catalog.MATERIAL_RESERVE+3
	var receipt = NeighbourDeals.settle(s,{"materials":0})
	check(receipt.units==3 and NeighbourDeals.progress(s,"harbor")==0,"Short delivery counted")
	s.stocks.materials = 200
	s.security.war = true
	NeighbourDeals.settle(s,{"materials":0})
	check(NeighbourDeals.progress(s,"harbor")==0,"War advanced a dream")

static func friends(i: int):
	var g = opening(i)
	quiet(g)
	for id in NeighbourDeals.PARTNERS:
		if g.queue_command({"type":"contract","partner":id,"value":NeighbourDeals.CARGO[id]}): return null
	for j in 2:
		if j: quiet(g)
		if g.advance(): return null
	return g

static func shortage(g):
	g.state.households = 0
	g.state.support_limit = 0
	g.state.tax = 30
	g.state.firms = 0
	g.state.trade = "balanced"
	g.state.flexible_support = false
	for r in g.state.regions: r.farm = 0
	g.state.stocks.food = 28
	quiet(g)

func solidarity():
	var g = friends(42)
	quiet(g)
	check(not g.forecast().planned.report.has("relief"),"Aid during normal supply")
	g.queued.clear()
	shortage(g)
	var before = g.state.duplicate(true)
	var forecast = g.forecast()
	check(g.state==before and forecast.ok,"Preview consumed relief")
	var control = before.duplicate(true)
	for id in NeighbourDeals.PARTNERS:
		NeighbourDeals.view(control,id).erase("dream_turn")
		NeighbourDeals.view(control,id).erase("dream_loads")
	var alone = Simulation.step(control,g.queued,false).state.report
	check(not alone.has("relief"),"Reputation alone earned help")
	for change in ["war","relations","trust","closure"]:
		var other = before.duplicate(true)
		match change:
			"war": other.security.war = true
			"relations": other.security.erase("ties"); other.security.relations = 44
			"trust": other.partner.reputation = 64
			"closure": other.shocks.append({"kind":"imports","factor":0,"remaining":1})
		var aid = Simulation.Solidarity.settle(other,{"food":0},60)
		check(not aid.has("harbor"),"Pier sent aid during "+change)
		check(aid.has("academy") == (change in ["trust","closure"]),"Partner eligibility mixed up")
	check(g.advance().is_empty(),"Could not settle aid")
	var r = g.state.report
	var aid = r.get("relief",{})
	print("RELIEF: ",aid," baskets ",alone.food_sold," -> ",r.food_sold," / ",r.food_need)
	check(aid=={"harbor":12,"academy":12},"Expected both aid routes")
	check(r==forecast.planned.report and r.food_sold==alone.food_sold+24,"Wrong forecast or duplicated aid")
	check(r.imports.food==alone.imports.food+12 and r.closing.food==alone.closing.food-12,"Incorrect stocks")
	check(r.ledger.any(func(e):return e.reason=="academy_vouchers" and e.amount==24 and e.from=="external"),"Voucher not funded")
	check(r.ledger.filter(func(e):return e.reason=="food_purchase")[0].amount==2*(r.food_sold-12),"Gift billed to residents")
	balance(g,before)
	var saved = GameSession.from_transfer(g.transfer_code())
	check(saved != null and saved.state.partner.relief==g.state.partner.relief,"Missing relief memory")
	var bad = g.state.duplicate(true)
	bad.partner.relief.turn = bad.partner.dream_turn
	check(not GameSession.valid_state(bad),"Relief before promise")
	shortage(saved)
	check(saved.advance().is_empty() and not saved.state.report.has("relief"),"Relief repeated")
	for scenario in ["cash","food","small"]:
		var world = before.duplicate(true)
		if scenario=="cash": world.stocks.food = 60
		else: world.households = 200
		if scenario=="small": world.stocks.food = 55
		var sent = Simulation.Solidarity.settle(world,{"food":0},60)
		check(sent == {"cash":{"academy":12},"food":{"harbor":12},"small":{}}[scenario],"Wrong aid type "+scenario)

func outreach():
	var rule = Simulation.Outreach
	for seed_id in [42,43]:
		var id = rule.partner(seed_id,8)
		for choice in rule.UNITS:
			var g = opening(seed_id,8)
			quiet(g)
			var before = g.state.duplicate(true)
			check(g.queue_command(rule.order(id,"half")).is_empty(),"No request")
			check(g.queue_command(rule.order(id,choice)).is_empty(),"No replacement")
			check(g.queued.filter(func(c):return c.type=="outreach").size()==1,"Repeated gift")
			check(GameSession.from_transfer(g.transfer_code())!=null,"Lost planned aid")
			var forecast = g.forecast()
			check(forecast.ok and g.state==before,"Preview spent stock")
			check(g.advance().is_empty() and forecast.planned.report==g.state.report,"Aid forecast mismatch")
			var r = rule.recent(g.state)
			print("CRISIS ",seed_id," ",r)
			check(r.units==rule.UNITS[choice] and r.after==50+rule.TRUST[choice],"Unexpected result")
			var report = g.state.report
			check(report.closing.food==report.opening.food+report.command_stock_delta.food+report.imports.food+report.produced.food-report.used.food-report.exports.food,"Food appeared")
			check(report.exports.food==r.units,"Delivery not counted")
			check(report.ledger.any(func(e):return e.reason=="crisis_sale" and e.to=="firms" and e.amount==24)==(choice=="sell"),"Sale credited to wrong account")
			balance(g,before)
			var saved = GameSession.from_transfer(g.transfer_code())
			check(saved!=null,"Missing history")
			check(not g.queue_command(rule.order(id,choice)).is_empty(),"Replayed shipment")
			shortage(g)
			check(g.advance().is_empty(),"Followup failed")
			check(g.state.report.get("relief",{}).has(id)==(choice=="gift"),"History did not affect reciprocity")
			check(GameSession.from_transfer(g.transfer_code())!=null,"Lost return aid")
	var protect = opening(42,8)
	quiet(protect)
	var cmd = rule.order("harbor","gift")
	cmd.buy = true
	check(protect.queue_command(cmd).is_empty() and protect.queue_command(cmd).is_empty(),"Combined plan rejected")
	check(protect.queued.filter(func(c):return c.type=="market_order").size()==1,"Repeated purchase")
	var restored = GameSession.from_transfer(protect.transfer_code())
	check(restored!=null and restored.advance().is_empty(),"Combined save lost")
	check(restored.state.report.food_sold==60 and restored.state.report.command_spending==30 and restored.state.stocks.food==2,"Purchase risk mismatch")
	protect.queue_command(rule.order("harbor","keep"))
	check(not protect.queued.any(func(c):return c.type=="market_order"),"Purchase left behind")
	protect.queue_command({"type":"market_order"})
	protect.queue_command(cmd)
	protect.queue_command(rule.order("harbor","keep"))
	check(protect.queued.any(func(c):return c.type=="market_order"),"Lost independent purchase")
	var poor = opening(42,8)
	quiet(poor)
	poor.state.stocks.food = 2
	for region in poor.state.regions: region.farm = 0
	poor.state.trade = "balanced"
	poor.queue_command(rule.order("harbor","gift"))
	check(poor.advance().is_empty(),"Could not settle partial shipment")
	var receipt = rule.recent(poor.state)
	check(receipt.units==2 and receipt.after==53 and not rule.helped(poor.state.partner),"Trust for undelivered meals")
	var bad = poor.state.duplicate(true)
	bad.partner.outreach.units = 99
	check(not GameSession.valid_state(bad),"Invalid receipt accepted")

func independent_islands():
	var model = Simulation.Neighbours
	for choice in ["keep","half","gift","contract"]:
		var g = opening(42,6)
		if choice=="contract": g.state.stocks.food += 200
		for i in 3:
			quiet(g)
			var before = g.state.duplicate(true)
			var risk = model.outlook(g.state,"harbor")
			check(g.state==before,"Forecast mutated reserves")
			if not i or choice=="keep":
				check(risk.eta==2-i and risk.gap==12,"Forecast countdown")
			if i==0:
				var c = {"type":"contract","partner":"harbor","value":"food"} if choice=="contract" else Simulation.Outreach.order("harbor",choice)
				check(g.queue_command(c).is_empty(),"Early aid rejected")
			check(g.advance().is_empty(),"Early aid turn failed")
			if choice=="contract" and i<2: check(g.state.neighbours.harbor.received==12,"Missing trade cargo")
			check(g.state.neighbours.harbor.fed>=risk.rows[0].fed,"Aid reduced food")
			check(GameSession.from_transfer(g.transfer_code())!=null,"Invalid economy save")
		var e = g.state.neighbours.harbor
		print("EARLY ",choice," ",e.fed,"/",e.need)
		check(e.fed=={"keep":12,"half":18,"gift":24,"contract":24}[choice],"Wrong early delivery")
		check(e.farms==(2 if e.fed<24 else 0),"Wrong local investment")
		g.state.neighbours.harbor.stock += 1
		check(not GameSession.valid_state(g.state),"Invented stock accepted")
	var old = opening(42,8)
	old.state.erase("neighbours")
	quiet(old)
	check(old.queue_command(Simulation.Outreach.order("harbor","gift")).is_empty(),"Legacy request")
	var migrated = GameSession.from_transfer(old.transfer_code())
	check(migrated!=null and migrated.advance().is_empty() and migrated.state.has("neighbours"),"Legacy order lost")
	var warnings = 0
	var prevented = 0
	for world in 50:
		var s = GameSession.new(world,null,true).state
		for t in 20:
			s.turn = t
			for id in model.IDS:
				var e = s.neighbours[id]
				var risk = model.outlook(s,id)
				if risk.eta==2:
					warnings += 1
					var alt = model.tick(world,id,t,e,risk.gap)
					for n in [1,2]: alt = model.tick(world,id,t+n,alt)
					if alt.fed==alt.need: prevented += 1
				var next = model.tick(world,id,t,e)
				check(next==risk.rows[0],"Bad local forecast")
				check(next.cash==e.cash+(3 if id=="harbor" else 5)+2*next.sold-3*next.bought-9*(next.farms-e.farms),"Budget mismatch")
				s.neighbours[id] = next
			check(model.valid(s),"Unbalanced island")
	print("EARLY_WARNINGS ",warnings," avoided ",prevented)
	check(warnings>0 and prevented==warnings,"No avoidable risk")

func archipelago():
	var sea = Simulation.Sea
	var cashless = sea.initial()
	var ports = {"harbor":{"stock":1,"cash":0},"academy":{"stock":16,"cash":30}}
	check(sea.sail(cashless,ports,42,10).harbor==4 and ports.harbor.cash==0,"Free grain required money")
	var cooperative = opening(41,11)
	check(not cooperative.state.sea.dispute and cooperative.state.sea.routes.size()==2,"Existing pact ignored")
	var before = opening(42,11)
	quiet(before)
	var snapshot = before.state.duplicate(true)
	check(snapshot.sea.dispute==2 and snapshot.sea.routes.is_empty(),"Missing competition")
	for choice in ["split","coast_first","school_first"]:
		var trial = GameSession.from_transfer(before.transfer_code())
		var cmd = {"type":"islands","choice":choice}
		check(not cooperative.queue_command(cmd).is_empty(),"Arbitration without dispute")
		check(trial.queue_command({"type":"islands","choice":"mediate"}).is_empty() and trial.queue_command(cmd).is_empty(),"Cannot change deal")
		var plan = trial.forecast()
		check(plan.ok and trial.state==snapshot and trial.advance().is_empty(),"Deal failed")
		var x = trial.state.sea
		check(x==plan.planned.sea and x.event==choice and not x.dispute and trial.state.report.command_spending==0,"Bad receipt")
		check(GameSession.from_transfer(trial.transfer_code())!=null,"Lost deal on load")
		if choice=="split":
			check(x.routes.size()==2 and x.routes[0].units==2 and x.routes[1].units==2 and x.reaction[2]==2,"Unequal share")
		else:
			var first = 0 if choice=="coast_first" else 1
			check(x.routes.size()==1 and x.routes[0].to==sea.PORTS[first] and x.reaction[1-first]==-4,"Wrong priority")
		quiet(trial)
		check(trial.advance().is_empty() and not trial.state.sea.has("reaction"),"Stale reaction")
	var waiting = GameSession.from_transfer(before.transfer_code())
	var order = {"type":"islands","choice":"mediate"}
	check(before.queue_command(order).is_empty() and before.queue_command(order).is_empty(),"Mediation unavailable")
	check(before.preview().treasury==before.state.treasury-10,"Charged twice")
	var forecast = before.forecast()
	check(before.state==snapshot and forecast.ok,"Sea preview mutated state")
	var restored = GameSession.from_transfer(before.transfer_code())
	check(restored!=null and restored.advance().is_empty(),"Lost mediation")
	var s = restored.state
	check(forecast.planned.sea==s.sea and s.sea.routes.size()==2 and s.sea.rotation==3,"Missing second ship")
	check(s.report.command_spending==10 and s.sea.bond==65,"Mediation cost or discount")
	check(s.neighbours.harbor.received==4 and s.neighbours.academy.received==4,"Grain never arrived")
	check(waiting.advance().is_empty() and waiting.state.sea.routes.is_empty(),"Free early trip")
	quiet(waiting)
	check(waiting.advance().is_empty() and waiting.state.sea.event=="truce","No autonomous reconciliation")
	quiet(waiting)
	check(waiting.advance().is_empty() and waiting.state.sea.mill,"No autonomous mill")
	check(sea.price(waiting.state.sea)==12 and sea.price(s.sea)==6,"Friendship ignored")
	quiet(restored)
	check(restored.queue_command({"type":"islands","choice":"buy"}).is_empty(),"Purchase rejected")
	check(restored.preview().stocks.food==s.stocks.food+6 and restored.preview().sea.stock==s.sea.stock-6,"Grain duplicated")
	check(restored.advance().is_empty() and restored.state.report.command_spending==6,"Discount charged incorrectly")
	for id in sea.PORTS:
		var deal = opening(42,10)
		quiet(deal)
		var proposal = {"type":"islands","choice":id}
		var old_skills = deal.state.regions[1].education
		check(deal.queue_command(proposal).is_empty(),"No barter")
		var planned = deal.preview()
		if id=="academy":
			check(planned.regions[1].education==old_skills+4 and planned.stocks.equipment==deal.state.stocks.equipment-2,"No lessons")
		else:
			check(planned.stocks.materials==deal.state.stocks.materials-4 and planned.stocks.fuel==deal.state.stocks.fuel+8,"Bad barter")
		check(deal.advance().is_empty() and id in deal.state.sea.signed,"Trade not remembered")
		check(GameSession.from_transfer(deal.transfer_code())!=null,"Trade save corrupt")
		deal = GameSession.from_transfer(deal.transfer_code())
		while deal.state.sea.dispute:
			quiet(deal)
			if not deal.advance().is_empty(): break
		check(not deal.queue_command(proposal).is_empty(),"Repeated unique offer")
	var rescue = opening(42,10)
	rescue.state.sea.stock = 2
	rescue.state.stocks.food = 5
	var gift = {"type":"islands","choice":"rescue"}
	check(not rescue.queue_command(gift).is_empty(),"Gave nonexistent food")
	rescue.state.stocks.food = 6
	quiet(rescue)
	check(rescue.queue_command(gift).is_empty() and rescue.advance().is_empty(),"Gift rejected")
	check(rescue.state.sea.memory[2]=="rescue" and rescue.state.sea.bond==70,"Lost gift memory")
	var broken = s.duplicate(true)
	broken.sea.routes.append(broken.sea.routes[0])
	check(not GameSession.valid_state(broken),"Repeated cargo accepted")
	var old = opening(42,11)
	old.state.erase("sea")
	quiet(old)
	check(old.advance().is_empty() and old.state.sea.event=="arrival","Legacy save missed arrival")
	var helped = 0
	var settlements = 0
	for seed_id in 50:
		var g = GameSession.new(seed_id)
		for t in 20:
			quiet(g)
			check(g.advance().is_empty() and GameSession.valid_state(g.state),"Invalid island state")
			if g.state.has("sea"):
				if g.state.sea.dispute and g.state.turn<20:
					for choice in sea.DEALS:
						var orders = IslandChronicle.quiet_orders(g.state)
						orders.append(g.proposed_plan({"type":"islands","choice":choice}).back())
						if g.plan_error(orders): continue
						var result = Simulation.step(g.state,orders,false)
						check(result.ok and GameSession.valid_state(result.state),"Invalid deal in world "+str(seed_id))
						var x = result.state.sea
						var sent = 0
						for delivery in x.routes:
							sent += delivery.units
							check(choice!="split" or delivery.units<=2,"Oversized share")
						check(sent<=(8 if choice=="mediate" else 4),"Ship capacity exceeded")
						check(sent==0 or x.stock>=8,"Rada lost her reserve")
						settlements += 1
				for r in g.state.sea.routes:
					if r.cost==0: helped += 1
		check(GameSession.from_transfer(g.transfer_code())!=null,"Lost final harvest after loading")
	check(helped>0,"No autonomous gifts")
	check(settlements>0,"No viable dispute options")
	print("ARCHIPELAGO: 50 worlds, free shipments ",helped,", settlements ",settlements)

func shared_builds():
	var j = Simulation.Joint
	for key in j.ITEMS:
		var g = opening(42)
		var cmd = {"type":"joint","choice":key}
		var item = j.ITEMS[key]
		quiet(g)
		var before = g.state.duplicate(true)
		check(g.queue_command(cmd)=="","Joint order rejected "+key)
		var planned = g.preview()
		check(before==g.state and before.treasury-planned.treasury==item.cost[0],"Bad share")
		for i in 3:
			check(j.partners(before)[i].cash-j.partners(planned)[i].cash==item.cost[i+1],"Free rider")
		check(g.queue_command(cmd)!="","Paid twice")
		var forecast = g.forecast()
		check(g.advance()=="" and forecast.planned.report==g.state.report and g.state.joint[key]==1,"Build mismatch")
		balance(g,before)
		g = GameSession.from_transfer(g.transfer_code())
		check(g!=null,"Lost shared build")
		if g==null: continue
		quiet(g)
		check(g.advance()=="" and g.state.joint[key]==0,"Did not open")
		check(g.queue_command(cmd)!="","Rebuilt")
		quiet(g)
		before = g.state.duplicate(true)
		var control = before.duplicate(true)
		control.erase("joint")
		var expected_cash = Simulation.Neighbours.outlook(before,"academy").rows[0].cash
		var other = Simulation.step(control,g.queued).state
		check(g.advance()=="","No returns")
		check(g.state.neighbours.academy.cash==expected_cash,"Island forecast missed income")
		balance(g,before)
		for i in 3:
			check(j.partners(g.state)[i].cash-j.partners(other)[i].cash==item.gain[i+1],"Wrong island earnings")
		match key:
			"bridge": check(g.state.report.imports.food==other.report.imports.food+4,"No food")
			"grid": check(g.state.report.produced.energy==other.report.produced.energy+10,"No power")
			"college": check(g.state.regions[1].education==other.regions[1].education+2,"No lessons")
			"port": check(g.state.external==other.external-8,"No visitors")
		g.state.treasury = 120
		g.state.security.army = 36
		quiet(g)
		check(g.queue_command({"type":"security","action":"campaign","partner":"harbor"})=="","Campaign rejected")
		control = g.state.duplicate(true)
		control.erase("joint")
		var at_war = Simulation.step(control,g.queued).state
		check(g.advance()=="" and g.state.security.war and j.gain(g.state,key)==0,"War benefit")
		check(g.state.neighbours==at_war.neighbours and g.state.sea.cash==at_war.sea.cash,"Neighbours earned during war")
		check(g.state.stocks==at_war.stocks and g.state.firms==at_war.firms and g.state.regions==at_war.regions,"Project active during war")
		quiet(g)
		check(g.queue_command({"type":"security","action":"ceasefire"})=="","Peace rejected")
		check(g.advance()=="" and j.gain(g.state,key)==item.gain[0],"Did not resume")
	var paused = opening(42)
	paused.state.treasury = 160
	paused.state.security.army = 36
	quiet(paused)
	var bridge = {"type":"joint","choice":"bridge"}
	var attack = {"type":"security","action":"campaign","partner":"harbor"}
	check(paused.queue_command(bridge)=="" and paused.queue_command(attack)!="","Attack with new joint order")
	check(paused.advance()=="","Build did not start")
	quiet(paused)
	check(paused.queue_command(attack)=="" and paused.advance()=="" and paused.state.joint.bridge==1,"War did not pause construction")
	quiet(paused)
	check(paused.queue_command({"type":"security","action":"ceasefire"})=="" and paused.advance()=="" and paused.state.joint.bridge==0 and paused.state.report.command_spending==0,"Peace charged twice")
	var poor = opening(42).state
	poor.sea.cash = 29
	var copy = poor.duplicate(true)
	check(j.plan(poor,{"choice":"bridge"})!="" and poor==copy,"Partial payment")
	poor.joint = {"bridge":2}
	check(not GameSession.valid_state(poor),"Broken joint save")

func two_shores():
	for partner in ["academy","harbor"]:
		var g = opening(42)
		g.state.treasury = 170
		g.state.security.army = 36
		var good = "equipment" if partner=="academy" else "food"
		g.state.stocks[good] = 200
		quiet(g)
		check(g.queue_command({"type":"contract","partner":partner,"value":good})=="","Order before war")
		check(g.advance()=="","Order failed")
		quiet(g)
		check(g.queue_command({"type":"security","action":"campaign","partner":partner})=="","No campaign")
		check(g.advance()=="" and g.state.crossing.key==good and not g.state.crossing.peace,"Wrong missed order")
		var saved = GameSession.from_transfer(g.transfer_code())
		check(saved!=null and saved.state.crossing==g.state.crossing,"Lost war memory")
		quiet(g)
		check(g.queue_command({"type":"security","action":"ceasefire"})=="","No peace")
		check(g.advance()=="" and g.state.crossing.peace==13 and not g.state.crossing.back,"Invented shipment at peace")
		quiet(g)
		g.state.security.erase("ties")
		g.state.security.relations = 70
		g.state.stocks[good] = 200
		check(g.queue_command({"type":"contract","partner":partner,"value":good})=="","Cannot resume")
		check(g.advance()=="" and g.state.crossing.back==14,"Full cargo did not reunite")
		var invalid = g.state.duplicate(true)
		invalid.crossing.back = 1
		check(not GameSession.valid_state(invalid),"Impossible reunion")
		var auto = opening(42)
		auto.state.treasury = 200
		auto.state.security.army = 36
		auto.state.joint = {"port":0,"college":0}
		auto.queue_command({"type":"security","action":"campaign","partner":partner})
		for i in 4:
			quiet(auto)
			check(auto.advance()=="","War step")
		check(auto.state.crossing.peace==14 and not auto.state.crossing.back,"Early automatic recovery")
		quiet(auto)
		check(auto.advance()=="" and auto.state.crossing.back==15,"Automatic peace lost")
		check(auto.state.crossing.key==("port" if partner=="harbor" else "college"),"Wrong project")

func initiatives():
	var rules = Simulation.Ideas
	var young = opening(42,6)
	check(rules.current(young.state)=="","Early ideas")
	for key in rules.IDS:
		var g = opening(42)
		g.state.treasury = 120
		g.state.stocks.food = 140
		g.state.regions[1].built.school = 1
		var i = rules.IDS.find(key)
		var id = Simulation.Crossing.partner(key)
		var no = {"type":"initiative","key":key,"support":false}
		var yes = {"type":"initiative","key":key,"support":true}
		quiet(g)
		var before = g.state.duplicate(true)
		var baseline = Simulation.step(before,g.queued).state
		var refused = Simulation.step(before,g.proposed_plan(no)).state
		check(refused.treasury==baseline.treasury and refused.neighbours==baseline.neighbours and refused.stocks==baseline.stocks,"Decline changed economy")
		check(not refused.ideas[key].support and not rules.reason(refused,key),"Decline forgotten")
		check(g.queue_command(yes)=="","Proposal rejected")
		check(g.queue_command(no)!="","Answered twice")
		check(g.state==before and g.preview().treasury==before.treasury-rules.COST[i],"Wrong preview")
		var result = g.forecast()
		check(g.advance()=="" and result.planned.report==g.state.report,"Forecast mismatch")
		balance(g,before)
		check(g.state.ideas[key].support and not rules.reason(g.state,key),"Idea repeated")
		check(Simulation.Security.relation(g.state,id)==Simulation.Security.relation(baseline,id)+5,"Wrong trust")
		if i==0: check(g.state.neighbours.harbor.received==baseline.neighbours.harbor.received+6,"Apples lost")
		else: check(g.state.neighbours[id].cash==baseline.neighbours[id].cash+6,"Partner share lost")
		if i==1: check(g.state.regions[1].education==baseline.regions[1].education+3,"No teaching")
		var copy = GameSession.from_transfer(g.transfer_code())
		check(copy!=null and copy.state.ideas==g.state.ideas,"Lost answer")
		var invalid = g.state.duplicate(true)
		invalid.ideas[key].turn += 1
		check(not GameSession.valid_state(invalid),"Future answer")
	var tie = opening(42)
	tie.state.security.army = 36
	tie.state.treasury = 120
	quiet(tie)
	var trip = {"type":"security","action":"campaign","partner":"academy"}
	var apples = {"type":"initiative","key":"food","support":true}
	check(tie.queue_command(apples)=="" and tie.queue_command(trip)!="","Attack after gift")
	tie.queued.clear()
	quiet(tie)
	check(tie.queue_command(trip)=="" and tie.queue_command(apples)!="","Gift during war")
	check(tie.advance()=="" and rules.current(tie.state)=="","Proposal during war")
	quiet(tie)
	check(tie.queue_command({"type":"security","action":"ceasefire"})=="" and tie.advance()=="","Truce")
	check(rules.current(tie.state)=="college" and rules.reason(tie.state,"college")=="peace","Missing postwar initiative")
	quiet(tie)
	tie.state.regions[1].education = 99
	check(tie.queue_command({"type":"initiative","key":"college","support":true})=="" and tie.advance()=="","No postwar exchange")
	check(tie.state.ideas.college.gain==1 and not tie.state.crossing.back,"Exchange replaced missing shipment")
	var scarce = opening(42)
	scarce.state.stocks.food = 5
	var saved = scarce.state.duplicate(true)
	check(scarce.queue_command({"type":"initiative","key":"food","support":true})!="" and scarce.state==saved,"Negative food")
	check(scarce.queue_command({"type":"initiative","key":"food","support":false})=="","Cannot decline")

static func prepare_business(i,upgrade=true,seed_id=42):
	var g = opening(seed_id)
	if i!=0 and g.queue_command({"type":"islands","choice":"academy"})!="": return null
	var v = Simulation.Ideas.Ventures
	var sequence = [Simulation.Ideas.IDS[i],v.PAIRS[i][1],"","",v.PAIRS[i][0],v.BOOST[i] if upgrade else "","",""]
	for key in sequence:
		quiet(g)
		if key and g.queue_command({"type":"initiative","key":key,"support":true})!="": return null
		if g.advance()!="": return null
	return g

func enterprise_life():
	var v = Simulation.Ideas.Ventures
	for i in 3:
		var g = prepare_business(i)
		var key = v.IDS[i]
		quiet(g)
		check(g.queue_command({"type":"borrow","amount":150})=="","Loan blocked")
		check(g.queue_command({"type":"security","action":"recruit"})=="","Recruit blocked")
		g.queue_command({"type":"initiative","key":key,"support":true})
		check(v.scene(g.preview(),i).is_empty(),"Plan opened the building")
		check(g.advance()=="" and not v.scene(g.state,i).grown,"Premature bonus")
		quiet(g)
		check(g.queue_command({"type":"security","action":"recruit"})=="","Recruit blocked")
		g.queue_command({"type":"island_goal","value":"trade"})
		check(g.advance()=="" and v.scene(g.state,i).grown,"Missing expansion")
		for action in ["campaign","ceasefire"]:
			quiet(g)
			if IslandChapter.needs_choice(g.state): g.queue_command({"type":"chapter_choice","choice":"pass"})
			check(g.queue_command({"type":"security","action":action})=="","Blocked security order")
			var peaceful = action=="ceasefire"
			check(v.scene(g.state,i).paused==peaceful,"Preview changed map")
			check(g.advance()=="","Security turn blocked")
			var scene = v.scene(g.state,i)
			check(scene.paused!=peaceful and scene.reopened==peaceful and scene.grown,"Wrong enterprise status")
			var restored = GameSession.from_transfer(g.transfer_code())
			check(restored!=null and v.scene(restored.state,i)==scene,"Map status lost")
			if not peaceful:
				var auto_end = g.state.duplicate(true)
				auto_end.security.elapsed = 3
				var next = Simulation.step(auto_end,IslandChronicle.quiet_orders(auto_end)).state
				check(not next.security.war and v.scene(next,i).paused,"False income on last campaign turn")
			if i!=1: check(g.state.report.ledger.any(func(x):return x.reason=="sales:"+key)==peaceful,"Map disagrees with sales")
			check(not g.state.report.ledger.any(func(x):return x.reason=="launch:"+key),"Restart charged twice")

func businesses():
	var v = Simulation.Ideas.Ventures
	for i in 3:
		for upgrade in [true,false]:
			var g = prepare_business(i,upgrade)
			check(g!=null,"Cannot reach business")
			if not g: continue
			var key = v.IDS[i]
			var order = {"type":"initiative","key":key,"support":true}
			var partner = v.PARTNER[i]
			for cause in v.PAIRS[i]:
				var missing = g.state.duplicate(true)
				missing.ideas[cause].support = false
				check(not v.available(missing,i),"Unused branch unlocked business")
			quiet(g)
			var before = g.state.duplicate(true)
			g.state.treasury = 7
			check(g.queue_command(order)!="","Overspent")
			g.state.treasury = before.treasury
			check(g.queue_command(order)=="" and g.state==before,"Business preview changed history")
			check(g.queue_command(order)!="","Duplicate launch")
			var predicted = Simulation.Neighbours.outlook(g.preview(),partner).rows
			for turn in [19,20]:
				quiet(g)
				before = g.state.duplicate(true)
				var plain = before.duplicate(true)
				plain.erase("ventures")
				var other = Simulation.step(plain,g.queued.filter(func(c):return c.type!="initiative")).state
				var forecast = g.forecast()
				check(g.advance()=="" and forecast.planned.report==g.state.report,"Diverging business forecast")
				balance(g,before)
				var amount = 8 if turn==20 and upgrade else 5
				check(g.state.neighbours[partner].cash==other.neighbours[partner].cash+amount-2,"Partner payment wrong")
				check(g.state.neighbours[partner].cash==predicted[turn-19].cash,"Business outlook mismatch")
				if i==1: check(g.state.report.produced.food==other.report.produced.food+amount,"Missing orchard food")
				else: check(g.state.report.ledger.any(func(x):return x.reason=="sales:"+key and x.amount==amount),"Missing income")
				check(g.state.report.ledger.any(func(x):return x.reason=="launch:"+key)==(turn==19),"Repeated setup fee")
				if turn==19:
					check(g.state.report.map_changes.any(func(x):return x.id=="venture:"+key),"No map cue")
					var broken = g.state.duplicate(true)
					broken.ventures[key] = 17
					check(not Simulation.Ideas.valid(broken),"Retroactive launch")
					var copy = GameSession.from_transfer(g.transfer_code())
					check(copy!=null and copy.state.ventures==g.state.ventures,"Lost launch")
					if copy: g = copy
					check(g.queue_command(order)!="","Repeated launch")
					g.state.security.war = true
					check(v.pay(g.state,i)==0,"Wartime trade")
					g.state.security.war = false
					check(v.pay(g.state,i)==(8 if upgrade else 5),"Trade failed to resume")

func chains():
	var ideas = Simulation.Ideas
	for i in 3:
		var parent = ideas.IDS[i]
		var child = ideas.NEXT[i]
		for support in [true,false]:
			var g = opening(42)
			g.state.treasury = 240
			g.state.stocks.food = 140
			g.state.regions[1].built.school = 1
			var order = {"type":"initiative","key":child,"support":support}
			quiet(g)
			check(g.queue_command(order)!="","Skipped parent")
			check(g.queue_command({"type":"initiative","key":parent,"support":true})=="","Blocked parent")
			for n in 4:
				quiet(g)
				check(g.advance()=="","Parent stalled")
				if n<3: check(not ideas.reason(g.state,child),"Early unlock")
			var copy = GameSession.from_transfer(g.transfer_code())
			check(copy!=null and ideas.reason(copy.state,child)==parent,"Lost unlock")
			if copy==null: continue
			g = copy
			g.state.security.war = true
			check(not ideas.reason(g.state,child),"Wartime unlock")
			g.state.security.war = false
			quiet(g)
			check(g.queue_command(order)=="" and g.advance()=="","Blocked sequel")
			if not g.state.ideas.has(child): continue
			check(g.queue_command(order)!="","Repeat choice")
			var invalid = g.state.duplicate(true)
			invalid.ideas[parent].support = false
			check(not ideas.valid(invalid),"Refusal unlocked sequel")
			var partner = Simulation.Crossing.partner(parent)
			var expected = Simulation.Neighbours.outlook(g.state,partner).rows[2]
			for n in 3:
				quiet(g)
				var forecast = g.forecast()
				var commands = g.queued.duplicate(true)
				var before = g.state.duplicate(true)
				check(g.advance()=="" and forecast.planned.report==g.state.report,"Forecast mismatch")
				balance(g,before)
				if n==2:
					before.ideas.erase(child)
					var control = Simulation.step(before,commands).state
					check(g.state.neighbours[partner].harvest==expected.harvest and g.state.neighbours[partner].cash==expected.cash,"Sequel outlook diverged")
					if support and i==1: check(g.state.regions[0].farm==control.regions[0].farm+4,"No irrigation")
					if support and i==2: check(g.state.firms==control.firms+14,"No stall income")
					if not support: check(g.state.neighbours==control.neighbours,"Decline penalty")
					elif i==0: check(g.state.neighbours.harbor.harvest==control.neighbours.harbor.harvest+8,"Missing fruit")
					else: check(g.state.neighbours[partner].cash==control.neighbours[partner].cash+8,"Missing sales")
			check(g.state.ideas[child].result==18 and GameSession.from_transfer(g.transfer_code())!=null,"Lost chain history")

func after_ideas():
	for key in Simulation.Ideas.IDS:
		for support in [true,false]:
			var g = opening(42)
			g.state.treasury = 170
			g.state.stocks.food = 140
			g.state.regions[1].built.school = 1
			quiet(g)
			check(g.queue_command({"type":"initiative","key":key,"support":support})=="" and g.advance()=="","Cannot start story")
			for n in [3,2,1]:
				check(g.state.ideas[key].left==n and not g.state.ideas[key].has("result"),"Bad clock")
				quiet(g)
				if n>1: check(g.advance()=="","Story interrupted")
			var copy = GameSession.from_transfer(g.transfer_code())
			check(copy!=null and copy.state.ideas==g.state.ideas,"Clock lost on transfer")
			if copy==null: continue
			g = copy
			var before = g.state.duplicate(true)
			var control = before.duplicate(true)
			control.erase("ideas")
			var other = Simulation.step(control,g.queued).state
			var prediction = g.forecast()
			check(g.advance()=="" and g.state.ideas[key].result==14,"Missing result")
			check(prediction.planned.ideas==g.state.ideas and prediction.planned.report==g.state.report,"Forecast diverged")
			check(g.state.report.map_changes.any(func(c):return c.id=="initiative_result:"+key),"No map marker")
			balance(g,before)
			if not support:
				check(not Simulation.Ideas.reason(g.state,Simulation.Ideas.NEXT[Simulation.Ideas.IDS.find(key)]),"Refusal created opportunity")
				check(g.state.stocks==other.stocks and g.state.neighbours==other.neighbours and g.state.firms==other.firms,"Refusal penalty")
			elif key=="food":
				check(g.state.report.produced.food==other.report.produced.food+4 and g.state.neighbours.harbor.harvest==other.neighbours.harbor.harvest+4,"No dried fruit")
			elif key=="college":
				check(g.state.regions[0].farm==other.regions[0].farm+6 and g.state.neighbours.academy.cash==other.neighbours.academy.cash+6,"No pump")
			else:
				check(g.state.external==other.external-8 and g.state.neighbours.harbor.cash==other.neighbours.harbor.cash+6,"Shop revenue")
			var invalid = g.state.duplicate(true)
			invalid.ideas[key].result = 12
			check(not GameSession.valid_state(invalid),"Impossible story date")
			quiet(g)
			check(g.advance()=="" and g.state.ideas[key].result==14 and not g.state.report.map_changes.any(func(c):return c.id=="initiative_result:"+key),"Duplicate reward")
	var paused = opening(42)
	paused.state.treasury = 200
	paused.state.security.army = 36
	paused.state.stocks.food = 140
	quiet(paused)
	paused.queue_command({"type":"initiative","key":"food","support":true})
	paused.advance()
	paused.state.ideas.food.erase("left")
	check(GameSession.valid_state(paused.state),"Old 0.64 record")
	for i in 5:
		quiet(paused)
		if i==1: paused.queue_command({"type":"security","action":"campaign","partner":"harbor"})
		if i==3: paused.queue_command({"type":"security","action":"ceasefire"})
		check(paused.advance()=="","Delayed story failed")
	check(paused.state.ideas.food.get("result")==16,"War counted as peace")

func characters():
	var g = opening(42,11)
	quiet(g)
	g.state.stocks.equipment = 40
	var copy = g.state.duplicate(true)
	check(g.queue_command({"type":"islands","choice":"school_first"})=="","Cannot prioritise Theo")
	check(g.queue_command({"type":"contract","partner":"academy","value":"equipment"})=="","Cannot send machines")
	var forecast = g.forecast()
	check(forecast.ok and g.state==copy,"Personality preview mutated state")
	check(g.advance()=="" and forecast.planned.report.voices==g.state.report.voices,"Different voices after settlement")
	var report = g.state.report
	check(report.voices==[{"key":"school_first","changes":[-4,5,-2]},{"key":"academy_ok","changes":[2,5,0]}],"Decisions merged")
	check(report.relation_changes.harbor==-2 and report.relation_changes.academy==10 and g.state.sea.bond==copy.sea.bond-2,"Reactions not applied")
	check(GameSession.from_transfer(g.transfer_code())!=null,"Lost voices in save")
	var fake = g.state.duplicate(true)
	fake.report.voices[0].changes[0] = 4
	check(not GameSession.valid_state(fake),"Invalid reaction accepted")
	var capped = copy.duplicate(true)
	capped.security.ties = {"harbor":99,"academy":100}
	capped.sea.bond = 98
	check(Simulation.Characters.apply(capped,"gift_academy")==[1,0,2],"Reaction over cap")
	for key in Simulation.Characters.RULES:
		var s = copy.duplicate(true)
		s.sea.bond = 60
		s.security.ties = {"harbor":60,"academy":60}
		check(Simulation.Characters.apply(s,key)==Simulation.Characters.RULES[key],"Bad reaction "+key)
	var war = opening(42,11)
	quiet(war)
	war.state.security.army = 24
	war.state.treasury = 200
	var bond = war.state.sea.bond
	check(war.queue_command({"type":"security","action":"campaign","partner":"academy"})=="" and war.advance()=="","Campaign unavailable")
	check(war.state.sea.bond==bond-12 and war.state.report.voices[0].changes[2]==-12,"Double war penalty")
	quiet(war)
	check(war.queue_command({"type":"security","action":"ceasefire"})=="" and war.advance()=="" and war.state.sea.bond==bond-9,"Peace not recognised")

func port_ties():
	var ties = Simulation.Sea.Ties
	var g = opening(42,11)
	quiet(g)
	var legacy = g.state.duplicate(true)
	legacy.sea.erase("stories")
	legacy.sea.erase("ties")
	check(GameSession.valid_state(legacy) and ties.score(legacy.sea,0)==50,"Legacy ports")
	check(ties.record(g.state.sea,2).why=="fight","Missing ship dispute")
	for i in 2:
		var plan = GameSession.from_transfer(g.transfer_code())
		var priority = "school_first" if i==0 else "coast_first"
		check(plan.queue_command({"type":"islands","choice":priority})=="" and plan.advance()=="","Priority failed")
		var x = plan.state.sea
		check(ties.score(x,i)==38 and ties.score(x,1-i)==55 and x.peace==35,"Relations confused")
		check(ties.record(x,i).why=="snub","No reason for rift")
		quiet(plan)
		var wait = GameSession.from_transfer(plan.transfer_code())
		var offer = {"type":"islands","choice":ties.SUPPORT[i]}
		var shortage_case = GameSession.from_transfer(plan.transfer_code())
		shortage_case.state.sea.stock = 0
		shortage_case.state.sea.mill = false
		check(shortage_case.queue_command(offer)=="" and shortage_case.advance()=="","Mediation during shortage failed")
		check(not shortage_case.state.sea.routes and ties.score(shortage_case.state.sea,i)==50,"Mediation created grain")
		check(plan.queue_command(offer)=="" and plan.queue_command(offer)=="","Support failed")
		check(plan.preview().treasury==plan.state.treasury-8 and ties.score(plan.state.sea,i)==38,"Preview changed real ties")
		var expected = plan.forecast()
		var saved = GameSession.from_transfer(plan.transfer_code())
		check(saved!=null and saved.advance()=="" and expected.planned.sea==saved.state.sea,"Mediation replay")
		check(ties.score(saved.state.sea,i)==50 and saved.state.report.command_spending==8,"Double cost")
		check(not saved.queue_command(offer).is_empty(),"Repeated grant")
		check(wait.advance()=="" and ties.record(wait.state.sea,i).why=="pause","No natural peace")
		check(wait.state.sea.routes.all(func(r):return r.to!=Simulation.Sea.PORTS[i]),"Trade during pause")
		var broken = saved.state.duplicate(true)
		broken.sea.stories[i].turn += 1
		check(not GameSession.valid_state(broken),"Future cause accepted")
	var rows = {"harbor":{"stock":8,"cash":28},"academy":{"stock":16,"cash":40}}
	var ports = Simulation.Sea.initial()
	ties.change(ports,0,10,"share",10)
	var funds = ports.cash+rows.harbor.cash
	Simulation.Sea.sail(ports,rows,42,11)
	check(ports.routes.size()==1 and ports.routes[0].cost==4 and ports.cash+rows.harbor.cash==funds,"Friend price or accounting")
	var poor = Simulation.Sea.initial()
	for t in range(10,13): Simulation.Sea.sail(poor,rows,42,t)
	check(ties.score(poor,0)==35 and ties.record(poor,0).why=="unpaid","No autonomous rift")
	Simulation.Sea.sail(poor,rows,42,13)
	check(ties.score(poor,0)>=40 and ties.record(poor,0).why=="pause","No reconciliation")

func leagues():
	var rules = Simulation.Leagues
	var auto = opening(41,11)
	check(rules.find(auto.state.sea,2).get("active",false),"Ports failed to start their own shipyard")
	var g = opening(42,11)
	quiet(g)
	g.queue_command({"type":"islands","choice":"split"})
	g.advance()
	check(rules.invited(g.state,0) and not rules.invited(g.state,1),"Different votes expected")
	var no = {"type":"league","choice":"tools"}
	var yes = {"type":"league","choice":"grain"}
	check(g.queue_command(no)!="","Joined without invitation")
	quiet(g)
	var control = GameSession.from_transfer(g.transfer_code())
	check(g.queue_command(yes)=="" and g.queue_command(yes)!="","Repeated fee")
	check(g.queue_command({"type":"security","action":"campaign","partner":"harbor"})!="","War while joining")
	var forecast = g.forecast().planned
	var saved = GameSession.from_transfer(g.transfer_code())
	check(saved!=null and saved.preview()==g.preview(),"Lost queued membership")
	var before = g.state.duplicate(true)
	check(control.advance()=="" and g.advance()=="","Settlement failed")
	balance(g,before)
	check(g.state.sea==forecast.sea and g.state.stocks==forecast.stocks,"Wrong league forecast")
	check(g.state.report.command_spending==12 and g.state.stocks.food==control.state.stocks.food+3,"Wrong fee or reward")
	var members = Simulation.Joint.partners(g.state)
	var others = Simulation.Joint.partners(control.state)
	for i in 3:
		check(members[i].cash-others[i].cash==rules.EXTRA[0][i],"Island payout mismatch")
	check(GameSession.from_transfer(g.transfer_code())!=null,"Lost active membership")
	var bad = g.state.duplicate(true)
	bad.sea.leagues.grain.joined = bad.turn+1
	check(not GameSession.valid_state(bad),"Future membership accepted")
	var x = g.state.sea.duplicate(true)
	var rows = g.state.neighbours.duplicate(true)
	var cash = x.cash
	check(rules.settle(x,rows,13,false).is_empty() and x.cash==cash+2,"War must only suspend our business")
	x.ties[0] = 45
	rules.settle(x,rows,14,false)
	check(rules.settle(x,rows,15,true).is_empty(),"Cold route traded")
	x.ties[0] = 60
	rules.settle(x,rows,16,true)
	check(rules.settle(x,rows,17,true).get("food")==3,"Failed to resume")
	for i in [1,2]:
		var country = g.state.duplicate(true)
		country.regions[1].built.school = 1
		country.sea.peace = 70
		country.sea.dispute = 0
		rules.settle(country.sea,country.neighbours,13,true)
		country.turn = 14
		check(rules.plan(country,{"choice":rules.KEYS[i]})=="","Qualified applicant blocked")
		var goods = rules.settle(country.sea,country.neighbours,14,true)
		check(goods.get(rules.GOODS[i])==rules.CARGO[i],"Wrong product")

func league_projects():
	var rules = Simulation.Leagues
	var g = opening(42,11)
	quiet(g)
	g.queue_command({"type":"islands","choice":"split"})
	g.advance()
	quiet(g)
	g.queue_command({"type":"league","choice":"grain"})
	g.advance()
	var cmd = {"type":"league_build","choice":"grain"}
	check(g.queue_command(cmd)!="","Too early to build")
	# Older saves know the join date but cannot prove completed shipments.
	var legacy = g.state.duplicate(true)
	legacy.sea.leagues.grain.erase("runs")
	check(GameSession.valid_state(legacy),"Rejected 0.74 membership")
	rules.settle(legacy.sea,legacy.neighbours,legacy.turn,true)
	check(not rules.proposed(legacy.sea.leagues.grain),"Invented past cargo")
	rules.settle(legacy.sea,legacy.neighbours,legacy.turn+1,false)
	check(not rules.proposed(legacy.sea.leagues.grain),"War counted as a delivery")
	rules.settle(legacy.sea,legacy.neighbours,legacy.turn+2,true)
	check(rules.proposed(legacy.sea.leagues.grain),"Old membership cannot grow")
	legacy.turn = Simulation.turn_limit(legacy)-1
	check(not rules.offered(legacy,legacy.sea.leagues.grain) and rules.upgrade(legacy,cmd)!="","Offered too late")
	quiet(g)
	g.advance()
	quiet(g)
	var before = g.state.duplicate(true)
	var control = GameSession.from_transfer(g.transfer_code())
	check(g.queue_command(cmd)=="" and g.queue_command(cmd)!="","Project not unique")
	check(g.queue_command({"type":"security","action":"campaign","partner":"harbor"})!="","War while funding")
	check(g.state==before and g.preview().treasury==before.treasury-8,"Plan charged before turn")
	var saved = GameSession.from_transfer(g.transfer_code())
	check(saved!=null and saved.preview()==g.preview(),"Lost project plan")
	var future = g.forecast().planned
	check(control.advance()=="" and g.advance()=="","Cannot build granary")
	check(g.state.sea==future.sea and g.state.report.command_spending==8,"Construction forecast mismatch")
	balance(g,before)
	check(g.state.report.league_cargo.food==3,"Early harvest")
	for who in 3:
		check(Simulation.Joint.partners(g.state)[who].cash==Simulation.Joint.partners(control.state)[who].cash-1,"Wrong co-investment")
	check(g.queue_command(cmd)!="","Duplicate work")
	quiet(g)
	future = g.forecast().planned
	g.advance()
	check(g.state.report.league_cargo.food==5 and g.state.stocks==future.stocks,"Wrong granary output")
	check(GameSession.from_transfer(g.transfer_code())!=null,"Lost upgraded league")
	for i in 3:
		var s = before.duplicate(true)
		s.sea.leagues = {rules.KEYS[i]:{"active":true,"since":11,"joined":12,"runs":2}}
		s.sea.dispute = 0
		s.sea.peace = 55
		s.sea.ties = [55,55]
		s.treasury = 0
		var project = {"choice":rules.KEYS[i]}
		check(rules.upgrade(s,project)!="","Free upgrade")
		s.treasury = 20
		check(rules.upgrade(s,project)=="" and s.treasury==20-rules.BUILD[i],"Wrong project fee")
		var rows = s.neighbours
		var x = s.sea
		rules.settle(x,rows,s.turn,true)
		check(rules.settle(x,rows,s.turn+1,false).is_empty(),"Cargo during war")
		var prior = Simulation.Joint.partners(s).duplicate(true)
		var cargo = rules.settle(x,rows,s.turn+2,true)
		check(cargo[rules.GOODS[i]]==rules.CARGO[i]+rules.BONUS[i],"No restart")
		for who in 3:
			var income = int(who in rules.PAIRS[i])+rules.EXTRA[i][who]+rules.WAGES[i][who]
			check(Simulation.Joint.partners(s)[who].cash-prior[who].cash==income,"Wrong project wages")
		x.leagues[rules.KEYS[i]].runs = 1
		check(not rules.valid(x,s.turn+3),"Built without experience")

static func festival_world():
	var g = opening(1,2)
	quiet(g)
	g.queue_command({"type":"project","region":1,"project":"school"})
	while g.state.turn<16:
		quiet(g)
		if g.state.turn==6: preload("res://core/fair_routes.gd").apply(g,"families")
		if g.state.has("sea"):
			if g.state.sea.dispute: g.queue_command({"type":"islands","choice":"split"})
			for i in 3:
				var s = g.preview()
				var key = Simulation.Leagues.KEYS[i]
				if Simulation.Leagues.invited(s,i): g.queue_command({"type":"league","choice":key})
				if Simulation.Leagues.offered(s,Simulation.Leagues.find(s.sea,i)):
					g.queue_command({"type":"league_build","choice":key})
		if g.advance()!="": return null
	return g

func generation():
	var g = festival_world()
	check(g!=null and g.state.report.get("miracle")==3,"Missing archipelago festival")
	var copy = g.state.duplicate(true)
	var payments = copy.report.ledger.filter(func(e): return e.reason=="archipelago_festival")
	check(payments.size()==1 and payments[0].from=="external" and payments[0].to=="firms" and payments[0].amount==6,"Wrong gross festival revenue")
	for routes in [2,3]:
		var town = copy.duplicate(true)
		if routes==2: town.sea.leagues.erase("shipyard")
		var partners = Simulation.Joint.partners(town)
		var coins = partners.map(func(p): return p.cash)
		Simulation.Leagues.settle(town.sea,town.neighbours,town.turn,true)
		for who in 3:
			var income = routes
			for i in routes:
				income += int(who in Simulation.Leagues.PAIRS[i])+Simulation.Leagues.EXTRA[i][who]+Simulation.Leagues.WAGES[i][who]
			check(partners[who].cash-coins[who]==income,"Partner bonus absent or counted twice")
	for i in 3:
		var result = IslandPeople.career(g.state,i)
		check(result.status=="together" and result.built>0,"No homecoming")
	check(g.state==copy and GameSession.from_transfer(g.transfer_code())!=null,"Future changed the save")
	check(Simulation.Leagues.festival({"food":5,"equipment":1}).is_empty(),"Ordinary shipment counted")
	check(Simulation.Leagues.festival({"food":5,"materials":5})==[0,2],"Two routes missing")
	var without = copy.duplicate(true)
	without.sea.leagues.grain.erase("funded")
	without.sea.leagues.tools.erase("funded")
	without.sea.leagues.shipyard.erase("funded")
	without.report.erase("miracle")
	check(IslandPeople.career(without,1).status=="local" and IslandPeople.career(without,0).status=="away","Dream and training paths mixed")
	var previous = copy.duplicate(true)
	previous.report.erase("miracle")
	check(GameSession.valid_state(previous) and IslandPeople.career(previous,0).status=="regional","Assumed 0.75 festival")
	for skip in 3:
		var state = copy.duplicate(true)
		var routes = state.report.league_cargo
		routes.erase(Simulation.Leagues.GOODS[skip])
		var names = ["Морской университет","Тур по островам","Выставка изобретений"]
		check(preload("res://ui/generation_panel.gd").festival_name(state)==names[skip],"Festival crossed routes")
	var cold = copy.duplicate(true)
	cold.security.war = true
	check(IslandPeople.career(cold,0).status=="waiting","War did not interrupt shipping")
	var poor = copy.duplicate(true)
	poor.report.miracle = 2
	check(not GameSession.valid_state(poor),"Impossible festival payout")
	quiet(g)
	var forecast = g.forecast().planned
	check(g.advance()=="" and g.state.neighbours==forecast.neighbours and g.state.firms==forecast.firms,"Festival forecast mismatch")
	balance(g,copy)

func succession():
	var H = Simulation.Heirs
	var g = opening(42,20)
	var original = g.serialized_game()
	var s = H.project(g.state)
	check(s.turn==100 and Simulation.turn_limit(s)==112 and g.serialized_game()==original,"Unstable handover")
	check(s==H.project(g.state) and H.project(s).is_empty(),"Repeated handover")
	check(s.heirs.before==H.stats(g.state) and s.heirs.after==H.stats(s),"Missing inheritance")
	check(H.amount(s.heirs,0)==16 and s.heirs.dream[0]==8,"Lost pie memory")
	var h = s.heirs
	check(h.before[0]+h.taxes+h.loans-h.bills-h.interest-h.benefits==h.after[0],"Unexplained transition spending")
	var plain = Simulation.step(s,IslandChronicle.quiet_orders(s))
	var first = plain.state
	check(first.heirs.away==[0,101,101],"Childhood dream should buy an extra turn at home")
	var second = Simulation.step(first,IslandChronicle.quiet_orders(first)).state
	check(second.heirs.away==[102,101,101],"Delayed offer missing")
	var third = Simulation.step(second,IslandChronicle.quiet_orders(second)).state
	for i in 3:
		var job = {"choice":H.KEYS[i]}
		var home = third.duplicate(true)
		var gain = H.local(home.heirs,i)+6
		check(H.preview(home,i)==gain and H.plan(home,job)=="" and H.amount(home.heirs,i)==gain,"Training not applied")
		check(H.plan(home,job)!="","Repeated training bonus")
		if i==1: check(home.regions[1].condition==third.regions[1].condition+gain,"Repair mismatch")
		if i==2: check(home.sea.bond==mini(100,third.sea.bond+gain),"New route trust mismatch")
	var early = first.duplicate(true)
	check(H.plan(early,{"choice":"tim","efficient":true})=="" and H.saving(early.heirs)==4 and H.crossing(early.heirs,102),"Early return")
	var late = third.duplicate(true)
	check(H.plan(late,{"choice":"tim","efficient":true})=="" and H.saving(late.heirs)==6,"Trained savings")
	var blocked = third.duplicate(true)
	blocked.security.war = true
	check(H.plan(blocked,{"choice":"asya"})!="","Return during war")
	blocked.security.war = false
	check(H.plan(blocked,{"choice":"asya"})=="","Return after peace")
	var cold = first.duplicate(true)
	cold.heirs.away = [0,0,0]
	cold.security.ties = {"academy":39,"harbor":40}
	H.finish(cold)
	check(cold.heirs.away==[0,0,101],"Host trust thresholds")
	cold.heirs.away[0]=101
	check(not H.valid(cold),"Impossible departure accepted")
	var legacy = s.duplicate(true)
	legacy.heirs.erase("away")
	var old = Simulation.step(legacy,IslandChronicle.quiet_orders(legacy)).state
	check(not old.heirs.has("away") and GameSession.valid_state(old),"Changed 0.77 save")
	var orders = IslandChronicle.quiet_orders(s)
	orders.append({"type":"heir","choice":"tim","efficient":true,"command_id":"tim","country":0,"turn":s.turn})
	var saving = Simulation.step(s,orders)
	check(plain.ok and saving.ok and plain.state.report.upkeep_due-saving.state.report.upkeep_due==4,"No savings")
	check(saving.state.regions[0].condition==plain.state.regions[0].condition,"Both choices granted")
	var altered = s.duplicate(true)
	altered.heirs.work[0] = 101
	check(not GameSession.valid_state(altered),"Future initiative accepted")
	g.state=s
	g.journal=IslandChronicle.initial(s)
	var baker={"type":"heir","choice":"asya"}
	var bridge={"type":"heir","choice":"tim"}
	var ferry={"type":"heir","choice":"yan"}
	for cmd in [baker,bridge,ferry]:
		quiet(g)
		var before = g.state.duplicate(true)
		check(g.queue_command(cmd)=="" and g.queue_command(bridge)!="","Simultaneous projects")
		var f = g.forecast().planned
		check(GameSession.from_transfer(g.transfer_code())!=null,"Lost plan")
		check(g.advance()=="" and g.state.stocks==f.stocks and g.state.heirs==f.heirs,"Inheritance forecast")
		balance(g,before)
		var r = g.state.report
		var extra = r.get("bakery",0)
		if cmd==baker: check(extra>0 and extra<=16,"No bakery help")
		var revenue = 0
		for e in r.ledger:
			if e.reason=="food_purchase": revenue+=e.amount
		check(revenue==(r.food_sold-extra-r.get("relief",{}).get("harbor",0))*2 and r.used.food>=r.food_sold,"Wrong free portion accounting")
		check(g.queue_command(cmd)!="","Repeated family project")
	for n in 9:
		quiet(g)
		check(g.advance()=="" and GameSession.valid_state(g.state),"Invalid successor")
	check(g.advance()!="" and GameSession.from_transfer(g.transfer_code())!=null,"Missing second ending")
	var strong = festival_world()
	while strong.state.turn<20:
		quiet(strong)
		if strong.advance()!="": break
	var other = H.project(strong.state)
	check(other.heirs.site==[15,15,14] and H.amount(other.heirs,1)==22,"Childhood and school should stack")
	check(GameSession.valid_state(other),"Festival inheritance invalid")
	check(Simulation.step(other,IslandChronicle.quiet_orders(other)).state.heirs.away==[0,0,0],"Local schools ignored")

func science():
	var H = Simulation.Heirs
	var S = Simulation.Science
	var g = opening(42,20)
	g.state = H.project(g.state)
	g.journal = IslandChronicle.initial(g.state)
	var invite = {"type":"invite","choice":"asya"}
	check(g.queue_command(invite)!="","Guest arrived before partner")
	for i in [1,0,2]:
		quiet(g)
		check(g.queue_command({"type":"heir","choice":H.KEYS[i]})=="" and g.advance()=="","Missing partner")
	var cold = g.state.duplicate(true)
	cold.sea.bond = 54
	cold.security.ties = {"academy":54,"harbor":40}
	check(S.error(cold,0)!="" and S.error(cold,1)!="" and S.error(cold,2)=="","Foreign training should lower threshold")
	cold.security.war = true
	check(S.error(cold,2)!="","War failed to block arrival")
	for i in 3:
		quiet(g)
		var before = g.state.duplicate(true)
		var cmd = {"type":"invite","choice":H.KEYS[i]}
		check(g.queue_command(cmd)=="","Invitation refused")
		check(g.queue_command({"type":"invite","choice":H.KEYS[(i+1)%3]})!="","Duplicate passage")
		check(GameSession.from_transfer(g.transfer_code())!=null,"Pending invite lost")
		var plan = g.forecast().planned
		check(g.advance()=="" and g.state.report.study==plan.report.study,"School forecast mismatch")
		check(g.state.report.study.lessons[i]==0 and g.state.report.study.extra[i]==0,"Worked on arrival")
		check(S.count(g.state)==i+1 and g.queue_command(cmd)!="","Repeated arrival")
		balance(g,before)
	quiet(g)
	var before = g.state.duplicate(true)
	check(g.advance()=="","Campus failed")
	var study = g.state.report.study
	check(study.center and study.lessons==[2,2,2] and study.extra==[3,2,2],"Incorrect lab outputs")
	check(g.state.report.map_changes.any(func(x):return x.id=="science:center"),"No center marker")
	balance(g,before)
	check(GameSession.from_transfer(g.transfer_code())!=null,"Lost science center")
	discoveries(g)
	var forged = g.state.duplicate(true)
	forged.heirs.welcome[0]=1
	check(not GameSession.valid_state(forged),"Forged invitation accepted")
	var war = g.state.duplicate(true)
	war.security.war = true
	var local = S.teach(war)
	check(not local.center and local.lessons==[1,1,1],"War must interrupt exchange only")
	var empty = {"food":0}
	S.improve(war,local,0,empty)
	check(empty.food==0,"Harvest without output")
	war.security.war = false
	check(S.teach(war).center,"Exchange failed to resume")

func research(start):
	var J = Simulation.Research
	var g = GameSession.from_transfer(start.transfer_code())
	for i in [1,0,2]:
		quiet(g)
		check(g.queue_command({"type":"discover","choice":J.D.KEYS[i],"mode":"gift"})=="" and g.advance()=="","Gift failed")
	for k in 2:
		quiet(g)
		var cmd = {"type":"research","choice":J.KEYS[k]}
		check(g.queue_command(cmd)!="","Missing partner")
		for i in ([1,0] if k==0 else [2]):
			check(g.queue_command({"type":"exchange","choice":J.D.KEYS[i],"price":0})=="","Exchange failed")
		var view = g.preview()
		view.security.war = true
		check(J.plan(view,cmd)!="","Research during war")
		view.security.war = false
		view.security.ties = {"academy":39,"harbor":88}
		check(J.plan(view,cmd)!="","Unwilling partner")
		var before = g.state.duplicate(true)
		var base = g.forecast().planned
		check(g.queue_command(cmd)=="" and g.queue_command(cmd)!="","Joint research or duplicate")
		check(GameSession.from_transfer(g.transfer_code())!=null,"Missing planned research")
		var forecast = g.forecast().planned
		check(g.advance()=="" and forecast.stocks==g.state.stocks,"Bad research forecast")
		var res = ["food","services"][k]
		check(g.state.report.produced[res]-base.report.produced[res]==J.YIELD[k],"Joint output")
		check(GameSession.from_transfer(g.transfer_code())!=null,"Research did not transfer")
		balance(g,before)
		var fake = g.state.duplicate(true)
		fake.heirs.research[J.KEYS[k]] -= 1
		check(not GameSession.valid_state(fake),"Experiment before delivery")

func grants(start):
	var G = Simulation.Grants
	var D = Simulation.Discoveries
	var g = GameSession.from_transfer(start.transfer_code())
	for i in [1,0,2]:
		quiet(g)
		check(g.queue_command({"type":"discover","choice":D.KEYS[i],"mode":"gift"})=="" and g.advance()=="","Gift for grant")
		var q = G.quote(g.state,1)
		check(q.amount==(8 if i==1 else 10),"Wrong reputation bonus")
		if i==1:
			var copy = g.state.duplicate(true)
			D.record(copy,1).mode = "license"
			check(G.quote(copy,1).amount==4,"Licensed terms")
			var paid = copy.duplicate(true)
			paid.treasury = 6
			paid._ledger = []
			var cmd = {"choice":"solar","tier":0,"price":6}
			check(G.plan(paid,cmd)=="" and paid.treasury==0 and paid._ledger.back().amount==6,"Paid grant share")
			paid.turn += 1
			paid.heirs.inventions.greenhouse = {"mode":"gift","turn":paid.turn}
			check(G.quote(paid,1).tier==0 and G.output(paid,1)==2,"Retroactive grant change")
			D.record(copy,1).mode = "keep"
			check(G.quote(copy,1).is_empty(),"No sample")
	for i in 3:
		var trial = GameSession.from_transfer(g.transfer_code())
		quiet(trial)
		var q = G.quote(trial.state,i)
		var cmd = {"type":"grant","choice":D.KEYS[i],"price":q.cost,"tier":1}
		var fake = trial.state.duplicate(true)
		D.partner(fake,i).cash = 26
		check(G.quote(fake,i).amount==2 and G.plan(fake,cmd)!="","Reserve and stale quote")
		fake.security.war = true
		check(G.blocked(fake,i)=="Сначала нужен мир.","Blocked science")
		var baseline = trial.forecast().planned
		var before = trial.state.duplicate(true)
		check(trial.queue_command(cmd)=="","Rejected offer "+str(i))
		var preview = trial.preview()
		check(D.partner(before,i).cash-D.partner(preview,i).cash==q.amount and before.treasury-preview.treasury==q.cost,"Shares")
		check(GameSession.from_transfer(trial.transfer_code())!=null,"Lost grant plan")
		var forecast = trial.forecast().planned
		check(trial.advance()=="" and forecast.stocks==trial.state.stocks,"Bad grant forecast")
		var good = ["food","energy","services"][i]
		check(trial.state.report.produced[good]-baseline.report.produced[good]==[4,4,2][i],"Grant yield "+good)
		check(trial.queue_command(cmd)!="" and GameSession.from_transfer(trial.transfer_code())!=null,"Grant paid twice or save lost")
		balance(trial,before)
		G.receipt(trial.state,i).paid += 1
		check(not GameSession.valid_state(trial.state),"Forged grant")

func crisis_checks(g):
	var C = preload("res://core/crisis_chapter.gd")
	var a = {"served":[6,10],"linked":true}
	var orders = [[2,2],[1,1],[2,1]]
	var r = C.replay(a,orders)
	check(r.stock==0 and r.outcome==[2,1] and r.days[1].need==[1,1],"Three-day delivery")
	check(C.alternative(a,orders).outcome==[1,2] and orders.back()==[2,1],"Changed last crate")
	check(C.replay(a,[[2,2],[1,1],[2,2]]).is_empty(),"Overdraw")
	check(C.replay(a,[[1,2]]).need==[2,1],"First-day savings")
	check(C.replay(a,[[1,0],[0,0],[0,0]]).outcome==[1,0],"Partial aid")
	a.linked = false
	check(C.replay(a,orders).is_empty() and C.alternative(a,orders).is_empty(),"Crossed closed route")
	check(C.replay(a,[[2,2],[0,1],[2,2]]).outcome==[2,2],"Local supplies did not work")
	for bad in [[[3,0]],[[1,1],[1,-1]],[[true,1]],[[1.5,0]],[[0]],[[0,0],[0,0],[0,0],[0,0]]]:
		check(C.replay(a,bad).is_empty(),"Bad shipment")
	var state = g.state.duplicate(true)
	var trial = GameSession.from_transfer(g.transfer_code())
	trial.save_path = "res://.local/crisis-test85.json"
	for i in 3:
		for d in 3:
			var pair = [[2,2],[0,0],[2,2]][d]
			check(C.send(trial,i,d,pair)=="","Crisis shipment")
			check(C.send(trial,i,d,pair)!="","Duplicated day")
			var copy = GameSession.from_transfer(trial.transfer_code())
			check(copy!=null and copy.crisis_orders==trial.crisis_orders,"Transfer crisis")
			var disk = GameSession.new()
			disk.save_path = trial.save_path
			check(disk.load_game()=="" and disk.crisis_orders==trial.crisis_orders and disk.state==state,"Reload changed campaign")
	check(trial.crisis_orders.size()==3,"Missing independent crises")
	trial.crisis_orders.food[0][0] = 50
	check(GameSession.from_transfer(trial.transfer_code())==null,"Forged stock")

func legacy(start):
	var L = preload("res://core/science_legacy.gd")
	var g = GameSession.from_transfer(start.transfer_code())
	check(not L.available(g.state),"Premature epilogue")
	for i in 3:
		quiet(g)
		check(g.queue_command({"type":"discover","choice":L.D.KEYS[i],"mode":["gift","license","keep"][i]})=="" and g.advance()=="","Legacy deal")
	while g.state.turn<Simulation.turn_limit(g.state):
		quiet(g)
		if g.advance()!="":
			check(false,"Could not finish legacy chapter")
			return
	var original = g.serialized_game()
	var before = L.project(g.state)
	check(before.turn==g.state.turn+11,"Projection date")
	var snapshot = before.duplicate(true)
	for i in 3:
		var result = L.crisis(before,i)
		check(result==L.crisis(before,i) and result.turn==g.state.turn+12,"Weather rerolled")
		check(result.shared==(i!=2) and result.gain[1]==(2 if i!=2 else 0),"Wrong emergency contribution")
		check(result.gain[0]==int(i!=2 and result.linked),"Incorrect relief")
		for n in 2:
			check(result.served[n]==result.ordinary[n]+result.gain[n] and result.served[n]<=10,"Emergency coverage")
	crisis_checks(g)
	check(original==g.serialized_game() and before==snapshot,"Projection mutated game")
	before.security.war = true
	check(L.assess(before,0,[4,5]).gain==[0,2],"Relief crossed blockade")
	before.security.war = false
	for trust in [39,40]:
		before.sea.bond = trust
		check(L.assess(before,0,[4,5]).gain==[int(trust==40),2],"Relief trust boundary")
	check(L.assess(before,0,[10,10]).gain==[0,0],"Double-counted settlements")

func discoveries(start):
	legacy(start)
	grants(start)
	research(start)
	var D = Simulation.Discoveries
	var poor = start.state.duplicate(true)
	poor.neighbours.academy.cash = 31
	var cmd = {"type":"discover","choice":"solar","mode":"license"}
	check(D.plan(poor,cmd)!="","Buyer needs a reserve")
	poor.security.war = true
	check(D.plan(poor,{"choice":"solar","mode":"gift"})!="","Technology crossed a blockade")
	poor.security.war = false
	poor.security.ties = {"academy":98,"harbor":98}
	check(D.plan(poor,{"choice":"solar","mode":"gift"})=="" and poor.security.ties.academy==100,"Trust cap")
	for i in 3:
		for mode in D.MODES:
			var g = GameSession.from_transfer(start.transfer_code())
			quiet(g)
			var before = g.state.duplicate(true)
			var order = {"type":"discover","choice":D.KEYS[i],"mode":mode}
			check(g.queue_command(order)=="","Technology rejected")
			check(GameSession.from_transfer(g.transfer_code())!=null,"Plan did not transfer")
			var preview = g.preview()
			var price = 8 if mode=="license" else 0
			check(D.partner(before,i).cash-D.partner(preview,i).cash==price and preview.treasury-before.treasury==price,"Licence payment mismatch")
			check(D.H.trust(preview,i)-D.H.trust(before,i)==(8 if mode=="gift" else 0),"Wrong gift")
			check(g.queue_command({"type":"discover","choice":D.KEYS[(i+1)%3],"mode":"keep"})!="","Two launches")
			var f = g.forecast().planned
			check(g.advance()=="" and g.state.heirs==f.heirs and g.state.stocks==f.stocks,"Inaccurate discovery forecast")
			var r = g.state.report
			check(r.get("license_income",0)==price and r.balance==r.taxes+price+r.borrowed-r.command_spending-r.interest-r.upkeep-r.support,"Unexpected treasury")
			check(r.produced.energy==r.used.energy+g.state.stocks.energy,"Energy disappeared")
			balance(g,before)
			check(g.queue_command(order)!="","Repeated license")
			var d = D.record(g.state,i)
			check(d.total==d.last and (i!=1 or d.last==D.capacity(i,mode)),"Output mismatch")
			check(not Simulation.Exchange.ready(g.state,i),"Reply too soon")
			var broken = g.state.duplicate(true)
			D.record(broken,i).total+=1
			check(not GameSession.valid_state(broken),"Forged discovery")
			check(GameSession.from_transfer(g.transfer_code())!=null,"Lost discovery")
			quiet(g)
			check(g.advance()=="" and not g.state.report.has("license_income"),"Repeated licence income")
			check(D.record(g.state,i).total==d.last+D.record(g.state,i).last,"Incorrect running total")
			exchange_test(g,i,mode)
			D.run_plants(g.state,0)
			if i!=1: check(D.record(g.state,i).last==0,"Unpowered equipment")

func exchange_test(source,i,mode):
	var R = Simulation.Exchange
	var D = Simulation.Discoveries
	var cmd = {"type":"exchange","choice":D.KEYS[i],"price":0}
	if mode=="keep":
		check(not R.ready(source.state,i) and source.queue_command(cmd)!="","Private equipment shared")
		return
	check(R.ready(source.state,i),"Missing answer")
	for trust in [39,40,69,70,100]:
		var g = GameSession.from_transfer(source.transfer_code())
		var s = g.state
		s.security.erase("ties")
		s.security.relations = trust
		s.sea.bond = trust
		s.treasury = 20
		quiet(g)
		var cost = 0 if mode=="gift" else 4 if trust>=70 else 8
		cmd.price = cost
		var war = s.duplicate(true)
		war.security.war = true
		check(R.plan(war,cmd)!="","Crossed a blockade")
		if trust<40:
			check(g.queue_command(cmd)!="","Low trust ignored")
			continue
		var changed = cmd.duplicate()
		changed.price = cost+1
		check(g.queue_command(changed)!="","Price mismatch accepted")
		var poor = s.duplicate(true)
		poor.treasury = 0
		if cost: check(R.plan(poor,cmd)!="","Overspent on an upgrade")
		check(g.queue_command(cmd)=="" and g.queue_command(cmd)!="","Upgrade order")
		var view = g.preview()
		check(view.treasury==s.treasury-cost and D.partner(view,i).cash==D.partner(s,i).cash+cost,"Upgrade payment")
		check(GameSession.from_transfer(g.transfer_code())!=null,"Missing exchange plan")
		var f = g.forecast().planned
		check(g.advance()=="" and g.state.heirs==f.heirs and g.state.stocks==f.stocks,"Exchange forecast mismatch")
		balance(g,s)
		var receipt = R.received(g.state,i)
		check(receipt.paid==cost and receipt.trust==trust and g.queue_command(cmd)!="","Repeat exchange")
		check(GameSession.from_transfer(g.transfer_code())!=null,"Upgrade could not be restored")
		var fake = g.state.duplicate(true)
		R.received(fake,i).paid+=1
		check(not GameSession.valid_state(fake),"Forged cost")
		if i!=1:
			check(receipt.total==(2 if i==0 else 1),"Passive bonus")
		else:
			var lab = g.state.duplicate(true)
			lab.heirs.inventions.greenhouse = {"mode":"gift","last":0,"total":0}
			check(R.power(lab,0)==0 and R.received(lab,i).charge==2 and D.record(lab,0).last==3,"Stored power ignored")
			check(R.power(lab,4)==2 and R.received(lab,i).charge==3,"Battery refill")

func _initialize():
	science()
	succession()
	generation()
	league_projects()
	leagues()
	port_ties()
	characters()
	enterprise_life()
	businesses()
	chains()
	after_ideas()
	initiatives()
	two_shores()
	shared_builds()
	archipelago()
	independent_islands()
	outreach()
	solidarity()
	neighbours()
	for partner in NeighbourDeals.PARTNERS:
		for first in Rules.IDS:
			play(opening(42),first,partner)
	var g = opening(42)
	quiet(g)
	check(g.queue_command(order("clinic",45)).is_empty(),"Clinic rejected")
	check(g.advance().is_empty(),"Cannot open clinic")
	check(g.state.treasury<45 and not g.queue_command(order("classes",45)).is_empty(),"Bypassed shortage")
	var rich = preload("res://tests/test_new_chapter.gd").developed()
	for key in Rules.IDS:
		quiet(rich)
		check(rich.queue_command(order(key,45)).is_empty() and rich.advance().is_empty(),"Self funding blocked")
	check(rich.state.regions[0].service==31 and rich.state.regions[1].education==68,"Wrong benefits")
	check(rich.state.community.classes.partner=="","Free sponsor")
	var broken = opening(42)
	broken.state.stocks.materials = 0
	for region in broken.state.regions: region.industry = 0
	quiet(broken)
	broken.queue_command(order("classes",45))
	broken.queue_command({"type":"contract","value":"materials"})
	for i in 2:
		if i: quiet(broken)
		check(broken.advance().is_empty(),"Short delivery failed")
	check(NeighbourDeals.view(broken.state).missed==2 and Rules.price(broken.state)==45,"Broken promises still subsidised")
	print("COMMUNITY_TESTS: ",failures," failures")
	quit(1 if failures else 0)
