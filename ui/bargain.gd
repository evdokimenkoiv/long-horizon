extends RefCounted

const ASK = {"food":"Запасы тают. Привезёшь еду?","materials":"Нужны материалы для пристани.","equipment":"Нужны станки для учеников."}

static func voice(game,v,id,p,text):
	var row = HBoxContainer.new()
	v.add_child(row)
	var face = preload("res://ui/sea_chart.gd").new()
	face.portrait_only = NeighbourDeals.PARTNERS.find(id)
	face.worried = NeighbourDeals.premium(p)<0
	face.custom_minimum_size = Vector2(52,56)
	row.add_child(face)
	var author = GameText.message("Лина" if id=="harbor" else "Тео")
	row.add_child(game.label(author+" · "+GameText.message(text),16,game.INK,true))

static func entry(game,v,s,id,p):
	var card = game.panel(v,Color("fff1d2") if NeighbourDeals.premium(p)<0 else Color("def2ec"))
	if p.has("active"):
		var d = p.active
		ChapterPanel.fact(game,card,d.good,GameText.message(d.name)+" · "+GameText.format("Осталось рейсов: %d",[d.left]))
		card.add_child(game.label(GameText.format("%d за ход · по %d монеты",[d.units,d.price]),16,game.INK,true))
		if p.history and p.history.back().turn==d.signed+1:
			memory(game,card,p,true)
		return
	if s.security.war:
		voice(game,card,id,p,"Для нового договора нужен мир.")
		return
	var preferred = NeighbourDeals.request(s,id)
	var tentative = NeighbourDeals.premium(p)<0 or s.turn+2>IslandChapter.turn_limit(s)
	voice(game,card,id,p,"Давай начнём с одного рейса." if tentative else ASK[preferred])
	if p.history: memory(game,card,p,false)
	var choices = NeighbourDeals.offers(id)
	if choices[0]!=preferred: choices.reverse()
	for item in choices:
		var key = item
		var d = NeighbourDeals.terms(s,key,id,tentative)
		var title = GameText.message(d.name)+"  ›"
		if key==preferred:
			title += "\n"+GameText.message("Пробный рейс" if tentative else "Два рейса")+" · "+GameText.format("за рейс %d",[d.units*d.price])
		var b = game.button(title,func():
			game.offer_key = key
			game.offer_trial = tentative
			game.open_utility("bargain"),key==preferred)
		b.name = "Contract_"+key
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.icon = GameArt.get_icon({"food":"roads","materials":"work","equipment":"repair"}[d.good])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",32)
		card.add_child(b)

static func memory(game,v,p,locked):
	var last = p.history.back()
	var trail = HBoxContainer.new()
	v.add_child(trail)
	for receipt in p.history.slice(maxi(0,p.history.size()-2)):
		var label = GameText.format("Ход %d",[receipt.turn])
		var item = VBoxContainer.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trail.add_child(item)
		item.add_child(game.label(label,14,game.MUTED,true))
		ChapterPanel.fact(game,item,receipt.good,("%d / %d" if receipt.ok else "! %d / %d") % [receipt.units,receipt.promised],receipt.ok)
	var caption = "Второй рейс по прежней цене."
	if not locked:
		if not last.ok: caption = "Война сорвала рейс. На 1 ниже обычной цены за штуку." if last.war else "Груз неполный. На 1 ниже обычной цены за штуку."
		elif NeighbourDeals.premium(p)>0: caption = "Два полных рейса подряд. Доплачу 1 за штуку!"
		elif p.history.size()>1: caption = "Снова полный груз! Возвращаю обычную цену."
		else: caption = "Ещё один полный рейс — и доплачу 1 за штуку."
	v.add_child(game.label(caption,15,game.GREEN if last.ok else game.WARNING_INK,true))

# Only suggest a substitution when this same plan can actually ship it.
static func counteroffer(game,v,id,key):
	var g = game.session
	if id=="harbor":
		var other = "food" if key=="materials" else "materials"
		var orders = g.proposed_plan({"type":"contract","partner":id,"value":other,"trial":true})
		var result = preview(g,orders)
		if result.ok and NeighbourDeals.view(result.state,id).history.back().ok:
			var change = game.button("Лина · Тогда привези еду" if other=="food" else "Лина · Тогда привези материалы",func():
				game.offer_key = other
				game.offer_trial = true
				game.open_utility("bargain",false),true)
			change.name = "CounterOffer"
			change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(change)
			return
	var wait = game.button("Лина · Отложим без штрафа" if id=="harbor" else "Тео · Отложим без штрафа",func(): game.close_future(),true)
	wait.name = "DeclineOffer"
	wait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(wait)

static func preview(g,plan):
	for fallback in IslandChronicle.quiet_orders(g.state):
		if not plan.any(func(c):return c.type==fallback.type): plan.append(fallback)
	return Simulation.step(g.state,plan,false)

static func render(game,v,frame):
	var g = game.session
	var s = g.preview()
	var id = game.selected_partner
	var p = NeighbourDeals.view(s,id)
	var key = game.offer_key
	var trial = game.offer_trial
	var card = game.panel(v,Color("def2ec") if NeighbourDeals.premium(p)>=0 else Color("fff1d2"))
	voice(game,card,id,p,"Тогда один рейс. Второй не обещай." if trial else "Жду два рейса подряд. Первый уже в этот ход.")
	if p.history: memory(game,card,p,false)
	var d = NeighbourDeals.terms(s,key,id,trial)
	ChapterPanel.fact(game,v,d.good,GameText.message(d.name)+" · "+GameText.format("%d за рейс",[d.units]))
	var regular = NeighbourDeals.terms(s,key,id).price
	var cost = GameText.format("За штуку · %d",[regular])
	if trial: cost += GameText.format(" → %d за пробный рейс",[d.price])
	v.add_child(game.label(cost,15,game.INK,true))
	var row = HBoxContainer.new()
	v.add_child(row)
	for option in [false,true]:
		var short = option
		var price = NeighbourDeals.terms(s,key,id,short).price
		var title = GameText.message("Пробный рейс" if short else "Два рейса")+"\n"+GameText.format("За рейс · %d",[price*d.units])
		var b = game.button(title,func():
			game.offer_trial = short
			game.open_utility("bargain",false),short==trial)
		b.name = "TrialOffer" if short else "FullOffer"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(b)
	var cmd = {"type":"contract","partner":id,"value":key,"trial":trial}
	var plan = g.proposed_plan(cmd)
	var risky = false
	var error = g.plan_error(plan)
	if not error:
		var result = preview(g,plan)
		if result.ok:
			var r = NeighbourDeals.view(result.state,id).history.back()
			preload("res://ui/voices.gd").entry(game,v,result.state,true,id+("_ok" if r.ok else "_miss"))
			var forecast = game.panel(v,Color("def2ec") if r.ok else Color("fff1d2"))
			ChapterPanel.fact(game,forecast,r.good,GameText.format("Сейчас доставим %d из %d",[r.units,r.promised]),r.ok)
			forecast.add_child(game.label(GameText.format("Выручка предприятий · %d",[r.price*r.units]),15,game.INK,true))
			if not r.ok:
				forecast.add_child(game.label("Обещание под угрозой. Жители и запас важнее.",15,game.WARNING_INK,true))
				risky = true
				counteroffer(game,frame,id,key)
			elif trial:
				var next = NeighbourDeals.terms(result.state,key,id).price
				forecast.add_child(game.label(GameText.format("За штуку в новом заказе · %d",[next]),15,game.GREEN,true))
			else: forecast.add_child(game.label("На следующий ход нужен такой же груз.",15,game.MUTED,true))
		else: error = result.error
	if error:
		v.add_child(game.label(error,15,game.WARNING_INK,true))
		if Simulation.Security.relation(s,id)<45:
			preload("res://ui/diplomacy.gd").entry(game,v,s,id)
	var caption = "Обещаю один рейс" if trial else "Обещаю два рейса"
	var sign = game.button("Всё равно обещать" if risky else caption,func():
		game.close_future()
		game.queue(cmd),not risky)
	sign.disabled = not error.is_empty()
	sign.name = "SignOffer"
	sign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(sign)
