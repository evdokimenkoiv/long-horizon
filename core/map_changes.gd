class_name MapChanges
extends RefCounted

# A small, finite vocabulary shared by simulation results and the map. Markers
# describe observed transfers/conditions, never guess a cause from total GDP.
const ICONS = ["food","fuel","energy","materials","equipment","services","money","roads","power","school","repair","work","port","family","shield","flag","water","health","clock"]
const EVENTS = {
	"harvest":[0,"water","food","Сухо на полях","Полив защищает урожай от этой засухи."],
	"grid":[1,"energy","power","Нагрузка на сеть","Ремонт снимает ограничение мощности от этого события."],
	"port":[2,"port","food","Граница задерживает груз","Ограничена вместимость поставок еды и топлива."],
	"fuel":[2,"port","fuel","Проверка в порту","Ограничена вместимость поставок еды и топлива."],
	"exchange":[1,"school","services","Обмен преподавателями","Обучение повышает квалификацию во всех районах."],
	"training":[1,"school","services","Стажировки на острове","За местное обучение платим предприятиям острова."],
	"export":[2,"materials","money","Заказ на материалы","Резерв для строек остаётся дома. Выручка — предприятиям."],
	"health":[1,"health","services","Службам нужна помощь","Болезнь временно ограничивает доступность услуг."],
	"workshop":[1,"repair","roads","Профилактика объектов","Мастерские восстанавливают объекты во всех районах."],
	"flood":[1,"water","materials","Переправа затоплена","Подвоз сырья ограничивает выпуск материалов."],
	"equipment":[2,"port","equipment","Станки для острова","Оборудование пополняет запас для будущих строек."],
	"food_relief":[2,"port","food","Запас еды от соседа","Еда поступает на общий рынок; семьи покупают её за свои деньги."],
	"grain_ship":[2,"food","equipment","Обмен с соседом","Зерно отправляется сейчас, станки прибудут позднее. Война задерживает обратный рейс."]}
const SHOCKS = {
	"food":[0,"water","food","Засуха на полях","Погода снижала возможный урожай в этом квартале."],
	"energy":[1,"energy","power","Сеть ограничена","Часть мощности была недоступна в этом квартале."],
	"imports":[2,"port","fuel","Поставки ограничены","В этом квартале по границе проходило меньше еды и топлива."],
	"services":[1,"health","services","Службы болеют","Болезнь ограничивала возможный выпуск услуг."],
	"materials":[1,"water","materials","Сырьё задержалось","Затопленная переправа ограничивала выпуск материалов."]}
const PROTECTIONS = {
	"food":"Полив защитил посевы от этой засухи.",
	"energy":"Аварийный ремонт снял ограничение мощности от этого события.",
	"imports":"Обходной маршрут сохранил обычную вместимость поставок еды и топлива.",
	"services":"Поддержка местных служб сняла ограничение выпуска от этой болезни.",
	"materials":"Временная переправа сохранила подвоз сырья к мастерским."}

static func cue(id: String, place: int, cause: String, effect: String, title: String, detail: String, tone: int = 0, motion: String = "pulse") -> Dictionary:
	return {"id":id,"place":place,"cause":cause,"effect":effect,"title":title,"detail":detail,"tone":tone,"motion":motion}

static func valid(item) -> bool:
	if not item is Dictionary or item.get("place") not in [0,1,2] or item.get("tone") not in [-1,0,1]: return false
	if item.get("cause") not in ICONS or item.get("effect") not in ICONS or item.get("motion") not in ["pulse","in","out","repair","alert","stop"]: return false
	for key in ["id","title","detail"]:
		if not item.get(key) is String or item[key].length() > 1000: return false
	return true

static func snapshot(s: Dictionary) -> Dictionary:
	return {"event":s.event.duplicate(),"stocks":s.stocks.duplicate(),"treasury":s.treasury,"firms":s.firms,"households":s.households,
		"security":s.security.duplicate(),"debt":s.debt,"trade":s.trade,"request":ResidentRequests.active(s).get("id",""),
		"education":s.regions.reduce(func(a,r): return a+r.education,0),"condition":s.regions.reduce(func(a,r): return a+r.condition,0)}

static func decision(c: Dictionary, before: Dictionary, after: Dictionary) -> Dictionary:
	var id = "decision:"+c.type
	match c.type:
		"rebuild":
			var r = Simulation.Recovery
			var index = r.KEYS.find(c.key)
			return cue("rebuild:"+c.key,[1,1,2][index],"repair",r.ICONS[index],r.FIXED[index],"Общее дело приносит больше обоим островам." if after.has("ventures") else "Ущерб устранён.",1,"repair")
		"initiative":
			var ventures = Simulation.Ideas.Ventures
			if c.key in ventures.IDS:
				var index = ventures.IDS.find(c.key)
				return cue("venture:"+c.key,[2,0,1][index],"work",ventures.ICONS[index],ventures.TITLES[index],ventures.STORY[index],1,"out")
			var i = Simulation.Ideas.ALL.find(c.key)
			var note = Simulation.Ideas.BENEFIT[i] if c.support else Simulation.Ideas.LOCAL[i]
			return cue(id+":"+c.key,i%3,"family",["food","school","port"][i%3],Simulation.Ideas.TITLES[i],note,1 if c.support else 0,"out" if c.support else "stop")
		"grant":
			var index = Simulation.Discoveries.KEYS.find(c.choice)
			return cue(id+":"+c.choice,index,"school",["food","energy","services"][index],Simulation.Grants.TITLES[index][c.tier],"Сосед вложился в исследование.",1,"pulse")
		"research":
			var k = Simulation.Research.KEYS.find(c.choice)
			return cue(id+":"+c.choice,2*k,"school",["food","services"][k],Simulation.Research.TITLES[k],Simulation.Research.EFFECTS[k],1,"pulse")
		"exchange":
			var upgrade = Simulation.Discoveries.KEYS.find(c.choice)
			return cue(id+":"+c.choice,upgrade,"port",["food","energy","services"][upgrade],Simulation.Exchange.NAMES[upgrade],Simulation.Exchange.EFFECTS[upgrade],1,"in")
		"discover":
			var rules = Simulation.Discoveries
			var tech = rules.KEYS.find(c.choice)
			return cue(id+":"+c.choice,tech,"school",["food","energy","services"][tech],rules.TITLES[tech],rules.CHOICES[rules.MODES.find(c.mode)],1,"out" if c.mode!="keep" else "pulse")
		"invite":
			var researcher = Simulation.Heirs.KEYS.find(c.choice)
			return cue(id+":"+c.choice,researcher,"port","school",Simulation.Science.MOVES[researcher],"Занятия начнутся на следующем ходу.",1,"in")
		"heir": return cue(id+":"+c.choice,Simulation.Heirs.KEYS.find(c.choice),"family",["food","repair","port"][Simulation.Heirs.KEYS.find(c.choice)],Simulation.Heirs.title(c),"Семейный проект запущен.",1)
		"league_build": return cue(id+":"+c.choice,2,"money","port",Simulation.Leagues.SITES[Simulation.Leagues.KEYS.find(c.choice)],"Строим вчетвером!",1)
		"league":
			return cue(id+":"+c.choice,2,"money","port",Simulation.Leagues.NAMES[Simulation.Leagues.KEYS.find(c.choice)],"Мы вступили в союз.",1)
		"joint":
			var item = Simulation.Joint.ITEMS[c.choice]
			return cue(id+":"+c.choice,2,"money",item.icon,item.title,"Все четыре острова внесли свою долю.",1)
		"islands":
			if c.choice in Simulation.Sea.Ties.SUPPORT:
				return cue(id+":"+c.choice,2,"money","port",Simulation.Sea.ACTIONS[c.choice],"Порт получил 8 монет. Рада снова готова торговать.",1)
			if c.choice in ["split","coast_first","school_first"]:
				var fair = c.choice=="split"
				return cue(id+":"+c.choice,2,"food","port",Simulation.Sea.ACTIONS[c.choice],"До двух порций каждому" if fair else "Второй порт ждёт и теряет доверие",1 if fair else -1)
			var note = {"harbor":"Лина привезла 8 топлива","academy":"Тео провёл уроки в городе","mediate":"Два рейса за ход на 4 хода. Отношения с Берегом и мастерами +4, с Радой +5.","buy":"Мы купили зерно у Рады","rescue":"Мы поделились едой с Радой"}
			if c.choice=="harbor": return cue(id+":fuel",2,"materials","fuel",Simulation.Sea.ACTIONS[c.choice],note[c.choice],1,"in")
			if c.choice=="academy": return cue(id+":class",1,"equipment","school",Simulation.Sea.ACTIONS[c.choice],note[c.choice],1)
			return cue(id+":"+c.choice,2,"food" if c.choice=="rescue" else "money","food" if c.choice=="buy" else "port",Simulation.Sea.ACTIONS[c.choice],note[c.choice],1,"in" if c.choice=="buy" else "out")
		"community":
			var place = Simulation.Community.IDS.find(c.value)
			return cue(id+":"+c.value,place,"money","health" if place == 0 else "school",Simulation.Community.NAMES[c.value],Simulation.Community.BENEFIT[c.value],1)
		"island_goal": return cue(id,1,"flag","family",IslandChapter.GOALS[c.value],"Новая глава началась. Впереди праздник, договор и первое своё дело.",1)
		"chapter_choice": return cue(id,2 if after.chapter.stage < 2 else 1,"clock","family","План новой главы","Решение принято. Результат появится в отмеченный ход.")
		"contract": return cue(id+":"+c.get("partner","harbor"),2,"port",c.value,NeighbourDeals.NAMES[c.get("partner","harbor")],"Один пробный рейс. Второй поставки нет." if c.get("trial",false) else "Две поставки. Жители и резерв имеют приоритет; неполную поставку сосед запомнит.")
		"resident_request": return cue(id,ResidentRequests.IDS.find(before.request),"family","flag","Помочь жителю" if c.choice == "accept" else "Отложить просьбу","Просьба проверяет настоящие результаты острова; за обещание награды нет.")
		"trade_rule": return cue(id+":"+c.channel,2,"port",c.channel,"Закупки по правилу","Перед производством пополняем запас на два хода в пределах поставок и денег предприятий." if c.value == "reserve" else "Каждый ход закупаем обычную партию в пределах поставок и денег предприятий.")
		"event":
			var e: Dictionary = before.event
			var d: Array = EVENTS[e.id]
			if c.choice == "wait":
				if e.kind == "opportunity": return cue("event:"+e.id,d[0],d[1],d[2],"Предложение пропущено","Деньги и запасы на это предложение не потрачены.",0,"stop")
				return cue("event:"+e.id,d[0],d[1],d[2],d[3],SHOCKS[e.kind][4],-1,"alert")
			if e.kind != "opportunity": return cue("event:"+e.id,d[0],"repair",d[2],"Защита оплачена",PROTECTIONS[e.kind],1,"repair")
			var detail: String = d[4]
			match e.get("reward",""):
				"education": detail = "Навыки повысились. Оплата — местным предприятиям." if e.id == "training" else "Навыки повысились. Оплата — преподавателям из соседней страны."
				"condition": detail = "Восстановлены существующие объекты. Новых постоянных расходов нет."
				"export": detail = "Отгружено %d материалов. Выручка поступила предприятиям." % (before.stocks.materials-after.stocks.materials)
				"food": detail = "На рынок поступило %d еды. Её покупают семьи, если хватает денег." % (after.stocks.food-before.stocks.food)
				"equipment": detail = "На склад поступило %d оборудования для будущих строек." % (after.stocks.equipment-before.stocks.equipment)
			return cue("event:"+e.id,d[0],d[1],d[2],d[3],detail,1,"out" if e.get("reward") == "export" or e.id == "grain_ship" else "in")
		"project": return cue(id+":"+str(c.region),c.region,"work",c.project,"Работы начались","Материалы и деньги выделены. Результат появится после завершения работ.")
		"market_payout": return cue(id,1,"money","family","Деньги — семьям","Из казны семьям переведено %d монет на покупки." % (after.households-before.households),0,"in")
		"market_order": return cue(id,2,"money","food","Еда закуплена","Из казны оплачено %d еды. Наличие еды ещё не означает, что все смогут её купить." % (after.stocks.food-before.stocks.food),0,"in")
		"tax": return cue(id,1,"family","money","Налог изменён","Новая ставка действует на зарплаты этого квартала. Остаток денег остаётся семьям.")
		"trade":
			var importing = c.get("channel","food") == "food"
			var enabled = c.get("enabled",after.trade != "balanced")
			return cue(id+":"+str(c.get("channel","all")),2,"port" if importing else "materials","food" if importing else "port","Маршруты изменены","Импорт еды и экспорт материалов работают независимо. Фактические грузы показаны отдельно.",0,"pulse" if enabled else "stop")
		"support": return cue(id,1,"money","family","План выплат изменён","Семьи получат доступную сумму после обязательных расходов. Автозаём выплаты не покрывает.")
		"auto_credit": return cue(id,1,"money","clock","Автозаём изменён","Если денег не хватит на уход за постройками и проценты, игра возьмёт заём. Общий лимит займов — 300.")
		"borrow": return cue(id,1,"money","clock","Заём получен","Казна пополнена на %d. Это долг, а не заработанный доход." % (after.debt-before.debt),0,"in")
		"repay": return cue(id,1,"clock","money","Долг погашен","Возвращено %d. На эту часть долга проценты больше не начисляются." % (before.debt-after.debt),1,"out")
		"fair_seating": return cue(id,2,"port","services","Места распределены","Жители покупают услуги первыми." if c.value == "residents" else "Сначала бронируем места гостям: до шести на обычный рейс, до двенадцати на большой праздник. Жителям может остаться меньше услуг.")
		"prepare_sign":
			var place = 0 if c.id == "harvest" else 1
			var effect = "food" if place == 0 else "energy"
			return cue(id,place,"repair" if c.choice == "protect" else ("food" if c.choice == "sell" else "clock"),"money" if c.choice == "sell" else effect,"Подготовка выбрана", "Защита подготовлена заранее. Угроза может не наступить." if c.choice == "protect" else ("Зерно продано за деньги предприятий. Остальной запас сохранён." if c.choice == "sell" else "Решено обойтись запасами. Деньги на защиту не потрачены."))
		"security":
			var data = {
				"food_pact":[2,"flag","food","Договор подписан","Поставки идут три квартала при наличии денег предприятий. Война прекращает договор."],
				"recruit":[0,"money","shield","Армия набрана","Новые бойцы требуют содержания. Набор снижает общую дисциплину."],
				"train":[0,"school","shield","Армия обучена","Обучение повысило дисциплину. Обычное снижение дисциплины за квартал учитывается отдельно."],
				"talk":[2,"flag","port","Переговоры состоялись","Отношения улучшились. При хороших отношениях предприятия выгоднее продают материалы."],
				"purchase":[2,"money","equipment","Груз выкуплен","Нам 24 материала и 4 станка"],
				"campaign":[0,"shield","money","Кампания началась","Война требует содержания, сокращает производство и ограничивает поставки."],
				"ceasefire":[0,"shield","flag","Огонь прекращён","Военные ограничения сняты. Армия продолжает требовать содержания."],
				"reintegrate":[0,"shield","family","Солдаты возвращаются","Армия стала меньше, её содержание снизилось. Состояние границы зависит и от отношений с соседом."]}[c.action]
			return cue(id+":"+c.action,data[0],data[1],data[2],data[3],data[4],-1 if c.action == "campaign" else 0)
	return {}

static func build(before: Dictionary, s: Dictionary, decisions: Array, shocks: Array, security_events: Array) -> Array:
	var result = []
	if s.has("heirs") and s.turn<Simulation.turn_limit(s):
		for i in 3:
			if Simulation.Exchange.ready(s,i) and not Simulation.Exchange.ready(before,i):
				result.append(cue("exchange:"+str(i),i,"school","port",Simulation.Exchange.NAMES[i],"Соседи улучшили наше изобретение.",1,"pulse"))
	var joined = s.report.get("study",{}).get("center",false)
	if joined!=before.report.get("study",{}).get("center",false):
		result.append(cue("science:center",1,"family","school","Научный центр","Школы вместе! Навыки растут вдвое быстрее." if joined else "После мира школы снова объединятся.",1 if joined else -1,"pulse" if joined else "stop"))
	if s.report.has("damage_added"):
		var rules = Simulation.Recovery
		var ix = rules.KEYS.find(s.report.damage_added)
		result.append(cue("damage:"+s.report.damage_added,[1,1,2][ix],"shield",rules.ICONS[ix],rules.LOSS[ix],rules.EFFECT[ix],-1,"stop"))
	for item in decisions:
		if item.is_empty(): continue
		if item.id.begins_with("decision:project:") and s.regions[item.place].built[item.effect] > before.regions[item.place].built[item.effect]: continue
		result.append(item)
	for r in s.regions:
		for key in Catalog.PROJECTS:
			if r.built[key] <= before.regions[r.id].built[key]: continue
			var d = {"roads":["Дорога открыта","Новая дорога уже участвовала в доставке этого квартала."],
				"power":["Станция построена","Первый выпуск — на следующем ходу при наличии топлива."],
				"school":["Колледж открыт","Новые мощности работают со следующего хода. Городской колледж также принимает ребят с полей."],
				"repair":["Ремонт выполнен","Восстановлены существующие объекты. Это не новая постройка и не новая плата за содержание."]}[key]
			result.append(cue("completed:"+key+":"+str(r.id),r.id,"repair" if key == "repair" else "work",key,d[0],d[1],1,"repair"))
	for shock in shocks:
		if shock.factor >= 100: continue
		var d = SHOCKS[shock.kind]
		if result.any(func(item): return item.id.begins_with("shock:"+shock.kind)): continue
		result.append(cue("shock:"+shock.kind,d[0],d[1],d[2],d[3],d[4],-1,"alert"))
	for event in security_events: result.append(event)
	var r: Dictionary = s.report
	var bought = r.imports.food-r.get("bridge_food",0)-r.get("relief",{}).get("harbor",0)
	if bought > 0: result.append(cue("flow:food",2,"port","food","Еда прибыла","Предприятия оплатили %d еды. Она доступна семьям на рынке." % bought,1,"in"))
	if r.imports.fuel > 0: result.append(cue("flow:fuel",2,"port","fuel","Топливо прибыло","Предприятия оплатили %d топлива для станций." % r.imports.fuel,0,"in"))
	if r.exports.materials > 0: result.append(cue("flow:materials",2,"materials","money","Материалы отправлены","За %d материалов предприятия получили %d монет. Это не прямой доход казны." % [r.exports.materials,r.get("material_revenue",r.exports.materials*r.material_price)],1,"out"))
	if r.has("contract") and not r.has("contracts"):
		var d: Dictionary = r.contract
		result.push_front(cue("contract:receipt",2,d.good,"port","Обещание выполнено" if d.ok else "Груза не хватило","Сосед получил всю поставку. Доверие выросло." if d.ok else ("Во время войны поставка не состоялась. Доверие снизилось." if d.war else "Жители и резерв получили приоритет. Обещание выполнено не полностью; доверие снизилось."),1 if d.ok else -1,"out" if d.units > 0 else "stop"))
	if r.get("ship_return",false): result.append(cue("ship:return",2,"port","equipment","Станки прибыли","Сосед выполнил обещание после отправки зерна.",1,"in"))
	if s.has("ship_due") and s.turn >= s.ship_due and not r.get("ship_return",false): result.append(cue("ship:waiting",2,"shield","equipment","Станки ждут мира","Во время войны обратный рейс отложен. Груз прибудет после восстановления мира.",-1,"stop"))
	if r.get("graduate_return",false): result.append(cue("school:return",0,"school","food","Выпускники дома","Новая теплица даст первый урожай на следующем ходу.",1,"in"))
	elif s.get("study_turns",0) > 0 and before.get("study_turns",0) == 0: result.append(cue("school:leave",1,"family","school","Ребята едут учиться","Через два хода группа вернётся и откроет теплицу на полях.",0,"in"))
	if r.produced.equipment > 0: result.append(cue("production:equipment",1,"materials","equipment","Мастерская работает","Оборудование собрано из материалов с использованием свободной энергии.",1))
	elif r.opening.materials+r.command_stock_delta.materials >= 2 and s.regions[1].industry > 0: result.append(cue("production:equipment",1,"energy","equipment","Мастерская ждёт энергии","Основные производства получили энергию первыми. На сборку оборудования её не хватило.",-1,"alert"))
	if r.has("pact_food") and r.pact_food == 0: result.append(cue("pact:missed",2,"money","food","Груз по договору не пришёл","Договор прекращён войной." if not s.security.has("pact_turns") and s.security.war else "У предприятий мало денег, либо поставки ограничили события и война.",-1,"alert"))
	if before.security.has("pact_turns") and not s.security.has("pact_turns") and not s.security.war: result.append(cue("pact:ended",2,"clock","port","Договор завершён","Последний срок поставки прошёл. Для новых рейсов можно заключить следующий договор."))
	if r.energy_available < r.energy_need: result.append(cue("energy:shortage",1,"fuel","energy","Энергии не хватает","Проверь топливо и состояние станций. Если этого хватает, нужна более мощная станция.",-1,"alert"))
	if r.get("unpaid_upkeep",0) > 0: result.append(cue("budget:upkeep",1,"money","repair","Содержание не оплачено","На обслуживание не хватило денег. Объекты изнашиваются быстрее.",-1,"alert"))
	if r.get("unpaid_interest",0) > 0: result.append(cue("budget:interest",1,"money","clock","Проценты не оплачены","Эти проценты нужно заплатить на следующем ходу. Новых процентов на них нет.",-1,"alert"))
	if r.borrowed > 0: result.append(cue("budget:credit",1,"money","clock","Взят аварийный заём","Обязательные расходы оплачены новым долгом. Это не доход страны.",-1))
	if r.support < r.support_limit: result.append(cue("budget:support",1,"money","family","Выплаты сокращены","После обязательных расходов на обещанные выплаты не хватило денег.",-1,"alert"))
	if r.services_sold < r.service_need: result.append(cue("market:services",1,"services","family","Не всем хватило услуг","Услуг мало." if r.service_available <= r.services_sold else "Услуги есть, но после покупки еды семьям не хватило денег.",-1))
	if s.has("prosperity_turn") and not before.has("prosperity_turn"): result.append(cue("fair:open",2,"flag","services","Ярмарка открыта","Три квартала подряд: еды хватает, бюджет покрывает счета, страна живёт в мире.",1))
	elif r.has("fair_delay"): result.append(cue("fair:delay",2,"clock","services",r.fair_delay,"Площадка остаётся. Для открытия снова нужны три мирных хода с едой для всех и деньгами на счета.",-1))
	if r.get("ferry_open",false) and r.exports.services > 0: result.append(cue("fair:guests",2,"port","services","Гости на ярмарке","Гости оплатили места. Каждое место использует одну единицу услуг.",1,"in"))
	if not r.get("ferry_open",true) and before.has("prosperity_turn"): result.append(cue("fair:war",2,"shield","port","Паром ждёт мира","Во время войны пассажирских рейсов нет.",-1,"alert"))
	# A compact balance marker explains finance without drawing fictitious
	# export coins directly into the treasury.
	result.append(cue("budget:balance",1,"money","money","Казна пополнилась" if r.balance > 0 else ("Казна уменьшилась" if r.balance < 0 else "Казна без изменений"),"Налоги, решения, содержание, выплаты и долг вместе определяют остаток казны.",signi(r.balance)))
	return result

static func on_map(s: Dictionary) -> Array:
	var result = []
	if not s.event.is_empty():
		var d = EVENTS[s.event.id]
		var item = cue("choice:"+s.event.id,d[0],d[1],d[2],d[3],d[4])
		item.choice = true
		result.append(item)
	result.append_array(s.report.get("map_changes",[]))
	return result
