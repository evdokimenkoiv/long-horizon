extends SceneTree

const Routes = preload("res://core/fair_routes.gd")
var failures = 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func _initialize():
	var game = GameSession.new(42)
	check(game.queue_command(Routes.FLEX).is_empty(),"Flexible support rejected")
	var loaded = GameSession.from_transfer(game.transfer_code())
	check(loaded != null and loaded.preview().get("flexible_support",false),"Transfer lost planned policy")
	check(game.advance().is_empty(),"Cannot advance")
	loaded = GameSession.from_transfer(game.transfer_code())
	check(loaded != null and loaded.state.get("flexible_support",false),"Transfer lost active policy")
	game.queue_command({"type":"support","value":35})
	check(not game.preview().get("flexible_support",false),"Fixed payment failed to replace flexible one")
	check(not game.queue_command({"type":"support","value":15,"flexible":true}).is_empty(),"Invalid cap accepted")
	var poor = GameSession.new(42)
	poor.state.firms = 0
	poor.state.treasury = 0
	poor.queue_command(Routes.FLEX)
	check(poor.advance().is_empty() and poor.state.report.borrowed > 0 and poor.state.report.support == 0 and not Simulation.budget_ready(poor.state.report),"Borrowed money counted as surplus")
	var start = 51 if "--holdout" in OS.get_cmdline_user_args() else 1
	for route in ["unchanged","fixed35","fields","trade","families"]:
		var wins = 0
		var full = 0
		var bills = 0
		var wellbeing = 0
		var cash = 0
		var debt = 0
		var late = 0
		var late_full = 0
		for seed_id in range(start,start+50):
			var g = GameSession.new(seed_id,null,true)
			for i in 20:
				var orders = []
				if not g.state.event.is_empty(): orders.append({"type":"event","id":g.state.event.id,"choice":"wait"})
				if i == 0: orders.append(Catalog.market_road_order(false))
				if i == 1: orders.append({"type":"security","action":"food_pact"})
				if i == 2: orders.append({"type":"project","region":1,"project":"power"})
				for order in orders: check(g.queue_command(order).is_empty(),"Opening action rejected")
				var expected = {}
				if i == 6 and route != "unchanged":
					check(Simulation.island_results(g.state).size()==3,"Missing opening goal")
					var name = "families" if route == "fixed35" else route
					var before = g.serialized_game()
					var choice = Routes.candidate(g,name)
					check(before == g.serialized_game(),"Preview changed game")
					check(Routes.apply(g,name).is_empty(),"Cannot plan "+name)
					if route == "fixed35": check(g.queue_command({"type":"support","value":35}).is_empty(),"Fixed transfer rejected")
					else: expected = choice.after
				check(g.advance().is_empty(),"Turn blocked")
				var r = g.state.report
				if not expected.is_empty():
					check(r.food_sold==expected.report.food_sold and r.support==expected.report.support and g.state.treasury==expected.treasury and g.state.stable_quarters==expected.stable_quarters,"Preview disagrees with result")
				if i >= 6:
					if route=="families":
						check(r.support==clampi(r.income_tax-r.upkeep-r.interest_due,0,35),"Incorrect variable payment")
					if i >= 15 and r.food_sold == r.food_need:
						late_full += 1
						if Simulation.budget_ready(r) and r.peaceful_quarter: late += 1
					if r.food_sold==r.food_need: full+=1
					if Simulation.budget_ready(r): bills+=1
			if g.state.has("prosperity_turn"): wins+=1
			wellbeing+=g.state.wellbeing
			cash+=g.state.treasury
			debt+=Simulation.total_debt(g.state)
		if route in Routes.IDS: check(wins>0,"Unattainable route: "+route)
		print(route," wins ",wins," full ",full," bills ",bills," life ",wellbeing/50.0," cash ",cash/50.0," debt ",debt/50.0," late ",late," late_full ",late_full)
	print("FAIR_ROUTES: ",failures," failures")
	quit(1 if failures else 0)
