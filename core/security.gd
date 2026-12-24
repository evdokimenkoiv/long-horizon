extends RefCounted

# Unaddressed orders from old saves retain their shared effect.
const REACTIONS = {"purchase":[6,2],"talk":[15,3],"campaign":[-35,-12],"ceasefire":[10,4],"delivery":[2,1],"miss":[-4,-2],"gift":[4,2]}

static func relation(s: Dictionary,id: String) -> int:
	return s.security.get("ties",{}).get(id,s.security.relations)

static func adjust(s: Dictionary,id: String,direct: int,observer: int):
	var m = s.security
	if id=="" and not m.has("ties"):
		m.relations = clampi(m.relations+direct,0,100)
		return
	var ties = {}
	for other in NeighbourDeals.PARTNERS:
		ties[other] = clampi(relation(s,other)+(direct if id=="" or other==id else observer),0,100)
	m.ties = ties
	# Joint pacts, open-market premium and border safety depend on the weaker link.
	m.relations = mini(ties.harbor,ties.academy)

static func react(s: Dictionary,id: String,kind: String):
	if s.has("sea") and id in NeighbourDeals.PARTNERS and kind in Simulation.Characters.DIPLOMACY:
		Simulation.Characters.apply(s,kind+":"+id)
		return
	var effects = REACTIONS[kind]
	adjust(s,id,effects[0],effects[1])

const ACTIONS = {
	"food_pact": {"name":"Договор о поставках", "cost":0, "equipment":0, "effect":"Сосед поставляет еду три квартала.", "detail":"Каждый квартал предприятия могут купить до 12 ед. еды по 2 монеты. Поставки начинаются в ход подписания. Война прекращает договор."},
	"recruit": {"name":"Набрать войска", "cost":35, "equipment":2, "effect":"Армия +12 · дисциплина −5", "detail":"Больше солдат — дороже армия. Каждые 6 бойцов стоят казне 1 монету за ход. Всего можно набрать 60."},
	"train": {"name":"Обучить армию", "cost":15, "equipment":0, "effect":"Дисциплина +20", "detail":"Обученная армия лучше защищает границу. Без новых тренировок дисциплина падает каждый ход: на 1 в мире, на 6 на войне."},
	"talk": {"name":"Переговоры", "cost":20, "equipment":0, "effect":"Отношения +15", "detail":"При отношениях от 80 свободная продажа материалов приносит на монету больше. Доход получают предприятия. Во время войны сначала нужно прекратить огонь."},
	"purchase": {"name":"Выкупить груз", "cost":100, "equipment":0, "effect":"Нам 24 материала и 4 станка", "detail":"Сосед получает 100 монет. Новый груз через 8 ходов."},
	"campaign": {"name":"Начать военный поход", "cost":25, "equipment":0, "effect":"4 квартала · содержание +12/кв.", "detail":"Нужно от 24 бойцов. Во время войны: мощности еды, материалов и услуг −20%, импорт топлива и еды −50%. Успех при прогрессе от 55: спорный склад даёт 24 материала и 4 оборудования. Отношения с целью −35, со вторым островом −12. Территории не присоединяются."},
	"ceasefire": {"name":"Прекратить огонь", "cost":0, "equipment":0, "effect":"Конец кампании · отношения +10", "detail":"Война закончится без добычи. На следующем ходу торговля и производство вернутся к мирным правилам. Солдат всё ещё нужно оплачивать."},
	"reintegrate": {"name":"Вернуть солдат к работе", "cost":20, "equipment":0, "effect":"Армия −12 · дисциплина +10", "detail":"В мирное время часть солдат возвращается к работе. Армия станет дешевле, но слабее. Учти отношения с соседом."}
}

static func initial() -> Dictionary:
	return {"army":0,"discipline":70,"relations":60,"war":false,"elapsed":0,"progress":0,"cooldown":0,"last":"Сосед настроен нейтрально. Можно торговать и договариваться."}

static func strength(s: Dictionary) -> int:
	return int(s.security.army) * int(s.security.discipline) / 100

static func upkeep(s: Dictionary) -> int:
	return (int(s.security.army)+5)/6 + (12 if s.security.war else 0)

static func validate(s: Dictionary, action, partner="") -> String:
	if partner!="" and (partner not in NeighbourDeals.PARTNERS or action not in ["talk","campaign","purchase"]): return "Выберите соседа."
	if not action is String or not ACTIONS.has(action): return "Неизвестное решение безопасности."
	var d = ACTIONS[action]
	var m = s.security
	if s.treasury < d.cost: return "Не хватает денег для этого решения."
	if s.stocks.equipment < d.equipment: return "Не хватает оборудования."
	match action:
		"recruit":
			if m.army > 48: return "Армия уже близка к пределу 60."
		"train":
			if m.army == 0 or m.discipline >= 100: return "Нужна армия с дисциплиной ниже 100."
		"talk":
			if m.war: return "Сначала прекратите огонь."
			if relation(s,partner) >= 100: return "Отношения уже на максимуме."
		"food_pact":
			if m.war: return "Сначала прекратите огонь."
			if m.get("pact_turns",0) > 0: return "Договор уже действует."
			if m.relations < 60: return "Сначала проведите переговоры. Нужно 60 отношений."
		"purchase":
			if not partner: return "Выберите соседа."
			if m.war: return "Сначала прекратите огонь."
			if m.cooldown>0: return "Склад пока пуст."
			if relation(s,partner)<45: return "Сначала поговори с соседом. Нужно 45 доверия."
		"campaign":
			if m.war: return "Кампания уже идёт."
			if m.cooldown > 0: return "До новой кампании: %d кв." % m.cooldown
			if m.army < 24: return "Для кампании нужно не менее 24 бойцов."
		"ceasefire":
			if not m.war: return "Сейчас нет войны."
		"reintegrate":
			if m.war or m.army == 0: return "Возвращение солдат доступно в мирное время при наличии армии."
	return ""

static func apply(s: Dictionary, action: String, partner="") -> void:
	var m = s.security
	match action:
		"recruit": m.army += 12; m.discipline = maxi(0,m.discipline-5)
		"train": m.discipline = mini(100,m.discipline+20)
		"talk": react(s,partner,action)
		"food_pact": m.pact_turns = 3
		"purchase":
			if not s.has("neighbours"): s.neighbours = Simulation.Neighbours.initial(s.seed)
			s.neighbours[partner].cash += ACTIONS.purchase.cost
			s.stocks.materials += 24
			s.stocks.equipment += 4
			m.cooldown = 8
			react(s,partner,action)
		"campaign":
			m.erase("pact_turns")
			m.war = true; m.elapsed = 0; m.progress = 0
			if partner: m.opponent = partner
			react(s,partner,action)
		"ceasefire":
			m.war = false; m.cooldown = 8
			react(s,m.get("opponent",""),action)
			m.erase("opponent")
		"reintegrate": m.army = maxi(0,m.army-12); m.discipline = mini(100,m.discipline+10)
	m.last = ACTIONS[action].name + ": " + ACTIONS[action].effect

static func tick(s: Dictionary, imports: Dictionary, unpaid: int, new_cooldown: bool = false) -> Array:
	var m = s.security
	var events = []
	if m.cooldown > 0 and not new_cooldown: m.cooldown -= 1
	if m.war:
		m.elapsed += 1
		var gain = clampi((strength(s)-18)/2+12,3,30)
		m.progress = mini(100,m.progress+gain)
		m.army = maxi(0,m.army-3)
		m.discipline = maxi(0,m.discipline-6)
		m.last = "Кампания %d/4 · прогресс %d/55 · потери 3 бойца" % [m.elapsed,m.progress]
		events.append(MapChanges.cue("security:campaign",0,"shield","money","Кампания продолжается","Армия несёт потери и требует содержания. Производство и импорт ограничены.",-1,"alert"))
		if m.elapsed >= 4 or m.army == 0:
			var won = m.progress >= 55 and m.army > 0
			m.war = false
			m.erase("opponent")
			m.cooldown = 8
			if won:
				s.stocks.materials += 24; s.stocks.equipment += 4
				imports.materials += 24; imports.equipment += 4
				m.last = "Кампания успешна: склад +24 материала, +4 оборудования. Армия остаётся на содержании."
				events.append(MapChanges.cue("security:won",0,"shield","equipment","Кампания завершена","Получены материалы и оборудование со склада. Армия остаётся на содержании."))
			else:
				s.regions[0].condition = maxi(20,s.regions[0].condition-8)
				m.last = "Кампания не удалась. Награды нет; состояние приграничного региона −8."
				events.append(MapChanges.cue("security:lost",0,"shield","repair","Кампания не удалась","Награды нет. Пострадали приграничные объекты.",-1,"alert"))
	elif m.army > 0:
		m.discipline = maxi(0,m.discipline-1)
	if unpaid > 0 and m.army > 0: m.discipline = maxi(0,m.discipline-8)
	if not m.war and m.army >= 8 and m.discipline < 40:
		s.regions[0].condition = maxi(20,s.regions[0].condition-3)
		m.last = "Низкая дисциплина: беспорядки армии. Состояние приграничного региона −3."
		events.append(MapChanges.cue("security:unrest",0,"shield","repair","Беспорядки армии","Низкая дисциплина привела к повреждению объектов. Помогут обучение и возвращение солдат к работе.",-1,"alert"))
	if not m.war and m.cooldown == 0 and m.relations < 35 and strength(s) < 18 and (s.turn+1)%4 == 0:
		if NeighbourDeals.peace_interest(s):
			m.last = "Сосед сохранил торговый мир: надёжные поставки важнее налёта."
			events.append(MapChanges.cue("security:trade_peace",2,"port","shield","Торговый мир","Недавние выполненные поставки удержали торгового соседа от налёта.",1))
		else:
			s.regions[0].condition = maxi(20,s.regions[0].condition-6)
			m.last = "Пограничный налёт: слабая оборона и плохие отношения. Состояние региона −6."
			events.append(MapChanges.cue("security:raid",0,"shield","repair","Налёт на границе","Плохие отношения и слабая оборона привели к налёту. Пострадали приграничные объекты.",-1,"alert"))
	if not events.is_empty(): s.log.append(m.last)
	return events

static func valid(m) -> bool:
	if not m is Dictionary or not m.get("war") is bool or not m.get("last") is String: return false
	if m.has("opponent") and (not m.war or m.opponent not in NeighbourDeals.PARTNERS or not m.has("ties")): return false
	if m.has("ties"):
		if not m.ties is Dictionary or m.ties.size()!=2: return false
		for id in NeighbourDeals.PARTNERS:
			if not m.ties.get(id) is int or m.ties[id]<0 or m.ties[id]>100: return false
		if m.get("relations")!=mini(m.ties.harbor,m.ties.academy): return false
	if m.has("pact_turns") and (not m.pact_turns is int or m.pact_turns < 1 or m.pact_turns > 3 or m.war): return false
	for key in ["army","discipline","relations","elapsed","progress","cooldown"]:
		if not m.get(key) is int or m[key] < 0: return false
	return m.army <= 60 and m.discipline <= 100 and m.relations <= 100 and m.elapsed <= 4 and m.progress <= 100 and m.cooldown <= 8 and (not m.war or (m.elapsed < 4 and m.army > 0))
