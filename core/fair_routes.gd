extends RefCounted

const IDS = ["fields","trade","families"]
const NAMES = ["Поля и договор","Торговый порт","Помощь семьям"]
const ICONS = ["roads","port","family"]
const FLEX = {"type":"support","value":35,"flexible":true}

# Build an isolated candidate using the same replacement and validation rules as manual orders.
static func candidate(game: GameSession, route: String) -> Dictionary:
	var trial = GameSession.new(42)
	trial.state = game.state
	trial.queued = game.queued.duplicate(true)
	trial.next_id = game.next_id
	var s = trial.preview()
	var orders = []
	var rate = 20 if route == "trade" else 30
	if s.tax != rate: orders.append({"type":"tax","value":rate})
	var limit = {"fields":15,"trade":0,"families":35}[route]
	if s.support_limit != limit or s.get("flexible_support",false) != (route == "families"):
		orders.append(FLEX if route == "families" else {"type":"support","value":limit})
	if route == "fields":
		var repair = {"type":"project","region":0,"project":"repair"}
		if s.regions[0].condition < 100 and trial.plan_error(trial.proposed_plan(repair)).is_empty():
			orders.append(repair)
		if s.security.get("pact_turns",0) == 0:
			orders.append({"type":"security","action":"food_pact"})
	elif not Catalog.trade_enabled(s.trade,"food"):
		orders.append({"type":"trade","channel":"food","enabled":true})
	if route == "trade" and not Catalog.trade_enabled(s.trade,"exports"):
		orders.append({"type":"trade","channel":"exports","enabled":true})
	for order in orders:
		var error = trial.queue_command(order)
		if error: return {"error":error}
	var result = trial.forecast()
	if not result.ok: return {"error":result.error}
	return {"error":"","orders":orders,"plan":trial.queued,"next_id":trial.next_id,"after":result.planned}

static func apply(game: GameSession, route: String) -> String:
	var result = candidate(game,route)
	if result.error: return result.error
	game.queued = result.plan
	game.next_id = result.next_id
	return ""
