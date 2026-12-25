class_name IslandChronicle
extends RefCounted

const LIMIT = 3
const IMPORTANT = ["grant","research","exchange","discover","invite","heir","league_build","league","rebuild","initiative","joint","islands","outreach","community","project","tax","trade","security","chapter_choice","island_goal","contract","resident_request","market_order","market_payout","event"]

static func initial(s: Dictionary) -> Dictionary:
	return {"start":s.duplicate(true),"moments":[]}

static func record(journal: Dictionary, before: Dictionary, commands: Array, after: Dictionary) -> void:
	if not commands.any(func(c): return c.type in IMPORTANT): return
	journal.moments.append({"before":before.duplicate(true),"after":after.duplicate(true),"commands":commands.duplicate(true)})
	if journal.moments.size() > LIMIT: journal.moments.pop_front()

static func title(moment: Dictionary) -> String:
	for c in moment.commands:
		match c.type:
			"rebuild": return Simulation.Recovery.ACTION[Simulation.Recovery.KEYS.find(c.key)]
			"initiative": return Simulation.Ideas.TITLES[Simulation.Ideas.ALL.find(c.key)]
			"grant": return Simulation.Grants.TITLES[Simulation.Discoveries.KEYS.find(c.choice)][c.tier]
			"research": return Simulation.Research.TITLES[Simulation.Research.KEYS.find(c.choice)]
			"exchange": return Simulation.Exchange.NAMES[Simulation.Discoveries.KEYS.find(c.choice)]
			"discover": return Simulation.Discoveries.TITLES[Simulation.Discoveries.KEYS.find(c.choice)]
			"invite": return Simulation.Science.MOVES[Simulation.Heirs.KEYS.find(c.choice)]
			"heir": return Simulation.Heirs.title(c)
			"league_build": return Simulation.Leagues.SITES[Simulation.Leagues.KEYS.find(c.choice)]
			"league": return Simulation.Leagues.NAMES[Simulation.Leagues.KEYS.find(c.choice)]
			"joint": return Simulation.Joint.ITEMS[c.choice].title
			"islands": return Simulation.Sea.ACTIONS[c.choice]
			"outreach": return Simulation.Outreach.NAMES[c.choice]
			"community": return Simulation.Community.NAMES[c.value]
			"project": return Catalog.PROJECTS[c.project].name
			"island_goal": return IslandChapter.GOALS[c.value]
			"contract": return NeighbourDeals.OFFERS[c.value].name
			"chapter_choice": return "История новой главы"
			"security": return Simulation.Security.ACTIONS[c.action].name
			"tax": return "Налоги и покупки семей"
			"trade": return "Торговый курс"
			"market_order","market_payout": return "Помощь рынку"
			"resident_request": return "Просьба жителя"
	return "Ответ на событие"

static func quiet_orders(s: Dictionary) -> Array:
	var orders = []
	if not s.event.is_empty(): orders.append({"type":"event","id":s.event.id,"choice":"wait"})
	if IslandChapter.needs_choice(s): orders.append({"type":"chapter_choice","choice":"pass"})
	for i in orders.size():
		orders[i].country = 0
		orders[i].turn = s.turn
		orders[i].command_id = "comparison:%d:%d" % [s.turn,i]
	return orders

# Both trial routes use the same time-indexed external events. Decisions can
# change protection and damage, but cannot reroll the weather or buy a new draw.
# An observation already visible at the fork keeps its original identity.
static func schedule_weather(s: Dictionary) -> void:
	if s.turn < 4 or s.turn % 3 == 0: return
	var lead = s.turn % 3 == 1
	var due: int = s.turn+1 if lead else s.turn
	var rng = {"rng":posmod(s.experiment_weather+due*7919,2147483646)+1}
	var deck = Catalog.events()
	var card: Dictionary = deck[Simulation.random_int(rng,0,deck.size()-1)]
	if lead:
		if due >= Simulation.turn_limit(s): return
		if card.id in EventSigns.IDS: s.sign = {"id":card.id,"due":due,"choice":""}
		return
	if s.has("sign"):
		var sign: Dictionary = s.sign
		card = deck.filter(func(e): return e.id == sign.id)[0]
		sign.hit = Simulation.random_int(rng,0,3) != 3
		if not sign.hit:
			var opportunities = deck.filter(func(e): return e.kind == "opportunity")
			card = opportunities[Simulation.random_int(rng,0,opportunities.size()-1)]
		elif sign.choice != "":
			if sign.choice != "protect": s.shocks.append({"kind":card.kind,"factor":card.factor,"remaining":card.duration})
			s.seen.append(card.id)
			return
	s.event = card.duplicate(true)
	s.seen.append(card.id)

static func valid(j, current: Dictionary) -> bool:
	if not j is Dictionary or not j.get("moments") is Array or j.moments.size() > LIMIT: return false
	if not GameSession.valid_state(j.get("start")): return false
	if j.start.seed != current.seed or j.start.turn > current.turn: return false
	var last = j.start.turn-1
	for m in j.moments:
		if not m is Dictionary or not GameSession.valid_state(m.get("before")) or not GameSession.valid_state(m.get("after")): return false
		if m.before.seed != current.seed or m.after.seed != current.seed or m.before.turn <= last or m.after.turn != m.before.turn+1 or m.after.turn > current.turn: return false
		if not m.get("commands") is Array or m.commands.size() > 32: return false
		var copy: Dictionary = m.before.duplicate(true)
		var imports = Simulation.imports_for_plan(copy,m.commands)
		for c in m.commands:
			if not c is Dictionary or not Simulation.command(copy,c,imports).is_empty(): return false
		last = m.before.turn
	return true
