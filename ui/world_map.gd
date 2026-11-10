extends Control

signal region_selected(index: int)
const ISLAND = preload("res://art/atlas-island.png")
const ANCHORS = [Vector2(0.23,0.43),Vector2(0.76,0.43),Vector2(0.55,0.78)]
# Landmarks in illustration coordinates; open water has no action.
const DISTRICTS = [
	[Vector2(0.06,0.22),Vector2(0.18,0.10),Vector2(0.35,0.10),Vector2(0.45,0.34),Vector2(0.35,0.49),Vector2(0.15,0.54),Vector2(0.04,0.43)],
	[Vector2(0.48,0.27),Vector2(0.64,0.11),Vector2(0.82,0.11),Vector2(0.94,0.31),Vector2(0.88,0.46),Vector2(0.68,0.52),Vector2(0.49,0.44)],
	[Vector2(0.31,0.58),Vector2(0.49,0.49),Vector2(0.65,0.51),Vector2(0.77,0.62),Vector2(0.70,0.76),Vector2(0.50,0.86),Vector2(0.34,0.77)]]
const DARK = Color("233e47")
const PAPER = Color("fff4d8")
const GOLD = Color("ffc456")
const SPRITES = {"power":preload("res://art/map/plant.svg"),"school":preload("res://art/map/college.svg"),"repair":preload("res://art/map/repair.svg"),"work":preload("res://art/map/crane.svg")}
# Atlas coordinates stay attached to the same terrain at every aspect ratio.
const SITES = [
	{"power":Vector2(.42,.29),"school":Vector2(.34,.31),"repair":Vector2(.26,.32)},
	{"power":Vector2(.87,.31),"school":Vector2(.63,.30),"repair":Vector2(.71,.36)},
	{"power":Vector2(.40,.70),"school":Vector2(.55,.63),"repair":Vector2(.64,.70)}]
const ROADS = [
	[Vector2(.233,.345),Vector2(.286,.362),Vector2(.329,.38),Vector2(.338,.397),Vector2(.321,.428),Vector2(.319,.445),Vector2(.343,.456),Vector2(.372,.457),Vector2(.407,.45),Vector2(.446,.432),Vector2(.484,.405),Vector2(.546,.386)],
	[Vector2(.682,.366),Vector2(.737,.388),Vector2(.777,.402),Vector2(.828,.410),Vector2(.864,.40),Vector2(.895,.392)],
	[Vector2(.425,.457),Vector2(.431,.48),Vector2(.474,.51),Vector2(.49,.536),Vector2(.481,.554),Vector2(.447,.577),Vector2(.396,.595),Vector2(.355,.623),Vector2(.342,.663),Vector2(.343,.686),Vector2(.382,.726)]]
const LAMPS = [
	[Vector2(.295,.305),Vector2(.341,.231),Vector2(.391,.231)],
	[Vector2(.651,.289),Vector2(.677,.29),Vector2(.767,.224),Vector2(.783,.303),Vector2(.892,.334)],
	[Vector2(.471,.655),Vector2(.49,.66),Vector2(.574,.665),Vector2(.609,.662),Vector2(.705,.519)]]
var work: Dictionary = {}
var coach_region = -1
var coach_label = ""
var map_buttons: Array = []
var elapsed = 0.0
var frame_time = 0.0
var regions: Array = []
var selected = 0
var press_position = Vector2.ZERO
var tracking = false

func _ready() -> void:
	clip_contents = true
	custom_minimum_size.x = 240
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in range(regions.size()):
		var pin = Button.new()
		pin.flat = true
		pin.accessibility_name = regions[i].name
		pin.tooltip_text = "Открыть район: " + regions[i].name
		pin.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","hover_pressed"]: pin.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		pin.pressed.connect(func(): region_selected.emit(i))
		add_child(pin)
		map_buttons.append(pin)
	resized.connect(place_buttons)
	place_buttons()

func place_buttons() -> void:
	if size.x < 1 or size.y < 1: return
	for i in range(map_buttons.size()):
		var rect = badge(i,plate()).grow_individual(0,7,0,7)
		map_buttons[i].position = rect.position
		map_buttons[i].size = rect.size
	queue_redraw()

func set_regions(value: Array, selection: int, projects: Array, pending: Array) -> void:
	regions = value
	selected = selection
	work.clear()
	for p in projects: work[p.region] = {"key":p.key,"label":"Стройка · %d кв." % p.remaining,"planned":false}
	for c in pending:
		if c.type == "project": work[c.region] = {"key":c.project,"label":"В плане","planned":true}
	set_process(regions.any(func(r): return r.built.roads > 0 or r.extra_energy > 0))
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	elapsed += delta
	frame_time += delta
	if frame_time >= .10:
		frame_time = 0
		queue_redraw()

func plate() -> Rect2:
	var art = ISLAND.get_size()
	var fit = minf(size.x/art.x,size.y/art.y)
	var scale_factor = minf(maxf(size.x/art.x,size.y/art.y),fit * 1.18)
	return Rect2((size-art*scale_factor)*0.5,art*scale_factor)

func badge_text(i: int) -> String:
	var title = str(regions[i].name) if size.x > 490 else ["Поля","Город","Порт"][i]
	return title if not work.has(i) or size.x < 540 else "%s · %s" % [title,work[i].label]

func badge(i: int, map: Rect2) -> Rect2:
	var font = get_theme_default_font()
	var fs = 15 if size.x > 490 else 13
	var extent = Vector2(ceilf(font.get_string_size(badge_text(i),HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+20,30)
	var c = map.position + map.size * ANCHORS[i]
	return Rect2(Vector2(clampf(c.x-extent.x/2,1,size.x-extent.x-1),c.y-extent.y/2),extent)

func district_at(point: Vector2) -> int:
	if not Rect2(Vector2.ZERO,size).has_point(point): return -1
	var map = plate()
	if map.size.x <= 0 or map.size.y <= 0: return -1
	if coach_region >= 0 and callout_rect(map).has_point(point): return coach_region
	for i in range(regions.size()):
		if badge(i,map).grow_individual(0,7,0,7).has_point(point): return i
	var uv = (point-map.position)/map.size
	for i in range(regions.size()):
		if Geometry2D.is_point_in_polygon(uv,PackedVector2Array(DISTRICTS[i])): return i
	return -1

func callout_rect(map: Rect2) -> Rect2:
	var below = badge(coach_region,map)
	var width = ceilf(get_theme_default_font().get_string_size(coach_label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+18
	return Rect2(clampf(below.get_center().x-width/2,2,size.x-width-2),maxf(2,below.position.y-31),width,24)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if district_at(event.position) >= 0 else Control.CURSOR_ARROW
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT: return
	elif not event is InputEventScreenTouch: return
	if event.pressed:
		tracking = true
		press_position = event.position
	elif tracking:
		tracking = false
		var i = district_at(event.position)
		if i >= 0 and press_position.distance_to(event.position) <= 10 and not event.canceled:
			accept_event()
			region_selected.emit(i)

func _draw() -> void:
	var map = plate()
	draw_rect(Rect2(Vector2.ZERO,size),Color("24788a"))
	var src = ISLAND.get_size()
	if map.position.y > 1:
		draw_texture_rect_region(ISLAND,Rect2(map.position.x,0,map.size.x,map.position.y+1),Rect2(0,0,src.x,2))
		draw_texture_rect_region(ISLAND,Rect2(map.position.x,map.end.y-1,map.size.x,size.y-map.end.y+1),Rect2(0,src.y-2,src.x,2))
		if map.position.y > 42:
			var center = Vector2(size.x-35,map.position.y*.5)
			draw_circle(center,13,Color("316e73"),false,1,true)
			draw_colored_polygon(PackedVector2Array([center+Vector2(0,-17),center+Vector2(4,1),center+Vector2(-4,1)]),DARK)
			draw_colored_polygon(PackedVector2Array([center+Vector2(0,17),center+Vector2(4,1),center+Vector2(-4,1)]),PAPER)
			draw_string(get_theme_default_font(),Vector2(16,center.y+5),"КАРТА   /   03 РАЙОНА",HORIZONTAL_ALIGNMENT_LEFT,-1,12,DARK)
	draw_texture_rect(ISLAND,map,false)
	for i in range(regions.size()): draw_district(i,map)
	var font = get_theme_default_font()
	var fs = 15 if size.x > 490 else 13
	for i in range(regions.size()):
		var rect = badge(i,map)
		var active = i == selected
		var tag = StyleBoxFlat.new()
		tag.set_corner_radius_all(9)
		tag.set_border_width_all(2)
		tag.border_color = DARK if active else PAPER
		tag.bg_color = GOLD if active else DARK
		tag.shadow_color = Color(0.09,0.15,0.18,0.45)
		tag.shadow_size = 2
		tag.shadow_offset = Vector2(0,2)
		draw_style_box(tag,rect)
		var baseline = rect.position + Vector2(0,(rect.size.y-font.get_height(fs))/2 + font.get_ascent(fs))
		draw_string(font,baseline,badge_text(i),HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,fs,DARK if active else PAPER)
		if work.has(i) and size.x < 540:
			var subtitle = str(work[i].label)
			var sub_width = font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+8
			var sub = Rect2(rect.get_center().x-sub_width/2,rect.end.y,sub_width,19)
			draw_style_box(tag,sub)
			draw_string(font,sub.position+Vector2(0,14),subtitle,HORIZONTAL_ALIGNMENT_CENTER,sub_width,12,DARK if active else PAPER)
	if coach_region >= 0:
		var chip = callout_rect(map)
		var tail = Vector2(chip.get_center().x,chip.end.y)
		draw_colored_polygon(PackedVector2Array([tail+Vector2(-5,-1),tail+Vector2(5,-1),tail+Vector2(0,6)]),Color("216a55"))
		var style = StyleBoxFlat.new()
		style.bg_color = Color("216a55")
		style.border_color = PAPER
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		draw_style_box(style,chip)
		draw_string(font,chip.position+Vector2(0,17),coach_label,HORIZONTAL_ALIGNMENT_CENTER,chip.size.x,14,Color.WHITE)

func draw_district(i: int, map: Rect2) -> void:
	var r = regions[i]
	var route = PackedVector2Array()
	for uv in ROADS[i]: route.append(map.position + map.size*uv)
	var w = clampf(map.size.x*(.010+.0018*mini(3,r.built.roads)),3.5,17)
	if r.built.roads > 0:
		draw_polyline(route,Color("614f40"),w+2,true)
		draw_polyline(route,Color("bac0ad"),w,true)
		for k in range(1,route.size()):
			draw_dashed_line(route[k-1],route[k],Color("fff3bc"),maxf(1,w*.15),w*.7,true,true)
		var f = fmod(elapsed*.29+i,float(route.size()-1))
		var wagon = route[int(f)].lerp(route[int(f)+1],fmod(f,1.0))
		draw_circle(wagon,w*.52,DARK,true,-1,true)
		draw_circle(wagon,w*.33,GOLD,true,-1,true)
	for key in ["power","school","repair"]:
		if r.built[key] > 0:
			draw_building(SPRITES[key],SITES[i][key],map,Color.WHITE)
			if r.built[key] > 1:
				var pos = map.position+map.size*SITES[i][key]
				draw_circle(pos,12,DARK,true,-1,true)
				draw_string(get_theme_default_font(),pos+Vector2(-12,4),"×%d" % r.built[key],HORIZONTAL_ALIGNMENT_CENTER,24,11,PAPER)
	if r.extra_energy > 0:
		var radius = clampf(map.size.x*.008,3.2,10)
		for uv in LAMPS[i]:
			var pos = map.position + map.size*uv
			draw_circle(pos,radius*(1.3+.12*sin(elapsed*1.7)),Color(1,.71,.13,.30),true,-1,true)
			draw_circle(pos,radius*.68,Color("ffba42"),true,-1,true)
			draw_circle(pos,radius*.33,Color("fff7bd"),true,-1,true)
	if not work.has(i): return
	var job = work[i]
	var site = ROADS[i][ROADS[i].size()/2] if job.key == "roads" else SITES[i][job.key]
	if job.key == "roads":
		for k in range(1,route.size()): draw_dashed_line(route[k-1],route[k],Color("ffdc78"),maxf(2,w*.5),w,true,true)
	draw_building(SPRITES.work,site,map,Color(1,1,1,.57) if job.planned else Color.WHITE)

func draw_building(tex: Texture2D, site: Vector2, map: Rect2, tint: Color) -> void:
	var extent = clampf(map.size.x*.092,34,122)
	var feet = map.position + map.size*site
	draw_texture_rect(tex,Rect2(feet-Vector2(.5,.85)*extent,Vector2.ONE*extent),false,tint)
