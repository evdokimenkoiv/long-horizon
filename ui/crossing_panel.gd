extends RefCounted

const Story = preload("res://core/crossing.gd")
const NAMES = ["Мира","Лена","Лев","Лина","Тео"]
const TITLES = ["Что мы потеряем?","Война разлучила нас","Мир · ждём встречи","Снова вместе!"]

static func pair(key):
	return GameText.message(NAMES[Story.CAST[key]])+"  ·  "+GameText.message(NAMES[3 if Story.partner(key)=="harbor" else 4])

static func stage(m):
	return 3 if m.back else (2 if m.peace else 1)

static func entry(game,v):
	var s = game.session.state
	if not s.has("crossing"): return
	var m = s.crossing
	var b = game.button(pair(m.key)+"  ›  "+GameText.message(TITLES[stage(m)]),func():
		game.crossing_page = 0
		game.open_utility("crossing"))
	b.name = "CrossingEntry"
	b.icon = PeopleArt.texture(Story.CAST[m.key],true)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",38)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal",game.ticket(Color("ffdfce") if not m.peace else Color("def4ed")))
	v.add_child(b)

static func scene(game,v,key,step,heading="",voices=[],proposing=false):
	var who = Story.CAST[key]
	var guest = 0 if Story.partner(key)=="harbor" else 1
	var card = game.panel(v,Color("ffe5d4") if step<2 else Color("fff1cb") if step==2 else Color("dcf4e5"))
	card.name = "CrossingScene"
	var title = game.label(heading if heading else TITLES[step],17,game.WARNING_INK if step<2 else game.GREEN,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(title)
	var row = HBoxContainer.new()
	card.add_child(row)
	for side in 2:
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var portrait
		if side==0:
			portrait = PeopleArt.picture(who,Vector2(52,56),true)
		else:
			portrait = preload("res://ui/sea_chart.gd").new()
			portrait.custom_minimum_size = Vector2(52,56)
			portrait.portrait_only = guest
			portrait.worried = step<3 and not proposing
			portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(portrait)
		var person = game.label(NAMES[who if not side else 3+guest],16,game.INK)
		person.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(person)
		var text = game.label(voices[side] if voices else Story.VOICES[key][step][side],14,game.INK,true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(text)
		if side==0:
			var link = VBoxContainer.new()
			row.add_child(link)
			link.add_child(ChapterPanel.icon({"port":"port","college":"school","materials":"materials","food":"food","equipment":"equipment"}[key],30))
			var sign_label = game.label(["×","×","…","↔"][step],22,game.WARNING_INK if step<2 else game.GREEN)
			sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			link.add_child(sign_label)

static func render(game,v,frame):
	var s = game.session.state
	if not s.has("crossing"): return
	var m = s.crossing
	var id = Story.partner(m.key)
	var step = stage(m)
	var from_to = game.label(GameText.message("Наш остров")+"  ·  "+GameText.message(NeighbourDeals.NAMES[id]),15,game.INK,true)
	from_to.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(from_to)
	var dates = [m.start,m.peace,m.back]
	var page = game.crossing_page if game.crossing_page in [1,2,3] and game.crossing_page<=step else step
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for i in 3:
		if not dates[i]: continue
		if i==1 and m.peace==m.back: continue
		var target = i+1
		var caption = GameText.message(["Война","Мир","Встреча"][i])+"\n"+GameText.format("Ход %d",[dates[i]])
		var b = game.button(caption,func():
			game.crossing_page = target
			game.open_utility("crossing",false),target==page)
		b.name = "Memory_"+str(target)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		tabs.add_child(b)
	scene(game,v,m.key,page)
	if page!=step: return
	if m.back or s.turn>=Simulation.turn_limit(s): return
	var peace = s.security.war
	var need_talk = Simulation.Security.relation(s,id)<45
	var active = NeighbourDeals.view(s,id).has("active")
	if not peace and m.key in ["port","college"]:
		v.add_child(game.label("Проект заработает на следующем ходу.",15,game.GREEN,true))
		return
	if not peace:
		var good = NeighbourDeals.OFFERS[m.key].name
		v.add_child(game.label(GameText.message("Нужна полная поставка")+" · "+GameText.message(good),15,game.INK,true))
		if need_talk and not active: v.add_child(game.label("Верни отношения до 45 на переговорах.",14,game.WARNING_INK,true))
	var label = "Обсудить мир" if peace else ("Переговоры" if need_talk and not active else "Посмотреть заказы")
	var action = game.button(label,func():
		game.selected_partner = id
		game.deal_page = 0
		if peace or (need_talk and not active):
			game.diplomatic_action = "ceasefire" if peace else "talk"
			game.open_utility("diplomacy")
		else: game.open_utility("deals"),true)
	action.name = "CrossingHelp"
	frame.add_child(action)
