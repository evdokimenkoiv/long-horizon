extends RefCounted

const Ties = preload("res://core/port_ties.gd")
const Voices = preload("res://ui/voices.gd")
const Bargain = preload("res://ui/bargain.gd")
const REASON = {
	"trade":"Порт купил зерно у Рады.",
	"gift":"Рада прислала еду в подарок.",
	"mill":"Вместе построили мельницу.",
	"snub":"Ты отдал корабль другому порту.",
	"share":"Ты поделил рейс. Зерно пришло.",
	"pause":"Пропустили рейс и помирились.",
	"unpaid":"Порту не хватило денег на зерно.",
	"fight":"Два заказа, а корабль один.",
	"truce":"Порты сами договорились.",
	"team":"Оба порта получили груз.",
	"split":"Ты разделил место на корабле.",
	"mediate":"Ты нанял второй корабль.",
	"priority":"Ты выбрал один порт из двух.",
	"fund":"Ты помог порту оплатить зерно."
}

static func entry(game,v,x,preview):
	var caption = "Как изменится дружба?" if preview else "Кто с кем дружит?"
	if not preview and x.dispute: caption = "Почему соседи спорят?"
	if not preview and not x.dispute and not game.session.state.security.war:
		if Ties.score(x,0)<40: caption = "Лина просит помирить её с Радой"
		elif Ties.score(x,1)<40: caption = "Тео просит помирить его с Радой"
	var b = game.button(GameText.message(caption)+"  ›",func():
		game.pair_forecast = preview
		game.pair_choice = game.dispute_choice if preview else ""
		game.open_utility("pairs"))
	b.name = "PairForecast" if preview else "PairStatus"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)

static func card(game,v,x,i,turn,old):
	var n = Ties.score(x,i)
	var r = Ties.record(x,i)
	var cold = n<Ties.COLD or (i==2 and x.dispute)
	var friends = not cold and n>=Ties.FRIEND
	var tone = game.WARNING_INK if cold else game.GREEN if friends else game.INK
	var tile = game.panel(v,Color("fff0d6") if cold else Color("def2ec") if friends else Color("edf1f3"))
	var row = HBoxContainer.new()
	tile.add_child(row)
	for face in [[0,2],[1,2],[0,1]][i]:
		row.add_child(Voices.portrait(face,-1 if cold else 1,32))
	var title = game.label(Ties.PAIRS[i],16,game.INK,true)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	var number = str(n)
	if old and Ties.score(old,i)!=n: number = str(Ties.score(old,i))+" → "+number
	elif not old and r.get("turn")==turn and r.delta: number = str(n-r.delta)+" → "+number
	row.add_child(game.label(number,16,tone))
	var cause = "Давний договор портов." if i==2 and friends else "Пока без общей истории."
	if r:
		cause = GameText.message(REASON[r.why])
		if r.turn<turn: cause = GameText.format("Ход %d",[r.turn])+" · "+cause
	elif i==2 and x.dispute: cause = REASON.fight
	tile.add_child(game.label(cause,15,game.INK,true))
	var effect = "Дружба · дальше зерно по 1" if friends else "Ссора · пропустят рейс" if cold else "Торговля · дальше зерно по 2"
	if i==2:
		if x.dispute: effect = GameText.format("Спор · до мира %d х.",[x.dispute])
		elif x.rotation: effect = GameText.format("Два рейса · ещё %d х.",[x.rotation])
		else: effect = "Дружба · делят рейсы сами" if friends else "Новый спор возможен"
	tile.add_child(game.label(effect,14,tone,true))
	return tile

static func compare(game,v,base,after):
	var box = game.panel(v,Color("eef4f3"))
	box.add_child(game.label("Без нас → с нашим решением",16,game.INK,true))
	for id in ["harbor","academy"]:
		var a = base.neighbours[id]
		var b = after.neighbours[id]
		var name = GameText.message("Берег" if id=="harbor" else "Мастера")
		var note = GameText.format("сыты %d → %d из %d",[a.fed,b.fed,b.need])
		if a.fed==b.fed and a.stock==b.stock: note = GameText.message("без перемен в питании")
		if a.fed==b.fed and a.stock!=b.stock: note = GameText.format("запас еды %d → %d",[a.stock,b.stock])
		box.add_child(game.label(name+" · "+note,15,game.INK,true))
	box.add_child(game.label(GameText.format("У Рады зерно %d → %d",[base.sea.stock,after.sea.stock]),15,game.INK,true))
	if base.sea.cash!=after.sea.cash:
		box.add_child(game.label(GameText.format("У Рады монеты %d → %d",[base.sea.cash,after.sea.cash]),15,game.INK,true))
	box.add_child(game.label(GameText.format("Наша казна %d → %d",[base.treasury,after.treasury]),15,game.INK,true))

static func render(game,v,frame):
	var g = game.session
	var state = g.state
	var choice = game.pair_choice
	var forecast = game.pair_forecast
	var after = state
	if forecast:
		var baseline = Bargain.preview(g,g.queued.duplicate(true))
		var cmd = {"type":"islands","choice":choice}
		var result = baseline if choice=="wait" else Bargain.preview(g,g.proposed_plan(cmd))
		if not result.ok:
			v.add_child(game.label(result.error,15,game.WARNING_INK,true))
			return
		after = result.state
		var title = preload("res://ui/dispute_panel.gd").OPTIONS.get(choice,Simulation.Sea.ACTIONS.get(choice,""))
		v.add_child(game.label(GameText.message("Прогноз")+" · "+GameText.message(title),17,game.INK,true))
		if baseline.ok and choice!="wait": compare(game,v,baseline.state,after)
		v.add_child(game.label("Отношения сейчас → после хода",15,game.MUTED,true))
		if choice in Ties.SUPPORT:
			var fund = game.button("Помирить · 8 монет",func():
				game.close_future()
				game.queue(cmd),true)
			fund.name = "ConfirmSupport"
			frame.add_child(fund)
	var x = after.sea

	var free = not forecast and not state.security.war and state.turn<Simulation.turn_limit(state) and not g.queued.any(func(c):return c.type=="islands")
	for i in [2,0,1]:
		var tile = card(game,v,x,i,after.turn,state.sea if forecast else {})
		if free and i<2 and not x.dispute and Ties.score(x,i)<Ties.COLD:
			var key = Ties.SUPPORT[i]
			tile.add_child(game.label("Дай порту 8 монет или дождись примирения после пропуска рейса.",14,game.INK,true))
			var b = game.button("Сравнить с ожиданием",func():
				game.pair_choice = key
				game.pair_forecast = true
				game.open_utility("pairs",false))
			b.name = "Support_"+str(i)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tile.add_child(b)
	if free and x.dispute:
		preload("res://ui/dispute_panel.gd").entry(game,frame)
