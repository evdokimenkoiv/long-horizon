extends Control

signal region_selected(index: int)
signal venture_pressed(key: String)
var venture_pins = []
signal market_pressed
signal ship_pressed
signal neighbour_pressed(id: String)
signal ferry_pressed
signal road_confirmed
signal harvest_pressed
signal sign_pressed
signal change_pressed
signal resident_pressed(index: int)
var resident_names = IslandPeople.NAMES.duplicate()
var resident_button = Button.new()
const Street = preload("res://ui/island_street.gd")
var life = {}
var community = {}
var street_time = 0.0
var read_only = false
var resident_request: Dictionary = {}
var thanked_by = -1
var news = -1
var outreach = {}
var relief = {}
var partner_routes: Array = []
var partner_pins = [Button.new(),Button.new()]
var relation_changes = {}
var proposals = [false,false]
var trade_active = [false,false]
var neighbour_eta = [-1,-1]
var partner_steps = [0,0]
var partner_new = [false,false]
var show_partners = false
var request_mark = Label.new()
var outgoing_equipment = 0
var reaction = preload("res://ui/island_reaction.gd").new()
var landmark = ""
var returning = false
var new_lamp = false
var practice_workshop = false
var changes = preload("res://ui/map_effects.gd").new()
var incoming = {"food":0,"fuel":0,"equipment":0}
var outgoing = 0
var outgoing_food = 0
const ISLAND = preload("res://art/atlas-island.png")
const WATER = preload("res://ui/map_water.gdshader")
const ANCHORS = [Vector2(0.22,0.55),Vector2(0.80,0.50),Vector2(0.55,0.82)]
# Landmarks in illustration coordinates; open water has no action.
const DISTRICTS = [
	[Vector2(0.06,0.22),Vector2(0.18,0.10),Vector2(0.35,0.10),Vector2(0.45,0.34),Vector2(0.35,0.49),Vector2(0.15,0.54),Vector2(0.04,0.43)],
	[Vector2(0.48,0.27),Vector2(0.64,0.11),Vector2(0.82,0.11),Vector2(0.94,0.31),Vector2(0.88,0.46),Vector2(0.68,0.52),Vector2(0.49,0.44)],
	[Vector2(0.31,0.58),Vector2(0.49,0.49),Vector2(0.65,0.51),Vector2(0.77,0.62),Vector2(0.70,0.76),Vector2(0.50,0.86),Vector2(0.34,0.77)]]
const DARK = Color("233e47")
const PAPER = Color("fff4d8")
const GOLD = Color("ffc456")
const TRUCK = preload("res://art/map/harvest-truck.png")
const HARVEST_TRUCK = preload("res://art/map/harvest-truck.png")
const GRAIN_BOAT = preload("res://art/map/grain-boat.png")
const MARKET = preload("res://art/map/market-stall.png")
const FAMILY = preload("res://art/map/market-family.png")
const MACHINERY = preload("res://art/map/repair.svg")
const HARVEST = preload("res://art/map/harvest.svg")
const ARRIVAL = 2.0
const UNLOAD_TIME = 0.38
const SHOP_TIME = 1.55
const SPRITES = GameArt.SOURCES
# Atlas coordinates stay attached to the same terrain at every aspect ratio.
const SITES = [
	{"power":Vector2(.42,.29),"school":Vector2(.34,.31),"repair":Vector2(.26,.32)},
	{"power":Vector2(.87,.31),"school":Vector2(.63,.30),"repair":Vector2(.71,.36)},
	{"power":Vector2(.40,.70),"school":Vector2(.55,.63),"repair":Vector2(.64,.70)}]
const ROADS = [
	[Vector2(.233,.345),Vector2(.286,.362),Vector2(.329,.38),Vector2(.338,.397),Vector2(.321,.428),Vector2(.319,.445),Vector2(.343,.456),Vector2(.372,.457),Vector2(.407,.45),Vector2(.446,.432),Vector2(.484,.405),Vector2(.546,.386),Vector2(.574,.365),Vector2(.609,.351),Vector2(.642,.356),Vector2(.667,.351)],
	[Vector2(.682,.366),Vector2(.737,.388),Vector2(.777,.402),Vector2(.828,.410),Vector2(.864,.40),Vector2(.895,.392)],
	[Vector2(.425,.457),Vector2(.431,.48),Vector2(.474,.51),Vector2(.49,.536),Vector2(.481,.554),Vector2(.447,.577),Vector2(.396,.595),Vector2(.355,.623),Vector2(.342,.663),Vector2(.343,.686),Vector2(.382,.726)]]
# Window centres on the façades, in the original 1536 × 1024 illustration.
const WINDOWS = [
	[Vector2(457,310),Vector2(524,237),Vector2(575,242),Vector2(603,237)],
	[Vector2(895,261),Vector2(915,261),Vector2(982,192),Vector2(1009,212),Vector2(971,295),Vector2(1001,295),Vector2(1040,295),Vector2(1167,225)],
	[Vector2(725,673),Vector2(753,673),Vector2(877,682),Vector2(903,682),Vector2(931,682)]]
var work: Dictionary = {}
var coach_region = -1
var coach_label = ""
var map_buttons: Array = []
var road_age: Dictionary = {}
var light_age: Dictionary = {}
var market: Dictionary = {}
var market_button = Button.new()
var scene_button = Button.new()
var ship_button = Button.new()
var ferry_button = Button.new()
var fair_open = false
var ferry_guests = 0
var ship_offer = false
var ship_return = false
var fair_stage = 0
var fair_lamps = 0
var fair_ready = false
var route_target = Button.new()
var harvest_button = Button.new()
var sign_button = Button.new()
var sign_info = {}
var flicker_time = 4.0
var show_harvest = false
var road_preview = false
var preview_fast = false
var preview_cargo = false
var preview_basket = -1.0
var atlas_material = ShaderMaterial.new()
var market_note = ""
var study_left = 0
var greenhouses = 0
var market_pending = ""
var market_turn = -1
var pact_cargo = -1
var ship_age = 0.0
var market_seed = 0
var reason_card: PanelContainer
var reason_effect: Dictionary = {}
var frame_time = 0.0
var regions: Array = []
var selected = 0
var press_position = Vector2.ZERO
var tracking = false
var story_busy = false
var story_expanded = false

func _init():
	for i in Simulation.Ideas.Ventures.IDS.size():
		var marker = preload("res://ui/venture_pin.gd").new()
		marker.index = i
		var key = Simulation.Ideas.Ventures.IDS[i]
		marker.name = "Enterprise_"+key
		marker.pressed.connect(func(): venture_pressed.emit(key))
		venture_pins.append(marker)

func _ready() -> void:
	clip_contents = true
	custom_minimum_size.x = 240
	mouse_filter = Control.MOUSE_FILTER_IGNORE if read_only else Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas_material.shader = WATER
	atlas_material.set_shader_parameter("island",ISLAND)
	var atlas = ColorRect.new()
	atlas.material = atlas_material
	atlas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atlas.show_behind_parent = true
	add_child(atlas)
	atlas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(regions.size()):
		var pin = Button.new()
		pin.flat = true
		pin.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","hover_pressed"]: pin.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		pin.pressed.connect(func(): region_selected.emit(i))
		add_child(pin)
		map_buttons.append(pin)
	market_button.flat = true
	market_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed"]: market_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	market_button.pressed.connect(func(): market_pressed.emit())
	add_child(market_button)
	for i in 2:
		var id = NeighbourDeals.PARTNERS[i]
		var pin = partner_pins[i]
		pin.name = "Visit_"+id
		pin.pressed.connect(func(): neighbour_pressed.emit(id))
	for target in [scene_button,ship_button,ferry_button]+partner_pins:
		target.flat = true
		target.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","hover_pressed"]: target.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		add_child(target)
	scene_button.pressed.connect(func(): market_pressed.emit())
	ship_button.pressed.connect(func(): ship_pressed.emit())
	ferry_button.pressed.connect(func(): ferry_pressed.emit())
	update_accessible_names()
	route_target.text = "+ Рынок"
	route_target.custom_minimum_size = Vector2(78,44)
	route_target.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	route_target.pressed.connect(func(): road_confirmed.emit())
	add_child(route_target)
	harvest_button.text = "Урожай созрел  ›"
	harvest_button.custom_minimum_size = Vector2(0,44)
	harvest_button.add_theme_font_size_override("font_size",14)
	harvest_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var harvest_tag = StyleBoxFlat.new()
	harvest_tag.bg_color = Color("fff1c8")
	harvest_tag.border_color = Color("86643c")
	harvest_tag.set_border_width_all(1)
	harvest_tag.set_corner_radius_all(15)
	harvest_tag.content_margin_left = 12
	harvest_tag.content_margin_right = 12
	harvest_tag.shadow_size = 2
	harvest_tag.shadow_offset = Vector2(0,2)
	harvest_button.add_theme_stylebox_override("normal",harvest_tag)
	harvest_button.pressed.connect(func(): harvest_pressed.emit())
	add_child(harvest_button)
	sign_button.custom_minimum_size.y = 44
	sign_button.add_theme_font_size_override("font_size",14)
	sign_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	sign_button.add_theme_stylebox_override("normal",harvest_tag)
	sign_button.pressed.connect(func(): sign_pressed.emit())
	add_child(sign_button)
	add_child(changes)
	add_child(reaction)
	resident_button.name = "ResidentPortrait"
	resident_button.expand_icon = true
	resident_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resident_button.custom_minimum_size = Vector2(48,48)
	resident_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	resident_button.pressed.connect(func(): resident_pressed.emit(portrait_owner()))
	add_child(resident_button)
	request_mark.draw.connect(func():
		if news < 0: return
		var red = Color("ae3333")
		request_mark.draw_circle(Vector2(6,8),3.7,red,true,-1,true)
		request_mark.draw_circle(Vector2(12,8),3.7,red,true,-1,true)
		request_mark.draw_colored_polygon([Vector2(3,10),Vector2(15,10),Vector2(9,16)],red))
	request_mark.text = "!"
	request_mark.position = Vector2(33,0)
	request_mark.size = Vector2(18,20)
	request_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request_mark.add_theme_color_override("font_color",DARK)
	request_mark.add_theme_font_size_override("font_size",16)
	var request_badge = StyleBoxFlat.new()
	request_badge.bg_color = GOLD
	request_badge.set_corner_radius_all(10)
	request_mark.add_theme_stylebox_override("normal",request_badge)
	request_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resident_button.add_child(request_mark)
	changes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	changes.pressed.connect(func(): change_pressed.emit())
	for marker in venture_pins:
		add_child(marker)
	resized.connect(place_buttons)
	place_buttons()

func update_accessible_names() -> void:
	ship_button.accessibility_name = tr("Корабль соседа. Рассмотреть предложение")
	ferry_button.accessibility_name = tr("Пассажирский паром. Выбрать места на ярмарке")
	ferry_button.tooltip_text = tr("Паром на ярмарку")
	route_target.accessibility_name = tr("Добавить дорогу от полей до рынка в план")
	harvest_button.accessibility_name = tr("Урожай созрел. Выбрать дорогу к рынку")

func _notification(what: int) -> void:
	if what == Control.NOTIFICATION_SCROLL_BEGIN: tracking = false
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		update_accessible_names()
		place_buttons()

func set_road_outlook(effect: Dictionary, fast: bool) -> void:
	preview_fast = fast
	preview_cargo = effect.get("early_cargo",false)
	preview_basket = -1.0
	if not effect.has("error"):
		preview_basket = float(effect.early_basket if fast else effect.ordinary_basket)/maxi(1,effect.food_need)

func place_buttons() -> void:
	if size.x < 1 or size.y < 1: return
	var side_width = outlook_side_width()
	var map = plate()
	atlas_material.set_shader_parameter("atlas_rect", Vector4(map.position.x/size.x,map.position.y/size.y,map.size.x/size.x,map.size.y/size.y))
	atlas_material.set_shader_parameter("view_size",size)
	for i in range(map_buttons.size()):
		map_buttons[i].accessibility_name = tr(regions[i].name)
		map_buttons[i].tooltip_text = tr("Открыть район: ") + tr(regions[i].name)
		var rect = badge(i,plate()).grow_individual(0,7,0,7)
		map_buttons[i].position = rect.position
		map_buttons[i].size = rect.size
	place_market_button()
	ship_button.visible = ship_offer or (show_partners and not road_preview and not story_busy)
	ship_button.accessibility_name = tr("Корабль соседа. Рассмотреть предложение" if ship_offer else "Торговые соседи")
	ship_button.position = ship_berth(map)-Vector2(23,26)
	ship_button.size = Vector2(46,46)
	for i in 2:
		var pin = partner_pins[i]
		pin.visible = show_partners and not road_preview
		pin.size = Vector2(44,44)
		pin.position = partner_center(map,i)-pin.size/2
		pin.accessibility_name = tr(NeighbourDeals.NAMES[NeighbourDeals.PARTNERS[i]])+" · "+GameText.message(preload("res://ui/neighbour_outlook.gd").status(neighbour_eta[i]))
		if proposals[i]: pin.accessibility_name += " · "+GameText.message("Новый заказ")
		var delta = relation_changes.get(NeighbourDeals.PARTNERS[i],0)
		if delta: pin.accessibility_name += " · "+GameText.message("Отношения")+" %+d" % delta
		pin.tooltip_text = pin.accessibility_name
	place_ferry_button(map)
	place_sign_button(map)
	harvest_button.visible = show_harvest
	if show_harvest:
		var farm = map.position + map.size*ROADS[0][0]
		harvest_button.size = harvest_button.get_combined_minimum_size()
		var extent = harvest_button.size
		var pos = Vector2(farm.x-extent.x/2,farm.y-extent.y-map.size.y*.24)
		if map.position.x > extent.x+14:
			pos = Vector2(map.position.x-extent.x-6,farm.y-extent.y*.5)
		harvest_button.position = pos.clamp(Vector2(5,5),(size-extent-Vector2(5,5)).max(Vector2(5,5)))
	route_target.visible = road_preview
	if road_preview:
		var top_margin = 4.0
		var tip = stall_rect(map)
		route_target.size = route_target.get_combined_minimum_size()
		var left = tip.get_center().x-route_target.size.x/2
		route_target.position.x = clampf(left,side_width,maxf(side_width,size.x-route_target.size.x))
		route_target.position.y = maxf(top_margin,tip.position.y-route_target.size.y+3)
	place_reason()
	changes.visible = not road_preview and not story_busy and not is_instance_valid(reason_card)
	var blocked = []
	for pin in map_buttons+partner_pins+[market_button,scene_button,ship_button,ferry_button,harvest_button,sign_button]:
		if pin.visible: blocked.append(pin.get_rect())
	resident_button.visible = not road_preview and not story_busy and not is_instance_valid(reason_card)
	var resident = portrait_owner()
	resident_button.icon = PeopleArt.texture(resident,true)
	resident_button.accessibility_name = GameText.message(ResidentRequests.TITLES[resident] if not resident_request.is_empty() else resident_names[resident])
	if news >= 0: resident_button.accessibility_name += " · " + GameText.message("Семейные новости")
	if thanked_by >= 0: resident_button.accessibility_name += " · " + tr("Спасибо за помощь!")
	resident_button.tooltip_text = resident_button.accessibility_name
	request_mark.visible = not resident_request.is_empty() or thanked_by >= 0 or news >= 0
	request_mark.text = "✓" if thanked_by >= 0 else ("…" if resident_request.get("accepted",false) else "!")
	if news >= 0: request_mark.text = ""
	resident_button.size = Vector2(48,48)
	if resident_button.visible:
		resident_button.hide()
		var spots = [Vector2(6,6),Vector2(size.x-54,size.y-54),Vector2(size.x-54,6),Vector2(6,size.y-54)]
		# On compact maps the neighbour controls may occupy both top corners.
		for x in range(52,int(size.x)-51,8):
			spots.append(Vector2(x,5))
			spots.append(Vector2(x,size.y-53))
		for spot in spots:
			var rect = Rect2(spot,Vector2(48,48))
			if blocked.any(func(other): return rect.grow(3).intersects(other)): continue
			resident_button.position = spot
			resident_button.show()
			blocked.append(rect)
			break
	changes.place(blocked)
	if changes.visible and changes.button.visible: blocked.append(changes.button.get_rect())
	if not story_expanded and not market.is_empty(): blocked.append(market_bubble(map))
	if coach_region >= 0: blocked.append(callout_rect(map))
	if fair_open: blocked.append(Rect2(map.position+map.size*Vector2(.86,.80)-ferry_button.size/2,ferry_button.size).merge(ferry_button.get_rect()))
	for marker in venture_pins:
		marker.place(map,size,blocked,not read_only and not road_preview and not is_instance_valid(reason_card))
	reaction.place(map,blocked,not read_only and not road_preview and not is_instance_valid(reason_card))
	if read_only:
		for pin in map_buttons+partner_pins+[market_button,scene_button,ship_button,ferry_button,harvest_button,sign_button,resident_button,route_target]:
			pin.hide(); pin.focus_mode = Control.FOCUS_NONE
		changes.hide()
	queue_redraw()

func place_reason() -> void:
	if not is_instance_valid(reason_card): return
	var half = minf(180,(size.x-8)/2)
	reason_card.offset_left = -half
	reason_card.offset_right = half

func close_reason() -> void:
	if is_instance_valid(reason_card):
		remove_child(reason_card)
		reason_card.queue_free()
		reason_card = null
	reason_effect = {}

func show_reason(card: PanelContainer, effect: Dictionary) -> void:
	close_reason()
	reason_card = card
	reason_effect = effect
	add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_top = -5
	card.offset_bottom = -5
	place_reason()

func place_market_button() -> void:
	market_button.visible = not story_expanded and market_can_act() and (not market.crop or road_age.get(0,0.0) >= ARRIVAL+UNLOAD_TIME)
	if market_button.visible:
		var rect = market_bubble(plate())
		market_button.position = rect.position
		market_button.size = rect.size
		market_button.accessibility_name = GameText.format("%s. Выбрать решение на рынке", market.food)
		market_button.tooltip_text = "Выбрать решение"
	scene_button.visible = market_button.visible
	if scene_button.visible:
		var stall = stall_rect(plate())
		var target = stall.get_center() if market.food == "Мало еды" else stall.end + Vector2(stall.size.x*.48,-9)
		scene_button.position = target-Vector2(22,22)
		scene_button.size = Vector2(44,44)
		scene_button.accessibility_name = tr("Помочь с покупкой" if market.food == "Мало денег" else "Пополнить прилавок")

func market_can_act() -> bool:
	return not market.is_empty() and market.food != "Еды хватило" and market_turn < Catalog.MAX_TURNS

func portrait_owner() -> int:
	if not resident_request.is_empty(): return ResidentRequests.IDS.find(resident_request.id)
	return thanked_by if thanked_by >= 0 else (news if news >= 0 else selected)

func set_regions(state: Dictionary, selection: int, pending: Array) -> void:
	for marker in venture_pins: marker.setup(state,changes.motion and not read_only)
	life = Street.view(state)
	community = state.get("community",{})
	var advanced = market_turn >= 0 and state.seed == market_seed and state.turn == market_turn+1
	if state.turn != market_turn or state.seed != market_seed:
		street_time = 0.0
		reaction.start(reaction.choose(state,fair_lamps,ferry_guests) if advanced and not read_only else {},not changes.motion)
		returning = advanced and state.report.get("graduate_return",false)
		new_lamp = advanced and state.get("stable_quarters",0) > fair_lamps
	elif not pending.is_empty():
		reaction.start({},true)
	var chapter = state.get("chapter",{})
	landmark = chapter.outcomes[2].choice if chapter.get("stage",0) == 3 else ""
	for who in 3: resident_names[who] = IslandPeople.role(state,who)
	resident_request = ResidentRequests.active(state)
	thanked_by = -1
	if resident_request.is_empty():
		for who in 3:
			if ResidentRequests.memory(state,who) == state.turn: thanked_by = who
	news = IslandPeople.family_news(state) if resident_request.is_empty() and thanked_by < 0 else -1
	if resident_request.is_empty() and thanked_by < 0 and IslandPeople.news_dream(state) >= 0:
		news = IslandPeople.news_dream(state)
	for i in 2:
		var id = NeighbourDeals.PARTNERS[i]
		proposals[i] = NeighbourDeals.validate(state,NeighbourDeals.request(state,id),id,true).is_empty()
		trade_active[i] = NeighbourDeals.benefit_turns(state,id)>0
		neighbour_eta[i] = Simulation.Neighbours.outlook(state,id).eta if state.has("neighbours") else -1
		partner_steps[i] = NeighbourDeals.progress(state,id)
		partner_new[i] = NeighbourDeals.view(state,id).get("dream_turn",-1) == state.turn
	relation_changes = state.report.get("relation_changes",{})
	outreach = Simulation.Outreach.recent(state)
	relief = state.report.get("relief",{})
	partner_routes = state.report.get("contracts",[])
	show_partners = state.turn >= 4 and LearningPath.level(state) >= 2
	regions = state.regions
	changes.update(state,pending)
	for good in incoming: incoming[good] = int(state.report.get("imports",{}).get(good,0))
	incoming.food -= relief.get("harbor",0)
	# Military warehouse gains also enter imports, but do not arrive by trade ship.
	incoming.equipment = 3 if state.report.get("ship_return",false) else 0
	outgoing = int(state.report.get("exports",{}).get("materials",0))
	outgoing_food = int(state.report.get("exports",{}).get("food",0))-outreach.get("units",0)
	outgoing_equipment = int(state.report.get("exports",{}).get("equipment",0))
	for entry in state.report.get("ledger",[]):
		match entry.reason:
			"event_export": outgoing += int(entry.amount)/4
			"grain_sale": outgoing_food += int(entry.amount)/2
			"market_order": incoming.food += int(entry.amount)/3
			"event:food_relief": incoming.food += 20
			"event:equipment": incoming.equipment += 5
	sign_info = EventSigns.on_map(state,pending)
	if state.turn != market_turn or state.seed != market_seed:
		flicker_time = 0.0 if sign_info.get("id") == "grid" and sign_info.stage == "lead" else 4.0
	study_left = state.get("study_turns",0)
	greenhouses = state.get("graduates",0) + regions[0].built.school + IslandChapter.greenhouses(state)
	practice_workshop = state.get("chapter",{}).get("workshops",0) > 0
	selected = selection
	coach_region = -1
	for i in range(regions.size()):
		if regions[i].built.roads > 0:
			if not road_age.has(i): road_age[i] = 0.0
		else: road_age.erase(i)
		if regions[i].extra_energy > 0 or regions[i].get("grid_gain",0) > 0:
			if not light_age.has(i): light_age[i] = 0.0
		else: light_age.erase(i)
	market = market_result(state)
	pact_cargo = state.report.get("pact_food",-1)
	ship_offer = state.event.get("id","") == "grain_ship"
	ship_return = state.report.get("ship_return",false)
	fair_stage = state.get("fair_stage",state.get("stable_quarters",0))
	fair_open = state.has("prosperity_turn")
	fair_ready = fair_open or Simulation.island_results(state).size() == 3
	fair_lamps = 3 if fair_open else int(state.get("stable_quarters",0))
	ferry_guests = state.report.exports.services if state.report.get("ferry_open",false) else 0
	if state.turn != market_turn or state.seed != market_seed: ship_age = 0.0
	if is_instance_valid(reason_card) and (state.turn != market_turn or state.seed != market_seed or reason_effect != state.report.get("market_effect",{}) or pending.any(func(c): return c.get("market",false))):
		close_reason()
	if road_age.has(0) and (state.turn != market_turn or state.seed != market_seed):
		road_age[0] = 0.0
	market_turn = state.turn
	market_seed = state.seed
	market_pending = ""
	for c in pending:
		if c.get("market",false): market_pending = Catalog.MARKET_ACTIONS.get(c.type,"")
	market_note = ""
	var effect = state.report.get("market_effect",{})
	if effect is Dictionary and Catalog.MARKET_ACTIONS.has(effect.get("action","")):
		var change = ["купили меньше","без эффекта","купили больше"][signi(effect.difference)+1]
		market_note = GameText.format("%s · %s", [Catalog.MARKET_ACTIONS[effect.action],change])
	if market_pending: market_note = tr("В плане · ") + tr(market_pending)
	work.clear()
	for p in state.projects: work[p.region] = {"key":p.key,"label":tr("Ходов на стройку: %d") % p.remaining,"planned":false}
	for c in pending:
		if c.type == "project": work[c.region] = {"key":c.project,"label":"В плане","planned":true}
	if read_only or not changes.motion:
		ship_age = 2.0
		flicker_time = 4.0
		for i in road_age: road_age[i] = ARRIVAL + UNLOAD_TIME + SHOP_TIME
		for i in light_age: light_age[i] = 1.6
		set_process(false)
	else:
		set_process(not life.quiet or not road_age.is_empty() or not light_age.is_empty() or moving() or flicker_time < 4.0)
	place_buttons()
	queue_redraw()

static func market_result(state: Dictionary) -> Dictionary:
	var r: Dictionary = state.report
	var road_open = state.regions[0].built.roads > 0
	if not r.has("food_sold") or not r.has("food_need"): return {}
	var food = "Еды хватило"
	if r.food_sold < r.food_need:
		food = "Мало денег" if r.get("food_affordable",0) < r.get("food_available",0) else "Мало еды"
	var result = {"crop":road_open and state.regions[0].last_output.get("food",0) > 0,
		"basket_fill":clampf(float(r.food_sold)/maxi(1,r.food_need),0,1),
		"on_sale":r.get("food_available",r.food_sold) > 0,"food":food}
	var history: Array = state.history
	if history.size() >= 2 and history[-2] is Dictionary and history[-2].has("wellbeing") and history[-2].get("turn",-1) == state.turn-1:
		result.trend = signi(state.wellbeing-int(history[-2].wellbeing))
	return result

func moving() -> bool:
	return outreach.get("units",0)>0 or not relief.is_empty() or returning or new_lamp or partner_routes.any(func(r): return r.units > 0) or incoming.values().any(func(n): return n > 0) or outgoing > 0 or outgoing_food > 0 or outgoing_equipment > 0 or ship_return or ferry_guests > 0

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	street_time = minf(8,street_time+delta)
	flicker_time = minf(4.0,flicker_time+delta)
	var ship_moving = moving()
	if ship_moving and ship_age < 2.0:
		ship_age = minf(2.0,ship_age+delta)
		if ferry_guests > 0: place_ferry_button(plate())
	for i in road_age:
		if i == 0: road_age[i] = minf(ARRIVAL + UNLOAD_TIME + SHOP_TIME,road_age[i] + delta)
		else: road_age[i] = fmod(road_age[i] + delta,5.4)
	for i in light_age: light_age[i] = minf(1.6,light_age[i] + delta)
	if market_can_act() and not market_button.visible: place_market_button()
	var trips_done = road_age.is_empty() or (road_age.size() == 1 and road_age.get(0,0.0) >= ARRIVAL + UNLOAD_TIME + SHOP_TIME)
	if (life.quiet or street_time >= 8) and trips_done and flicker_time >= 4.0 and (not ship_moving or ship_age >= 2.0) and light_age.values().all(func(age): return age >= 1.6):
		set_process(false)
		queue_redraw()
		return
	frame_time += delta
	if frame_time >= 1.0/30:
		frame_time = 0
		queue_redraw()

func outlook_side_width() -> float:
	return 0.0

func plate() -> Rect2:
	var art = ISLAND.get_size()
	var side_width = outlook_side_width()
	var inset = Vector2(side_width,0)
	var area = (size-inset).max(Vector2.ONE)
	var scale_factor = minf(area.x/art.x,area.y/art.y)
	return Rect2(inset+(area-art*scale_factor)*0.5,art*scale_factor)

func badge_text(i: int) -> String:
	var title = tr(regions[i].name if size.x > 490 else ["Поля","Город","Порт"][i])
	if i == 2 and pact_cargo >= 0: return title + tr(" · Еда от соседа" if pact_cargo > 0 else " · Нет поставки")
	return title if not work.has(i) or size.x < 540 else GameText.format("%s · %s", [title,work[i].label])

func badge(i: int, map: Rect2) -> Rect2:
	var font = get_theme_default_font()
	var fs = 15 if size.x > 490 else 14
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
	var width = ceilf(get_theme_default_font().get_string_size(tr(coach_label),HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+18
	var y = below.end.y + (26 if work.has(coach_region) and size.x < 540 else 7)
	return Rect2(clampf(below.get_center().x-width/2,2,size.x-width-2),minf(size.y-25,y),width,24)

func _gui_input(event: InputEvent) -> void:
	if read_only: return
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if district_at(event.position) >= 0 else Control.CURSOR_ARROW
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT: return
	elif not event is InputEventScreenTouch: return
	# Touch-scroll lets raw gestures bubble through buttons. A pin's own tap
	# must not also select the district beneath it.
	for pin in find_children("*","BaseButton",true,false):
		if pin.is_visible_in_tree() and pin.get_global_rect().has_point(global_position+event.position):
			tracking = false
			return
	if event.pressed:
		tracking = true
		press_position = event.position
	elif tracking:
		tracking = false
		if press_position.distance_to(event.position) > 10 or event.canceled: return
		var map = plate()
		if sign_button.visible and not sign_info.is_empty() and event.position.distance_to(sign_site(map)) <= 22:
			accept_event()
			sign_pressed.emit()
			return
		if show_harvest and event.position.distance_to(map.position+map.size*ROADS[0][0]) <= 22:
			accept_event()
			harvest_pressed.emit()
			return
		var i = district_at(event.position)
		if i >= 0:
			accept_event()
			region_selected.emit(i)

func _draw() -> void:
	var map = plate()
	if show_partners and not road_preview: draw_partner_routes(map)
	if not road_preview and (map.position.y > 48 or map.position.x > 60):
		var center = Vector2(size.x-28,28)
		draw_circle(center,14,Color("278481"),false,1,true)
		draw_line(center-Vector2(18,0),center+Vector2(18,0),Color("278481"),1,true)
		draw_colored_polygon([center+Vector2(0,-18),center+Vector2(5,1),center+Vector2(-5,1)],DARK)
		draw_colored_polygon([center+Vector2(0,18),center+Vector2(5,1),center+Vector2(-5,1)],PAPER)
	if not life.is_empty() and not road_preview: Street.map_scene(self,map,life,street_time if changes.motion and not read_only else 0.0)
	draw_region_links(map)
	if fair_ready or fair_stage > 0: draw_fair(map)
	if fair_open: draw_ferry(map)
	if incoming.values().any(func(n): return n > 0) or ship_offer or ship_return or show_partners: draw_cargo_ship(map)
	if outgoing > 0 or outgoing_food > 0 or outgoing_equipment > 0: draw_export_ship(map)
	for i in range(regions.size()): draw_district(i,map)
	if practice_workshop and regions[1].built.repair == 0:
		var extent = Vector2(52,40)*clampf(map.size.x/700,0.65,1.4)
		draw_texture_rect(GameArt.get_icon("repair"),Rect2(map.position+map.size*SITES[1].repair-extent*.5,extent),false)
	draw_landmark(map)
	if not community.is_empty() and not road_preview: draw_community(map)
	if sign_button.visible and not sign_info.is_empty(): draw_sign(map)
	if show_harvest:
		var farm = map.position + map.size*ROADS[0][0]
		var tag_rect = harvest_button.get_rect()
		var start = farm.clamp(tag_rect.position,tag_rect.end)
		draw_line(start,farm,Color("fff1c8"),3,true)
		draw_dashed_line(start,farm,Color("795933"),1.5,4,true,true)
		draw_circle(farm,12,DARK,true,-1,true)
		draw_texture_rect(HARVEST,Rect2(farm-Vector2(10,7),Vector2(20,14)),false)
	if road_preview:
		var route = PackedVector2Array()
		for uv in ROADS[0]: route.append(map.position + map.size*uv)
		draw_polyline(route,DARK,6,true)
		for i in range(1,route.size()):
			draw_dashed_line(route[i-1],route[i],GOLD,3,7,true,true)
		draw_circle(route[0],11,DARK,true,-1,true)
		draw_texture_rect(HARVEST,Rect2(route[0]-Vector2(9,6),Vector2(18,12)),false)
		draw_texture_rect(MARKET,stall_rect(map),false)
		if not preview_fast or preview_cargo:
			var vehicle = HARVEST_TRUCK if preview_fast else SPRITES.work
			var vehicle_pos = route[-3] if preview_fast else route[route.size()/2]
			var width = clampf(map.size.x*.06,28,56)
			var extent = vehicle.get_size() * (width / vehicle.get_width())
			draw_texture_rect(vehicle,Rect2(vehicle_pos-Vector2(.5,.85)*extent,extent),false)
		if preview_basket >= 0:
			draw_family(stall_rect(map),.5,preview_basket)
	if not market.is_empty(): draw_market(map)
	if read_only: return
	var font = get_theme_default_font()
	var fs = 15 if size.x > 490 else 14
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
			var subtitle = tr(work[i].label)
			var sub_width = font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12
			var sub = Rect2(rect.get_center().x-sub_width/2,rect.end.y,sub_width,19)
			draw_style_box(tag,sub)
			draw_string(font,sub.position+Vector2(0,15),subtitle,HORIZONTAL_ALIGNMENT_CENTER,sub_width,14,DARK if active else PAPER)
	if coach_region >= 0:
		var chip = callout_rect(map)
		var tail = Vector2(chip.get_center().x,chip.position.y)
		draw_colored_polygon(PackedVector2Array([tail+Vector2(-5,1),tail+Vector2(5,1),tail+Vector2(0,-6)]),Color("216a55"))
		var style = StyleBoxFlat.new()
		style.bg_color = Color("216a55")
		style.border_color = PAPER
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		draw_style_box(style,chip)
		draw_string(font,chip.position+Vector2(0,17),tr(coach_label),HORIZONTAL_ALIGNMENT_CENTER,chip.size.x,14,Color.WHITE)

func place_sign_button(map: Rect2) -> void:
	sign_button.visible = not sign_info.is_empty() and not road_preview and not story_busy
	if not sign_button.visible: return
	var title = tr(EventSigns.caption(sign_info))
	var picked = sign_info.stage == "lead" and sign_info.choice != ""
	sign_button.accessibility_name = title + " · " + tr(EventSigns.choice_name(sign_info.id,sign_info.choice)) if picked else title
	sign_button.text = ("✓ " if picked else "") + title + "  ›"
	sign_button.size = sign_button.get_combined_minimum_size()
	var extent = sign_button.size
	var bounds = (size-extent-Vector2(3,3)).max(Vector2(3,3))
	var blocked = [] if market.is_empty() else [market_bubble(map)]
	for pin in map_buttons: blocked.append(pin.get_rect())
	for pin in partner_pins+[ship_button,ferry_button,scene_button]:
		if pin.visible: blocked.append(pin.get_rect())
	var target = sign_site(map)
	var positions = [Vector2(target.x-extent.x-18,target.y-extent.y-10),
		Vector2(map.position.x-extent.x-8,target.y-extent.y/2),
		Vector2(map.position.x+2,map.end.y-extent.y),Vector2(map.end.x-extent.x,map.end.y-extent.y),
		Vector2(3,3),Vector2(size.x-extent.x-3,3)]
	for point in positions:
		sign_button.position = point.clamp(Vector2(3,3),bounds)
		if not blocked.any(func(rect): return sign_button.get_rect().grow(2).intersects(rect)): break

func sign_site(map: Rect2) -> Vector2:
	return map.position + map.size*(Vector2(.544,.30) if sign_info.id == "harvest" else Vector2(.763,.225))

func draw_sign(map: Rect2) -> void:
	var site = sign_site(map)
	var river = sign_info.id == "harvest"
	var hit = sign_info.get("hit",true)
	var ready = EventSigns.protected(sign_info.choice) and sign_info.stage != "lead"
	var ink = Color("df8b39") if hit else Color("398d98")
	if ready and hit: ink = Color("40946c")
	var plate_rect = sign_button.get_rect()
	var edge = site.clamp(plate_rect.position,plate_rect.end)
	draw_dashed_line(edge,site,DARK,1.5,4,true,true)
	if river:
		# Follow the riverbed above the stone bridge. Irrigation feeds the fields
		# even while the river itself stays low.
		var stream = PackedVector2Array()
		for uv in [Vector2(.567,.21),Vector2(.555,.246),Vector2(.532,.267),Vector2(.528,.288),Vector2(.543,.32),Vector2(.559,.345)]:
			stream.append(map.position+map.size*uv)
		var width = clampf(map.size.x*.016,5,17)
		draw_polyline(stream,Color("c8a274") if hit else Color("65dacb"),width,true)
		draw_polyline(stream,Color("48b9bb"),width*(.28 if hit else .7),true)
		if ready and hit:
			var ditch = PackedVector2Array([stream[4],map.position+map.size*Vector2(.48,.316),map.position+map.size*Vector2(.42,.35),map.position+map.size*Vector2(.30,.385)])
			draw_polyline(ditch,Color("795c37"),width*.7,true)
			draw_polyline(ditch,Color("66dcda"),width*.4,true)
		if sign_info.stage == "result" and hit:
			for x in [.18,.22,.26]:
				var leaf = map.position + map.size*Vector2(x,.393)
				draw_line(leaf,leaf+Vector2(-3,-5),ink,3,true)
				draw_line(leaf,leaf+Vector2(4,-7),ink,3,true)
		if sign_info.choice == "sell" and sign_info.stage != "lead":
			var at = map.position+map.size*(Vector2(.28,.86) if sign_info.stage == "arrived" else Vector2(.18,.92))
			var boat_width = clampf(map.size.x*.085,32,72)
			draw_texture_rect(GRAIN_BOAT,Rect2(at-Vector2(.5,.65)*boat_width,Vector2(1,.68)*boat_width),false)
	else:
		for i in range(WINDOWS[1].size()):
			var point = map.position + map.size*WINDOWS[1][i]/ISLAND.get_size()
			var glow = GOLD if ready or not hit or i % 2 == 0 else DARK.lerp(GOLD,(1-cos(flicker_time*PI))*.42)
			draw_circle(point,clampf(map.size.x*.004,2.2,5),glow,true,-1,true)
	draw_circle(site,10,DARK,true,-1,true)
	draw_circle(site,8,ink,true,-1,true)
	if river:
		draw_colored_polygon(PackedVector2Array([site+Vector2(0,-6),site+Vector2(4,1),site+Vector2(3,4),site+Vector2(-3,4),site+Vector2(-4,1)]),PAPER)
	else:
		draw_polyline(PackedVector2Array([site+Vector2(2,-6),site+Vector2(-3,0),site+Vector2(3,0),site+Vector2(-2,6)]),PAPER,2.5,true)

func partner_center(map: Rect2, i: int) -> Vector2:
	var pos = map.position+map.size*Vector2(.035 if i == 0 else .965,.26)
	if map.position.x >= 60:
		pos = Vector2(32 if i == 0 else size.x-32,size.y*.45)
	return pos.clamp(Vector2(22,22),size-Vector2(22,22))

func draw_partner_routes(map: Rect2) -> void:
	var harbor = map.position+map.size*Vector2(.55,.94)
	for i in 2:
		var target = partner_center(map,i)
		var id = NeighbourDeals.PARTNERS[i]
		var color = Color("26766c") if i == 0 else Color("736096")
		draw_circle(target+Vector2(0,3),19,color,true,-1,true)
		draw_circle(target,19,PAPER,true,-1,true)
		if trade_active[i]: draw_arc(target,19,0,TAU,32,GOLD,4,true)
		var art = "port" if i == 0 else "repair"
		draw_texture_rect(GameArt.get_icon(art),Rect2(target-Vector2(13,13),Vector2(26,26)),false)
		for j in 2:
			var dot = target+Vector2(j*10-5,16)
			draw_circle(dot,5,color,true,-1,true)
			draw_circle(dot,3,GOLD if j < partner_steps[i] else PAPER,true,-1,true)
		if proposals[i]:
			var corner = target+Vector2(-10 if i==0 else 10,-12)
			draw_rect(Rect2(corner-Vector2(10,7),Vector2(20,14)),color)
			draw_rect(Rect2(corner-Vector2(8,5),Vector2(16,10)),GOLD)
			for side in [-1,1]:
				draw_line(corner+Vector2(8*side,-5),corner+Vector2(0,1),color,1.5,true)
		var eta = neighbour_eta[i]
		var at = target+Vector2(14 if i==0 else -14,-13)
		draw_circle(at,12,PAPER,true,-1,true)
		draw_circle(at,10,Color("247457") if eta<0 else (Color("a33829") if eta==0 else Color("96500b")),true,-1,true)
		draw_string(get_theme_default_font(),at+Vector2(-10,5),"✓" if eta<0 else ("!" if eta==0 else str(eta)),HORIZONTAL_ALIGNMENT_CENTER,20,14,Color.WHITE)
		if relation_changes.has(id):
			var change = relation_changes[id]
			var tag = target+Vector2(4 if i==0 else -4,-36 if target.y>=46 else 31)
			var shade = Color("17604c") if change>0 else Color("973926")
			draw_line(tag-Vector2(15,0),tag+Vector2(15,0),shade,20,true)
			for offset in [-15,15]: draw_circle(tag+Vector2(offset,0),10,shade,true,-1,true)
			var heart = tag-Vector2(14,0)
			for x in [-2.5,2.5]: draw_circle(heart+Vector2(x,-2),3.2,PAPER,true,-1,true)
			draw_colored_polygon(PackedVector2Array([heart+Vector2(-5.4,-1),heart+Vector2(5.4,-1),heart+Vector2(0,5)]),PAPER)
			draw_string(get_theme_default_font(),tag+Vector2(-10,5),"%+d" % change,HORIZONTAL_ALIGNMENT_CENTER,32,14,Color.WHITE)
		if outreach.get("id","")==id and outreach.units>0:
			var start = map.position+map.size*Vector2(.37 if i == 0 else .63,.84)
			var pos = start.lerp(target,smoothstep(0,1.8,ship_age))
			draw_dashed_line(start,target,Color("ffed97"),3,5,true,true)
			draw_texture_rect(GRAIN_BOAT,Rect2(pos-Vector2(21,12),Vector2(42,28)),false)
			preload("res://ui/neighbour_scene.gd").gift(self,pos-Vector2(0,13),true)
		if relief.has(id):
			var dest = map.position+map.size*Vector2(.37 if i == 0 else .63,.84)
			var pos = target.lerp(dest,smoothstep(0,1.8,ship_age))
			draw_dashed_line(target,dest,Color("ffed97"),3,5,true,true)
			draw_texture_rect(GRAIN_BOAT,Rect2(pos-Vector2(21,12),Vector2(42,28)),false)
			preload("res://ui/neighbour_scene.gd").gift(self,pos-Vector2(0,13),i==0)
		if partner_new[i]:
			var end = map.position+map.size*(Vector2(.55,.88) if i == 0 else Vector2(.24,.42))
			var gift = target.lerp(end,smoothstep(1,2,ship_age))
			if ship_age >= 1:
				draw_circle(gift,14,PAPER,true,-1,true)
				if i == 0: draw_texture_rect(GameArt.get_icon("family" if ferry_guests > 0 else "market"),Rect2(gift-Vector2(12,12),Vector2(24,24)),false)
				else: preload("res://ui/neighbour_scene.gd").seeder(self,gift,.52)
		var receipt = {}
		for item in partner_routes:
			if item.get("partner","harbor") == id: receipt = item
		if receipt.is_empty(): continue
		var bend = Vector2(target.x,harbor.y)
		var path = PackedVector2Array([harbor,bend,target])
		for n in 2: draw_dashed_line(path[n],path[n+1],color,2,5,true,true)
		if receipt.units > 0:
			var t = smoothstep(0,1 if partner_new[i] else 2,ship_age)*2.0
			var leg = mini(int(t),1)
			var pos = path[leg].lerp(path[leg+1],t-leg)
			draw_circle(pos,9,PAPER,true,-1,true)
			if receipt.good == "materials":
				for n in 3: draw_rect(Rect2(pos+Vector2(-6+n*4,-4),Vector2(3,8)),color)
			else: draw_texture_rect(HARVEST if receipt.good == "food" else MACHINERY,Rect2(pos-Vector2(7,7),Vector2(14,14)),false)
		else:
			draw_line(target-Vector2(6,6),target+Vector2(6,6),Color("963c27"),3,true)
			draw_line(target+Vector2(-6,6),target+Vector2(6,-6),Color("963c27"),3,true)

func draw_community(map: Rect2):
	var zoom = clampf(map.size.x/420,.83,1.55)
	if community.has("clinic"):
		# The mobile clinic parks beside the fields.
		draw_set_transform(map.position+map.size*Vector2(.33,.31),0,Vector2.ONE*zoom)
		draw_rect(Rect2(-14,-10,21,17),DARK)
		draw_rect(Rect2(-12,-8,17,13),PAPER)
		draw_rect(Rect2(7,-4,8,11),DARK)
		draw_rect(Rect2(8,-2,5,5),Color("7cd8dd"))
		for dx in [-8,10]:
			draw_circle(Vector2(dx,7),4,DARK,true,-1,true)
			draw_circle(Vector2(dx,7),1.6,PAPER,true,-1,true)
		draw_line(Vector2(-4,-7),Vector2(-4,3),Color("118468"),3,true)
		draw_line(Vector2(-9,-2),Vector2(1,-2),Color("118468"),3,true)
	if community.has("classes"):
		draw_set_transform(map.position+map.size*Vector2(.81,.22),0,Vector2.ONE*zoom)
		draw_circle(Vector2.ZERO,14,DARK,true,-1,true)
		draw_circle(Vector2(0,-5),5,GOLD,true,-1,true)
		draw_circle(Vector2(2,-7),4,DARK,true,-1,true)
		for d in [-1,1]:
			draw_colored_polygon([Vector2(d,2),Vector2(10*d,-1),Vector2(10*d,6),Vector2(d,9)],PAPER)
	draw_set_transform(Vector2.ZERO)

func draw_landmark(map: Rect2) -> void:
	if not reaction.SITES.has(landmark): return
	var zoom = clampf(map.size.x/420.0,.88,1.65)
	if landmark == "greenhouse": zoom = clampf(map.size.x*.055,19,54)/20
	reaction.paint(self,landmark,map.position+map.size*reaction.SITES[landmark],zoom)

func draw_region_links(map: Rect2) -> void:
	for sender in regions:
		if sender.get("grid_out",0) == 0 or sender.extra_energy == 0: continue
		var start = map.position + map.size*SITES[sender.id].power
		for receiver in regions:
			if receiver.get("grid_in",0) == 0: continue
			var end = map.position + map.size*(WINDOWS[receiver.id][0]/Vector2(1536,1024))
			draw_dashed_line(start,end,Color("fff2ab"),2,6,true,true)
			var mid = start.lerp(end,.57)
			draw_circle(mid,9,DARK,true,-1,true)
			draw_colored_polygon(PackedVector2Array([mid+Vector2(2,-7),mid+Vector2(-5,1),mid+Vector2(-1,1),mid+Vector2(-2,7),mid+Vector2(5,-1),mid+Vector2(1,-1)]),GOLD)
	if study_left or (returning and ship_age < 2):
		var field = map.position + map.size*Vector2(.24,.31)
		var college = map.position + map.size*SITES[1].school
		draw_dashed_line(field,college,Color("f5d9ff"),2,5,true,true)
		var place = field.lerp(college,.48 if study_left == 2 else .87)
		if returning: place = college.lerp(field,smoothstep(.1,1.9,ship_age)) - Vector2(0,14*sin(ship_age*PI/2))
		draw_circle(place,10,DARK,true,-1,true)
		draw_colored_polygon(PackedVector2Array([place+Vector2(-8,-2),place+Vector2(0,-6),place+Vector2(8,-2),place+Vector2(0,2)]),Color("e7c6ff"))
		draw_line(place+Vector2(-4,2),place+Vector2(3,3),Color("e7c6ff"),2)
	if greenhouses > 0:
		var site = map.position + map.size*Vector2(.16,.33)
		var w = clampf(map.size.x*.055,19,54)
		var glass = PackedVector2Array([site+Vector2(-.5,0)*w,site+Vector2(-.5,-.38)*w,site+Vector2(0,-.7)*w,site+Vector2(.5,-.38)*w,site+Vector2(.5,0)*w])
		draw_colored_polygon(glass,Color("abe0ca"))
		glass.append(glass[0])
		draw_polyline(glass,DARK,2,true)
		draw_line(site,site+Vector2(0,-.68)*w,DARK,1.5,true)

func draw_cargo_ship(map: Rect2) -> void:
	var berth = ship_berth(map)
	var start = map.position + map.size*Vector2(.08,.96)
	var center = berth if ship_offer else start.lerp(berth,smoothstep(0.0,2.0,ship_age))
	var scale_factor = clampf(map.size.x/400.0,.9,2.2)
	draw_set_transform(center,0,Vector2.ONE*scale_factor)
	if incoming.food > 0 and not ship_return and not ship_offer:
		draw_texture_rect(GRAIN_BOAT,Rect2(-24,-22,48,32),false)
		if incoming.fuel > 0:
			draw_rect(Rect2(10,-19,9,13),Color("447f86"))
			draw_line(Vector2(9,-16),Vector2(20,-16),PAPER,1,true)
		if incoming.equipment > 0: draw_texture_rect(MACHINERY,Rect2(-8,-23,19,16),false)
		draw_set_transform(Vector2.ZERO)
		return
	var hull = PackedVector2Array([Vector2(-18,0),Vector2(18,-2),Vector2(11,7),Vector2(-12,7)])
	draw_colored_polygon(hull,Color("e88b50"))
	hull.append(hull[0])
	draw_polyline(hull,DARK,2,true)
	draw_rect(Rect2(-13,-10,9,10),PAPER)
	draw_rect(Rect2(-11,-8,5,4),DARK)
	if ship_offer:
		draw_circle(Vector2(5,-13),8,GOLD)
		draw_string(get_theme_default_font(),Vector2(-2,-8),"?",HORIZONTAL_ALIGNMENT_CENTER,14,14,DARK)
	else:
		if ship_return or incoming.equipment > 0: draw_texture_rect(MACHINERY,Rect2(-5,-18,22,19),false)
		else:
			draw_rect(Rect2(-3,-15,12,15),Color("447f86"))
			draw_line(Vector2(-4,-11),Vector2(10,-11),PAPER,2,true)
	draw_set_transform(Vector2.ZERO)

func draw_export_ship(map: Rect2) -> void:
	var start = map.position+map.size*Vector2(.60,.88)
	var end = map.position+map.size*Vector2(.87,.96)
	var place = start.lerp(end,smoothstep(0,2,ship_age))
	var zoom = clampf(map.size.x/440.0,.85,1.8)
	draw_set_transform(place,0,Vector2.ONE*zoom)
	var hull = PackedVector2Array([Vector2(-20,0),Vector2(21,0),Vector2(14,8),Vector2(-13,8)])
	draw_colored_polygon(hull,Color("e88b50"))
	hull.append(hull[0]); draw_polyline(hull,DARK,2,true)
	draw_rect(Rect2(-16,-10,9,10),PAPER)
	if outgoing > 0:
		for i in 3:
			var box_rect = Rect2(-5+i*7,-7,6,7)
			draw_rect(box_rect,Color("c89759")); draw_rect(box_rect,DARK,false,1)
	if outgoing_food > 0: draw_texture_rect(HARVEST,Rect2(2,-20,18,18),false)
	if outgoing_equipment > 0: draw_texture_rect(MACHINERY,Rect2(-16,-20,18,18),false)
	draw_line(Vector2(-21,11),Vector2(-30,11),Color("c9f0e4"),2,true)
	draw_set_transform(Vector2.ZERO)

func ship_berth(map: Rect2) -> Vector2:
	var site = Vector2(.18,.94) if size.x < 540 else Vector2(.31,.91)
	return map.position + map.size*site

func ferry_position(map: Rect2) -> Vector2:
	var berth = map.position + map.size*Vector2(.86,.80)
	if ferry_guests == 0: return berth
	var start = map.position + map.size*Vector2(.94,.96)
	return start.lerp(berth,smoothstep(0.0,1.2,ship_age))

func place_ferry_button(map: Rect2) -> void:
	ferry_button.visible = fair_open
	if not fair_open: return
	var zoom = clampf(map.size.x/420.0,.85,1.8)
	ferry_button.size = (Vector2(44,32)*zoom).max(Vector2(44,44))
	ferry_button.position = (ferry_position(map)-ferry_button.size/2).clamp(Vector2.ZERO,(size-ferry_button.size).max(Vector2.ZERO))

func draw_ferry(map: Rect2) -> void:
	var center = ferry_position(map)
	var zoom = clampf(map.size.x/420.0,.85,1.8)
	draw_set_transform(center,0,Vector2.ONE*zoom)
	draw_line(Vector2(-23,8),Vector2(22,8),Color("cbf2e7"),2,true)
	var hull = PackedVector2Array([Vector2(-22,-2),Vector2(22,-2),Vector2(15,6),Vector2(-14,6)])
	draw_colored_polygon(hull,Color("f07855"))
	hull.append(hull[0])
	draw_polyline(hull,DARK,2,true)
	draw_rect(Rect2(-15,-13,29,11),PAPER)
	draw_rect(Rect2(-16,-15,31,3),Color("287b73"))
	for x in [-11,-3,5]: draw_rect(Rect2(x,-11,5,5),DARK)
	draw_set_transform(Vector2.ZERO)
	var fair = map.position + map.size*Vector2(.70,.69)
	for i in ferry_guests:
		var leave = smoothstep(1.20+i*.025,1.68+i*.025,ship_age)
		var deck = center + Vector2(-13+(i%6)*5,-13-(i/6)*7)*zoom
		var place = fair + Vector2((i%3)*6,(i/3)*6)*zoom
		var person = deck.lerp(place,leave)
		person.y -= absf(sin(leave*TAU*2))*3*zoom
		draw_line(person,person+Vector2(0,4)*zoom,[Color("823e71"),DARK,Color("be4833")][i%3],3.8*zoom,true)
		draw_circle(person-Vector2(0,2)*zoom,2.4*zoom,PAPER,true,-1,true)

func draw_fair(map: Rect2) -> void:
	var site = map.position+map.size*Vector2(.68,.69)
	draw_set_transform(site,0,Vector2.ONE*clampf(map.size.x/440.0,0.9,1.7))
	draw_circle(Vector2(0,-10),25,DARK)
	draw_circle(Vector2(0,-10),23,Color("fff0c8"))
	draw_rect(Rect2(-21,-1,42,5),DARK)
	for x in [-19,19]: draw_line(Vector2(x,0),Vector2(x,-23),DARK,3,true)
	draw_line(Vector2(-20,-23),Vector2(20,-23),DARK,3,true)
	for j in 3:
		var lamp = Vector2(-13+13*j,-13+2*(j%2))
		draw_line(lamp-Vector2(0,10),lamp,DARK,1.8,true)
		if new_lamp and j == fair_lamps-1 and ship_age < 1.8:
			for ray in 8:
				var dir = Vector2.RIGHT.rotated(ray*PI/4+ship_age)
				var reach = 10+ship_age*13
				draw_line(lamp+dir*reach,lamp+dir*(reach+5),Color(1,.82,.22,1-ship_age/1.8),3,true)
		if j < fair_lamps: draw_circle(lamp,9,Color(1.0,0.65,0.12,0.35),true,-1,true)
		draw_circle(lamp,6,DARK,true,-1,true)
		draw_circle(lamp,4.5,GOLD if j < fair_lamps else Color("678487"),true,-1,true)
		if j < fair_lamps: draw_circle(lamp,2,Color("ffffdc"),true,-1,true)
	if fair_stage == 3:
		draw_colored_polygon([Vector2(-23,-24),Vector2(0,-33),Vector2(23,-24)],Color("ef7058"))
		for x in [-12,0,12]:
			draw_colored_polygon([Vector2(x-4,-24),Vector2(x+4,-24),Vector2(x,-17)],Color("e76d48"))
	draw_set_transform(Vector2.ZERO)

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
		if i != 0 or market.get("crop",false):
			var age: float = road_age[i]
			draw_delivery(route,map,age,i == 0)
	for key in ["power","school"]:
		if r.built[key] > 0:
			draw_building(GameArt.get_icon(key),SITES[i][key],map,Color.WHITE)
			if r.built[key] > 1:
				var pos = map.position+map.size*SITES[i][key]
				var count = "×%d" % r.built[key]
				var half = maxf(13,ceilf(get_theme_default_font().get_string_size(count,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x/2)+3)
				draw_circle(pos,half,DARK,true,-1,true)
				draw_string(get_theme_default_font(),pos+Vector2(-half,5),count,HORIZONTAL_ALIGNMENT_CENTER,half*2,14,PAPER)
	if light_age.has(i): draw_windows(i,map)
	if not work.has(i): return
	var job = work[i]
	var site = ROADS[i][ROADS[i].size()/2] if job.key == "roads" else SITES[i][job.key]
	if job.key == "roads":
		for k in range(1,route.size()): draw_dashed_line(route[k-1],route[k],Color("ffdc78"),maxf(2,w*.5),w,true,true)
	draw_building(GameArt.get_icon("work"),site,map,Color(1,1,1,.57) if job.planned else Color.WHITE)

func stall_rect(map: Rect2) -> Rect2:
	var foot = map.position + map.size*ROADS[0][-1]
	var width = clampf(map.size.x*.053,35,65)
	return Rect2(foot-Vector2(.48,.98)*width,Vector2.ONE*width)

func market_bubble(map: Rect2) -> Rect2:
	var rect = stall_rect(map)
	var tip = rect.position + Vector2(rect.size.x*.4,2)
	var font = get_theme_default_font()
	var reaction = tr(["За ход: хуже","За ход: без перемен","За ход: лучше"][market.get("trend",0)+1])
	var caption_width = font.get_string_size(tr(market.food),HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	var w = ceilf(maxf(caption_width,font.get_string_size(reaction,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x))+47
	if market_can_act(): w += 18
	if market_note: w = maxf(w,font.get_string_size(market_note,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16)
	var h = 44 + (19 if market_note else 0)
	return Rect2(clampf(tip.x-w+13,2,size.x-w-2),clampf(tip.y-h-7,2,size.y-h-2),w,h)

func draw_market(map: Rect2) -> void:
	var rect = stall_rect(map)
	var width = rect.size.x
	draw_texture_rect(MARKET,rect,false)
	var age: float = road_age.get(0,SHOP_TIME)
	var unload = clampf((age-ARRIVAL)/UNLOAD_TIME,0,1) if market.crop else 1.0
	var shopping = clampf((age-(ARRIVAL+UNLOAD_TIME if market.crop else 0.0))/SHOP_TIME,0,1)
	if unload > 0 and market.on_sale and (market.food != "Мало еды" or shopping < .5):
		var counter = rect.position + rect.size*Vector2(.5,.69)
		var crate = Vector2(width*.48,width*.22)
		var shift = Vector2(-clampf(map.size.x*.073,32,75)*(1-unload),-sin(PI*unload)*12)
		draw_texture_rect(HARVEST,Rect2(counter+shift-crate*Vector2(.5,.8),crate),false)
	if unload < .999: return
	draw_family(rect,shopping,market.basket_fill,market.food == "Мало денег")
	if story_expanded: return
	var font = get_theme_default_font()
	var caption: String = market.food
	var trend: int = market.get("trend",0)
	var reaction = ["За ход: хуже","За ход: без перемен","За ход: лучше"][trend+1] if market.has("trend") else ""
	var tip = rect.position + Vector2(width*.4,2)
	var bubble = market_bubble(map)
	var style = StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = DARK
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	draw_colored_polygon(PackedVector2Array([Vector2(tip.x-8,bubble.end.y-2),Vector2(tip.x+3,bubble.end.y-2),tip]),DARK)
	draw_style_box(style,bubble)
	if market_can_act():
		var arrow = Vector2(bubble.end.x-14,bubble.position.y+16)
		draw_circle(arrow,9,DARK,true,-1,true)
		draw_polyline(PackedVector2Array([arrow+Vector2(-2,-4),arrow+Vector2(2,0),arrow+Vector2(-2,4)]),PAPER,2,true)
	if market_note:
		draw_string(font,bubble.position+Vector2(8,57),market_note,HORIZONTAL_ALIGNMENT_LEFT,-1,14,DARK)
	var icon = bubble.position + Vector2(19,12)
	if caption == "Мало денег":
		draw_circle(icon,8,DARK,true,-1,true)
		draw_circle(icon,6,GOLD,true,-1,true)
		draw_line(icon-Vector2(2,0),icon+Vector2(2,0),DARK,2,true)
	elif caption == "Мало еды":
		var basket = PackedVector2Array([icon+Vector2(-10,-1),icon+Vector2(10,-1),icon+Vector2(7,6),icon+Vector2(-7,6)])
		draw_colored_polygon(basket,Color("d89048"))
		basket.append(basket[0])
		draw_polyline(basket,DARK,2,true)
	else:
		draw_texture_rect(HARVEST,Rect2(icon-Vector2(11,7),Vector2(22,14)),false)
	draw_string(font,bubble.position+Vector2(37,16),tr(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,14,DARK)
	if reaction:
		var c = bubble.position + Vector2(19,29)
		draw_circle(c,9,DARK,true,-1,true)
		draw_circle(c,8,[Color("f7b6a4"),GOLD,Color("8bd8ad")][trend+1],true,-1,true)
		for x in [-3,3]: draw_circle(c+Vector2(x,-2),1.2,DARK,true,-1,true)
		draw_polyline(PackedVector2Array([c+Vector2(-4,2),c+Vector2(0,2+trend*2.8),c+Vector2(4,2)]),DARK,1.6,true)
		draw_string(font,bubble.position+Vector2(37,34),tr(reaction),HORIZONTAL_ALIGNMENT_LEFT,-1,14,DARK)

func draw_family(stall: Rect2, progress: float, basket_fill: float, short_of_cash: bool = false) -> void:
	var distance = 1.0-smoothstep(0,.47,progress)
	if basket_fill >= 1.0: distance += smoothstep(.55,1,progress)
	var feet = stall.end+Vector2(8+stall.size.x*.58*distance,1)
	feet.x = minf(feet.x,size.x-25)
	var width = clampf(stall.size.x*.95,36,60)
	var rect = Rect2(feet-Vector2(width*.5,width*.84),Vector2.ONE*width)
	draw_texture_rect(FAMILY,rect,false)
	if progress >= .5 and basket_fill > 0:
		var goods = Rect2(rect.position+rect.size*Vector2(.10,.51-.20*basket_fill),rect.size*Vector2(.30,.20*basket_fill))
		draw_texture_rect(HARVEST,goods,false)
	# The shortage itself remains in the labelled market callout / delivery scene.

func draw_delivery(route: PackedVector2Array, map: Rect2, age: float, to_market: bool) -> void:
	var trip = minf(age/ARRIVAL,1) if to_market else clampf((age-.35)/4.3,0,1)
	var length = 0.0
	for k in range(1,route.size()): length += route[k-1].distance_to(route[k])
	if to_market: length = maxf(0,length-clampf(map.size.x*.073,32,75))
	var remaining = length * trip
	for k in range(1,route.size()):
		var segment = route[k]-route[k-1]
		if remaining <= segment.length() or k == route.size()-1:
			var wheels = route[k-1] + segment.normalized()*remaining
			var width = clampf(map.size.x*.074,45,84) if to_market else clampf(map.size.x*.062,37,72)
			var extent = Vector2(width,width*.625)
			var facing = -1.0 if segment.x < 0 else 1.0
			draw_set_transform(wheels,clampf(atan2(segment.y*facing,absf(segment.x)),-.29,.29),Vector2(facing,1))
			var opacity = 1.0-smoothstep(ARRIVAL,ARRIVAL+UNLOAD_TIME,age) if to_market else minf(clampf(age/.16,0,1),clampf((5.4-age)/.3,0,1))
			if to_market and age < ARRIVAL:
				for j in range(2):
					var drift = fmod(age*2.5+j*.5,1.0)
					var dust = Vector2(-.44-drift*.22,.02-drift*.11)*width
					draw_circle(dust,width*.05*(1.0+drift),Color(1,.92,.72,.8*(1.0-drift)),true,-1,true)
			draw_texture_rect(HARVEST_TRUCK if to_market else TRUCK,Rect2(-extent*Vector2(.5,.82),extent),false,Color(1,1,1,opacity))
			if not to_market:
				draw_texture_rect(HARVEST,Rect2(-extent*Vector2(.47,.80),Vector2(width*.49,width*.28)),false,Color(1,1,1,opacity))
			draw_set_transform(Vector2.ZERO)
			return
		remaining -= segment.length()

func draw_windows(i: int, map: Rect2) -> void:
	var width = clampf(map.size.x*.006,3.8,11)
	for k in range(WINDOWS[i].size()):
		if k >= roundi(WINDOWS[i].size()*life.power/100.0): continue
		var glow = clampf((light_age[i]-.12*k)/.38,0,1)
		var center = map.position + map.size*WINDOWS[i][k]/ISLAND.get_size()
		var pane = Rect2(center-Vector2(.5,.85)*width,Vector2(1,1.7)*width)
		draw_circle(center,width*1.55,Color(1,.63,.09,.28*glow),true,-1,true)
		draw_rect(pane.grow(1),Color(.23,.16,.10,glow))
		draw_rect(pane,Color(1,.84,.23,glow))
		draw_rect(Rect2(pane.position,pane.size*Vector2(.42,1)),Color(1,.97,.75,glow))

func draw_building(tex: Texture2D, site: Vector2, map: Rect2, tint: Color) -> void:
	var width = clampf(map.size.x*.092,34,122)
	var extent = tex.get_size() * (width / tex.get_width())
	var feet = map.position + map.size*site
	draw_texture_rect(tex,Rect2(feet-Vector2(.5,.85)*extent,extent),false,tint)
