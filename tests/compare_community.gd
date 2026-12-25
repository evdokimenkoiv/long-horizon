extends SceneTree

# Descriptive comparison. Same opening, calendar and event responses in every arm.
const Example = preload("res://tests/test_community.gd")
const Rules = preload("res://core/community.gd")
const FLEX = preload("res://core/fair_routes.gd").FLEX

func run_world(g, first, partner, save_cash) -> bool:
	for step in range(10,20):
		Example.quiet(g)
		if step == 10:
			if g.queue_command(Example.order(first,45)): return false
			if partner != "solo":
				var good = "equipment" if partner=="academy" else "materials"
				if g.queue_command({"type":"contract","partner":partner,"value":good}): return false
		var waiting = Rules.count_done(g.state)==1
		var price = Rules.price(g.state)
		if save_cash and step>=11:
			var need = waiting and g.state.treasury < price
			if g.queue_command({"type":"support","value":15} if need else FLEX): return false
		if step>=12 and waiting and g.state.treasury>=price:
			if g.queue_command(Example.order("clinic" if first=="classes" else "classes",price)): return false
		if g.advance() or not GameSession.valid_state(g.state): return false
	return true

func _initialize():
	print("adjust,partner,first,eligible,both,no_final_debt,sponsored")
	for adjust in [false,true]:
		for partner in ["solo","harbor","academy"]:
			for first in Rules.IDS:
				var available = 0
				var complete = 0
				var debt_free = 0
				var sponsored = 0
				for i in range(1,51):
					var g = Example.opening(i)
					if not g.state.has("prosperity_turn") or g.state.treasury<45: continue
					available += 1
					if not run_world(g,first,partner,adjust):
						push_error(str([i,first,partner,g.state.turn]))
						quit(1)
						return
					if Rules.count_done(g.state)==2:
						complete += 1
						if Simulation.total_debt(g.state)==0: debt_free += 1
						if g.state.community.values().any(func(a):return a.partner!=""): sponsored += 1
				print([adjust,partner,first,available,complete,debt_free,sponsored])
	quit()
