class_name Simulation
extends RefCounted

const Recovery = preload("res://core/recovery.gd")
const Ideas = preload("res://core/initiatives.gd")
const Crossing = preload("res://core/crossing.gd")
const Joint = preload("res://core/joint_projects.gd")
const Characters = preload("res://core/characters.gd")
const Grants = preload("res://core/grants.gd")
const Research = preload("res://core/research.gd")
const Exchange = preload("res://core/reciprocity.gd")
const Discoveries = preload("res://core/discoveries.gd")
const Science = preload("res://core/science.gd")
const Heirs = preload("res://core/heirs.gd")
const Leagues = preload("res://core/leagues.gd")
const Sea = preload("res://core/archipelago.gd")
const Neighbours = preload("res://core/neighbour_economy.gd")
const Outreach = preload("res://core/outreach.gd")
const Solidarity = preload("res://core/solidarity.gd")
const Community = preload("res://core/community.gd")

const Security = preload("res://core/security.gd")
const MarketFeedback = preload("res://core/market_feedback.gd")
const Grid = preload("res://core/regional_grid.gd")

static func random_int(state: Dictionary, low: int, high: int) -> int:
	state.rng = (int(state.rng) * 48271) % 2147483647
	return low + int(state.rng) % (high - low + 1)

static func create_world(seed_value: int, start_points: Variant = null, first_harvest: bool = false) -> Dictionary:
	var points = IslandOrigin.from_seed(seed_value) if start_points == null else start_points
	if not IslandOrigin.valid(points): return {}
	var world = _starting_world(seed_value,points)
	if first_harvest:
		world.opening = "first_harvest"
		world.learning_stage = 0
		world.stocks.food = 0
		world.history[0] = metrics(world)
	return world

static func starting_forecast(seed_value: int, points: Array) -> Dictionary:
	if not IslandOrigin.valid(points,false): return {}
	var start = _starting_world(seed_value,points)
	var quarter: Dictionary = step(start,[],false).state
	return {"harvest":quarter.regions[0].last_output.food, "power":quarter.report.produced.energy,
		"treasury":start.treasury}

static func _starting_world(seed_value: int, points: Array) -> Dictionary:
	var normalized = posmod(seed_value, 2147483646) + 1
	var s = {"version": Catalog.RULES_VERSION, "seed": seed_value, "rng": normalized,
		"origin": {"version":IslandOrigin.VERSION, "points":points.duplicate()},
		"turn": 0, "treasury": IslandOrigin.treasury(points), "firms": 1500, "households": 700,
		"external": 0, "debt": 0, "interest_arrears":0, "tax": 20, "trade": "balanced", "wellbeing": 60,
		"support_limit": 15, "auto_credit": true, "security": Security.initial(),
		"trust": 55, "regions": [], "projects": [], "shocks": [], "event": {}, "seen": [],
		"stocks": {"food": 95, "fuel": 75, "energy": 0, "materials": 80, "equipment": 35, "services": 0},
		"history": [], "report": {}, "log": ["Добро пожаловать. Найдите ограничение роста и выберите первый проект."]}
	var profiles = [
		{"name": "Зелёная долина", "role": "Земля и продовольствие", "population": 90, "farm": IslandOrigin.field_capacity(points), "power": 20, "industry": 8, "service": 12},
		{"name": "Речной узел", "role": "Промышленность и маршруты", "population": 110, "farm": 12, "power": IslandOrigin.town_power(points), "industry": 28, "service": 14},
		{"name": "Приморье", "role": "Образование и торговля", "population": 100, "farm": 20, "power": 18, "industry": 12, "service": 26}]
	for i in range(profiles.size()):
		var r = profiles[i].duplicate(true)
		r.id = i
		r.access = random_int(s, 65, 85)
		r.condition = random_int(s, 70, 90)
		r.education = random_int(s, 35, 55)
		r.upkeep = 0
		r.built = {"power":0,"roads":0,"school":0,"repair":0}
		r.extra_energy = 0
		r.last_output = {}
		r.last_limit = "Выберите проект для развития региона."
		s.regions.append(r)
	s.neighbours = Neighbours.initial(seed_value)
	s.history.append(metrics(s))
	return s

static func metrics(s: Dictionary) -> Dictionary:
	return {"turn": int(s.turn), "treasury": int(s.treasury), "wellbeing": int(s.wellbeing),
		"education": average(s, "education"), "condition": average(s, "condition"),
		"food": int(s.stocks.food), "debt": total_debt(s)}

static func total_debt(s: Dictionary) -> int:
	return int(s.debt)+int(s.get("interest_arrears",0))

# Keep first achievements even when a later quarter has no fuel or no ship.
static func island_results(s: Dictionary) -> Dictionary:
	var results: Dictionary = s.get("island_results",{}).duplicate()
	if s.regions[0].built.roads > 0 and not results.has("roads"): results.roads = s.turn
	if (s.regions[1].extra_energy > 0 or s.regions[1].get("grid_gain",0) > 0) and not results.has("power"): results.power = s.turn
	if s.report.get("pact_food",0) > 0 and not results.has("port"): results.port = s.turn
	return results

static func average(s: Dictionary, key: String) -> int:
	var total = 0
	for r in s.regions:
		total += int(r[key])
	return total / maxi(s.regions.size(), 1)

# Borrowing for an investment is not an operating income. A sustainable quarter
# pays promised support and recurring bills from taxes, without emergency credit.
static func budget_ready(r: Dictionary) -> bool:
	return r.get("unmet",1) == 0 and r.get("borrowed",1) == 0 \
		and r.get("support",-1) == r.get("support_limit",0) \
		and r.get("taxes",0) >= r.get("upkeep",0)+r.get("interest_due",0)+r.get("support_limit",0)

static func move_money(s: Dictionary, from: String, to: String, amount: int, reason: String = "transfer") -> void:
	assert(amount >= 0)
	assert(from == "external" or int(s[from]) >= amount)
	s[from] = int(s[from]) - amount
	s[to] = int(s[to]) + amount
	if s.has("_ledger") and amount > 0:
		s._ledger.append({"from": from, "to": to, "amount": amount, "reason": reason})

static func imports_for_plan(source: Dictionary, orders: Array) -> int:
	# Border/weather restrictions and the final war status apply to the whole
	# quarter, including a one-off order selected before the event answer.
	var context = {"shocks":source.shocks.duplicate(true),"security":{"war":source.security.war}}
	for order in orders:
		if not order is Dictionary: continue
		if order.get("type") == "security":
			if order.get("action") == "campaign": context.security.war = true
			elif order.get("action") == "ceasefire": context.security.war = false
		if order.get("type") == "event" and order.get("id") == source.event.get("id") and order.get("choice") == "wait" and source.event.get("kind") == "imports":
			context.shocks.append({"kind":"imports","factor":source.event.factor})
	return factor(context,"imports")

static func command(s: Dictionary, c: Dictionary, import_factor: int = -1) -> String:
	if not c.get("country") is int or not c.get("type") is String:
		return "Некорректный формат команды."
	if int(c.get("country", -1)) != 0:
		return "Команда адресована другой стране."
	if not c.get("turn") is int or c.turn != int(s.turn):
		return "Команда относится к другому кварталу."
	match c.get("type", ""):
		"rebuild": return Recovery.plan(s,c.get("key"))
		"initiative": return Ideas.plan(s,c)
		"grant": return Grants.plan(s,c)
		"research": return Research.plan(s,c)
		"exchange": return Exchange.plan(s,c)
		"discover": return Discoveries.plan(s,c)
		"invite": return Science.plan(s,c)
		"heir": return Heirs.plan(s,c)
		"league_build": return Leagues.upgrade(s,c)
		"league": return Leagues.plan(s,c)
		"joint": return Joint.plan(s,c)
		"islands": return Sea.plan(s,c)
		"outreach": return Outreach.plan(s,c)
		"community": return Community.fund(s,c.get("value"),c.get("cost"))
		"island_goal": return IslandChapter.choose(s,c.get("value"))
		"chapter_choice": return IslandChapter.respond(s,c.get("choice"))
		"resident_request": return ResidentRequests.respond(s,c.get("choice"))
		"contract":
			var error = NeighbourDeals.validate(s,c.get("value"),c.get("partner","harbor"),c.get("trial",false))
			if error: return error
			NeighbourDeals.sign(s,c.value,c.get("partner","harbor"),c.get("trial",false))
		"trade_rule":
			if c.get("channel") not in ["food","fuel"] or c.get("value") not in ["fixed","reserve"]: return "Выберите правило закупки."
			if not s.has("trade_rules"): s.trade_rules = {}
			s.trade_rules[c.channel] = c.value
		"prepare_sign":
			var sign = s.get("sign",{})
			if sign.is_empty() or sign.due != s.turn+1 or sign.id != c.get("id") or sign.choice != "":
				return "Этот предвестник уже прошёл."
			var choice = c.get("choice")
			if choice not in ["protect","stock","sell"] or (choice == "sell" and sign.id != "harvest"):
				return "Выберите меру для этого предвестника."
			if choice == "protect":
				var cost: int = EventSigns.COST[sign.id]
				if s.treasury < cost: return "Не хватает денег в казне."
				move_money(s,"treasury","firms",cost,"prepare:"+sign.id)
			elif choice == "sell":
				if s.security.war or s.stocks.food < Catalog.GRAIN_UNITS: return "Для продажи нужны мир и 8 еды на складе."
				s.stocks.food -= Catalog.GRAIN_UNITS
				move_money(s,"external","firms",Catalog.GRAIN_UNITS*2,"grain_sale")
			sign.choice = choice
		"fair_seating":
			if not s.has("prosperity_turn"): return "Сначала откройте ярмарку."
			if s.turn >= turn_limit(s): return "Партия завершена"
			if not Catalog.FAIR_SEATING.has(c.get("value")): return "Выберите, кому оставить места."
			s.fair_seating = c.value
		"market_payout":
			if s.treasury < Catalog.MARKET_PAYOUT: return "Не хватает денег в казне."
			move_money(s,"treasury","households",Catalog.MARKET_PAYOUT,"market_payout")
		"market_order":
			var units = Catalog.MARKET_ORDER_UNITS * (factor(s,"imports") if import_factor < 0 else import_factor) / 100
			if units == 0: return "Поставки недоступны."
			if s.treasury < units * 3: return "Не хватает денег в казне."
			move_money(s,"treasury","external",units * 3,"market_order")
			s.stocks.food += units
		"project":
			if not c.get("project") is String or not c.get("region") is int:
				return "Некорректные параметры проекта."
			var key = str(c.get("project", ""))
			var region_id = int(c.get("region", -1))
			if not Catalog.PROJECTS.has(key) or region_id < 0 or region_id >= s.regions.size():
				return "Неизвестный проект или регион."
			for p in s.projects:
				if int(p.region) == region_id:
					return "В регионе уже исполняется проект."
			if not c.get("extra_crew",false) is bool or (c.get("extra_crew",false) and (key != "roads" or region_id != 0)):
				return "Вторую бригаду можно нанять для дороги от полей к рынку."
			var definition = Catalog.project_terms(c)
			var r = s.regions[region_id]
			if (key == "roads" and int(r.access) >= 100) or (key == "repair" and int(r.condition) >= 100) or (key == "school" and int(r.education) >= 100):
				return "Этот показатель уже достиг максимума."
			if int(s.treasury) < int(definition.cost):
				return "Недостаточно денег в казне."
			for good in ["materials", "equipment"]:
				if int(s.stocks[good]) < int(definition[good]):
					return "Не хватает ресурса: " + Catalog.GOOD_NAMES[good]
			move_money(s, "treasury", "firms", int(definition.cost), "project:" + key)
			for good in ["materials", "equipment"]:
				s.stocks[good] -= int(definition[good])
			s.projects.append({"key": key, "region": region_id, "remaining": int(definition.turns)})
			s.log.append("Начат проект «%s»: %s. Расход %d." % [definition.name, r.name, definition.cost])
		"tax":
			if not c.get("value") is int:
				return "Некорректная ставка налога."
			var value = int(c.get("value", -1))
			if value not in [10, 20, 30]:
				return "Налог должен быть 10, 20 или 30%."
			s.tax = value
		"trade":
			if c.has("channel"):
				if c.channel not in ["food","exports"] or not c.get("enabled") is bool: return "Некорректная торговая политика."
				s.trade = Catalog.trade_with(s.trade,c.channel,c.enabled)
			else:
				if c.get("value") not in Catalog.TRADE_MODES: return "Неизвестная торговая политика."
				s.trade = c.value
		"support":
			if not c.get("value") is int or c.value not in [0, 15, 35]:
				return "Выберите выплаты 0, 15 или 35 за квартал."
			if not c.get("flexible",false) is bool or (c.get("flexible",false) and c.value != 35):
				return "Некорректный режим выплат."
			s.support_limit = c.value
			if c.get("flexible",false): s.flexible_support = true
			else: s.erase("flexible_support")
		"auto_credit":
			if not c.get("value") is bool:
				return "Некорректный режим аварийного займа."
			s.auto_credit = c.value
		"borrow", "repay":
			if not c.get("amount") is int or c.amount <= 0 or c.amount > 300:
				return "Сумма должна быть целым числом от 1 до 300."
			if c.type == "borrow":
				if s.debt + c.amount > 300:
					return "Общий долг не может превышать 300."
				s.debt += c.amount
				move_money(s, "external", "treasury", c.amount, "loan")
			else:
				if c.amount > s.debt or c.amount > s.treasury:
					return "Погашение ограничено долгом и доступной казной."
				s.debt -= c.amount
				move_money(s, "treasury", "external", c.amount, "repayment")
		"security":
			if c.get("action") == "campaign" and ((s.has("heirs") and Heirs.crossing(s.heirs,s.turn+1)) or Grants.pending(s) or Research.pending(s) or Exchange.pending(s) or Discoveries.pending(s,true) or Science.pending(s) or Leagues.pending(s) or s.has("_rebuilt") or Ideas.pending(s) or Community.planned(s) or s.has("_outreach") or s.has("_sea_order") or 2 in s.get("joint",{}).values()): return "Сначала нужен мир."
			var error = Security.validate(s,c.get("action"),c.get("partner",""))
			if not error.is_empty(): return error
			var d = Security.ACTIONS[c.action]
			move_money(s,"treasury","external" if c.action=="purchase" else "firms",d.cost,"security:"+c.action)
			s.stocks.equipment -= d.equipment
			if c.action=="campaign":
				s.prewar = {}
				for id in NeighbourDeals.PARTNERS: s.prewar[id] = Security.relation(s,id)
			Security.apply(s,c.action,c.get("partner",""))
		"event":
			if not c.get("id") is String or not c.get("choice") is String:
				return "Некорректный ответ на событие."
			if s.event.is_empty() or str(c.get("id", "")) != str(s.event.id):
				return "Это событие больше не ожидает решения."
			if c.get("choice", "") not in ["help", "wait"]:
				return "Неизвестный ответ на событие."
			var e = s.event
			if c.choice == "help":
				if e.get("reward") == "export" and s.stocks.materials <= Catalog.MATERIAL_RESERVE:
					return "Для заказа нужны материалы сверх строительного резерва."
				if e.get("reward") == "education" and s.regions.all(func(r): return r.education == 100):
					return "Квалификация уже на максимуме."
				if e.get("reward") == "condition" and s.regions.all(func(r): return r.condition == 100):
					return "Объекты уже полностью восстановлены."
				if e.id == "grain_ship":
					if s.security.war or s.stocks.food < Catalog.GRAIN_UNITS: return "Для продажи нужны мир и 8 еды на складе."
					s.stocks.food -= Catalog.GRAIN_UNITS
					move_money(s,"external","firms",Catalog.GRAIN_UNITS*2,"grain_sale")
					if s.has("sea"): Characters.apply(s,"grain")
					else: Security.adjust(s,"",5,5)
					s.ship_due = s.turn+3
				if int(s.treasury) < int(e.cost):
					return "Недостаточно средств для этого ответа."
				var recipient = "external" if e.id in ["food_relief","equipment","exchange"] else "firms"
				move_money(s, "treasury", recipient, int(e.cost), "event:" + str(e.id))
				match e.get("reward", ""):
					"education":
						for r in s.regions:
							r.education = mini(100, int(r.education) + 3)
					"condition":
						for r in s.regions:
							r.condition = mini(100, int(r.condition) + 8)
					"food": s.stocks.food += 20
					"equipment": s.stocks.equipment += 5
					"export":
						var units = mini(15, maxi(0, int(s.stocks.materials) - Catalog.MATERIAL_RESERVE))
						s.stocks.materials -= units
						move_money(s, "external", "firms", units * 4, "event_export")
				s.log.append("%s: %s." % [e.title,e.help] if e.cost == 0 else "%s: %s (−%d из казны)." % [e.title, e.help, e.cost])
			else:
				if e.kind != "opportunity":
					s.shocks.append({"kind": e.kind, "factor": e.factor, "remaining": e.duration})
				s.log.append("%s: %s." % [e.title, e.wait])
			if s.has("sign") and s.sign.get("hit",false) and s.sign.id == e.id:
				s.sign.choice = "late" if c.choice == "help" else "stock"
			s.event = {}
		_:
			return "Неизвестная команда."
	return ""

static func factor(s: Dictionary, kind: String) -> int:
	var value = 100
	for shock in s.shocks:
		if shock.kind == kind:
			value = value * int(shock.factor) / 100
	if s.security.war:
		if kind == "imports": value = value / 2
		elif kind in ["food","materials","services"]: value = value * 80 / 100
	var damage = s.get("damage",[])
	if (kind=="services" and "workers" in damage) or (kind=="materials" and "tools" in damage):
		value = value * 90 / 100
	return value

static func valid_market_trends(value) -> bool:
	if not value is Dictionary or value.size() != 3: return false
	for key in ["food","bought","treasury"]:
		if not value.get(key) is int or value[key] not in [-1,0,1]: return false
	return true

static func step(source: Dictionary, commands: Array = [], reveal_next_event: bool = true, hold_road: bool = false) -> Dictionary:
	var s = source.duplicate(true)
	s.log = []
	s._voices = []
	s._ledger = []
	var before_money = int(source.treasury)
	var news: Array = []
	var decisions: Array = []
	var ids = {}
	var market_choice = {}
	var market_count = 0
	var import_factor = imports_for_plan(source,commands)
	var map_decisions = []
	for c in commands:
		if not c is Dictionary or not c.has("command_id") or ids.has(str(c.command_id)):
			return {"ok": false, "error": "Повторная или некорректная команда."}
		ids[str(c.command_id)] = true
		var before_command = MapChanges.snapshot(s)
		var error = command(s, c, import_factor)
		if not error.is_empty():
			return {"ok": false, "error": error}
		map_decisions.append(MapChanges.decision(c,before_command,s))
		if c.get("market",false):
			if c.type not in ["market_payout","market_order","tax","trade"]:
				return {"ok":false,"error":"Некорректная мера для рынка."}
			market_choice = c
			market_count += 1
		match c.type:
			"project": decisions.append("%s: начат проект «%s». Из казны — %d монет." % [s.regions[c.region].name,Catalog.PROJECTS[c.project].name,Catalog.project_terms(c).cost])
			"security": decisions.append("%s: %s" % [Security.ACTIONS[c.action].name,Security.ACTIONS[c.action].effect])
			"event": decisions.append("%s: %s" % [source.event.title,source.event.help if c.choice == "help" else source.event.wait])
	if not s.event.is_empty():
		return {"ok": false, "error": "Сначала выберите ответ на событие."}
	if IslandChapter.needs_choice(s): return {"ok":false,"error":"Выберите решение для новой главы."}
	if hold_road:
		for project in s.projects:
			if project.region == 0 and project.key == "roads" and project.remaining == 1: project.remaining += 1
	var opening = s.stocks.duplicate(true)
	var command_delta = {}
	for good in Catalog.GOODS:
		command_delta[good] = int(opening[good]) - int(source.stocks[good])
	var royalties = Discoveries.fee(s)
	var command_spending = 0
	var manual_borrowed = 0
	var repaid = 0
	for entry in s._ledger:
		if entry.reason == "loan": manual_borrowed += entry.amount
		elif entry.reason == "repayment": repaid += entry.amount
		elif entry.from == "treasury": command_spending += entry.amount
	var firm_open = int(s.firms)
	var peaceful_quarter = not s.security.war
	var applied_shocks = s.shocks.duplicate(true)
	var imports = {"food": 0, "fuel": 0, "energy": 0, "materials": 0, "equipment": 0, "services": 0}
	var exports = imports.duplicate()
	var produced = imports.duplicate()
	var used = imports.duplicate()
	var dried = Ideas.portions(s) + Ideas.Ventures.produce(s)
	if Ideas.due(s,"pumps"): s.regions[0].farm += 4
	if Ideas.due(s,"stalls"): move_money(s,"external","firms",14,"initiative:fair")
	if Ideas.due(s,"college"): s.regions[0].farm += 6
	if Ideas.due(s,"port"): move_money(s,"external","firms",8,"initiative:visitors")
	var bridge_food = Joint.gain(s,"bridge")
	if s.has("joint"):
		imports.food += bridge_food
		s.stocks.food += bridge_food
		s.regions[1].education = mini(100,s.regions[1].education+Joint.gain(s,"college"))
		if Joint.gain(s,"port"): move_money(s,"external","firms",Joint.gain(s,"port"),"joint:visitors")
	var ship_return = s.has("ship_due") and s.turn+1 >= s.get("ship_due",0) and not s.security.war
	if ship_return:
		imports.equipment += Catalog.RETURN_EQUIPMENT
		s.stocks.equipment += Catalog.RETURN_EQUIPMENT
		s.erase("ship_due")
		news.append("Корабль вернулся. В порту разгрузили 3 станка.")
	var wages = 0
	# External suppliers are an explicit boundary of this early model.
	var fuel_price = NeighbourDeals.fuel_price(s)
	var fuel_buy = mini(TradePolicy.wanted(s,"fuel",18 * factor(s, "imports") / 100), int(s.firms) / fuel_price)
	move_money(s, "firms", "external", fuel_buy * fuel_price, "fuel_import")
	s.stocks.fuel += fuel_buy
	imports.fuel = fuel_buy
	var pact_food = 0
	var pact_note = ""
	if s.security.has("pact_turns"):
		var capacity = 12 * factor(s,"imports") / 100
		pact_food = mini(capacity, int(s.firms) / 2)
		move_money(s,"firms","external",pact_food * 2,"pact_food")
		imports.food += pact_food
		s.stocks.food += pact_food
		if pact_food > 0:
			if s.has("sea"): Characters.apply(s,"pact")
			else: Security.adjust(s,"",2,2)
			pact_note = "Сосед привёз еду. Предприятия купили %d ед. за %d монет." % [pact_food,pact_food*2]
		else:
			pact_note = "Груз не пришёл. " + ("Поставки перекрыты." if capacity == 0 else "Предприятиям не хватило денег на закупку.")
		s.security.pact_turns -= 1
		if s.security.pact_turns == 0:
			s.security.erase("pact_turns")
			pact_note += " Договор завершён."
	elif source.security.has("pact_turns") and s.security.war:
		pact_note = "Поставки прекращены из-за войны."
	if Catalog.trade_enabled(s.trade,"food"):
		var food_buy = mini(TradePolicy.wanted(s,"food",22 * factor(s,"imports") / 100), int(s.firms) / 3)
		move_money(s, "firms", "external", food_buy * 3, "food_import")
		s.stocks.food += food_buy
		imports.food += food_buy
	s.stocks.energy = 0
	s.stocks.services = 0
	var total_power = 0
	var generation = []
	var base_generation = []
	var capacities = []
	var fuel_needs = []
	for r in s.regions:
		var capacity = int(r.power) * int(r.condition) / 100 * factor(s,"energy") / 100
		capacities.append(capacity)
		fuel_needs.append((capacity+9)/10)
	var total_fuel: int = fuel_needs.reduce(func(a,b): return a+b,0)
	var fuel_shares = Grid.split(mini(s.stocks.fuel,total_fuel),fuel_needs)
	for r in s.regions:
		var capacity = capacities[r.id]
		var fuel_used = fuel_shares[r.id]
		var power = mini(capacity, fuel_used * 10)
		r.generated_energy = power
		r.used_fuel = fuel_used
		# Same fuel and conditions, counting only output above the pre-expansion capacity.
		var old_capacity = maxi(0,int(r.power)-24*int(r.built.power))*int(r.condition)/100*factor(s,"energy")/100
		var previous_extra = int(r.extra_energy)
		r.extra_energy = maxi(0,power-old_capacity)
		generation.append(power)
		base_generation.append(power-r.extra_energy)
		if r.extra_energy > 0 and previous_extra == 0:
			news.append("%s: в домах зажглись окна. Новая мощность дала ещё %d ед. энергии." % [r.name,r.extra_energy])
		elif r.extra_energy == 0 and previous_extra > 0:
			news.append("%s: окна погасли. В этом квартале расширение станции не дало дополнительной энергии." % r.name)
		s.stocks.fuel -= fuel_used
		used.fuel += fuel_used
		total_power += power
	var solar = Discoveries.output(s,1)+Grants.output(s,1)
	s.regions[1].generated_energy += solar
	var shared = Joint.gain(s,"grid")+solar
	generation[1] += shared
	base_generation[1] += shared
	total_power += shared
	s.stocks.energy = total_power
	produced.energy = total_power
	var study = Science.teach(s)
	var demand = 0
	var needs = []
	var potentials = []
	# The town's assembly workshop needs opening materials and spare grid power.
	# Existing production has priority: machinery must not silently starve farms.
	var local_capacity = IslandChapter.workshop_capacity(s)
	var partner_capacity = int(NeighbourDeals.benefit_turns(s,"academy")>0)
	var workshop_limit = local_capacity+partner_capacity
	var assembly_capacity = mini(workshop_limit,int(opening.materials)/2)
	if s.regions[1].industry == 0: assembly_capacity = 0
	# A road opening this quarter is ready for this quarter's deliveries.
	var opening_roads = {}
	for p in s.projects:
		if p.key == "roads" and p.remaining == 1:
			var district = s.regions[p.region]
			opening_roads[p.region] = district.access
			district.access = mini(100, district.access + 15)
	for r in s.regions:
		var available = int(r.access) * int(r.condition) / 100
		var greenhouses = int(r.built.school) + int(s.get("graduates",0)) + IslandChapter.greenhouses(s) if r.id == 0 else 0
		var food = (int(r.farm) + 6*greenhouses) * available / 100 * factor(s, "food") / 100
		var material = int(r.industry) * available / 100 * factor(s, "materials") / 100
		var service = int(r.service) * available / 100 * (50 + int(r.education)) / 100 * factor(s, "services") / 100
		var need = (food + 3) / 4 + material + (service + 1) / 2
		potentials.append({"food": food, "materials": material, "services": service, "energy_need": need})
		demand += need
		needs.append(need)
	var grid = Grid.dispatch(generation,needs)
	var base_grid = Grid.dispatch(base_generation,needs)
	var unit_energy = IslandChapter.unit_energy(s)
	var assembly_need = [0,assembly_capacity*unit_energy,0]
	var assembly_grid = Grid.dispatch(Grid.remaining(generation,needs,grid),assembly_need)
	var base_assembly_grid = Grid.dispatch(Grid.remaining(base_generation,needs,base_grid),assembly_need)
	var equipment = int(assembly_grid.served[1])/unit_energy
	demand += assembly_need[1]
	var grid_loss: int = grid.loss+assembly_grid.loss
	var supplied: int = grid.served.reduce(func(a,b): return a+b,0)+assembly_grid.served[1]
	var tech_power = Exchange.power(s,total_power-grid_loss-supplied)
	demand += tech_power
	supplied += tech_power
	s.stocks.energy -= tech_power
	used.energy += tech_power
	var available_power = total_power - grid_loss if supplied == demand else supplied
	var energy_ratio = mini(100, available_power * 100 / maxi(demand, 1))
	s.stocks.energy -= grid_loss
	used.energy += grid_loss
	for i in range(s.regions.size()):
		var r = s.regions[i]
		var p = potentials[i]
		var served = int(grid.served[i])
		var local_ratio = mini(100,served*100/maxi(1,p.energy_need))
		r.grid_in = grid.received[i]+assembly_grid.received[i]
		r.grid_out = grid.sent[i]+assembly_grid.sent[i]
		r.grid_gain = maxi(0,int(r.grid_in)-int(base_grid.received[i])-int(base_assembly_grid.received[i]))
		var out = {"food": int(p.food) * local_ratio / 100, "materials": int(p.materials) * local_ratio / 100, "services": int(p.services) * local_ratio / 100}
		Science.improve(s,study,i,out)
		if i==0: out.food += dried+Exchange.bonus(s,0)+Research.output(s,0)+Grants.output(s,0)+Discoveries.record(s,0).get("last",0)
		if i==2: out.services += Exchange.bonus(s,2)+Research.output(s,1)+Grants.output(s,2)+Discoveries.record(s,2).get("last",0)
		var assembled = equipment if i == 1 else 0
		for good in out:
			s.stocks[good] += out[good]
			produced[good] += out[good]
		var energy_used = served+assembled*unit_energy
		s.stocks.energy -= energy_used
		used.energy += energy_used
		var employment = mini(int(r.population) / 2, out.food / 2 + out.materials + out.services + assembled)
		wages += employment
		out.equipment = assembled
		r.last_output = out
		r.last_limit = "Энергия: обеспечено %d%% потребности" % local_ratio if local_ratio < 90 else "Доступность дорог %d%% · состояние %d%%" % [r.access, r.condition]
	# Equipment production uses opening materials, so same-turn output cannot feed itself.
	s.stocks.materials -= equipment * 2
	used.materials += equipment * 2
	s.stocks.equipment += equipment
	produced.equipment = equipment
	wages = mini(wages * 2, int(s.firms))
	move_money(s, "firms", "households", wages, "wages")
	var income_tax = wages * int(s.tax) / 100
	move_money(s, "households", "treasury", income_tax, "income_tax")
	var population = 0
	var security_upkeep = Security.upkeep(s)
	var upkeep = 16 + security_upkeep
	if s.has("heirs") and s.heirs.efficient: upkeep -= Heirs.saving(s.heirs)
	for r in s.regions:
		population += int(r.population)
		upkeep += int(r.upkeep)
	var current_interest = (int(s.debt) + 19) / 20
	var arrears_open = int(s.get("interest_arrears",0))
	var interest = current_interest+arrears_open
	var obligation = upkeep + interest
	var borrowed = maxi(0, obligation - int(s.treasury))
	borrowed = mini(borrowed, maxi(0, 300 - int(s.debt)))
	if not s.auto_credit:
		borrowed = 0
	if borrowed > 0:
		s.debt += borrowed
		move_money(s, "external", "treasury", borrowed, "emergency_loan")
		s.log.append("Для обязательных расходов взят заём %d; долг теперь %d." % [borrowed, s.debt])
	var maintenance_paid = mini(upkeep, int(s.treasury))
	move_money(s, "treasury", "firms", maintenance_paid, "upkeep")
	var interest_paid = mini(interest, int(s.treasury))
	move_money(s, "treasury", "external", interest_paid, "interest")
	s.interest_arrears = interest-interest_paid
	var unmet = obligation - maintenance_paid - interest_paid
	var unpaid_upkeep = upkeep-maintenance_paid
	if unmet > 0:
		s.log.append("Не профинансировано обязательств: %d." % unmet)
		if unpaid_upkeep > 0: s.log.append("Не хватило на содержание. Объекты изнашиваются быстрее.")
	# An explicit budget limit, paid BEFORE household purchases in rules v2.
	var promised = int(s.support_limit)
	# Profit tax arrives after shopping. Only collected wage tax can fund this option.
	if s.get("flexible_support",false):
		promised = clampi(income_tax - obligation,0,promised)
	var support = mini(promised, int(s.treasury))
	move_money(s, "treasury", "households", support, "social_support")
	var food_need = population / 5
	var shipment = Outreach.ship(s,exports)
	var relief = Solidarity.settle(s,imports,food_need,shipment)
	var parcels = relief.get("harbor",0)
	var food_available = int(s.stocks.food)
	# The market tracks food reaching families, including free parcels.
	var food_affordable = int(s.households) / 2 + parcels
	var bakery = 0
	if s.has("heirs") and s.heirs.work[0]:
		bakery = clampi(mini(food_available,food_need)-food_affordable,0,Heirs.amount(s.heirs,0))
		food_affordable += bakery
	var food_sold = mini(food_need, mini(food_available,food_affordable))
	move_money(s, "households", "firms", (food_sold-parcels-bakery) * 2, "food_purchase")
	s.stocks.food -= food_sold
	used.food += food_sold
	var service_need = population / 10
	# Every ticket uses one unit of this quarter's services. Food is bought first.
	var phase = IslandChapter.cycle(s)
	var fare = Catalog.VISITOR_FARE + phase
	var fair_open = source.has("prosperity_turn")
	var ferry_limit = IslandChapter.visitor_limit(s)
	var ferry_seats = mini(ferry_limit,int(s.stocks.services)) if fair_open and peaceful_quarter else 0
	var reserved = ferry_seats if s.get("fair_seating","residents") == "visitors" else 0
	var service_available = int(s.stocks.services) - reserved
	var service_affordable = int(s.households) / 2
	var services_sold = mini(service_need, mini(service_available,service_affordable))
	move_money(s, "households", "firms", services_sold * 2, "service_purchase")
	s.stocks.services -= services_sold
	used.services += services_sold
	if fair_open:
		var visitors = mini(ferry_seats,int(s.stocks.services))
		exports.services = visitors
		s.stocks.services -= visitors
		move_money(s,"external","firms",visitors*fare,"fair_visitors")
	var contract_receipt = NeighbourDeals.settle(s,exports)
	var academy_receipt = NeighbourDeals.settle(s,exports,"academy")
	var league_cargo = Neighbours.finish(s,shipment,relief,contract_receipt)
	var festival = Leagues.festival(league_cargo)
	if festival: move_money(s,"external","firms",2*festival.size(),"archipelago_festival")
	Outreach.remember(s,shipment,food_sold,food_need)
	var material_price = (5 if s.security.relations >= 80 and not s.security.war else 4) + phase
	if "buyers" in s.get("damage",[]): material_price -= 1
	if Catalog.trade_enabled(s.trade,"exports"):
		var material_sale = mini(20, maxi(0, int(s.stocks.materials) - Catalog.MATERIAL_RESERVE))
		s.stocks.materials -= material_sale
		exports.materials += material_sale
		move_money(s, "external", "firms", material_sale * material_price, "material_export")
	for good in league_cargo:
		s.stocks[good] += league_cargo[good]
		imports[good] += league_cargo[good]
	var material_revenue = 0
	for entry in s._ledger:
		if entry.reason in ["material_export","contract:materials"]: material_revenue += entry.amount
	var profit_tax = maxi(0, int(s.firms) - firm_open) / 10
	move_money(s, "firms", "treasury", profit_tax, "business_levy")
	var target = food_sold * 65 / maxi(food_need, 1) + services_sold * 35 / maxi(service_need, 1)
	s.wellbeing = clampi((int(s.wellbeing) * 2 + target) / 3, 0, 100)
	s.trust = clampi(int(s.trust) + (1 if target >= 80 else -2), 0, 100)
	for r in s.regions:
		r.condition = maxi(20, int(r.condition) - (3 if unpaid_upkeep > 0 else 1))
	var security_events = Security.tick(s, imports, unpaid_upkeep, commands.any(func(c): return c.type == "security" and c.get("action") in ["ceasefire","purchase"]))
	var completed = []
	for p in s.projects:
		p.remaining -= 1
		if int(p.remaining) <= 0:
			var r = s.regions[int(p.region)]
			var metric = {"power":"power","roads":"access","school":"education","repair":"condition"}[p.key]
			var was = opening_roads[p.region] if p.key == "roads" else r[metric]
			match p.key:
				"power": r.power += 24
				"school":
					r.education = mini(100, int(r.education) + 12)
					r.service += 6
				"repair": r.condition = mini(100, int(r.condition) + 20)
			r.upkeep += int(Catalog.PROJECTS[p.key].upkeep)
			r.built[p.key] += 1
			var change = {"power":"Станция готова. Мощность","roads":"Дорога открыта. Доступность","school":"Колледж открыт. Навыки","repair":"Ремонт завершён. Состояние"}[p.key]
			var timing = "Производство учтёт это на следующем ходу."
			if p.key == "roads": timing = "Доставка в этом квартале уже учла новую дорогу."
			elif p.key == "power": timing = "Первый выпуск — со следующего хода, если хватит топлива."
			news.push_front("%s: %s %d → %d. %s" % [r.name,change,was,r[metric],timing])
			s.log.append("Завершён проект «%s» в регионе %s. %s" % [Catalog.PROJECTS[p.key].name,r.name,timing])
			completed.append(p)
	for p in completed:
		s.projects.erase(p)
	var remaining = int(s.get("study_turns",0))
	if remaining > 0:
		s.study_turns = remaining-1
		if s.study_turns == 0:
			s.graduates = int(s.get("graduates",0))+1
			news.push_front("Выпускники вернулись на поля и открыли теплицу. Первый урожай — со следующего хода.")
	if int(s.get("study_turns",0)) == 0 and s.regions[1].built.school > int(s.get("graduates",0)):
		s.study_turns = 2
		news.push_front("Ребята с полей уехали в городской колледж. Через два хода они откроют теплицу дома.")
	var active = []
	for shock in s.shocks:
		shock.remaining -= 1
		if shock.remaining > 0:
			active.append(shock)
	s.shocks = active
	s.turn += 1
	Community.finish(s)
	Sea.remember(source,s,contract_receipt,shipment)
	var idea_cues = Ideas.finish(s,peaceful_quarter)
	var joint_cues = Joint.finish(s,peaceful_quarter)
	var settled_sign = {}
	if s.has("sign") and s.sign.due < s.turn:
		settled_sign = s.sign
		s.erase("sign")
	if reveal_next_event:
		if not s.has("learning_stage"): schedule_event(s)
	elif s.has("sign") and s.sign.due == s.turn:
		# A budget preview ends before the hidden weather is resolved.
		s.erase("sign")
	s.log.append(("Энергии хватает: доступно %d, нужно %d." if available_power >= demand else "Не хватает энергии: доступно %d, нужно %d. Нехватка ограничивает выпуск.") % [available_power, demand])
	s.log.append("Жители приобрели: еда %d из %d, услуги %d из %d. Благополучие: %d → %d; оно зависит от покупок, а не напрямую от ставки налога." % [food_sold, food_need, services_sold, service_need, source.wellbeing, s.wellbeing])
	s.log.append("Казна %d → %d (%+d). Налоги +%d, содержание −%d, выплаты жителям −%d, проценты −%d, решения −%d, займы +%d, погашение −%d." % [before_money, s.treasury, s.treasury - before_money, income_tax + profit_tax, maintenance_paid, support, interest_paid, command_spending, borrowed + manual_borrowed, repaid])
	if support < promised:
		s.log.append("Выплаты жителям: план %d, выплачено %d. Не хватает %d; займами социальные выплаты автоматически не покрываются." % [promised, support, promised - support])
	if royalties: s.log.append("Лицензия +%d" % royalties)
	news.append_array(decisions)
	if pact_note: news.push_front(pact_note)
	for c in commands:
		match c.type:
			"tax": news.append("Налог %d%%: из зарплат в казну поступило %d монет." % [s.tax,income_tax])
			"trade": news.append("Предприятия купили %d топлива и %d еды, продали %d материалов. Выручка %d — у предприятий." % [imports.fuel,imports.food-parcels-bridge_food-league_cargo.get("food",0),exports.materials,material_revenue])
			"support": news.append("Жителям перевели %d из запланированных %d монет на покупки." % [support,promised])
			"borrow","repay": news.append("Долг %d → %d. За квартал уплачено процентов: %d." % [source.debt,s.debt,interest_paid])
			"auto_credit": news.append("Аварийный заём %s. Автоматически занято: %d." % ["включён" if s.auto_credit else "выключен",borrowed])
	if news.is_empty() and not s.projects.is_empty():
		var p = s.projects[0]
		news.append("%s: строится %s. Осталось кварталов: %d." % [s.regions[p.region].name,Catalog.PROJECTS[p.key].name.to_lower(),p.remaining])
	var budget = "Казна %d → %d. Налоги +%d, содержание −%d, выплаты −%d, проценты −%d" % [before_money,s.treasury,income_tax+profit_tax,maintenance_paid,support,interest_paid]
	if royalties: budget += ", лицензия +%d" % royalties
	if command_spending: budget += ", решения −%d" % command_spending
	if borrowed + manual_borrowed: budget += ", займы +%d" % (borrowed+manual_borrowed)
	if repaid: budget += ", погашение −%d" % repaid
	news.append(budget+".")
	s.report = {"opening": source.stocks.duplicate(true), "command_stock_delta": command_delta, "imports": imports, "exports": exports, "produced": produced, "used": used,
		"closing": s.stocks.duplicate(), "energy_ratio": energy_ratio, "food_sold": food_sold, "food_need": food_need,
		"services_sold": services_sold, "service_need": service_need, "taxes": income_tax + profit_tax,
		"upkeep": maintenance_paid, "support": support, "interest": interest_paid, "borrowed": borrowed,
		"balance": int(s.treasury) - before_money, "command_spending": command_spending,
		"treasury_open": before_money, "treasury_close": int(s.treasury), "income_tax": income_tax, "business_levy": profit_tax,
		"manual_borrowed": manual_borrowed, "repaid": repaid, "support_limit": promised, "unmet": unmet,
		"interest_due": interest, "interest_current":current_interest,"interest_arrears_open":arrears_open,
		"upkeep_due":upkeep,"unpaid_upkeep":unpaid_upkeep,"unpaid_interest":s.interest_arrears,
		"energy_available": available_power, "energy_need": demand, "grid_loss":grid_loss, "wages": wages,
		"food_available": food_available, "food_affordable": food_affordable,
		"service_available": service_available, "service_affordable": service_affordable,
		"material_price":material_price, "security_upkeep":security_upkeep, "ledger": s._ledger.duplicate(true),"news":news}
	if s.has("heirs") and s.heirs.has("arrivals"): s.report.study = study
	if royalties: s.report.license_income = royalties
	if bakery: s.report.bakery = bakery
	if not relief.is_empty(): s.report.relief = relief
	s.report.material_revenue = material_revenue
	s.report.peaceful_quarter = peaceful_quarter
	if s.has("ventures") and peaceful_quarter and not source.report.get("peaceful_quarter",true):
		s.report.ventures_back = true
	s.report.ferry_limit = ferry_limit
	Recovery.finish(s,peaceful_quarter)
	if s._voices: s.report.voices = s._voices
	s.erase("_voices")
	var shifts = {}
	for id in NeighbourDeals.PARTNERS:
		var change = Security.relation(s,id)-Security.relation(source,id)
		if change: shifts[id] = change
	if shifts: s.report.relation_changes = shifts
	s.report.fuel_price = fuel_price
	s.report.contracts = []
	if not contract_receipt.is_empty(): s.report.contracts.append(contract_receipt)
	if not academy_receipt.is_empty(): s.report.contracts.append(academy_receipt)
	if not contract_receipt.is_empty(): s.report.contract = contract_receipt
	s.erase("_ledger")
	if not settled_sign.is_empty(): s.report.sign_result = settled_sign
	if fair_open: s.report.ferry_open = peaceful_quarter
	if ship_return: s.report.ship_return = true
	if s.get("graduates",0) > source.get("graduates",0): s.report.graduate_return = true
	if pact_note:
		s.report.pact_food = pact_food
		s.report.pact_note = pact_note
	if not source.has("island_results"): s.island_results = island_results(source)
	s.island_results = island_results(s)
	LearningPath.advance(s)
	if reveal_next_event and s.has("learning_stage"): schedule_event(s)
	if island_results(source).size() == 3 and not s.has("prosperity_turn"):
		var stable = peaceful_quarter and food_sold == food_need and budget_ready(s.report)
		s.stable_quarters = int(source.get("stable_quarters",0)) + 1 if stable else 0
		s.fair_stage = maxi(source.get("fair_stage",source.get("stable_quarters",0)),s.stable_quarters)
		if not stable:
			s.report.fair_delay = "Ярмарка ждёт мира" if not peaceful_quarter else ("Семьям не хватило еды" if food_sold < food_need else "Доходы должны покрывать счета и выплаты")
		if s.stable_quarters == 3: s.prosperity_turn = s.turn
		s.report.peaceful_quarter = peaceful_quarter
	IslandChapter.finish_investment(s)
	if s.get("chapter",{}).get("cycles",false): s.report.merge({"visitor_fare":fare,"unit_energy":unit_energy})
	s.report.workshop_capacity = workshop_limit
	if equipment>local_capacity: s.report.partner_machine = true
	Crossing.update(source,s,commands)
	s.history.append(metrics(s))
	s.report.map_conditions = applied_shocks
	if league_cargo: s.report.league_cargo = league_cargo
	if festival: s.report.miracle = festival.size()
	if bridge_food: s.report.bridge_food = bridge_food
	s.report.map_changes = MapChanges.build(source,s,map_decisions,applied_shocks,security_events)
	s.report.map_changes.append_array(idea_cues)
	s.report.map_changes.append_array(joint_cues)
	s.report.map_changes.append_array(IslandChapter.after_turn(s))
	s.report.map_changes.append_array(IslandPeople.moments(source,s))
	s.report.map_changes.append_array(NeighbourDeals.cues(s,source))
	s.report.map_changes.append_array(Solidarity.cues(s))
	if not shipment.is_empty():
		var sent = shipment.units>0
		s.report.map_changes.append(MapChanges.cue("outreach:"+shipment.id,2,"food","port",NeighbourDeals.NAMES[shipment.id],Outreach.NAMES[shipment.choice] if sent or shipment.choice=="keep" else "Груза не хватило",1 if sent else 0,"out" if sent else "stop"))
	s.report.map_changes.append_array(ResidentRequests.after_turn(s))
	IslandPeople.record_dreams(s)
	if not hold_road and s.regions[0].built.roads > source.regions[0].built.roads:
		# Keep the same paid builders and stocks; withhold only road completion.
		var alternative = step(source,commands,false,true)
		if alternative.ok:
			var r: Dictionary = alternative.state.report
			s.report.road_effect = {"food_available":r.food_available,"food_sold":r.food_sold,"food_affordable":r.food_affordable,"food_need":r.food_need}
	if not market_choice.is_empty():
		# Same opening stocks, other orders and event answer. Do not draw another event.
		var other = commands.filter(func(c): return not c.get("market",false))
		var without = step(source,other,false,hold_road)
		if without.ok:
			var bought = food_sold-without.state.report.food_sold
			var actual = {"food":signi(food_available-without.state.report.food_available),
				"bought":signi(bought),"treasury":signi(s.treasury-without.state.treasury)}
			var evidence = MarketFeedback.evidence(s.report,without.state.report)
			s.report.market_effect = {"action":"market_package" if market_count > 1 else market_choice.type,"difference":bought,"actual":actual,"evidence":evidence}
			if valid_market_trends(market_choice.get("outlook")):
				s.report.market_effect.outlook = market_choice.outlook.duplicate()
				var reasons = {}
				var expected = market_choice.get("forecast_evidence",{})
				for key in actual:
					var direction = signi(actual[key]-market_choice.outlook[key])
					if direction:
						reasons[key] = MarketFeedback.reason(key,direction,evidence,expected if expected is Dictionary else {},s.report,without.state.report)
				s.report.market_effect.reasons = reasons
	Heirs.finish(s)
	return {"ok": true, "state": s}

static func turn_limit(s: Dictionary) -> int:
	return IslandChapter.turn_limit(s)

static func schedule_event(s: Dictionary) -> void:
	if s.has("experiment_weather"):
		IslandChronicle.schedule_weather(s)
		return
	if s.has("learning_stage") and s.turn < 4: return
	var lead = s.turn % 3 == 1 and s.turn+2 <= turn_limit(s)
	var due = s.turn % 3 == 2
	if not lead and not due: return
	# Let a new capability have its own moment. An already published warning
	# is always resolved on its promised turn, even when a chapter opens.
	if lead and s.report.has("learning_unlocked") and s.has("learning_stage"): return
	var event_turn: int = s.turn+1 if lead else s.turn
	var ship_window = event_turn >= 5 and event_turn <= turn_limit(s)-3 and not s.get("ship_offered",false)
	if s.has("learning_stage"): ship_window = ship_window and event_turn >= 8 and LearningPath.level(s) >= 2
	# Reserve the first trade visit. Later, defer another possible visit only
	# if a weather observation has already given the player a decision.
	var can_trade = not s.security.war and s.stocks.food >= Catalog.GRAIN_UNITS
	if lead and ship_window and (event_turn == 5 or can_trade): return
	var deck = LearningPath.event_deck(s,Catalog.events())
	var options = deck.filter(func(e): return e.id not in s.seen)
	if options.is_empty():
		options = deck
		if due: s.seen = []
	# Only an opening with an observation uses the introductory weather pair.
	# A v0.29 save between its first two turns retains its original event draw.
	var opening = lead and (event_turn == 2 or (s.has("learning_stage") and s.seen.is_empty()))
	var pool = options.filter(func(e): return e.id in EventSigns.IDS) if opening else options
	var draw = {"rng":s.rng} if lead else s
	var card: Dictionary = pool[random_int(draw,0,pool.size()-1)]
	if lead:
		if card.id in EventSigns.IDS: s.sign = {"id":card.id,"due":event_turn,"choice":""}
		return
	if ship_window and can_trade and not s.has("sign"):
		card = Catalog.GRAIN_OFFER
		s.ship_offered = true
	if s.has("sign"):
		var sign: Dictionary = s.sign
		card = deck.filter(func(e): return e.id == sign.id)[0]
		var alternatives = options.filter(func(e): return e.kind == "opportunity")
		# Resolve the observation without reordering the main event stream.
		var weather = {"rng":s.rng}
		sign.hit = random_int(weather,0,3) != 3 or alternatives.is_empty()
		if not sign.hit:
			card = alternatives[random_int(weather,0,alternatives.size()-1)]
		elif sign.choice != "":
			if sign.choice != "protect":
				s.shocks.append({"kind":card.kind,"factor":card.factor,"remaining":card.duration})
			s.seen.append(card.id)
			return
	s.event = card.duplicate(true)
	s.seen.append(card.id)

static func epilogue(source: Dictionary, maintain: bool = false) -> Dictionary:
	var s = source.duplicate(true)
	var points = []
	var scenes = []
	var interventions = 0
	var repairs = 0
	var maintenance_spent = 0
	var legacy = []
	var seasons = []
	for i in range(40):
		var commands = []
		if IslandChapter.needs_choice(s):
			commands.append({"country":0,"turn":s.turn,"type":"chapter_choice","choice":"small" if s.chapter.stage == 0 and s.turn+2 <= turn_limit(s) else "pass","command_id":"future-chapter:%d" % i})
		if maintain and s.treasury >= 35 and s.stocks.materials >= 5 and s.stocks.equipment >= 1:
			var region_id = -1
			var lowest = 70
			for region in s.regions:
				var busy = false
				for project in s.projects:
					if project.region == region.id: busy = true
				if not busy and region.condition < lowest:
					lowest = region.condition
					region_id = region.id
			if region_id >= 0:
				commands.append({"country":0,"turn":s.turn,"type":"project","project":"repair","region":region_id,"command_id":"maintenance:%d" % i})
				repairs += 1
				maintenance_spent += 35
		if not s.event.is_empty():
			# Continue course without inventing new discretionary spending.
			commands.append({"country": 0, "turn": int(s.turn), "type": "event", "id": s.event.id, "choice": "wait", "command_id": "future:%d" % i})
		var result = step(s, commands)
		assert(result.ok)
		s = result.state
		if int(s.report.borrowed) > 0:
			interventions += 1
		var r = s.report
		seasons.append([r.food_sold == r.food_need,budget_ready(r),r.peaceful_quarter])
		if seasons.size() > 4: seasons.pop_front()
		if i in [19, 39]:
			legacy.append(seasons.duplicate(true))
			points.append(metrics(s))
			scenes.append(s.duplicate(true))
	return {"start": metrics(source), "points": points, "borrowing_turns": interventions, "repairs": repairs, "repair_spending": maintenance_spent,
		"scenes":scenes,"legacy":legacy,
		"assumptions": ("Ремонтируем, если хватает денег и материалов. " if maintain else "Без нового ремонта. ") + "Налоги, торговля и выплаты остаются прежними. Начатые стройки закончатся. Новых строек и платной помощи при событиях не будет. Это один возможный вариант будущего."}
