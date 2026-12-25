extends Control

# One visual beat per settled turn. Never infer success from a queued action.
const INK = Color("18494c")
const PAPER = Color("fff7df")
const SITES = {"lab":Vector2(.51,.21),"bridges":Vector2(.56,.378),"workshop":Vector2(.74,.32),"greenhouse":Vector2(.16,.33)}
const GOLD = Color("ffc554")
const MACHINERY = preload("res://art/map/repair.svg")
const LENGTH = 2.45
var icon = preload("res://ui/cause_icon.gd").new()
var moment = {}
var elapsed = LENGTH
var frame = StyleBoxFlat.new()
var destination = Vector2.ZERO
var still = false

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(108,48)
	pivot_offset = size/2
	frame.bg_color = PAPER
	frame.border_color = INK
	frame.set_corner_radius_all(24)
	frame.set_border_width_all(2)
	frame.shadow_size = 3
	frame.shadow_offset = Vector2(0,2)
	add_child(icon)
	icon.size = Vector2(36,36)
	icon.position = Vector2(43,6)
	hide()
	set_process(false)

static func beat(who: int, kind: String, happy = true) -> Dictionary:
	return {"who":who,"kind":kind,"happy":happy}

static func choose(s: Dictionary, old_lamps: int, old_guests: int) -> Dictionary:
	var r = s.report
	var cues = r.get("map_changes",[])
	if r.has("relief"): return beat(0,"food")
	for item in cues:
		if item.id.begins_with("request:"): return beat(item.place,item.effect)
	for item in cues:
		if item.id.begins_with("decision:community:"): return beat(item.place,item.effect)
	for item in cues:
		if item.id.begins_with("neighbour:"): return beat(item.place,item.effect)
	if r.has("market_effect"):
		if r.market_effect.difference > 0: return beat(0,"food")
		if r.food_sold < r.food_need:
			return beat(0,"money" if r.food_affordable < r.food_available else "food",false)
		if r.market_effect.difference < 0: return beat(0,"food",false)
	for item in cues:
		if item.id == "chapter:2" and item.tone > 0:
			var choice = s.chapter.outcomes[2].choice
			if SITES.has(choice): return beat(2 if choice == "bridges" else item.place,choice)
	if s.has("turn"):
		var dream = IslandPeople.news_dream(s)
		if dream >= 0: return beat(dream,"dream")
	if r.get("graduate_return",false): return beat(1,"food")
	for item in cues:
		if item.id.begins_with("completed:"): return beat(item.place,item.effect)
	if not s.has("prosperity_turn") and old_lamps > s.get("stable_quarters",0):
		if not r.peaceful_quarter: return beat(2,"shield",false)
		if r.food_sold < r.food_need: return beat(0,"money" if r.food_affordable < r.food_available else "food",false)
		return beat(1,"money",false)
	if r.get("ferry_open",false) and r.exports.services > 0 and old_guests == 0: return beat(2,"family")
	for item in cues:
		if item.id.begins_with("person:"): return beat(item.place,item.effect)
	return {}

func start(result: Dictionary, reduced: bool):
	moment = result
	elapsed = 0.0
	still = reduced
	hide()
	set_process(false)
	if moment.is_empty(): return
	icon.visible = moment.kind != "dream" and not SITES.has(moment.kind)
	icon.kind = moment.kind
	icon.tint = Color("df9732") if moment.happy else Color("c96543")
	icon.queue_redraw()
	set_process(true)

func place(map: Rect2, blocked: Array, allowed: bool):
	hide()
	if not allowed or moment.is_empty() or elapsed >= LENGTH: return
	var bounds = get_parent().size
	var origin = map.position+map.size*[Vector2(.23,.32),Vector2(.76,.27),Vector2(.43,.78)][moment.who]
	var x = clampf(origin.x,62,bounds.x-62)
	for y in ([bounds.y-34,34] if moment.who == 2 else [34,bounds.y-34]):
		for center in [x,bounds.x/2,62,bounds.x-62]:
			var box = Rect2(Vector2(center,y)-size/2,size)
			if not Rect2(Vector2.ZERO,bounds).encloses(box.grow(6)): continue
			if blocked.any(func(b): return b.intersects(box.grow(6))): continue
			destination = box.position
			show()
			animate()
			return

func _process(delta):
	elapsed += delta
	if elapsed >= LENGTH:
		hide()
		set_process(false)
	elif visible: animate()

func animate():
	var lift = 1.0 if still else smoothstep(0,.32,elapsed)
	position = destination
	scale = Vector2.ONE*(.78+.22*lift)
	modulate.a = 1.0 if still else lift*(1-smoothstep(LENGTH-.32,LENGTH,elapsed))
	queue_redraw()

func _draw():
	if moment.is_empty(): return
	var pulse = 0.0 if still else sin(elapsed*TAU*1.6)
	draw_style_box(frame,Rect2(Vector2.ZERO,size))
	draw_texture_rect(PeopleArt.texture(moment.who,true),Rect2(5,5,38,38),false)
	if moment.kind == "dream":
		preload("res://ui/family_dream.gd").draw_gift(self,moment.who,Vector2(60,24),1.0+.06*pulse)
	if SITES.has(moment.kind):
		var center = Vector2(60,28 if moment.kind in ["greenhouse","lab"] else 24)
		paint(self,moment.kind,center,1.0,true)
	var c = Vector2(91,24-pulse*2)
	if moment.happy:
		var red = Color("e54849")
		for dx in [-5,5]: draw_circle(c+Vector2(dx,-3),6,red,true,-1,true)
		draw_colored_polygon([c+Vector2(-10,0),c+Vector2(10,0),c+Vector2(0,11)],red)
		draw_circle(c-Vector2(6,5),2,PAPER,true,-1,true)
	else:
		draw_circle(c,12,Color("ffbf59"),true,-1,true)
		for dx in [-4,4]: draw_circle(c+Vector2(dx,-3),1.7,INK,true,-1,true)
		draw_arc(c+Vector2(0,7),5,PI,TAU,12,INK,2,true)


static func paint(canvas: CanvasItem, landmark: String, center: Vector2, zoom: float, badge = false):
	canvas.draw_set_transform(center,-.32 if landmark == "bridges" else 0.0,Vector2.ONE*zoom)
	match landmark:
		"lab":
			var glass = PackedVector2Array([Vector2(-4,-10),Vector2(-4,-4),Vector2(-11,9),Vector2(11,9),Vector2(4,-4),Vector2(4,-10),Vector2(-4,-10)])
			canvas.draw_colored_polygon(glass,PAPER)
			canvas.draw_colored_polygon([Vector2(-5,0),Vector2(5,0),Vector2(10,9),Vector2(-10,9)],Color("22bfd1"))
			canvas.draw_polyline(glass,INK,2,true)
			canvas.draw_line(Vector2(-6,-10),Vector2(6,-10),INK,3,true)
			for point in [Vector2(2,3),Vector2(-3,6),Vector2(1,-14),Vector2(-4,-19)]:
				canvas.draw_circle(point,2,Color("22bfd1") if badge and point.y < 0 else PAPER,true,-1,true)
		"bridges":
			if badge:
				canvas.draw_rect(Rect2(-15,-6,30,12),Color("d9b677"))
				canvas.draw_line(Vector2(-14,0),Vector2(14,0),PAPER,2,true)
			for y in [-7,6]:
				canvas.draw_line(Vector2(-15,y),Vector2(15,y),INK,4,true)
				canvas.draw_line(Vector2(-15,y),Vector2(15,y),GOLD,2,true)
				for x in [-15,-5,5,15]:
					canvas.draw_line(Vector2(x,y-3),Vector2(x,y+3),INK,2,true)
		"workshop":
			canvas.draw_circle(Vector2.ZERO,11,PAPER,true,-1,true)
			canvas.draw_texture_rect(MACHINERY,Rect2(-10,-10,20,20),false)
		"greenhouse":
			if badge:
				var glass = PackedVector2Array([Vector2(-13,2),Vector2(-13,-8),Vector2(0,-18),Vector2(13,-8),Vector2(13,2),Vector2(-13,2)])
				canvas.draw_colored_polygon(glass,Color("abe0ca"))
				canvas.draw_polyline(glass,INK,2,true)
			for x in [-5,5]:
				canvas.draw_circle(Vector2(x,-5),4,Color("418347"),true,-1,true)
				canvas.draw_circle(Vector2(x,-4),2.6,Color("f45134"),true,-1,true)
	canvas.draw_set_transform(Vector2.ZERO)
