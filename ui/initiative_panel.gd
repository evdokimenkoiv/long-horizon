extends RefCounted

const Ideas = preload("res://core/initiatives.gd")
const Pair = preload("res://ui/crossing_panel.gd")

static func entry(game,v,person=""):
	var g = game.session
	var s = g.state
	if not s.has("sea"): return
	var key = person
	var history = s.get("ideas",{})
	if not key:
		for id in history:
			if history[id].turn == s.turn: key = id
		if not key: key = Ideas.current(s)
	if not key or (not history.has(key) and not Ideas.reason(s,key)): return
	var i = Ideas.IDS.find(key)
	var record = history.get(key,{})
	var prefix = Pair.NAMES[i]
	if record: prefix = "Поддержали" if record.support else "Отказали"
	elif g.queued.any(func(c):return c.type=="initiative" and c.key==key): prefix = "В плане"
	var b = game.button(GameText.message(prefix)+" · "+GameText.message(Ideas.TITLES[i])+"  ›",func():
		game.idea_key = key
		game.idea_page = (1 if record.support else 2) if record else 0
		game.open_utility("initiative"))
	b.name = "Idea_"+key
	b.icon = PeopleArt.texture(i,true)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",38)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal",game.ticket(Color("fff1cb") if not record else (Color("dcf4e5") if record.support else Color("f5e1d6"))))
	v.add_child(b)

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	var key = game.idea_key
	var i = Ideas.IDS.find(key)
	var record = s.get("ideas",{}).get(key,{})
	var why = record.why if record else Ideas.reason(s,key)
	if not why: return
	var page = game.idea_page
	var yes = page==1
	var actual = not record.is_empty() and page and record.support==yes
	var caption = Ideas.TITLES[i]
	if record and page:
		caption = ("Поддержали" if yes else "Отказали") if actual else "А если бы иначе?"
	elif page: caption = "Если поддержать" if yes else "Если отказать"
	var title = GameText.message(Ideas.WHY[why])
	if record: title = GameText.format("Ход %d",[record.turn])+" · "+GameText.message(Ideas.TITLES[i])
	v.add_child(game.label(title,15,game.INK,true))
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for index in 3:
		var target = index
		var b = game.button(["Идея","Да","Нет"][index],func():
			game.idea_page = target
			game.open_utility("initiative",false),index==page)
		b.name = "Option_"+str(index)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	Pair.scene(game,v,key,[2,3,1][page],caption,Ideas.VOICES[i][page])
	if not page:
		v.add_child(game.label(GameText.format("Казна −%d",[Ideas.COST[i]])+(" · "+GameText.message("Еда")+" −6" if not i else ""),15,game.INK,true))
		v.add_child(game.label(Ideas.BENEFIT[i],15,game.GREEN,true))
		return
	var order = {"type":"initiative","key":key,"support":yes}
	var error = "" if record else g.plan_error(g.proposed_plan(order))
	var effects = Ideas.BENEFIT[i] if yes else Ideas.LOCAL[i]
	var price = GameText.format("Казна −%d",[Ideas.COST[i]]) if yes else GameText.format("Оставить в казне · %d",[Ideas.COST[i]])
	if actual and not yes: price = GameText.format("Взнос не потрачен · %d",[Ideas.COST[i]])
	if yes and not i: price += " · "+GameText.message("Еда")+" −6"
	if yes:
		if actual and i==1: effects = GameText.format("Навыки +%d",[record.gain])+" · "+GameText.message("Мастерам 6 монет")
		if not record or actual:
			price += " · "+GameText.format("Отношения +%d",[record.trust if actual else mini(5,100-Simulation.Security.relation(g.preview(),Simulation.Crossing.partner(key)))])
	v.add_child(game.label(price,15,game.INK,true))
	v.add_child(game.label(effects,15,game.GREEN if yes else game.MUTED,true))
	if record: return
	if g.queued.any(func(c):return c.type=="initiative"):
		frame.add_child(game.button("План хода",func():game.open_utility("plan")))
		return
	if error:
		v.add_child(game.label(error,14,game.WARNING_INK,true))
		return
	var confirm = game.button("Поддержать" if yes else "Отказать",func():
		game.close_future()
		game.queue(order),true)
	confirm.name = "IdeaConfirm"
	frame.add_child(confirm)
