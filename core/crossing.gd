extends RefCounted

# Keep one personal memory of the most recent campaign, even after the
# opponent is removed from military state. Only real receipts close an order.
const CAST = {"food":0,"materials":2,"equipment":1,"port":2,"college":1}
const VOICES = {
	"port":[
		["Мой причал опустеет.","Я не привезу гостей."],
		["Я всё высматриваю парус Лины.","Лев, я не могу приплыть."],
		["Готовлю причал к рейсу.","Собираю пассажиров."],
		["Вижу парус Лины!","Лев, встречай гостей!"]],
	"college":[
		["Мы пропустим занятия.","Я не смогу вести уроки."],
		["Тео, я застряла на задаче.","Не могу помочь Лене на уроке."],
		["Собираю тетради.","Готовлю новый урок."],
		["Теперь я поняла, Тео!","Лена сама нашла решение!"]],
	"food":[
		["Не отправлю урожай.","Не получу ваши яблоки."],
		["Кому теперь продать яблоки?","Дети ждут яблоки Миры."],
		["Хочу снова продать урожай.","Жду всю партию яблок."],
		["Урожай дошёл до рынка!","Дети, яблоки Миры приехали!"]],
	"materials":[
		["Не смогу отправить груз.","Не получу доски для причала."],
		["Не могу выйти в рейс.","Ищу доски для причала."],
		["Готовлю груз к отправке.","Жду доски для причала."],
		["Доставил весь груз!","Доски на причале!"]],
	"equipment":[
		["Не смогу отправить станки.","Не получу ваши станки."],
		["Станки не отправить.","Учим ребят без ваших станков."],
		["Готовлю станки к отправке.","Жду станки для учеников."],
		["Наши станки у мастеров!","Ученики уже за станками!"]]
}

static func choose(s,id):
	var p = NeighbourDeals.view(s,id)
	if p.has("active"): return p.active.good
	var shared = "college" if id=="academy" else "port"
	if s.get("joint",{}).get(shared)==0: return shared
	if id=="academy": return "equipment"
	return "food" if p.get("food_sent",0)>0 else "materials"

static func partner(key):
	return "academy" if key in ["college","equipment"] else "harbor"

static func update(before,s,commands):
	var id = before.security.get("opponent","")
	var started = false
	for c in commands:
		if c.type=="security" and c.action=="campaign":
			id = c.get("partner","")
			started = true
	if started and not s.report.peaceful_quarter: s.erase("crossing")
	if not s.report.peaceful_quarter and id in NeighbourDeals.PARTNERS:
		if not s.has("crossing"):
			var key = choose(before,id)
			for r in s.report.contracts:
				if r.get("partner","harbor")==id: key = r.good
			s.crossing = {"key":key,"start":s.turn,"peace":0,"back":0}
	if not s.has("crossing"): return
	var m = s.crossing
	if s.security.war: return
	if not m.peace: m.peace = s.turn
	if not s.report.peaceful_quarter or m.back: return
	if m.key in ["port","college"]:
		if before.get("joint",{}).get(m.key)==0: m.back = s.turn
	else:
		for r in s.report.contracts:
			if r.ok and r.good==m.key and r.get("partner","harbor")==partner(m.key): m.back = s.turn

static func valid(s):
	if not s.has("crossing"): return true
	var m = s.crossing
	if not m is Dictionary or not CAST.has(m.get("key")): return false
	for field in ["start","peace","back"]:
		if not m.get(field) is int or m[field]<0 or m[field]>s.turn: return false
	if not m.start or (m.peace==0)!=s.security.war: return false
	if m.peace and m.peace<m.start or m.back and (not m.peace or m.back<m.peace): return false
	if m.key in ["port","college"] and s.get("joint",{}).get(m.key)!=0: return false
	return not s.security.war or s.security.get("opponent","")==partner(m.key)
