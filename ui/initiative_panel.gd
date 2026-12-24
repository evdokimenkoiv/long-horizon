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
			if history[id].get("result")==s.turn: tile(game,v,id,history)
			if history[id].turn == s.turn: key = id
		if not key: key = Ideas.current(s)
		# The result tile already links to the new offer on this turn.
		if key in Ideas.NEXT and history[Ideas.IDS[Ideas.NEXT.find(key)]].result==s.turn and not history.has(key): return
	if not key or (not history.has(key) and not Ideas.reason(s,key)): return
	tile(game,v,key,history)

static func tile(game,v,key,history):
	var g = game.session
	var i = Ideas.ALL.find(key)
	var record = history.get(key,{})
	var prefix = Pair.NAMES[i%3] if key in Ideas.IDS else "Новая идея"
	if record: prefix = "Поддержали" if record.support else "Отказали"
	elif g.queued.any(func(c):return c.type=="initiative" and c.key==key): prefix = "В плане"
	var caption = GameText.message(prefix)+" · "+GameText.message(Ideas.TITLES[i])
	if record.has("result"):
		caption = GameText.format("Ход %d",[record.turn])+" → "+GameText.message(Ideas.RESULTS[i] if record.support else Ideas.LOCAL_RESULTS[i])
		if i<3 and Ideas.reason(g.state,Ideas.NEXT[i]):
			caption += "\n"+GameText.message("Новая идея")+" · "+GameText.message(Ideas.TITLES[i+3])
	var b = game.button(caption+"  ›",func():
		game.idea_key = key
		game.idea_page = 3 if record.has("result") else ((1 if record.support else 2) if record else 0)
		game.open_utility("initiative"))
	b.name = "Idea_"+key
	b.icon = PeopleArt.texture(i%3,true)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",38)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal",game.ticket(Color("fff1cb") if not record else (Color("dcf4e5") if record.support else Color("f5e1d6"))))
	v.add_child(b)

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	var key = game.idea_key
	var i = Ideas.ALL.find(key)
	var record = s.get("ideas",{}).get(key,{})
	var why = record.why if record else Ideas.reason(s,key)
	if not why: return
	var page = game.idea_page
	if page==3 and record.has("result"):
		outcome(game,v,key,i,record)
		return
	var yes = page==1
	var actual = not record.is_empty() and page and record.support==yes
	var caption = Ideas.TITLES[i]
	if record and page:
		caption = ("Поддержали" if yes else "Отказали") if actual else "А если бы иначе?"
	elif page: caption = "Если поддержать" if yes else "Если отказать"
	var root = Ideas.IDS[i%3]
	var title = GameText.message(Ideas.WHY[why])
	if key in Ideas.NEXT:
		var parent = s.ideas[root]
		var cause = GameText.format("Ход %d",[parent.turn])+" · "+GameText.message(Ideas.TITLES[i-3])
		link(game,v,root,3,cause+"\n→ "+GameText.message(Ideas.RESULTS[i-3]),"IdeaCause")
		title = ""
	if record: title = GameText.format("Ход %d",[record.turn])+" · "+GameText.message(Ideas.TITLES[i])
	if title: v.add_child(game.label(title,15,game.INK,true))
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
	Pair.scene(game,v,Ideas.IDS[i%3],[2,3,1][page],caption,Ideas.VOICES[i][page],page==0)
	if not record and page!=2 and s.turn+1+Ideas.WAIT<=Simulation.turn_limit(s):
		if i<3 and s.turn+1+Ideas.WAIT<Simulation.turn_limit(s):
			v.add_child(game.label(GameText.message("Успех откроет")+" → "+GameText.message(Ideas.TITLES[i+3]),14,game.GREEN,true))
		elif i>=3:
			v.add_child(game.label(GameText.message("Через 3 мирных хода")+" · "+GameText.message(Ideas.GAINS[i]),14,game.GREEN,true))
	if not record and page!=2 and s.turn+1+Ideas.WAIT>Simulation.turn_limit(s):
		v.add_child(game.label("До конца партии не хватит времени.",14,game.MUTED,true))
	elif not page and i<3 and not record:
		v.add_child(game.label("Продолжение через 3 мирных хода",14,game.MUTED,true))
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
			price += " · "+GameText.format("Отношения +%d",[record.trust if actual else mini(5,100-Simulation.Security.relation(g.preview(),Simulation.Crossing.partner(root)))])
	v.add_child(game.label(price,15,game.INK,true))
	v.add_child(game.label(effects,15,game.GREEN if yes else game.MUTED,true))
	if record:
		if record.has("result"):
			var later = game.button(GameText.format("Ход %d",[record.result])+" · "+GameText.message("Что изменилось?")+"  ›",func():
				game.idea_page = 3
				game.open_utility("initiative",false))
			later.name = "IdeaLater"
			frame.add_child(later)
		else:
			var left = record.get("left",Ideas.WAIT)
			var note = GameText.format("До продолжения · мирных ходов %d",[left])
			if s.turn+left>Simulation.turn_limit(s): note = GameText.message("До конца партии не хватит времени.")
			elif s.security.war: note = GameText.message("История продолжится после мира.")
			v.add_child(game.label(note,14,game.INK,true))
		return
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

static func outcome(game,v,key,i,r):
	var first = game.button(GameText.format("Ход %d",[r.turn])+" · "+GameText.message("Поддержали" if r.support else "Отказали")+"\n"+GameText.message(Ideas.TITLES[i])+"  ›",func():
		game.idea_page = 1 if r.support else 2
		game.open_utility("initiative",false))
	first.name = "IdeaOrigin"
	first.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	first.icon = GameArt.get_icon(["roads","school","port"][i%3])
	first.expand_icon = true
	first.add_theme_constant_override("icon_max_width",38)
	v.add_child(first)
	var gap = r.result-r.turn
	var arrow = game.label("↓  "+GameText.format("Ход %d",[r.result])+" · "+GameText.message("Три мирных хода спустя" if gap==Ideas.WAIT else "После трёх мирных ходов"),14,game.INK,true)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(arrow)
	var title = Ideas.RESULTS[i] if r.support else Ideas.LOCAL_RESULTS[i]
	Pair.scene(game,v,Ideas.IDS[i%3],3 if r.support else 2,title,Ideas.LATER[i][0 if r.support else 1])
	var benefit = game.label(Ideas.GAINS[i] if r.support else "Новых расходов нет.",15,game.GREEN if r.support else game.MUTED,true)
	benefit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(benefit)

	if i>=3:
		var parent = Ideas.IDS[i-3]
		var date = GameText.format("Ход %d",[game.session.state.ideas[parent].turn])
		link(game,v,parent,3,GameText.message("С чего всё началось?")+"\n"+date+" · "+GameText.message(Ideas.TITLES[i-3]),"IdeaStart")
		return
	if not r.support: return
	var child = Ideas.NEXT[i]
	var state = game.session.state
	var next = state.ideas.get(child,{})
	var caption = GameText.message(Ideas.TITLES[i+3])
	if next:
		var page = 3 if next.has("result") else (1 if next.support else 2)
		link(game,v,child,page,GameText.format("Ход %d",[next.turn])+" · "+GameText.message("Поддержали" if next.support else "Отказали")+"\n"+caption,"IdeaNext")
	elif Ideas.reason(state,child):
		link(game,v,child,0,GameText.message("Новая идея")+" → "+caption,"IdeaNext",true)
	elif state.security.war and state.turn<Simulation.turn_limit(state):
		v.add_child(game.label(GameText.message("После мира")+" → "+caption,15,game.MUTED,true))

static func link(game,v,key,page,caption,id,active=false):
	var b = game.button(caption+"  ›",func():
		game.idea_key = key
		game.idea_page = page
		game.open_utility("initiative",false),active)
	b.name = id
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
