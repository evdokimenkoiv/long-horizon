extends Control

signal finished
signal replay_started
signal help_requested

const STALL = preload("res://art/map/market-stall.png")
const FAMILY = preload("res://art/map/market-family.png")
const TRUCK = preload("res://art/map/harvest-truck.png")
const BOAT = preload("res://art/map/grain-boat.png")
const FOOD = preload("res://art/map/harvest.svg")
const INK = Color("173a40")
const GREEN = Color("14664f")
const AMBER = Color("925120")
const LENGTH = 3.4

var frame: Dictionary = {}
var previous: Dictionary = {}
var caption = ""
var token = ""
var time = LENGTH
var motion = true
var compact_scene = false
var action_caption = ""
var sea_delivery = false
var result_mode = false
var replay = Button.new()
var help = Button.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for b in [replay,help]:
		b.custom_minimum_size.y = 44
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size",14)
		add_child(b)
	replay.name = "StorySkip"
	replay.pressed.connect(func():
		if time < LENGTH: finish()
		else:
			time = 0.0
			replay_started.emit()
			set_process(true)
			place_buttons())
	help.name = "StoryHelp"
	help.pressed.connect(func(): help_requested.emit())
	resized.connect(place_buttons)
	set_process(false)

func present(report: Dictionary, title: String, key: String, actual: bool, baseline: Dictionary = {}) -> void:
	frame = TurnPresentation.food(report)
	result_mode = actual
	sea_delivery = report.get("imports",{}).get("food",0) > 0
	previous = TurnPresentation.food(baseline)
	caption = title
	if key != token:
		token = key
		time = 0.0 if actual and motion else LENGTH
	set_process(time < LENGTH)
	replay.visible = actual and motion
	help.visible = not action_caption.is_empty() or (actual and not frame.is_empty() and frame.reason != "fed")
	if not frame.is_empty():
		var wording = "%s. На рынке %d еды. Семьи купили %d из %d." if actual else "%s. На рынке %d еды. Семьи купят %d из %d."
		accessibility_name = GameText.format(wording,[title,frame.available,frame.bought,frame.need])
	place_buttons()
	queue_redraw()

func finish() -> void:
	time = LENGTH
	set_process(false)
	place_buttons()
	queue_redraw()
	finished.emit()

func _process(delta: float) -> void:
	time = minf(LENGTH,time+delta)
	queue_redraw()
	if time >= LENGTH: finish()

func place_buttons() -> void:
	if not is_node_ready(): return
	custom_minimum_size.y = (146 if compact_scene else 190) + (28 if help.visible else 0)
	replay.text = "Пропустить" if time < LENGTH else "Повторить"
	replay.size = replay.get_combined_minimum_size()
	replay.position = Vector2(maxf(0,size.x-replay.size.x-4),0)
	help.text = "Помочь с покупкой" if frame.get("reason") == "money" else "Пополнить прилавок"
	if action_caption: help.text = action_caption
	help.size = help.get_combined_minimum_size()
	help.position = Vector2(maxf(0,size.x-help.size.x-4),size.y-44)
	queue_redraw()

func text_at(value: String, area: Rect2, color: Color = INK, fs: int = 14) -> void:
	draw_string(get_theme_default_font(),area.position+Vector2(0,fs),tr(value),HORIZONTAL_ALIGNMENT_CENTER,area.size.x,fs,color)

func sprite(texture: Texture2D, area: Rect2, tint: Color = Color.WHITE) -> Rect2:
	var scale_factor = minf(area.size.x/texture.get_width(),area.size.y/texture.get_height())
	var extent = texture.get_size()*scale_factor
	var rect = Rect2(area.position+(area.size-extent)/2,extent)
	draw_texture_rect(texture,rect,false,tint)
	return rect

func meter(at: Vector2, width: float, fraction: float, old: float) -> void:
	var height = 8.0
	draw_style_box(surface(Color("d4dfd5"),4),Rect2(at,Vector2(width,height)))
	if fraction > 0: draw_style_box(surface(Color("417d59"),4),Rect2(at,Vector2(maxf(3,width*fraction),height)))
	if old >= 0 and not is_equal_approx(old,fraction):
		var x = at.x+clampf(old,0,1)*width
		draw_line(Vector2(x,at.y-3),Vector2(x,at.y+height+3),INK,2,true)

func surface(color: Color, radius: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style

func _draw() -> void:
	if frame.is_empty(): return
	draw_style_box(surface(Color("edf2e4"),14),Rect2(Vector2.ZERO,size))
	var title_width = size.x-(replay.size.x+12 if replay.visible else 8)
	text_at(caption,Rect2(6,8,title_width,23),INK,15)
	var y = 46.0 if replay.visible else (32.0 if compact_scene else 44.0)
	var bottom = size.y-(56 if help.visible or not compact_scene else 38)
	var picture_height = bottom-y-20
	var cell = size.x/3.0
	var centers = [cell*.5,cell*1.5,cell*2.5]
	var arrival = clampf(time/1.3,0,1)
	var shopping = clampf((time-1.5)/1.4,0,1)
	var old = previous.get("family_fill",frame.family_fill)
	var fill = lerpf(old,frame.family_fill,shopping) if time < LENGTH else frame.family_fill
	for i in range(2):
		var a = Vector2(centers[i]+cell*.31,y+picture_height*.5)
		var b = Vector2(centers[i+1]-cell*.31,y+picture_height*.5)
		draw_line(a,b,GREEN,3,true)
		draw_polyline(PackedVector2Array([b+Vector2(-5,-4),b,b+Vector2(-5,4)]),GREEN,2,true)
	var truck_rect = Rect2(5,y+10,cell-10,picture_height-4)
	if time < 1.3: truck_rect.position.x += sin(PI*arrival)*8
	sprite(BOAT if sea_delivery else TRUCK,truck_rect)
	var stall = sprite(STALL,Rect2(cell+8,y,cell-16,picture_height))
	if frame.market_fill > 0 and arrival >= .95:
		var goods = Rect2(stall.position+stall.size*Vector2(.20,.80-.29*frame.market_fill),stall.size*Vector2(.62,.29*frame.market_fill))
		sprite(FOOD,goods)
	var family = sprite(FAMILY,Rect2(cell*2+5,y-3,cell-10,picture_height+4))
	if fill > 0 and shopping > .4:
		var goods = Rect2(family.position+family.size*Vector2(.10,.51-.20*fill),family.size*Vector2(.30,.20*fill))
		sprite(FOOD,goods)
	if frame.reason == "money":
		var wallet = Rect2(cell*2+cell*.63,y+picture_height*.6,24,17)
		draw_style_box(surface(Color("ad704d"),4),wallet)
		draw_line(wallet.position+Vector2(5,6),wallet.end-Vector2(5,10),INK,2,true)
	text_at("Доставка",Rect2(0,bottom-22,cell,20))
	text_at("Рынок",Rect2(cell,bottom-22,cell,20))
	text_at("Покупки",Rect2(cell*2,bottom-22,cell,20))
	meter(Vector2(cell+12,bottom),cell-24,frame.market_fill,previous.get("market_fill",-1))
	meter(Vector2(cell*2+12,bottom),cell-24,fill,previous.get("family_fill",-1))
	var outcome = {"fed":"Еды хватило","food":"Мало еды","money":"Мало денег"}[frame.reason]
	if not previous.is_empty() and previous.bought != frame.bought:
		if result_mode: outcome = "Купили больше" if frame.bought > previous.bought else "Купили меньше"
		else: outcome = "Купят больше" if frame.bought > previous.bought else "Купят меньше"
	text_at(outcome,Rect2(5,size.y-29,size.x-(help.size.x+12 if help.visible else 10),24),GREEN if frame.reason == "fed" else AMBER)
