extends RefCounted

const IDS = ["clinic","classes"]
const NAMES = {"clinic":"Выездная клиника","classes":"Вечерние курсы"}
const BENEFIT = {"clinic":"На полях станет на 6 мест больше для услуг.","classes":"Во всех районах навыки вырастут на 8, до 100."}
const COST = 45
const SHARE = 30
const UPKEEP = 2

static func count_done(s: Dictionary) -> int:
	return s.get("community",{}).size()

static func deliveries(s: Dictionary, partner: String) -> int:
	var opened = s.get("community",{})
	if opened.is_empty(): return 0
	var first = opened.values()[0]
	return NeighbourDeals.view(s,partner).met-first[partner]

static func sponsor(s: Dictionary) -> String:
	if count_done(s) != 1 or s.security.war: return ""
	for partner in NeighbourDeals.PARTNERS:
		if Simulation.Security.relation(s,partner)<45: continue
		if s.has("neighbours") and Simulation.Neighbours.view(s,partner).cash < SHARE: continue
		if deliveries(s,partner) >= 2 and NeighbourDeals.view(s,partner).reputation >= 65: return partner
	return ""

static func price(s: Dictionary) -> int:
	return COST if sponsor(s).is_empty() else COST-SHARE

static func planned(s: Dictionary) -> bool:
	for stamp in s.get("community",{}).values():
		if stamp.turn > s.turn: return true
	return false

static func fund(s: Dictionary, key, quote) -> String:
	if key not in IDS or not s.has("prosperity_turn"): return "Сначала открой ярмарку."
	if s.security.war: return "Сначала нужен мир."
	if s.turn >= IslandChapter.turn_limit(s): return "Партия завершена"
	if s.get("community",{}).has(key): return "Этот проект уже оплачен."
	if planned(s): return "За ход можно открыть только один проект."
	var cost = price(s)
	if quote != cost: return "Цена изменилась. Выбери проект снова."
	if s.treasury < cost: return "В казне пока не хватает монет."
	var helper = sponsor(s)
	if not s.has("community"): s.community = {}
	s.community[key] = {"turn":s.turn+1,"partner":helper,"harbor":NeighbourDeals.view(s).met,"academy":NeighbourDeals.view(s,"academy").met}
	Simulation.move_money(s,"treasury","firms",cost,"community:"+key)
	if helper and s.has("neighbours"): s.neighbours[helper].cash -= SHARE
	if helper: Simulation.move_money(s,"external","firms",SHARE,"partner:"+helper)
	return ""

# Fund now. New facilities and their upkeep enter production together next turn.
static func finish(s: Dictionary):
	for key in s.get("community",{}):
		if s.community[key].turn != s.turn: continue
		var place = IDS.find(key)
		s.regions[place].upkeep += UPKEEP
		if key == "clinic":
			s.regions[0].service += 6
		else:
			for r in s.regions: r.education = mini(100,r.education+8)

static func valid(s: Dictionary) -> bool:
	var opened = s.get("community",{})
	if not opened is Dictionary: return false
	if opened.is_empty(): return true
	if not s.has("prosperity_turn"): return false
	var stamps = []
	for key in opened:
		var stamp = opened[key]
		if key not in IDS or not stamp is Dictionary or not stamp.get("turn") is int: return false
		if stamp.turn <= s.prosperity_turn or stamp.turn > s.turn or stamp.get("partner") not in ["","harbor","academy"]: return false
		for partner in NeighbourDeals.PARTNERS:
			if not stamp.get(partner) is int or stamp[partner]<0 or stamp[partner]>NeighbourDeals.view(s,partner).met: return false
		stamps.append(stamp)
	stamps.sort_custom(func(a,b): return a.turn < b.turn)
	if stamps[0].partner != "": return false
	if stamps.size()==2:
		var gap = stamps[1].turn-stamps[0].turn
		if gap <= 0: return false
		for partner in NeighbourDeals.PARTNERS:
			var supplied = stamps[1][partner]-stamps[0][partner]
			if supplied < 0 or supplied > gap or (stamps[1].partner == partner and supplied < 2): return false
	return true
