extends RefCounted

const SPEECH = {
 "rebuild": [
  "Восстановление после войны",
  "Торговля снова налаживается.",
  "Мастерам проще вернуться к работе.",
  "Семьи снова могут работать."
 ],
 "loss": [
  "Ещё один ход войны",
  "Торговля снова под угрозой.",
  "Война мешает работе мастерских.",
  "Я уже потеряла доверие в начале войны."
 ],
 "grain": [
  "Зерно за станки",
  "Ты отправил зерно по уговору.",
  "Честный обмен на станки!",
  "Зерно продали. Я ценю помощь в беде."
 ],
 "pact": [
  "Поставка по договору",
  "Договор работает!",
  "Приятно работать с надёжным партнёром.",
  "Еду купили. Это обычная сделка."
 ],
 "idea_food": [
  "Яблоки для соседей",
  "Ты отправил яблоки нашим семьям!",
  "Я жду проекта для учеников.",
  "Здорово, что вы поделились едой!"
 ],
 "idea_harbor": [
  "Идея жителей Берега",
  "Ты поддержал дело нашего острова!",
  "Я жду проекта для учеников.",
  "Я больше жду помощи с едой."
 ],
 "idea_academy": [
  "Идея мастеров",
  "Я пока жду результатов рейсов.",
  "Ты поддержал наших мастеров!",
  "Я больше жду помощи с едой."
 ],
 "profile": [
  "Что я ценю",
  "Выполняй обещания, даже если груз идёт другому.",
  "Открывай колледжи и привози станки для учеников.",
  "Делись едой с теми, кому её не хватает."
 ],
 "harbor_ok": [
  "Заказ Лины выполнен",
  "Мой груз пришёл вовремя!",
  "Я вижу, что тебе можно доверять.",
  "Это продажа. Я ценю подарки в трудный час."
 ],
 "academy_ok": [
  "Станки для Тео",
  "Ты сдержал слово перед Тео.",
  "Теперь ученикам есть на чём практиковаться!",
  "Это торговля. Я жду помощи в голодный год."
 ],
 "harbor_miss": [
  "Срыв заказа Лины",
  "Я ждала весь груз. Как теперь планировать рейсы?",
  "После такого я тоже сомневаюсь.",
  "Это ваш договор. Я не меняю отношения."
 ],
 "academy_miss": [
  "Срыв заказа Тео",
  "Обещание Тео тоже надо выполнять.",
  "Станков не хватило на всех учеников.",
  "Это ваш договор. Я не меняю отношения."
 ],
 "school": [
  "Открытие колледжа",
  "Для меня важнее, чтобы груз пришёл вовремя.",
  "У ребят появилась новая профессия!",
  "Я больше жду помощи с едой."
 ],
 "joint": [
  "Общий проект жителей",
  "Я пока жду результатов рейсов.",
  "Вместе ребята научатся большему.",
  "Я больше жду помощи с едой."
 ],
 "gift_harbor": [
  "Еда для Берега",
  "Ты выручил семьи в моём порту.",
  "Рад за соседей с Берега.",
  "Ты поделился едой в трудный час!"
 ],
 "gift_academy": [
  "Еда для мастеров",
  "Приятно, что ты выручил соседей.",
  "Теперь мои ученики сыты.",
  "Ты поделился едой в трудный час!"
 ],
 "rescue": [
  "Еда для Рады",
  "Ты доставил помощь на остров.",
  "Я больше жду станков для учеников.",
  "Спасибо, ты помог моим семьям!"
 ],
 "split": [
  "Один корабль на двоих",
  "Место есть, но груз меньше.",
  "Мои ученики тоже получат долю.",
  "Никого не оставили без доли."
 ],
 "mediate": [
  "Второй корабль",
  "За рейсы заплатили. Можно планировать!",
  "Для учеников есть место на рейсе.",
  "Ты заплатил, чтобы помочь обоим."
 ],
 "coast_first": [
  "Берег первый",
  "Мой порт первый в очереди.",
  "Моим ученикам придётся ждать.",
  "Мастерам тоже нужна еда."
 ],
 "school_first": [
  "Мастера первые",
  "Мой порт отправили в конец очереди.",
  "Первый рейс для моих учеников!",
  "Берегу тоже нужна еда."
 ],
 "harbor": [
  "Обмен с Линой",
  "Всё по договору. Спасибо за материалы!",
  "Обмен прошёл честно.",
  "Это торговля. Я жду помощи в голодный год."
 ],
 "academy": [
  "Станки за уроки",
  "Обмен прошёл честно.",
  "Новые станки в обмен на знания!",
  "Это торговля. Я жду помощи в голодный год."
 ],
 "talk": [
  "Мирные переговоры",
  "Мирные порты надёжнее.",
  "В мире легче учиться вместе.",
  "Жду, когда слова станут делом."
 ],
 "purchase": [
  "Выкуп груза",
  "Сделка по правилам защищает торговлю.",
  "Станки достались вам без боя.",
  "Мирная сделка бережёт семьи."
 ],
 "campaign": [
  "Военный поход",
  "Война срывает рейсы.",
  "Ученики лишатся обмена опытом.",
  "Кто теперь поможет голодным семьям?"
 ],
 "ceasefire": [
  "Перемирие",
  "Можно снова планировать рейсы.",
  "Снова сможем учиться вместе.",
  "Снова можно помогать друг другу."
 ]
}
const NAMES = ["Лина","Тео","Рада"]
const VALUES = ["Надёжность","Знания","Взаимопомощь"]

static func entry(game,v,s,preview,key=""):
	var rows = s.report.get("voices",[])
	if key: rows = rows.filter(func(r):return r.key==key)
	if rows or not preview: link(game,v,rows,preview)

static func link(game,v,rows,preview):
	var caption = "Как отреагируют?" if preview else "Почему так?" if rows else "Что ценят соседи?"
	if rows.size()>1: caption = "Весь план · почему?" if preview else "Все решения · почему?"
	var b = game.button(caption,func():
		game.voice_rows = rows.duplicate(true)
		game.voice_preview = preview
		game.voice_index = 0
		game.open_utility("voices"))
	b.name = "VoicesPreview" if preview else "VoicesResult"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	if not rows or (rows.size()==1 and rows[0].key in Simulation.Sea.DEALS and game.overlay_kind in ["dispute","islands"]): return
	var strip = HBoxContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(strip)
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	var changes = [0,0,0]
	for item in rows:
		for i in 3: changes[i] += item.changes[i]
	for i in 3:
		strip.add_child(portrait(i,changes[i],30))
		var delta = amount(game,changes[i])
		delta.custom_minimum_size.x = 34
		strip.add_child(delta)

static func portrait(i,d,w):
	var face = preload("res://ui/sea_chart.gd").new()
	face.portrait_only = i
	face.worried = d<0
	face.custom_minimum_size = Vector2(w,w+4)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return face

static func amount(game,d):
	var l = game.label("%+d" % d if d else "0",17,game.GREEN if d>0 else game.WARNING_INK if d<0 else game.MUTED)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

static func render(game,v):
	var rows = game.voice_rows
	var item = rows[game.voice_index] if rows else {"key":"profile","changes":[0,0,0]}
	var parts = item.key.split(":")
	var lines = SPEECH[parts[0]]
	if rows:
		v.add_child(game.label("Прогноз · отношения с нами" if game.voice_preview else "Итог хода · отношения с нами",15,game.MUTED,true))
	var heading = GameText.message(lines[0])
	if parts.size()>1: heading += " · "+GameText.message(NeighbourDeals.NAMES[parts[1]])
	if rows.size()>1:
		var nav = HBoxContainer.new()
		v.add_child(nav)
		for direction in [-1,1]:
			var dx = direction
			var b = game.button("‹" if dx<0 else "›",func():
				game.voice_index = posmod(game.voice_index+dx,rows.size())
				game.open_utility("voices",false))
			b.custom_minimum_size.x = 48
			b.name = "PreviousVoice" if dx<0 else "NextVoice"
			nav.add_child(b)
			if dx<0:
				var count_label = game.label(GameText.format("Решение %d из %d",[game.voice_index+1,rows.size()]),16,game.INK,true)
				count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				nav.add_child(count_label)
	v.add_child(game.label(heading,18,game.INK,true))
	var expected = Simulation.Characters.effects(item.key)
	for i in 3:
		var d = item.changes[i]
		var card = game.panel(v,Color("def2ec") if d>0 else Color("fff0d6") if d<0 else Color("edf1f3"))
		var row = HBoxContainer.new()
		card.add_child(row)
		row.add_child(portrait(i,d,44))
		var title = game.label(GameText.message(NAMES[i])+" · "+GameText.message(VALUES[i]),16,game.INK,true)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(title)
		if rows: row.add_child(amount(game,d))
		card.add_child(game.label(lines[i+1],15,game.INK,true))
		if expected and d!=expected[i]:
			card.add_child(game.label("Достигнут предел отношений",14,game.MUTED,true))
