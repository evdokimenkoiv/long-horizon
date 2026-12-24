extends RefCounted

const UNITS = {"keep":0,"half":6,"gift":12,"sell":12}
const TRUST = {"keep":0,"half":8,"gift":15,"sell":4}
const NAMES = {"keep":"Оставить дома","half":"Подарить 6","gift":"Подарить 12","sell":"Продать 12"}
const RECEIPT = {"keep":"Еду оставили дома","sell":"Продажа соседям","gift":"Подарок соседям","half":"Подарок соседям"}
const RETURN = {"harbor":"Вы поделились едой в неурожай. Теперь мы привезли продукты вам!", "academy":"Вы накормили нас в неурожай. Теперь мы оплатили еду вашим семьям!"}

# Preserve orders already queued in 0.55 saves and journal snapshots.
static func partner(seed_id: int, turn: int) -> String:
	if turn not in [8,14]: return ""
	return NeighbourDeals.PARTNERS[posmod(seed_id+int(turn==14),2)]

static func request(s: Dictionary) -> String:
	if s.security.war or s.turn>=Simulation.turn_limit(s): return ""
	if not s.has("neighbours"): return partner(s.seed,s.turn)
	var target = ""
	var earliest = 3
	for id in NeighbourDeals.PARTNERS:
		var eta = Simulation.Neighbours.outlook(s,id).eta
		if eta>=0 and eta<earliest:
			target = id
			earliest = eta
	return target

static func gap(s: Dictionary,id: String) -> int:
	if not s.has("neighbours"): return 12
	return Simulation.Neighbours.outlook(s,id).gap

static func order(id: String, choice: String) -> Dictionary:
	return {"type":"outreach","partner":id,"choice":choice}

static func plan(s: Dictionary,c: Dictionary) -> String:
	var id = request(s)
	if s.has("_sea_order") or not id or c.get("partner")!=id or c.get("choice") not in UNITS or s.has("_outreach"):
		return "Сейчас нет такой просьбы."
	s._outreach = c.choice
	return ""

static func ship(s: Dictionary, exports: Dictionary) -> Dictionary:
	if not s.has("_outreach"): return {}
	var choice = s._outreach
	s.erase("_outreach")
	var id = request(s)
	if not id: return {}
	var limit = 12*mini(100,Simulation.factor(s,"imports"))/100
	var missing = gap(s,id)
	var units = mini(missing,mini(UNITS[choice],mini(limit,s.stocks.food)))
	if choice=="sell": units = mini(units,Simulation.Neighbours.view(s,id).cash/2)
	s.stocks.food -= units
	exports.food += units
	if choice=="sell": Simulation.move_money(s,"external","firms",units*2,"crisis_sale")
	return {"id":id,"choice":choice,"units":units,"turn":s.turn+1,"missing":missing,
		"lead":Simulation.Neighbours.outlook(s,id).eta if s.has("neighbours") else 0}

static func gain(choice: String, units: int) -> int:
	return (TRUST[choice]*units+UNITS[choice]/2)/maxi(1,UNITS[choice])

# Settle after ordinary orders so a missed contract cannot be hidden by a gift.
static func remember(s: Dictionary,r: Dictionary,food: int,need: int):
	if r.is_empty(): return
	var key = "partner" if r.id=="harbor" else "academy"
	if not s.has(key): s[key] = NeighbourDeals.initial()
	var p = s[key]
	r.before = p.reputation
	p.reputation = mini(100,p.reputation+gain(r.choice,r.units))
	r.after = p.reputation
	r.food = food
	r.need = need
	r.reserve = s.stocks.food
	if helped(p) and not p.has("gift_turn"): p.gift_turn = p.outreach.turn
	p.outreach = r
	if r.units>=6 and r.choice in ["half","gift"]:
		if s.has("sea"): Simulation.Characters.apply(s,"gift_"+r.id)
		else: Simulation.Security.react(s,r.id,"gift")
	if r.units>=6 and r.choice in ["half","gift"] and not p.has("gift_turn"): p.gift_turn = r.turn

static func helped(p: Dictionary) -> bool:
	return p.has("gift_turn") or p.has("outreach") and p.outreach.units>=6 and p.outreach.choice in ["half","gift"]

static func valid(s: Dictionary) -> bool:
	if s.has("_outreach"): return false
	for id in NeighbourDeals.PARTNERS:
		var p = NeighbourDeals.view(s,id)
		if p.has("gift_turn") and (not p.has("outreach") or not p.gift_turn is int or p.gift_turn<=0 or p.gift_turn>s.turn): return false
		if not p.has("outreach"): continue
		var r = p.outreach
		if not r is Dictionary or r.get("id")!=id or r.get("choice") not in UNITS: return false
		for field in ["units","turn","before","after","food","need","reserve"]:
			if not r.get(field) is int or r[field]<0 or r[field]>2147483647: return false
		if r.turn>s.turn or r.turn<1 or r.units>UNITS[r.choice]: return false
		if r.has("missing"):
			for key in ["missing","lead","neighbour_fed","neighbour_need"]:
				if not r.get(key) is int or r[key]<0 or r[key]>24: return false
			if r.lead>2 or r.missing<1 or r.units>r.missing or r.neighbour_fed>r.neighbour_need: return false
		elif partner(s.seed,r.turn-1)!=id: return false
		if r.food>r.need or r.before>100 or r.after!=mini(100,r.before+gain(r.choice,r.units)): return false
		if r.turn==s.turn and (r.after!=p.reputation or r.food!=s.report.get("food_sold") or r.reserve!=s.stocks.food): return false
	return true

static func recent(s: Dictionary) -> Dictionary:
	for id in NeighbourDeals.PARTNERS:
		var r = NeighbourDeals.view(s,id).get("outreach",{})
		if r.get("turn",-1)==s.turn: return r
	return {}
