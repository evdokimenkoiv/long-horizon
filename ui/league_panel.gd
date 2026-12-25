extends RefCounted

const L = preload("res://core/leagues.gd")
const Voices = preload("res://ui/voices.gd")
const TABS = ["Зерно","Станки","Верфь"]
const PRODUCTS = ["Еда","Станки","Материалы"]
const PEOPLE = ["Лина","Тео","Рада"]

static func entry(game,v):
	var s = game.session.preview()
	var target = 0
	var title = "Союзы островов"
	for i in 3:
		if L.invited(s,i):
			target = i
			title = "Приглашение в союз"
			break
		if L.find(s.sea,i) and (not L.find(s.sea,target) or L.find(s.sea,i).joined>L.find(s.sea,target).get("joined",0)): target = i
	for k in 3:
		var job = L.find(s.sea,k)
		if L.offered(s,job) and job.active and not s.security.war:
			title = "Жители предлагают стройку"
			target = k
			break
	var b = game.button(GameText.message(title)+"  ›",func():
		game.league_index = target
		game.open_utility("leagues"),title!="Союзы островов")
	b.name = "Leagues"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)

static func project(game,v,frame,i,s,job):
	var planned = job.get("funded",0)>s.turn
	var done = job.has("funded") and not planned
	var paused = not job.active or s.security.war
	var cargo = s.report.get("league_cargo",{}).get(L.GOODS[i],0)
	var delivered = done and cargo>L.CARGO[i]
	var tile = game.panel(v,Color("def2ec"))
	var row = HBoxContainer.new()
	tile.add_child(row)
	row.add_child(PeopleArt.picture(i,Vector2(50,50),true))
	var author = preload("res://ui/crossing_panel.gd").NAMES[i]
	var text = ["Два рейса! Сложим зерно в общий амбар?","Станки пришли дважды. Научим ребят собирать свои?","Уже два рейса! Построим причал для больших судов?"][i]
	if done:
		text = ["Из амбара отправили ещё два мешка!","Ученики собрали ещё один станок!","Теперь привозим больше материалов!"][i] if delivered else "Построили! Ждём большой рейс."
	if planned: text = "Стройка в плане. Можно отменить."
	if paused: text = "Ждём мира и дружбы основателей."
	row.add_child(game.label(GameText.message(author)+" · "+GameText.message(text),16,game.INK,true))
	if not done:
		tile.add_child(game.label(IslandPeople.OPPORTUNITY[i],15,game.GREEN,true))
		tile.add_child(game.label("Соседи вложат по 1 монете из этого рейса. Прибавка со следующего.",15,game.INK,true))
	elif delivered:
		tile.add_child(game.label(GameText.message(PRODUCTS[i])+" +"+str(cargo)+" · "+GameText.message("Груз на складе"),16,game.GREEN,true))
	var error = ""
	if not done and not planned and not paused:
		var cmd = {"type":"league_build","choice":L.KEYS[i]}
		error = game.session.plan_error(game.session.proposed_plan(cmd))
		if not error:
			var b = game.button(GameText.format("Построить за %d монет",[L.BUILD[i]]),func():
				game.close_future()
				game.queue(cmd),true)
			b.name = "BuildLeague"
			frame.add_child(b)
	if error: tile.add_child(game.label(error,15,game.WARNING_INK,true))

static func render(game,v,frame):
	var g = game.session
	var s = g.preview()
	var i = game.league_index
	var job = L.find(s.sea,i)
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for k in 3:
		var b = game.button(TABS[k],func():
			game.league_index = k
			game.open_utility("leagues",false),i==k)
		b.name = "League_"+str(k)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var live = job.get("active",false)
	var joined = job.get("joined",0)
	var invite = L.invited(s,i)
	var expanded = L.offered(s,job) or job.has("funded")
	var status = "Ждём согласия" if live else "Рейсы на паузе" if job else "Ещё не создали"
	if live and s.security.war: status = "Без нас до мира"
	elif live and joined: status = "В плане" if joined>s.turn else "Мы в союзе"
	elif invite: status = "Нас зовут!"
	if expanded: status = L.SITES[i]
	v.add_child(game.label(GameText.message(L.NAMES[i])+" · "+GameText.message(status),18,game.INK,true))
	var tile = game.panel(v,Color("def2ec") if live else Color("fff0d6"))
	var score = L.Ties.score(s.sea,i)
	tile.add_child(game.label(GameText.message(L.Ties.PAIRS[i])+" · "+GameText.message("Дружба")+" "+str(score),16,game.INK,true))
	if expanded: project(game,v,frame,i,s,job)
	if not live:
		tile.add_child(game.label("Порты спорят за корабль." if i==2 and s.sea.dispute else "Для рейсов нужна дружба от 60.",15,game.WARNING_INK,true))
	if live and not joined and not s.security.war:
		for who in L.PAIRS[i]:
			var reason = L.vote(s,who)
			var yes = reason.is_empty()
			if yes:
				reason = ["Ты не подвёл с заказами.","Колледж открыт!" if s.regions[1].built.school else "Я получил станки!","Я доверяю тебе урожай!"][who]
				if who==0 and not NeighbourDeals.view(s).history: reason = "Я доверяю тебе свой груз!"
			var row = HBoxContainer.new()
			tile.add_child(row)
			row.add_child(Voices.portrait(who,1 if yes else -1,40))
			var line = GameText.message(PEOPLE[who])+" · "+GameText.message("За" if yes else "Пока нет")
			var trust = Simulation.Joint.ties(s)[who]
			row.add_child(game.label(line+" · "+GameText.message("Доверие")+" "+str(trust)+"\n"+GameText.message(reason),15,game.GREEN if yes else game.WARNING_INK,true))
	elif not expanded and live and joined and not s.security.war:
		var next = "Первый груз в конце хода." if joined>s.turn else "После двух рейсов жители предложат стройку."
		if s.turn+2>Simulation.turn_limit(s): next = "Война остановит наши поставки."
		tile.add_child(game.label(next,15,game.INK,true))
	var heading = "За ход · без нас → с нами"
	if expanded:
		heading = "За рейс · было → стало" if s.report.get("league_cargo",{}).get(L.GOODS[i],0)>L.CARGO[i] else "За рейс · было → станет"
	v.add_child(game.label(heading,17,game.INK,true))
	var gains = game.panel(v,Color("fff5d8"))
	for n in 4:
		var row = HBoxContainer.new()
		gains.add_child(row)
		if n: row.add_child(Voices.portrait(n-1,1,30))
		var name_label = game.label(Simulation.Joint.LABELS[n],15,game.INK,true)
		row.add_child(name_label)
		var base = int(n-1 in L.PAIRS[i])
		var amount = base+L.EXTRA[i][n-1] if n else L.CARGO[i]
		if expanded:
			base = amount
			amount += L.WAGES[i][n-1] if n else L.BONUS[i]
		var unit = GameText.message("Монеты" if n else PRODUCTS[i])
		row.add_child(game.label(unit+"  "+str(base)+" → "+str(amount),15,game.GREEN))
	if expanded: return
	v.add_child(game.label("Купцы платят двум островам за товар, третьему за доставку. Груз придёт в конце хода.",15,game.INK,true))
	if s.report.get("league_cargo",{}).has(L.GOODS[i]):
		v.add_child(game.label(GameText.message("На склад пришло")+" · "+GameText.message(PRODUCTS[i])+" +"+str(s.report.league_cargo[L.GOODS[i]]),16,game.GREEN,true))
	if not joined and not invite:
		var price = GameText.format("Разовый взнос · %d монет",[L.COST[i]])
		v.add_child(game.label(price,15,game.INK,true))
	if invite:
		var cmd = {"type":"league","choice":L.KEYS[i]}
		var error = g.plan_error(g.proposed_plan(cmd))
		if error:
			v.add_child(game.label(error,16,game.WARNING_INK,true))
			return
		var join = game.button(GameText.format("Вступить за %d монет",[L.COST[i]]),func():
			game.close_future()
			game.queue(cmd),true)
		join.name = "JoinLeague"
		frame.add_child(join)
