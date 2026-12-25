extends RefCounted

const D = preload("res://core/discoveries.gd")
const G = preload("res://core/grants.gd")
const R = preload("res://core/reciprocity.gd")
const DELAY = 12
const SITES = 10
const TYPES = ["food","energy","services"]

static func available(s):
	return s.has("heirs") and s.turn==Simulation.turn_limit(s) and s.has("sea") and s.has("neighbours")

# Project the elected policy once. Each tab starts from the same pre-crisis
# quarter, with the same weather, commercial deals, debt and installations.
static func project(source):
	if not available(source): return {}
	var s = source.duplicate(true)
	for n in DELAY-1:
		var step = Simulation.step(s,IslandChronicle.quiet_orders(s))
		if not step.ok: return {}
		s = step.state
	return s

static func crisis(before,i):
	if not before or i<0 or i>=3: return {}
	var s = before.duplicate(true)
	s.shocks.append({"kind":TYPES[i],"factor":35,"remaining":1})
	if i==2: s.shocks.append({"kind":"imports","factor":0,"remaining":1})
	var step = Simulation.step(s,IslandChronicle.quiet_orders(s),false)
	if not step.ok: return {}
	var after = step.state
	var r = after.report
	var partner = D.partner(after,i)
	# Ten exposed settlements on each island. Ordinary supply covers at
	# most six: the four remote settlements have lost their only road.
	var supply = [r.food_available,r.energy_available,r.service_available][i]
	var need = [r.food_need,r.energy_need,r.service_need][i]
	var local = clampi(6*supply/maxi(1,need),0,6)
	var foreign = clampi(6*(partner.stock+partner.fed)/Simulation.Sea.FAMILIES,0,6) if i==0 else clampi(partner.cash/8,0,6)
	return assess(after,i,[local,foreign])

# Keep normal production in BOTH views. Only remove the emergency units
# made from the shared plans. Never credit more villages than were cut off.
static func assess(s,i,ordinary):
	var shared = D.shared(s,i)
	var linked = not s.security.war and D.H.trust(s,i)>=D.H.TRUST
	var returned = not R.received(s,i).is_empty()
	var grant = G.receipt(s,i)
	var extra = 1+G.quote(s,i).tier if grant else 0
	var trained = int(returned)+extra
	var kits = [trained+int(linked),trained+2] if shared else [0,0]
	var served = []
	var gain = []
	for a in 2:
		served.append(mini(SITES,ordinary[a]+kits[a]))
		gain.append(served[a]-ordinary[a])
	return {"ordinary":ordinary,"served":served,"gain":gain,"shared":shared,"linked":linked,
		"war":s.security.war,"returned":returned,"extra":extra,"turn":s.turn}
