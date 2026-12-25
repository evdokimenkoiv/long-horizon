extends Button

# One interactive quay per proposal. Keep names and yields readable without motion.
const L = preload("res://core/leagues.gd")
const INK = Color("194854")
const GOLD = Color("ffd262")
const MILK = Color("fff5d8")
const ROOF = Color("df6343")
const LABELS = ["Амбар","Школа","Порт"]
const PEOPLE = ["Мира","Лена","Лев"]
const GOODS = ["Еда","Станки","Материалы"]
var site = 0
var delivered = false
var stopped = false
var funded = false
var phase = 0.45
var caption = ""

func setup(game,i,s):
	site = i
	var job = L.find(s.sea,i)
	name = "Quay_"+str(i)
	stopped = s.security.war or not job.active
	funded = job.has("funded")
	delivered = funded and job.funded<s.turn and s.report.get("league_cargo",{}).has(L.GOODS[i])
	caption = GameText.message(LABELS[i])
	if stopped: caption += " · "+GameText.message("Пауза")
	elif not funded: caption = GameText.message(PEOPLE[i])+" · "+GameText.message("Есть идея!")
	elif not delivered: caption += " · "+GameText.message("Построили!")
	accessibility_name = caption+" · "+GameText.message(L.SITES[i])
	flat = true
	for key in ["normal","hover","pressed","hover_pressed"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	pressed.connect(func():
		game.league_index = i
		game.open_utility("leagues"))
	set_process(delivered and not stopped and game.map_motion)

func _process(delta):
	phase = fmod(phase+delta*.22,1.0)
	queue_redraw()

func box(x,y,w,h,tint,r=4):
	var style = StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(r)
	draw_style_box(style,Rect2(x,y,w,h))

func building(p):
	var roof = Color("748e93") if stopped else [ROOF,Color("5271ae"),Color("20818b")][site]
	draw_set_transform(p)
	draw_circle(Vector2.ZERO,25,MILK)
	box(-22,8,44,10,Color("86b958"),5)
	box(-16,-5,32,17,Color("f3bb64"),2)
	draw_colored_polygon(PackedVector2Array([Vector2(-20,-4),Vector2(0,-18),Vector2(20,-4)]),roof)
	box(-5,0,10,12,INK,2)
	for d in [-1,1]:
		box(d*11-3,0,6,6,INK if stopped else MILK,1)
	if site==0:
		for n in 2: box(5+n*6,7,5,8,GOLD,1)
	elif site==1:
		draw_circle(Vector2(0,-9),4,MILK)
		draw_line(Vector2(0,-12),Vector2(0,-8),INK,1)
	else:
		box(-19,11,38,5,INK,2)
		draw_line(Vector2(9,-9),Vector2(9,-22),INK,2)
		box(9,-21,10,6,ROOF,1)
	draw_set_transform(Vector2.ZERO)

func _draw():
	box(3,1,size.x-6,64,Color("536877") if stopped else INK,12)
	if not funded:
		draw_texture_rect(PeopleArt.texture(site,true),Rect2(8,7,50,50),false)
	else: building(Vector2(33,32))
	var font = get_theme_default_font()
	draw_string(font,Vector2(63,23),caption,HORIZONTAL_ALIGNMENT_LEFT,size.x-86,15,MILK)
	draw_string(font,Vector2(size.x-22,39),"›",HORIZONTAL_ALIGNMENT_CENTER,16,22,MILK)
	if stopped:
		for x in [65,73]: box(x,33,5,15,GOLD,1)
	elif not funded:
		draw_string(font,Vector2(63,47),GameText.message(L.SITES[site]),HORIZONTAL_ALIGNMENT_LEFT,size.x-86,15,GOLD)
	elif not delivered:
		draw_string(font,Vector2(63,47),GameText.message("Ждём первый рейс"),HORIZONTAL_ALIGNMENT_LEFT,size.x-86,14,GOLD)
	else:
		var gain = GameText.message(GOODS[site])+" +"+str(L.BONUS[site])
		var width = font.get_string_size(gain,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var end = size.x-width-27
		draw_dashed_line(Vector2(65,44),Vector2(end,44),Color("8edbd7"),2,4)
		var x = lerpf(end-19,72,phase)
		draw_texture_rect(GameArt.get_icon("port"),Rect2(x-12,31+sin(phase*TAU*3),28,22),false)
		draw_string(font,Vector2(end,48),gain,HORIZONTAL_ALIGNMENT_LEFT,width+2,14,GOLD)
