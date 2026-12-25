extends RefCounted

# A finished second stage meets a success from a different family.
const IDS = ["fruit_trade","orchard","lessons"]
const TITLES = ["Экспорт сухофруктов","Сад с поливом","Школа на ярмарке"]
const PAIRS = [["dryer","port"],["pumps","food"],["stalls","college"]]
const BOOST = ["stalls","dryer","pumps"]
const PARTNER = ["harbor","academy","academy"]
const ICONS = ["money","food","money"]
const COST = 8
const STORY = [
	"Мира сушит яблоки. Лев и Лина продают их гостям.",
	"Мира выращивает яблоки. Лена и Тео поставляют насосы.",
	"Лев зовёт гостей. Лена и Тео учат их собирать моторы."
]
const LOCAL = ["Фирмы · монеты +%d","Рынок · еда +%d","Семьи · монеты +%d"]
const AWAY = ["Берег · монеты +%d","Мастера · монеты +%d","Мастера · монеты +%d"]

static func done(s,key,by):
	var r = s.get("ideas",{}).get(key,{})
	return r.get("support",false) and r.get("result",by+1)<=by

static func ready(s,i,by):
	for key in PAIRS[i]:
		if not done(s,key,by): return false
	return true

static func available(s,i):
	return not s.security.war and s.turn<Simulation.turn_limit(s) and not s.get("ventures",{}).has(IDS[i]) and ready(s,i,s.turn)

static func pending(s):
	return s.turn+1 in s.get("ventures",{}).values()

static func plan(s,i):
	if not available(s,i): return "Идея сейчас недоступна."
	if s.treasury<COST: return "В казне мало монет."
	Simulation.move_money(s,"treasury","external",COST,"launch:"+IDS[i])
	if not s.has("ventures"): s.ventures = {}
	s.ventures[IDS[i]] = s.turn+1
	return ""

static func boosted(s,i,offset=0):
	if done(s,BOOST[i],s.turn): return true
	# A project completed at the end of a turn boosts the next production cycle.
	for n in offset:
		if Simulation.Ideas.due(s,BOOST[i],n): return true
	return false

const BASE = 5
const EXTRA = 3
const SHARE_GAP = 2

static func pay(s,i,offset=0):
	if s.security.war or not s.get("ventures",{}).has(IDS[i]): return 0
	return BASE + (EXTRA if boosted(s,i,offset) else 0) - s.get("damage",[]).size()

static func produce(s):
	var food = 0
	for i in IDS.size():
		var amount = pay(s,i)
		if not amount: continue
		if i==1: food += amount
		else: Simulation.move_money(s,"external","firms" if i==0 else "households",amount,"sales:"+IDS[i])
	return food

static func income(s,rows,offset):
	for i in IDS.size():
		var amount = pay(s,i,offset)
		if amount: rows[PARTNER[i]].cash += amount-SHARE_GAP

static func valid(s,turns):
	if not s.has("ventures"): return true
	if not s.ventures is Dictionary or s.ventures.is_empty(): return false
	for key in s.ventures:
		var t = s.ventures[key]
		if key not in IDS or not t is int or t>s.turn or t in turns: return false
		if not ready(s,IDS.find(key),t-1): return false
		turns.append(t)
	return true

const STOP = ["Поставки остановлены","Полив остановлен","Уроки отменены"]
const BACK = ["Поставки возобновились","Вода вернулась в сад","Уроки снова идут"]
const GROW = ["Больше заказов","Больше урожая","Больше учеников"]
const OPEN = ["Первая отправка","Первый полив","Первый урок"]

static func scene(s,i):
	var launch = s.get("ventures",{}).get(IDS[i],0)
	if not launch or launch>s.turn: return {}
	var paused = not s.report.get("peaceful_quarter",not s.security.war)
	var reopened = not paused and s.report.get("ventures_back",false) and launch<s.turn
	var grown = done(s,BOOST[i],s.turn-1)
	var caption = GROW[i] if grown else ("Работает" if launch<s.turn else OPEN[i])
	if paused: caption = STOP[i] if s.security.war else "Мир · запуск в следующий ход"
	elif reopened: caption = BACK[i]
	var damage = s.get("damage",[]).size()
	if damage and not paused: caption = "Работаем не в полную силу"
	return {"turn":s.turn,"damage":damage,"paused":paused,"grown":grown,"reopened":reopened,"caption":caption}
