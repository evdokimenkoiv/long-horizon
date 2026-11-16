extends Control

signal play_new(world_seed: int, goals: bool)
signal resume_game

const SEA = preload("res://ui/title_sea.gdshader")
const Film = preload("res://ui/island_film.gd")
enum Intro { FILM, SHORT, INSTANT }
const ISLAND = preload("res://art/atlas-island.png")
const CREAM = Color("fff3d5")
const GOLD = Color("ffd17a")
const INK = Color("163e49")
var settings_path = "user://start_settings.cfg"
var progress: Dictionary = {}
var existing_slot = false
var animate_on_entry = true
var prefs = ConfigFile.new()
var ocean = ShaderMaterial.new()
var title = Label.new()
var actions = VBoxContainer.new()
var skip = Button.new()
var settings_sheet = PanelContainer.new()
var confirm = ConfirmationDialog.new()
var notice = Label.new()
var seed_field = LineEdit.new()
var goals_toggle = CheckButton.new()
var intro_choice = OptionButton.new()
var language_choice: OptionButton
var resume_button: Button
var film: Control
var settings_error = Label.new()
var settings_button: Button
var elapsed = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prefs.load(settings_path)
	ocean.shader = SEA
	ocean.set_shader_parameter("island",ISLAND)
	var background = ColorRect.new()
	background.material = ocean
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
		var caption = tr("Продолжить  ·  ход %d") % mini(progress.turn+1,Catalog.MAX_TURNS)
		if progress.turn >= Catalog.MAX_TURNS: caption = "Открыть итоги партии"
		resume_button = add_action(actions,caption,func(): resume_game.emit(),true)
	add_action(actions,"Новая игра",request_new,progress.is_empty())
	settings_button = add_action(actions,"Настройки",open_settings)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_color_override("font_color",CREAM)
	notice.hide()
	actions.add_child(notice)
	if existing_slot and progress.is_empty(): show_error("Сохранение не удалось прочитать.")
	if animate_on_entry and intro_mode() == Intro.FILM:
		film = Film.new()
		film.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(film)
		film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title.hide()
		actions.hide()
	skip.text = "Пропустить"
	skip.custom_minimum_size = Vector2(108,44)
	skip.pressed.connect(finish_intro)
	add_child(skip)
	add_child(confirm)
	confirm.title = "Начать новую игру?"
	confirm.dialog_text = "Новая игра заменит текущее сохранение."
	confirm.ok_button_text = "Начать заново"
	confirm.cancel_button_text = "Отмена"
	confirm.confirmed.connect(start_new)
	build_settings()
	resized.connect(layout_screen)
	layout_screen()
	if is_instance_valid(film):
		skip.grab_focus()
	elif animate_on_entry and intro_mode() == Intro.SHORT:
		ocean.set_shader_parameter("reveal",0.0)
		actions.get_child(0).grab_focus()
	else: finish_intro()

func intro_mode() -> int:
	var fallback = Intro.FILM if prefs.get_value("start","intro",true) else Intro.INSTANT
	return clampi(prefs.get_value("start","intro_mode",fallback),Intro.FILM,Intro.INSTANT)

func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(film):
		film.seek(elapsed)
		if elapsed >= Film.DURATION: finish_intro()
		return
	ocean.set_shader_parameter("reveal",smoothstep(0.0,1.6,elapsed))
	if elapsed >= 1.6: finish_intro()

func finish_intro() -> void:
	if is_instance_valid(film):
		film.hide()
		film.queue_free()
		film = null
	title.show()
	actions.show()
	ocean.set_shader_parameter("reveal",1.0)
	skip.hide()
	set_process(false)
	actions.get_child(0).grab_focus()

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
	var island_width = minf(size.x*0.8,size.y*1.45) if wide else minf(size.x*1.20,size.y*0.74)
	var extent = Vector2(island_width,island_width/1.5)
	var center = Vector2(size.x*0.70,size.y*0.52) if wide else Vector2(size.x*0.5,(title.position.y+title.size.y+actions.position.y)*0.5)
	var origin = (center-extent*0.5)/size
	ocean.set_shader_parameter("island_rect",Vector4(origin.x,origin.y,extent.x/size.x,extent.y/size.y))
	ocean.set_shader_parameter("aspect",size.aspect())
	skip.position = Vector2(size.x-skip.size.x-12,10)
	var sheet_size = Vector2(minf(388,size.x-24),minf(550,size.y-24))
	settings_sheet.size = sheet_size
	settings_sheet.position = (size-sheet_size)*0.5

func add_action(parent: Node, caption: String, callback: Callable, primary: bool = false) -> Button:
	var b = Button.new()
	b.text = caption
	b.custom_minimum_size.y = 46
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
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_sheet.add_child(scroll)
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
	goals_toggle.text = "Цели в новой игре"
	goals_toggle.custom_minimum_size.y = 44
	box.add_child(goals_toggle)
	var intro_label = Label.new()
	intro_label.text = "При запуске"
	box.add_child(intro_label)
	for caption in ["Мультфильм · 7 секунд","Короткая заставка","Сразу в меню"]:
		intro_choice.add_item(caption)
	intro_choice.accessibility_name = "Заставка при запуске"
	intro_choice.custom_minimum_size.y = 44
	box.add_child(intro_choice)
	settings_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(settings_error)
	add_action(box,"Сохранить",save_settings,true)
	add_action(box,"Назад",close_settings)
	settings_sheet.hide()

func open_settings() -> void:
	finish_intro()
	language_choice.select(GameText.LANGUAGES.find(TranslationServer.get_locale()))
	seed_field.text = str(prefs.get_value("start","seed",""))
	goals_toggle.button_pressed = prefs.get_value("start","goals",true)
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
	updated.set_value("start","seed",code)
	updated.set_value("start","goals",goals_toggle.button_pressed)
	updated.set_value("start","intro_mode",intro_choice.selected)
	var language: String = GameText.LANGUAGES[language_choice.selected]
	updated.set_value("start","language",language)
	if updated.save(settings_path) != OK:
		settings_error.text = "Не удалось сохранить настройки."
		settings_error.show()
		return
	prefs = updated
	GameText.set_language(language)
	if resume_button and progress.turn < Catalog.MAX_TURNS:
		resume_button.text = tr("Продолжить  ·  ход %d") % (progress.turn + 1)
	language_choice.accessibility_name = tr("Сменить язык")
	intro_choice.accessibility_name = tr("Заставка при запуске")
	close_settings()

func request_new() -> void:
	finish_intro()
	if existing_slot: confirm.popup_centered(Vector2i(mini(350,int(size.x)-20),140))
	else: start_new()

func start_new() -> void:
	var code = str(prefs.get_value("start","seed",""))
	var world_seed = int(code) if code.is_valid_int() else randi_range(1,999999999)
	play_new.emit(world_seed,prefs.get_value("start","goals",true))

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
