extends RefCounted

const D = preload("res://core/discoveries.gd")
const NAMES = ["Капельный полив","Аккумулятор","Парус для парома"]
const EFFECTS = ["Полив без насоса · +2 еды за ход","Запас до 3 энергии для теплиц и паромов","Ветер помогает · +1 услуга за ход"]
const MIN_TRUST = 40
const DISCOUNT = 70
const BATTERY = 3

# Two productive quarters including delivery. Derive dates from the original
# contract so returning 0.80 players see exactly the same offers.
static func ready(s,i):
	var d = D.record(s,i)
	return d and d.mode!="keep" and s.turn>=d.turn+1

static func received(s,i):
	return D.record(s,i).get("reply",{})

static func price(mode,trust):
	if mode=="gift": return 0
	return D.FEE/2 if trust>=DISCOUNT else D.FEE

static func pending(s):
	if not s.has("heirs"): return false
	for i in 3:
		if received(s,i).get("turn",0)==s.turn+1: return true
	return false

static func blocked(s,i):
	if not ready(s,i): return "Сосед ещё не готов."
	if received(s,i): return "Улучшение уже у нас."
	if s.turn>=Simulation.turn_limit(s): return "Глава завершена"
	if s.security.war: return "Сначала нужен мир."
	if D.H.trust(s,i)<MIN_TRUST: return "Для обмена нужно 40 доверия."
	return ""

static func plan(s,c):
	var i = D.KEYS.find(c.get("choice"))
	if i<0: return "Сосед ещё не готов."
	var error = blocked(s,i)
	if error: return error
	var d = D.record(s,i)
	var trust = D.H.trust(s,i)
	var cost = price(d.mode,trust)
	if not c.get("price") is int or c.price!=cost: return "Цена изменилась. Проверь предложение."
	if cost>s.treasury: return "Не хватает денег в казне."
	if cost:
		Simulation.move_money(s,"treasury","external",cost,"technology:"+c.choice)
		D.partner(s,i).cash += cost
	d.reply = {"turn":s.turn+1,"trust":trust,"paid":cost,"last":0,"total":0}
	if i==1: d.reply.charge = BATTERY
	return ""

static func valid(s):
	for i in 3:
		var d = D.record(s,i)
		if not d.has("reply"): continue
		var r = d.reply
		if not r is Dictionary or not ready(s,i): return false
		for k in ["turn","trust","paid","last","total"]:
			if not r.get(k) is int or r[k]<0: return false
		if r.turn<d.turn+2 or r.turn>s.turn or r.trust<MIN_TRUST or r.trust>100 or r.paid!=price(d.mode,r.trust): return false
		var turns = s.turn-r.turn+1
		if i==1:
			if not r.get("charge") is int or r.charge<0 or r.charge>BATTERY or r.last>2 or r.total<r.last or r.total-r.last>2*(turns-1): return false
		elif r.last!=(2 if i==0 else 1) or r.total!=turns*r.last: return false
	return true

static func bonus(s,i):
	var r = received(s,i)
	if not r: return 0
	r.last = 2 if i==0 else 1
	r.total += r.last
	return r.last

# Only grid consumption enters used.energy. The battery arrives charged.
# Stored power covers missing plant loads, then surplus refills it.
static func power(s,spare):
	var battery = received(s,1)
	if not battery: return D.run_plants(s,spare)
	var load = D.run_plants(s,spare+battery.charge)
	battery.last = maxi(0,load-spare)
	battery.total += battery.last
	battery.charge -= battery.last
	var refill = clampi(spare-load,0,BATTERY-battery.charge)
	battery.charge += refill
	return load-battery.last+refill
