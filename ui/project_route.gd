extends Button

# Each route is a touch target inside the chart. The clock only moves artwork.
const J = preload("res://core/joint_projects.gd")
const INK = Color("204854")
const GOLD = Color("ffd361")
const STOP = Color("a33830")
const GREEN = Color("14614f")
const IVORY = Color("fff7dd")
var key: String
var phase: String
var clock = 0.0
var caption: String
var artwork: Texture2D
var just_resumed = false
var unfinished = false

static func returned(s):
	return not s.security.war and (not s.report.get("peaceful_quarter",true) or s.report.get("map_changes",[]).any(func(c): return c.get("id")=="decision:security:ceasefire"))

static func headline(s):
	if s.security.war: return "Война · общие проекты на паузе"
	if returned(s): return "Мир! Проекты снова в деле"
	return "Наши проекты"

func setup(game,id):
	key = id
	name = "Route_"+key
	var s = game.session.state
	just_resumed = returned(s)
	unfinished = s.joint[key]>0
	phase = "building" if unfinished else "open"
	if s.security.war: phase = "paused"
	var item = J.ITEMS[key]
	artwork = GameArt.get_icon(item.icon)
	caption = GameText.message(item.effect) if key!="college" else GameText.format("Навыки +%d",[mini(2,100-s.regions[1].education)])
	if phase=="building": caption = GameText.message("Строим · ещё ход")
	if phase=="paused":
		caption = GameText.message("Стройка ждёт" if s.joint[key] else {"bridge":"Нет доставки","grid":"Нет передачи","college":"Нет занятий","port":"Нет рейсов"}[key])
	accessibility_name = GameText.message(item.title)+" · "+caption
	flat = true
	for mode in ["normal","hover","pressed","hover_pressed"]:
		add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	custom_minimum_size = Vector2(0,84)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(func():
		game.joint_choice = key
		game.open_utility("joint"))
	clip_contents = true
	set_process(game.map_motion and phase!="paused")
	if not is_processing(): clock = 0.3 if phase=="paused" else 1.0

func _process(delta):
	clock = fmod(clock+delta,36.0)
	queue_redraw()

func panel(rect,color,radius=8):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func sprite(at,extent):
	var dims = artwork.get_size()
	dims *= minf(extent.x/dims.x,extent.y/dims.y)
	draw_texture_rect(artwork,Rect2(at-dims*.5,dims),false,Color("abbabd") if phase=="paused" else Color.WHITE)

func _draw():
	if not artwork or size.x<60: return
	var w = size.x
	var stopped = phase=="paused"
	var t = fmod(clock/7.2,1.0)
	var x = lerpf(21,w-21,0.5-0.5*cos(TAU*t))
	var sea = Color("a1bbc1") if stopped else Color("69cdd0")
	var light = Color("e6ffff")
	var color = STOP if stopped else (INK if phase=="building" else GREEN)
	panel(Rect2(0,0,w,84),color)
	panel(Rect2(2,2,w-4,59),Color("c9d3d5") if stopped else Color("c9f3f0"))
	draw_rect(Rect2(2,40,w-4,16),sea)
	for i in 4:
		var at = Vector2(6+i*(w-20)/4,49+i%2*4)
		draw_line(at,at+Vector2(10,0),light,2)
	if unfinished:
		sprite(Vector2(w*.33,35),Vector2(43,31))
		draw_line(Vector2(w*.6,48),Vector2(w*.6,21),INK,4)
		draw_line(Vector2(w*.54,22),Vector2(w*.86,22),Color("da8726"),5)
		var y = 35+sin(clock*TAU/3)*5
		draw_line(Vector2(w*.78,22),Vector2(w*.78,y),INK,2)
		draw_rect(Rect2(w*.78-7,y,14,9),Color("a36138"))
	else:
		match key:
			"bridge":
				for i in 4:
					draw_line(Vector2(w*(i+.5)/4,38),Vector2(w*(i+.5)/4,49),INK,5)
				draw_line(Vector2(2,39),Vector2(w-2,39),INK,8)
				draw_dashed_line(Vector2(2,38),Vector2(w-2,38),IVORY,2,6)
				sprite(Vector2(x,28),Vector2(36,22))
			"grid":
				sprite(Vector2(23,33),Vector2(40,30))
				draw_line(Vector2(36,25),Vector2(w-23,25),INK,3)
				if not stopped: draw_circle(Vector2(lerpf(36,w-23,t),25),5,GOLD)
				for i in 2:
					var house = Vector2(w-34+i*17,29+i*5)
					draw_rect(Rect2(house,Vector2(14,15)),INK)
					draw_colored_polygon([house+Vector2(-2,0),house+Vector2(7,-9),house+Vector2(16,0)],Color("bf5c39"))
					draw_rect(Rect2(house+Vector2(4,4),Vector2(6,7)),GOLD if not stopped else sea)
			"college":
				draw_rect(Rect2(2,39,w-4,15),Color("88a871"))
				sprite(Vector2(w-25,33),Vector2(42,30))
				for i in 3:
					var p = Vector2(lerpf(12,w-40,fmod(t+i*.25,1.0)),37+sin(clock*TAU*2+i)*1.5)
					draw_circle(p,5,[INK,Color("b65231"),Color("64467e")][i])
					draw_circle(p-Vector2(0,8),4,Color("b06b46"))
					draw_line(p-Vector2(5,12),p+Vector2(5,-12),INK,3)
			"port":
				draw_line(Vector2(w-30,39),Vector2(w-2,39),Color("875536"),6)
				for i in 2: draw_rect(Rect2(w-28+i*11,26,10,10),Color("ca742f") if i else GOLD)
				sprite(Vector2(lerpf(21,w-47,0.5-0.5*cos(TAU*t)),36+sin(clock*TAU)*1.6),Vector2(37,27))
	if stopped:
		draw_circle(Vector2(w*.5,33),14,STOP)
		for offset in [-5,2]: draw_rect(Rect2(w*.5+offset,26,4,14),Color.WHITE)
	elif just_resumed:
		for i in 3:
			var p = Vector2(w*.5+14*(i-1),26+cos(clock*TAU/2+i)*4)
			draw_line(p-Vector2(3,0),p+Vector2(3,0),GOLD,2)
			draw_line(p-Vector2(0,4),p+Vector2(0,4),GOLD,2)
	var font = get_theme_default_font()
	draw_string(font,Vector2(0,15),GameText.message(J.ITEMS[key].title),HORIZONTAL_ALIGNMENT_CENTER,w,14,INK)
	draw_string(font,Vector2(0,77),caption,HORIZONTAL_ALIGNMENT_CENTER,w,14,Color.WHITE)
