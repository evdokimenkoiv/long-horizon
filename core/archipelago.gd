extends RefCounted

# The grain island trades with the two older ports. Its farmers keep a reserve.
const Ties = preload("res://core/port_ties.gd")
const PORTS = ["harbor","academy"]
const FIRST = 10
const FAMILIES = 18
const DEALS = ["split","mediate","coast_first","school_first"]
const ACTIONS = {"fund_harbor":"Помирить Лину и Раду","fund_academy":"Помирить Тео и Раду","split":"Разделить груз","coast_first":"Сначала Берег","school_first":"Сначала мастера","harbor":"Обменять 4 материала на 8 топлива","academy":"Отдать 2 станка за уроки","mediate":"Нанять второй корабль","buy":"Купить 6 порций","rescue":"Подарить 6 порций"}
const NAMES = ["Маячный берег","Остров мастеров","Хлебный остров"]
const LEADERS = ["Капитан Лина","Мастер Тео","Фермер Рада"]
const MOTTO = ["Ценю надёжность. Даже если ты обещал груз Тео, я замечу, сдержал ли ты слово.","За каждый новый колледж у вас даю +6 к отношениям.","Ценю взаимопомощь. При доверии от 65 продам зерно вдвое дешевле."]

static func initial() -> Dictionary:
	return {"stock":20,"cash":30,"bond":60,"peace":55,"dispute":0,"rotation":0,"next":0,
		"signed":[],"memory":["","",""],"mill":false,"routes":[],"event":"arrival","harvest":0,"fed":18}

static func offer(x: Dictionary) -> String:
	if x.dispute: return "mediate"
	if x.stock<8: return "rescue"
	if x.stock>=14 and x.bond>=45: return "buy"
	return ""

static func invitation(s: Dictionary,i: int) -> String:
	var x = s.sea
	if x.dispute or i==2: return offer(x)
	var id = PORTS[i]
	if id in x.signed or Simulation.Security.relation(s,id)<45 or s.security.war: return ""
	if id=="academy" and s.regions[1].education>=100: return ""
	return id

static func price(x: Dictionary) -> int:
	return 6 if x.bond>=65 else 12

static func plan(s: Dictionary,c: Dictionary) -> String:
	if not s.has("sea") or s.has("_sea_order") or s.security.war: return "Сейчас нет такой просьбы."
	if s.has("_outreach"): return "Сначала заверши помощь соседу."
	var x = s.sea
	var choice = c.get("choice")
	if choice in Ties.SUPPORT:
		var edge = Ties.SUPPORT.find(choice)
		if x.dispute or Ties.score(x,edge)>=Ties.COLD: return "Сейчас нет такой просьбы."
		if s.treasury<8: return "Не хватает денег в казне."
		Simulation.move_money(s,"treasury","external",8,"islands")
		s.neighbours[PORTS[edge]].cash += 8
		Ties.change(x,edge,50-Ties.score(x,edge),"fund",s.turn)
		x.sponsor = edge
		s._sea_order = choice
		return ""
	if choice in PORTS:
		var i = PORTS.find(choice)
		if invitation(s,i)!=choice: return "Сейчас нет такой просьбы."
		if choice=="harbor":
			if s.stocks.materials<4: return "Нужно 4 материала на складе."
			s.stocks.materials -= 4
			s.stocks.fuel += 8
		else:
			if s.stocks.equipment<2: return "Нужно 2 станка на складе."
			s.stocks.equipment -= 2
			s.regions[1].education = mini(100,s.regions[1].education+4)
		x.signed.append(choice)
		Simulation.Characters.apply(s,choice)
		s._sea_order = choice
		return ""
	if choice in DEALS:
		if not x.dispute: return "Сейчас нет такой просьбы."
	elif choice not in ["rescue","buy"] or choice!=offer(x): return "Сейчас нет такой просьбы."
	var cost = price(x) if choice=="buy" else 10 if choice=="mediate" else 0
	if cost>s.treasury: return "Не хватает денег в казне."
	if choice=="rescue" and s.stocks.food<6: return "Нужно 6 порций на складе."
	if cost: Simulation.move_money(s,"treasury","external",cost,"islands")
	if choice=="buy":
		x.cash += cost
		x.stock -= 6
		s.stocks.food += 6
	elif choice=="rescue":
		x.stock += 6
		s.stocks.food -= 6
		Simulation.Characters.apply(s,"rescue")
		x.memory[2] = "rescue"
	else:
		x.dispute = 0
		x.agreement = choice
		if choice=="mediate":
			x.rotation = 4
			Ties.change(x,2,20,"mediate",s.turn)
			s.neighbours.harbor.cash += cost
		elif choice=="split":
			Ties.change(x,2,10,"split",s.turn)
		else:
			x.next = 0 if choice=="coast_first" else 1
			Ties.change(x,2,-5,"priority",s.turn)
		x.reaction = Simulation.Characters.apply(s,choice)
	s._sea_order = choice
	return ""

# Shared by the preview and settlement. Only local budgets fund these trips.
static func sail(x: Dictionary,rows: Dictionary,seed_id: int,t: int,greenhouse=false) -> Dictionary:
	var agreement = x.get("agreement","")
	x.erase("agreement")
	var sponsor = x.get("sponsor",-1)
	x.erase("sponsor")
	if not agreement: x.erase("reaction")
	x.routes = []
	x.event = "quiet"
	var season = posmod(t-FIRST+posmod(seed_id,3),8)
	x.harvest = 10 if season in [4,5] else 22+posmod(seed_id+t,4)
	if x.mill: x.harvest += 2
	if greenhouse: x.harvest += 3
	x.stock += x.harvest
	x.fed = mini(x.stock,FAMILIES)
	x.stock -= x.fed
	var cargo = {"harbor":0,"academy":0}
	var waiting = []
	for id in PORTS:
		if rows[id].stock<16: waiting.append(id)
	if x.dispute>0:
		x.dispute -= 1
		if x.dispute==0:
			x.rotation = 2
			Ties.change(x,2,8,"truce",t)
			x.event = "truce"
		else: x.event = "dispute"
	if waiting.size()==2 and x.next==1: waiting.reverse()
	# After successful cooperation the ports can share the next crossing unaided.
	if not agreement and waiting.size()==2 and x.rotation==0 and not x.dispute and x.stock>=12 and x.peace>=Ties.FRIEND:
		x.rotation = 2
		x.event = "truce"
	if not agreement and waiting.size()==2 and x.rotation==0 and not x.dispute and x.stock>=12:
		x.dispute = 2
		Ties.change(x,2,-15,"fight",t)
		x.event = "dispute"
	var seats = 2 if x.rotation>0 else (0 if x.dispute and waiting.size()==2 else 1)
	var split = agreement=="split"
	if split: seats = 2
	for id in waiting:
		if seats==0 or x.stock<(10 if split else 12): break
		var edge = PORTS.find(id)
		var ties = Ties.score(x,edge)
		# A port that fell out with Rada misses a sailing to renegotiate.
		if ties<Ties.COLD:
			Ties.change(x,edge,maxi(12,Ties.COLD-ties),"pause",t)
			continue
		var units = mini(2 if split else 4,16-rows[id].stock)
		var gift = rows[id].stock<6 and (x.peace>=40 or ties>=Ties.FRIEND)
		var cost = 0 if gift else units*(1 if ties>=Ties.FRIEND else 2)
		if cost and rows[id].cash<cost+24:
			if edge!=sponsor: Ties.change(x,edge,-5,"unpaid",t)
			continue
		rows[id].cash -= cost
		x.cash += cost
		x.stock -= units
		cargo[id] = units
		x.routes.append({"to":id,"units":units,"cost":cost})
		if edge!=sponsor:
			if split: Ties.change(x,edge,10,"share",t)
			elif gift: Ties.change(x,edge,10,"gift",t)
			else: Ties.change(x,edge,5,"trade",t)
		x.next = 1-edge
		seats -= 1
		if x.event=="quiet": x.event = "trade"
		if gift: x.event = "gift"
	if agreement in ["coast_first","school_first"] and x.routes.size()==1 and waiting.size()==2:
		var skipped = 1-PORTS.find(x.routes[0].to)
		if Ties.record(x,skipped).get("turn")!=t+1:
			Ties.change(x,skipped,-12,"snub",t)
	if x.rotation>0:
		if x.routes.size()==2:
			var prior = Ties.record(x,2)
			if prior.get("turn")==t+1:
				var extra = mini(2,100-x.peace)
				x.peace += extra
				prior.delta += extra
			else: Ties.change(x,2,2,"team",t)
		x.rotation -= 1
	# Buy a mill from the workshop and pay the coast for freight.
	if not x.mill and not x.dispute and x.cash>=42 and x.peace>=45 and not x.routes:
		x.cash -= 24
		rows.academy.cash += 18
		rows.harbor.cash += 6
		for edge in 2:
			if Ties.record(x,edge).get("turn")!=t+1:
				Ties.change(x,edge,8,"mill",t)
		x.mill = true
		x.event = "mill"
	if x.stock>28:
		x.cash += x.stock-28
		x.stock = 28
	return cargo

static func remember(before: Dictionary,s: Dictionary,delivery: Dictionary,shipment: Dictionary):
	if not s.has("sea"):
		if s.turn>=FIRST:
			s.sea = initial()
			# Some worlds start with an existing shipping pact. Completing both
			# neighbours' projects also builds a working route before first contact.
			if posmod(s.seed,4)==1 or (NeighbourDeals.progress(s,"harbor")==2 and NeighbourDeals.progress(s,"academy")==2):
				s.sea.peace = 62
			for id in PORTS:
				var p = NeighbourDeals.view(s,id)
				if Simulation.Outreach.helped(p):
					s.sea.bond = 66
					s.sea.memory[2] = "gift"
				if id=="harbor" and p.history:
					s.sea.memory[0] = "kept" if p.history.back().ok else "missed"
			if s.regions[1].built.school: s.sea.memory[1] = "school"
		return
	var x = s.sea
	if delivery:
		x.memory[0] = "kept" if delivery.ok else "missed"
	for i in 3:
		if s.regions[i].built.school>before.regions[i].built.school:
			x.memory[1] = "school"
			Simulation.Characters.apply(s,"school")
	if s.get("community",{}).size()>before.get("community",{}).size():
		x.memory[1] = "joint"
		Simulation.Characters.apply(s,"joint")
	if shipment.get("units",0)>=6 and shipment.get("choice") in ["half","gift"]:
		x.memory[2] = "gift"
	if not before.security.war and s.security.war:
		if not s.security.has("opponent"): x.bond = maxi(0,x.bond-12)
		x.memory[2] = "war"
	if s.has("_sea_order"):
		x.event = s._sea_order
		s.erase("_sea_order")

static func valid(s: Dictionary) -> bool:
	if s.has("_sea_order"): return false
	if not s.has("sea"): return true
	var x = s.sea
	if s.turn<FIRST or not x is Dictionary or not s.has("neighbours"): return false
	var limits = {"stock":28,"cash":1000000,"bond":100,"peace":100,"rotation":4,"dispute":2,"next":1,"harvest":30,"fed":18}
	for k in limits:
		if not x.get(k) is int or x[k]<0 or x[k]>limits[k]: return false
	if not x.get("mill") is bool or x.harvest>25+2*int(x.mill)+3*int(Simulation.Discoveries.shared(s,0)): return false
	if not x.get("signed") is Array or x.signed.size()>2: return false
	for id in x.signed:
		if id not in PORTS or x.signed.count(id)!=1: return false
	if x.has("sponsor") or x.has("agreement") or not Simulation.Leagues.valid(x,s.turn) or not Ties.valid(x,s.turn): return false
	if x.has("reaction"):
		if x.get("event") not in DEALS or not x.reaction is Array or x.reaction.size()!=3: return false
		for delta in x.reaction:
			if not delta is int or delta < -4 or delta > 5: return false
	if x.get("event") not in Ties.SUPPORT and x.get("event") not in DEALS and x.get("event") not in ["harbor","academy","mill","arrival","quiet","trade","gift","truce","dispute","mediate","buy","rescue"]: return false
	if not x.get("memory") is Array or x.memory.size()!=3: return false
	for m in x.memory:
		if m not in ["","kept","missed","school","joint","gift","war","rescue"]: return false
	if not x.get("routes") is Array or x.routes.size()>2: return false
	var seen = []
	for r in x.routes:
		if not r is Dictionary or r.get("to") not in PORTS or r.to in seen: return false
		if not r.get("units") is int or r.units<1 or r.units>4 or r.get("cost") not in [0,r.units,r.units*2]: return false
		seen.append(r.to)
	return true
