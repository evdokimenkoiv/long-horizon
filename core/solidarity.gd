extends RefCounted

const LIMIT = 12
const CRISIS = 6
const THANKS = {"harbor":"Вы помогли построить пристань. С неё мы отправили еду вашим семьям!", "academy":"На ваших станках мы заработали деньги и купили еду вашим семьям!"}
const TITLE = {"harbor":"Помогли с пристанью → получили еду", "academy":"Дали станки → соседи купили нам еду"}

static func reason(s: Dictionary, id: String) -> String:
	var p = NeighbourDeals.view(s,id)
	if not p.has("dream_turn") and not Simulation.Outreach.helped(p): return "Сначала помоги соседу исполнить мечту."
	if p.has("relief"): return "Сосед уже помог в этой партии."
	if s.security.war: return "Сначала нужен мир."
	if Simulation.Security.relation(s,id) < 45: return "Улучши отношения до 45 на переговорах."
	if p.reputation < 65: return "Верни доверие до 65 полными поставками."
	return ""

# Both gaps are measured before relief. A free parcel cannot also earn a voucher.
static func settle(s: Dictionary, imports: Dictionary, need: int, shipment: Dictionary = {}) -> Dictionary:
	var stock = mini(need,s.stocks.food)
	var paid = mini(stock,int(s.households)/2)
	# Sending supplies cannot create eligibility for rescue or recycle a gift.
	var original = mini(need,s.stocks.food+shipment.get("units",0))
	if need-mini(original,int(s.households)/2) < CRISIS: return {}
	var aid = {}
	for id in NeighbourDeals.PARTNERS:
		if reason(s,id) or id==shipment.get("id",""): continue
		var p = NeighbourDeals.view(s,id)
		var amount = mini(LIMIT,stock-paid)
		if id == "harbor":
			amount = mini(need-original,LIMIT*mini(100,Simulation.factor(s,"imports"))/100)
		amount = mini(amount,Simulation.Neighbours.capacity(s,id))
		if amount <= 0: continue
		if id == "harbor":
			imports.food += amount
			s.stocks.food += amount
		else:
			Simulation.move_money(s,"external","households",amount*2,"academy_vouchers")
		p.relief = {"turn":s.turn+1,"units":amount,"trust":p.reputation,"before":paid,"need":need}
		if Simulation.Outreach.helped(p): p.relief.gift_turn = p.get("gift_turn",p.outreach.turn)
		aid[id] = amount
	for id in aid:
		NeighbourDeals.view(s,id).relief.after = paid+aid.get("harbor",0)+aid.get("academy",0)
	return aid

static func valid(s: Dictionary) -> bool:
	var aid = s.report.get("relief",{})
	if not aid is Dictionary: return false
	for id in aid:
		if id not in NeighbourDeals.PARTNERS or not aid[id] is int: return false
	for id in NeighbourDeals.PARTNERS:
		var p = NeighbourDeals.view(s,id)
		if not p.has("relief"):
			if aid.has(id): return false
			continue
		var r = p.relief
		if not r is Dictionary: return false
		if r.has("gift_turn"):
			if not Simulation.Outreach.helped(p) or r.gift_turn!=p.get("gift_turn",p.outreach.turn) or not r.gift_turn is int: return false
		elif not p.has("dream_turn"): return false
		if not r.get("turn") is int or r.turn <= r.get("gift_turn",p.get("dream_turn",0)) or r.turn > s.turn: return false
		if not r.get("trust") is int or r.trust < 65 or r.trust > 100: return false
		if not r.get("units") is int or r.units < 1 or r.units > LIMIT: return false
		for key in ["before","after","need"]:
			if not r.get(key) is int or r[key] < 0 or r[key] > 10000: return false
		if r.after > r.need or r.need-r.before < CRISIS or r.after-r.before < r.units or r.after-r.before > LIMIT*2: return false
		if (r.turn == s.turn) != aid.has(id): return false
		if aid.has(id):
			if r.units != aid[id] or r.need != s.report.get("food_need") or r.after != s.report.get("food_sold"): return false
			if r.after-r.before != aid.get("harbor",0)+aid.get("academy",0): return false
	return true

static func title(p: Dictionary,id: String) -> String:
	return "Помогли в неурожай → соседи выручили" if p.relief.has("gift_turn") else TITLE[id]

static func thanks(p: Dictionary,id: String) -> String:
	return Simulation.Outreach.RETURN[id] if p.relief.has("gift_turn") else THANKS[id]

static func cues(s: Dictionary) -> Array:
	var result = []
	for id in s.report.get("relief",{}):
		var p = NeighbourDeals.view(s,id)
		result.append(MapChanges.cue("relief:"+id,0,"port" if id=="harbor" else "money","food",title(p,id),thanks(p,id),1,"in"))
	return result
