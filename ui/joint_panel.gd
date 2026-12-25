extends RefCounted

const J = preload("res://core/joint_projects.gd")

static func warning(game,v,s):
	if not s.has("joint"): return
	var card = game.panel(v,Color("ffe5ce"))
	card.name = "JointRisk"
	card.add_child(game.label("Пока идёт война",17,game.WARNING_INK,true))
	for key in s.joint:
		var item = J.ITEMS[key]
		var loss = GameText.message("Стройка встанет") if s.joint[key] else GameText.message("Потеряем за ход") + " " + effect(s,key).replace("+","−")
		card.add_child(game.label(GameText.message(item.title)+" · "+loss,15,game.INK,true))
	var sums = [0,0,0]
	for key in s.joint:
		if s.joint[key]==0:
			for i in 3: sums[i] += J.ITEMS[key].gain[i+1]
	if sums.max():
		card.add_child(game.label(GameText.format("Монет за ход · Берег −%d · Мастера −%d · Хлебный −%d",sums),14,game.WARNING_INK,true))

static func effect(s,key):
	if key=="college": return GameText.format("+%d к навыкам города",[mini(100-s.regions[1].education,J.ITEMS[key].gain[0])])
	return GameText.message(J.ITEMS[key].effect)

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	var key = game.joint_choice
	var item = J.ITEMS[key]
	var jobs = s.get("joint",{})
	var waiting = g.queued.any(func(c):return c.type=="joint" and c.choice==key)
	var row
	var n = 0
	for id in J.ITEMS:
		if n%2==0:
			row = HBoxContainer.new()
			v.add_child(row)
		n += 1
		var b = game.button({"college":"Вуз","grid":"Сеть","port":"Порт"}.get(id,J.ITEMS[id].title) if game.size.x<360 else J.ITEMS[id].title,func():
			game.joint_choice = id
			game.open_utility("joint",false),id==key)
		b.name = "Build_"+id
		b.icon = GameArt.get_icon(J.ITEMS[id].icon)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",27)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size",14)
		row.add_child(b)
	var status = "2 хода стройки"
	if waiting: status = "В плане · начнём в этот ход"
	if jobs.has(key):
		status = "Остался 1 ход стройки" if jobs[key] else "Открыто"
		if s.security.war: status = "Пауза до мира"
	v.add_child(game.label(GameText.message(item.title)+" · "+GameText.message(status),16,game.INK,true))
	var card = game.panel(v,Color("def4ed"))
	card.add_child(game.label("Взнос → выгода за мирный ход",15,game.INK,true))
	var preview = g.preview()
	var rows = J.partners(preview)
	var ties = J.ties(preview)
	for i in 4:
		var line = HBoxContainer.new()
		card.add_child(line)
		var price = item.cost[i]
		var blocked = preview.treasury<price if i==0 else rows[i-1].cash<price+J.RESERVE[i-1] or ties[i-1]<45
		var colour = game.WARNING_INK if blocked and not jobs.has(key) and not waiting else game.INK
		var payer = game.label(GameText.message(J.LABELS[i])+"  −"+str(price),14,colour)
		payer.custom_minimum_size.x = 100
		line.add_child(payer)
		line.add_child(game.label("→",15,game.INK))
		line.add_child(game.label(effect(s,key) if i==0 else GameText.format("Монеты +%d",[item.gain[i]]),14,game.GREEN,true))
		if i and blocked and not jobs.has(key) and not waiting:
			card.add_child(game.label(GameText.format("Отношения %d из 45",[ties[i-1]]) if ties[i-1]<45 else GameText.format("Можно вложить только %d",[maxi(0,rows[i-1].cash-J.RESERVE[i-1])]),14,game.WARNING_INK,true))
	v.add_child(game.label({"bridge":"По мосту привезут еду с материка.","grid":"Сеть даст городу ток без топлива.","college":"Студенты учатся до 100 навыков.","port":"Гости платят нашим фирмам."}[key],15,game.INK,true))
	v.add_child(game.label("Война остановит стройку и все бонусы до мира.",14,game.WARNING_INK,true))
	v.add_child(game.label("Гости платят соседям.",14,game.MUTED,true))
	if waiting or jobs.has(key): return
	var cmd = {"type":"joint","choice":key}
	var error = g.plan_error(g.proposed_plan(cmd))
	if error:
		v.add_child(game.label(error,15,game.WARNING_INK,true))
		return
	var confirm = game.button(GameText.format("Строить · наш взнос %d",[item.cost[0]]),func():
		game.close_future()
		game.queue(cmd),true)
	confirm.name = "JointConfirm"
	frame.add_child(confirm)
