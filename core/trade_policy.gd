class_name TradePolicy
extends RefCounted

static func mode(s: Dictionary, good: String) -> String:
	return s.get("trade_rules",{}).get(good,"fixed")

static func demand(s: Dictionary, good: String) -> int:
	if good == "food": return s.regions.reduce(func(a,r): return a+r.population,0)/5
	var result = 0
	var factor = 100
	for shock in s.shocks:
		if shock.kind == "energy": factor = factor*shock.factor/100
	for r in s.regions: result += (r.power*r.condition/100*factor/100+9)/10
	return result

static func wanted(s: Dictionary, good: String, limit: int) -> int:
	if mode(s,good) == "fixed": return limit
	# A stock target before production, not a promise about an unknown harvest.
	return mini(limit,maxi(0,2*demand(s,good)-s.stocks[good]))

static func valid(value) -> bool:
	if not value is Dictionary: return false
	for key in value:
		if key not in ["food","fuel"] or value[key] not in ["fixed","reserve"]: return false
	return true
