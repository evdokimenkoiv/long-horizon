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

static func opening(seed_id: int) -> GameSession:
	var g = GameSession.new(seed_id,null,true)
	for i in 10:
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
	poor.security.relations = 44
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

func _initialize():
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
