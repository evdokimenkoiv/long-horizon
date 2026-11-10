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
var regions: Array = []
var selected = 0
var press_position = Vector2.ZERO
var tracking = false

func _ready() -> void:
	clip_contents = true
	custom_minimum_size.x = 240
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_regions(value: Array, selection: int) -> void:
	regions = value
	selected = selection
	queue_redraw()

func plate() -> Rect2:
	var art = ISLAND.get_size()
	var fit = minf(size.x/art.x,size.y/art.y)
	var scale_factor = minf(maxf(size.x/art.x,size.y/art.y),fit * 1.18)
	return Rect2((size-art*scale_factor)*0.5,art*scale_factor)

func badge_text(i: int) -> String:
	return "%d  %s" % [i+1,regions[i].name if size.x > 490 else ["Поля","Город","Порт"][i]]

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
	for i in range(regions.size()):
		if badge(i,map).grow_individual(0,7,0,7).has_point(point): return i
	var uv = (point-map.position)/map.size
	for i in range(regions.size()):
		if Geometry2D.is_point_in_polygon(uv,PackedVector2Array(DISTRICTS[i])): return i
	return -1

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
	draw_texture_rect(ISLAND,map,false)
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
