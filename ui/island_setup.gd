extends Control

signal start_requested(world_seed: int, points: Array)
signal dismissed

const Symbol = preload("res://ui/resource_symbol.gd")
const TITLES = ["Поля", "Электросеть", "Казна"]
const FORECAST_KEYS = ["harvest", "power", "treasury"]
const ICONS = [preload("res://art/map/harvest.svg"), preload("res://art/map/power-station.png")]
const COLORS = [Color("976422"), Color("287b73"), Color("aa6728")]
const SURFACES = [Color("f8edcf"), Color("e0efea"), Color("f9e9dc")]
const INK = Color("173a40")
const MUTED = Color("465e64")

var world_seed: int
var points: Array
var initial_forecast: Dictionary
var replacing = false
var first_harvest = false
var editing = false
var ocean = ShaderMaterial.new()
var sheet = PanelContainer.new()
var body = VBoxContainer.new()
var code = Label.new()
var budget = Label.new()
var summary_labels: Array[Label] = []
var change_labels: Array[Label] = []
var pips: Array[HBoxContainer] = []
var minus: Array[Button] = []
var plus: Array[Button] = []
var edit_button: Button
var play_button: Button
var error_label = Label.new()
var confirm = ConfirmationDialog.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	reset_points()
	var sea = ColorRect.new()
	ocean.shader = preload("res://ui/title_sea.gdshader")
	ocean.set_shader_parameter("island",preload("res://art/atlas-island.png"))
	sea.material = ocean
	sea.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(sea)
	sea.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	add_child(sheet)
	sheet.add_theme_stylebox_override("panel",surface(Color("fffaf0"),16,14))
	var frame = VBoxContainer.new()
	sheet.add_child(frame)
	var heading = HBoxContainer.new()
	frame.add_child(heading)
	var title = caption("Старт острова",23,true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	var back = make_button("Назад",func(): dismissed.emit())
	heading.add_child(back)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	frame.add_child(scroll)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(body)
	var seed_row = HBoxContainer.new()
	body.add_child(seed_row)
	code.size_flags_horizontal = SIZE_EXPAND_FILL
	code.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	code.add_theme_color_override("font_color",MUTED)
	seed_row.add_child(code)
	seed_row.add_child(make_button("Другой остров",reroll))
	body.add_child(caption("Первый ход без новых решений",14))
	if first_harvest: body.add_child(caption("После зимы запасы еды пусты.",14))
	for i in TITLES.size(): add_region(i)
	budget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	budget.add_theme_color_override("font_color",INK)
	frame.add_child(budget)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.add_theme_color_override("font_color",Color("963c27"))
	frame.add_child(error_label)
	error_label.hide()
	var footer = HBoxContainer.new()
	frame.add_child(footer)
	edit_button = make_button("Настроить остров",toggle_edit)
	footer.add_child(edit_button)
	play_button = make_button("Играть",request_start)
	play_button.add_theme_font_override("font",GameText.HEADLINE)
	play_button.add_theme_stylebox_override("normal",surface(Color("ffcb69"),12,8))
	play_button.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(play_button)
	confirm.title = "Начать новую игру?"
	confirm.dialog_text = "Новая игра заменит текущее сохранение."
	confirm.ok_button_text = "Начать заново"
	confirm.cancel_button_text = "Отмена"
	add_child(confirm)
	confirm.confirmed.connect(commit_choice)
	resized.connect(layout_screen)
	sheet.minimum_size_changed.connect(layout_screen,CONNECT_DEFERRED)
	body.minimum_size_changed.connect(layout_screen,CONNECT_DEFERRED)
	refresh()
	layout_screen()
	play_button.grab_focus()

func add_region(index: int) -> void:
	var card = PanelContainer.new()
	card.add_theme_stylebox_override("panel",surface(SURFACES[index],12,8))
	body.add_child(card)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	card.add_child(row)
	if index < ICONS.size():
		var art = TextureRect.new()
		art.texture = ICONS[index]
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(34,36)
		row.add_child(art)
	else:
		var coins = Symbol.new()
		coins.kind = "treasury"
		coins.tint = COLORS[index]
		row.add_child(coins)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",1)
	row.add_child(info)
	info.add_child(caption(TITLES[index],17,true))
	var summary = caption("",14)
	info.add_child(summary)
	summary_labels.append(summary)
	var meter = HBoxContainer.new()
	meter.add_theme_constant_override("separation",3)
	info.add_child(meter)
	pips.append(meter)
	for level in IslandOrigin.MAX_LEVEL:
		var pip = ColorRect.new()
		pip.custom_minimum_size = Vector2(12,5)
		pip.size_flags_vertical = SIZE_SHRINK_CENTER
		pip.mouse_filter = MOUSE_FILTER_IGNORE
		meter.add_child(pip)
	var change = caption("",14,true)
	change.autowrap_mode = TextServer.AUTOWRAP_OFF
	meter.add_child(change)
	change_labels.append(change)
	for delta in [-1,1]:
		var adjust = make_button("−" if delta < 0 else "+",change_level.bind(index,delta))
		adjust.custom_minimum_size = Vector2(44,44)
		adjust.accessibility_name = GameText.format("Снять очко · %s" if delta < 0 else "Вложить очко · %s",TITLES[index])
		row.add_child(adjust)
		if delta < 0: minus.append(adjust)
		else: plus.append(adjust)

func caption(value: String, font_size: int, bold: bool = false) -> Label:
	var line = Label.new()
	line.text = value
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size",font_size)
	line.add_theme_color_override("font_color",INK if bold else MUTED)
	if bold: line.add_theme_font_override("font",GameText.HEADLINE)
	return line

func make_button(value: String, callback: Callable) -> Button:
	var b = Button.new()
	b.text = value
	b.custom_minimum_size.y = 44
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	return b

func surface(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,padding)
	return style

func layout_screen() -> void:
	if not is_inside_tree() or size.x <= 0 or size.y <= 0: return
	var wide = size.x >= 680 and size.x > size.y*1.20
	# Wrapped text in either language can change the required height after a resize.
	var content_height = sheet.get_combined_minimum_size().y + body.get_combined_minimum_size().y + 2
	sheet.size = Vector2(minf(418,size.x-20),minf(content_height,size.y-20))
	var space = size-sheet.size
	sheet.position = Vector2(clampf(size.x*0.06,20,82) if wide else space.x/2,space.y*(0.5 if wide else 0.77))
	var width = minf(size.x-sheet.get_rect().end.x+85,size.y*1.4) if wide else clampf(sheet.position.y*2.3,1,size.x*1.10)
	var extent = Vector2(width,width/1.5)
	var center = Vector2((sheet.get_rect().end.x+size.x)/2,size.y/2) if wide else Vector2(size.x/2,sheet.position.y*0.64)
	var origin = (center-extent*.5)/size
	ocean.set_shader_parameter("island_rect",Vector4(origin.x,origin.y,extent.x/size.x,extent.y/size.y))
	ocean.set_shader_parameter("aspect",size.aspect())
	if confirm.visible: confirm.popup_centered(Vector2i(mini(350,int(size.x)-20),140))

func reroll() -> void:
	var next_seed = randi_range(1,999999999)
	world_seed = next_seed if next_seed != world_seed else world_seed % 999999999 + 1
	reset_points()
	refresh()

func reset_points() -> void:
	points = IslandOrigin.from_seed(world_seed)
	initial_forecast = Simulation.starting_forecast(world_seed,points)

func toggle_edit() -> void:
	if editing: reset_points()
	editing = not editing
	refresh()

func change_level(index: int, delta: int) -> void:
	var draft = points.duplicate()
	draft[index] += delta
	if not editing or not IslandOrigin.valid(draft,false): return
	points = draft
	refresh()

func refresh() -> void:
	var forecast = Simulation.starting_forecast(world_seed,points) if editing else initial_forecast
	var free = IslandOrigin.BUDGET - points.reduce(func(total,level): return total+level,0)
	code.text = tr("Остров № %d") % world_seed
	summary_labels[0].text = tr("Урожай · %d еды") % forecast.harvest
	summary_labels[1].text = tr("Выработка · %d") % forecast.power
	summary_labels[2].text = tr("На старте · %d монет") % forecast.treasury
	for i in points.size():
		summary_labels[i].accessibility_description = tr("Вложено очков · %d из %d") % [points[i],IslandOrigin.MAX_LEVEL]
		var key = FORECAST_KEYS[i]
		var difference = forecast[key] - initial_forecast[key]
		var change = change_labels[i]
		change.visible = editing and difference != 0
		pips[i].custom_minimum_size.y = 18 if editing else 5
		if change.visible:
			change.text = ("+" if difference > 0 else "−") + str(absi(difference))
			change.tooltip_text = tr("К исходному острову · %s") % change.text
			change.accessibility_name = change.tooltip_text
			change.add_theme_color_override("font_color",Color("14664f") if difference > 0 else Color("963c27"))
		for level in IslandOrigin.MAX_LEVEL:
			pips[i].get_child(level).color = COLORS[i] if level < points[i] else Color("bcc4b7")
		minus[i].visible = editing
		minus[i].disabled = points[i] == 0
		plus[i].visible = editing
		plus[i].disabled = free == 0 or points[i] == IslandOrigin.MAX_LEVEL
	budget.visible = editing
	budget.text = tr("Все %d очков вложены · нажми «−»") % IslandOrigin.BUDGET if free == 0 else tr("Свободные очки · %d из %d") % [free,IslandOrigin.BUDGET]
	edit_button.text = "Вернуть исходные" if editing else "Настроить остров"
	play_button.disabled = free != 0
	error_label.hide()

func request_start() -> void:
	if not IslandOrigin.valid(points): return
	if replacing: confirm.popup_centered(Vector2i(mini(350,int(size.x)-20),140))
	else: commit_choice()

func commit_choice() -> void:
	if IslandOrigin.valid(points): start_requested.emit(world_seed,points.duplicate())

func show_error(error: String) -> void:
	error_label.text = GameText.message(error)
	error_label.show()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not confirm.visible:
		get_viewport().set_input_as_handled()
		dismissed.emit()
