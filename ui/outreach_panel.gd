extends RefCounted

const Rules = preload("res://core/outreach.gd")

static func open(game, id = ""):
	game.selected_partner = id if id else Rules.request(game.session.state)
	game.aid_choice = "keep"
	game.aid_purchase = game.session.queued.any(func(c):return c.type=="market_order" and c.get("for_outreach")==true)
	for c in game.session.queued:
		if c.type=="outreach": game.aid_choice = c.choice
	game.open_utility("outreach")

static func entry(game,v,id = ""):
	var g = game.session
	var asking = Rules.request(g.state)
	var record = NeighbourDeals.view(g.state,id).get("outreach",{}) if id else Rules.recent(g.state)
	if asking and (not id or asking==id): record = {}
	if not asking and record.is_empty(): return
	var target = record.id if not record.is_empty() else asking
	var title = GameText.message(NeighbourDeals.NAMES[target])
	if record.is_empty():
		var eta = Simulation.Neighbours.outlook(g.state,target).eta if g.state.has("neighbours") else 0
		title += " · "+GameText.message(preload("res://ui/neighbour_outlook.gd").status(eta))
		if g.queued.any(func(c):return c.type=="outreach"):
			title = GameText.message("Изменить решение")
			if game.forecast_result.ok:
				var r = Rules.recent(game.forecast_result.planned)
				if not r.is_empty(): title = GameText.format("В плане %d · дома %d из %d",[r.units,r.food,r.need])
	else:
		title = GameText.format("Доставлено %d из %d · доверие %d → %d",[record.units,record.get("missing",12),record.before,record.after])
	var b = game.button(title+"  ›",func(): open(game,target))
	b.name = "AidRequest" if record.is_empty() else "AidReceipt"
	b.icon = GameArt.get_icon("family" if record.is_empty() else "port")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",36)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal",game.ticket(Color("fff0c1") if record.is_empty() else Color("def2ec")))
	v.add_child(b)

static func meter(game,v,icon,title,amount,total):
	var row = HBoxContainer.new()
	v.add_child(row)
	row.add_child(ChapterPanel.icon(icon,32))
	var group = VBoxContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(group)
	group.add_child(game.label(GameText.format(title,[amount,total]),15,game.INK,true))
	var line = HBoxContainer.new()
	line.add_theme_constant_override("separation",1)
	group.add_child(line)
	for n in [true,false]:
		var val = amount if n else total-amount
		if val<=0: continue
		var part = ColorRect.new()
		part.custom_minimum_size.y = 9
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_stretch_ratio = val
		part.color = Color("28866d") if n else Color("f5b69a")
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(part)

static func render(game,v,frame):
	var g = game.session
	var id = game.selected_partner
	var p = NeighbourDeals.view(g.state,id)
	var past = p.has("outreach") and Rules.request(g.state)!=id
	v.add_child(game.label(NeighbourDeals.NAMES[id],19,game.INK,true))
	var choice = p.outreach.choice if past else game.aid_choice
	var r = p.get("outreach",{})
	var after = g.state
	var home = {}
	var baseline = {}
	var risk = ""
	var purchase = ""
	var cmd = Rules.order(id,choice)
	if not past:
		var gap = Rules.gap(g.state,id)
		preload("res://ui/neighbour_outlook.gd").render(game,v,g.state,id,true)
		v.add_child(game.label(GameText.format("Отправить заранее %d порций?" if g.state.has("neighbours") and Simulation.Neighbours.outlook(g.state,id).eta>0 else "Не хватает порций: %d. Отправить сейчас?",[gap]),15,game.INK,true))
		if g.preview().security.war:
			v.add_child(game.label("Сначала нужен мир.",16,game.WARNING_INK,true))
			return
		baseline = Simulation.step(g.state,g.proposed_plan(Rules.order(id,"keep")),false)
		if not baseline.ok:
			v.add_child(game.label(baseline.error,16,game.WARNING_INK,true))
			if IslandChapter.needs_choice(g.preview()) or not g.state.event.is_empty():
				var respond = game.button("Выбрать ответ",func(): game.open_utility("chapter" if IslandChapter.needs_choice(g.preview()) else "answer"))
				respond.name = "AidAnswer"
				v.add_child(respond)
			return
		home = Rules.recent(baseline.state)
		var grid = GridContainer.new()
		grid.columns = 2
		v.add_child(grid)
		for option in Rules.UNITS:
			var key = option
			var caption = Rules.NAMES[key]
			if key!="keep":
				caption = GameText.format("Продать %d" if key=="sell" else "Подарить %d",[mini(gap,Rules.UNITS[key])])
			if key=="half" and gap<=6: continue
			var b = game.button(caption,func():
				game.aid_choice = key
				game.aid_purchase = false
				game.open_utility("outreach",false),key==choice)
			b.name = "Aid_"+key
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			grid.add_child(b)
		var result = Simulation.step(g.state,g.proposed_plan(cmd),false)
		if result.ok and choice!="keep" and not g.queued.any(func(c):return c.type=="market_order" and c.get("for_outreach")!=true):
			var combined = cmd.duplicate()
			combined.buy = true
			var orders = g.proposed_plan(combined)
			if not g.plan_error(orders):
				var extra = Simulation.step(g.state,orders,false)
				if extra.ok and (game.aid_purchase or extra.state.report.food_sold>result.state.report.food_sold):
					var cost = extra.state.report.command_spending-result.state.report.command_spending
					purchase = GameText.format("Докупить еду · −%d монет",[cost])
					if game.aid_purchase:
						cmd = combined
						result = extra
						purchase = GameText.format("Без закупки · вернуть %d монет",[cost])
		if not result.ok: return
		after = result.state
		r = Rules.recent(after)
		if home.is_empty() or r.is_empty(): return
		if after.get("stable_quarters",0)<baseline.state.get("stable_quarters",0):
			risk = GameText.message("Погаснут фонари ярмарки." if g.state.get("stable_quarters",0)>0 else "Фонарь ярмарки не зажжётся.")
		for receipt in after.report.contracts:
			if receipt.good=="food" and not receipt.ok and baseline.state.report.contracts.any(func(d): return d.good=="food" and d.ok):
				risk += (" " if risk else "")+GameText.message("Сорвётся заказ на еду.")
	else:
		v.add_child(game.label(GameText.format("Ход %d",[r.turn])+" · "+GameText.message(Rules.RECEIPT[choice]),16,game.INK,true))
	if r.is_empty(): return
	var card = game.panel(v,Color("ffefd8") if r.food<r.need else Color("e1f3eb"))
	meter(game,card,"family","Нашим семьям · %d из %d",r.food,r.need)
	meter(game,card,"port","Соседям · %d из %d",r.units,r.get("missing",12))
	if past and r.has("neighbour_fed"):
		card.add_child(game.label(GameText.format("У соседа сыты %d из %d",[r.neighbour_fed,r.neighbour_need]),15,game.INK,true))
	elif not past and r.get("lead",0)>0 and r.units>0:
		var projected = Simulation.Neighbours.outlook(after,id).rows[r.lead-1]
		var left = projected.need-projected.fed
		card.add_child(game.label("Кризис удастся предотвратить" if left==0 else GameText.format("Ещё не хватает порций: %d",[left]),15,game.GREEN if left==0 else game.WARNING_INK,true))
	var partner = NeighbourDeals.view(after,id)
	var before = r.before if past else p.reputation
	card.add_child(game.label(GameText.format("Доверие · %d → %d",[before,r.after ]),16,game.INK,true))
	if not past and r.units>=6 and choice in ["half","gift"]:
		preload("res://ui/voices.gd").entry(game,v,after,true,"gift_"+id)
		card.add_child(game.label("Подарок укрепит отношения с обоими островами",14,game.GREEN,true))
		preload("res://ui/diplomacy.gd").totals(game,card,baseline.state,after)
	if not past and home.after!=before:
		card.add_child(game.label(GameText.format("Без помощи после договоров · %d",[home.after]),14,game.MUTED,true))
	var reserve = GameText.format("Запас дома · %d",[r.reserve]) if past else GameText.format("Запас дома · %d → %d",[home.reserve,r.reserve])
	card.add_child(game.label(reserve,15,game.INK,true))
	if not past and r.food < home.food:
		card.add_child(game.label(GameText.format("Дома съедят на %d порций меньше",[home.food-r.food]),16,game.WARNING_INK,true))
	elif r.food<r.need: card.add_child(game.label("Дома еды на всех не хватает.",15,game.WARNING_INK,true))
	elif r.reserve==0: card.add_child(game.label("На следующий ход запасов нет.",15,game.WARNING_INK,true))
	if risk: card.add_child(game.label(risk,15,game.WARNING_INK,true))
	if choice=="sell":
		card.add_child(game.label(GameText.format("Предприятиям · +%d монет",[2*r.units]),15,game.INK,true))
	if r.units<mini(r.get("missing",12),Rules.UNITS[choice]): card.add_child(game.label("Часть груза осталась дома." if past else "Груз ограничен запасом еды, местом на судне или деньгами покупателя.",15,game.WARNING_INK,true))
	if purchase:
		var toggle = game.button(purchase,func():
			game.aid_purchase = not game.aid_purchase
			game.open_utility("outreach",false))
		toggle.name = "AidPurchase"
		toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(toggle)
		if cmd.get("buy",false):
			v.add_child(game.label(GameText.format("В казне после хода · %d",[after.treasury]),15,game.INK,true))
	var hint = Simulation.Solidarity.reason(after,id)
	if not hint:
		hint = "Смогут помочь, если будет запас еды." if id=="harbor" else "Смогут помочь, если хватит денег."
	elif not partner.has("dream_turn") and not Rules.helped(partner):
		hint = "Для ответной помощи подари хотя бы 6 порций или исполни мечту."
	elif partner.reputation<65 and not partner.has("relief") and Simulation.Security.relation(after,id)>=45 and not after.security.war:
		hint = "Для ответной помощи нужно 65 доверия. Выполняй заказы."
	v.add_child(game.label(hint,15,game.INK,true))
	if not past:
		var confirm = game.button("В план с закупкой" if cmd.get("buy",false) else "Добавить в план",func():
			game.close_future()
			game.queue(cmd),true)
		confirm.name = "AidConfirm"
		confirm.disabled = choice!="keep" and r.units==0
		frame.add_child(confirm)
