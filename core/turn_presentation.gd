class_name TurnPresentation
extends RefCounted

# Read-only presentation of real reports. Illustrations represent country-wide
# availability and purchases, not a separately simulated individual household.
static func food(r: Dictionary) -> Dictionary:
	if not r.has("food_sold"): return {}
	var need = maxi(1,r.food_need)
	var reason = "fed"
	if r.food_sold < r.food_need:
		reason = "money" if r.food_affordable < mini(r.food_available,r.food_need) else "food"
	return {"available":r.food_available,"bought":r.food_sold,"need":r.food_need,
		"market_fill":clampf(float(r.food_available)/need,0,1),
		"family_fill":clampf(float(r.food_sold)/need,0,1),"reason":reason}

static func upcoming(s: Dictionary, orders: Array) -> Array:
	var result = []
	for project in s.projects:
		result.append({"kind":project.key,"turns":project.remaining,"planned":false})
	for order in orders:
		if order.type == "project": result.append({"kind":order.project,"region":order.region,"turns":Catalog.project_terms(order).turns,"planned":true})
	if s.has("ship_due"):
		result.append({"kind":"ship","turns":maxi(0,s.ship_due-s.turn),"planned":false,"waiting":s.security.war})
	if s.get("study_turns",0) > 0: result.append({"kind":"graduates","turns":s.study_turns,"planned":false})
	result.sort_custom(func(a,b): return a.turns < b.turns)
	return result.slice(0,3)

static func next_goal(s: Dictionary, chosen: String) -> String:
	var goals = Simulation.island_results(s)
	if chosen in ["roads","power","port"] and not goals.has(chosen): return chosen
	for key in ["roads","power","port"]:
		if not goals.has(key): return key
	return ""
