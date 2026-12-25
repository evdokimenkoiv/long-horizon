extends RefCounted

const H = preload("res://core/heirs.gd")
const Schools = preload("res://core/science.gd")
const KEYS = ["greenhouse","solar","ferry"]
const TITLES = ["Умные теплицы","Солнечные станции","Электропаромы"]
const MODES = ["keep","license","gift"]
const CHOICES = ["Оставить себе","Продать лицензию","Поделиться"]
const PAIRS = [[0,1],[1,2],[0,2]]
const FULL = [6,8,4]
const FEE = 8
const TRUST = 8

static func record(s,i):
	return s.get("heirs",{}).get("inventions",{}).get(KEYS[i],{})

static func ready(s,i):
	if not s.has("heirs"): return false
	var t = Schools.dates(s)
	for k in PAIRS[i]:
		if not t[k] or t[k]>=s.turn: return false
	return true

static func shared(s,i):
	return record(s,i).get("mode","keep")!="keep"

static func pending(s,export_only=false):
	for i in 3:
		if record(s,i).get("turn",0)==s.turn+1 and (not export_only or shared(s,i)): return true
	return false

static func partner(s,i):
	return s.sea if i==0 else s.neighbours[Simulation.Sea.PORTS[H.HOST[i]]]

static func plan(s,c):
	var i = KEYS.find(c.get("choice"))
	var mode = c.get("mode")
	if i<0 or mode not in MODES or not ready(s,i): return "Нужны две работающие школы."
	if s.turn>=Simulation.turn_limit(s): return "Партия закончилась."
	if record(s,i): return "Судьба открытия уже решена."
	if pending(s): return "За ход можно внедрить одно открытие."
	if mode!="keep" and s.security.war: return "Сначала нужен мир."
	var trust = H.trust(s,i)
	if mode=="license":
		if partner(s,i).cash<FEE+24: return "После покупки соседу нужно оставить 24 монеты."
		partner(s,i).cash -= FEE
		Simulation.move_money(s,"external","treasury",FEE,"license")
	elif mode=="gift":
		if i==0: s.sea.bond = mini(100,s.sea.bond+TRUST)
		else: Simulation.Security.adjust(s,Simulation.Sea.PORTS[H.HOST[i]],TRUST,0)
	if not s.heirs.has("inventions"): s.heirs.inventions = {}
	s.heirs.inventions[KEYS[i]] = {"mode":mode,"turn":s.turn+1,"trust":trust,"total":0,"last":0}
	return ""

static func capacity(i,mode):
	return FULL[i] if mode=="keep" else FULL[i]/2

static func output(s,i):
	var d = record(s,i)
	return capacity(i,d.mode) if d else 0

# Existing loads have priority. One spare unit runs either size of installation.
static func run_plants(s,spare):
	var spent = 0
	for i in [0,2]:
		var d = record(s,i)
		if not d: continue
		d.last = 0
		if spent>=spare: continue
		spent += 1
		d.last = output(s,i)
		d.total += d.last
	var sun = record(s,1)
	if sun:
		sun.last = output(s,1)
		sun.total += sun.last
	return spent

static func credit(s,rows):
	if shared(s,1): rows.academy.cash += 2
	if shared(s,2): rows.harbor.cash += 2

static func fee(s):
	for i in 3:
		var d = record(s,i)
		if d and d.mode=="license" and d.turn==s.turn+1: return FEE
	return 0

static func valid(s):
	var h = s.heirs
	if not h.has("inventions"): return not (s.get("report") is Dictionary and s.report.has("license_income"))
	if not h.inventions is Dictionary or not h.inventions or not h.has("arrivals"): return false
	var seen = []
	var payment = 0
	for key in h.inventions:
		var i = KEYS.find(key)
		var d = h.inventions[key]
		if i<0 or not d is Dictionary or d.get("mode") not in MODES: return false
		for k in ["turn","trust","last","total"]:
			if not d.get(k) is int or d[k]<0: return false
		if d.turn>s.turn or d.turn in seen or d.trust>100: return false
		seen.append(d.turn)
		if d.turn==s.turn and d.mode=="license": payment = FEE
		for j in PAIRS[i]:
			if not h.arrivals[j] or h.arrivals[j]+1>=d.turn: return false
		var amount = capacity(i,d.mode)
		var maximum = (s.turn-d.turn+1)*amount
		if d.last not in [0,amount] or d.total%amount or d.total<d.last or d.total-d.last>maximum-amount: return false
		if i==1 and (d.last!=amount or d.total!=maximum): return false
	return s.report.get("license_income",0) is int and s.report.get("license_income",0)==payment
