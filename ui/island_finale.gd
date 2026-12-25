extends Control

const Street = preload("res://ui/island_street.gd")
const DURATION = 2.8
const COLORS = [Color("c85931"),Color("297f9a"),Color("388160")]
var scenes = []
var index = 0
var age = 0.0
var still = false
var caption: Label
var next: Button

static func shot(s: Dictionary, title: String, who: int, icon = "") -> Dictionary:
	var buildings = []
	for key in ["power","school","repair"]:
		if s.regions.any(func(r): return r.built[key] > 0): buildings.append(key)
	var roads = s.regions[0].built.roads > 0
	var investment = s.chapter.outcomes[2].choice if s.get("chapter",{}).get("stage",0) == 3 else ""
	return {"buildings":buildings,"roads":roads,"investment":investment,"turn":s.turn,"street":Street.view(s),"title":title,"who":who,
		"family":IslandPeople.family(s,who),"icon":icon,"helped":ResidentRequests.memory(s,who) >= 0}

static func storyboard(session) -> Array:
	var s = session.state
	var start = session.journal.get("start",s)
	var focus = {"trade":2,"craft":1,"science":1}.get(s.get("chapter",{}).get("goal",""),0)
	for i in 3:
		if ResidentRequests.memory(s,i) > ResidentRequests.memory(s,focus): focus = i
	for i in 3:
		if IslandPeople.achieved(s,i) > IslandPeople.achieved(s,focus): focus = i
	var result = [shot(start,"Так всё начиналось",focus)]
	var best = {}
	var priority = 0
	# Match a picture to the actual command, not another event on that turn.
	for m in session.journal.moments:
		if m.after.turn >= s.turn or m.after.turn <= start.turn: continue
		for c in m.commands:
			if c.type == "community":
				best = shot(m.after,Simulation.Community.NAMES[c.value],Simulation.Community.IDS.find(c.value),"school" if c.value=="classes" else "family")
				priority = 4
			elif c.type == "project" and priority < 3:
				best = shot(m.after,Catalog.PROJECTS[c.project].name,c.region,c.project)
				priority = 2
			elif priority < 4 and c.type == "chapter_choice" and c.choice in ["lab","bridges","greenhouse","workshop"]:
				var name = {"lab":"Лаборатория","greenhouse":"Теплица","bridges":"Ремонт мостов","workshop":"Мастерская"}[c.choice]
				best = shot(m.after,name,focus,c.choice)
				priority = 3
			elif c.type == "resident_request" and c.choice == "accept" and priority < 2:
				var active = ResidentRequests.active(m.before)
				if active.is_empty(): continue
				var who = ResidentRequests.IDS.find(active.id)
				best = shot(m.after,ResidentRequests.TITLES[who],who,["market","school","port"][who])
				priority = 1
			elif priority == 0:
				best = shot(m.after,IslandChronicle.title(m),focus)
	if not best.is_empty(): result.append(best)
	var life = Street.view(s)
	var title = "На улицах тихо" if life.quiet else ("На улицах музыка" if life.music else "Наш остров сегодня")
	if life.power < 65: title = "Света хватает не всем"
	if not life.quiet and IslandPeople.family(s,focus) == 2:
		if focus == 0 and s.regions[0].built.roads > 0 and life.lively: title = "Ася везёт яблоки на рынок с мамой"
		if focus == 1 and s.regions[1].built.school > 0: title = "Тим хочет учиться там, где училась мама"
		if focus == 2 and life.sailing: title = "Ян машет папе с берега"
	var final = shot(s,title,focus)
	if IslandPeople.achieved(s,focus) > 0 and not life.quiet:
		final.icon = "dream"
		final.title = IslandPeople.dream_line(s,focus)
	if Simulation.Community.count_done(s)==2 and not life.quiet:
		final.title = "Обе мечты сбылись!"
		final.pair = true
	if s.turn > start.turn: result.append(final)
	else: result[0] = final
	return result

func setup(game, frame):
	scenes = storyboard(game.session)
	still = not game.map_motion
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_child(self)
	caption = game.label("",17,game.INK,true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frame.add_child(caption)
	var actions = HBoxContainer.new()
	frame.add_child(actions)
	next = game.button("Далее",advance)
	next.name = "FilmNext"
	next.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(next)
	var album = game.button("В альбом",func():
		game.album_page = 1
		game.close_future()
		game.show_epilogue(),true)
	album.name = "FilmAlbum"
	album.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(album)
	if Simulation.Heirs.eligible(game.session): preload("res://ui/heirs_panel.gd").entry(game,frame)
	refresh()

func refresh():
	var shot_now = scenes[index]
	caption.text = GameText.format("Ход %d · %s",[shot_now.turn,GameText.message(shot_now.title)])
	next.text = tr("Сначала" if index == scenes.size()-1 else "Далее")
	age = 0.0
	set_process(not still)
	queue_redraw()

func advance():
	index = (index+1)%scenes.size()
	refresh()

func _process(delta):
	if not is_visible_in_tree(): return
	age += delta
	if age >= DURATION:
		if index < scenes.size()-1:
			advance()
			return
		set_process(false)
	queue_redraw()

func _draw():
	if scenes.is_empty() or size.y < 1: return
	var scene = scenes[index]
	var life = scene.street
	var t = 1.4 if still else age
	var z = minf(size.x/320,size.y/195)
	var horizon = size.y*.5+22*z
	var half = size.x/(2*z)
	var sky = Color("85d8e0") if not life.quiet else Color("94adbe")
	for band in 48:
		var tint = sky.lerp(Color("ffe9ab"),pow(band/48.0,2))
		draw_rect(Rect2(0,band*horizon/48,size.x,horizon/48+1),tint)
	draw_set_transform(Vector2(size.x/2,horizon),0,Vector2.ONE*z)
	var sun_y = -maxf(78,horizon/z*.65)
	draw_circle(Vector2(90,sun_y),38,Color("fff8ae55"),true,-1,true)
	draw_circle(Vector2(90,sun_y),26,Street.SUN,true,-1,true)
	for j in 3:
		var cloud = Vector2(-148+j*99+t*7,sun_y-16+(j%2)*22)
		for k in 3: draw_circle(cloud+Vector2(k*13,0),15 if k==1 else 10,Color("f9fcf6"),true,-1,true)
	for j in range(-ceili(half/88),ceili(half/88)+1):
		draw_circle(Vector2(38+j*88,42),91 if j%2==0 else 76,Color("519c7c"),true,-1,true)
		for x in [3,20,36]:
			var tree = Vector2(j*88+x,-15)
			draw_line(tree,tree-Vector2(0,16),Street.INK,4,true)
			draw_circle(tree-Vector2(0,x*.55+7),11,Color("337557"),true,-1,true)
			draw_circle(tree-Vector2(1,x*.55+11),9,Color("91bd44"),true,-1,true)
	draw_rect(Rect2(-half,-16,half*2,20),Color("a7c865"))
	draw_rect(Rect2(-half,4,half*2,8),Color("f5cc8a"))
	var water = Color("18a7ac") if not life.quiet else Color("498392")
	var depth = (size.y-horizon)/z
	for band in 32:
		draw_rect(Rect2(-half,12+band*depth/32,half*2,depth/32+1),water.lerp(Color("145977"),band/45.0))
	for j in 32:
		var p = Vector2(-half+fmod(j*73.0,half*2)+6*sin(t+j),18+fmod(j*31.7+sin(j)*12,depth))
		draw_line(p,p+Vector2(12,0),Color("ffffff60"),2,true)
	for i in scene.buildings.size():
		var tex = GameArt.get_icon(scene.buildings[i])
		var w = 59.0
		var h = w*tex.get_height()/tex.get_width()
		draw_texture_rect(tex,Rect2(-48+i*62,-h-24,w,h),false)
	for j in life.level+2:
		var base = Vector2(-26+j*36,0)
		draw_set_transform(Vector2(size.x/2,horizon)+base*z,0,Vector2.ONE*z*1.65)
		Street.house(self,Vector2.ZERO,1+mini(life.level,j%3),[Street.RED,Street.BLUE,Street.RED][j%3],life.power > 20*j,life.quiet)
	draw_set_transform(Vector2(size.x/2,horizon),0,Vector2.ONE*z)
	if scene.roads:
		draw_rect(Rect2(-half,7,half*2,10),Color("7c8784"))
		draw_dashed_line(Vector2(-half,12),Vector2(half,12),Street.CREAM,1.3,9)
		if not life.quiet: draw_texture_rect(GameArt.get_icon("roads"),Rect2(-76+85*t,-4,36,22),false)
	if life.sailing: Street.boat(self,Vector2(107-26*t,44),t)
	if life.lively: Street.kite(self,Vector2(-55,-5),t)
	if life.music: Street.musician(self,Vector2(74,-5),t)
	if not life.quiet: Street.person(self,Vector2(15+17*t,-5),COLORS[scene.who],sin(9*t))
	draw_set_transform(Vector2.ZERO)
	var center = Vector2(size.x/2-110*z,horizon-12*z)
	draw_circle(center,40*z,Street.INK,true,-1,true)
	draw_circle(center,37*z,Street.CREAM,true,-1,true)
	draw_texture_rect(PeopleArt.texture(scene.who,true),Rect2(center-Vector2.ONE*31*z,Vector2.ONE*62*z),false)
	var pictured = scene.icon
	if pictured != "dream" and index == scenes.size()-1 and scene.investment not in ["","pass"]: pictured = scene.investment
	if pictured != "" or scene.helped:
		var badge = center+Vector2(29,-31-3*sin(t*4))*z
		draw_circle(badge,19*z,Street.CREAM,true,-1,true)
		if pictured == "dream":
			preload("res://ui/family_dream.gd").draw_gift(self,scene.who,badge,z)
		elif GameArt.SOURCES.has(pictured) or not pictured:
			var tex = GameArt.get_icon(pictured if pictured else "family")
			var extent = tex.get_size()*(31*z/maxf(tex.get_width(),tex.get_height()))
			draw_texture_rect(tex,Rect2(badge-extent/2,extent),false)
		else:
			preload("res://ui/island_reaction.gd").paint(self,pictured,badge+Vector2(0,3*z),z,true)
	if scene.family >= 0 and index == scenes.size()-1:
		draw_set_transform(Vector2(size.x/2,horizon),0,Vector2.ONE*z)
		Street.household(self,scene.family,scene.who,Vector2(-107,52),t)
		draw_set_transform(Vector2.ZERO)
	if scene.get("pair",false) and depth>=120:
		var at = Vector2(size.x/2,size.y-40*z)
		draw_line(at-Vector2(45*z,0),at+Vector2(45*z,0),Street.SUN,4*z,true)
		for j in 2:
			var p = at+Vector2((j*2-1)*42*z,0)
			draw_circle(p,26*z,Street.INK,true,-1,true)
			draw_circle(p,24*z,Street.CREAM,true,-1,true)
			draw_texture_rect(PeopleArt.texture(j,true),Rect2(p-Vector2.ONE*21*z,Vector2.ONE*42*z),false)
		draw_polyline([at+Vector2(-9,-2)*z,at+Vector2(-2,6)*z,at+Vector2(10,-9)*z],Street.CREAM,5*z,true)
	elif pictured == "dream" and depth >= 120:
		preload("res://ui/family_dream.gd").recap(self,scene.who,Vector2(size.x/2,size.y-38*z),z,t)
	if not still and index > 0 and age < .24:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.96,.8,.62*(1-age/.24)))
	for j in scenes.size():
		var length = size.x/scenes.size()
		draw_rect(Rect2(j*length+2,4,length-4,4),Color("ffffff80"))
		var part = 1.0 if j < index or (j == index and still) else (minf(1,age/DURATION) if j==index else 0.0)
		draw_rect(Rect2(j*length+2,4,(length-4)*part,4),Street.INK)

class Portrait extends Control:
	var phase: int
	var who: int
	func _draw():
		Street.household(self,phase,who,size/2+Vector2(0,12),0)
