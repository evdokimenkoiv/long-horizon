extends RefCounted

const R = preload("res://core/reciprocity.gd")
const D = preload("res://core/discoveries.gd")
const PAST = ["Всё осталось дома","Лицензия за 8 монет","Подарок соседу"]
const RESULT = ["Еда +%d · всего +%d","Отдано энергии %d · всего %d","Услуги +%d · всего +%d"]

static func offer(s,i):
	return s.turn<Simulation.turn_limit(s) and R.ready(s,i) and not R.received(s,i)

static func first(s):
	for i in 3:
		if offer(s,i) and R.blocked(s,i)=="" and s.treasury>=R.price(D.record(s,i).mode,D.H.trust(s,i)): return i
	for i in 3:
		if offer(s,i): return i
	return -1

static func render(game,v,i):
	var g = game.session
	var s = g.state
	var d = D.record(s,i)
	var got = R.received(s,i)
	var box = game.panel(v,Color("d9f3e5") if got else Color("fff0cc") if d.mode!="keep" else Color("edf1f3"))
	var t = d.turn-s.heirs.from-D.H.YEARS
	box.add_child(game.label(GameText.format("Ход %d",[t])+" · "+GameText.message(PAST[D.MODES.find(d.mode)]),15,game.INK,true))
	var line = HBoxContainer.new()
	box.add_child(line)
	var who = D.H.HOST[i]
	line.add_child(preload("res://ui/voices.gd").portrait(who,1,44))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	words.add_child(game.label(Simulation.Sea.NAMES[who],14,game.INK,true))
	if d.mode=="keep":
		words.add_child(game.label("Нет образца для опытов.",16,game.INK,true))
		box.add_child(game.label(GameText.format("Упущенная возможность · %s",[R.NAMES[i]]),15,game.MUTED,true))
		return
	words.add_child(game.label(R.NAMES[i],18,game.INK,true))
	if not got and s.turn>=Simulation.turn_limit(s):
		box.add_child(game.label("Глава завершена",15,game.MUTED,true))
		return
	if not R.ready(s,i):
		var message = "Глава закончится раньше, чем придёт ответ." if d.turn+1>=Simulation.turn_limit(s) else "Ещё ход на испытания."
		box.add_child(game.label(message,15,game.INK,true))
		return
	box.add_child(game.label(R.EFFECTS[i],15,game.INK,true))
	if got:
		box.add_child(game.label(GameText.format("Ход %d",[got.turn-s.heirs.from-D.H.YEARS])+" · "+GameText.format("Цена · %d",[got.paid]),15,game.INK,true))
		if got.paid:
			var terms = GameText.message("Скидка 50%" if got.trust>=R.DISCOUNT else "Полная цена")
			box.add_child(game.label(GameText.format("Доверие · %d",[got.trust])+" · "+terms,15,game.INK,true))
		if i==1: box.add_child(game.label(GameText.format("Заряд · %d/3",[got.charge]),16,game.GREEN,true))
		box.add_child(game.label(GameText.format(RESULT[i],[got.last,got.total]),16,game.GREEN,true))
		return
	if g.queued.any(func(c): return c.type=="exchange" and c.choice==D.KEYS[i]):
		box.add_child(game.label("В плане",16,game.GREEN,true))
		return
	var view = g.preview()
	var trust = D.H.trust(view,i)
	var cost = R.price(d.mode,trust)
	var reason = "За ваш подарок делимся бесплатно!" if not cost else "Вы продали нам лицензию. Наша цена — 8 монет."
	if i==1: box.add_child(game.label("Приедет заряженным. Копит избыток энергии.",14,game.MUTED,true))
	box.add_child(game.label(reason,15,game.INK,true))
	var block = R.blocked(view,i)
	if block or cost:
		var note = GameText.format("Доверие · %d",[trust]) if trust==d.trust else GameText.format("Доверие · %d → %d",[d.trust,trust])
		if cost: note += " · "+GameText.message("Скидка 50%" if trust>=R.DISCOUNT else "Скидка от 70")
		box.add_child(game.label(note,15,game.GREEN if trust>=R.DISCOUNT else game.INK,true))
	if block:
		box.add_child(game.label(block,15,game.WARNING_INK,true))
		return
	if cost:
		box.add_child(game.label(GameText.format("Цена %d · в казне %d",[cost,view.treasury]),16,game.INK,true))
	if view.treasury<cost:
		box.add_child(game.button("Открыть бюджет",func():
			game.close_future()
			game.open_budget(2)))
		return
	var cmd = {"type":"exchange","choice":D.KEYS[i],"price":cost}
	var b = game.button(GameText.format("Купить · %d",[cost]) if cost else "Принять подарок",func():
		game.close_future()
		game.queue(cmd),true)
	b.name = "AcceptTech"
	box.add_child(b)
