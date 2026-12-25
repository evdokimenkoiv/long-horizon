extends RefCounted

# Public food reserves and emergency funds. Ordinary contracts are private trade.
const IDS = ["harbor","academy"]
const TARGET = 12

static func initial(seed_id: int) -> Dictionary:
	var result = {}
	for i in 2:
		result[IDS[i]] = {"stock":8+posmod(seed_id+i,5),"cash":24+i*12,"need":24-i*4,"farms":0}
	return result

static func view(s: Dictionary,id: String) -> Dictionary:
	if s.has("neighbours"): return s.neighbours[id]
	return initial(s.seed)[id]

# Local seasons use a separate deterministic stream. A dry spell reduces output,
# but only a gap after storage and local purchases can create a food request.
static func crop(seed_id: int,id: String,t: int,e: Dictionary) -> int:
	var zone = posmod(seed_id,2147483646)/2
	var offset = 0 if IDS[posmod(seed_id,2)]==id else 5+zone%4
	var year = maxi(0,(t-offset-6)/12)
	var climate = zone + year*7919 + offset*97
	var day = t-(6+offset+year*12+climate%5)
	var base = e.need+e.farms
	# Some seasons bring rain before the second dry harvest.
	if day==1 and climate%7==3: return base-2
	if day==0: return base-12+climate%3
	if day==1: return base-16+2*(climate%3)
	if day==2: return base+14
	return base+2+posmod(climate+t*17,6)

static func tick(seed_id: int,id: String,t: int,e: Dictionary,received=0,cost=0,donated=0,vouchers=0,preserved=0) -> Dictionary:
	var harvest = crop(seed_id,id,t,e)+preserved
	var income = 3 if id=="harbor" else 5
	var cash = e.cash+income-cost-vouchers*2
	var total = e.stock+harvest+received-donated
	# Once reserves fall, a wealthy island buys a buffer before families go hungry.
	var bought = mini(4,mini(maxi(0,e.need-total),cash/3))
	if harvest<e.need and cash>=160 and total<e.need+TARGET: bought = 4
	cash -= bought*3
	total += bought
	var fed = mini(total,e.need)
	# Sell only local surplus. Food sent ahead of a storm stays in storage.
	var sold = mini(maxi(0,total-fed-TARGET),maxi(0,harvest-e.need))
	cash += sold*2
	var farms = e.farms
	if fed<e.need and cash>=18 and farms<6:
		cash -= 18
		farms += 2
	return {"stock":total-fed-sold,"cash":cash,"need":e.need,"farms":farms,
		"harvest":harvest,"fed":fed,"bought":bought,"sold":sold,"received":received,
		"donated":donated,"spent":cost+vouchers*2,"opening":e.stock}

static func outlook(s: Dictionary,id: String) -> Dictionary:
	var projected = s.neighbours.duplicate(true) if s.has("sea") else {}
	var sea = s.get("sea",{}).duplicate(true)
	var e = view(s,id)
	var rows = []
	var eta = -1
	var gap = 0
	for n in range(mini(3,IslandChapter.turn_limit(s)-s.turn)):
		if sea:
			var shipments = Simulation.Sea.sail(sea,projected,s.seed,s.turn+n,Simulation.Discoveries.shared(s,0))
			if n==0: shipments.harbor += Simulation.Ideas.cargo(s)
			for key in IDS:
				var extra = Simulation.Ideas.portions(s,n) if key=="harbor" else 0
				projected[key] = tick(s.seed,key,s.turn+n,projected[key],shipments[key],0,0,0,extra)
			Simulation.Discoveries.credit(s,projected)
			Simulation.Ideas.neighbour_income(s,projected,n)
			Simulation.Leagues.settle(sea,projected,s.turn+n,not s.security.war)
			if s.has("joint") and not s.security.war:
				Simulation.Joint.pay_partners(s.joint,[projected.harbor,projected.academy,sea],n)
			e = projected[id]
		else:
			e = tick(s.seed,id,s.turn+n,e)
		rows.append(e.duplicate())
		if eta<0 and e.fed<e.need:
			eta = n
			gap = e.need-e.fed
	return {"eta":eta,"gap":gap,"rows":rows}

static func capacity(s: Dictionary,id: String) -> int:
	var row = tick(s.seed,id,s.turn,view(s,id))
	if row.fed<row.need: return 0
	if id=="academy": return mini(12,view(s,id).cash/2)
	# Keep enough food for the two forecast harvests before returning a favour.
	var spare = mini(12,mini(row.stock,maxi(0,view(s,id).stock+row.harvest-row.need)))
	for n in range(1,mini(3,IslandChapter.turn_limit(s)-s.turn)):
		row = tick(s.seed,id,s.turn+n,row)
		spare = mini(spare,row.stock)
	return spare

static func finish(s: Dictionary, shipment: Dictionary, relief: Dictionary, contract: Dictionary):
	var result = {}
	var shipments = Simulation.Sea.sail(s.sea,s.neighbours,s.seed,s.turn,Simulation.Discoveries.shared(s,0)) if s.has("sea") else {}
	for id in IDS:
		var sent = shipment.get("units",0) if shipment.get("id","")==id else 0
		var cost = sent*2 if shipment.get("choice")=="sell" else 0
		var cargo = contract.get("units",0) if id=="harbor" and contract.get("good")=="food" else 0
		if id=="harbor": cargo += Simulation.Ideas.cargo(s)
		var extra = Simulation.Ideas.portions(s) if id=="harbor" else 0
		var row = tick(s.seed,id,s.turn,view(s,id),sent+cargo+shipments.get(id,0),cost,relief.get("harbor",0) if id=="harbor" else 0,relief.get("academy",0) if id=="academy" else 0,extra)
		result[id] = row
		if shipment.get("id","")==id:
			shipment.neighbour_fed = row.fed
			shipment.neighbour_need = row.need
	Simulation.Discoveries.credit(s,result)
	Simulation.Ideas.neighbour_income(s,result)
	s.neighbours = result
	Simulation.Grants.savings(s)
	return Simulation.Leagues.settle(s.sea,result,s.turn,not s.security.war) if s.has("sea") else {}

static func valid(s: Dictionary) -> bool:
	if not s.has("neighbours"): return true
	if not s.neighbours is Dictionary or s.neighbours.size()!=2: return false
	for id in IDS:
		var e = s.neighbours.get(id)
		if not e is Dictionary: return false
		for field in ["need","cash","stock","farms"]:
			if not e.get(field) is int or e[field]<0 or e[field]>1000000: return false
		if e.need!=(24 if id=="harbor" else 20) or e.farms>6: return false
		if e.has("fed"):
			for field in ["opening","fed","harvest","bought","sold","received","donated","spent"]:
				if not e.get(field) is int or e[field]<0 or e[field]>1000000: return false
			if e.fed>e.need or e.stock!=e.opening+e.harvest+e.bought+e.received-e.donated-e.fed-e.sold: return false
	return true
