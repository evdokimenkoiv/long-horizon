extends RefCounted

# A pair opens a school the quarter after the newcomer arrives.
const H = preload("res://core/heirs.gd")
const NAMES = ["Ника","Олег","Майя"]
const MOVES = ["Приезд Ники","Приезд Олега","Приезд Майи"]
const GOODS = ["food","materials","services"]

static func dates(s):
	return s.heirs.get("arrivals",[0,0,0])

static func qualified(h,i):
	return h.site[i]>0 or (h.work[i] and H.trained(h,i,h.work[i]))

static func threshold(h,i):
	return 40 if qualified(h,i) else 55

static func count(s):
	return 3-dates(s).count(0)

static func pending(s):
	return s.has("heirs") and dates(s).has(s.turn+1)

static func error(s,i):
	if i<0 or not s.has("heirs") or not s.heirs.has("away"): return "Сначала передай остров."
	var h = s.heirs
	if dates(s)[i]: return "Уже на острове"
	if s.turn>=Simulation.turn_limit(s)-1: return "На открытие школы нужно два хода."
	if not h.work[i] or h.work[i]>s.turn: return "Сначала запусти проект напарника."
	if s.security.war: return "Сначала нужен мир."
	if H.trust(s,i)<threshold(h,i): return "Повысь доверие соседей."
	if pending(s): return "За ход можно встретить одного гостя."
	return ""

static func plan(s,c):
	var i = H.KEYS.find(c.get("choice"))
	var problem = error(s,i)
	if problem: return problem
	var h = s.heirs
	if not h.has("arrivals"):
		h.arrivals = [0,0,0]
		h.welcome = [0,0,0]
	h.arrivals[i] = s.turn+1
	h.welcome[i] = H.trust(s,i)
	return ""

static func valid(s):
	var h = s.heirs
	if not h.has("arrivals"): return not h.has("welcome")
	if not h.has("away"): return false
	for key in ["arrivals","welcome"]:
		if not h.get(key) is Array or h[key].size()!=3: return false
		for n in h[key]:
			if not n is int or n<0: return false
	for i in 3:
		var t = h.arrivals[i]
		if not t:
			if h.welcome[i]: return false
			continue
		if not h.work[i] or h.work[i]>=t or t>s.turn or t>=Simulation.turn_limit(s) or h.arrivals.count(t)!=1: return false
		if h.welcome[i]<threshold(h,i) or h.welcome[i]>100: return false
	if not s.get("report") is Dictionary or not s.report.get("study") is Dictionary: return false
	var study = s.report.study
	if not study.get("center") is bool: return false
	for key in ["extra","lessons"]:
		if not study.get(key) is Array or study[key].size()!=3: return false
		for i in 3:
			var value = study[key][i]
			if not value is int or value<0 or value>(3 if key=="extra" else 2 if study.center else 1): return false
			if value and (not h.arrivals[i] or h.arrivals[i]>=s.turn): return false
	var together = count(s)==3 and h.arrivals.max()<s.turn and s.report.get("peaceful_quarter",false)
	return count(s)>0 and study.center==together

static func teach(s):
	var result = {"extra":[0,0,0],"lessons":[0,0,0],"center":false}
	if not s.has("heirs") or not s.heirs.has("arrivals"): return result
	var times = dates(s)
	result.center = not s.security.war and count(s)==3 and times.max()<=s.turn
	for i in 3:
		if times[i] and times[i]<=s.turn:
			var r = s.regions[i]
			result.lessons[i] = mini(100-r.education,2 if result.center else 1)
			r.education += result.lessons[i]
	return result

static func improve(s,study,i,out):
	if not s.has("heirs") or not s.heirs.has("arrivals"): return
	var t = dates(s)[i]
	var key = GOODS[i]
	if t and t<=s.turn and out[key]>0:
		# Better yields on actual output only. No goods from an idle factory.
		study.extra[i] = mini(3,ceili(out[key]/5.0))
		out[key] += study.extra[i]
