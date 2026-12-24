extends RefCounted

# One payment per island, then visiting customers pay the partner islands.
# Order in both vectors: home, lighthouse, masters, grain.
const ITEMS = {
	"bridge":{"title":"Мост","icon":"roads","cost":[24,10,8,10],"gain":[4,2,1,4],"effect":"+4 еды"},
	"grid":{"title":"Энергосеть","icon":"power","cost":[30,12,14,6],"gain":[10,3,4,1],"effect":"+10 энергии"},
	"college":{"title":"Университет","icon":"school","cost":[20,6,16,8],"gain":[2,1,5,2],"effect":"+2 к навыкам города"},
	"port":{"title":"Большой порт","icon":"port","cost":[32,16,10,8],"gain":[8,5,2,2],"effect":"+8 фирмам"}
}
const RESERVE = [24,24,20]
const LABELS = ["Мы","Берег","Мастера","Хлебный"]

static func partners(s):
	return [s.neighbours.harbor,s.neighbours.academy,s.sea]

static func ties(s):
	return [Simulation.Security.relation(s,"harbor"),Simulation.Security.relation(s,"academy"),s.sea.bond]

static func plan(s,c) -> String:
	if not s.has("sea") or s.security.war: return "Сначала нужен мир."
	if not ITEMS.has(c.get("choice")): return "Нет такой стройки."
	if s.turn+2>=Simulation.turn_limit(s): return "До конца партии нужно ещё три хода."
	var jobs = s.get("joint",{})
	if jobs.has(c.choice): return "Уже построено или строится."
	if 1 in jobs.values() or 2 in jobs.values(): return "Сначала закончим общую стройку."
	var cost = ITEMS[c.choice].cost
	if s.treasury<cost[0]: return "В казне мало монет."
	if ties(s).min()<45: return "Нужны отношения от 45 с каждым соседом."
	var rows = partners(s)
	for i in 3:
		if rows[i].cash<cost[i+1]+RESERVE[i]: return "Соседу не хватит денег на случай беды."
	Simulation.move_money(s,"treasury","external",cost[0],"joint:"+c.choice)
	for i in 3: rows[i].cash -= cost[i+1]
	jobs[c.choice] = 2
	s.joint = jobs
	return ""

static func gain(s,key):
	return ITEMS[key].gain[0] if not s.security.war and s.get("joint",{}).get(key)==0 else 0

static func pay_partners(jobs,rows,elapsed=0):
	for key in jobs:
		if jobs[key]<=elapsed:
			for i in 3: rows[i].cash += ITEMS[key].gain[i+1]

static func finish(s,peaceful):
	var cues = []
	if not s.has("joint") or not peaceful: return cues
	pay_partners(s.joint,partners(s))
	for key in s.joint:
		var item = ITEMS[key]
		if s.joint[key]>0:
			s.joint[key] -= 1
			if s.joint[key]==0:
				cues.append(MapChanges.cue("opened:"+key,2,"flag",item.icon,item.title,"Готово! Первая польза со следующего мирного хода.",1))
		else:
			var icon = {"bridge":"food","grid":"energy","college":"school","port":"money"}[key]
			var detail = {"bridge":"По мосту бесплатно ещё 4 еды.","grid":"+10 энергии","college":"Студенты учатся до 100 навыков.","port":"+8 фирмам"}[key]
			cues.append(MapChanges.cue("shared:"+key,2 if key in ["bridge","port"] else 1,item.icon,icon,item.title,detail,1,"in"))
	return cues

static func valid(s):
	if not s.has("joint"): return true
	if not s.has("sea") or not s.joint is Dictionary or s.joint.is_empty(): return false
	for key in s.joint:
		if not ITEMS.has(key) or not s.joint[key] is int or s.joint[key] not in [0,1]: return false
	return s.joint.values().count(1)<=1
