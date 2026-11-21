class_name NeighbourDeals
extends RefCounted

const OFFERS = {
	"food":{"name":"Урожай соседям","good":"food","units":12,"price":3,"reputation":0},
	"materials":{"name":"Материалы для пристани","good":"materials","units":8,"price":5,"reputation":0},
	"equipment":{"name":"Станки партнёрам","good":"equipment","units":3,"price":9,"reputation":65}}

static func initial() -> Dictionary:
	return {"reputation":50,"met":0,"missed":0,"last_delivery":-10,"food_sent":0,"history":[]}

static func view(s: Dictionary) -> Dictionary:
	return s.get("partner",initial())

static func terms(s: Dictionary, key: String) -> Dictionary:
	var result: Dictionary = OFFERS[key].duplicate()
	result.price += 1 if view(s).reputation >= 80 else 0
	return result

static func validate(s: Dictionary, key) -> String:
	if not key is String or key not in OFFERS: return "Выберите предложение соседа."
	if view(s).has("active"): return "Сначала завершите текущий договор."
	if s.security.war: return "Для нового договора нужен мир."
	if s.security.relations < 45: return "Для договора сначала улучшите отношения."
	if s.turn+2 > IslandChapter.turn_limit(s): return "Для двух поставок осталось мало ходов."
	if view(s).reputation < OFFERS[key].reputation: return "Сначала заслужите доверие поставками."
	return ""

static func sign(s: Dictionary, key: String) -> void:
	if not s.has("partner"): s.partner = initial()
	var deal = terms(s,key)
	deal.id = key; deal.left = 2; deal.signed = s.turn
	s.partner.active = deal

static func settle(s: Dictionary, exports: Dictionary) -> Dictionary:
	if not s.has("partner") or not s.partner.has("active"): return {}
	var p: Dictionary = s.partner
	var d: Dictionary = p.active
	var reserve = TradePolicy.demand(s,"food") if d.good == "food" else (Catalog.MATERIAL_RESERVE if d.good == "materials" else 4)
	var sold = mini(d.units,maxi(0,s.stocks[d.good]-reserve)) if not s.security.war else 0
	var amount = sold*d.price
	s.stocks[d.good] -= sold
	exports[d.good] += sold
	if d.good == "food": p.food_sent = p.get("food_sent",0)+sold
	Simulation.move_money(s,"external","firms",amount,"contract:"+d.good)
	var complete = sold == d.units
	p.reputation = clampi(p.reputation+(8 if complete else -12),0,100)
	p.met += 1 if complete else 0
	p.missed += 0 if complete else 1
	s.security.relations = clampi(s.security.relations+(2 if complete else -4),0,100)
	if complete: p.last_delivery = s.turn+1
	var receipt = {"id":d.id,"good":d.good,"units":sold,"promised":d.units,"price":d.price,"turn":s.turn+1,"ok":complete,"war":s.security.war}
	p.history.append(receipt)
	if p.history.size() > 6: p.history.pop_front()
	d.left -= 1
	if d.left == 0: p.erase("active")
	return receipt

static func peace_interest(s: Dictionary) -> bool:
	var p = view(s)
	return p.reputation >= 65 and p.met >= 2 and p.last_delivery >= s.turn-1

static func valid(p) -> bool:
	if not p is Dictionary: return false
	for key in ["reputation","met","missed","last_delivery"]:
		if not p.get(key) is int or p[key] < (-10 if key == "last_delivery" else 0) or p[key] > 10000: return false
	if p.reputation > 100 or not p.get("history") is Array or p.history.size() > 6: return false
	if not p.get("food_sent",0) is int or p.get("food_sent",0) < 0 or p.get("food_sent",0) > 10000: return false
	for r in p.history:
		if not valid_receipt(r): return false
	if p.has("active"):
		var d = p.active
		if not d is Dictionary or d.get("id") not in OFFERS: return false
		var known = OFFERS[d.id]
		for key in ["name","good","units","reputation"]:
			if d.get(key) != known[key]: return false
		if not d.get("price") is int or d.price not in [known.price,known.price+1] or not d.get("left") is int or d.left not in [1,2] or not d.get("signed") is int or d.signed < 0: return false
	return true

static func valid_receipt(r) -> bool:
	if not r is Dictionary or r.get("id") not in OFFERS or r.get("good") != OFFERS[r.id].good: return false
	var known = OFFERS[r.id]
	for key in ["units","promised","price","turn"]:
		if not r.get(key) is int or r[key] < 0 or r[key] > 10000: return false
	if r.promised != known.units or r.price not in [known.price,known.price+1] or r.units > r.promised: return false
	return r.get("ok") is bool and r.get("war") is bool and r.ok == (r.units == r.promised) and (not r.war or r.units == 0)
