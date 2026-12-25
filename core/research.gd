extends RefCounted

const R = preload("res://core/reciprocity.gd")
const D = preload("res://core/discoveries.gd")
const KEYS = ["farm","ferry"]
const TITLES = ["Ночная ферма","Паром для штиля"]
const EFFECTS = ["Ночной урожай · +3 еды за ход","Рейс в штиль · +2 услуги за ход"]
const YIELD = [3,2]

static func projects(s):
	return s.get("heirs",{}).get("research",{})

static func pending(s):
	return s.turn+1 in projects(s).values()

static func blocked(s,k):
	if not s.has("heirs") or s.turn>=Simulation.turn_limit(s): return "Глава завершена"
	if projects(s).has(KEYS[k]): return "Уже работает"
	if pending(s): return "За ход можно провести один опыт."
	if s.security.war: return "Сначала нужен мир."
	for i in [2*k,1]:
		if not R.received(s,i): return "Сначала собери обе детали."
		if D.H.trust(s,i)<R.MIN_TRUST: return "Для обмена нужно 40 доверия."
	return ""

static func plan(s,c):
	var k = KEYS.find(c.get("choice"))
	if k<0: return "Сначала собери обе детали."
	var err = blocked(s,k)
	if err: return err
	if not s.heirs.has("research"): s.heirs.research = {}
	s.heirs.research[KEYS[k]] = s.turn+1
	return ""

static func valid(s):
	var p = projects(s)
	if not p is Dictionary: return false
	var seen = []
	for key in p:
		var k = KEYS.find(key)
		var t = p[key]
		if k<0 or not t is int or t<1 or t>s.turn or t in seen: return false
		for i in [2*k,1]:
			if R.received(s,i).get("turn",t+1)>t: return false
		seen.append(t)
	return true

# Local copies of the shared designs, independent of the original grid battery.
static func output(s,k):
	return YIELD[k] if projects(s).has(KEYS[k]) else 0
