extends SceneTree

# Descriptive comparison, not an optimal policy or a pass/fail balance test.
const ROUTES = ["trade","defence","campaign"]
const WORLDS = 50

func play(seed_id: int, route: String, exports: bool) -> Array:
	var game = GameSession.new(seed_id,null,true)
	var wars = 0
	var baskets = 0
	for turn in 20:
		var orders = []
		if not game.state.event.is_empty():
			orders.append({"type":"event","id":game.state.event.id,"choice":"wait"})
		if turn == 0:
			orders.append_array([{"type":"tax","value":30},{"type":"trade","channel":"food","enabled":true},{"type":"support","value":15}])
			if exports: orders.append({"type":"trade","channel":"exports","enabled":true})
		if turn < 2:
			orders.append({"type":"security","action":"talk" if route == "trade" else "recruit"})
		if turn == 2 and route == "campaign":
			orders.append({"type":"security","action":"campaign"})
		if turn == 3: orders.append(Catalog.market_road_order(false))
		for order in orders:
			var error = game.queue_command(order)
			if error:
				push_error(str([seed_id,route,turn,error]))
				return []
		var error = game.advance()
		if error:
			push_error(error)
			return []
		var report = game.state.report
		if not report.peaceful_quarter: wars += 1
		if report.food_sold == report.food_need: baskets += 1
	var s = game.state
	return [baskets,wars,s.wellbeing,s.treasury,Simulation.total_debt(s),s.security.discipline,s.security.relations]

func _initialize():
	print("exports,route,full_food_turns,war_turns,wellbeing,treasury,debt,discipline,relations")
	for exports in [false,true]:
		for route in ROUTES:
			var totals = [0,0,0,0,0,0,0]
			for seed_id in range(1,WORLDS+1):
				var result = play(seed_id,route,exports)
				if result.is_empty():
					quit(1)
					return
				for i in totals.size(): totals[i] += result[i]
			print(str(exports)+","+route+","+ ",".join(totals.map(func(n): return "%.2f" % (float(n)/WORLDS))))
	quit(0)
