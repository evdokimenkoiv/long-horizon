extends RefCounted

const H = preload("res://core/heirs.gd")
const P = preload("res://core/island_people.gd")
const Art = preload("res://ui/generation_art.gd")
const EFFECT = ["До %d бесплатных порций со склада за ход","Состояние всех регионов +%d","Доверие трёх соседей +%d"]
const METRICS = ["Казна","Долг","Благополучие","Состояние дорог и зданий","Порты · доверие","Еда на складе"]

static func entry(game,v):
	var b = game.button("Наследство" if game.session.state.has("heirs") else "Продолжить через 20 лет",func():
		game.heir_index = 0
		game.open_utility("heirs"),true)
	b.name = "Inheritance"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)

static func strip(game,v,inside=false):
	var row = HBoxContainer.new()
	v.add_child(row)
	for i in 3:
		var b = game.button(P.CHILDREN[i],func():
			game.heir_index = i
			game.open_utility("heirs",not inside),inside and game.heir_index==i)
		b.name = ("Advisor_" if inside else "Family_")+str(i)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not inside:
			b.icon = Art.texture(i,true)
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width",32)
		row.add_child(b)

static func compare(game,v,h,now):
	var box = game.panel(v,Color("edf1f3"))
	box.add_child(game.label("Родители → дети → сейчас" if now else "Сейчас → через 20 лет",16,game.INK,true))
	for k in METRICS.size():
		var row = HBoxContainer.new()
		box.add_child(row)
		row.add_child(game.label(METRICS[k],15,game.INK,true))
		var values = str(h.before[k])+" → "+str(h.after[k])
		if now: values += " → "+str(now[k])
		var delta = (now[k] if now else h.after[k])-h.before[k]
		if k==1: delta = -delta
		row.add_child(game.label(values,15,game.WARNING_INK if delta<0 else game.GREEN if delta>0 else game.INK))
	var details = VBoxContainer.new()
	var trigger = game.button("Бюджет за 20 лет",func(): details.visible = not details.visible)
	trigger.name = "YearsBudget"
	box.add_child(trigger)
	box.add_child(details)
	details.hide()
	for line in [["Ставка налога на доходы · %d%%",h.tax],["Собрали налогов · %d",h.taxes],["Содержание · −%d",h.bills],["Выплаты жителям · −%d",h.benefits],["Проценты · −%d",h.interest],["Новые займы · +%d",h.loans]]:
		details.add_child(game.label(GameText.format(line[0],[line[1]]),15,game.INK,true))
	if h.before[1]>0: box.add_child(game.label("Старый долг остался. Проценты идут из казны.",15,game.WARNING_INK,true))
	if h.war: box.add_child(game.label("В начале перехода шла война. Рейсы остановились.",15,game.WARNING_INK,true))
	if h.loans: box.add_child(game.label(GameText.format("На обязательные платежи заняли %d монет.",[h.loans]),15,game.WARNING_INK,true))
	if h.after[3]<h.before[3] and not h.work[1]:
		box.add_child(game.label("Износ обогнал ремонт. Тим может помочь.",15,game.WARNING_INK,true))
	if h.after[0]<h.before[0] and not h.loans:
		box.add_child(game.label("Расходы превысили доходы. Проверь бюджет.",15,game.WARNING_INK,true))

static func render(game,v,frame):
	var g = game.session
	var playing = g.state.has("heirs")
	if not playing and not H.eligible(g):
		v.add_child(game.label("Сначала заверши партию без решений в плане.",16,game.INK,true))
		return
	var s = g.state if playing else H.project(g.state)
	if not s:
		v.add_child(game.label("Не удалось рассчитать наследство.",16,game.WARNING_INK,true))
		return
	var h = s.heirs
	var i = game.heir_index
	var ended = s.turn>=Simulation.turn_limit(s)
	if not playing:
		v.add_child(game.label("20 лет спустя · ещё 12 ходов",18,game.INK,true))
		compare(game,v,h,[])
	else:
		var goal = "Цель достигнута" if h.won else "Глава завершена" if ended else "Новое поколение"
		v.add_child(game.label(goal,18,game.GREEN if h.won else game.INK,true))
		v.add_child(game.label(GameText.format("Проекты %d/3 · благополучие %d/%d",[3-h.work.count(0),s.wellbeing,H.target(h)]),16,game.INK,true))
		if not ended and not h.won: v.add_child(game.label(GameText.format("Мир и цель по благополучию · %d/2 подряд",[h.streak]),14,game.INK,true))
	strip(game,v,true)
	var tile = game.panel(v,Color("def2ec"))
	var row = HBoxContainer.new()
	tile.add_child(row)
	row.add_child(Art.picture(i,false,54))
	var arrow = game.label("→",20,game.GREEN)
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(arrow)
	row.add_child(Art.picture(i,true,54))
	var role = game.label(P.SPECIALISTS[i] if h.site[i] else P.CAREERS[i],15,game.INK,true)
	role.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(role)
	tile.add_child(game.label(GameText.format("Основа проекта · %d",[H.BASE[i]]),14,game.MUTED,true))
	if h.dream[i]>0:
		tile.add_child(game.label(GameText.format("Ход %d",[h.dream[i]])+" · "+GameText.message(P.FIRST_STEP[i])+"  +4",15,game.INK,true))
	if h.site[i]:
		tile.add_child(game.label(GameText.format("Ход %d",[h.site[i]])+" · "+GameText.message(Simulation.Leagues.SITES[i])+"  +6",15,game.INK,true))
	if not h.site[i] and h.dream[i]<0 and not Simulation.Leagues.find(s.sea,i).has("funded"):
		tile.add_child(game.label(["Нет общего амбара. Начну с малого.","Школу инженеров ещё не построили.","Пока нет торгового порта."][i],15,game.INK,true))
	var saving = i==1 and h.efficient
	tile.add_child(game.label("Экономия Тима" if saving else H.TITLES[i],17,game.INK,true))
	if not saving: tile.add_child(game.label(GameText.format(EFFECT[i],[H.amount(h,i)]),16,game.GREEN,true))
	if i==1 and (saving or not h.work[i]):
		tile.add_child(game.label(GameText.format("Содержание −%d монет за ход" if saving else "Или содержание дешевле на %d за ход",[H.saving(h)]),15,game.INK,true))
	if i==0 and h.work[0]: tile.add_child(game.label(GameText.format("Ася раздала порций за ход · %d",[s.report.get("bakery",0)]),15,game.INK,true))
	if i>0 and not saving: tile.add_child(game.label("До 100 в каждом.",14,game.MUTED,true))
	if not playing:
		v.add_child(game.label(GameText.format("Запусти три проекта. Удержи мир и благополучие от %d два хода подряд.",[H.target(h)]),15,game.INK,true))
		v.add_child(game.label("80 кварталов без платных ответов. Фирмы чинят здания и покупают по запасам. При лимите 35 выплаты идут из свободных доходов.",15,game.MUTED,true))
		v.add_child(game.label("Первая партия останется в отдельной копии на устройстве.",14,game.MUTED,true))
		var start = game.button("Начать второе поколение",func():
			var next = g.pass_island()
			if not next:
				game.show_text("Наследство","Не удалось сохранить продолжение.")
				return
			game.enter_game(next)
			game.open_utility("heirs"),true)
		start.name = "StartHeirs"
		frame.add_child(start)
		return
	if h.work[i]:
		tile.add_child(game.label(GameText.format("Проект запущен · ход %d",[h.work[i]-h.from-H.YEARS]),15,game.GREEN,true))
	elif not ended:
		var cmd = {"type":"heir","choice":H.KEYS[i]}
		var error = g.plan_error(g.proposed_plan(cmd))
		if error: tile.add_child(game.label(error,15,game.WARNING_INK,true))
		else:
			var actions = HBoxContainer.new()
			frame.add_child(actions)
			var b = game.button("Ремонт" if i==1 else "В план · бесплатно",func():
				game.close_future()
				game.queue(cmd),true)
			b.name = "StartFamily"
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			actions.add_child(b)
			if i==1:
				var conserve = game.button("Экономия",func():
					game.close_future()
					game.queue({"type":"heir","choice":"tim","efficient":true}))
				conserve.name = "SaveUpkeep"
				conserve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				actions.add_child(conserve)
	if s.security.war: v.add_child(game.label("Для победы нужен мир.",15,game.WARNING_INK,true))
	compare(game,v,h,H.stats(s))
	if g.parent_archive():
		var copy = game.button("Скопировать партию родителей",func():
			var code = g.parent_code()
			if code: DisplayServer.clipboard_set(code)
			game.show_text("Наследство","Код скопирован." if code else "Не удалось прочитать копию."))
		copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(copy)
