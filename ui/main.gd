extends Control

const Mood = preload("res://ui/country_mood.gd")
const Security = preload("res://core/security.gd")
const MapView = preload("res://ui/world_map.gd")
const Explain = preload("res://ui/explanations.gd")
const Symbol = preload("res://ui/resource_symbol.gd")
const BudgetBars = preload("res://ui/budget_bars.gd")
const INK = Color("193c50")
const MUTED = Color("546c79")
const ACCENT = Color("965819")
const GREEN = Color("17785f")
var session = GameSession.new(42)
var selected_region = 0
var current_tab = 0
var seed_text = "42"
var status_text = "Начните с одного проекта. Выборы вступают в силу после завершения квартала."
var status_error = false
var root_box: VBoxContainer
var content_margin: MarginContainer
var world_map
var narrow = false
var compact = false
var seed_input: LineEdit
var next_button: Button
var report_dialog: AcceptDialog
var report_content: RichTextLabel
var confirm_new: ConfirmationDialog
var capture_path = ""
var ui_test = false
var render_busy = false
var narrow_page = 0
var main_scroll: ScrollContainer
var policy_page = 0
var forecast_result: Dictionary = {}
var future_overlay: Control
var endgame_view = false
var guide_view = false
var war_view = false
var overlay_kind = ""
var detailed = false
var selected_project = ""
var selected_security = ""

func _ready() -> void:
	# Container layout follows actual available space, including foldable resize events.
	get_window().content_scale_size = Vector2i.ZERO
	update_scale()
	apply_theme()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
		if arg == "--ui-test":
			ui_test = true
		if arg.begins_with("--save-path="):
			session.save_path = arg.trim_prefix("--save-path=")
		if arg == "--endgame-view":
			endgame_view = true
		if arg == "--guide-view":
			guide_view = true
		if arg == "--budget-view":
			current_tab = 1
			narrow_page = 2
		if arg == "--security-view":
			current_tab = 3
			narrow_page = 4
		if arg == "--war-view":
			war_view = true
			current_tab = 3
			narrow_page = 4
	narrow = size.x < 1000
	compact = size.x < 520
	resized.connect(on_resize)
	confirm_new = ConfirmationDialog.new()
	confirm_new.title = "Начать новый мир?"
	confirm_new.dialog_text = "Текущая партия будет сохранена перед началом нового мира."
	confirm_new.confirmed.connect(new_world)
	add_child(confirm_new)
	report_dialog = AcceptDialog.new()
	report_dialog.title = "Будущее страны"
	report_dialog.ok_button_text = "Вернуться в страну"
	report_dialog.get_label().hide()
	report_content = RichTextLabel.new()
	report_content.scroll_active = true
	report_content.bbcode_enabled = false
	report_content.custom_minimum_size = Vector2(240, 120)
	report_dialog.add_child(report_content)
	add_child(report_dialog)
	get_tree().auto_accept_quit = false
	render()
	if endgame_view:
		for i in range(20):
			if not session.state.event.is_empty():
				session.queue_command({"type":"event","id":session.state.event.id,"choice":"wait"})
			session.advance()
		render()
		show_epilogue()
	if guide_view: show_guide()
	if war_view:
		for action in ["recruit","recruit","recruit","train","campaign"]:
			if not session.state.event.is_empty():
				assert(session.queue_command({"type":"event","id":session.state.event.id,"choice":"wait"}).is_empty())
			assert(session.queue_command({"type":"security","action":action}).is_empty())
			assert(session.advance().is_empty())
		selected_security = "train"
		render()
	if ui_test:
		call_deferred("run_ui_test")
	elif not capture_path.is_empty():
		call_deferred("capture_and_exit")

func update_scale() -> void:
	var factor = clampf(float(get_window().size.x) / 1500.0, 1.0, 1.7)
	if absf(get_window().content_scale_factor - factor) > 0.01:
		get_window().content_scale_factor = factor

func on_resize() -> void:
	update_scale()
	var new_narrow = size.x < 1000
	var new_compact = size.x < 520
	if (new_narrow != narrow or new_compact != compact) and is_instance_valid(root_box):
		if new_narrow:
			narrow_page = current_tab + 1
		narrow = new_narrow
		compact = new_compact
		render.call_deferred()
		if is_instance_valid(future_overlay):
			if overlay_kind == "guide": show_guide.call_deferred()
			else: show_epilogue.call_deferred()
	if is_instance_valid(report_dialog) and report_dialog.visible:
		report_dialog.popup_centered(Vector2i(mini(760, int(size.x) - 40), mini(550, int(size.y) - 40)))

func apply_theme() -> void:
	var t = Theme.new()
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_color("font_disabled_color", "Button", Color("75838b"))
	t.set_stylebox("normal", "Button", box(Color("e5eef3"), 7, 12))
	t.set_stylebox("hover", "Button", box(Color("d3e5ef"), 7, 12))
	t.set_stylebox("pressed", "Button", box(Color("bdd8e7"), 7, 12))
	t.set_stylebox("disabled", "Button", box(Color("eef1f3"), 7, 12))
	var focus = box(Color(0,0,0,0), 7, 0)
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("normal", "LineEdit", box(Color("e5eef3"), 6, 10))
	t.set_color("font_color", "LineEdit", INK)
	t.set_stylebox("panel", "AcceptDialog", box(Color("ffffff"), 10, 24))
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 12)
	t.set_constant("h_separation", "GridContainer", 12)
	t.set_constant("v_separation", "GridContainer", 10)
	theme = t

func box(color: Color, radius: int = 10, padding: int = 18) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

func label(text: String, font_size: int = 17, color: Color = INK, wrap: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func button(text: String, action: Callable, important: bool = false) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	if important:
		b.add_theme_stylebox_override("normal", box(Color("ffcb66"), 7, 14))
		b.add_theme_stylebox_override("hover", box(Color("ffda91"), 7, 14))
		b.add_theme_color_override("font_color", Color("172b32"))
		b.add_theme_color_override("font_hover_color", Color("172b32"))
	return b

func panel(parent: Node, color: Color = Color("ffffff")) -> VBoxContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, 10, 10 if narrow else 18))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v = VBoxContainer.new()
	p.add_child(v)
	return v

func render() -> void:
	if render_busy:
		return
	render_busy = true
	if is_instance_valid(content_margin):
		remove_child(content_margin)
		content_margin.queue_free()
	content_margin = MarginContainer.new()
	content_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		content_margin.add_theme_constant_override("margin_" + edge, 10 if narrow else 28)
	add_child(content_margin)
	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	content_margin.add_child(outer)
	var scroll = ScrollContainer.new()
	main_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 8 if narrow else 18)
	scroll.add_child(root_box)
	var header = HBoxContainer.new()
	root_box.add_child(header)
	var title = VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	title.add_child(label("ДОЛГИЙ ГОРИЗОНТ", 20 if narrow else 26, INK))
	if not narrow and detailed:
		title.add_child(label("Развивайте страну. Думайте на годы вперёд.", 15, MUTED))
	if not compact:
		header.add_child(label("ПРОТОТИП / 0.4" if narrow else "ЭКОНОМИЧЕСКИЙ ПРОТОТИП  /  0.4", 11, ACCENT))
	var s = session.state
	var view = session.preview()
	forecast_result = session.forecast() if s.turn < Catalog.MAX_TURNS else {"ok": false, "error": "Кампания завершена."}
	render_status(root_box)
	if narrow:
		var navigation = GridContainer.new()
		navigation.columns = 3
		root_box.add_child(navigation)
		for i in range(5):
			var page_index = i
			var b = button(["Карта", "Развитие", "Бюджет", "События!" if not s.event.is_empty() else "События", "Соседи"][i], func(): narrow_page = page_index; current_tab = maxi(0,page_index-1); render(), narrow_page == i)
			b.add_theme_font_size_override("font_size",14)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			navigation.add_child(b)
		var detail_button = button("Скрыть" if detailed else "Детали",func(): detailed = not detailed; render(),detailed)
		detail_button.add_theme_font_size_override("font_size",14)
		navigation.add_child(detail_button)
	if detailed and ((not narrow and current_tab in [0,2]) or (narrow and narrow_page == 0)):
		render_advisor(root_box)
	var body: Container = VBoxContainer.new() if narrow else HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	root_box.add_child(body)
	var left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	body.add_child(left)
	left.visible = (not narrow and current_tab in [0,2]) or (narrow and narrow_page == 0)
	var map_panel = panel(left)
	var map_header = HBoxContainer.new()
	map_panel.add_child(map_header)
	map_header.visible = not narrow
	var heading = label("ВАША СТРАНА", 14, ACCENT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_header.add_child(heading)
	map_header.add_child(label("Мир № %d" % s.seed, 13, MUTED))
	world_map = MapView.new()
	world_map.custom_minimum_size.y = 245 if narrow else clampf(size.y*0.28,190,300)
	world_map.set_regions(view.regions, selected_region)
	world_map.region_selected.connect(select_region)
	map_panel.add_child(world_map)
	if detailed: map_panel.add_child(label("Выберите регион. Здания условно показывают специализацию.", 12, MUTED, true))
	var regions_row: Container = HBoxContainer.new()
	map_panel.add_child(regions_row)
	for r in s.regions:
		var id = int(r.id)
		var b = button((["Поля","Город","Порт"][id]) if compact else r.name, func(): select_region(id), id == selected_region)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		regions_row.add_child(b)
	render_needs(left)
	var goods_panel = panel(left)
	goods_panel.get_parent().visible = detailed
	goods_panel.add_child(label("ЗАПАСЫ И ПОТОКИ", 13, ACCENT))
	var goods = GridContainer.new()
	goods.columns = 2 if narrow else 3
	goods_panel.add_child(goods)
	for good in Catalog.GOODS:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		goods.add_child(cell)
		var good_key = good
		icon_heading(cell, good, Catalog.GOOD_NAMES[good])
		var value_text = str(view.stocks[good])
		if good in ["energy", "services"]:
			value_text = "Нет отчёта"
			if not s.report.is_empty():
				value_text = "%d / %d" % ([s.report.energy_available, s.report.energy_need] if good == "energy" else [s.report.services_sold, s.report.service_need])
		cell.add_child(button(value_text, func(): show_resource(good_key)))
		cell.add_child(label("Доступно / нужно" if good == "energy" else ("Куплено / нужно" if good == "services" else "На складе · ед."), 12, MUTED, true))
	goods_panel.add_child(label("Нажмите на число: источник, расход и плательщик. Склады учитывают подготовленные решения; энергия и услуги относятся к последнему кварталу.", 13, MUTED, true))
	var right = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 0 if narrow else 355
	body.add_child(right)
	right.visible = not narrow or narrow_page != 0
	var tabs = HBoxContainer.new()
	right.add_child(tabs)
	tabs.visible = not narrow
	for i in range(4):
		var index = i
		var b = button(["Развитие", "Бюджет", "События!" if not s.event.is_empty() else "События", "Соседи"][i], func(): current_tab = index; render(), current_tab == i)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		tabs.add_child(b)
	var detail = panel(right)
	match current_tab:
		0: render_region(detail, view)
		1: render_policy(detail, view)
		2: render_event(detail, s)
		3: render_security(detail,view)
	if not s.event.is_empty() and current_tab != 2:
		var event_button = button("Событие требует ответа", func(): current_tab = 2; narrow_page = 3; render())
		event_button.add_theme_font_size_override("font_size", 14)
		right.add_child(event_button)
	var actions = panel(outer, Color("dcece9"))
	if detailed or status_error:
		actions.add_child(label(status_text, 13 if narrow else 15, Color("ad482e") if status_error else GREEN, true))
	if forecast_result.ok:
		var f = forecast_result.planned
		actions.add_child(label("После хода: казна %d → %d (%+d) · долг %d" % [s.treasury, f.treasury, f.report.balance, f.debt], 14, ACCENT, true))
	var action_row: Container = VBoxContainer.new() if compact else HBoxContainer.new()
	actions.add_child(action_row)
	var decision_row: Container = HBoxContainer.new() if compact else action_row
	if compact: action_row.add_child(decision_row)
	var pending = label(("Выборов: %d" if narrow else "Решений к исполнению: %d") % session.queued.size(), 14, MUTED)
	pending.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	decision_row.add_child(pending)
	var undo = button("Отменить" if narrow else "Отменить выборы", func(): session.queued.clear(); show_status("Все неподтверждённые решения отменены."))
	undo.disabled = session.queued.is_empty()
	decision_row.add_child(undo)
	next_button = button(("Завершить квартал" if compact else "Завершить квартал  →") if s.turn < Catalog.MAX_TURNS else "Посмотреть итоги", next_turn if s.turn < Catalog.MAX_TURNS else show_epilogue, true)
	action_row.add_child(next_button)
	var journal = panel(root_box)
	journal.get_parent().visible = detailed
	journal.add_child(label("ЧТО ПРОИСХОДИТ И ПОЧЕМУ", 13, ACCENT))
	for line in s.log:
		journal.add_child(label("• " + line, 15, MUTED, true))
	var footer: Container = GridContainer.new() if narrow else HBoxContainer.new()
	if narrow:
		footer.columns = 1 if compact else 3
	root_box.add_child(footer)
	footer.add_child(button("Как играть", show_guide))
	if not narrow: footer.add_child(button("Свернуть детали" if detailed else "Показать детали",func(): detailed = not detailed; render()))
	footer.add_child(button("Сохранить", save_game))
	footer.add_child(button("Загрузить", load_game))
	footer.add_child(button("Итоги и будущее", show_epilogue))
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	seed_input = LineEdit.new()
	seed_input.text = seed_text
	seed_input.placeholder_text = "Код мира"
	seed_input.custom_minimum_size.x = 90
	seed_input.max_length = 9
	seed_input.text_changed.connect(func(value): seed_text = value)
	footer.add_child(seed_input)
	footer.add_child(button("Новый мир", func(): confirm_new.popup_centered(Vector2i(440, 160))))
	render_busy = false

func render_status(parent: Node) -> void:
	var s = session.state
	var mood = Mood.assess(s)
	var v = panel(parent)
	var row = HBoxContainer.new()
	v.add_child(row)
	var face = Mood.new()
	face.score = mood.score
	row.add_child(face)
	var words = VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(words)
	var status = button(mood.name,show_mood)
	status.add_theme_font_size_override("font_size",16)
	words.add_child(status)
	words.add_child(label(mood.reason,13,MUTED,true))
	if not narrow:
		row.add_child(button("Казна %d\nДолг %d" % [s.treasury,s.debt],func(): open_budget(0)))
		row.add_child(label("Квартал %d/20" % mini(20,s.turn+1),16,MUTED))
	else:
		var numbers = HBoxContainer.new()
		v.add_child(numbers)
		var cash = button("Казна %d · долг %d" % [s.treasury,s.debt],func(): open_budget(0))
		cash.add_theme_font_size_override("font_size",14)
		cash.size_flags_horizontal = SIZE_EXPAND_FILL
		numbers.add_child(cash)
		numbers.add_child(label("%d/20" % mini(20,s.turn+1),14,MUTED))

func show_mood() -> void:
	var s = session.state
	var mood = Mood.assess(s)
	show_text("Почему такой смайлик?", "%s\nСлабое место: %s.\n\nУсловия жизни: %d/100\nСостояние объектов: %d/100\nКазна: %d · долг: %d\nОтношения с соседом: %d/100\nАрмия: %d · дисциплина: %d/100\n\nСмайлик — сигнал по самому слабому из четырёх направлений: жизнь, объекты, финансы, безопасность. Он не заменяет индекс благополучия.\n\nФинансы: 100 минус долг/3; при казне меньше 30 оценка не выше 35. Безопасность: 25 во время войны или при беспорядках армии; 40 при отношениях ниже 35; иначе 100.\n\nОт 70 — улыбка; 40–69 — внимание; ниже 40 — тревога. Это подсказка модели, не оценка реальной страны." % [mood.name,mood.reason,s.wellbeing,Simulation.average(s,"condition"),s.treasury,s.debt,s.security.relations,s.security.army,s.security.discipline])

func render_security(v: VBoxContainer, view: Dictionary) -> void:
	var m = view.security
	v.add_child(label("Соседняя страна",24,INK,true))
	var action_parent = v
	if not narrow:
		var columns = HBoxContainer.new()
		columns.add_theme_constant_override("separation",28)
		v.add_child(columns)
		v = VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		columns.add_child(v)
		action_parent = VBoxContainer.new()
		action_parent.size_flags_horizontal = SIZE_EXPAND_FILL
		columns.add_child(action_parent)
	v.add_child(label("Идёт кампания" if m.war else ("Торговый партнёр" if m.relations >= 80 else "Мир · отношения требуют внимания" if m.relations < 35 else "Мир · нейтральные отношения"),16,ACCENT,true))
	var grid = GridContainer.new()
	grid.columns = 3
	v.add_child(grid)
	for item in [["Армия",m.army,60],["Дисциплина",m.discipline,100],["Отношения",m.relations,100]]:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(cell)
		progress_row(cell,item[0],item[1],item[2],GREEN)
	v.add_child(label("Боеспособность %d · военное содержание %d/кв." % [Security.strength(view),Security.upkeep(view)],16,INK,true))
	if m.war:
		progress_row(v,"Кампания %d/4 · цель" % m.elapsed,m.progress,55,Color("cb7951"))
		v.add_child(label("Мощности товаров −20% · импорт −50% · потери 3/кв.",15,ACCENT,true))
	elif m.relations < 35:
		v.add_child(label("Риск налёта: нужна боеспособность от 18 или переговоры",15,ACCENT,true))
	if m.army >= 8 and m.discipline < 40:
		v.add_child(label("Беспорядки армии: обучение или возвращение солдат к работе",15,Color("ad482e"),true))
	v = action_parent
	var cards = GridContainer.new()
	cards.columns = 2
	v.add_child(cards)
	for key in Security.ACTIONS:
		var action_key = key
		var d = Security.ACTIONS[key]
		var short_name = {"recruit":"Набор","train":"Обучение","talk":"Переговоры","campaign":"Кампания","ceasefire":"Перемирие","reintegrate":"К мирной жизни"}[key]
		var b = button("%s\n%d денег" % [short_name,d.cost],func(): selected_security = action_key; render(),selected_security == key)
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		cards.add_child(b)
	if not selected_security.is_empty():
		var d = Security.ACTIONS[selected_security]
		var info = panel(v,Color("fff0dc") if selected_security == "campaign" else Color("e4eff8"))
		info.add_child(label(d.effect,18,INK,true))
		info.add_child(label(d.detail,15,MUTED,true))
		# Replacement of a queued security decision is validated against the other commands.
		var candidate = session.state.duplicate(true)
		for c in session.queued:
			if c.type != "security": Simulation.command(candidate,c)
		var error = Security.validate(candidate,selected_security)
		var choice = button("Подготовить решение",func(): queue({"type":"security","action":selected_security}),true)
		choice.disabled = not error.is_empty() or session.state.turn >= Catalog.MAX_TURNS
		info.add_child(choice)
		if not error.is_empty(): info.add_child(label(error,14,ACCENT,true))
	for c in session.queued:
		if c.type == "security": v.add_child(label("Выбрано: " + Security.ACTIONS[c.action].name,15,GREEN,true))
	if not session.state.report.is_empty(): v.add_child(label(session.state.security.last,14,MUTED,true))
	v.add_child(button("Баланс и правила угрозы",func(): show_text("Сила, мир и экономика", "Выберите одно решение безопасности за квартал. Стройки и бюджет можно менять одновременно.\n\nПереговоры: отношения +15. От 80 предприятия получают 5 за экспорт материала вместо 4.\n\nОборона: боеспособность = армия × дисциплина / 100. При отношениях ниже 35 и боеспособности ниже 18 раз в 4 квартала возможен налёт: состояние приграничного региона −6. В этой модели он происходит по этому правилу, без случайного броска. После кампании или прекращения огня действует пауза 8 кварталов.\n\nКампания: 4 квартала, прогресс каждого хода = (боеспособность −18)/2 +12, в пределах 3–30. От 55 при ненулевой армии — успех: 24 материала и 4 оборудования со склада. Каждый ход армия теряет 3, дисциплина −6. При поражении состояние региона −8.\n\nМирная армия теряет 1 дисциплины за квартал. Если обязательства не оплачены — ещё −8. При армии от 8 и дисциплине ниже 40 беспорядки снижают состояние региона на 3 каждый квартал. Возвращение солдат снижает армию на 12, дисциплина +10.\n\nАрмия требует денег даже после победы. Сосед пока моделируется этими правилами: тактики и присоединения территорий нет.")))

func stat_card(parent: Node, title: String, value: String, subtitle: String, color: Color, action: Callable = Callable()) -> void:
	var v = panel(parent)
	v.get_parent().add_theme_stylebox_override("panel", box(Color.WHITE, 10, 12))
	v.add_theme_constant_override("separation", 4)
	v.add_child(label(title, 11, MUTED))
	if action.is_valid():
		var b = button(value, action)
		b.custom_minimum_size.y = 40
		b.add_theme_stylebox_override("normal", box(Color("e5eef3"), 7, 4))
		b.add_theme_font_size_override("font_size", 25)
		b.add_theme_color_override("font_color", color)
		v.add_child(b)
	else:
		v.add_child(label(value, 27, color))
	v.add_child(label(subtitle, 11, MUTED, true))

func render_region(v: VBoxContainer, view: Dictionary) -> void:
	var r = view.regions[selected_region]
	v.add_child(label(r.name,24,INK,true))
	var gauges = GridContainer.new()
	gauges.columns = 3
	v.add_child(gauges)
	for item in [["Дороги",r.access],["Объекты",r.condition],["Навыки",r.education]]:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		gauges.add_child(cell)
		progress_row(cell,item[0],item[1],100,GREEN)
	var busy = false
	for p in view.projects:
		if int(p.region) == selected_region:
			busy = true
			var started = false
			for existing in session.state.projects:
				if existing.region == selected_region: started = true
			v.add_child(label(("Строится: " if started else "В плане: ") + "%s · %d кв." % [Catalog.PROJECTS[p.key].name,p.remaining],16,ACCENT,true))
	var cards = GridContainer.new()
	cards.columns = 2
	v.add_child(cards)
	var titles = {"power":"Энергия","roads":"Дороги","school":"Колледж","repair":"Ремонт"}
	for key in Catalog.PROJECTS:
		var project_key = key
		var d = Catalog.PROJECTS[key]
		var b = button("%s\n%d денег" % [titles[key],d.cost],func(): selected_project = project_key; render(),selected_project == key)
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.disabled = busy or session.state.turn >= Catalog.MAX_TURNS
		if selected_project != key:
			b.add_theme_stylebox_override("normal",box({"power":Color("fff0cd"),"roads":Color("deedf8"),"school":Color("eae1f6"),"repair":Color("ddf0e4")}[key],8,12))
		cards.add_child(b)
	if not selected_project.is_empty():
		var d = Catalog.PROJECTS[selected_project]
		var info = panel(v,Color("e4eff8"))
		info.add_child(label(d.description,16,INK,true))
		info.add_child(label("Сейчас: −%d денег · %d материалов · %d оборудования\nСрок %d кв. · затем содержание %d/кв." % [d.cost,d.materials,d.equipment,d.turns,d.upkeep],14,MUTED,true))
		var build = button("Подготовить проект",func(): queue({"type":"project","project":selected_project,"region":selected_region}),true)
		build.disabled = busy or session.state.turn >= Catalog.MAX_TURNS
		info.add_child(build)
	elif not busy:
		v.add_child(label("Выберите, что улучшить",15,MUTED))
	if detailed: v.add_child(label(r.last_limit,14,MUTED,true))

func render_policy(outer_v: VBoxContainer, view: Dictionary) -> void:
	var v = outer_v
	v.add_child(label("Бюджет страны", 23))
	var pages = GridContainer.new()
	pages.columns = 2 if narrow else 4
	v.add_child(pages)
	for i in range(4):
		var index = i
		var b = button(["Налоги / выплаты", "Торговля", "Долг", "Отчёт"][i], func(): policy_page = index; render(), policy_page == i)
		b.add_theme_font_size_override("font_size", 14)
		pages.add_child(b)
	if policy_page == 3:
		render_budget_report(v)
		return
	var forecast_panel = v
	if not narrow:
		var columns = HBoxContainer.new()
		columns.add_theme_constant_override("separation", 36)
		v.add_child(columns)
		v = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(v)
		forecast_panel = VBoxContainer.new()
		forecast_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(forecast_panel)
	if policy_page == 0:
		v.add_child(label("Налог с зарплат · сейчас %d%%" % session.state.tax, 16, ACCENT))
		var taxes = HBoxContainer.new()
		v.add_child(taxes)
		for rate in [10, 20, 30]:
			var value = rate
			taxes.add_child(button("%d%%" % rate, func(): queue({"type": "tax", "value": value}), view.tax == rate))
		v.add_child(label("Больше налог → больше казне, меньше жителям",14,MUTED,true))
		v.add_child(label("Социальные выплаты · план на квартал", 16, ACCENT, true))
		var support_row = HBoxContainer.new()
		v.add_child(support_row)
		for amount in [0, 15, 35]:
			var value = amount
			support_row.add_child(button(str(amount), func(): queue({"type": "support", "value": value}), view.support_limit == amount))
		v.add_child(label("Из казны → жителям на покупки, каждый квартал",14,MUTED,true))
	elif policy_page == 1:
		var options = {"balanced": "Только базовое топливо", "food": "+ Импорт продовольствия", "exports": "+ Экспорт материалов"}
		for key in options:
			var value = key
			v.add_child(button(options[key], func(): queue({"type": "trade", "value": value}), view.trade == key))
		v.add_child(label("Режимы взаимоисключающие. Предприятия оплачивают импорт; выручка экспорта тоже поступает предприятиям.", 14, MUTED, true))
		v.add_child(button("Откуда берётся топливо?", func(): show_resource("fuel")))
		if forecast_result.ok:
			var r = forecast_result.planned.report
			var price = int(r.get("material_price",4))
			v.add_child(label("Ожидаемые поставки\nТопливо: %d × 2 = %d денег предприятий.\nЕда: %d × 3 = %d денег предприятий.\nЭкспорт: %d материалов × %d = %d выручки предприятий." % [r.imports.fuel, r.imports.fuel * 2, r.imports.food, r.imports.food * 3, r.exports.materials, price, r.exports.materials * price], 15, INK, true))
			v.add_child(label("Прямой доход казны от экспорта: 0. В бюджет поступает отдельный сбор с прироста денег предприятий. Резерв материалов для обычного экспорта — 25.", 14, MUTED, true))
			if view.trade == "exports" and r.exports.materials == 0:
				v.add_child(label("Продажи не ожидаются: после производства нет материалов сверх резерва.", 15, ACCENT, true))
	elif policy_page == 2:
		v.add_child(label("Долг сейчас %d · после решений %d / 300" % [session.state.debt, view.debt], 16, ACCENT, true))
		var loans = GridContainer.new()
		loans.columns = 2
		v.add_child(loans)
		for amount in [25, 50]:
			var value = amount
			var b = button("Занять %d" % amount, func(): queue({"type": "borrow", "amount": value}))
			b.disabled = view.debt + amount > 300
			loans.add_child(b)
		for amount in [25, mini(int(view.debt), int(view.treasury))]:
			var value = amount
			var b = button("Погасить %d" % amount, func(): queue({"type": "repay", "amount": value}))
			b.disabled = amount <= 0 or amount > view.debt or amount > view.treasury
			loans.add_child(b)
		v.add_child(label("Заём добавляет деньги и долг, но не доход. Можно сначала занять, затем подготовить стройку. Проценты: 5% за квартал, округление вверх. Ручной заём облагается уже в этом квартале; основной долг погашаете сами.", 14, MUTED, true))
		v.add_child(button("Автозаём: " + ("ВКЛ" if view.auto_credit else "ВЫКЛ"), func(): queue({"type": "auto_credit", "value": not view.auto_credit}), view.auto_credit))
		v.add_child(label("Автоматически покрывает только содержание и проценты, в пределах долга 300. Выплаты и стройки не покрывает. Если выключить и денег не хватит, инфраструктура будет изнашиваться быстрее.", 14, MUTED, true))
	render_forecast(forecast_panel)

func open_budget(page_index: int) -> void:
	current_tab = 1
	narrow_page = 2
	policy_page = page_index
	render()

func render_forecast(v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	v.add_child(label("ПОСЛЕ ЗАВЕРШЕНИЯ КВАРТАЛА", 14, ACCENT))
	if not forecast_result.ok:
		v.add_child(label(forecast_result.error, 15, MUTED, true))
		return
	var a = forecast_result.baseline
	var b = forecast_result.planned
	var r = b.report
	v.add_child(label("Казна %d → %d" % [session.state.treasury, b.treasury], 29, INK, true))
	var operating = r.taxes - r.upkeep - r.support - r.interest
	v.add_child(label("Текущий бюджет: %+d за квартал" % operating, 18, GREEN if operating >= 0 else Color("ad482e"), true))
	v.add_child(label("Налоги минус содержание, выплаты и проценты. Стройки и займы показаны отдельно.", 14, MUTED, true))
	var bars = BudgetBars.new()
	bars.report = r
	v.add_child(bars)
	if r.command_spending or r.manual_borrowed or r.repaid or r.borrowed:
		v.add_child(label("Разовые решения −%d · займы +%d\nПогашение −%d · долг после хода %d" % [r.command_spending, r.manual_borrowed + r.borrowed, r.repaid, b.debt], 15, INK, true))
	if r.support < r.support_limit or r.unmet > 0:
		v.add_child(label("Недофинансирование: выплаты %d из %d; обязательства не оплачены на %d." % [r.support, r.support_limit, r.unmet], 15, Color("ad482e"), true))
	if forecast_result.baseline_available:
		v.add_child(label("Сравнение: текущий курс → выбранные решения\nКазна %d → %d (%+d)\nДеньги жителей %d → %d (%+d)\nБлагополучие %d → %d / 100" % [a.treasury, b.treasury, b.treasury-a.treasury, a.households, b.households, b.households-a.households, a.wellbeing, b.wellbeing], 15, GREEN, true))
	else:
		v.add_child(label("Сравнение с текущим курсом недоступно: без подготовленного финансирования нельзя оплатить выбранный ответ на событие. Прогноз пакета выше рассчитан.", 15, ACCENT, true))
	v.add_child(label("Прогноз без новых случайных событий. Подробная сверка — в «Отчёте».",14,MUTED,true))

func budget_lines(r: Dictionary) -> String:
	return "Было в казне: %d\nНалог с зарплат: +%d\nСбор с прироста денег предприятий: +%d\nСодержание: −%d\nСоциальные выплаты: −%d (план %d)\nПроценты: −%d (начислено %d)\nСтройки и ответы на события: −%d\nРучные займы: +%d\nАварийный заём: +%d\nПогашение основной суммы: −%d\nОсталось: %d · изменение %+d" % [r.treasury_open, r.income_tax, r.business_levy, r.upkeep, r.support, r.support_limit, r.interest, r.interest_due, r.command_spending, r.manual_borrowed, r.borrowed, r.repaid, r.treasury_close, r.balance]

func render_budget_report(v: VBoxContainer) -> void:
	if not session.state.report.is_empty():
		v.add_child(label("ФАКТ · последний квартал", 15, ACCENT))
		v.add_child(label(budget_lines(session.state.report), 16, INK, true))
		v.add_child(label("Военные обязательства в составе содержания: %d" % session.state.report.get("security_upkeep",0),14,MUTED,true))
	else:
		v.add_child(label("Фактический отчёт появится после хода.", 15, MUTED, true))
	if forecast_result.ok:
		v.add_child(label("ПРОГНОЗ · выбранный пакет", 15, ACCENT))
		v.add_child(label(budget_lines(forecast_result.planned.report), 16, INK, true))
	v.add_child(label("Все суммы — условные денежные единицы. Сбор предприятий равен 10% положительного изменения их денег за хозяйственную часть квартала; это упрощённая база, не бухгалтерская прибыль. Заём — финансирование, а не заработок.", 14, MUTED, true))
	if not session.state.report.is_empty():
		v.add_child(label("Кто кому платил · факт", 16, ACCENT))
		var names = {"treasury": "Казна", "firms": "Предприятия", "households": "Жители", "external": "Внешний мир"}
		var reasons = {"loan":"Ручной заём", "repayment":"Погашение", "emergency_loan":"Аварийный заём", "fuel_import":"Импорт топлива", "food_import":"Импорт еды", "wages":"Зарплаты", "income_tax":"Налог с зарплат", "upkeep":"Содержание", "interest":"Проценты", "social_support":"Социальные выплаты", "food_purchase":"Покупка еды", "service_purchase":"Покупка услуг", "material_export":"Экспорт материалов", "business_levy":"Сбор предприятий", "event_export":"Экспорт по событию"}
		for e in session.state.report.ledger:
			var reason = reasons.get(e.reason, "Стройка" if e.reason.begins_with("project:") else (Security.ACTIONS[e.reason.trim_prefix("security:")].name if e.reason.begins_with("security:") else "Ответ на событие"))
			v.add_child(label("%s: %s → %s · %d" % [reason, names[e.from], names[e.to], e.amount], 14, MUTED, true))

func show_text(title: String, text: String) -> void:
	report_dialog.title = title
	report_content.text = text
	report_content.scroll_to_line(0)
	report_dialog.popup_centered(Vector2i(mini(720, int(size.x)-30), mini(560, int(size.y)-30)))

func show_resource(good: String, use_forecast: bool = false) -> void:
	if good == "services":
		show_living(use_forecast)
		return
	var s = session.state
	var r = s.report
	var heading = "ФАКТ · последний квартал"
	if (r.is_empty() or use_forecast) and forecast_result.ok:
		r = forecast_result.planned.report
		heading = "ПРОГНОЗ · следующий квартал"
	var text = heading + "\n\n"
	if good == "energy":
		if not r.is_empty():
			text += "Доступно %d; нужно %d; не хватает %d.\n\n" % [r.energy_available, r.energy_need, maxi(0,r.energy_need-r.energy_available)]
		text += "Энергия производится станциями каждый квартал и не хранится. Выпуск зависит от мощности, состояния станций, топлива и действующих событий. Нехватка энергии ограничивает выпуск еды, материалов и услуг. Большой запас топлива не заменяет исправные станции."
	else:
		text += "На складе сейчас: %d ед.\nПосле подготовленных решений: %d ед.\n\n" % [s.stocks[good], session.preview().stocks[good]]
		if not r.is_empty():
			text += "Начало %d · решения %+d\nИзвне +%d · производство +%d\nРасход −%d · экспорт −%d\nКонец квартала: %d ед.\n\n" % [r.opening[good], r.command_stock_delta[good], r.imports[good], r.produced[good], r.used[good], r.exports[good], r.closing[good]]
		if good == "fuel":
			text += "Источник — внешние поставщики; своей добычи пока нет. Во всех торговых режимах предприятия покупают до 18 ед. по 2. Объём ограничен их деньгами, событиями и войной. Платят предприятия, прямой расход казны — 0. Топливо расходуют электростанции."
		elif good == "materials":
			text += "Производятся промышленностью. Нужны для оборудования и строек. Экспорт — до 20 по 4 (по 5 при отношениях от 80 в мирное время), с резервом 25. Выручка идёт предприятиям. Поступления извне также включают трофеи успешной кампании."
		elif good == "food":
			text += "Еду производят аграрные предприятия; возможен импорт. Жители покупают по 2 за единицу в пределах денег и предложения. Нехватка еды снижает благополучие."
		else:
			text += "Из 2 материалов производится 1 оборудование, максимум 5 за квартал. Используются материалы, доступные после решений и до производства. Оборудование нужно для строек."
	show_text(Catalog.GOOD_NAMES[good], text)

func show_living(use_forecast: bool = false) -> void:
	var s = session.state
	var text = "Благополучие сейчас: %d / 100.\n\n" % s.wellbeing
	var r = s.report
	var predicted = (r.is_empty() or use_forecast) and forecast_result.ok
	if predicted: r = forecast_result.planned.report
	if not r.is_empty():
		text += ("ПРОГНОЗ ПОКУПОК\n" if predicted else "ПОСЛЕДНИЙ КВАРТАЛ\n") + "Еда %d из %d · услуги %d из %d.\n" % [r.food_sold, r.food_need, r.services_sold, r.service_need]
		text += "Еда: " + Explain.needs(r,"food") + ".\nУслуги: " + Explain.needs(r,"services") + ".\n\n"
	text += "Индекс постепенно следует за удовлетворением потребностей: еда — 65%, услуги — 35%. Покупки ограничены деньгами жителей и доступными товарами. Налог сокращает деньги, выплаты добавляют их. Если на доступные покупки ещё хватает, индекс не падает просто из-за высокой ставки.\n\nУслуги оказываются каждый квартал и не накапливаются на складе."
	show_text("Условия жизни", text)

func render_event(v: VBoxContainer, s: Dictionary) -> void:
	if s.event.is_empty():
		v.add_child(label("Спокойный квартал", 24))
		v.add_child(label("Сейчас нет события, требующего ответа. Можно сосредоточиться на развитии и подготовке резервов.", 16, MUTED, true))
		return
	var e = s.event
	v.add_child(label(e.title, 23, ACCENT, true))
	v.add_child(label(e.body, 16, INK, true))
	var event_id = str(e.id)
	var help_button = button(e.help + "\nРасход: %d" % e.cost, func(): queue({"type": "event", "id": event_id, "choice": "help"}))
	help_button.custom_minimum_size.y = 65
	v.add_child(help_button)
	v.add_child(button(e.wait, func(): queue({"type": "event", "id": event_id, "choice": "wait"})))
	for c in session.queued:
		if c.type == "event":
			v.add_child(label("Выбрано: " + (e.help if c.choice == "help" else e.wait) + ". Можно изменить до завершения хода.", 14, GREEN, true))

func select_region(index: int) -> void:
	selected_region = index
	current_tab = 0
	narrow_page = 1
	render()

func queue(c: Dictionary) -> void:
	if session.state.turn >= Catalog.MAX_TURNS:
		show_status("Кампания завершена. Посмотрите итоги или создайте новый мир.", true)
		return
	var scroll_position = main_scroll.scroll_vertical if is_instance_valid(main_scroll) else 0
	var error = session.queue_command(c)
	show_status(error if not error.is_empty() else "Решение подготовлено. Можно добавить другие выборы или завершить квартал.", not error.is_empty())
	main_scroll.set_deferred("scroll_vertical", scroll_position)

func show_status(text: String, error: bool = false) -> void:
	status_text = text
	status_error = error
	render()

func next_turn() -> void:
	var error = session.advance()
	if not error.is_empty():
		if not session.state.event.is_empty():
			current_tab = 2
			narrow_page = 3
		show_status(error, true)
		return
	var saved = session.save_game()
	show_status("Квартал завершён. " + ("Партия сохранена." if saved.is_empty() else saved), not saved.is_empty())

func save_game() -> void:
	var error = session.save_game()
	show_status("Партия и подготовленные решения сохранены." if error.is_empty() else error, not error.is_empty())

func load_game() -> void:
	var error = session.load_game()
	if error.is_empty():
		seed_text = str(session.state.seed)
	show_status("Партия восстановлена." if error.is_empty() else error, not error.is_empty())

func new_world() -> void:
	if not seed_text.is_valid_int():
		show_status("Код мира должен быть целым числом.", true)
		return
	var error = session.save_game()
	if not error.is_empty():
		show_status(error + " Новый мир не создан.", true)
		return
	var path = session.save_path
	session = GameSession.new(int(seed_text))
	session.save_path = path
	selected_region = 0
	current_tab = 0
	narrow_page = 0
	show_status("Создан мир № %s. Выберите первый приоритет." % seed_text)

func close_future() -> void:
	if is_instance_valid(future_overlay):
		remove_child(future_overlay)
		future_overlay.queue_free()
		future_overlay = null

func show_epilogue() -> void:
	close_future()
	overlay_kind = "future"
	future_overlay = PanelContainer.new()
	future_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	future_overlay.add_theme_stylebox_override("panel", box(Color("edf3f6"), 0, 16 if narrow else 36))
	add_child(future_overlay)
	var frame = VBoxContainer.new()
	future_overlay.add_child(frame)
	frame.add_child(label("Будущее зависит от следующего решения", 24 if narrow else 32, INK, true))
	frame.add_child(label("Два условных сценария, а не предсказание. Текущая партия и подготовленные решения не изменяются; очередь в расчёт не входит.", 15, MUTED, true))
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var s = session.state
	content.add_child(label("Сейчас · прошло кварталов: %d из 20\nБлагополучие %d/100 · казна %d · долг %d" % [s.turn,s.wellbeing,s.treasury,s.debt], 19, INK, true))
	var columns = GridContainer.new()
	columns.columns = 1 if narrow else 2
	content.add_child(columns)
	for maintain in [false, true]:
		var result = Simulation.epilogue(s, maintain)
		var card = panel(columns, Color("e1f0e9") if maintain else Color("fff0dc"))
		card.add_child(label("С обслуживанием" if maintain else "Без новых ремонтов", 24, GREEN if maintain else ACCENT, true))
		card.add_child(label("Раз в квартал: один ремонт худшего свободного региона с состоянием ниже 70%, если хватает денег и ресурсов." if maintain else "Начатые проекты завершаются. Новых строек и ремонтов нет: инфраструктура постепенно изнашивается.", 16, INK, true))
		for i in range(2):
			var point = result.points[i]
			card.add_child(label("ЧЕРЕЗ %d ЛЕТ" % (5 if i == 0 else 10), 14, MUTED))
			progress_row(card, "Благополучие", point.wellbeing, 100, Color("238b75"))
			progress_row(card, "Состояние объектов", point.condition, 100, Color("418bc0"))
			card.add_child(label("Казна %d · долг %d" % [point.treasury,point.debt], 19, INK, true))
			card.add_child(label("Квалификация: %d / 100" % point.education, 14, MUTED, true))
		card.add_child(label("Ремонтов за 10 лет: %d · разовые затраты: %d\nКварталов с аварийным займом: %d" % [result.repairs,result.repair_spending,result.borrowing_turns], 15, MUTED, true))
	content.add_child(label("Почему результаты различаются? Износ уменьшает выпуск → доступных покупок становится меньше → благополучие снижается. Ремонты поддерживают выпуск, но требуют денег, материалов и постоянного содержания. Это простое правило, а не оптимальная стратегия: при нехватке средств оно тоже может не спасти страну.", 17, INK, true))
	content.add_child(label("В обоих вариантах сохраняются налоги, торговля, выплаты и автозаём. Начатая кампания продолжается, новые решения безопасности не выбираются. Новых электростанций и колледжей, ручных займов и погашений нет; ответы на события — бесплатные. Ремонт: 35 денег, 5 материалов, 1 оборудование; содержание +1 за квартал после завершения. События следуют тому же коду мира.", 14, MUTED, true))
	frame.add_child(button("Вернуться в страну", close_future, true))

func icon_heading(v: Node, kind: String, text: String) -> void:
	var row = HBoxContainer.new()
	v.add_child(row)
	var icon = Symbol.new()
	icon.kind = kind
	icon.tint = {"food":Color("c78b25"),"fuel":Color("758297"),"energy":Color("e1a323"),"materials":Color("cd7154"),"equipment":Color("6578c7"),"services":Color("8f62b4")}.get(kind, GREEN)
	row.add_child(icon)
	row.add_child(label(text, 14, INK, true))

func progress_row(v: Node, text: String, value: int, total: int, color: Color) -> void:
	v.add_child(label(("%d / %d" % [value,total]) if text.is_empty() else ("%s · %d/%d" % [text,value,total]), 16, INK, true))
	var bar = ProgressBar.new()
	bar.max_value = maxi(1,total)
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size.y = 9
	bar.add_theme_stylebox_override("background", box(Color("dce6eb"), 5, 0))
	bar.add_theme_stylebox_override("fill", box(color, 5, 0))
	v.add_child(bar)

func render_needs(parent: Node) -> void:
	var r = session.state.report
	var prediction = r.is_empty() and forecast_result.ok
	if prediction: r = forecast_result.planned.report
	if r.is_empty(): return
	var v = panel(parent)
	v.add_child(label("ПРОГНОЗ ПОТРЕБНОСТЕЙ" if prediction else "ПОСЛЕДНИЙ КВАРТАЛ",12,MUTED))
	var grid = GridContainer.new()
	grid.columns = 3
	v.add_child(grid)
	for item in [["food","Еда",r.food_sold,r.food_need,Color("c8932d")],["services","Услуги",r.services_sold,r.service_need,Color("8b69b4")],["energy","Энергия",r.energy_available,r.energy_need,Color("358bc0")]]:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(cell)
		icon_heading(cell,item[0],item[1])
		progress_row(cell,"",item[2],item[3],item[4])
		var good = item[0]
		var b = button("Почему?",func(): show_resource(good,prediction))
		b.add_theme_font_size_override("font_size",14)
		cell.add_child(b)
		if detailed and good != "energy": cell.add_child(label(Explain.needs(r,good),14,MUTED,true))

func render_advisor(parent: Node) -> void:
	var r = forecast_result.planned.report if forecast_result.ok else session.state.report
	var tip_state = session.state.duplicate(true)
	if forecast_result.ok: tip_state.event = {}
	var tip = Explain.priority(tip_state,r)
	var v = panel(parent, Color("e0eef8"))
	var layout: Container = VBoxContainer.new() if narrow else HBoxContainer.new()
	v.add_child(layout)
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(words)
	words.add_child(label(("ПЕРЕД ХОДОМ" if forecast_result.ok else "СИТУАЦИЯ В СТРАНЕ") + " · " + tip.title, 18, INK, true))
	words.add_child(label(tip.body, 14 if compact else 16, INK, true))
	var row = VBoxContainer.new()
	layout.add_child(row)
	row.add_child(button(tip.action, func():
		match tip.target:
			"future": show_epilogue()
			"event": current_tab = 2; narrow_page = 3; render()
			"budget": open_budget(0)
			"food", "energy", "services": show_resource(tip.target,forecast_result.ok)
			_: select_region(selected_region)
	))
	if not compact: row.add_child(button("Как устроен квартал", show_guide))

func show_guide() -> void:
	close_future()
	overlay_kind = "guide"
	future_overlay = PanelContainer.new()
	future_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	future_overlay.add_theme_stylebox_override("panel", box(Color("edf3f6"), 0, 16 if narrow else 32))
	add_child(future_overlay)
	var frame = VBoxContainer.new()
	future_overlay.add_child(frame)
	frame.add_child(label("Страна работает благодаря обмену", 24 if narrow else 32, INK, true))
	frame.add_child(label("Цель — обеспечить еду и услуги, сохранив средства для будущего развития.", 17, MUTED, true))
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(scroll)
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var wallets = GridContainer.new()
	wallets.columns = 1 if narrow else 3
	content.add_child(wallets)
	for item in [["Предприятия", session.state.firms, "Производят товары. Платят за топливо и зарплаты. Получают выручку от покупок и экспорта.", Color("e2edf8")], ["Жители",session.state.households,"Получают зарплаты и выплаты. Покупают еду и услуги. Именно покупки влияют на благополучие.",Color("e4f1e6")], ["Казна",session.state.treasury,"Получает налоги. Платит за стройки, содержание, социальные выплаты и проценты.",Color("fff0d8")]]:
		var card = panel(wallets,item[3])
		card.add_child(label(item[0],22,INK,true))
		card.add_child(label("Сейчас: %d денег" % item[1],19,INK,true))
		card.add_child(label(item[2],16,MUTED,true))
	content.add_child(label("Один квартал: от производства к покупкам",22,INK,true))
	var r = forecast_result.planned.report if forecast_result.ok else session.state.report
	var has_report = not r.is_empty()
	content.add_child(label("Суммы ниже — " + ("прогноз выбранных решений." if forecast_result.ok else "факт последнего квартала."),14,MUTED,true))
	var steps = [
		["1 · Топливо → производство", "Предприятия покупают топливо у внешних поставщиков. Станции дают энергию, которая нужна для выпуска товаров. Запас топлива и мощность станций — разные ограничения."],
		["2 · Предприятия → жители", "Выплаченные зарплаты: %d. Часть зарплаты затем уходит в казну как налог." % int(r.get("wages",0)) if has_report else "Предприятия платят зарплаты. Их размер зависит от выпуска и денег предприятий."],
		["3 · Налоги → казна → расходы", "Налоги +%d; содержание −%d; выплаты жителям −%d; проценты −%d. Стройки, события и займы проверяйте отдельно в бюджете." % [r.taxes,r.upkeep,r.support,r.interest] if has_report else "Государство оплачивает содержание, проценты, социальные выплаты и выбранные стройки."],
		["4 · Жители → предприятия", "Жители сначала покупают еду, затем услуги. Цена — 2 за единицу. Покупки ограничены и наличием товаров, и оставшимися деньгами."],
		["5 · Покупки → благополучие", "Потребности: еда — 65% индекса, услуги — 35%. Индекс меняется постепенно. Высокий налог не снижает его напрямую, пока денег на покупки хватает."]]
	for item in steps:
		var card = panel(content)
		card.add_child(label(item[0],18,INK,true))
		card.add_child(label(item[1],16,MUTED,true))
	var why = panel(content,Color("fff0d8"))
	why.add_child(label("Экспорт и высокий налог не гарантируют рост казны",20,ACCENT,true))
	why.add_child(label("Экспортная выручка достаётся предприятиям. Казна получает только налоги и сборы. Если расходы выше сборов, деньги убывают даже при ставке 30%. Заём покрывает разрыв сейчас, но добавляет долг и проценты.",17,INK,true))
	content.add_child(label("Ваш ход: найдите ограничение → подготовьте решение → сравните прогноз → завершите квартал. До завершения выборы можно отменить. Проекты работают после постройки и требуют постоянного содержания.",17,INK,true))
	frame.add_child(button("Понятно, вернуться к игре",close_future,true))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		var error = session.save_game()
		if error.is_empty():
			get_tree().quit()
		else:
			show_status(error + " Закрытие отменено.", true)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		session.save_game()

func capture_and_exit() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	var error = image.save_png(capture_path)
	print("CAPTURE_RESULT=", error, " SIZE=", size)
	get_tree().quit(0 if error == OK else 1)

func run_ui_test() -> void:
	session.save_path = "res://.local/ui-test-save.json"
	open_budget(0)
	queue({"type":"support", "value":0})
	queue({"type":"tax", "value":30})
	open_budget(2)
	queue({"type":"borrow", "amount":50})
	assert(session.preview().debt == 50 and session.state.debt == 0)
	open_budget(1)
	show_resource("fuel")
	assert(report_content.text.contains("предприятия"))
	report_dialog.hide()
	open_budget(3)
	assert(forecast_result.ok)
	session.queued.clear()
	current_tab = 0
	narrow_page = 1
	queue({"type": "project", "project": "roads", "region": 0})
	assert(session.queued.size() == 1)
	next_button.pressed.emit()
	assert(session.state.turn == 1)
	next_turn()
	assert(session.state.turn == 2)
	assert(not session.state.event.is_empty())
	current_tab = 2
	render()
	queue({"type": "event", "id": session.state.event.id, "choice": "wait"})
	next_turn()
	assert(session.state.turn == 3)
	var before = session.state.duplicate(true)
	show_epilogue()
	assert(session.state == before)
	close_future()
	queue({"type": "project", "project": "school", "region": 1})
	var pending_before = session.queued.duplicate(true)
	seed_text = "777"
	get_window().size = Vector2i(740, 420)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(narrow)
	assert(session.state == before)
	assert(session.queued == pending_before and seed_input.text == "777")
	assert(narrow_page == current_tab + 1)
	assert(next_button.get_global_rect().end.y <= size.y)
	get_window().size = Vector2i(390, 844)
	await get_tree().process_frame
	await get_tree().process_frame
	open_budget(2)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(compact and session.queued == pending_before)
	assert(next_button.get_global_rect().end.x <= size.x and next_button.get_global_rect().end.y <= size.y)
	show_resource("fuel")
	await get_tree().process_frame
	assert(report_dialog.size.x <= 390 and report_dialog.size.y <= 844)
	assert(report_content.size.y > 80 and report_content.size.x > 200)
	report_dialog.hide()
	get_window().size = Vector2i(320, 740)
	await get_tree().process_frame
	await get_tree().process_frame
	for page_index in range(4):
		open_budget(page_index)
		await get_tree().process_frame
		await get_tree().process_frame
		var overflow = false
		for node in content_margin.find_children("*", "Control", true, false):
			if node.is_visible_in_tree():
				if node.get_global_rect().end.x > size.x + 1:
					overflow = true
					print("OVERFLOW ", page_index, " ", node.get_class(), " ", node.get_global_rect(), " ", node.text if node is Button or node is Label else "")
		assert(not overflow, "Budget exceeds window")
	for page_index in [0,1,3,4]:
		narrow_page = page_index
		current_tab = maxi(0,page_index-1)
		selected_project = "school"
		selected_security = "campaign"
		render()
		await get_tree().process_frame
		await get_tree().process_frame
		for node in content_margin.find_children("*", "Control", true, false):
			if node.is_visible_in_tree():
				if node.get_global_rect().end.x > size.x+1:
					print("PAGE_OVERFLOW ",page_index," ",node.get_class()," ",node.get_global_rect()," ",node.text if node is Button or node is Label else "")
				assert(node.get_global_rect().end.x <= size.x+1,"Main page exceeds window")
	for screen in [show_guide,show_epilogue]:
		screen.call()
		await get_tree().process_frame
		await get_tree().process_frame
		for node in future_overlay.find_children("*", "Control", true, false):
			if node.is_visible_in_tree():
				assert(node.get_global_rect().end.x <= size.x+1,"Explanation exceeds window")
		assert(session.state == before and session.queued == pending_before)
		close_future()
	show_mood()
	assert(report_content.text.contains("Слабое место"))
	report_dialog.hide()
	current_tab = 3
	narrow_page = 4
	queue({"type":"security","action":"recruit"})
	assert(session.preview().security.army == 12 and session.state.security.army == 0)
	assert(forecast_result.ok and forecast_result.planned.report.security_upkeep == 2)
	detailed = true
	render()
	await get_tree().process_frame
	await get_tree().process_frame
	for node in content_margin.find_children("*","Control",true,false):
		if node.is_visible_in_tree(): assert(node.get_global_rect().end.x <= size.x+1,"Detailed security exceeds window")
	get_window().size = Vector2i(2560,1440)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(get_window().content_scale_factor > 1.5 and not narrow,"Large-screen text did not scale")
	print("UI_TEST_OK")
	get_tree().quit()
