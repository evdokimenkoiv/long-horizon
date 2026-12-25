class_name IslandChapter
extends RefCounted

const GOALS = {"harvest":"Щедрый остров","craft":"Город мастеров","trade":"Остров купцов","science":"Остров знаний"}
const CHALLENGES = ["Праздник у моря","Заказ соседа","Первое своё дело"]
const CHOICES = [["large","small","later","pass"],["food","materials","keep","pass"],["greenhouse","workshop","lab","bridges","pass"]]

const DESCRIPTIONS = {
	"harvest":"Выращивай еду для своих и соседей.",
	"craft":"Собирай станки и развивай услуги.",
	"trade":"Выполни две поставки. Не оставь семьи без еды.",
	"science":"Подними навыки в городе. Открой колледж или лабораторию."
}

# Prices are known before committing a turn. Existing chapters retain their old rules.
static func cycle(s: Dictionary, ahead: int = 0) -> int:
	var ch = s.get("chapter",{})
	if not ch.get("cycles",false): return 0
	return [0,0,1,1,0,0,-1,-1][posmod(s.turn-ch.started+ahead,8)]

static func deliveries(s: Dictionary) -> int:
	return NeighbourDeals.view(s).met + NeighbourDeals.view(s,"academy").met

static func invested(ch: Dictionary, key: String) -> bool:
	return ch.get("stage",0) == 3 and ch.outcomes[2].choice == key

static func turn_limit(s: Dictionary) -> int:
	if s.has("heirs"): return s.heirs.from+Simulation.Heirs.YEARS+Simulation.Heirs.LENGTH
	return maxi(Catalog.MAX_TURNS,s.chapter.started+12) if s.has("chapter") else Catalog.MAX_TURNS

static func available(s: Dictionary) -> bool:
	return not s.has("heirs") and s.has("prosperity_turn") and not s.has("chapter") and s.turn <= Catalog.MAX_TURNS

static func choose(s: Dictionary, goal) -> String:
	if goal not in GOALS or not available(s): return "Новая цель доступна после открытия ярмарки."
	s.chapter = {"cycles":true,"deliveries_start":deliveries(s),"skill_target":mini(100,s.regions[1].education+8),"steady":0,"goal":goal,"started":s.turn,"stage":0,"available":s.turn+1,"choice":"","due":0,"food_streak":0,"service_streak":0,"food_sent":0,"equipment_made":0,"greenhouses":0,"workshops":0,"outcomes":[],"won":false}
	return ""

static func needs_choice(s: Dictionary) -> bool:
	return s.has("chapter") and s.chapter.stage < 3 and s.chapter.choice == "" and s.turn >= s.chapter.available

static func respond(s: Dictionary, choice) -> String:
	if not needs_choice(s): return "Эта ситуация больше не ждёт ответа."
	var ch: Dictionary = s.chapter
	if choice not in CHOICES[ch.stage]: return "Выберите вариант для этой ситуации."
	var duration = 3 if choice == "later" else (1 if choice == "pass" else 2)
	if choice != "pass" and s.turn+duration > turn_limit(s): return "До конца главы не хватит ходов на этот план."
	var cost = 0
	if ch.stage == 0:
		cost = 12 if choice in ["large","later"] else 0
	elif ch.stage == 1:
		if choice in ["food","materials"]:
			var error = NeighbourDeals.validate(s,choice)
			if error: return error
		elif choice == "keep" and not NeighbourDeals.view(s).has("active"): return "Действующего договора пока нет."
	elif ch.stage == 2 and choice != "pass":
		cost = 30
		if s.stocks.materials < 6 or s.stocks.equipment < 2: return "Для практики нужны материалы и оборудование."
	if s.treasury < cost: return "Не хватает денег в казне."
	if cost > 0: Simulation.move_money(s,"treasury","firms",cost,"chapter:"+choice)
	if ch.stage == 1 and choice != "pass":
		if choice != "keep": NeighbourDeals.sign(s,choice)
		ch.promised = NeighbourDeals.view(s).active.left
		ch.met_before = NeighbourDeals.view(s).met
	if ch.stage == 2 and choice != "pass":
		s.stocks.materials -= 6; s.stocks.equipment -= 2
	ch.choice = choice
	ch.due = s.turn+duration
	return ""

static func visitor_limit(s: Dictionary) -> int:
	var ch = s.get("chapter",{})
	if not ch.is_empty() and ch.stage == 0 and ch.choice not in ["","pass"] and s.turn+1 == ch.due:
		return 6 if ch.choice == "small" else 12
	return Catalog.FERRY_SEATS

static func greenhouses(s: Dictionary) -> int:
	return s.get("chapter",{}).get("greenhouses",0)

static func unit_energy(s: Dictionary) -> int:
	return 1 if s.get("chapter",{}).get("cycles",false) and invested(s.chapter,"workshop") else Catalog.EQUIPMENT_ENERGY

static func workshop_capacity(s: Dictionary) -> int:
	return 5+s.get("chapter",{}).get("workshops",0)

static func finish_investment(s: Dictionary) -> void:
	var ch = s.get("chapter",{})
	if ch.get("stage",-1) != 2 or ch.due != s.turn: return
	for region in s.regions:
		if ch.choice == "bridges": region.condition = mini(100,region.condition+15)
		if ch.choice == "lab": region.education = mini(100,region.education+8)

static func after_turn(s: Dictionary) -> Array:
	var cues = []
	if not s.has("chapter"): return cues
	var ch: Dictionary = s.chapter
	var r: Dictionary = s.report
	var healthy = r.food_sold == r.food_need and Simulation.budget_ready(r) and r.get("peaceful_quarter",not s.security.war)
	if ch.get("cycles",false):
		ch.steady = mini(3,ch.steady+1) if healthy else 0
		if s.turn-ch.started > 1 and cycle(s,-1) != cycle(s,-2):
			var phase = cycle(s,-1)
			var line = "Гости и покупатели материалов платят на монету больше." if phase == 1 else ("Гости и покупатели материалов платят на монету меньше." if phase == -1 else "Билеты и свободные продажи материалов снова по обычной цене.")
			cues.append(MapChanges.cue("cycle:"+str(s.turn),2,"port","money","Спрос изменился",line,phase))
	ch.blocker = ""
	if not r.get("peaceful_quarter",not s.security.war): ch.blocker = "Для серии нужен мир."
	elif r.food_sold < r.food_need: ch.blocker = "Не все семьи купили еду."
	elif not Simulation.budget_ready(r): ch.blocker = "Налоги не покрыли счета и обещанные выплаты."
	elif ch.goal == "harvest" and r.produced.food*100 < r.food_need*80: ch.blocker = "Для серии нужно больше местного урожая."
	elif ch.goal == "craft" and r.services_sold*100 < r.service_need*80: ch.blocker = "Семьи купили мало услуг."
	# A food region may still trade: specialization does not require autarky.
	ch.food_streak = mini(3,ch.food_streak+1) if healthy and r.produced.food*100 >= r.food_need*80 else 0
	ch.service_streak = mini(3,ch.service_streak+1) if healthy and r.services_sold*100 >= r.service_need*80 else 0
	ch.food_sent += r.exports.food
	ch.equipment_made += r.produced.equipment
	if ch.stage < 3 and ch.choice != "" and s.turn >= ch.due:
		var success = true
		var detail = ""
		match ch.stage:
			0:
				var guests = 6 if ch.choice == "small" else 12
				success = ch.choice != "pass" and r.exports.services >= guests and r.services_sold == r.service_need and healthy
				detail = "Большой праздник отложен. Обычный паром продолжает ходить." if ch.choice == "pass" else ("Гости и жители получили места на празднике." if success else ("Из-за войны гости не приехали." if not r.get("ferry_open",false) else "Праздник прошёл, но мест или покупок хватило не всем."))
				if ch.choice != "pass" and r.get("ferry_open",false) and not success:
					if r.food_sold < r.food_need: detail = "Не все семьи смогли купить еду. Праздник не стал общим."
					elif r.services_sold < r.service_need: detail = "Не всем жителям достались услуги на празднике."
					elif r.exports.services < guests: detail = "Свободных мест не хватило всем приглашённым гостям."
					else: detail = "Праздник состоялся, но налоги не покрыли счета и обещанные выплаты."
			1:
				success = ch.choice != "pass" and NeighbourDeals.view(s).met-ch.get("met_before",0) >= ch.get("promised",2)
				detail = "Обещанные поставки выполнены. Сосед запомнил надёжность." if success else ("Заказ пропущен. Обязательств перед соседом не было." if ch.choice == "pass" else "Договор выполнен не полностью. Следующие поставки помогут вернуть доверие.")
			2:
				success = ch.choice != "pass"
				if ch.choice == "greenhouse": ch.greenhouses += 1
				if ch.choice == "workshop": ch.workshops += 1
				detail = {"lab":"Лаборатория открыта. Жители всех районов освоили новые навыки.","bridges":"Мосты отремонтированы. Со следующего хода грузы легче доставить.","greenhouse":"Ребята открыли теплицу. Первый дополнительный урожай — со следующего хода.","workshop":"Мастерская получила рабочее место. Со следующего хода можно собирать на один станок больше при наличии сырья и энергии.","pass":"Практика отложена. Учёбу и стройки можно продолжить обычными проектами."}[ch.choice]
				if ch.choice == "workshop" and ch.get("cycles",false):
					detail = "Станки собирают автоматы. Со следующего хода на станок нужна одна единица энергии вместо двух."
		var outcome = {"stage":ch.stage,"choice":ch.choice,"ok":success,"turn":s.turn,"detail":detail}
		ch.outcomes.append(outcome)
		cues.append(MapChanges.cue("chapter:"+str(ch.stage),2 if ch.stage < 2 else (0 if ch.choice == "greenhouse" else 1),"family","services" if ch.stage == 0 else ("port" if ch.stage == 1 else "school"),CHALLENGES[ch.stage],detail,1 if success else 0))
		ch.stage += 1; ch.choice = ""; ch.due = 0; ch.available = s.turn
	var goal_ready = false
	match ch.goal:
		"harvest": goal_ready = ch.food_streak >= 3 and ch.food_sent >= 24
		"craft": goal_ready = ch.service_streak >= 3 and ch.equipment_made >= 20 and (s.regions[1].built.school > 0 or ch.workshops > 0)
		"trade": goal_ready = ch.steady >= 3 and deliveries(s)-ch.deliveries_start >= 2
		"science": goal_ready = ch.steady >= 3 and s.regions[1].education >= ch.skill_target and (s.regions[1].built.school > 0 or invested(ch,"lab"))
	if ch.stage == 3 and goal_ready and not ch.won:
		ch.won = true; ch.won_turn = s.turn
		cues.append(MapChanges.cue("chapter:won",2 if ch.goal == "trade" else (0 if ch.goal == "harvest" else 1),"flag",{"harvest":"food","craft":"equipment","trade":"port","science":"school"}[ch.goal],GOALS[ch.goal],"Остров достиг выбранной цели. Можно продолжить развитие до конца главы.",1))
	return cues

static func valid(ch) -> bool:
	if not ch is Dictionary or ch.get("goal") not in GOALS or not ch.get("won") is bool: return false
	if not ch.get("cycles",false) is bool: return false
	if ch.get("cycles",false):
		for key in ["skill_target","deliveries_start","steady"]:
			if not ch.get(key) is int or ch[key] < 0: return false
		if ch.steady > 3 or ch.skill_target > 100 or ch.deliveries_start > 10000: return false
	elif ch.goal in ["trade","science"]: return false
	if not ch.get("blocker","") is String or ch.get("blocker","").length() > 1000: return false
	for key in ["started","stage","available","due","food_streak","service_streak","food_sent","equipment_made","greenhouses","workshops"]:
		if not ch.get(key) is int or ch[key] < 0 or ch[key] > 100000: return false
	if ch.started > Catalog.MAX_TURNS or ch.stage > 3 or ch.food_streak > 3 or ch.service_streak > 3 or ch.greenhouses+ch.workshops > 1: return false
	if not ch.get("choice") is String or (ch.choice != "" and (ch.stage >= 3 or ch.choice not in CHOICES[ch.stage])): return false
	if (ch.choice == "") != (ch.due == 0) or ch.available < ch.started or ch.available > maxi(Catalog.MAX_TURNS,ch.started+12): return false
	if not ch.get("outcomes") is Array or ch.outcomes.size() != ch.stage: return false
	for i in ch.outcomes.size():
		var o = ch.outcomes[i]
		if not o is Dictionary or o.get("stage") != i or o.get("choice") not in CHOICES[i] or not o.get("ok") is bool or not o.get("turn") is int or not o.get("detail") is String: return false
		if o.turn < ch.started or o.detail.length() > 1000: return false
		if i > 0 and o.turn <= ch.outcomes[i-1].turn: return false
	if ch.greenhouses > 0 and (ch.stage != 3 or ch.outcomes[2].choice != "greenhouse"): return false
	if ch.workshops > 0 and (ch.stage != 3 or ch.outcomes[2].choice != "workshop"): return false
	if ch.won and (ch.stage != 3 or not ch.get("won_turn") is int): return false
	for key in ["promised","met_before"]:
		if ch.has(key) and (not ch[key] is int or ch[key] < 0 or ch[key] > 10000): return false
	return true
