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
		if job.joined>s.turn: return true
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
				for who in 3: partners[who].cash += EXTRA[i][who]
				cargo[GOODS[i]] = CARGO[i]
		job.active = not dispute and ties>=(50 if job.active else 60)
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
		var i = KEYS.find(key)
		var score = Ties.score(x,i)
		if job.active and (score<50 or (i==2 and x.dispute)): return false
		if not job.active and score>=60 and not (i==2 and x.dispute): return false
	return true
