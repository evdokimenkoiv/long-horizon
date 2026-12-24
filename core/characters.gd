extends RefCounted

# Order matches the three portraits on the sea chart. Only settled actions
# produce a reaction. The diary records actual changes after the 0..100 caps.
const RULES = {
	"rebuild":[2,2,1],
	"loss":[-2,-2,0],
	"grain":[5,5,0],
	"pact":[2,2,0],
	"idea_food":[5,0,2],
	"idea_harbor":[5,0,0],
	"idea_academy":[0,5,0],
	"harbor":[2,1,0],
	"academy":[1,4,0],
	"harbor_ok":[4,1,0],
	"academy_ok":[2,5,0],
	"harbor_miss":[-7,-2,0],
	"academy_miss":[-4,-4,0],
	"school":[0,6,0],
	"joint":[0,3,0],
	"gift_harbor":[4,2,6],
	"gift_academy":[2,4,6],
	"rescue":[1,0,10],
	"split":[1,2,2],
	"mediate":[4,4,5],
	"coast_first":[5,-4,-2],
	"school_first":[-4,5,-2]
}

const DIPLOMACY = {"talk":0,"purchase":1,"campaign":-12,"ceasefire":3}

static func effects(key: String) -> Array:
	if key in RULES: return RULES[key]
	var parts = key.split(":")
	if parts.size()!=2 or parts[0] not in DIPLOMACY or parts[1] not in NeighbourDeals.PARTNERS: return []
	var pair = Simulation.Security.REACTIONS[parts[0]]
	var first = int(parts[1]=="academy")
	return [pair[first],pair[1-first],DIPLOMACY[parts[0]]]

static func apply(s: Dictionary,key: String) -> Array:
	var security = Simulation.Security
	var rule = effects(key)
	var lina = security.relation(s,"harbor")
	var teo = security.relation(s,"academy")
	var rada = s.sea.bond
	security.adjust(s,"harbor",rule[0],rule[1])
	s.sea.bond = clampi(rada+rule[2],0,100)
	if key.begins_with("campaign:"): s.sea.memory[2] = "war"
	var changes = [security.relation(s,"harbor")-lina,security.relation(s,"academy")-teo,s.sea.bond-rada]
	if s.has("_voices"): s._voices.append({"key":key,"changes":changes})
	return changes

static func valid(rows) -> bool:
	if not rows is Array or rows.size()>48: return false
	for row in rows:
		if not row is Dictionary or not row.get("key") is String: return false
		var rule = effects(row.key)
		if not rule: return false
		if not row.get("changes") is Array or row.changes.size()!=3: return false
		for i in 3:
			var d = row.changes[i]
			var limit = rule[i]
			if not d is int or d<mini(0,limit) or d>maxi(0,limit): return false
	return true
