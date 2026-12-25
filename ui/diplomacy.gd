extends RefCounted

const Rules = preload("res://core/security.gd")
const NAMES = NeighbourDeals.NAMES

static func open(game,action="talk"):
	game.diplomatic_action = "ceasefire" if game.session.state.security.war else action
	game.open_utility("diplomacy")

static func pair_line(game,v,id,from_value,to_value):
	var line = HBoxContainer.new()
	v.add_child(line)
	line.add_child(ChapterPanel.icon("port" if id=="harbor" else "repair",32))
	line.add_child(game.label(NAMES[id],15,game.INK,true))
	var tone = game.GREEN if to_value>from_value else (game.WARNING_INK if to_value<from_value else game.MUTED)
	var value = game.label("%d → %d" % [from_value,to_value],17,tone)
	value.name = "Reaction_"+id
	line.add_child(value)

static func totals(game,v,before,after):
	for id in NeighbourDeals.PARTNERS:
		pair_line(game,v,id,Rules.relation(before,id),Rules.relation(after,id))

static func entry(game,v,s,id):
	var text = GameText.format("Отношения %d · дипломатия",[Rules.relation(s,id)])
	var delta = game.session.state.report.get("relation_changes",{}).get(id,0)
	if delta and not game.session.queued: text += " (%+d)" % delta
	var b = game.button(text+"  ›",func(): open(game))
	b.name = "Diplomacy"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)

static func render(game,v,frame):
	var g = game.session
	var action = game.diplomatic_action
	var partner = game.selected_partner
	var cmd = {"type":"security","action":action}
	if action=="ceasefire":
		partner = g.state.security.get("opponent","")
		v.add_child(game.label("Перемирие",18,game.INK,true))
		if partner: v.add_child(game.label(NAMES[partner],16,game.INK,true))
	else:
		cmd.partner = partner
		for group in [NeighbourDeals.PARTNERS,["talk","purchase","campaign"]]:
			var row = HBoxContainer.new()
			v.add_child(row)
			for key in group:
				var item = key
				var title = NAMES.get(key,{"talk":"Диалог","purchase":"Выкуп","campaign":"Поход"}.get(key,""))
				var b = game.button(title,func():
					if item in NAMES: game.selected_partner = item
					else: game.diplomatic_action = item
					game.open_utility("diplomacy",false),key in [partner,action])
				b.name = "Target_"+key
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(b)
	if action!="ceasefire":
		if g.state.security.cooldown:
			v.add_child(game.label(GameText.format("Поставка на склад через %d х.",[g.state.security.cooldown]),15,game.MUTED,true))
		else:
			v.add_child(game.label("У нас и соседа один пограничный склад. Оба острова хотят забрать груз.",15,game.INK,true))
	var orders = g.proposed_plan(cmd)
	var error = g.plan_error(orders)
	# Compare the direct response separately from other orders and deliveries.
	var before = g.state.duplicate(true)
	var factor = Simulation.imports_for_plan(g.state,orders)
	for i in range(orders.size()-1):
		if Simulation.command(before,orders[i],factor): break
	var after = before.duplicate(true)
	after._voices = []
	Rules.react(after,partner,action)
	if action=="campaign":
		preload("res://ui/crossing_panel.gd").scene(game,v,Simulation.Crossing.choose(before,partner),0)
	elif action=="ceasefire" and before.has("crossing"):
		preload("res://ui/crossing_panel.gd").scene(game,v,before.crossing.key,1)
	var card = game.panel(v,Color("fff1d2") if action=="campaign" else Color("def2ec"))
	card.add_child(game.label("Как отреагируют соседи",17,game.INK,true))
	totals(game,card,before,after)
	if after._voices: preload("res://ui/voices.gd").link(game,card,after._voices,true)
	var reason = {"purchase":"Сосед получает 100 монет. Новый груз через 8 ходов.","talk":"Склад остаётся общим. Переговоры повышают доверие.","campaign":"Второй остров боится нападения. На время войны обе торговые льготы пропадут.","ceasefire":"Соседи рады, что бои прекратятся."}
	if action=="purchase":
		ChapterPanel.fact(game,card,"equipment",Rules.ACTIONS.purchase.effect)
	if action=="campaign":
		ChapterPanel.fact(game,card,"equipment","Только при победе через 4 хода получим 24 материала и 4 станка.")
		if before.has("sea"): card.add_child(game.label("Рада потеряет до 12 доверия к нам.",14,game.WARNING_INK,true))
	card.add_child(game.label(reason[action],15,game.INK,true))
	for id in NeighbourDeals.PARTNERS:
		var old = Rules.relation(before,id)
		var new_value = Rules.relation(after,id)
		if (old<45)!=(new_value<45):
			var status = "Снова можно договариваться" if new_value>=45 else "Новые заказы закрыты"
			card.add_child(game.label(GameText.message(NAMES[id])+" · "+GameText.message(status),15,game.INK,true))
	if before.security.relations<60 and after.security.relations>=60 and action=="talk":
		card.add_child(game.label("Оба острова за договор о еде.",14,game.GREEN,true))
	if action=="campaign":
		v.add_child(game.label("2-й ход — уедут мастера. 3-й — износ станков. 4-й — уйдут покупатели.",15,game.WARNING_INK,true))
		preload("res://ui/joint_panel.gd").warning(game,v,before)
		for id in NeighbourDeals.PARTNERS:
			if NeighbourDeals.benefit_turns(before,id):
				ChapterPanel.fact(game,v,"fuel" if id=="harbor" else "equipment","Топливо подорожает вдвое" if id=="harbor" else "Цех потеряет помощь мастеров")
		v.add_child(game.label(Rules.ACTIONS[action].detail,14,game.MUTED,true))
	if not error:
		var result = Simulation.step(g.state,orders,false)
		if result.ok:
			var diff = false
			for id in NeighbourDeals.PARTNERS:
				if Rules.relation(result.state,id)!=Rules.relation(after,id): diff = true
			if diff:
				v.add_child(game.label("Итог со всеми решениями и рейсами",15,game.INK,true))
				totals(game,v,g.state,result.state)
		else: v.add_child(game.label(result.error,14,game.WARNING_INK,true))
	if g.queued.any(func(c):return c.type=="security" and c.action==action):
		v.add_child(game.label("Заменит это действие в плане.",14,game.MUTED,true))
	if error: v.add_child(game.label(error,15,game.WARNING_INK,true))
	var cost = Rules.ACTIONS[action].cost
	var confirm = game.button(GameText.format("В план · %d монет",[cost]) if cost else "Добавить в план",func():
		game.close_future()
		game.queue(cmd),true)
	confirm.name = "DiplomacyConfirm"
	confirm.disabled = not error.is_empty() or g.state.turn>=Simulation.turn_limit(g.preview())
	frame.add_child(confirm)
