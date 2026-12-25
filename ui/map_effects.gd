extends Control

signal pressed
const Icon = preload("res://ui/cause_icon.gd")
const INK = Color("233e47")
const PAPER = Color("fff4d8")
var items: Array = []
var index = 0
var token = ""
var conditions: Array = []
var regions: Array = []
var button = Button.new()
var left = Icon.new()
var right = Icon.new()
var arrow = Label.new()
var counter = Label.new()
var age = 2.0
var motion = true

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.name = "MapChangeButton"
	button.custom_minimum_size = Vector2(106,44)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style = StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal",style)
	button.pressed.connect(func(): pressed.emit())
	add_child(button)
	for child in [left,right,arrow,counter]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(child)
	left.position = Vector2(4,6); left.size = Vector2(32,32)
	right.position = Vector2(51,6); right.size = Vector2(32,32)
	arrow.position = Vector2(35,10); arrow.text = "→"
	counter.position = Vector2(83,10)
	for label in [arrow,counter]:
		label.add_theme_font_size_override("font_size",14)
		label.add_theme_color_override("font_color",INK)
	refresh()

func current() -> Dictionary:
	return {} if items.is_empty() else items[index]

func update(s: Dictionary, pending: Array):
	var next = "%d:%d" % [s.seed,s.turn]
	items = MapChanges.on_map(s)
	regions = s.regions
	conditions = s.report.get("map_conditions",s.shocks)
	if next != token:
		token = next
		index = 0
		age = 0.0
	index = mini(index,maxi(0,items.size()-1))
	for item in items:
		if item.get("choice",false): item.planned = pending.any(func(c): return c.type == "event")
	refresh()

func next_item(delta: int):
	if items.is_empty(): return
	index = posmod(index+delta,items.size())
	age = 0.0
	refresh()

func refresh():
	button.visible = not items.is_empty()
	if items.is_empty(): return
	var item = current()
	left.kind = item.cause; right.kind = item.effect
	left.tint = Color("267b79")
	right.tint = [Color("a74635"),Color("97600e"),Color("17694e")][item.tone+1]
	left.queue_redraw(); right.queue_redraw()
	counter.text = "?" if item.get("choice",false) else "›"
	arrow.text = "×" if item.motion == "stop" else "→"
	button.accessibility_name = GameText.format("На карте: %s. Посмотреть причину и результат",item.title)
	button.tooltip_text = GameText.message(item.title)
	set_process(motion and age < 2.0)
	queue_redraw()

func place(blocked: Array):
	if not is_node_ready(): return
	button.size = Vector2(110,44)
	var positions = [Vector2(4,size.y-48),Vector2(4,4),Vector2(size.x-114,size.y-48),Vector2(size.x-114,4),Vector2(4,size.y*.5-22)]
	for point in positions:
		button.position = point.clamp(Vector2(2,2),(size-button.size-Vector2(2,2)).max(Vector2(2,2)))
		if not blocked.any(func(rect): return rect.grow(2).intersects(button.get_rect())): break
	queue_redraw()

func _process(delta: float):
	if not is_visible_in_tree(): return
	age = minf(2.0,age+delta)
	queue_redraw()
	if age >= 2.0: set_process(false)

func _draw():
	if not is_node_ready() or not is_instance_valid(get_parent()): return
	var map: Rect2 = get_parent().plate()
	for condition in conditions:
		if condition.factor >= 100: continue
		var position = map.position+map.size*[Vector2(.25,.35),Vector2(.76,.28),Vector2(.45,.78)][MapChanges.SHOCKS[condition.kind][0]]
		match condition.kind:
			"food":
				for i in 5:
					var stem = position+Vector2((i-2)*7,3*(i%2))
					draw_polyline(PackedVector2Array([stem,stem+Vector2(0,-9),stem+Vector2(5,-7)]),Color("986a38"),2,true)
			"energy":
				for i in 4: draw_circle(position+Vector2(i*7,2*(i%2)),3,Color("50656a"),true,-1,true)
			"imports":
				draw_line(position-Vector2(14,0),position+Vector2(14,0),Color("a74635"),4,true)
				for x in [-16,16]: draw_line(position+Vector2(x,-8),position+Vector2(x,8),PAPER,3,true)
			"services":
				draw_circle(position,10,Color("a74635"),true,-1,true)
				draw_line(position-Vector2(5,0),position+Vector2(5,0),PAPER,3,true)
				draw_line(position-Vector2(0,5),position+Vector2(0,5),PAPER,3,true)
			"materials":
				for y in [-4,3,10]:
					var wave = PackedVector2Array()
					for x in 7: wave.append(position+Vector2((x-3)*6,y+sin(x*PI*.5)*3))
					draw_polyline(wave,Color("5dc5cf"),3,true)
	for r in regions:
		if r.condition >= 50: continue
		var p = map.position+map.size*[Vector2(.37,.45),Vector2(.77,.40),Vector2(.44,.58)][r.id]
		draw_polyline(PackedVector2Array([p+Vector2(-9,-4),p+Vector2(-3,2),p+Vector2(2,-2),p+Vector2(7,5)]),Color("704f38"),2,true)
	if items.is_empty() or not button.visible: return
	var item = current()
	var site = map.position+map.size*[Vector2(.27,.34),Vector2(.75,.31),Vector2(.43,.78)][item.place]
	var tint = [Color("a74635"),Color("97600e"),Color("17694e")][item.tone+1]
	var edge = site.clamp(button.position,button.position+button.size)
	draw_dashed_line(edge,site,INK,1.5,5,true,true)
	draw_circle(site,10+(sin(age*PI)*2 if motion and age < 2 else 0),PAPER,true,-1,true)
	draw_circle(site,7,tint,true,-1,true)
	if item.get("choice",false):
		draw_string(get_theme_default_font(),site+Vector2(-4,5),"?",HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER)
	elif item.motion == "alert":
		draw_line(site-Vector2(0,4),site+Vector2(0,1),PAPER,2,true)
		draw_circle(site+Vector2(0,4),1,PAPER,true,-1,true)
	else:
		draw_polyline(PackedVector2Array([site+Vector2(-4,0),site+Vector2(-1,3),site+Vector2(4,-3)]),PAPER,2,true)
