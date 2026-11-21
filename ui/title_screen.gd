extends Control

signal utility_requested(kind: String)

signal new_requested(world_seed: int, goals: bool)
signal resume_game

const Film = preload("res://ui/island_film.gd")
enum Intro { FILM, SHORT, INSTANT }
const CREAM = Color("fff3d5")
const GOLD = Color("ffd17a")
const INK = Color("163e49")
var settings_path = "user://start_settings.cfg"
var progress: Dictionary = {}
var existing_slot = false
var animate_on_entry = true
var prefs = ConfigFile.new()
var backdrop: Control
var title = Label.new()
var actions = VBoxContainer.new()
var skip = Button.new()
var settings_sheet = PanelContainer.new()
var notice = Label.new()
var seed_field = LineEdit.new()
var goals_toggle = CheckButton.new()
var motion_toggle = CheckButton.new()
var intro_choice = OptionButton.new()
var language_choice: OptionButton
var resume_button: Button
var film: Control
var settings_error = Label.new()
var settings_button: Button
var new_game_button: Button
var replay_button: Button
var previewing_intro = false
var elapsed = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prefs.load(settings_path)
	backdrop = Film.new()
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.text = "Долгий\nгоризонт"
	title.add_theme_color_override("font_color",CREAM)
	title.add_theme_color_override("font_shadow_color",INK)
	title.add_theme_constant_override("shadow_offset_y",3)
	title.add_theme_constant_override("line_spacing",-9)
	title.add_theme_font_override("font",GameText.HEADLINE)
	add_child(title)
	add_child(actions)
	actions.add_theme_constant_override("separation",8)
	if not progress.is_empty():
		var caption = tr("Продолжить  ·  ход %d") % mini(progress.turn+1,progress.get("limit",Catalog.MAX_TURNS))
		if progress.turn >= progress.get("limit",Catalog.MAX_TURNS): caption = "Открыть итоги партии"
		resume_button = add_action(actions,caption,func(): resume_game.emit(),true)
	new_game_button = add_action(actions,"Новая игра",request_new,progress.is_empty())
	settings_button = add_action(actions,"Настройки",open_settings)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_color_override("font_color",CREAM)
	notice.hide()
	actions.add_child(notice)
	if existing_slot and progress.is_empty(): show_error("Сохранение не удалось прочитать.")
	if animate_on_entry and intro_mode() == Intro.FILM:
		film = backdrop
		film.seek(0)
		title.hide()
		actions.hide()
	skip.text = "Пропустить"
	skip.custom_minimum_size = Vector2(108,48)
	for state in ["normal","hover","pressed"]:
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.035,0.105,0.14,0.87 if state == "normal" else 1.0)
		style.set_corner_radius_all(24)
		skip.add_theme_stylebox_override(state,style)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		skip.add_theme_color_override(state,CREAM)
	skip.pressed.connect(finish_intro)
	add_child(skip)
	build_settings()
	resized.connect(layout_screen)
	layout_screen()
	if is_instance_valid(film):
		skip.grab_focus()
	elif animate_on_entry and intro_mode() == Intro.SHORT:
		backdrop.seek(Film.DURATION)
		backdrop.modulate.a = 0.0
		actions.get_child(0).grab_focus()
	else: finish_intro()

func intro_mode() -> int:
	var fallback = Intro.FILM if prefs.get_value("start","intro",true) else Intro.INSTANT
	return clampi(prefs.get_value("start","intro_mode",fallback),Intro.FILM,Intro.INSTANT)

func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(film):
		film.seek(elapsed)
		title.visible = elapsed >= 5.9
		title.modulate.a = smoothstep(5.9,6.65,elapsed)
		if elapsed >= Film.DURATION: finish_intro()
		return
	backdrop.modulate.a = smoothstep(0.0,1.6,elapsed)
	if elapsed >= 1.6: finish_intro()

func finish_intro() -> void:
	if is_instance_valid(film):
		film = null
	backdrop.seek(Film.DURATION)
	backdrop.modulate.a = 1.0
	title.show()
	title.modulate.a = 1.0
	actions.show()
	skip.hide()
	set_process(false)
	if previewing_intro:
		previewing_intro = false
		title.hide()
		actions.hide()
		settings_sheet.show()
		replay_button.grab_focus()
		return
	actions.get_child(0).grab_focus()

func replay_intro() -> void:
	previewing_intro = settings_sheet.visible
	settings_sheet.hide()
	elapsed = 0.0
	film = backdrop
	film.modulate.a = 1.0
	film.seek(0.0)
	title.hide()
	actions.hide()
	notice.hide()
	skip.show()
	skip.grab_focus()
	set_process(true)

func layout_screen() -> void:
	if size.x < 1 or size.y < 1: return
	var wide = size.x > size.y*1.28
	var margin = clampf(size.x*0.055,16,82)
	var w = minf(size.x*0.37,370) if wide else minf(size.x-margin*2,420)
	var x = margin if wide else (size.x-w)*0.5
	var font_size = clampi(int(minf(size.x*0.13,size.y*0.10)),30,82)
	title.add_theme_font_size_override("font_size",font_size)
	title.position = Vector2(x,clampf(size.y*0.12,12,108) if wide else clampf(size.y*0.07,12,66))
	title.size = Vector2(w,0)
	actions.size = Vector2(w,0)
	actions.position = Vector2(x,size.y-maxf(14,margin*0.65)-actions.get_combined_minimum_size().y)
	if wide: actions.position.y = maxf(title.position.y+title.size.y+10,minf(size.y*0.57,actions.position.y))
	skip.position = Vector2(size.x-skip.size.x-12,10)
	var sheet_size = Vector2(minf(388,size.x-24),minf(550,size.y-24))
	settings_sheet.size = sheet_size
	settings_sheet.position = (size-sheet_size)*0.5

func add_action(parent: Node, caption: String, callback: Callable, primary: bool = false) -> Button:
	var b = Button.new()
	b.text = caption
	b.custom_minimum_size.y = 48
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color",INK)
	b.add_theme_font_size_override("font_size",17)
	if primary:
		b.add_theme_font_override("font",GameText.HEADLINE)
		var style = StyleBoxFlat.new()
		style.bg_color = GOLD
		style.set_corner_radius_all(10)
		style.border_color = Color("c58a40")
		style.border_width_bottom = 3
		b.add_theme_stylebox_override("normal",style)
	parent.add_child(b)
	b.pressed.connect(callback)
	return b

func build_settings() -> void:
	add_child(settings_sheet)
	var style = StyleBoxFlat.new()
	style.bg_color = CREAM
	style.set_corner_radius_all(14)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,14)
	settings_sheet.add_theme_stylebox_override("panel",style)
	var layout = VBoxContainer.new()
	settings_sheet.add_child(layout)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(box)
	var heading = Label.new()
	heading.text = "Настройки"
	heading.add_theme_font_size_override("font_size",25)
	heading.add_theme_font_override("font",GameText.HEADLINE)
	box.add_child(heading)
	var language_label = Label.new()
	language_label.text = "Язык"
	box.add_child(language_label)
	language_choice = GameText.language_picker()
	box.add_child(language_choice)
	var code_label = Label.new()
	code_label.text = "Код нового острова"
	box.add_child(code_label)
	seed_field.placeholder_text = "Случайный"
	seed_field.add_theme_color_override("font_placeholder_color",Color("536c72"))
	seed_field.add_theme_color_override("font_color",INK)
	seed_field.max_length = 9
	seed_field.custom_minimum_size.y = 44
	seed_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	box.add_child(seed_field)
	goals_toggle.text = "Учебный остров в новой игре"
	goals_toggle.custom_minimum_size.y = 44
	box.add_child(goals_toggle)
	motion_toggle.text = "Показывать доставку по шагам"
	motion_toggle.custom_minimum_size.y = 44
	box.add_child(motion_toggle)
	var intro_label = Label.new()
	intro_label.text = "При запуске"
	box.add_child(intro_label)
	for caption in ["Мультфильм · 7 секунд","Короткая заставка","Сразу в меню"]:
		intro_choice.add_item(caption)
	intro_choice.accessibility_name = "Заставка при запуске"
	intro_choice.custom_minimum_size.y = 44
	box.add_child(intro_choice)
	replay_button = add_action(box,"Посмотреть заставку",replay_intro)
	settings_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_action(box,"Звук",func(): utility_requested.emit("sound"))
	add_action(box,"Перенести партию",func(): utility_requested.emit("transfer"))
	add_action(box,"Конфиденциальность",func(): utility_requested.emit("privacy"))
	layout.add_child(settings_error)
	var footer = HBoxContainer.new()
	layout.add_child(footer)
	add_action(footer,"Назад",close_settings).size_flags_horizontal = SIZE_EXPAND_FILL
	add_action(footer,"Сохранить",save_settings,true).size_flags_horizontal = SIZE_EXPAND_FILL
	settings_sheet.hide()

func open_settings() -> void:
	finish_intro()
	language_choice.select(GameText.LANGUAGES.find(TranslationServer.get_locale()))
	seed_field.text = str(prefs.get_value("start","seed",""))
	goals_toggle.button_pressed = prefs.get_value("start","goals",true)
	motion_toggle.button_pressed = prefs.get_value("start","map_motion",true)
	intro_choice.select(intro_mode())
	settings_error.hide()
	actions.hide()
	title.hide()
	settings_sheet.show()
	language_choice.grab_focus()

func close_settings() -> void:
	settings_sheet.hide()
	title.show()
	actions.show()
	settings_button.grab_focus()
	layout_screen()

func save_settings() -> void:
	var code = seed_field.text.strip_edges()
	if not code.is_empty() and not code.is_valid_int():
		settings_error.text = "Введите число или оставьте поле пустым."
		settings_error.show()
		return
	var updated = ConfigFile.new()
	updated.load(settings_path)
	updated.set_value("start","seed",code)
	updated.set_value("start","goals",goals_toggle.button_pressed)
	updated.set_value("start","map_motion",motion_toggle.button_pressed)
	updated.set_value("start","intro_mode",intro_choice.selected)
	var language: String = GameText.LANGUAGES[language_choice.selected]
	updated.set_value("start","language",language)
	if updated.save(settings_path) != OK:
		settings_error.text = "Не удалось сохранить настройки."
		settings_error.show()
		return
	prefs = updated
	GameText.set_language(language)
	if resume_button and progress.turn < progress.get("limit",Catalog.MAX_TURNS):
		resume_button.text = tr("Продолжить  ·  ход %d") % (progress.turn + 1)
	language_choice.accessibility_name = tr("Сменить язык")
	intro_choice.accessibility_name = tr("Заставка при запуске")
	close_settings()

func request_new() -> void:
	finish_intro()
	var code = str(prefs.get_value("start","seed",""))
	var world_seed = int(code) if code.is_valid_int() else randi_range(1,999999999)
	new_requested.emit(world_seed,prefs.get_value("start","goals",true))

func show_error(message: String) -> void:
	notice.text = message
	notice.show()
	layout_screen.call_deferred()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and settings_sheet.visible:
		close_settings()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and skip.visible:
		finish_intro()
		get_viewport().set_input_as_handled()
