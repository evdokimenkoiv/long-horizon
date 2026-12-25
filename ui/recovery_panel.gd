extends RefCounted

const R = Simulation.Recovery
const V = Simulation.Ideas.Ventures
const Diplomacy = preload("res://ui/diplomacy.gd")

static func link(game,v,caption,id,fn,primary=false):
	var b = game.button(caption,fn,primary)
	b.name = id
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	return b

static func entry(game,v,in_menu=false):
	var s = game.session.state
	var n = s.report.get("war_turn",0)
	var repaired = s.report.get("rebuilt","")
	var trust = s.has("prewar") and (in_menu or s.security.cooldown==8)
	if not n and not s.has("damage") and not repaired and not s.security.war and not trust and not s.report.get("trust_restored",false): return
	var count = s.get("damage",[]).size()
	var title = GameText.format("Осталось исправить · %d",[count]) if count else "Ущерб устранён."
	var detail = "Что исправить?"
	if not count:
		title = "Доверие соседей"
		detail = "Вернуть доверие" if s.has("prewar") else "Доверие восстановлено"
	if repaired: detail = R.FIXED[R.KEYS.find(repaired)]
	if n or s.security.war:
		n = maxi(1,n if n else s.security.elapsed)
		title = GameText.format("Война · ход %d из 4",[n])
		detail = "Торговля ограничена" if n==1 else R.LOSS[n-2]
		if not s.security.war: title = "Мир · пора восстанавливать"
	var b = link(game,v,GameText.message(title)+"\n"+GameText.message(detail)+"  ›","RecoveryMenu" if in_menu else "RecoveryEntry",func():game.open_utility("recovery"))
	b.icon = GameArt.get_icon("repair" if not s.security.war else "family")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",38)
	b.add_theme_stylebox_override("normal",game.ticket(Color("ffdfce") if s.security.war else Color("fff1cb") if count else Color("dcf4e5")))

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	var war = s.security.war
	var n = s.report.get("war_turn",s.security.elapsed if war else 0)
	var damage = s.get("damage",[])
	var queued = g.queued.any(func(c):return c.type=="rebuild" or c.get("action")=="ceasefire")
	var ended = s.turn>=Simulation.turn_limit(s)
	if damage or n or s.report.has("rebuilt"):
		var meters = HBoxContainer.new()
		v.add_child(meters)
		for i in 3:
			var broken = R.KEYS[i] in damage
			var cell = game.panel(meters,Color("ffdfce" if broken else "dcf4e5"))
			cell.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			cell.add_child(row)
			row.add_child(ChapterPanel.icon(R.ICONS[i],24))
			row.add_child(game.label("×" if broken else "✓",17,game.WARNING_INK if broken else game.GREEN))
	if n:
		var costs = game.panel(v,Color("ffdfce"))
		costs.add_child(game.label(GameText.format("Ход войны %d · армия дороже на 12",[n]),16,game.INK,true))
		if war: costs.add_child(game.label("Мощности −20% · лимит ввоза вдвое ниже",14,game.WARNING_INK,true))
		if s.has("ventures"):
			costs.add_child(game.label("Упущено за ход",15,game.INK,true))
			for i in V.IDS.size():
				if not s.ventures.has(V.IDS[i]): continue
				var lost = V.BASE + (V.EXTRA if V.done(s,V.BOOST[i],s.turn-1) else 0) - damage.size() + int(s.report.has("damage_added"))
				var home = GameText.format(V.LOCAL[i],[lost])
				var away = GameText.format(V.AWAY[i],[lost-V.SHARE_GAP])
				costs.add_child(game.label((home+" · "+away).replace("+",""),14,game.WARNING_INK,true))
	if war and n<4:
		var risk = ["Уедут мастера","Износятся станки","Уйдут покупатели"][n-1]
		if R.KEYS[n-1] not in damage:
			v.add_child(game.label(GameText.message("Ещё ход войны")+" → "+GameText.message(risk),16,game.WARNING_INK,true))
	if not war and s.report.has("rebuilt"):
		ChapterPanel.fact(game,v,R.ICONS[R.KEYS.find(s.report.rebuilt)],R.FIXED[R.KEYS.find(s.report.rebuilt)],true)
	if damage:
		if not war and not ended:
			v.add_child(game.label("Выбери одно дело на ход",16,game.INK,true))
		for i in 3:
			var key = R.KEYS[i]
			if key not in damage: continue
			ChapterPanel.fact(game,v,R.ICONS[i],GameText.message(R.LOSS[i])+" · "+GameText.message(R.EFFECT[i]))
			if war or ended or queued: continue
			var cmd = {"type":"rebuild","key":key}
			var error = g.plan_error(g.proposed_plan(cmd))
			var label = GameText.message(R.ACTION[i])+" · "+GameText.message(R.PRICE[i])
			var b = link(game,v,label,"Repair_"+key,func():
				game.close_future()
				game.queue(cmd))
			b.disabled = not error.is_empty()
			if error: v.add_child(game.label(error,14,game.WARNING_INK,true))
		if not war and not ended and s.has("ventures"):
			var gains = game.panel(v,Color("dcf4e5"))
			gains.add_child(game.label("После одного дела",15,game.GREEN,true))
			for i in V.IDS.size():
				var amount = V.pay(s,i)
				if not amount: continue
				var home = GameText.format(V.LOCAL[i],[amount])+" → +"+str(amount+1)
				var away = GameText.format(V.AWAY[i],[amount-V.SHARE_GAP])+" → +"+str(amount-V.SHARE_GAP+1)
				gains.add_child(game.label(home+"\n"+away,14,game.INK,true))
	elif not war and s.report.has("rebuilt"):
		v.add_child(game.label("Ущерб устранён.",17,game.GREEN,true))
	v.add_child(game.label("Доверие соседей",17,game.INK,true))
	for id in NeighbourDeals.PARTNERS:
		var value = Simulation.Security.relation(s,id)
		var shift = s.report.get("relation_changes",{}).get(id,0)
		Diplomacy.pair_line(game,v,id,value-shift,value)
		if not war and s.has("prewar"):
			var gap = R.gap(s,id)
			var note = GameText.format("До прежнего доверия · ещё %d",[gap]) if gap else "Доверие восстановлено"
			v.add_child(game.label(note,14,game.MUTED if gap else game.GREEN,true))
	if war: v.add_child(game.label("Со второго хода войны доверие обоих соседей падает на 2 за ход.",14,game.WARNING_INK,true))
	elif damage: v.add_child(game.label("Каждое дело даёт +2 к доверию обоих соседей, до 100.",14,game.GREEN,true))
	if s.report.get("trust_restored",false): v.add_child(game.label("Доверие восстановлено",16,game.GREEN,true))
	if ended: return
	if queued:
		link(game,frame,"План хода","RecoveryPlan",func():game.open_utility("plan"))
	elif war:
		link(game,frame,"Предложить мир","OfferPeace",func():Diplomacy.open(game),true)
	else:
		if s.has("prewar"):
			v.add_child(game.label("Выполни заказ или договорись о встрече.",14,game.INK,true))
			if game.learning_available("school"): link(game,v,"Заказы соседа","RecoveryDeals",func():game.open_utility("deals"))
		link(game,frame,"Переговоры","RestoreTrust",func():
			game.selected_partner = "harbor" if Simulation.Security.relation(s,"harbor")<=Simulation.Security.relation(s,"academy") else "academy"
			if R.gap(s,"harbor")!=R.gap(s,"academy"):
				game.selected_partner = "harbor" if R.gap(s,"harbor")>R.gap(s,"academy") else "academy"
			Diplomacy.open(game))
