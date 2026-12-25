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

const REASON = ["Дома нет общего амбара. Рада учит печь хлеб для всей деревни.","Дома нет школы инженеров. Тео учит укреплять мосты.","Дома нет торгового порта. Лина учит прокладывать морские пути."]
const LEARNED = ["Рада научила меня печь хлеб для всей деревни.","Тео научил меня укреплять мосты.","Лина научила меня прокладывать морские пути."]
const SKILL = ["Большая печь · до 6 дополнительных порций за ход","Прочные опоры · ремонт +6 или ещё 2 монеты экономии за ход","Новые маршруты · ещё 6 доверия"]
const JOB = ["Открыть пекарню","Ремонт","Запустить рейсы"]

static func status(s,i):
	var h = s.heirs
	if h.work[i]: return "Дома" if h.away[i] else "Работа"
	if H.abroad(h,i):
		if s.turn>=Simulation.turn_limit(s): return "Уехал" if i else "Уехала"
		if s.security.war: return "Война"
		return "Домой" if H.trained(h,i,s.turn) else "Учёба"
	if h.site[i]: return "Дома"
	if s.security.war or H.trust(s,i)<H.TRUST or s.turn>=Simulation.turn_limit(s)-2: return "Дома"
	return "Зовут" if s.turn+1>=H.deadline(h,i) else "Дома"

static func planned(game,i):
	return game.session.queued.any(func(c): return c.type=="heir" and c.choice==H.KEYS[i])

static func travel(game,v,s,i):
	var h = s.heirs
	if not h.has("away"): return
	var host = GameText.message(Simulation.Sea.NAMES[H.HOST[i]])
	var away = H.abroad(h,i)
	var ready = H.trained(h,i,s.turn)
	if planned(game,i):
		v.add_child(game.label("В плане",16,game.GREEN,true))
		return
	if not h.away[i]:
		if h.site[i]:
			v.add_child(game.label("Всё для учёбы есть дома!",16,game.GREEN,true))
			return
		if h.work[i] or s.turn>=Simulation.turn_limit(s)-2: return
		if s.security.war or H.trust(s,i)<H.TRUST:
			v.add_child(game.label(host+" · "+GameText.message("Для учёбы нужны мир и доверие от 40."),15,game.MUTED,true))
			return
	var box = game.panel(v,Color("fff1cf") if away or not h.work[i] else Color("def2ec"))
	var route = GameText.message("Дом")+" → "+host
	if h.work[i]: route = host+" → "+GameText.message("Дом")
	box.add_child(game.label(route,17,game.INK,true))
	if ready or not h.work[i]:
		box.add_child(game.label(LEARNED[i] if ready else REASON[i],15,game.INK,true))
	if h.work[i]:
		box.add_child(game.label(SKILL[i] if ready else "Дома раньше срока. Учёбу пришлось прервать.",16,game.GREEN if ready else game.WARNING_INK,true))
		return
	if not away:
		var wait = maxi(1,H.deadline(h,i)-s.turn)
		box.add_child(game.label("Без работы уеду после этого хода." if wait==1 else "Мечта сбылась! Подожду работу дома два хода.",15,game.WARNING_INK,true))
		box.add_child(game.label("После учёбы",14,game.INK,true))
	elif s.turn>=Simulation.turn_limit(s):
		box.add_child(game.label("Работы дома не нашлось. Остаюсь здесь.",15,game.WARNING_INK,true))
		return
	elif s.security.war:
		box.add_child(game.label("Рейсы закрыты. Заключи мир и предложи работу.",15,game.WARNING_INK,true))
	elif ready:
		box.add_child(game.label("Учёба позади! Предложи работу, и я вернусь.",15,game.GREEN,true))
	else:
		box.add_child(game.label("Позови сейчас или подожди один ход ради навыка.",15,game.WARNING_INK,true))
	box.add_child(game.label(SKILL[i],15,game.INK,true))
	if away and not ready and not s.security.war:
		var now = H.local(h,i)
		box.add_child(game.label(GameText.format("Сейчас +%d → через ход +%d",[now,now+H.BONUS]),16,game.GREEN,true))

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
			var s = game.session.state
			if s.heirs.has("away"):
				var tag = "В плане" if planned(game,i) else status(s,i)
				b.text += "\n"+GameText.message(tag)
				b.add_theme_font_size_override("font_size",14)
				if H.abroad(s.heirs,i):
					b.add_theme_stylebox_override("normal",game.ticket(Color("bdebdc") if tag=="Домой" else Color("ffe6a9")))
			b.icon = Art.texture(i,true)
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width",24 if game.size.x<380 else 32)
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
	if playing and ended: preload("res://ui/science_legacy_panel.gd").entry(game,v)
	strip(game,v,true)
	travel(game,v,s,i)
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
	if not h.has("away") and not h.site[i] and h.dream[i]<0 and not Simulation.Leagues.find(s.sea,i).has("funded"):
		tile.add_child(game.label(["Нет общего амбара. Начну с малого.","Школу инженеров ещё не построили.","Пока нет торгового порта."][i],15,game.INK,true))
	var saving = i==1 and h.efficient
	tile.add_child(game.label("Экономия Тима" if saving else H.TITLES[i],17,game.INK,true))
	if not saving: tile.add_child(game.label(GameText.format(EFFECT[i],[H.preview(s,i)]),16,game.GREEN,true))
	if i==1 and (saving or not h.work[i]):
		tile.add_child(game.label(GameText.format("Содержание −%d монет за ход" if saving else "Или содержание дешевле на %d за ход",[H.preview(s,i)/3]),15,game.INK,true))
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
	elif not ended and not planned(game,i):
		var cmd = {"type":"heir","choice":H.KEYS[i]}
		var error = g.plan_error(g.proposed_plan(cmd))
		if error: tile.add_child(game.label(error,15,game.WARNING_INK,true))
		else:
			var actions = HBoxContainer.new()
			frame.add_child(actions)
			var label = JOB[i]
			if H.abroad(h,i): label = "Вернуть · ремонт" if i==1 else "Вернуть · пекарня" if i==0 else "Вернуть · рейсы"
			var b = game.button(label,func():
				game.close_future()
				game.queue(cmd),true)
			b.name = "StartFamily"
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			actions.add_child(b)
			if i==1:
				var conserve = game.button("Вернуть · экономия" if H.abroad(h,i) else "Экономия",func():
					game.close_future()
					game.queue({"type":"heir","choice":"tim","efficient":true}))
				conserve.name = "SaveUpkeep"
				conserve.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
