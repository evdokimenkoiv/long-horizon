extends RefCounted

const Ventures = preload("res://core/ventures.gd")
const IDS = ["food","college","port"]
const NEXT = ["dryer","pumps","stalls"]
const ALL = IDS + NEXT + Ventures.IDS
const TITLES = ["Яблоки для соседей","Обмен учениками","Рейс для семей","Общая сушильня","Мастерская насосов","Ярмарка у причала"] + Ventures.TITLES
const COST = [6,12,10,14,18,16]
const WHY = {
	"peace":"Вы заключили мир. Попробуем снова?",
	"food":"Вы открыли дорогу от полей к рынку.",
	"college":"Благодаря вам у нас появились занятия.",
	"port":"Вы открыли ярмарку. Гости зовут родных.",
	"delivery":"Вы уже выполнили заказ соседей."
}
const VOICES = [
	[["Отправим ящик яблок?","Раздам яблоки семьям."],["Мои яблоки на Берегу!","Семьям привезли угощение!"],["Оставлю яблоки дома.","Будем ждать обычный рейс."]],
	[["Поучимся вместе?","Покажу ребятам мастерскую."],["Я собрала первый мотор!","Мои ученики нашли друзей!"],["Буду заниматься дома.","Проведу урок без гостей."]],
	[["Позовём семьи на паром?","Я встречу их на пристани."],["Семьи снова вместе!","Встречаем родных на берегу!"],["Паром остался у причала.","Семьям придётся подождать."]],
	[["Сушить яблоки для всех?","Я найду место для печи!"],["Мы строим сушильню!","Собираю ящики для яблок."],["Оставим мою печь.","Сушим понемногу."]],
	[["Насос работает! Сделаем ещё?","Откроем мастерскую!"],["Учу ребят сборке.","Везу детали."],["Сохраню чертёж.","Детали пока у меня."]],
	[["В лавке тесно!","Позовём всех на ярмарку?"],["Ставим прилавки!","Зову мастеров с Берега."],["Останемся в лавке.","Ярмарку отложим."]]
]
const BENEFIT = ["Фермерам +6 · Берегу 6 еды","Городу до +3 навыков · Мастерам 6 монет","Порту +4 · Берегу 6 монет","Печь для фермы · Берегу 6 монет","Сборка насосов · Мастерам 6 монет","Места для лавок · Берегу 6 монет"]
const LOCAL = ["Яблоки остаются на острове.","Обмена учениками не будет.","Дополнительного рейса не будет.","Останется маленькая печь.","Останется один насос.","Семейная лавка продолжит работу."]

static func reason(s,key):
	if not s.has("sea") or s.security.war or s.turn>=Simulation.turn_limit(s): return ""
	if s.get("ideas",{}).has(key): return ""
	if key in NEXT:
		var parent = IDS[NEXT.find(key)]
		var origin = s.get("ideas",{}).get(parent,{})
		if origin.get("support",false) and origin.get("result",s.turn+1)<=s.turn: return parent
		return ""
	if key not in IDS: return ""
	var m = s.get("crossing",{})
	if m and m.peace and not m.back and Simulation.Crossing.CAST[m.key]==IDS.find(key): return "peace"
	match key:
		"food":
			if s.regions[0].built.roads: return key
			if NeighbourDeals.view(s).food_sent: return "delivery"
		"college":
			if s.regions[1].built.school or s.get("joint",{}).get("college")==0 or "academy" in s.sea.signed: return key
			if NeighbourDeals.view(s,"academy").met: return "delivery"
		"port":
			if s.has("prosperity_turn"): return key
			if NeighbourDeals.view(s).met: return "delivery"
	return ""

static func current(s):
	var first = ""
	for key in NEXT + IDS:
		var why = reason(s,key)
		if why=="peace": return key
		if why and not first: first = key
	return first

static func pending(s):
	if Ventures.pending(s): return true
	for record in s.get("ideas",{}).values():
		if record.turn>s.turn: return true
	return false

static func plan(s,c):
	var key = c.get("key")
	if key not in ALL or not c.get("support") is bool or pending(s): return "Одно решение жителей за ход."
	if key in Ventures.IDS:
		if not c.support: return "Идея сейчас недоступна."
		return Ventures.plan(s,Ventures.IDS.find(key))
	var why = reason(s,key)
	if not why: return "Идея сейчас недоступна."
	var i = ALL.find(key)
	var cost = COST[i]
	var partner = Simulation.Crossing.partner(IDS[i%3])
	var gain = 0
	var trust = 0
	if c.support:
		if s.treasury<cost: return "В казне мало монет."
		if i==0:
			if s.stocks.food<6: return "Нужно 6 порций на складе."
			s.stocks.food -= 6
		if i==1:
			gain = mini(3,100-s.regions[1].education)
			s.regions[1].education += gain
		var share = 0 if i==0 else 6
		Simulation.move_money(s,"treasury","firms",cost-share,"idea:"+key)
		if share:
			Simulation.move_money(s,"treasury","external",share,"idea:"+key)
			s.neighbours[partner].cash += share
		trust = mini(5,100-Simulation.Security.relation(s,partner))
		if s.has("sea"): Simulation.Characters.apply(s,"idea_food" if key=="food" else "idea_"+partner)
		else: Simulation.Security.adjust(s,partner,trust,0)
	if not s.has("ideas"): s.ideas = {}
	s.ideas[key] = {"turn":s.turn+1,"left":WAIT,"why":why,"support":c.support,"gain":gain,"trust":trust}
	return ""

static func cargo(s):
	var record = s.get("ideas",{}).get("food",{})
	return 6 if record and record.support and record.turn==s.turn+1 else 0

# Old saves start their three peaceful quarters on upgrade. Never guess past wars.
const WAIT = 3
const RESULTS = ["Первая партия сухофруктов","Насос для полей","Семейная лавка","Запасы на зиму","Вода на дальних полях","Первая ярмарка у моря"]
const LOCAL_RESULTS = ["Яблоки остались дома","Каждый учился дома","Две семьи на двух берегах","Домашняя сушка","Один насос","Тихий день в лавке"]
const GAINS = ["По 4 порции на каждом острове","Поля могут дать ещё 6 еды · Мастерам 6 монет","Фирмам 8 монет · Берегу 6 монет","По 8 порций на каждом острове","Поля могут дать ещё 4 еды · Мастерам 8 монет","Фирмам 14 монет · Берегу 8 монет"]
const LATER = [
	[["Лина научила меня сушить яблоки!","Высушили ваш подарок на зиму!"],["Яблоки оставила на нашем рынке.","Тот ящик до нас не доехал."]],
	[["По чертежам Тео собрала насос для полей!","Наши ученики продали первый чертёж."],["Собираю мотор по учебнику.","Мы не обменялись чертежами."]],
	[["Паром свёл наши семьи. Лавку открыли вместе!","Мы продали первые сувениры!"],["Мы не попали на тот рейс.","Наши семьи на нём не встретились."]],
	[["Запасли яблоки на зиму!","У нас тоже полные полки!"],["Сушу только для семьи.","Обходимся без печи."]],
	[["Полили дальние поля!","Мы продали ещё насосы!"],["Поливаю ближнее поле.","Новых заказов нет."]],
	[["У причала столько гостей!","Все сувениры проданы!"],["У нас постоянные гости.","Торгуем в одной лавке."]]
]

static func portions(s,offset=0):
	if due(s,"dryer",offset): return 8
	return 4 if due(s,"food",offset) else 0

static func due(s,key,offset=0):
	var r = s.get("ideas",{}).get(key,{})
	return not s.security.war and r.get("support",false) and r.get("left",WAIT)+maxi(0,r.turn-s.turn)==1+offset and not r.has("result")

static func neighbour_income(s,rows,offset=0):
	Ventures.income(s,rows,offset)
	if due(s,"pumps",offset): rows.academy.cash += 8
	if due(s,"stalls",offset): rows.harbor.cash += 8
	if due(s,"college",offset): rows.academy.cash += 6
	if due(s,"port",offset): rows.harbor.cash += 6

static func finish(s,peaceful):
	var cues = []
	if not peaceful: return cues
	for key in s.get("ideas",{}):
		var r = s.ideas[key]
		if r.turn>=s.turn or r.has("result"): continue
		r.left = r.get("left",WAIT)-1
		if r.left: continue
		r.result = s.turn
		var i = ALL.find(key)
		var title = RESULTS[i] if r.support else LOCAL_RESULTS[i]
		var detail = GAINS[i] if r.support else LOCAL[i]
		cues.append(MapChanges.cue("initiative_result:"+key,i%3,["food","school","port"][i%3],"family",title,detail,1 if r.support else 0))
	return cues

static func valid(s):
	if not s.has("ideas"): return not s.has("ventures")
	if not s.has("sea") or not s.ideas is Dictionary or s.ideas.is_empty(): return false
	var turns = []
	for key in s.ideas:
		var r = s.ideas[key]
		if (key not in IDS and key not in NEXT) or not r is Dictionary or not r.get("support") is bool: return false
		if not r.get("turn") is int or r.turn<=Simulation.Sea.FIRST or r.turn>s.turn or r.turn in turns: return false
		if key in NEXT:
			var parent = IDS[NEXT.find(key)]
			var prev = s.ideas.get(parent)
			if r.get("why")!=parent or not prev is Dictionary or prev.get("support")!=true: return false
			if not prev.get("result") is int or prev.result>=r.turn: return false
		elif r.get("why") not in [key,"peace","delivery"]: return false
		if not r.get("gain") is int or r.gain<0 or r.gain>(3 if key=="college" and r.support else 0): return false
		if not r.get("trust") is int or r.trust<0 or r.trust>(5 if r.support else 0): return false
		var left = r.get("left",WAIT)
		if not left is int or left<0 or left>WAIT or WAIT-left>s.turn-r.turn: return false
		if r.has("result")!=(left==0): return false
		if not left and (not r.result is int or r.result<r.turn+WAIT or r.result>s.turn): return false
		turns.append(r.turn)
	return Ventures.valid(s,turns)
