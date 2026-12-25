extends RefCounted

const Sea = preload("res://core/archipelago.gd")
const EVENTS = {
	"fund_harbor":"Лина и Рада помирились","fund_academy":"Тео и Рада помирились",
	"harbor":"Лина привезла 8 топлива","academy":"Тео провёл уроки в городе",
	"arrival":"Новый сосед · Хлебный остров",
	"quiet":"Архипелаг",
	"trade":"Рада отправила зерно",
	"gift":"Рада поделилась зерном бесплатно",
	"dispute":"Спор за корабль · рассудить",
	"truce":"Соседи сами договорились",
	"mill":"Мастера построили мельницу",
	"mediate":"Наняли второй корабль",
	"split":"Груз разделили на двоих","coast_first":"Берег первым в очереди","school_first":"Мастера первые в очереди",
	"buy":"Мы купили зерно у Рады",
	"rescue":"Мы поделились едой с Радой"
}
const MEMORY = {
	"kept":"Спасибо, груз пришёл вовремя!",
	"missed":"В прошлый раз я ждала полный груз.",
	"school":"Помню, как вы открыли колледж!",
	"joint":"Спасибо за проект для жителей!",
	"gift":"Я помню, как вы кормили соседей.",
	"rescue":"Вы помогли нам в неурожай!",
	"war":"После нападения нам тревожно."
}

static func entry(game,v):
	var s = game.session.state
	if not s.has("sea"): return
	var urgent = not s.security.war and (s.sea.dispute or Sea.offer(s.sea)=="rescue")
	var title = EVENTS[s.sea.event]
	var leader = 2
	if s.security.war: title = "Архипелаг"
	elif s.sea.has("reaction"): title = EVENTS[s.sea.event]
	elif not s.sea.dispute and Sea.offer(s.sea)=="rescue": title = "Рада просит еды"
	elif s.sea.event=="quiet":
		for index in [s.turn%2,1-s.turn%2]:
			if Sea.invitation(s,index):
				leader = index
				title = "Лина предлагает обмен" if index==0 else "Тео предлагает уроки"
				break
	if s.has("joint") and not urgent and not s.sea.has("reaction"):
		var route = preload("res://ui/project_route.gd")
		if s.security.war or route.returned(s): title = route.headline(s)
	if not s.security.war and not s.sea.dispute and not s.sea.has("reaction"):
		for edge in 2:
			if Sea.Ties.score(s.sea,edge)<Sea.Ties.COLD:
				title = "Лина и Рада в ссоре" if edge==0 else "Тео и Рада в ссоре"
				urgent = true
				break
	if not urgent and not s.security.war and not s.sea.has("reaction") and s.sea.event=="quiet":
		for k in 3:
			if Simulation.Leagues.invited(s,k):
				title = "Приглашение в союз"
				break
	if not urgent and not s.security.war:
		for k in 3:
			var job = Simulation.Leagues.find(s.sea,k)
			if Simulation.Leagues.offered(s,job) and job.active and job.runs==2:
				title = "Жители предлагают стройку"
				break
			if job.has("funded") and job.funded+1==s.turn and s.report.get("league_cargo",{}).has(Simulation.Leagues.GOODS[k]):
				title = "Первый большой рейс!"
				break
	if not urgent and not s.security.war and s.report.has("miracle"): title = "Экономическое чудо"
	var b = game.button(GameText.message(title)+"  ›",func():
		game.sea_leader = leader
		game.open_utility("islands"))
	b.name = "Archipelago"
	b.icon = GameArt.get_icon("port")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",34)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal",game.ticket(Color("fff0bc") if urgent else Color("def4ed")))
	v.add_child(b)

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	var x = s.sea
	var i = game.sea_leader
	if x.has("reaction"):
		preload("res://ui/dispute_panel.gd").receipt(game,v,x)
	preload("res://ui/voices.gd").entry(game,v,s,false)
	var chart = preload("res://ui/sea_chart.gd").new()
	chart.name = "SeaChart"
	v.add_child(chart)
	chart.setup(game,x,i)
	preload("res://ui/generation_panel.gd").entry(game,v)
	preload("res://ui/league_panel.gd").entry(game,v)
	preload("res://ui/port_relations.gd").entry(game,v,x,false)
	preload("res://ui/crossing_panel.gd").entry(game,v)
	var current = s.get("joint",{}).find_key(1)
	var project_caption = GameText.message("Общие стройки")
	if current:
		project_caption += " · "+GameText.message(Simulation.Joint.ITEMS[current].title)
	elif s.has("joint"): project_caption += " · "+str(s.joint.size())+"/4"
	var projects = game.button(project_caption,func():
		if current: game.joint_choice = current
		game.open_utility("joint"))
	projects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	projects.name = "JointOpen"
	projects.icon = GameArt.get_icon("repair")
	projects.expand_icon = true
	projects.add_theme_constant_override("icon_max_width",32)
	v.add_child(projects)
	preload("res://ui/initiative_panel.gd").entry(game,v)
	var card = game.panel(v,Color("fff1d2") if x.dispute else Color("def2ec"))
	if not x.dispute: card.add_child(game.label(EVENTS[x.event],17,game.INK,true))
	if x.dispute:
		card.add_child(game.label(GameText.format("Два заказа, один корабль. До примирения без нас: %d х.",[x.dispute]),15,game.INK,true))
	elif x.event=="mill":
		card.add_child(game.label("Мастерам 18 монет, Берегу за рейс 6. Рада получит +2 еды за ход.",15,game.INK,true))
	elif not x.routes:
		card.add_child(game.label("Нажми на капитана, мастера или фермера.",14,game.INK,true))
	for r in x.routes:
		var price = GameText.message("В подарок") if not r.cost else GameText.format("%d монет",[r.cost])
		card.add_child(game.label(GameText.message(Sea.NAMES[Sea.PORTS.find(r.to)])+"  ←  "+GameText.format("%d еды",[r.units])+" · "+price,15,game.INK,true))


	var ties = x.bond if i==2 else Simulation.Security.relation(s,Sea.PORTS[i])
	v.add_child(game.label(GameText.message(Sea.LEADERS[i])+" · "+GameText.format("Отношения %d",[ties]),17,game.INK,true))
	v.add_child(game.label(Sea.MOTTO[i],15,game.INK,true))
	if x.memory[i]: v.add_child(game.label(MEMORY[x.memory[i]],15,game.GREEN,true))
	if i<2:
		var id = Sea.PORTS[i]
		var deals = game.button("Посмотреть заказы",func():
			game.selected_partner = id
			game.deal_page = 0
			game.open_utility("deals"))
		deals.name = "IslandOrders"
		v.add_child(deals)
	else:
		v.add_child(game.label(GameText.format("Урожай %d · запас %d · сыты %d из 18",[x.harvest,x.stock,x.fed]) if x.harvest else GameText.format("Запас зерна · %d",[x.stock]),14,game.INK,true))
	if s.security.war:
		card.add_child(game.label("Соседи торгуют между собой. С нами — после мира.",14,game.INK,true))
		return
	var mode = Sea.invitation(s,i)
	if not mode or s.turn>=Simulation.turn_limit(s): return
	if g.queued.any(func(c):return c.type=="islands"):
		v.add_child(game.label("Уже в плане. Отменить можно в плане хода.",15,game.GREEN,true))
		return
	if mode=="mediate":
		preload("res://ui/dispute_panel.gd").entry(game,frame)
		return
	var cmd = {"type":"islands","choice":mode}
	var orders = g.proposed_plan(cmd)
	var error = g.plan_error(orders)
	var caption = GameText.message(Sea.ACTIONS[mode])
	match mode:
		"harbor":
			v.add_child(game.label("Разовый обмен · Берег +2, мастера +1",15,game.GREEN,true))
		"academy":
			v.add_child(game.label(GameText.format("Навыки города %d → %d · один раз",[s.regions[1].education,mini(100,s.regions[1].education+4)]),15,game.GREEN,true))
		"buy": caption += " · −"+str(Sea.price(x))
		"rescue": v.add_child(game.label("Из нашего запаса −6 еды. Отношения с Радой +10.",15,game.INK,true))
	if not error and mode not in ["buy","mediate"]:
		var look = preload("res://ui/bargain.gd").preview(g,orders.duplicate(true))
		if look.ok: preload("res://ui/voices.gd").entry(game,v,look.state,true,mode)
	if not error and mode in ["buy","rescue"]:
		var result = Simulation.step(s,orders,false)
		if result.ok:
			var r = result.state.report
			v.add_child(game.label(GameText.format("У нас поедят %d из %d · казна %d",[r.food_sold,r.food_need,result.state.treasury]),15,game.WARNING_INK if r.food_sold<r.food_need else game.GREEN,true))
		else: v.add_child(game.label(result.error,14,game.WARNING_INK,true))
	if error: frame.add_child(game.label(error,14,game.WARNING_INK,true))
	var b = game.button(caption,func():
		game.close_future()
		game.queue(cmd),true)
	b.name = "SeaPlan"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not error.is_empty()
	frame.add_child(b)
