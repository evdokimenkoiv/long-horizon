extends RefCounted

const YEARS = 80
const LENGTH = 12
const BASE = [12,12,6]
const TITLES = ["Пекарня Аси","Мосты Тима","Рейсы Яна"]
const KEYS = ["asya","tim","yan"]

static func stats(s):
	return [s.treasury,Simulation.total_debt(s),s.wellbeing,(s.regions[0].condition+s.regions[1].condition+s.regions[2].condition)/3,s.security.relations,s.stocks.food]

static func eligible(g):
	return not g.state.has("heirs") and g.state.turn==Simulation.turn_limit(g.state) and g.alternative.is_empty() and g.queued.is_empty()

static func project(source):
	if source.has("heirs") or source.turn!=Simulation.turn_limit(source): return {}
	var s = source.duplicate(true)
	var h = {"from":s.turn,"before":stats(s),"after":[],"dream":[],"site":[],"work":[0,0,0],"won":0,"streak":0,"efficient":false,"loans":0,"repairs":0,"tax":s.tax,"taxes":0,"bills":0,"interest":0,"benefits":0,"war":s.security.war}
	for i in 3:
		h.dream.append(IslandPeople.achieved(s,i))
		h.site.append(Simulation.Leagues.find(s.get("sea",{}),i).get("funded",0))
	s.heirs = h
	# Local firms buy to a stock target and hire residents to look after assets.
	# Keep the elected tax, trading channels and credit policy.
	s.trade_rules = {"food":"reserve","fuel":"reserve"}
	if s.support_limit==35: s.flexible_support = true
	for n in YEARS:
		if s.firms>180:
			for r in s.regions:
				var units = clampi(95-r.condition,0,2 if n%4==0 else 1)
				if units:
					r.condition += units
					Simulation.move_money(s,"firms","households",units,"local_repairs")
					s.heirs.repairs += units
		var outcome = Simulation.step(s,IslandChronicle.quiet_orders(s))
		if not outcome.ok: return {}
		s = outcome.state
		s.heirs.loans += s.report.borrowed
		s.heirs.taxes += s.report.taxes
		s.heirs.bills += s.report.upkeep
		s.heirs.interest += s.report.interest
		s.heirs.benefits += s.report.support
	s.heirs.after = stats(s)
	# Only new handovers receive offers. Replaying a 0.77 continuation must stay deterministic.
	s.heirs.away = [0,0,0]
	return s

const HOST = [2,1,0]
const TRUST = 40
const BONUS = 6

static func trust(s,i):
	if i==0: return s.sea.bond
	return Simulation.Security.relation(s,Simulation.Sea.PORTS[HOST[i]])

static func deadline(h,i):
	return h.from+YEARS+(2 if h.dream[i]>0 else 1)

static func abroad(h,i):
	return h.has("away") and h.away[i]>0 and not h.work[i]

static func trained(h,i,turn):
	return h.has("away") and h.away[i]>0 and (h.work[i]-1 if h.work[i] else turn)>h.away[i]

static func crossing(h,turn):
	for i in 3:
		if h.work[i]==turn and (i==2 or h.get("away",[0,0,0])[i]): return true
	return false

static func local(h,i):
	return BASE[i]+(4 if h.dream[i]>0 else 0)+(6 if h.site[i]>0 else 0)

static func amount(h,i):
	return local(h,i)+(BONUS if h.work[i] and trained(h,i,h.work[i]) else 0)

static func preview(s,i):
	return local(s.heirs,i)+(BONUS if trained(s.heirs,i,s.turn) else 0)

static func title(c):
	return "Экономия Тима" if c.get("efficient",false) else TITLES[KEYS.find(c.choice)]

static func saving(h):
	return amount(h,1)/3

static func plan(s,c):
	var i = KEYS.find(c.get("choice"))
	if i<0 or not s.has("heirs"): return "Сначала передай остров."
	var h = s.heirs
	if s.turn<h.from+YEARS or s.turn>=Simulation.turn_limit(s): return "Партия закончилась."
	if not c.get("efficient",false) is bool or (c.get("efficient",false) and i!=1): return "Нет такого проекта."
	if h.work[i]: return "Проект уже запущен."
	if h.work.has(s.turn+1): return "За ход можно начать один семейный проект."
	if (i==2 or abroad(h,i)) and s.security.war: return "Сначала нужен мир."
	var gain = preview(s,i)
	h.work[i] = s.turn+1
	match i:
		0: pass # The bakery uses existing food at the market each quarter.
		1:
			h.efficient = c.get("efficient",false)
			if not h.efficient:
				for r in s.regions: r.condition = mini(100,r.condition+gain)
		2:
			Simulation.Security.adjust(s,"",gain,gain)
			s.sea.bond = mini(100,s.sea.bond+gain)
	return ""

static func finish(s):
	if not s.has("heirs"): return
	var h = s.heirs
	if not h.after or s.turn>h.from+YEARS+LENGTH or h.won: return
	if h.has("away") and s.report.peaceful_quarter and not s.security.war and s.turn<Simulation.turn_limit(s)-1:
		for i in 3:
			if not h.site[i] and not h.work[i] and not h.away[i] and s.turn>=deadline(h,i) and trust(s,i)>=TRUST:
				h.away[i] = s.turn
	var stable = not h.work.has(0) and s.report.peaceful_quarter and not s.security.war and s.wellbeing>=target(h)
	h.streak = h.streak+1 if stable else 0
	if h.streak==2: h.won = s.turn

static func target(h):
	return mini(80,h.after[2]+10)

static func valid(s):
	var h = s.heirs
	if not h is Dictionary or not h.get("from") is int or not s.get("sea") is Dictionary or not s.get("dreams",{}) is Dictionary: return false
	var end = maxi(Catalog.MAX_TURNS,s.chapter.started+12) if s.has("chapter") else Catalog.MAX_TURNS
	if h.from!=end or not s.get("turn") is int or s.turn<h.from+YEARS or s.turn>h.from+YEARS+LENGTH: return false
	for k in ["before","after","site","dream","work"]:
		if not h.get(k) is Array or h[k].size()!=(6 if k in ["before","after"] else 3): return false
		for n in h[k]:
			if not n is int or n<(-1 if k=="dream" else 0) or n>2147483647: return false
	if h.has("away"):
		if not h.away is Array or h.away.size()!=3: return false
		for i in 3:
			var t = h.away[i]
			if not t is int or t<0: return false
			if t and (t<deadline(h,i) or t>=h.from+YEARS+LENGTH-1 or t>s.turn or h.site[i] or (h.work[i] and t>=h.work[i])): return false
	for k in ["loans","repairs","won","tax","taxes","bills","interest","benefits"]:
		if not h.get(k) is int or h[k]<0 or h[k]>2147483647: return false
	if h.has("archive") and (not h.archive is String or h.archive.length()!=64 or not h.archive.is_valid_hex_number(false)): return false
	if not h.get("streak") is int or h.streak not in [0,1,2] or (h.streak==2)!=(h.won>0): return false
	if not h.get("efficient") is bool or (h.efficient and not h.work[1]): return false
	if not h.get("war") is bool or h.tax not in [10,20,30]: return false
	for i in 3:
		if h.dream[i]!=IslandPeople.achieved(s,i) or h.dream[i]>h.from or h.site[i]>h.from: return false
		if h.site[i]:
			if not s.sea.get("leagues") is Dictionary: return false
			var job = Simulation.Leagues.find(s.sea,i)
			if not job is Dictionary or h.site[i]!=job.get("funded",0): return false
		var t = h.work[i]
		if t and (t<=h.from+YEARS or t>s.turn or h.work.count(t)>1): return false
	return not h.won or (not h.work.has(0) and h.won>=h.work.max() and h.won<=s.turn)
