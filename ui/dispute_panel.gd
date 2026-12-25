extends RefCounted

const Sea = Simulation.Sea
const OPTIONS = {"split":"Поделить","mediate":"Два корабля","coast_first":"Сначала Берег","school_first":"Сначала мастера","wait":"Пусть решат сами"}
const REASONS = {
	"split":"Один рейс. Каждому до двух порций.",
	"mediate":"Платим Берегу за второй корабль. Два рейса за ход на 4 хода.",
	"coast_first":"Берег везёт до 4 порций. Тео обидно ждать.",
	"school_first":"Мастера берут до 4 порций. Лине обидно ждать."
}

static func entry(game,v):
	var b = game.button("Сравнить мирные решения",func():
		game.dispute_choice = "split"
		game.open_utility("dispute"),true)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.name = "SeaPlan"
	v.add_child(b)

# Only the crossing is shown. Harvest, taxes and other orders are separate.
static func ledger(game,v,x,choice):
	var food = [0,0,0,0]
	var rent = 10 if choice=="mediate" else 0
	var coins = [rent,0,0,-rent]
	var trust = x.get("reaction",[0,0,0])
	for r in x.routes:
		var i = Sea.PORTS.find(r.to)
		food[i] += r.units
		coins[i] -= r.cost
		food[2] -= r.units
		coins[2] += r.cost
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",3)
	v.add_child(grid)
	for title in ["Остров","Еда","Монеты","Доверие"]:
		var head = game.label(title,14,game.MUTED)
		if title!="Остров": head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	for i in 4:
		var who = game.label(["Берег","Мастера","Рада","Мы"][i],15,game.INK,true)
		var row = HBoxContainer.new()
		grid.add_child(row)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i<3 and game.size.x>=350:
			var face = preload("res://ui/sea_chart.gd").new()
			face.portrait_only = i
			face.worried = trust[i]<0 or (i==2 and x.fed<18) or x.dispute>0
			face.custom_minimum_size = Vector2(32,34)
			row.add_child(face)
		who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(who)
		for delta in [food[i],coins[i],trust[i] if i<3 else 0]:
			var tone = game.GREEN if delta>0 else game.WARNING_INK if delta<0 else game.MUTED
			var number = game.label("%+d" % delta if delta else "–",17,tone)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(number)

static func receipt(game,v,x):
	var card = game.panel(v,Color("def2ec"))
	card.add_child(game.label(GameText.message("Итог рейса")+" · "+GameText.message(OPTIONS[x.event]),16,game.INK,true))
	ledger(game,card,x,x.event)

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	if not s.has("sea") or not s.sea.dispute or s.security.war: return
	var choice = game.dispute_choice
	var cause = HBoxContainer.new()
	v.add_child(cause)
	cause.add_child(ChapterPanel.icon("port",48))
	cause.add_child(game.label("Берег и мастера заказали зерно. У Рады один корабль. Кому везти?",16,game.INK,true))
	var pair
	for key in OPTIONS:
		if key in ["split","coast_first","wait"]:
			pair = HBoxContainer.new()
			v.add_child(pair)
		var item = key
		var b = game.button(OPTIONS[key],func():
			game.dispute_choice = item
			game.open_utility("dispute",false),key==choice)
		b.name = "Deal_"+key
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(b)
	var cmd = {"type":"islands","choice":choice}
	var waiting = choice=="wait"
	var orders = g.queued.duplicate(true) if waiting else g.proposed_plan(cmd)
	var card = game.panel(v,Color("def2ec"))
	card.add_child(game.label(GameText.format("Сами договорятся через %d х.",[s.sea.dispute]) if waiting else REASONS[choice],15,game.INK,true))
	for fallback in IslandChronicle.quiet_orders(s):
		if not orders.any(func(c):return c.type==fallback.type): orders.append(fallback)
	var result = Simulation.step(s,orders,false)
	if result.ok:
		var x = result.state.sea
		preload("res://ui/port_relations.gd").entry(game,card,x,true)
		card.add_child(game.label("За рейс · доверие к нам",15,game.GREEN,true))
		ledger(game,card,x,choice)
		if not waiting: preload("res://ui/voices.gd").entry(game,v,result.state,true,choice)
		if choice=="mediate":
			card.add_child(game.label("Берег получит 10 монет за корабль.",14,game.INK,true))
		if not x.routes and not (waiting and x.dispute):
			card.add_child(game.label("Нет груза. Нужны запасы Рады и деньги у покупателей.",14,game.WARNING_INK,true))
	else: card.add_child(game.label(result.error,15,game.WARNING_INK,true))
	var submit = game.button("Не вмешиваться" if waiting else "В план · 10 монет" if choice=="mediate" else "В план · бесплатно",func():
		game.close_future()
		if not waiting: game.queue(cmd),true)
	submit.name = "ConfirmDeal"
	submit.disabled = not result.ok and not waiting
	frame.add_child(submit)
