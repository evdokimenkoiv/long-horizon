extends Control

signal region_selected(index: int)
var regions: Array = []
var selected = 0
var elapsed = 0.0
var areas: Array = []
var centers: Array = []

func _ready() -> void:
	custom_minimum_size.x = 300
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("102a35"))
	for i in range(12):
		var y = 24.0 + i * size.y / 12.0
		draw_line(Vector2(0, y), Vector2(size.x, y - 40), Color(0.28, 0.48, 0.53, 0.09), 1)
	areas = [
		scaled([[0.09,0.20],[0.30,0.12],[0.48,0.24],[0.48,0.49],[0.30,0.62],[0.07,0.48]]),
		scaled([[0.48,0.24],[0.71,0.15],[0.86,0.31],[0.76,0.59],[0.55,0.68],[0.48,0.49]]),
		scaled([[0.30,0.62],[0.48,0.49],[0.55,0.68],[0.76,0.59],[0.85,0.78],[0.64,0.90],[0.38,0.88],[0.23,0.77]])]
	centers = [Vector2(0.27, 0.37) * size, Vector2(0.65, 0.39) * size, Vector2(0.53, 0.75) * size]
	var colors = [Color("45644f"), Color("506864"), Color("54796e")]
	for i in range(3):
		draw_colored_polygon(areas[i], colors[i].lightened(0.12) if selected == i else colors[i])
		var edge = areas[i].duplicate()
		edge.append(edge[0])
		draw_polyline(edge, Color("e3cb94") if selected == i else Color("8ba493"), 3 if selected == i else 1.3, true)
	# Roads and moving cargo are illustrative, not separate simulated agents.
	for pair in [[0,1],[1,2],[2,0]]:
		var a = centers[pair[0]]
		var b = centers[pair[1]]
		draw_line(a, b, Color("bdb591"), 3, true)
		var amount = fmod(elapsed * 0.07 + pair[0] * 0.27, 1.0)
		draw_circle(a.lerp(b, amount), 3, Color("ffe4a3"))
	for i in range(3):
		var c = centers[i]
		var buildings = 3 if regions.is_empty() else 3 + int(regions[i].education) / 20
		for j in range(buildings):
			var offset = Vector2((j % 3 - 1) * 12, -18 - (j / 3) * 13)
			draw_rect(Rect2(c + offset, Vector2(9, 12 + j % 2 * 5)), Color("eee4c9"))
			draw_rect(Rect2(c + offset + Vector2(2, 3), Vector2(2, 3)), Color("54766d"))
		draw_circle(c, 6, Color("f3d28d"))
		if not regions.is_empty():
			var name = str(regions[i].name)
			var font_size = 17 if size.x > 550 else 14
			var width = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_style_box(label_box(), Rect2(c + Vector2(-width / 2 - 9, 12), Vector2(width + 18, 29)))
			draw_string(font, c + Vector2(-width / 2, 32), name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("f4f0df"))
	if size.y > 200:
		draw_string(font, Vector2(20, 28), "СЕВЕРНЫЙ СОЮЗ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("9cb4af"))
		draw_string(font, Vector2(size.x - 158, size.y - 18), "ПРИБРЕЖНАЯ ЛИГА", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("9cb4af"))

func label_box() -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.11, 0.12, 0.9)
	box.corner_radius_top_left = 5
	box.corner_radius_top_right = 5
	box.corner_radius_bottom_left = 5
	box.corner_radius_bottom_right = 5
	return box
