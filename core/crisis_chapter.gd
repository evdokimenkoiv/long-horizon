extends RefCounted

const Legacy = preload("res://core/science_legacy.gd")
const DAYS = 3

# Depots are separate if the route is closed. Each well-covered island can
# spare one extra crate. No debit to the parent timeline or to another crisis.
static func depots(a):
	return [4+int(a.served[0]>=8),4+int(a.served[1]>=8)]

static func replay(a,orders):
	if not a or not orders is Array or orders.size()>DAYS: return {}
	var left = depots(a)
	var logbook = []
	var wins = [0,0]
	var helped = [false,false]
	var need = [2,2]
	for order in orders:
		if not order is Array or order.size()!=2: return {}
		var ok = []
		for side in 2:
			var n = order[side]
			if not n is int or n<0 or n>need[side]: return {}
			left[side] -= n
			if n>0: helped[side] = true
			if not a.linked and left[side]<0: return {}
			ok.append(n==need[side])
			wins[side] += int(ok[side])
		if left[0]+left[1]<0: return {}
		logbook.append({"need":need,"sent":order,"ok":ok})
		need = [2-int(ok[0]),2-int(ok[1])] if logbook.size()==1 else [2,2]
	var outcome = []
	if logbook.size()==DAYS:
		for side in 2:
			outcome.append(2 if wins[side]>=2 and logbook.back().ok[side] else 1 if helped[side] else 0)
	return {"left":left,"stock":left[0]+left[1],"days":logbook,"need":need,"wins":wins,"outcome":outcome}

# Only compare a feasible last-day transfer. The saved decision is immutable.
static func alternative(a,orders):
	if not a.linked or orders.size()!=DAYS: return {}
	var trial = orders.duplicate(true)
	var last = trial.back()
	if last[0]==last[1]: return {}
	var donor = 0 if last[0]>last[1] else 1
	last[donor] -= 1
	last[1-donor] += 1
	return replay(a,trial)

static func valid(state,history):
	if not history is Dictionary: return false
	if history.is_empty(): return true
	if history.size()>3 or not Legacy.available(state): return false
	var before = Legacy.project(state)
	for key in history:
		var i = Legacy.TYPES.find(key)
		if i<0 or not history[key] is Array or history[key].is_empty(): return false
		if not replay(Legacy.crisis(before,i),history[key]): return false
	return true

static func send(g,i,day,pair):
	if not pair is Array or i<0 or i>=3 or not g.alternative.is_empty() or not g.queued.is_empty(): return "Глава недоступна."
	var key = Legacy.TYPES[i]
	var old = g.crisis_orders
	var history = old.duplicate(true)
	var orders = history.get(key,[])
	if orders.size()!=day: return "Проверь день и остаток запасов."
	orders.append(pair.duplicate())
	history[key] = orders
	if not valid(g.state,history): return "Проверь день и остаток запасов."
	g.crisis_orders = history
	var error = g.save_game()
	if error: g.crisis_orders = old
	return error
