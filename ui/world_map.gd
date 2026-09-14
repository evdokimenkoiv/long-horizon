extends Control

signal region_selected(index: int)
var regions: Array = []
var selected = 0
var elapsed = 0.0
var areas: Array = []
var centers: Array = []

func _ready() -> void:
	custom_minimum_size.x = 240
	if custom_minimum_size.y < 1:
		custom_minimum_size.y = 260
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func set_regions(value: Array, selection: int) -> void:
	regions = value
	selected = selection
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_at(event.position)
	if event is InputEventScreenTouch and event.pressed:
		select_at(event.position)

func select_at(position: Vector2) -> void:
	for i in range(areas.size()):
		if Geometry2D.is_point_in_polygon(position, areas[i]):
			region_selected.emit(i)
			accept_event()
			return

func scaled(points: Array) -> PackedVector2Array:
	var result = PackedVector2Array()
	for point in points:
		result.append(Vector2(point[0] * size.x, point[1] * size.y))
	return result

func _draw() -> void:
	var font = ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("a9ddeb"))
	for i in range(12):
		var y = 24.0 + i * size.y / 12.0
		draw_line(Vector2(0, y), Vector2(size.x, y - 40), Color(1, 1, 1, 0.25), 1)
	areas = [
		scaled([[0.09,0.20],[0.30,0.12],[0.48,0.24],[0.48,0.49],[0.30,0.62],[0.07,0.48]]),
		scaled([[0.48,0.24],[0.71,0.15],[0.86,0.31],[0.76,0.59],[0.55,0.68],[0.48,0.49]]),
		scaled([[0.30,0.62],[0.48,0.49],[0.55,0.68],[0.76,0.59],[0.85,0.78],[0.64,0.90],[0.38,0.88],[0.23,0.77]])]
	centers = [Vector2(0.27, 0.37) * size, Vector2(0.65, 0.39) * size, Vector2(0.53, 0.75) * size]
	var colors = [Color("9dc774"), Color("edc386"), Color("9ebed6")]
	for i in range(3):
		draw_colored_polygon(areas[i], colors[i].lightened(0.12) if selected == i else colors[i])
		var edge = areas[i].duplicate()
		edge.append(edge[0])
		draw_polyline(edge, Color("ffffff") if selected == i else Color("f9f0d8"), 3 if selected == i else 1.3, true)
	# Stylised scenery identifies each region's economic role; it is not a stock counter.
	for j in range(8):
		var origin = Vector2(0.13 + (j % 4) * 0.064, 0.26 + (j / 4) * 0.105) * size
		draw_rect(Rect2(origin, Vector2(size.x * 0.049, size.y * 0.071)), Color("e4ca65") if j % 2 == 0 else Color("70a766"))
		for k in range(3):
			draw_line(origin + Vector2(0, (k+1)*size.y*0.016), origin + Vector2(size.x*0.049, (k+1)*size.y*0.016), Color(1,1,1,0.3), 1)
	for j in range(7):
		var tree = Vector2(0.34 + (j % 3) * 0.031, 0.21 + (j / 3) * 0.075) * size
		draw_line(tree, tree + Vector2(0, 8), Color("9f7f4c"), 3)
		draw_circle(tree, 6, Color("458b69"))
	for j in range(4):
		var city = Vector2(0.57 + j * 0.04, 0.29) * size
		draw_rect(Rect2(city, Vector2(size.x * 0.03, size.y * 0.09)), Color("df8652"))
		draw_rect(Rect2(city + Vector2(0,-4), Vector2(size.x * 0.03,5)), Color("466c87"))
		draw_line(city + Vector2(3,6), city + Vector2(size.x*0.025,6), Color("fff2d2"), 3)
	var port = Vector2(0.7,0.76)*size
	draw_line(port, port+Vector2(size.x*0.05,size.y*0.12),Color("688999"),7)
	for j in range(3):
		var campus = Vector2(0.4+j*0.05,0.72)*size
		draw_rect(Rect2(campus,Vector2(size.x*0.035,14)),Color("8f80b4"))
		draw_line(campus, campus+Vector2(size.x*0.035,0),Color("fff8ef"),4)
	# Roads and moving cargo are illustrative, not separate simulated agents.
	for pair in [[0,1],[1,2],[2,0]]:
		var a = centers[pair[0]]
		var b = centers[pair[1]]
		draw_line(a, b, Color("f9f2d8"), 3, true)
		var amount = fmod(elapsed * 0.07 + pair[0] * 0.27, 1.0)
		draw_circle(a.lerp(b, amount), 3, Color("bf7340"))
	for i in range(3):
		var c = centers[i]
		var buildings = 3 if regions.is_empty() else 3 + int(regions[i].education) / 20
		for j in range(buildings):
			var offset = Vector2((j % 3 - 1) * 12, -18 - (j / 3) * 13)
			draw_rect(Rect2(c + offset, Vector2(9, 12 + j % 2 * 5)), Color("fff6df"))
			draw_rect(Rect2(c + offset + Vector2(2, 3), Vector2(2, 3)), Color("3e728e"))
		draw_circle(c, 6, Color("e89141"))
		if not regions.is_empty():
			var name = str(regions[i].name) if size.x > 420 else str(i+1)
			var font_size = 17 if size.x > 550 else 14
			var width = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_style_box(label_box(), Rect2(c + Vector2(-width / 2 - 9, 12), Vector2(width + 18, 29)))
			draw_string(font, c + Vector2(-width / 2, 32), name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("ffffff"))
	if size.y > 200:
		draw_string(font, Vector2(16, 24), "ВАША СТРАНА", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("386778"))
		draw_string(font, Vector2(size.x - 158, size.y - 18), "МОРСКОЙ ПУТЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("386778"))

func label_box() -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.11, 0.12, 0.9)
	box.corner_radius_top_left = 5
	box.corner_radius_top_right = 5
	box.corner_radius_bottom_left = 5
	box.corner_radius_bottom_right = 5
	return box
