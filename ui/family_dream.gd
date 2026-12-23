extends Control

const INK = Color("18494c")
const GOLD = Color("ffc554")
const RED = Color("df5035")
var who = 0
var pin = false

# Shared keepsakes in the resident card, map and ending.
static func draw_gift(c: CanvasItem, id: int, center: Vector2, zoom: float):
	c.draw_set_transform(center,0,Vector2.ONE*zoom)
	match id:
		0:
			c.draw_colored_polygon([Vector2(-16,0),Vector2(16,0),Vector2(11,10),Vector2(-11,10)],INK)
			c.draw_colored_polygon([Vector2(-13,1),Vector2(13,1),Vector2(10,8),Vector2(-10,8)],Color("bf6131"))
			for x in [-8,0,8]:
				c.draw_circle(Vector2(x,-2),6,INK,true,-1,true)
				c.draw_circle(Vector2(x,-2),4.5,RED,true,-1,true)
				c.draw_line(Vector2(x,-6),Vector2(x+2,-10),INK,2,true)
			c.draw_line(Vector2(-16,0),Vector2(16,0),INK,6,true)
			c.draw_line(Vector2(-15,0),Vector2(15,0),GOLD,3,true)
		1:
			for x in [-11,11]:
				c.draw_rect(Rect2(x-4,-6,8,17),INK)
				c.draw_rect(Rect2(x-2,-4,4,13),GOLD)
				c.draw_colored_polygon([Vector2(x-6,-6),Vector2(x,-13),Vector2(x+6,-6)],RED)
			c.draw_arc(Vector2(0,10),10,PI,TAU,20,INK,4,true)
			c.draw_line(Vector2(-16,-1),Vector2(16,-1),INK,6,true)
			c.draw_line(Vector2(-15,-1),Vector2(15,-1),Color("43c6c6"),3,true)
		2:
			for x in [-14,14]: c.draw_line(Vector2(x,-12),Vector2(x,11),INK,2.4,true)
			c.draw_polyline([Vector2(-14,-10),Vector2(0,-5),Vector2(14,-10)],INK,2,true)
			for i in 3:
				var p = Vector2((i-1)*9,-5 if i==1 else -8)
				c.draw_colored_polygon([p+Vector2(-5,0),p+Vector2(5,0),p+Vector2(0,11)],[RED,GOLD,Color("108ea2")][i])
	c.draw_set_transform(Vector2.ZERO)

static func graduate(c: CanvasItem, at: Vector2, scale_factor: float):
	c.draw_circle(at+Vector2(0,4)*scale_factor,8*scale_factor,Color("ffd098"),true,-1,true)
	c.draw_rect(Rect2(at+Vector2(-8,-7)*scale_factor,Vector2(16,8)*scale_factor),INK)
	c.draw_colored_polygon([at+Vector2(-16,-7)*scale_factor,at+Vector2(0,-14)*scale_factor,at+Vector2(16,-7)*scale_factor,at],Color("36689c"))
	c.draw_line(at+Vector2(12,-7)*scale_factor,at+Vector2(12,5)*scale_factor,GOLD,2*scale_factor,true)

func _draw():
	if who == 3:
		graduate(self,size/2,1.0)
		return
	if pin: draw_circle(size/2,13,Color("fff2cc"),true,-1,true)
	draw_gift(self,who,size/2,.67 if pin else 1.08)

static func pin_to(button: Button, id: int):
	var stamp = new()
	stamp.pin = true
	stamp.who = id
	stamp.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(stamp)
	stamp.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	stamp.size = Vector2(26,26)
	stamp.position = button.size-Vector2(29,29)

# On tall screens the water under the film has room for a wordless recap.
static func recap(c: CanvasItem, id: int, center: Vector2, z: float, t: float):
	var keys = [["roads","family"],["school","services"],["market","port"]][id]
	var half = Vector2(72*z,0)
	c.draw_line(center-half,center+half,INK,6*z,true)
	c.draw_line(center-half,center+half,GOLD,3*z,true)
	for j in 3:
		var at = center+half*(j-1)
		var pulse = sin(PI*clampf((t-.35*j)/.45,0,1))
		var scale_factor = z*(1+.14*pulse)
		c.draw_circle(at,23*scale_factor,INK,true,-1,true)
		c.draw_circle(at,21*scale_factor,Color("fff6df"),true,-1,true)
		if j == 2:
			draw_gift(c,id,at,scale_factor)
		elif keys[j] == "services":
			graduate(c,at,scale_factor)
		else:
			var tex = GameArt.get_icon(keys[j])
			var extent = tex.get_size()*(34*scale_factor/maxf(tex.get_width(),tex.get_height()))
			c.draw_texture_rect(tex,Rect2(at-extent/2,extent),false)
		if j < 2:
			var mid = at+half/2
			c.draw_polyline([mid-Vector2(4,6)*z,mid+Vector2(3,0)*z,mid+Vector2(-4,6)*z],INK,3*z,true)

static func card(game, parent, id: int):
	var s = game.session.state
	var turn = IslandPeople.achieved(s,id)
	var done = turn > 0
	var ready = IslandPeople.ready_for_dream(s,id)
	var box = game.panel(parent,Color("e0f1df") if done else Color("fff0cb"))
	box.name = "FamilyDream"
	box.add_child(game.label(GameText.format("Мечта сбылась · ход %d",[turn]) if done else "Моя мечта",16,game.GREEN if done else game.INK,true))
	var line = game.label(IslandPeople.RESULT[id] if done else IslandPeople.WISH[id],16,game.INK,true)
	line.name = "DreamLine"
	box.add_child(line)
	var strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation",0)
	box.add_child(strip)
	for i in 3:
		if i: strip.add_child(game.label("→",16,game.GREEN if done else game.MUTED))
		var tile = VBoxContainer.new()
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		strip.add_child(tile)
		var art
		if i == 2 or (id == 1 and i == 1):
			art = new()
			art.who = id if i == 2 else 3
			art.custom_minimum_size = Vector2(36,36)
			art.mouse_filter = MOUSE_FILTER_IGNORE
		else:
			art = ChapterPanel.icon([["roads","family"],["school","services"],["market","port"]][id][i],36)
		var lit = ready if i==0 else done
		art.size_flags_horizontal = SIZE_SHRINK_CENTER
		art.modulate.a = 1.0 if lit else .52
		tile.add_child(art)
		if lit:
			var tick = game.label("✓",15,game.GREEN)
			tick.mouse_filter = MOUSE_FILTER_IGNORE
			art.add_child(tick)
			tick.position = Vector2(36,0)
		var text = game.label(IslandPeople.STEPS[id][i],14,game.GREEN if lit else game.INK,true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(text)
	if done: return
	var hint = ""
	var action = ""
	if s.turn >= Simulation.turn_limit(s):
		hint = "Попробуем в другой партии!"
	elif not ready and id == 2:
		action = "Как открыть ярмарку?"
	elif not ready:
		var key = "roads" if id == 0 else "school"
		if IslandGoals.stage(game.session,key) in ["planned","building"]:
			hint = IslandGoals.status(game.session,key)
		elif id == 1 and not game.learning_available("school"):
			action = "Путь острова"
		else: action = "Дорога к рынку" if id == 0 else "Открыть городской колледж"
	elif s.security.war:
		hint = "Сначала нужен мир."
	elif id == 0:
		if s.regions[0].last_output.get("food",0) == 0: hint = "Нужен урожай на полях."
		elif game.world_map.market_can_act(): action = "Помочь семьям купить еду"
		else: hint = "Ждём урожай по новой дороге."
	elif id == 1:
		hint = "Ждём возвращения выпускников."
	elif s.report.get("services_sold",0) < s.report.get("service_need",0):
		hint = "Жителям не хватило услуг."
		action = "Места на ярмарке"
	else:
		hint = "Нужны гости и места для своих."
		action = "Места на ярмарке"
	if hint: box.add_child(game.label(hint,15,game.INK,true))
	if action:
		var go = game.button(action,open_step.bind(game,action))
		go.name = "DreamAction"
		go.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(go)

static func open_step(game, action: String):
	match action:
		"Как открыть ярмарку?": game.open_utility("goals")
		"Путь острова": game.open_utility("journey")
		"Дорога к рынку": game.open_goal("roads")
		"Открыть городской колледж":
			game.close_future()
			game.select_region(1)
			game.selected_project = "school"
			game.render()
		"Помочь семьям купить еду": game.open_utility("market")
		"Места на ярмарке":
			game.close_future()
			game.open_ferry()
