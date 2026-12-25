extends RefCounted

const Ties = preload("res://core/port_ties.gd")
const KEYS = ["grain","tools","shipyard"]
const PAIRS = [[0,2],[1,2],[0,1]]
const NAMES = ["Зерновой путь","Агромастерская","Верфь"]
const GOODS = ["food","equipment","materials"]
const CARGO = [3,1,3]
const COST = [12,16,14]
# Visiting traders pay for supplies, repair work and freight on the new route.
const EXTRA = [[2,1,3],[1,3,2],[3,2,1]]

const SITES = ["Общий амбар","Школа инженеров","Торговый порт"]
const BUILD = [8,10,12]
const BONUS = [2,1,2]
# Additional wages from bigger orders, indexed by harbour, academy, grain island.
const WAGES = [[1,1,2],[1,2,1],[2,1,1]]

# A buyer from outside the archipelago pays only for routes that actually
# delivered together. The same calculation runs in the neighbour forecast.
static func festival(cargo):
	var routes = []
	for i in 3:
		if cargo.get(GOODS[i],0)>CARGO[i]: routes.append(i)
	return routes if routes.size()>=2 else []

static func proposed(job):
	return job.get("runs",0)>=2 and not job.has("funded")

static func offered(s,job):
	return proposed(job) and s.turn+2<=Simulation.turn_limit(s)

static func upgrade(s,c):
	var i = KEYS.find(c.get("choice"))
	if i<0 or not s.has("sea"): return "Нет такого союза."
	var job = find(s.sea,i)
	if not proposed(job): return "Ждём идею жителей."
	if s.security.war: return "Сначала нужен мир."
	if not job.active: return "Рейсы на паузе"
	if s.turn+2>Simulation.turn_limit(s): return "Не успеем получить новый груз."
	if s.treasury<BUILD[i]: return "В казне мало монет."
	Simulation.move_money(s,"treasury","external",BUILD[i],"league_build")
	job.funded = s.turn+1
	return ""

static func shipment(i,job,receipt_turn):
	return CARGO[i]+(BONUS[i] if job.has("funded") and job.funded<receipt_turn else 0)

static func find(x,i):
	return x.get("leagues",{}).get(KEYS[i],{})

static func vote(s,i):
	if s.security.war: return "Сначала нужен мир."
	if i!=2 and Simulation.Joint.ties(s)[i]<55: return "Поговори со мной. Нужно 55 доверия."
	if i==0:
		var history = NeighbourDeals.view(s).history
		if history and not history.back().ok: return "Выполни мой заказ целиком."
	if i==1 and not s.regions[1].built.school and not NeighbourDeals.view(s,"academy").met:
		return "Открой колледж или доставь мне станки."
	if i==2 and s.sea.bond<60: return "Помоги соседу едой. Нужно 60 доверия."
	return ""

static func invited(s,i):
	var job = find(s.sea,i)
	if not job or not job.active or job.joined: return false
	for who in PAIRS[i]:
		if vote(s,who): return false
	return true

static func plan(s,c):
	if not s.has("sea") or c.get("choice") not in KEYS: return "Нет такого союза."
	var i = KEYS.find(c.choice)
	if not invited(s,i): return "Пока нет приглашения."
	if s.treasury<COST[i]: return "В казне мало монет."
	if s.turn>=Simulation.turn_limit(s): return "Партия закончилась."
	Simulation.move_money(s,"treasury","external",COST[i],"league")
	var job = find(s.sea,i)
	job.joined = s.turn+1
	return ""

static func pending(s):
	for job in s.get("sea",{}).get("leagues",{}).values():
		if job.joined>s.turn or job.get("funded",0)>s.turn: return true
	return false

# Today’s orders use yesterday’s agreement. Changes at sea affect the next run.
# Run this on both live and projected neighbour budgets.
static func settle(x,rows,turn,peaceful):
	var cargo = {}
	var partners = [rows.harbor,rows.academy,x]
	for i in 3:
		var job = find(x,i)
		var ties = Ties.score(x,i)
		var dispute = i==2 and x.dispute>0
		if not job:
			if ties>=60 and not dispute:
				if not x.has("leagues"): x.leagues = {}
				x.leagues[KEYS[i]] = {"since":turn+1,"active":true,"joined":0}
			continue
		if job.active:
			for who in PAIRS[i]: partners[who].cash += 1
			if job.joined and peaceful:
				job.runs = job.get("runs",0)+1
				for who in 3:
					var pay = EXTRA[i][who]
					if job.has("funded"):
						# Each neighbour invests one coin from this run only.
						pay += WAGES[i][who] if job.funded<=turn else -1
					partners[who].cash += pay
				cargo[GOODS[i]] = shipment(i,job,turn+1)
		job.active = not dispute and ties>=(50 if job.active else 60)
	var fair = festival(cargo)
	if fair:
		for partner in partners: partner.cash += fair.size()
	return cargo

static func valid(x,turn):
	if not x.has("leagues"): return true
	if not x.leagues is Dictionary or x.leagues.is_empty(): return false
	for key in x.leagues:
		var job = x.leagues[key]
		if key not in KEYS or not job is Dictionary or not job.get("active") is bool: return false
		if not job.get("since") is int or job.since<11 or job.since>turn: return false
		if not job.get("joined") is int or job.joined<0 or job.joined>turn: return false
		if job.joined and job.joined<=job.since: return false
		var runs = job.get("runs",0)
		if not runs is int or runs<0 or runs>turn-job.joined+1 or (runs and not job.joined): return false
		if job.has("funded"):
			if not job.funded is int or job.funded>turn or job.funded<job.joined+2 or runs<3: return false
		var i = KEYS.find(key)
		var score = Ties.score(x,i)
		if job.active and (score<50 or (i==2 and x.dispute)): return false
		if not job.active and score>=60 and not (i==2 and x.dispute): return false
	return true
