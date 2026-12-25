class_name IslandAlbum
extends RefCounted

class AlbumLayout extends GridContainer:
	var host: Control
	func _ready():
		host.resized.connect(adapt)
		adapt()
	func adapt():
		var wide = host.size.x >= 650 and host.size.x > host.size.y
		columns = 2 if wide else 1
		for child in find_children("*","Control",true,false):
			if child.has_meta("album_scene"): child.custom_minimum_size.y = 170 if wide else 230

static func scene(game, v: Node, s: Dictionary) -> void:
	var map = preload("res://ui/world_map.gd").new()
	map.set_meta("album_scene",true)
	map.read_only = true
	map.custom_minimum_size = Vector2(240,170 if game.size.x >= 650 and game.size.x > game.size.y else (230 if game.narrow else 310))
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.set_regions(s,1,[])
	v.add_child(map)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var face = preload("res://ui/country_mood.gd").new()
	face.score = s.wellbeing
	row.add_child(face)
	var living = VBoxContainer.new()
	living.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(living)
	living.add_child(game.label("Жителям хорошо" if s.wellbeing >= 70 else ("Не всем живётся хорошо" if s.wellbeing >= 40 else "Семьям трудно"),18,game.INK,true))
	var icons = HBoxContainer.new()
	living.add_child(icons)
	var bought: int = s.report.get("food_sold",0)
	var need: int = s.report.get("food_need",1)
	for i in 3:
		var basket = ChapterPanel.icon("food",28)
		basket.modulate = Color.WHITE if bought*3 >= (i+1)*need else Color(1,1,1,.25)
		icons.add_child(basket)
	living.add_child(game.label("Покупки семей" if not s.report.is_empty() else "Первый ход впереди",14,game.MUTED,true))

static func legacy(game, parent: Node, seasons: Array) -> void:
	var box = game.panel(parent,Color("e5f0e9"))
	box.name = "LegacyYear"
	box.add_child(game.label("Твоё наследие · последний год прогноза",17,game.INK,true))
	var names = ["Всем хватило еды","Счета оплачены из доходов","На острове мир"]
	for i in 3:
		var row = HBoxContainer.new()
		box.add_child(row)
		row.add_child(ChapterPanel.icon(["food","money","flag"][i],24))
		row.add_child(game.label(names[i],15,game.INK,true))
		for q in 4:
			var ok = seasons[q][i]
			var mark = game.label("✓" if ok else "–",18,game.GREEN if ok else game.WARNING_INK)
			mark.custom_minimum_size.x = 18
			mark.accessibility_name = GameText.message("Да" if ok else "Нет")
			row.add_child(mark)
	box.add_child(game.label("Каждая отметка — один сезон.",14,game.MUTED,true))

static func headline(s: Dictionary) -> String:
	if s.has("heirs"): return GameText.message("Цель достигнута" if s.heirs.won else "Новое поколение")
	if s.has("chapter"):
		return GameText.format("%s · цель достигнута",IslandChapter.GOALS[s.chapter.goal]) if s.chapter.won else GameText.format("Цель: %s",IslandChapter.GOALS[s.chapter.goal])
	return GameText.message("Ярмарка открыта" if s.has("prosperity_turn") else "История твоего острова")

static func render(game, v: Node) -> void:
	var columns = AlbumLayout.new()
	columns.host = game
	columns.add_theme_constant_override("h_separation",16)
	v.add_child(columns)
	var controls = VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(controls)
	var panorama = VBoxContainer.new()
	panorama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(panorama)
	var s: Dictionary = game.session.state
	var achieved = s.heirs.won>0 if s.has("heirs") else s.chapter.won if s.has("chapter") else s.has("prosperity_turn")
	controls.add_child(game.label(headline(s),22,game.GREEN if achieved else game.INK,true))
	var offset = s.heirs.from+Simulation.Heirs.YEARS if s.has("heirs") else 0
	var turn = game.label(GameText.format("Ход %d из %d",[s.turn-offset,Simulation.turn_limit(s)-offset]),14,game.MUTED,true)
	turn.name = "AlbumTurn"; controls.add_child(turn)
	var tabs = HBoxContainer.new()
	controls.add_child(tabs)
	for i in 3:
		var index = i
		var b = game.button(["Было","Стало","Будущее"][i],func(): game.album_page = index; game.show_epilogue(),game.album_page == i)
		b.name = "Album_"+str(i); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	if game.album_page!=0 and Simulation.Heirs.eligible(game.session): preload("res://ui/heirs_panel.gd").entry(game,controls)
	if game.album_page!=0: preload("res://ui/generation_panel.gd").entry(game,controls)
	var picture: Dictionary = s
	if game.album_page == 0:
		picture = game.session.journal.get("start",s)
		controls.add_child(game.label(GameText.format("Первый снимок · ход %d",picture.turn-offset),14,game.MUTED,true))
	elif game.album_page == 2:
		controls.add_child(game.label("Если больше ничего не менять…",18,game.INK,true))
		var choices = HBoxContainer.new()
		controls.add_child(choices)
		for upkeep in [false,true]:
			var keep = upkeep
			var b = game.button("С ремонтом" if keep else "Без ремонта",func(): game.album_maintain = keep; game.show_epilogue(),game.album_maintain == keep)
			b.name = "AlbumMaintain_"+str(int(keep)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			choices.add_child(b)
		if game.album_cache.is_empty():
			for keep in [false,true]: game.album_cache[keep] = Simulation.epilogue(s,keep)
		picture = game.album_cache[game.album_maintain].scenes[game.album_year]
		var years = HBoxContainer.new()
		controls.add_child(years)
		for i in 2:
			var index = i
			var b = game.button("Через 5 лет" if i == 0 else "Через 10 лет",func(): game.album_year = index; game.show_epilogue(),game.album_year == i)
			b.name = "AlbumYear_"+str(i); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			years.add_child(b)
		controls.add_child(game.label("Это пример будущего. Твоя партия не изменится.",14,game.MUTED,true))
	if game.album_page == 2: legacy(game,panorama,game.album_cache[game.album_maintain].legacy[game.album_year])
	scene(game,panorama,picture)
	if game.album_page == 2:
		var why = game.button("Почему жизнь изменилась?",func(): game.open_utility("future_why"),true)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.name = "FutureWhy"; v.add_child(why)
		var rules = game.button("Что учитывает прогноз?",func(): game.open_utility("future_rules"))
		rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules.name = "FutureRules"; v.add_child(rules)
	else:
		if game.album_page == 1:
			if not s.has("heirs"):
				var film = game.button("Смотреть фильм",func(): game.open_utility("film"))
				film.name = "WatchFilm"
				controls.add_child(film)
			v.add_child(game.label("Решения, которые оставили след",18,game.INK,true))
			moments(game,v,false)
	var numbers = game.button("Благополучие, деньги и долг",func(): game.show_text("Состояние острова",GameText.format("Благополучие %d · казна %d · долг %d",[picture.wellbeing,picture.treasury,Simulation.total_debt(picture)])))
	numbers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(numbers)

static func moments(game, v: Node, replay: bool = true) -> void:
	var items: Array = game.session.journal.moments
	if items.is_empty():
		v.add_child(game.label("Первые решения появятся здесь после хода.",16,game.MUTED,true))
		return
	for i in range(items.size()-1,-1,-1):
		var m: Dictionary = items[i]
		var index = i
		var card = game.panel(v,Color("e7f0e6"))
		card.add_child(game.label(GameText.format("Ход %d · %s",[m.after.turn-(m.after.heirs.from+Simulation.Heirs.YEARS if m.after.has("heirs") else 0),IslandChronicle.title(m)]),18,game.INK,true))
		difference(game,card,m.before,m.after)
		var b = game.button("Попробовать иначе",func(): game.begin_alternative(index))
		b.name = "TryMoment_"+str(i); card.add_child(b)
	if replay: v.add_child(game.label("Попробуй другие решения за три хода. Потом вернёшься на свой остров — вместе с прежним планом.",14,game.MUTED,true))

static func difference(game, v: Node, before: Dictionary, after: Dictionary) -> void:
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var values = [after.report.get("food_sold",0)-before.report.get("food_sold",0),after.wellbeing-before.wellbeing,after.treasury-before.treasury,Simulation.total_debt(after)-Simulation.total_debt(before)]
	var keys = ["food","family","money","debt"]
	var names = ["Покупки","Жизнь","Казна","Долг"]
	for i in 4:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cell)
		var signs = HBoxContainer.new()
		signs.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(signs)
		signs.add_child(ChapterPanel.icon(keys[i],24))
		signs.add_child(game.label(["↓","=","↑"][signi(values[i])+1],20,game.INK))
		var text = game.label(names[i],14,game.MUTED,true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(text)

static func compare(game, v: Node) -> void:
	var a: Dictionary = game.session.alternative
	v.add_child(game.label(GameText.format("Эксперимент · %d из %d ходов",[a.steps,a.horizon]),20,game.INK,true))
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for trial in [false,true]:
		var selected = trial
		var b = game.button("Мой вариант" if trial else "Прежние решения",func(): game.compare_trial = selected; game.open_utility("compare"),game.compare_trial == trial)
		b.name = "Compare_"+str(int(trial)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	scene(game,v,game.session.state if game.compare_trial else a.baseline)
	v.add_child(game.label("Что изменили мои новые решения",16,game.INK,true))
	difference(game,v,a.baseline,game.session.state)
	v.add_child(game.label("Погода в обоих вариантах одинаковая. В прежнем варианте повторяется старый план, а дальше игра ничего нового не строит и не оплачивает помощь при событиях.",14,game.MUTED,true))
	var original = PackedStringArray()
	for order in a.orders: original.append(game.plan_line(order))
	v.add_child(game.button("Какой ход сравниваем?",func(): game.show_text("Исходный план","\n".join(original))))
	if a.steps < a.horizon: v.add_child(game.button("Продолжить эксперимент",game.close_future,true))
	var back = game.button("Вернуться на свой остров",game.end_alternative)
	back.name = "ReturnMain"; v.add_child(back)
