class_name NeighbourDeals
extends RefCounted

const OFFERS = {
	"food":{"name":"Урожай соседям","good":"food","units":12,"price":3,"reputation":0},
	"materials":{"name":"Материалы для пристани","good":"materials","units":8,"price":5,"reputation":0},
	"equipment":{"name":"Станки партнёрам","good":"equipment","units":3,"price":9,"reputation":65}}
const PARTNERS = ["harbor","academy"]
const NAMES = {"harbor":"Маячный берег","academy":"Остров мастеров"}
const CARGO = {"harbor":"materials","academy":"equipment"}
const DREAM = {"harbor":"Пристань для семей","academy":"Мастерская для учеников"}
const RESULT = {"harbor":"Семьи с берега могут к нам приплыть. Наш порт может оказать на 4 услуги больше.","academy":"Ученики собрали для нас сеялку. Теперь мы можем собрать на 5 еды больше."}
const INTERESTS = {"harbor":"Покупает урожай и материалы. Надёжным партнёрам — топливо дешевле.","academy":"Покупает станки. За полную поставку приезжают преподаватели."}

static func offers(partner: String) -> Array:
	return ["equipment"] if partner == "academy" else ["food","materials"]

static func initial() -> Dictionary:
	return {"reputation":50,"met":0,"missed":0,"last_delivery":-10,"food_sent":0,"history":[]}

static func view(s: Dictionary, partner: String = "harbor") -> Dictionary:
	return s.get("academy",initial()) if partner == "academy" else s.get("partner",initial())

# Partners remember deliveries separately. A short deal still needs a full load.
static func premium(p: Dictionary) -> int:
	if p.history.is_empty(): return int(p.reputation>=80)
	if not p.history.back().ok: return -1
	return int(p.history.size()>=2 and p.history[-2].ok)

static func request(s: Dictionary,partner: String) -> String:
	if partner=="academy": return "equipment"
	var coast = Simulation.Neighbours.view(s,partner)
	if coast.stock<Simulation.Neighbours.TARGET: return "food"
	return "materials"

static func terms(s: Dictionary, key: String, partner: String = "harbor", trial: bool = false) -> Dictionary:
	var result: Dictionary = OFFERS[key].duplicate()
	result.price += premium(view(s,partner))-int(trial)
	return result

static func validate(s: Dictionary, key, partner = "harbor", trial = false) -> String:
	if not trial is bool: return "Выберите предложение соседа."
	if partner not in PARTNERS: return "Выберите соседа."
	if not key is String or key not in OFFERS: return "Выберите предложение соседа."
	if partner == "academy" and key != "equipment": return "Острову мастеров нужны станки."
	if view(s,partner).has("active"): return "Сначала завершите текущий договор."
	if s.security.war: return "Для нового договора нужен мир."
	if Simulation.Security.relation(s,partner) < 45: return "Для договора сначала улучшите отношения."
	if s.turn+(1 if trial else 2) > IslandChapter.turn_limit(s): return "Для двух поставок осталось мало ходов."
	if partner == "harbor" and view(s,partner).reputation < OFFERS[key].reputation: return "Сначала заслужите доверие поставками."
	return ""

static func sign(s: Dictionary, key: String, partner: String = "harbor", trial: bool = false) -> void:
	var field = "academy" if partner == "academy" else "partner"
	if not s.has(field): s[field] = initial()
	var deal = terms(s,key,partner,trial)
	deal.id = key; deal.left = 1 if trial else 2; deal.signed = s.turn
	s[field].active = deal

# Older saves start with no credit. Never guess from a truncated delivery history.
static func progress(s: Dictionary, partner: String) -> int:
	return view(s,partner).get("dream_loads",0)

static func help_neighbour(s: Dictionary, partner: String, good: String) -> void:
	var p = view(s,partner)
	if good != CARGO[partner] or progress(s,partner) == 2: return
	p.dream_loads = progress(s,partner)+1
	if p.dream_loads < 2: return
	p.dream_turn = s.turn+1
	# Production is already settled. Capacity is available from the next turn.
	if partner == "harbor": s.regions[2].service += 4
	else: s.regions[0].farm += 5

static func valid_dream(s: Dictionary, partner: String) -> bool:
	var p = view(s,partner)
	var loads = p.get("dream_loads",0)
	if not loads is int or loads < 0 or loads > 2 or loads > p.met: return false
	if loads < 2: return not p.has("dream_turn")
	return s.get("turn") is int and p.get("dream_turn") is int and p.dream_turn >= 2 and p.dream_turn <= s.turn and p.dream_turn <= p.last_delivery

static func settle(s: Dictionary, exports: Dictionary, partner: String = "harbor") -> Dictionary:
	var p = view(s,partner)
	if not p.has("active"): return {}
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
	if s.has("sea"):
		Simulation.Characters.apply(s,partner+("_ok" if complete else "_miss"))
	else: Simulation.Security.react(s,partner,"delivery" if complete else "miss")
	if complete:
		p.last_delivery = s.turn+1
		help_neighbour(s,partner,d.good)
	var receipt = {"id":d.id,"good":d.good,"units":sold,"promised":d.units,"price":d.price,"turn":s.turn+1,"ok":complete,"war":s.security.war}
	if d.signed==s.turn and d.left==1: receipt.trial = true
	if partner == "academy":
		receipt.partner = partner
		receipt.teaching = mini(2,100-s.regions[1].education) if complete else 0
		s.regions[1].education += receipt.teaching
	p.history.append(receipt)
	if p.history.size() > 6: p.history.pop_front()
	d.left -= 1
	if d.left == 0: p.erase("active")
	return receipt

# Benefits are checked at production time, before this turn's deliveries.
static func benefit_turns(s: Dictionary, id: String) -> int:
	var p = view(s,id)
	if s.security.war or Simulation.Security.relation(s,id) < 45 or p.reputation < 65 or p.met < 2: return 0
	return clampi(p.last_delivery+3-s.turn,0,3)

static func fuel_price(s: Dictionary) -> int:
	return 1 if benefit_turns(s,"harbor") else 2

static func cues(s: Dictionary, before: Dictionary) -> Array:
	var result = []
	for id in PARTNERS:
		var active = benefit_turns(s,id)>0
		if active == (benefit_turns(before,id)>0): continue
		var coast = id=="harbor"
		var note = "Теперь топливо вдвое дешевле." if coast else "Теперь цех может собрать ещё один станок за ход."
		if not active:
			if s.security.war: note = "Война остановила торговлю."
			elif Simulation.Security.relation(s,id)<45: note = "Верни отношения до 45 на переговорах."
			elif view(s,id).reputation<65: note = "Доверие упало ниже 65. Выполни заказ целиком."
			else: note = "Прошло три хода. Отправь полный груз снова."
		var title = NAMES[id] if active else ("Скидка закончилась" if coast else "Мастера уехали")
		result.append(MapChanges.cue("trade_status:"+id,2 if coast else 1,"port" if coast else "school","fuel" if coast else "equipment",title,note,1 if active else -1))
	for receipt in s.report.get("contracts",[]):
		var partner = receipt.get("partner","harbor")
		var detail = "Полная поставка укрепила доверие. Выручку получили предприятия." if receipt.ok else "Оплачен только доставленный груз. Доверие снизилось."
		if receipt.war: detail = "Война остановила рейс. Обещанная поставка сорвана."
		result.append(MapChanges.cue("partner:"+partner,2,receipt.good,"port",NAMES[partner],detail,1 if receipt.ok else -1))
		if view(s,partner).get("dream_turn",-1) == s.turn:
			var port = partner == "harbor"
			result.append(MapChanges.cue("neighbour:"+partner,2 if port else 0,receipt.good,"family" if port else "food",DREAM[partner],RESULT[partner],1))
		if receipt.get("teaching",0) > 0:
			result.append(MapChanges.cue("teachers",1,"port","school","Приехали преподаватели","Сосед получил станки. Преподаватели передали навыки городу; выпуск учтёт их на следующем ходу.",1))
	if s.report.get("partner_machine",false):
		result.append(MapChanges.cue("partner:machine",1,"school","equipment","Мастера собрали ещё один станок","Соседи помогли в цехе. Хватило и материалов, и электричества.",1))
	if s.report.get("fuel_price",2) == 1 and s.report.imports.fuel > 0:
		result.append(MapChanges.cue("partner:fuel",2,"port","fuel","Топливо от партнёра","Недавние выполненные обещания снизили цену топлива для предприятий вдвое.",1))
	return result

static func peace_interest(s: Dictionary) -> bool:
	var p = view(s,"academy" if Simulation.Security.relation(s,"academy")<Simulation.Security.relation(s,"harbor") else "harbor")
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
		if not d.get("price") is int or d.price not in [known.price-1,known.price,known.price+1] or not d.get("left") is int or d.left not in [1,2] or not d.get("signed") is int or d.signed < 0: return false
	return true

static func valid_receipt(r) -> bool:
	if not r is Dictionary or r.get("id") not in OFFERS or r.get("good") != OFFERS[r.id].good: return false
	var known = OFFERS[r.id]
	for key in ["units","promised","price","turn"]:
		if not r.get(key) is int or r[key] < 0 or r[key] > 10000: return false
	if not r.get("trial",false) is bool: return false
	var base = known.price-int(r.get("trial",false))
	if r.promised != known.units or r.price not in [base-1,base,base+1] or r.units > r.promised: return false
	if r.has("partner") and (r.partner != "academy" or r.id != "equipment"): return false
	if r.has("teaching") and (r.get("partner") != "academy" or not r.teaching is int or r.teaching < 0 or r.teaching > 2 or (not r.ok and r.teaching != 0)): return false
	return r.get("ok") is bool and r.get("war") is bool and r.ok == (r.units == r.promised) and (not r.war or r.units == 0)
