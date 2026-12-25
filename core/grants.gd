extends RefCounted

const D = preload("res://core/discoveries.gd")
const COST = 10
const RESERVE = 24
const TITLES = [["Ранние всходы","Два урожая"],["Умные зеркала","Солнечные башни"],["Точный причал","Ночные рейсы"]]
const EFFECT = ["Еда +%d","Энергия +%d","Услуги +%d"]

# Only deals completed before the bid count. An accepted project keeps its
# original terms even if another island gets a sample later.
static func terms(s,i,turn,cash):
	var d = D.record(s,i)
	if not d or d.turn>=turn or d.mode=="keep": return {}
	var other = -1
	for j in 3:
		if i==j or not D.shared(s,j) or D.record(s,j).turn>=turn: continue
		if other<0 or D.record(s,j).turn<D.record(s,other).turn: other = j
	var tier = 1 if other>=0 else 0
	var base = 8 if d.mode=="gift" else 4
	var amount = mini(base+2*tier,maxi(0,cash-RESERVE))
	return {"tier":tier,"other":other,"base":base,"amount":amount,"cost":COST-amount}

static func receipt(s,i):
	return D.record(s,i).get("grant",{})

static func quote(s,i):
	var r = receipt(s,i)
	if r: return terms(s,i,r.turn,r.cash)
	if not D.record(s,i): return {}
	return terms(s,i,s.turn+1,D.partner(s,i).cash)

static func pending(s):
	for i in 3:
		if receipt(s,i).get("turn",0)==s.turn+1: return true
	return false

static func blocked(s,i):
	if not s.has("heirs") or s.turn>=Simulation.turn_limit(s): return "Глава завершена"
	if receipt(s,i): return "Уже работает"
	if pending(s): return "За ход можно принять одно предложение."
	var q = quote(s,i)
	if not q: return "Сначала передай образец."
	if s.security.war: return "Сначала нужен мир."
	if D.H.trust(s,i)<40: return "Для обмена нужно 40 доверия."
	if not q.amount: return "У соседа нет свободных монет."
	if s.treasury<q.cost: return "Не хватает денег в казне."
	return ""

static func plan(s,c):
	var i = D.KEYS.find(c.get("choice"))
	if i<0: return "Сначала передай образец."
	var error = blocked(s,i)
	if error: return error
	var q = quote(s,i)
	if not c.get("tier") is int or c.tier!=q.tier or not c.get("price") is int or c.price!=q.cost: return "Цена изменилась. Проверь предложение."
	var who = D.partner(s,i)
	D.record(s,i).grant = {"turn":s.turn+1,"cash":who.cash,"paid":q.amount}
	who.cash -= q.amount
	if q.cost: Simulation.move_money(s,"treasury","external",q.cost,"lab:"+c.choice)
	return ""

static func valid(s):
	var seen = []
	for i in 3:
		if not D.record(s,i).has("grant"): continue
		var r = receipt(s,i)
		if not r is Dictionary: return false
		for field in ["turn","cash","paid"]:
			if not r.get(field) is int or r[field]<1: return false
		if r.turn>s.turn or r.turn in seen or r.cash>1000000: return false
		if terms(s,i,r.turn,r.cash).get("amount",0)!=r.paid: return false
		seen.append(r.turn)
	return true

static func output(s,i):
	if not receipt(s,i): return 0
	return (1+quote(s,i).tier)*[2,2,1][i]

static func savings(s):
	for i in 3:
		if receipt(s,i): D.partner(s,i).cash += 1+quote(s,i).tier
