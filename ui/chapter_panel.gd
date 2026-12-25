class_name ChapterPanel
extends RefCounted

const CHOICE_NAMES = {"large":"Большой праздник","small":"Уютный праздник","later":"Ещё ход на подготовку","food":"Отправлять урожай","materials":"Отправлять материалы","keep":"Выполнить наш договор","pass":"Пока отказаться","greenhouse":"Открыть теплицу","workshop":"Расширить мастерскую","lab":"Открыть лабораторию","bridges":"Обновить мосты"}

const INVESTMENTS = {
	"greenhouse":"Больше своего урожая",
	"workshop":"Автоматизация · на станок вдвое меньше энергии",
	"lab":"Навыки во всех районах +8",
	"bridges":"Состояние дорог и зданий везде +15"
}
const RECOMMENDED = {"harvest":"greenhouse","craft":"workshop","trade":"bridges","science":"lab"}

static func outlook(s: Dictionary) -> String:
	var phase = IslandChapter.cycle(s)
	var soon = IslandChapter.cycle(s,1)
	var now = ["Спрос обычный","Спрос высокий","Спрос низкий"][phase]
	if phase == soon: return GameText.message(now)
	return GameText.message(["Через ход цены вернутся к обычным","Через ход подъём · готовь места гостям","Через ход спад · сбереги деньги"][soon])

static func strip(game, parent: Node) -> void:
	var s: Dictionary = game.session.preview()
	var title = "Что построим дальше?"
	if s.has("chapter"):
		var ch: Dictionary = s.chapter
		title = IslandChapter.GOALS[ch.goal]
		if s.turn >= Simulation.turn_limit(s): title = "Глава завершена"
		elif ch.won: title = GameText.format("%s · цель достигнута",title)
		elif IslandChapter.needs_choice(s): title = IslandChapter.CHALLENGES[ch.stage]
		elif ch.choice != "": title = GameText.format("%s · через %d х.",[CHOICE_NAMES[ch.choice],ch.due-s.turn])
	var b = game.button(title,func(): game.open_utility("chapter"),true)
	b.name = "ChapterOpen"
	b.text = GameText.message(title)+"  ›"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row = HBoxContainer.new()
	parent.add_child(row)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	preload("res://ui/community_panel.gd").entry(game,row)
	if s.get("chapter",{}).get("cycles",false) and s.turn < Simulation.turn_limit(s):
		var signal_line = game.label(outlook(s),15,game.WARNING_INK if IslandChapter.cycle(s,1)<0 else game.INK,true)
		signal_line.name = "CycleOutlook"
		parent.add_child(signal_line)

static func icon(key: String, extent: int = 38) -> Control:
	if key not in GameArt.SOURCES:
		var symbol = preload("res://ui/cause_icon.gd").new()
		symbol.kind = key
		return symbol
	var picture = TextureRect.new()
	picture.texture = GameArt.get_icon(key)
	picture.custom_minimum_size = Vector2(extent,extent)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

static func fact(game, v: Node, good: String, text: String, done: bool = false) -> void:
	var row = HBoxContainer.new()
	v.add_child(row)
	row.add_child(icon(good,28))
	row.add_child(game.label(text,16,game.GREEN if done else game.INK,true))
	if done: row.add_child(game.label("✓",20,game.GREEN))

static func choose(game, v: Node, title: String, cmd: Dictionary, name: String) -> Button:
	var error: String = game.session.plan_error(game.session.proposed_plan(cmd))
	var b = game.button(title,func():
		game.close_future()
		game.queue(cmd))
	b.name = name
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not error.is_empty()
	v.add_child(b)
	if error: v.add_child(game.label(error,14,game.MUTED,true))
	return b

static func render(game, v: Node) -> void:
	var s: Dictionary = game.session.preview()
	if not s.has("chapter"):
		v.add_child(game.label("Выбери, чем будет славиться остров",20,game.INK,true))
		for key in IslandChapter.GOALS:
			var goal = key
			var title = GameText.message(IslandChapter.GOALS[goal])
			var text = title+"\n"+GameText.message(IslandChapter.DESCRIPTIONS[goal])
			choose(game,v,text,{"type":"island_goal","value":goal},"Goal_"+goal)
			var b = v.find_child("Goal_"+goal,true,false)
			b.icon = GameArt.get_icon({"harvest":"market","craft":"repair","trade":"port","science":"school"}[goal])
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width",42)
			b.custom_minimum_size.y = 74
		v.add_child(game.label("Впереди ещё минимум 12 ходов.",14,game.MUTED,true))
		return
	var ch: Dictionary = s.chapter
	v.add_child(game.label(IslandChapter.GOALS[ch.goal],22,game.INK,true))
	if s.turn >= Simulation.turn_limit(s):
		fact(game,v,"flag","Цель достигнута!" if ch.won else "Глава завершена",ch.won)
		v.add_child(game.label("Посмотри итоги и то, что ждёт остров дальше.",16,game.INK,true))
		var results = game.button("Итоги и будущее",game.show_epilogue,true)
		results.name = "ChapterResults"
		v.add_child(results)
	elif ch.won:
		fact(game,v,"flag","Цель достигнута!",true)
		v.add_child(game.label("Остров справился. Можно продолжить до конца главы или посмотреть будущее.",16,game.INK,true))
		v.add_child(game.button("Будущее острова",func(): game.close_future(); game.show_epilogue()))
	elif IslandChapter.needs_choice(s):
		render_dilemma(game,v,s)
	elif ch.choice != "":
		fact(game,v,"clock",GameText.format("%s · через %d х.",[CHOICE_NAMES[ch.choice],ch.due-s.turn]))
		v.add_child(game.label("Можно готовить остров: стройки, выплаты и торговлю. Итог будет зависеть от настоящих поставок и покупок.",16,game.INK,true))
	else:
		v.add_child(game.label("Продолжай развивать выбранное направление",16,game.INK,true))
	if ch.get("cycles",false) and s.turn < Simulation.turn_limit(s):
		var phase = IslandChapter.cycle(s)
		var soon = IslandChapter.cycle(s,1)
		var tip = "Обычные цены на билеты и материалы."
		if phase > 0: tip = "Подъём. За билет и за материал платят на монету больше."
		if phase < 0: tip = "Спад. За билет и за материал платят на монету меньше."
		if soon != phase:
			tip = GameText.message(tip)+" "+GameText.message(["Потом цены вернутся к обычным.","Через ход рост. Подготовь места гостям.","Через ход спад. Оставь деньги на счета."][soon])
		fact(game,v,"money",tip)
	v.add_child(HSeparator.new())
	if not ch.won and ch.get("blocker","") != "": v.add_child(game.label(ch.blocker,14,game.WARNING_INK,true))
	if ch.goal == "harvest":
		fact(game,v,"food",GameText.format("Все сыты, ≥80%% еды своей · %d/3 х.",ch.food_streak),ch.food_streak == 3)
		fact(game,v,"port",GameText.format("Поставки по договорам · %d/24 еды",ch.food_sent),ch.food_sent >= 24)
	elif ch.goal in ["trade","science"]:
		fact(game,v,"family",GameText.format("Еда, оплаченные счета и мир · %d/3",ch.steady),ch.steady == 3)
		if ch.goal == "trade":
			var sent = IslandChapter.deliveries(s)-ch.deliveries_start
			fact(game,v,"port",GameText.format("Полные поставки соседям · %d/2",sent),sent >= 2)
			if not ch.won and sent < 2 and ch.stage >= 2 and s.turn < Simulation.turn_limit(s):
				v.add_child(game.button("Заказы соседа",func(): game.open_utility("deals")))
		else:
			var skills = s.regions[1].education
			fact(game,v,"school",GameText.format("Навыки в городе · %d/%d",[skills,ch.skill_target]),skills >= ch.skill_target)
			fact(game,v,"school","Колледж в городе или лаборатория",s.regions[1].built.school > 0 or IslandChapter.invested(ch,"lab"))
	else:
		fact(game,v,"services",GameText.format("Еда и услуги семьям · %d/3 х.",ch.service_streak),ch.service_streak == 3)
		fact(game,v,"equipment",GameText.format("Собрано станков · %d/20",ch.equipment_made),ch.equipment_made >= 20)
		fact(game,v,"school","Колледж или новая мастерская",s.regions[1].built.school > 0 or ch.workshops > 0)
	fact(game,v,"family",GameText.format("Истории острова · %d/3",ch.stage),ch.stage == 3)
	if not ch.outcomes.is_empty():
		var o: Dictionary = ch.outcomes.back()
		v.add_child(game.label(o.detail,14,game.MUTED,true))

static func render_dilemma(game, v: Node, s: Dictionary) -> void:
	var ch: Dictionary = s.chapter
	var row = HBoxContainer.new()
	v.add_child(row)
	row.add_child(PeopleArt.picture([2,2,1][ch.stage],Vector2(62,78),true))
	row.add_child(game.label(IslandChapter.CHALLENGES[ch.stage],20,game.INK,true))
	if ch.stage == 0:
		fact(game,v,"services","Гостям и жителям нужны свободные места")
		v.add_child(game.label("Больше гостей — больше выручки предприятиям. Если мест мало, кто-то останется без услуг.",14,game.MUTED,true))
		for key in ["large","small","later"]:
			var text: String = {"large":"12 гостей · через 2 х. · 12 монет","small":"6 гостей · через 2 х. · бесплатно","later":"12 гостей · через 3 х. · 12 монет"}[key]
			choose(game,v,GameText.message(CHOICE_NAMES[key])+"\n"+GameText.message(text),{"type":"chapter_choice","choice":key},"Chapter_"+key)
		if s.turn+2 > IslandChapter.turn_limit(s): choose(game,v,"Без большого праздника",{"type":"chapter_choice","choice":"pass"},"Chapter_pass")
	elif ch.stage == 1:
		fact(game,v,"port","Две поставки → доверие и выручка")
		if NeighbourDeals.view(s).has("active"):
			choose(game,v,CHOICE_NAMES.keep,{"type":"chapter_choice","choice":"keep"},"Chapter_keep")
		else:
			for key in ["food","materials"]:
				var offer = NeighbourDeals.terms(s,key)
				var name = GameText.message(CHOICE_NAMES[key])+"\n"+GameText.format("%d за ход · по %d монеты",[offer.units,offer.price])
				choose(game,v,name,{"type":"chapter_choice","choice":key},"Chapter_"+key)
		v.add_child(game.label("Сначала жители и резерв. Если груза не хватит, сосед потеряет доверие.",14,game.MUTED,true))
		choose(game,v,CHOICE_NAMES.pass,{"type":"chapter_choice","choice":"pass"},"Chapter_pass")
	else:
		v.add_child(game.label("2 хода · 30 монет\n6 материалов и 2 станка",16,game.INK,true))
		var keys = INVESTMENTS.keys()
		var first = RECOMMENDED[ch.goal]
		keys.erase(first)
		keys.push_front(first)
		for key in keys:
			var effect = INVESTMENTS[key]
			if key == "workshop" and not ch.get("cycles",false): effect = "Ещё одно место для сборки станков"
			choose(game,v,GameText.message(CHOICE_NAMES[key])+"\n"+GameText.message(effect),{"type":"chapter_choice","choice":key},"Chapter_"+key)
		choose(game,v,CHOICE_NAMES.pass,{"type":"chapter_choice","choice":"pass"},"Chapter_pass")

static func people(game, v: Node) -> void:
	var who: int = game.selected_person
	var s: Dictionary = game.session.state
	if not ResidentRequests.active(s).is_empty():
		var request = game.button("Просьба жителя",func(): game.open_utility("request"),true)
		request.name = "OpenResidentRequest"
		v.add_child(request)
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for i in 3:
		var person = i
		var b = game.button("",func(): game.selected_person = person; game.open_utility("people"),i == who)
		b.icon = PeopleArt.texture(i,true)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.custom_minimum_size = Vector2(64,64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.accessibility_name = GameText.message(IslandPeople.role(s,i))
		b.name = "Person_"+str(i)
		tabs.add_child(b)
		if IslandPeople.achieved(s,i) > 0: preload("res://ui/family_dream.gd").pin_to(b,i)
	var row = HBoxContainer.new()
	v.add_child(row)
	row.add_child(PeopleArt.picture(who,Vector2(50,50),true))
	var copy = VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	copy.add_child(game.label(IslandPeople.role(game.session.state,who),18,game.INK,true))
	if s.has("crossing") and Simulation.Crossing.CAST[s.crossing.key]==who:
		preload("res://ui/crossing_panel.gd").entry(game,v)
	preload("res://ui/initiative_panel.gd").entry(game,v,Simulation.Ideas.IDS[who])
	preload("res://ui/family_dream.gd").card(game,v,who)
	var phase = IslandPeople.family(s,who)
	if phase >= 0:
		var family = HBoxContainer.new()
		v.add_child(family)
		if phase==2:
			family.add_child(preload("res://ui/generation_panel.gd").picture(who,false,60))
		else:
			var portrait = preload("res://ui/island_finale.gd").Portrait.new()
			portrait.phase = phase
			portrait.who = who
			portrait.custom_minimum_size = Vector2(62,60)
			portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			family.add_child(portrait)
		family.add_child(game.label(IslandPeople.LATER[who] if phase == 2 and IslandPeople.achieved(s,who) > 0 else IslandPeople.FAMILY[who][phase],16,game.INK,true))
	var turn = ResidentRequests.memory(s,who)
	if turn >= 0:
		var note = game.panel(v,Color("e2edde"))
		var stamp = game.label(GameText.format("✓ Ход %d",[turn]),14,game.GREEN,true)
		stamp.name = "MemoryTurn"
		note.add_child(stamp)
		var message = game.label(ResidentRequests.THANKS[who],16,game.INK,true)
		message.name = "ResidentThanks"
		note.add_child(message)
	v.add_child(game.label(IslandPeople.story(s,who),16,game.INK,true))
	var path = GridContainer.new()
	path.columns = 4
	v.add_child(path)
	var captions = [["Урожай","Дорога","Теплица","Соседи"],["Мечта","Колледж","Домой","Практика"],["Причал","Ярмарка","Заказ","Доверие"]]
	if who == 1 and s.regions[1].built.school == 0 and NeighbourDeals.view(s,"academy").met > 0: captions[1][1] = "Обмен"
	for i in 4:
		var tile = VBoxContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		path.add_child(tile)
		tile.add_child(icon(IslandPeople.ICONS[who][i]))
		var name = game.label(captions[who][i],14,game.INK,true)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(name)
		var status = game.label("✓" if IslandPeople.milestones(s,who)[i] else "·",18,game.GREEN)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(status)

static func deals(game, v: Node) -> void:
	var s: Dictionary = game.session.preview()
	var p = NeighbourDeals.view(s)
	var row = HBoxContainer.new()
	v.add_child(row)
	row.add_child(PeopleArt.picture(2,Vector2(64,84),true))
	row.add_child(game.label("Проверенный партнёр" if p.reputation >= 65 else ("Доверие пошатнулось" if p.reputation < 45 else "Знакомимся с соседом"),20,game.INK,true))
	if p.has("active"):
		var d: Dictionary = p.active
		fact(game,v,d.good,GameText.format("%s · ещё %d поставки",[d.name,d.left]))
		v.add_child(game.label(GameText.format("%d за ход · по %d монеты",[d.units,d.price]),16,game.INK,true))
	else:
		for key in NeighbourDeals.OFFERS:
			var d = NeighbourDeals.terms(s,key)
			fact(game,v,d.good,d.name)
			choose(game,v,GameText.format("%d за ход · по %d монеты",[d.units,d.price]),{"type":"contract","value":key},"Contract_"+key)
	if not p.history.is_empty():
		v.add_child(game.label("Сосед помнит последние поставки",16,game.INK,true))
		for receipt in p.history:
			fact(game,v,receipt.good,"Обещание выполнено" if receipt.ok else "Груза не хватило",receipt.ok)
	v.add_child(game.label("Жители покупают первыми. Дома остаётся еды на ход, 25 материалов или 4 станка. Выполненные обещания открывают заказы и лучшую цену. Выручка — предприятиям.",14,game.MUTED,true))

static func trade(game, v: Node, s: Dictionary) -> void:
	for good in ["food","fuel"]:
		fact(game,v,good,"Закупка еды" if good == "food" else "Закупка топлива")
		var row = HBoxContainer.new()
		v.add_child(row)
		for mode in ["fixed","reserve"]:
			var channel = good; var value = mode
			var b = game.button("Каждый ход" if mode == "fixed" else "Запас на 2 хода",func(): game.queue({"type":"trade_rule","channel":channel,"value":value}),TradePolicy.mode(s,good) == mode)
			b.name = "TradeRule_"+good+"_"+mode
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(b)
	v.add_child(game.label("«Запас на 2 хода» докупает только недостающее до производства. Платят предприятия. Для еды сначала включи покупки у соседей.",14,game.MUTED,true))
