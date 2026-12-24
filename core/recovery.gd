extends RefCounted

# A campaign lasts at most four production turns. A ceasefire avoids that turn's damage.
const KEYS = ["workers","tools","buyers"]
const ICONS = ["family","equipment","port"]
const LOSS = ["Уехали мастера","Станки износились","Ушли покупатели"]
const EFFECT = ["Услуги −10%","Выпуск материалов −10%","Цена материалов за рубежом −1"]
const ACTION = ["Вернуть мастеров","Починить станки","Вернуть покупателей"]
const PRICE = ["6 монет","4 материала","Бесплатно"]
const FIXED = ["Мастера вернулись","Станки починены","Покупатели вернулись"]

static func valid(s):
	if s.has("_rebuilt"): return false
	if s.has("prewar"):
		if not s.prewar is Dictionary or s.prewar.size()!=2: return false
		for id in NeighbourDeals.PARTNERS:
			if not s.prewar.get(id) is int or s.prewar[id]<0 or s.prewar[id]>100: return false
	if not s.has("damage"): return true
	if not s.damage is Array or s.damage.is_empty() or s.damage.size()>3: return false
	for key in s.damage:
		if key not in KEYS or s.damage.count(key)!=1 or s.turn<KEYS.find(key)+2: return false
	return true

static func plan(s,key):
	if s.security.war: return "Сначала нужен мир."
	if s.has("_rebuilt"): return "Одно дело за ход."
	if key not in KEYS or key not in s.get("damage",[]): return "Это уже исправлено."
	match key:
		"workers":
			if s.treasury<6: return "В казне мало монет."
			Simulation.move_money(s,"treasury","households",6,"rebuild")
		"tools":
			if s.stocks.materials<4: return "Нужно 4 материала на складе."
			s.stocks.materials -= 4
	s.damage.erase(key)
	if s.damage.is_empty(): s.erase("damage")
	s._rebuilt = key
	if s.has("sea"): Simulation.Characters.apply(s,"rebuild")
	else: Simulation.Security.adjust(s,"",2,0)
	return ""

static func gap(s,id):
	return maxi(0,s.get("prewar",{}).get(id,0)-Simulation.Security.relation(s,id))

static func finish(s,peaceful):
	# Apply new damage after production. Use the completed quarter even when
	# Security.tick has just ended the war automatically.
	if peaceful:
		if s.has("prewar") and not gap(s,"harbor") and not gap(s,"academy"):
			s.report.trust_restored = true
			s.erase("prewar")
		if s.has("_rebuilt"):
			s.report.rebuilt = s._rebuilt
			s.erase("_rebuilt")
		return
	var n = s.security.elapsed
	s.report.war_turn = n
	if n<2: return
	var key = KEYS[n-2]
	if not s.has("damage"): s.damage = []
	if key not in s.damage:
		s.damage.append(key)
		s.report.damage_added = key
	if s.has("sea"): Simulation.Characters.apply(s,"loss")
	else: Simulation.Security.adjust(s,"",-2,0)
