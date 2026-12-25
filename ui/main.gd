extends Control

const Mood = preload("res://ui/country_mood.gd")
const Security = preload("res://core/security.gd")
const MapView = preload("res://ui/world_map.gd")
const Explain = preload("res://ui/explanations.gd")
const Symbol = preload("res://ui/resource_symbol.gd")
const BudgetBars = preload("res://ui/budget_bars.gd")
const FirstMoves = preload("res://ui/first_moves.gd")
const TitleScreen = preload("res://ui/title_screen.gd")
const IslandSetup = preload("res://ui/island_setup.gd")
const FoodScene = preload("res://ui/food_scene.gd")
const INK = Color("173a40")
const MUTED = Color("465e64")
const ACCENT = Color("925120")
const PAPER = Color("fffaf0")
const GOLD = Color("ffc456")
const PROJECT_ART = GameArt.SOURCES
const GREEN = Color("14664f")
const WARNING_INK = Color("963c27")
const GAME_REPO = "https://github.com/evdokimenkoiv/long-horizon"
var session = GameSession.new(42)
@onready var game_audio = get_node("/root/GameAudio")
var selected_person = 0
const AidPanel = preload("res://ui/outreach_panel.gd")
var aid_purchase = false
var aid_choice = "keep"
var joint_choice = "bridge"
var idea_key = "food"
var idea_page = 0
var crossing_page = 0
var league_index = 0
var generation_index = 0
var heir_index = 0
var lab_index = 0
var legacy_index = 0
var legacy_before = {}
var grant_index = 0
var research_index = 0
var tech_index = 0
var sea_leader = 2
var dispute_choice = "split"
var selected_partner = "harbor"
var deal_page = 0
var offer_key = "materials"
var offer_trial = false
var pair_forecast = false
var pair_choice = ""
var voice_rows = []
var voice_index = 0
var voice_preview = false
var album_page = 1
var album_year = 0
var album_maintain = true
var album_cache: Dictionary = {}
var main_campaign: GameSession
var compare_trial = true
var selected_region = 0
var current_tab = 0
var seed_text = "42"
var status_text = "Выбери проект, затем нажми «Выполнить план»."
var status_error = false
var root_box: VBoxContainer
var content_margin: MarginContainer
var world_map
var narrow = false
var compact = false
var map_columns = false
var seed_input: LineEdit
var next_button: Button
var report_dialog: AcceptDialog
var report_content: RichTextLabel
var report_scroll: TouchScroll
var report_more: Button
var country_page = 0
var menu_page = 0
var play_course: Control
var route_choice = ""
var first_coach = false
var island_setup: IslandSetup
var setup_goals = true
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
var utility_view = ""
var overlay_kind = ""
var inspector: Control
var map_area: Control
var details_page = 0
var suspended_focus: Array = []
var return_focus: WeakRef
var project_list = false
var selected_project = ""
var choosing_road = false
var ferry_expanded = false
var extra_road_crew = false
var diplomatic_action = "talk"
var selected_security = ""
var lesson: Dictionary = {}
var title_screen
var playing = false
var food_scene
var goal_focus = ""
var map_motion = true
var layout_profile: Array = []
var reflow_pending = false
var utility_history: Array = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Container layout follows actual available space, including foldable resize events.
	get_window().content_scale_size = Vector2i.ZERO
	fit_window()
	get_window().size_changed.connect(fit_window)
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
		if arg.begins_with("--utility-view="):
			utility_view = arg.trim_prefix("--utility-view=")
	GameText.load_language(GameText.settings_path(session.save_path))
	if ui_test: GameText.set_language("ru")
	get_window().title = tr("Долгий горизонт")
	narrow = use_narrow_layout()
	compact = size.x < 520
	resized.connect(on_resize)
	report_dialog = AcceptDialog.new()
	report_dialog.title = "Будущее страны"
	report_dialog.ok_button_text = "Закрыть"
	report_dialog.get_label().hide()
	report_content = RichTextLabel.new()
	report_content.scroll_active = false
	report_content.fit_content = true
	report_content.bbcode_enabled = false
	report_content.custom_minimum_size = Vector2(240, 120)
	report_scroll = TouchScroll.new()
	report_scroll.custom_minimum_size = Vector2(240,120)
	report_dialog.add_child(report_scroll)
	report_content.size_flags_horizontal = SIZE_EXPAND_FILL
	var report_body = VBoxContainer.new()
	report_body.size_flags_horizontal = SIZE_EXPAND_FILL
	report_scroll.add_child(report_body)
	report_body.add_child(report_content)
	report_more = button("Показать расчёт",func():
		report_content.text += "\n\n" + report_more.get_meta("details","")
		report_more.hide())
	report_more.name = "ReportMore"
	report_more.hide()
	report_body.add_child(report_more)
	add_child(report_dialog)
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	var preview_mode = ui_test or endgame_view or guide_view or war_view or not utility_view.is_empty() or current_tab != 0 or not capture_path.is_empty()
	if not preview_mode:
		open_title()
		return
	playing = true
	render()
	if not capture_path.is_empty() and "--atlas-demo" in OS.get_cmdline_user_args():
		session.queue_command({"type":"project","region":0,"project":"roads"})
		session.queue_command({"type":"project","region":1,"project":"power"})
		for i in range(4):
			if not session.state.event.is_empty(): session.queue_command({"type":"event","id":session.state.event.id,"choice":"wait"})
			session.advance()
		selected_region = 1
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
	if utility_view in ["menu","details","plan","country","updates"]: open_utility(utility_view)
	if ui_test:
		call_deferred("run_ui_test")
	elif not capture_path.is_empty():
		call_deferred("capture_and_exit")

func open_title() -> void:
	if is_instance_valid(play_course): play_course.finish(false)
	if main_campaign != null: end_alternative()
	var at_launch = not playing
	if playing:
		var error = session.save_game()
		if error:
			close_future()
			show_status(error,true)
			return
	playing = false
	close_future()
	if is_instance_valid(content_margin):
		remove_child(content_margin)
		content_margin.queue_free()
		content_margin = null
		root_box = null
		world_map = null
	game_audio.configure(GameText.settings_path(session.save_path))
	game_audio.level = 0
	game_audio.apply_volume()
	title_screen = TitleScreen.new()
	title_screen.animate_on_entry = at_launch
	title_screen.progress = session.saved_progress()
	title_screen.existing_slot = FileAccess.file_exists(session.save_path) or FileAccess.file_exists(session.save_path+".bak")
	title_screen.settings_path = GameText.settings_path(session.save_path)
	title_screen.new_requested.connect(open_island_setup)
	title_screen.resume_game.connect(continue_from_title)
	title_screen.utility_requested.connect(open_utility)
	add_child(title_screen)

func open_island_setup(world_seed: int, goals: bool) -> void:
	if is_instance_valid(island_setup): return
	close_future()
	if playing: content_margin.hide()
	else: title_screen.hide()
	setup_goals = goals
	island_setup = IslandSetup.new()
	island_setup.world_seed = world_seed
	island_setup.first_harvest = goals
	island_setup.replacing = playing or FileAccess.file_exists(session.save_path) or FileAccess.file_exists(session.save_path+".bak")
	island_setup.start_requested.connect(start_island)
	island_setup.dismissed.connect(cancel_island_setup)
	add_child(island_setup)

func close_island_setup() -> void:
	remove_child(island_setup)
	island_setup.queue_free()
	island_setup = null

func cancel_island_setup() -> void:
	close_island_setup()
	if playing:
		narrow = use_narrow_layout()
		compact = size.x < 520
		render()
		open_utility("menu")
	else:
		title_screen.show()
		title_screen.new_game_button.grab_focus()

func start_island(world_seed: int, points: Array) -> void:
	if not IslandOrigin.valid(points): return
	if playing:
		var saved = session.save_game()
		if saved:
			island_setup.show_error(saved)
			return
	var fresh = GameSession.new(world_seed,points,setup_goals)
	fresh.save_path = session.save_path
	fresh.tutorial_enabled = setup_goals
	var error = fresh.save_game()
	if error:
		island_setup.show_error(error)
		return
	close_island_setup()
	enter_game(fresh)
	offer_course(true)

func continue_from_title() -> void:
	var loaded = GameSession.new(42)
	loaded.save_path = session.save_path
	var error = loaded.load_game()
	if error: title_screen.show_error(error); return
	enter_game(loaded)
	if session.state.turn >= Simulation.turn_limit(session.preview()): show_epilogue()
	else: offer_course()

func offer_course(new_island: bool = false) -> void:
	if session.state.turn != 0 or not session.tutorial_enabled: return
	var preferences = ConfigFile.new()
	preferences.load(GameText.settings_path(session.save_path))
	if preferences.get_value("course","first_choice_seen",false): return
	if not new_island and preferences.get_value("course","offered",false): return
	preferences.set_value("course","first_choice_seen",true)
	preferences.set_value("course","offered",true)
	preferences.save(GameText.settings_path(session.save_path))
	first_coach = true
	render()

func start_course() -> void:
	first_coach = false
	if not playing: return
	if is_instance_valid(play_course): play_course.finish(false)
	close_future()
	play_course = PlayCourse.new()
	play_course.host = self
	add_child(play_course)

func enter_game(game: GameSession) -> void:
	first_coach = false
	if is_instance_valid(play_course): play_course.finish(false)
	close_future()
	album_cache.clear()
	album_page = 1
	game_audio.configure(GameText.settings_path(game.save_path))
	game_audio.island(game.state)
	choosing_road = false
	ferry_expanded = false
	if is_instance_valid(title_screen):
		remove_child(title_screen)
		title_screen.queue_free()
		title_screen = null
	world_map = null
	food_scene = null
	goal_focus = ""
	var settings = ConfigFile.new()
	settings.load(GameText.settings_path(game.save_path))
	map_motion = settings.get_value("start","map_motion",true)
	session = game
	playing = true
	seed_text = str(session.state.seed)
	selected_region = 0
	selected_project = ""
	selected_security = ""
	project_list = false
	current_tab = 0
	narrow_page = 0
	status_error = false
	narrow = use_narrow_layout()
	compact = size.x < 520
	render()

func mobile_display() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")

func mobile_density() -> float:
	return clampf(DisplayServer.screen_get_dpi()/160.0,1.0,4.0)

func safe_pixel_rect() -> Rect2i:
	return DisplayServer.get_display_safe_area()

func fit_window() -> void:
	var window = get_window()
	var factor = clampf(float(get_window().size.x) / 1500.0, 1.0, 1.7)
	if mobile_display(): factor = mobile_density()
	if absf(get_window().content_scale_factor - factor) > 0.01:
		get_window().content_scale_factor = factor
	if not mobile_display(): return
	var bounds = Rect2i(window.position,window.size)
	var safe = bounds.intersection(safe_pixel_rect())
	if not safe.has_area(): safe = bounds
	offset_left = (safe.position.x-bounds.position.x)/factor
	offset_top = (safe.position.y-bounds.position.y)/factor
	offset_right = (safe.end.x-bounds.end.x)/factor
	offset_bottom = (safe.end.y-bounds.end.y)/factor

func use_narrow_layout() -> bool:
	if mobile_display(): return size.x < 840 or size.y < 480 or (size.y > size.x and size.x < 1000)
	return size.x < 1000

func use_map_columns() -> bool:
	return (use_narrow_layout() and size.x >= 560 and size.y < 480) or (mobile_display() and size.x >= 720 and (size.y >= 560 or size.x >= 840))

func layout_key() -> Array:
	return [use_narrow_layout(),size.x < 520,use_map_columns(),size.x < 390,size.x < 760,size.y < 480,size.y < 560,size.y < 700,size.y < 760]

func reflow_layout() -> void:
	reflow_pending = false
	if not playing or is_instance_valid(island_setup): return
	var offsets = {}
	for name in ["MapScroll","InspectorScroll"]:
		var scroll = content_margin.find_child(name,true,false) if is_instance_valid(content_margin) else null
		if scroll: offsets[name] = scroll.scroll_vertical
	render()
	for name in offsets:
		var scroll = content_margin.find_child(name,true,false)
		if scroll: scroll.set_deferred("scroll_vertical",offsets[name])
	if is_instance_valid(play_course): play_course.reveal.call_deferred()

func on_resize() -> void:
	if not playing or is_instance_valid(island_setup):
		if is_instance_valid(future_overlay): resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	var new_narrow = use_narrow_layout()
	var new_compact = size.x < 520
	if layout_profile != layout_key() and is_instance_valid(root_box):
		if not mobile_display() and new_narrow and not narrow and not session.tutorial_enabled:
			var map_explains = (is_instance_valid(future_overlay) and overlay_kind in ["sign","changes"]) or (is_instance_valid(world_map) and is_instance_valid(world_map.reason_card))
			narrow_page = 0 if map_explains else current_tab + 1
		narrow = new_narrow
		compact = new_compact
		map_columns = use_map_columns()
		if not reflow_pending:
			reflow_pending = true
			reflow_layout.call_deferred()
	if is_instance_valid(future_overlay): resize_overlay.call_deferred(future_overlay.get_instance_id())
	if is_instance_valid(report_dialog) and report_dialog.visible:
		report_dialog.popup_centered(Vector2i(mini(760, int(size.x) - 40), mini(550, int(size.y) - 40)))

func resize_overlay(previous_id: int) -> void:
	if not is_instance_valid(future_overlay) or future_overlay.get_instance_id() != previous_id: return
	if future_overlay.has_meta("utility_card"):
		move_child(future_overlay,-1)
		size_utility_card(future_overlay.get_meta("utility_card"),overlay_kind)
		if overlay_kind in ["country","menu"]:
			var choices = future_overlay.find_child("CountryChoices" if overlay_kind == "country" else "SystemChoices",true,false)
			if choices: choices.columns = CountryMenu.columns(size.x)
		suspend_background_focus()
		return
	var scroll = future_overlay.find_children("*","ScrollContainer",true,false)
	var at: int = scroll[0].scroll_vertical if not scroll.is_empty() else 0
	match overlay_kind:
		"guide": show_guide()
		"future": show_epilogue()
		_: open_utility(overlay_kind)
	if not is_instance_valid(future_overlay): return
	scroll = future_overlay.find_children("*","ScrollContainer",true,false)
	if not scroll.is_empty(): scroll[0].set_deferred("scroll_vertical",at)

func apply_theme() -> void:
	var t = Theme.new()
	t.default_font = GameText.FACE
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_color("font_disabled_color", "Button", Color("536268"))
	t.set_stylebox("normal", "Button", ticket(Color("fffaf0")))
	t.set_stylebox("hover", "Button", ticket(Color("ffdfa0")))
	t.set_stylebox("pressed", "Button", ticket(GOLD))
	t.set_stylebox("disabled", "Button", ticket(Color("e9e5d9")))
	var focus = box(Color(0,0,0,0), 7, 0)
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	t.set_stylebox("focus", "Button", focus)
	for state in ["normal","hover","pressed","disabled","focus"]:
		t.set_stylebox(state,"OptionButton",t.get_stylebox(state,"Button"))
	for item in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]:
		for type_name in ["OptionButton","CheckButton"]:
			t.set_color(item,type_name,t.get_color(item,"Button"))
	t.set_constant("modulate_arrow","OptionButton",1)
	t.set_stylebox("panel","PopupMenu",box(Color("fffaf0"),12,8))
	t.set_stylebox("hover","PopupMenu",ticket(Color("ffdfa0")))
	t.set_color("font_color","PopupMenu",INK)
	t.set_color("font_hover_color","PopupMenu",INK)
	t.set_stylebox("panel","TooltipPanel",box(Color("184e53"),8,8))
	t.set_color("font_color","TooltipLabel",PAPER)
	t.set_stylebox("normal", "LineEdit", box(Color("e5eef3"), 6, 10))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_selected_color","LineEdit",PAPER)
	t.set_color("selection_color","LineEdit",Color("24575c"))
	t.set_stylebox("panel", "AcceptDialog", box(Color("ffffff"), 10, 24))
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("h_separation", "GridContainer", 12)
	t.set_constant("v_separation", "GridContainer", 10)
	theme = t

func ticket(color: Color) -> StyleBoxFlat:
	var style = box(color,12,8)
	style.border_color = Color("a5b6ac")
	style.set_border_width_all(1)
	return style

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
	l.text = GameText.message(text)
	l.add_theme_font_size_override("font_size", maxi(14,font_size))
	l.add_theme_color_override("font_color", color)
	if font_size >= 19:
		l.add_theme_font_override("font",GameText.HEADLINE)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func button(text: String, action: Callable, important: bool = false) -> Button:
	var b = Button.new()
	b.text = GameText.message(text)
	b.custom_minimum_size.y = 48 if mobile_display() else (44 if narrow else 36)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	if important:
		b.add_theme_font_override("font",GameText.HEADLINE)
		var selected = ticket(GOLD)
		selected.border_color = INK
		b.add_theme_stylebox_override("normal",selected)
		b.add_theme_stylebox_override("hover",ticket(Color("ffd779")))
	return b

func panel(parent: Node, color: Color = Color("ffffff")) -> VBoxContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, 14, 12))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v = VBoxContainer.new()
	p.add_child(v)
	return v

func render() -> void:
	if not playing: return
	if render_busy: return
	render_busy = true
	layout_profile = layout_key()
	map_columns = use_map_columns()
	# Keep a delivery in motion when a fold or a tab switch rebuilds the layout.
	if is_instance_valid(world_map):
		world_map.get_parent().remove_child(world_map)
	if is_instance_valid(food_scene) and food_scene.get_parent() != null:
		food_scene.get_parent().remove_child(food_scene)
	if is_instance_valid(content_margin):
		remove_child(content_margin)
		content_margin.queue_free()
	content_margin = MarginContainer.new()
	content_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		content_margin.add_theme_constant_override("margin_"+edge,8 if narrow else 16)
	add_child(content_margin)
	root_box = VBoxContainer.new()
	content_margin.add_child(root_box)
	var s = session.state
	var view = session.preview()
	lesson = FirstMoves.tip(session)
	if session.tutorial_enabled and narrow_page == 0:
		var focus = TurnPresentation.next_goal(s,goal_focus)
		if goal_focus.is_empty() and lesson.get("action") == "food_pact": focus = "port"
		if focus: selected_region = {"roads":0,"power":1,"port":2}[focus]
	forecast_result = session.forecast() if s.turn < Simulation.turn_limit(session.preview()) else {"ok":false,"error":"Кампания завершена."}
	render_toolbar(root_box)
	if not session.alternative.is_empty():
		var trial_bar = HBoxContainer.new()
		root_box.add_child(trial_bar)
		var compare = button(GameText.format("Эксперимент · %d/%d",[session.alternative.steps,session.alternative.horizon]),func(): open_utility("compare"),true)
		compare.name = "TrialCompare"; compare.size_flags_horizontal = SIZE_EXPAND_FILL
		trial_bar.add_child(compare)
		var home = button("На свой остров",end_alternative)
		home.name = "TrialHome"; trial_bar.add_child(home)
	if narrow_page != 0 and (narrow or session.tutorial_enabled):
		root_box.add_child(button("‹  Вернуться на карту",func(): narrow_page = 0; render()))
	var body = HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	root_box.add_child(body)
	var map_shell = PanelContainer.new()
	map_area = map_shell
	map_shell.size_flags_horizontal = SIZE_EXPAND_FILL
	map_shell.add_theme_stylebox_override("panel",box(PAPER,12,10))
	body.add_child(map_shell)
	map_shell.visible = not narrow or narrow_page == 0
	var split_map = map_columns and session.tutorial_enabled and narrow_page == 0
	var map_scroll = TouchScroll.new()
	map_scroll.name = "MapScroll"
	map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	map_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var map_box = VBoxContainer.new()
	var map_parent: Container = map_box
	if split_map:
		var columns = HBoxContainer.new()
		map_shell.add_child(columns)
		var map_column = VBoxContainer.new()
		map_column.size_flags_horizontal = SIZE_EXPAND_FILL
		columns.add_child(map_column)
		map_parent = map_column
		columns.add_child(map_scroll)
		map_scroll.custom_minimum_size.x = clampf(size.x*.38,248,300)
	else:
		map_shell.add_child(map_scroll)
	map_box.size_flags_horizontal = SIZE_EXPAND_FILL
	map_box.size_flags_vertical = SIZE_EXPAND_FILL
	map_scroll.add_child(map_box)
	var goals = Simulation.island_results(s)
	var next_challenge = goals.size() == 3 and s.turn < Simulation.turn_limit(s)
	var header = HBoxContainer.new()
	header.name = "IslandGoal"
	map_box.add_child(header)
	var progress = IslandGoals.progress(s)
	var goal_copy = VBoxContainer.new()
	goal_copy.add_theme_constant_override("separation",0)
	goal_copy.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(goal_copy)
	goal_copy.add_child(label(progress.title,20,INK,true))
	var count = label(progress.caption,14,GREEN,true)
	count.name = "GoalProgress"
	count.set_meta("phase",progress.phase)
	goal_copy.add_child(count)
	var goals_button = button("Семьи" if s.has("heirs") else "Цели",func(): open_utility("heirs" if s.has("heirs") else "goals"))
	goals_button.name = "OpenGoals"
	header.add_child(goals_button)
	if first_coach and session.tutorial_enabled and narrow_page == 0 and s.turn <= 2 and session.alternative.is_empty() and not (choosing_road and size.y < 700):
		IslandGoals.coach(self,map_box)
	var expanded = session.tutorial_enabled or (s.has("prosperity_turn") and ferry_expanded)
	if choosing_road and mobile_display() and not split_map and size.y < 760:
		header.hide()
	if not is_instance_valid(world_map):
		world_map = MapView.new()
		world_map.region_selected.connect(select_region)
		world_map.venture_pressed.connect(func(key):
			idea_key = key
			idea_page = 0
			open_utility("initiative"))
		world_map.market_pressed.connect(func(): open_utility("market"))
		world_map.neighbour_pressed.connect(func(id):
			selected_partner = id
			open_utility("deals"))
		world_map.ship_pressed.connect(func():
			if session.state.event.get("id") != "grain_ship": open_utility("deals"); return
			choosing_road = false; current_tab = 2; narrow_page = 3; render())
		world_map.ferry_pressed.connect(open_ferry)
		world_map.road_confirmed.connect(confirm_market_road)
		world_map.harvest_pressed.connect(open_road_preview)
		world_map.sign_pressed.connect(func(): open_utility("sign"))
		world_map.change_pressed.connect(func(): open_utility("changes"))
		world_map.resident_pressed.connect(func(who):
			selected_person = who
			open_utility("request" if not ResidentRequests.active(session.state).is_empty() else "people"))
	world_map.size_flags_vertical = SIZE_EXPAND_FILL
	world_map.size_flags_horizontal = SIZE_EXPAND_FILL if split_map else SIZE_FILL
	world_map.visible = not (split_map and size.y < 560 and choosing_road)
	world_map.custom_minimum_size.y = 120 if split_map else (150 if choosing_road else 185)
	if s.has("ventures") and not choosing_road and not split_map: world_map.custom_minimum_size.y = 236
	if not split_map and size.y<630 and s.has("heirs") and s.heirs.has("away"):
		world_map.custom_minimum_size.y = 140
	world_map.road_preview = choosing_road
	world_map.show_harvest = not choosing_road and narrow_page == 0 and s.turn == 0 and session.queued.is_empty() and lesson.get("project") == "roads"
	if choosing_road:
		world_map.set_road_outlook(session.road_delivery_preview(),extra_road_crew)
	world_map.changes.motion = map_motion
	world_map.set_regions(s,selected_region,session.queued)
	map_parent.add_child(world_map)
	if split_map: map_parent.move_child(world_map,0)
	var family_position = map_box.get_child_count()
	if not choosing_road:
		if s.has("crossing") and (not s.crossing.back or s.crossing.back==s.turn):
			preload("res://ui/crossing_panel.gd").entry(self,map_box)
		preload("res://ui/recovery_panel.gd").entry(self,map_box)
		preload("res://ui/initiative_panel.gd").entry(self,map_box)
		AidPanel.entry(self,map_box)
		preload("res://ui/island_council.gd").entry(self,map_box)
		for id in s.report.get("relief",{}):
			LifePanel.relief_button(self,map_box,id)
	if not is_instance_valid(food_scene):
		food_scene = FoodScene.new()
		food_scene.help_requested.connect(func(): open_utility("market"))
		food_scene.replay_started.connect(func():
			if is_instance_valid(world_map):
				world_map.story_busy = true
				world_map.place_buttons())
		food_scene.finished.connect(func():
			if is_instance_valid(world_map):
				world_map.story_busy = false
				world_map.place_buttons())
	(map_parent if split_map and (size.y < 700 or not opening_choice()) else map_box).add_child(food_scene)
	food_scene.size_flags_horizontal = SIZE_EXPAND_FILL
	food_scene.size_flags_vertical = SIZE_EXPAND_FILL if split_map and size.y < 560 and choosing_road else SIZE_SHRINK_END
	food_scene.compact_scene = size.y < 700
	food_scene.motion = map_motion
	food_scene.visible = narrow_page == 0 and (session.tutorial_enabled or choosing_road) and (not split_map or size.y >= 560 or choosing_road)
	world_map.story_expanded = food_scene.visible
	if food_scene.visible: update_food_scene()
	else:
		food_scene.finish()
		world_map.place_buttons()
	if s.has("prosperity_turn") and ferry_expanded and expanded:
		render_ferry(map_box,view)
	elif s.has("heirs"):
		preload("res://ui/heirs_panel.gd").strip(self,map_box)
		map_box.move_child(map_box.get_child(-1),family_position)
		if s.heirs.has("away"):
			preload("res://ui/science_panel.gd").entry(self,map_box)
			map_box.move_child(map_box.get_child(-1),family_position+1)
	elif s.has("chapter") or IslandChapter.available(s):
		ChapterPanel.strip(self,map_box)
	elif s.has("prosperity_turn") and expanded:
		render_ferry(map_box,view)
	elif session.tutorial_enabled or choosing_road:
		if choosing_road: render_road_preview(map_box)
		elif next_challenge: render_prosperity(map_box)
		elif not opening_choice() and s.turn < Simulation.turn_limit(s): render_island_actions(map_box,goals)
	if session.tutorial_enabled: render_upcoming(map_box)
	render_map_story(map_box)
	var side = PanelContainer.new()
	inspector = side
	side.custom_minimum_size.x = 0 if narrow else clampf(size.x*0.34,390,480)
	side.size_flags_horizontal = SIZE_EXPAND_FILL if narrow else SIZE_FILL
	side.add_theme_stylebox_override("panel",box(PAPER,12,12))
	side.visible = narrow_page != 0 or (not narrow and not session.tutorial_enabled)
	body.add_child(side)
	var side_box = VBoxContainer.new()
	side.add_child(side_box)
	main_scroll = TouchScroll.new()
	main_scroll.name = "InspectorScroll"
	main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	side_box.add_child(main_scroll)
	var detail = VBoxContainer.new()
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	main_scroll.add_child(detail)
	match current_tab:
		0: render_region(detail,view)
		1: render_policy(detail,view)
		2: render_event(detail,s)
		3: render_security(detail,view)
	render_turn_bar(root_box)
	# A deferred reflow may rebuild the island while a sheet is already open.
	# Keep the sheet above the new content for both drawing and input hit testing.
	if is_instance_valid(future_overlay):
		move_child(future_overlay,-1)
		suspend_background_focus()
	if is_instance_valid(play_course): move_child(play_course,-1)
	render_busy = false

func render_toolbar(parent: Node) -> void:
	var s = session.state
	var band = PanelContainer.new()
	var surface = box(Color("184e53"),14,9)
	surface.content_margin_left = 13
	surface.content_margin_right = 13
	surface.content_margin_top = 4
	surface.content_margin_bottom = 4
	band.add_theme_stylebox_override("panel",surface)
	parent.add_child(band)
	var rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation",0)
	band.add_child(rows)
	var top = HBoxContainer.new()
	rows.add_child(top)
	var short_screen = size.y < 480 and size.x >= 520
	var two_rows = size.x < 760 and not short_screen
	var title = label("Долгий горизонт",18 if compact else (20 if two_rows else 26),PAPER,two_rows)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.visible = not (short_screen and size.x < 760)
	top.add_child(title)
	var country = button("Страна",func(): open_utility("country"))
	country.name = "OpenCountry"
	top.add_child(country)
	var system = button("Меню",func(): open_utility("menu"))
	system.name = "OpenMenu"
	top.add_child(system)
	var status = HBoxContainer.new()
	if two_rows: rows.add_child(status)
	else: top.add_child(status); top.move_child(status,1)
	var mood = Mood.assess(s)
	var mood_button = button("Оценка" if narrow else mood.name,show_mood)
	mood_button.add_theme_font_size_override("font_size",14)
	for state in ["normal","hover","pressed"]:
		var pill = box(Color("276466") if state == "normal" else Color("337575"),18,8)
		pill.content_margin_left = 38
		mood_button.add_theme_stylebox_override(state,pill)
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		mood_button.add_theme_color_override(state,PAPER)
	mood_button.accessibility_name = tr("Оценка страны. ") + tr(mood.name)
	mood_button.tooltip_text = tr(mood.name) + ": " + tr(mood.reason)
	status.add_child(mood_button)
	var face = Mood.new()
	face.score = mood.score
	mood_button.add_child(face)
	face.custom_minimum_size = Vector2.ZERO
	face.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	face.offset_left = 5
	face.offset_top = -15
	face.offset_right = 35
	face.offset_bottom = 15
	var funds = label(tr("Казна %d") % s.treasury,15,Color("ffe09d"))
	funds.name = "TreasuryCaption"
	funds.size_flags_horizontal = SIZE_EXPAND_FILL
	status.add_child(funds)
	var offset = s.heirs.from+Simulation.Heirs.YEARS if s.has("heirs") else 0
	var last = Simulation.turn_limit(session.preview())-offset
	status.add_child(label(tr("Ход %d/%d") % [mini(last,s.turn+1-offset),last],14,Color("d0ebe4")))

func render_map_story(parent: Node) -> void:
	var s = session.state
	if s.report.get("ship_return",false):
		parent.add_child(label("Корабль вернулся · +3 станка в порту",15,GREEN,true))
	elif s.has("ship_due"):
		var left = maxi(0,s.ship_due-s.turn)
		parent.add_child(label(tr("Станки из порта · ходов до прибытия: %d") % left if left > 0 else "Корабль ждёт мира",14,INK,true))
	if s.get("study_turns",0) > 0 and not session.tutorial_enabled:
		parent.add_child(label(tr("Ребята учатся в городе · осталось ходов: %d") % s.study_turns,14,GREEN,true))
	elif s.report.get("graduate_return",false):
		parent.add_child(label("Выпускники открыли теплицу на полях!",15,GREEN,true))
	if not s.event.is_empty() and session.tutorial_enabled and s.turn < Simulation.turn_limit(session.preview()):
		render_map_event(parent)
	if session.queued.any(func(c): return c.get("action") == "food_pact"):
		parent.add_child(label("Договор на 3 хода. За еду платят предприятия.",15,GREEN,true))
	for c in session.queued:
		if c.get("market",false):
			if Simulation.valid_market_trends(c.get("outlook")):
				parent.add_child(label("Прогноз при выборе",15,INK))
				market_strip(parent,c.outlook)
			else:
				parent.add_child(label("Нажми «Выполнить план», чтобы увидеть результат.",16,INK,true))
			return
	if world_map.market_note:
		var effect: Dictionary = session.state.report.market_effect
		if effect.has("actual"): render_market_comparison(parent,effect)
		else: parent.add_child(label("Стрелки показывают, что изменилось благодаря твоему решению.",16,INK,true))
		return
	if session.tutorial_enabled:
		var builds = session.queued.filter(func(c): return c.type == "project")
		if not builds.is_empty() and s.event.is_empty():
			return # The upcoming-project strip already carries the deadline.
		elif Simulation.island_results(s).size() == 3 and not s.has("stable_quarters") and s.event.is_empty():
			parent.add_child(label("Дальше — еда, оплаченные счета и мир.",15,INK,true))
		return
	var news = s.report.get("news",[])
	var row = HBoxContainer.new()
	parent.add_child(row)
	var has_plan = session.queued.any(func(c): return c.type == "project")
	row.add_child(label("ПЛАН СТРОИТЕЛЬСТВА" if has_plan else ("НА КАРТЕ" if not s.turn else tr("ИТОГ КВАРТАЛА %d") % s.turn),13,GREEN,true))
	if s.turn: row.add_child(button("Все итоги",func(): details_page = 1; open_utility("details")))
	var story = "Выберите на острове поля, город или порт. У каждого района есть идея для развития."
	if not news.is_empty(): story = news[0]
	elif s.turn and not s.log.is_empty(): story = s.log[0]
	for c in session.queued:
		if c.type == "project":
			story = GameText.format("В плане: %s — %s. Строители приступят после завершения хода.", [s.regions[c.region].name,Catalog.PROJECTS[c.project].name.to_lower()])
			break
	parent.add_child(label(story,16,INK,true))

func open_goal(key: String) -> void:
	if IslandGoals.progress(session.state).phase == "ended": show_epilogue(); return
	var stage = IslandGoals.stage(session,key)
	if stage == "planned": open_utility("plan"); return
	if stage == "power_ready": open_utility("goal_power"); return
	close_future()
	goal_focus = key
	if key == "roads" and stage == "available":
		open_road_preview()
		return
	choosing_road = false
	if key == "port":
		current_tab = 3; narrow_page = 4; selected_security = "food_pact"
	else:
		current_tab = 0; narrow_page = 1
		selected_region = 0 if key == "roads" else 1
		selected_project = key
		project_list = false
	render()

func open_road_preview() -> void:
	extra_road_crew = false
	choosing_road = true
	narrow_page = 0
	render()
	world_map.route_target.grab_focus()

func render_road_preview(parent: Node) -> void:
	var row = HBoxContainer.new()
	parent.add_child(row)
	var caption = label("Дорога к рынку",17,INK,true)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(caption)
	row.add_child(button("Отмена",func(): choosing_road = false; render()))
	var options = HBoxContainer.new()
	parent.add_child(options)
	var funds: int = session.preview().treasury
	for fast in [false,true]:
		var terms = Catalog.project_terms(Catalog.market_road_order(fast))
		var crew_name = "Две бригады" if fast else "Одна бригада"
		var selected = fast == extra_road_crew
		var duration = (tr("%d хода") if terms.turns == 2 else tr("%d ход")) % terms.turns
		var choice = button(GameText.format("%s%s\n%s · %d монет", ["✓ " if selected else "",crew_name,duration,terms.cost]),func(): extra_road_crew = fast; render(),selected)
		choice.name = "TwoCrews" if fast else "OneCrew"
		choice.add_theme_font_size_override("font_size",14)
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		choice.disabled = funds < terms.cost
		options.add_child(choice)
	var cost: int = Catalog.project_terms(Catalog.market_road_order(extra_road_crew)).cost
	parent.add_child(label(tr("После заказа в казне %d монет") % (funds-cost),14,MUTED,true))
	var outlook = session.road_delivery_preview()
	if outlook.has("error"): parent.add_child(label(GameText.message(outlook.error),14,WARNING_INK,true))

func update_food_scene() -> void:
	var s = session.state
	var report: Dictionary = s.report
	var baseline: Dictionary = report.get("road_effect",{})
	var heading = "Этот ход"
	if not baseline.is_empty(): heading = "Дорога помогла" if report.food_sold > baseline.food_sold else "Дорога открыта!"
	var key = "actual:%d:%d" % [s.seed,s.turn]
	var actual = s.turn > 0
	if choosing_road:
		var outlook = session.road_delivery_preview()
		if outlook.has("error"):
			food_scene.hide()
			world_map.story_expanded = false
			world_map.story_busy = false
			world_map.place_buttons()
			return
		report = outlook.early if extra_road_crew else outlook.ordinary
		baseline = outlook.ordinary if extra_road_crew else {}
		heading = "Через ход · две бригады" if extra_road_crew else "Через ход · одна бригада"
		key = "preview:"+str(extra_road_crew)
		actual = false
	elif (s.turn == 0 or not session.queued.is_empty()) and forecast_result.ok:
		report = forecast_result.planned.report
		baseline = {}
		heading = "Прогноз плана" if not session.queued.is_empty() else "Без новых решений"
		key = "plan:"+str(session.queued.hash())
		actual = false
	food_scene.action_caption = "Изменить помощь рынку" if world_map.market_pending else ""
	if not choosing_road and not food_scene.action_caption and world_map.market_can_act():
		food_scene.action_caption = "Помочь с покупкой" if world_map.market.food == "Мало денег" else "Пополнить прилавок"
	food_scene.present(report,heading,key,actual,baseline)
	food_scene.visible = not food_scene.frame.is_empty()
	world_map.story_busy = actual and food_scene.time < food_scene.LENGTH
	world_map.place_buttons()

func render_upcoming(parent: Node) -> void:
	var items = TurnPresentation.upcoming(session.state,session.queued)
	if items.is_empty(): return
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	parent.add_child(row)
	for item in items:
		if item.planned and item.region == {"roads":0,"power":1}.get(item.kind,-1) and parent.find_child("IslandAction_"+item.kind,true,false): continue
		var names = {"roads":"Дорога","power":"Электростанция","school":"Колледж","repair":"Ремонт","ship":"Станки","graduates":"Выпускники"}
		var text = GameText.format("%s\n%d х.",[names[item.kind],item.turns])
		if item.get("waiting",false): text = "Груз ждёт мира"
		var b = button(text,func(): open_utility("plan") if item.planned else open_utility("details"))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",13)
		b.accessibility_name = GameText.format("%s. До завершения: %d ходов.",[names[item.kind],item.turns])
		if item.kind == "power": b.accessibility_description = tr("Затем нужен ход на выработку и топливо.")
		row.add_child(b)

func confirm_market_road() -> void:
	if not choosing_road: return
	choosing_road = false
	queue(Catalog.market_road_order(extra_road_crew))

func render_island_actions(parent: Node, goals: Dictionary) -> void:
	var s = session.state
	var focused = TurnPresentation.next_goal(s,goal_focus)
	if goal_focus.is_empty() and lesson.get("action") == "food_pact": focused = "port"
	var trail = HBoxContainer.new()
	trail.add_theme_constant_override("separation",4)
	parent.add_child(trail)
	for step in [["roads","Дорога",MapView.HARVEST_TRUCK],["power","Энергия",MapView.SPRITES.power],["port","Поставки",MapView.GRAIN_BOAT]]:
		var key: String = step[0]
		if learning_level() == 0 and key != focused: continue
		var b = button(("✓ " if goals.has(key) else "")+tr(step[1]),func(): goal_focus = key; render(),focused == key)
		b.name = "Goal_"+key
		if size.x >= 390: b.icon = GameArt.get_icon(key)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",24)
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.disabled = goals.has(key)
		trail.add_child(b)
	trail.visible = learning_level() > 0
	if session.state.report.has("learning_unlocked") and not session.full_controls and not (first_coach and s.turn <= 2):
		var notice = button(tr("Открыто: ")+tr(LearningPath.UNLOCKS[LearningPath.level(s)]),func(): open_utility("journey"))
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(notice)
	var row = VBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	parent.add_child(row)
	for item in [["roads","Дорога к рынку",0,MapView.HARVEST_TRUCK,Color("f8e8bf")],["power","Электростанция в городе",1,MapView.SPRITES.power,Color("f5dfcc")],["port","Договор о поставках еды",2,MapView.GRAIN_BOAT,Color("d6ebe5")]]:
		var key: String = item[0]
		if key != focused: continue
		var cmd = {"type":"security","action":"food_pact"} if key == "port" else {"type":"project","region":item[2],"project":key}
		var pending = session.queued.filter(func(c): return (c.get("action") == "food_pact") if key == "port" else (c.get("project") == key and c.get("region") == item[2]))
		var subtitle = "Договор" if key == "port" else tr("%d монет") % Catalog.PROJECTS[key].cost
		var locked = false
		var detail = ""
		if goals.has(key):
			subtitle = "✓ Готово"
			locked = true
		elif not pending.is_empty():
			if key == "port": subtitle = "В плане · отменить"
			else:
				var terms = Catalog.project_terms(pending[0])
				subtitle = GameText.format("%d монет · %d х. · отменить",[terms.cost,terms.turns])
		elif key == "port" and s.security.has("pact_turns"):
			subtitle = "Ждём груз"
			locked = true
		else:
			for p in s.projects:
				if p.region == item[2] and p.key == key:
					subtitle = tr("Осталось ходов: %d") % p.remaining
					locked = true
			if key == "power" and s.regions[1].built.power > 0:
				subtitle = "Ждём ток"
				locked = true
			if not locked:
				detail = session.plan_error(session.proposed_plan(cmd))
				if detail: subtitle = "Почему?"
		var action_title = item[1]
		if not locked and pending.is_empty() and detail.is_empty():
			action_title = {"roads":"Построить дорогу","power":"Построить электростанцию","port":"Договориться о еде"}[key]
		var b = button(GameText.format("%s\n%s", [action_title,subtitle]),func():
			if detail: show_text(item[1],detail)
			elif not pending.is_empty():
				var rest = session.queued.duplicate()
				rest.erase(pending[0])
				var reason = session.plan_error(rest)
				if reason: show_text("Другие решения зависят от этого",reason)
				else:
					session.queued = rest
					render()
			elif key == "roads":
				open_road_preview()
			else: queue(cmd))
		b.disabled = locked or s.turn >= Simulation.turn_limit(session.preview())
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.icon = GameArt.get_icon(key)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",46)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size",14 if compact else 16)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.name = "IslandAction_"+key
		var surface = ticket(PAPER if not pending.is_empty() else item[4])
		surface.border_color = Color("51726b") if not pending.is_empty() else Color("b3b8a5")
		surface.set_corner_radius_all(12)
		b.add_theme_stylebox_override("normal",surface)
		if goals.has(key):
			b.add_theme_stylebox_override("disabled",ticket(Color("cfeada")))
			b.add_theme_color_override("font_disabled_color",GREEN)
		row.add_child(b)

func render_sign(parent: VBoxContainer) -> void:
	var info: Dictionary = world_map.sign_info
	var river = info.id == "harvest"
	if info.stage == "lead":
		parent.add_child(label("Через ход возможна засуха. Полив защитит урожай." if river else "Через ход возможна перегрузка. Проверка защитит сеть.",16,INK,true))
		for choice in (["protect","stock","sell"] if river else ["protect","stock"]):
			var cmd = {"type":"prepare_sign","id":info.id,"choice":choice}
			var caption = tr(EventSigns.choice_name(info.id,choice))
			if choice == "protect": caption += tr(" · −%d из казны") % EventSigns.COST[info.id]
			if choice == "sell": caption = tr("%d зерна соседу · +%d фермам") % [Catalog.GRAIN_UNITS,Catalog.GRAIN_UNITS*2]
			sign_choice(parent,cmd,caption,info.choice == choice)
		return
	if info.stage == "arrived" and info.hit and session.state.event.get("id") == info.id:
		parent.add_child(label("Без полива урожай сократится на два хода." if river else "Без ремонта часть сети отключится на ход.",16,INK,true))
		var event: Dictionary = Catalog.refresh_legacy_event(session.state.event)
		for choice in ["help","wait"]:
			var cmd = {"type":"event","id":info.id,"choice":choice}
			var caption = tr(event.help if choice == "help" else event.wait)
			if choice == "help": caption += tr(" · −%d из казны") % event.cost
			sign_choice(parent,cmd,caption,info.choice == ("late" if choice == "help" else "stock"))
		return
	if info.choice == "sell":
		parent.add_child(label(tr("%d зерна у соседа. Фермы получили %d монет.") % [Catalog.GRAIN_UNITS,Catalog.GRAIN_UNITS*2],16,INK,true))
	elif info.choice == "protect" and not info.hit:
		parent.add_child(label(tr("Подготовка стоила %d монет. Угроза миновала.") % EventSigns.COST[info.id],16,INK,true))
	elif info.hit and EventSigns.protected(info.choice):
		parent.add_child(label("Вода из канала доходит до полей." if river else "Бригада сохранила мощность сети.",16,GREEN,true))
	elif info.hit:
		parent.add_child(label("Засуха уменьшает урожай. Семьи могут покупать запасы." if river else "Часть мощности сети временно недоступна.",16,INK,true))
	else:
		parent.add_child(label("В этом сезоне засухи нет." if river else "Перегрузки в этом сезоне нет.",16,GREEN,true))
	if info.stage == "result":
		var r = session.state.report
		var amount = tr("Поля дали %d еды.") % session.state.regions[0].last_output.food if river else tr("Доступно %d энергии. Районам нужно %d.") % [r.energy_available,r.energy_need]
		parent.add_child(label(amount,16,INK,true))
		if river:
			var full = r.food_sold >= r.food_need
			var market_line = "Семьи купили всю нужную еду."
			if not full: market_line = "Семьям не хватило денег на еду." if world_map.market.food == "Мало денег" else "На прилавке не хватило еды."
			parent.add_child(label(market_line,16,GREEN if full else ACCENT,true))
	elif info.hit:
		parent.add_child(label("После хода увидите урожай." if river else "После хода увидишь, сколько энергии дала станция.",14,MUTED,true))

func sign_choice(parent: VBoxContainer, cmd: Dictionary, caption: String, picked: bool) -> void:
	var error = session.plan_error(session.proposed_plan(cmd))
	var b = button(("✓ " if picked else "")+caption,func():
		close_future()
		queue(cmd)
		world_map.sign_button.grab_focus(),picked)
	b.name = "SignChoice_"+cmd.choice
	b.disabled = not error.is_empty()
	parent.add_child(b)
	if b.disabled: parent.add_child(label(error,14,MUTED,true))

func render_map_event(parent: Node, sheet: bool = false) -> void:
	var e = Catalog.refresh_legacy_event(session.state.event)
	var row = HBoxContainer.new()
	parent.add_child(row)
	row.add_child(label(e.title,16,INK,true))
	var more = button("?",func(): show_text(e.title,e.body))
	more.custom_minimum_size.x = 44
	more.accessibility_name = GameText.format("Подробнее о событии «%s»", e.title)
	row.add_child(more)
	if e.id == "grain_ship": grain_terms(parent)
	var choices: Container = VBoxContainer.new() if sheet else HBoxContainer.new()
	parent.add_child(choices)
	for choice in ["help","wait"]:
		var cmd = {"type":"event","id":e.id,"choice":choice}
		var picked = session.queued.any(func(c): return c.type == "event" and c.choice == choice)
		var captions = [e.help,e.wait]
		var caption: String = tr(captions[0]) + (" · −%d" % e.cost if e.cost else "") if choice == "help" else tr(captions[1])
		var b = button(("✓ " if picked else "") + caption,func():
			if sheet: close_future()
			queue(cmd),picked)
		if sheet: b.name = "Answer_"+choice
		b.disabled = not session.plan_error(session.proposed_plan(cmd)).is_empty()
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		choices.add_child(b)

func grain_terms(parent: Node) -> void:
	var stock = session.preview().stocks.food
	if session.queued.any(func(c): return c.type == "event" and c.choice == "help"):
		stock += Catalog.GRAIN_UNITS
	var reserve = tr("После продажи останется %d еды") % (stock-Catalog.GRAIN_UNITS) if stock >= Catalog.GRAIN_UNITS else "Для продажи не хватает зерна"
	parent.add_child(label(GameText.format("%s. Предприятиям +16 монет, через 2 кв. +3 станка.", reserve),14,INK,true))

func render_prosperity(parent: Node) -> void:
	var s = session.state
	var r = s.report
	var row = HBoxContainer.new()
	parent.add_child(row)
	for item in [["Еда",r.food_sold >= r.food_need],["Бюджет",Simulation.budget_ready(r)],["Мир",r.get("peaceful_quarter",not s.security.war)]]:
		var b = button(("%s ✓" if item[1] else "%s !") % tr(item[0]),open_prosperity_action.bind(item[0]))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)
	var paths = button("Сравнить пути",func(): open_utility("routes"))
	paths.name = "CompareRoutes"
	parent.add_child(paths)
	var line = IslandGoals.streak_hint(s)
	parent.add_child(label(line,14,INK,true))

func open_ferry() -> void:
	ferry_expanded = true
	choosing_road = false
	narrow_page = 0
	render()
	var active = map_area.find_child("FairChoiceActive",true,false)
	if active: active.grab_focus()

func choose_fair_seating(rule: String) -> void:
	queue({"type":"fair_seating","value":rule})
	var active = map_area.find_child("FairChoiceActive",true,false)
	if active: active.grab_focus()

func render_ferry(parent: Node, view: Dictionary) -> void:
	var s = session.state
	var card = panel(parent,Color("e5f0e9"))
	card.add_child(label("Паром на ярмарку",19,INK,true))
	if s.report.has("ferry_open"):
		var landed: int = s.report.exports.services
		var outcome = tr("Итог · жителям %d, гостям %d. От гостей +%d") % [s.report.services_sold,landed,landed*s.report.get("visitor_fare",Catalog.VISITOR_FARE)] if s.report.ferry_open else "Паром остался в порту из-за войны."
		card.add_child(label(outcome,14,GREEN,true))
	else:
		card.add_child(label("★ " + tr("Победа на ходу %d") % s.prosperity_turn,14,GREEN,true))
	if s.turn >= Simulation.turn_limit(session.preview()): return
	var reports = render_ferry_choices(card,view.get("fair_seating","residents"))
	if not forecast_result.ok:
		card.add_child(label("Ответьте на событие для прогноза рейса.",14,MUTED,true))
		return
	var r: Dictionary = forecast_result.planned.report
	if not r.ferry_open:
		card.add_child(label("Во время войны паром не ходит.",14,MUTED,true))
		return
	if reports.has("residents") and reports.has("visitors"):
		var hint = "Гости займут свободные места."
		if r.produced.services == 0: hint = "Для ярмарки нужны услуги."
		elif reports.visitors[0] < reports.residents[0]: hint = "Бронь гостям оставит меньше мест жителям."
		card.add_child(label(hint,14,MUTED,true))
	var demand = mini(r.service_need,r.service_affordable) + r.get("ferry_limit",Catalog.FERRY_SEATS)
	var port_available = view.regions[2].education < 100 and not view.projects.any(func(p): return p.region == 2)
	if port_available and r.produced.services < demand and s.turn + Catalog.PROJECTS.school.turns < Simulation.turn_limit(session.preview()):
		card.add_child(button(tr("Морской колледж · %d монет") % Catalog.PROJECTS.school.cost,func():
			selected_region = 2
			selected_project = "school"
			current_tab = 0
			narrow_page = 1
			render()))

func render_ferry_choices(card: VBoxContainer, active: String) -> Dictionary:
	var s = session.state
	var table = GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation",4)
	table.add_theme_constant_override("v_separation",2)
	card.add_child(table)
	table.add_child(label(tr("На ход %d") % (s.turn+1),14,MUTED,true))
	var reports = {}
	for rule in Catalog.FAIR_SEATING:
		var picked = rule == active
		var plan = session.queued if picked else session.proposed_plan({"type":"fair_seating","value":rule})
		var reason = "" if picked else session.plan_error(plan)
		var caption = ("✓ " if picked else "") + tr("Жителям" if rule == "residents" else "Гостям")
		var description = tr(Catalog.FAIR_SEATING[rule])
		if forecast_result.ok and reason.is_empty():
			var r: Dictionary = forecast_result.planned.report
			if not picked:
				var alternative = Simulation.step(s,plan,false)
				if alternative.ok: r = alternative.state.report
				else: r = {}
			if r.get("ferry_open",false):
				var guests: int = r.exports.services
				reports[rule] = [r.services_sold,guests,guests*r.get("visitor_fare",Catalog.VISITOR_FARE)]
				description += ". " + tr("Жителям %d, гостям %d, от гостей предприятиям +%d") % [r.services_sold,guests,guests*r.get("visitor_fare",Catalog.VISITOR_FARE)]
		var b = button(caption,choose_fair_seating.bind(rule),picked)
		b.name = "FairChoiceActive" if picked else "FairChoiceOther"
		b.toggle_mode = true
		b.set_pressed_no_signal(picked)
		b.disabled = not reason.is_empty()
		b.accessibility_name = description
		b.tooltip_text = GameText.message(reason)
		b.custom_minimum_size.y = 44
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		table.add_child(b)
	if not reports.is_empty():
		var metrics = ["Жители","Гости","Фирмам\nот гостей"]
		for i in metrics.size():
			table.add_child(label(metrics[i],14,MUTED,true))
			for rule in Catalog.FAIR_SEATING:
				var amount = "—"
				if reports.has(rule):
					var count: int = reports[rule][i]
					amount = "+%d" % count if i == 2 and count > 0 else str(count)
				var value = label(amount,16,GREEN if rule == active else INK)
				value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				table.add_child(value)
	return reports

func open_prosperity_action(topic: String) -> void:
	match topic:
		"Еда":
			if world_map.market_can_act(): open_utility("market")
			else: show_living()
		"Бюджет": open_budget(0)
		"Мир":
			current_tab = 3
			narrow_page = 4
			render()

func render_quick_needs(parent: Node) -> void:
	var r = session.state.report
	var predicted = r.is_empty() and forecast_result.ok
	if predicted: r = forecast_result.planned.report
	if r.is_empty(): return
	parent.add_child(label(tr("Потребности · ") + tr("прогноз" if predicted else "прошедший ход"),12,MUTED))
	var grid = GridContainer.new()
	grid.columns = 3
	parent.add_child(grid)
	for item in [["food","Еда",r.food_sold,r.food_need,Color("c8932d")],["services","Услуги",r.services_sold,r.service_need,Color("8b69b4")],["energy","Энергия",r.energy_available,r.energy_need,Color("358bc0")]]:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(cell)
		var good = item[0]
		var b = button(GameText.format("%s\n%d/%d", [item[1],item[2],item[3]]),func(): show_resource(good,predicted))
		b.add_theme_font_size_override("font_size",14)
		b.tooltip_text = "Нажмите, чтобы узнать причину"
		cell.add_child(b)
		var bar = ProgressBar.new()
		bar.max_value = maxi(1,item[3]); bar.value = item[2]; bar.show_percentage = false
		bar.custom_minimum_size.y = 5
		bar.add_theme_stylebox_override("background",box(Color("e8eef1"),3,0))
		bar.add_theme_stylebox_override("fill",box(item[4],3,0))
		cell.add_child(bar)

func render_turn_bar(parent: Node) -> void:
	var frame = panel(parent,Color("d9e6dc"))
	if status_error: frame.add_child(label(status_text,14,WARNING_INK,true))
	var line = tr("Прогноз")
	if forecast_result.ok:
		line += tr(" казны: %d → %d") % [session.state.treasury,forecast_result.planned.treasury]
	elif not session.state.event.is_empty() and session.state.turn < Simulation.turn_limit(session.preview()): line = "Событие ждёт вашего решения"
	else: line = "Партия завершена"
	var row: Container = VBoxContainer.new() if compact else HBoxContainer.new()
	frame.add_child(row)
	if not session.tutorial_enabled or status_error: row.add_child(label(line,14,INK,true))
	var controls = HBoxContainer.new()
	controls.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(controls)
	if not session.tutorial_enabled or not session.queued.is_empty():
		controls.add_child(button(tr("План · %d") % session.queued.size(),func(): open_utility("plan")))
	var action_name = turn_caption()
	var action = turn_action
	if guided_choice() and narrow_page != 0:
		if selected_project == lesson.project and (not narrow or narrow_page == 1):
			action_name = build_caption()
			action = func(): queue({"type":"project","project":selected_project,"region":selected_region})
		else:
			action_name = "Выбрать дорогу" if lesson.project == "roads" else "Выбрать электростанцию"
			action = func(): select_region(lesson.region)
	if choosing_road:
		action_name = tr("В план: дорога · %d монет") % Catalog.project_terms(Catalog.market_road_order(extra_road_crew)).cost
		action = confirm_market_road
	next_button = button(action_name,action,true)
	next_button.name = "NextTurn"
	var primary = box(Color("ffcb69"),11,8)
	primary.border_color = Color("bc7c31")
	primary.border_width_bottom = 3
	next_button.add_theme_stylebox_override("normal",primary)
	if opening_choice():
		var port = lesson.get("action") == "food_pact"
		var first = button("Заказать еду" if port else "Выбрать дорогу",func():
			if port:
				goal_focus = "port"
				queue({"type":"security","action":"food_pact"})
			else: open_road_preview(),true)
		first.name = "FirstAction"
		first.size_flags_horizontal = SIZE_EXPAND_FILL
		first.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controls.add_child(first)
		next_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_button.text = tr("Пропустить ход")
		next_button.add_theme_stylebox_override("normal",ticket(PAPER))
	elif action_name == "Ответить на событие" and session.state.event.get("id") == "grain_ship":
		next_button.text = tr("Ответить соседу")
	next_button.size_flags_horizontal = SIZE_EXPAND_FILL
	controls.add_child(next_button)

func opening_choice() -> bool:
	return session.tutorial_enabled and session.state.turn == 0 and session.queued.is_empty() and not choosing_road and narrow_page == 0 and session.alternative.is_empty() and not is_instance_valid(play_course)

func guided_choice() -> bool:
	if world_map.market_pending or session.queued.any(func(c): return c.get("action") == "food_pact"): return false
	if lesson.get("stage","") != "choose" or current_tab != 0: return false
	if narrow_page == 0 and not project_list: return true
	return selected_region == lesson.region and not project_list and (selected_project.is_empty() or selected_project == lesson.project)

func turn_caption() -> String:
	if not session.alternative.is_empty() and session.alternative.steps >= session.alternative.horizon: return "Сравнить острова"
	if IslandChapter.available(session.state) and session.state.turn >= Simulation.turn_limit(session.preview()): return "Новая глава"
	if session.state.turn >= Simulation.turn_limit(session.preview()): return "Итоги"
	if IslandChapter.needs_choice(session.preview()): return "Выбрать решение"
	if not forecast_result.ok: return "Ответить на событие"
	return "Выполнить план" if not session.queued.is_empty() else "Следующий ход"

func turn_action() -> void:
	if not session.alternative.is_empty() and session.alternative.steps >= session.alternative.horizon:
		open_utility("compare")
		return
	if IslandChapter.needs_choice(session.preview()) or (IslandChapter.available(session.state) and session.state.turn >= Simulation.turn_limit(session.preview())): open_utility("chapter")
	elif session.state.turn >= Simulation.turn_limit(session.preview()): show_epilogue()
	elif not forecast_result.ok and not session.state.event.is_empty():
		open_utility("answer")
	else: next_turn()

func plan_line(c: Dictionary) -> String:
	match c.type:
		"rebuild": return GameText.message(Simulation.Recovery.ACTION[Simulation.Recovery.KEYS.find(c.key)])
		"initiative": return GameText.message(Simulation.Ideas.TITLES[Simulation.Ideas.ALL.find(c.key)])+" · "+GameText.message("Поддержать" if c.support else "Отказать")
		"grant": return GameText.message(Simulation.Grants.TITLES[Simulation.Discoveries.KEYS.find(c.choice)][c.tier])+" · "+GameText.format("Цена · %d",[c.price])
		"research": return GameText.message(Simulation.Research.TITLES[Simulation.Research.KEYS.find(c.choice)])
		"exchange": return GameText.message(Simulation.Exchange.NAMES[Simulation.Discoveries.KEYS.find(c.choice)])+" · "+GameText.format("Цена · %d",[c.price])
		"discover": return GameText.message(Simulation.Discoveries.TITLES[Simulation.Discoveries.KEYS.find(c.choice)])+" · "+GameText.message(Simulation.Discoveries.CHOICES[Simulation.Discoveries.MODES.find(c.mode)])
		"invite": return GameText.message(Simulation.Science.MOVES[Simulation.Heirs.KEYS.find(c.choice)])
		"heir": return GameText.message(Simulation.Heirs.title(c))
		"league_build": return GameText.message(Simulation.Leagues.SITES[Simulation.Leagues.KEYS.find(c.choice)])
		"league": return GameText.message(Simulation.Leagues.NAMES[Simulation.Leagues.KEYS.find(c.choice)])
		"joint": return GameText.message(Simulation.Joint.ITEMS[c.choice].title)
		"islands": return GameText.message(Simulation.Sea.ACTIONS[c.choice])
		"outreach": return GameText.message(NeighbourDeals.NAMES[c.partner])+" · "+GameText.message(Simulation.Outreach.NAMES[c.choice])
		"community": return GameText.message(Simulation.Community.NAMES[c.value])+" (−%d)" % c.cost
		"resident_request": return GameText.message("Помочь жителю" if c.choice == "accept" else "Отказаться от просьбы")
		"island_goal": return GameText.message(IslandChapter.GOALS[c.value])
		"chapter_choice": return GameText.message(ChapterPanel.CHOICE_NAMES[c.choice])
		"contract": return GameText.format("%s · %s",[NeighbourDeals.NAMES[c.get("partner","harbor")],NeighbourDeals.OFFERS[c.value].name])+" · "+GameText.message("Пробный рейс" if c.get("trial",false) else "Два рейса")
		"trade_rule": return GameText.format("%s · %s",[Catalog.GOOD_NAMES[c.channel],"Запас на 2 хода" if c.value == "reserve" else "Каждый ход"])
		"prepare_sign": return GameText.format("%s · %s",[EventSigns.TITLES[c.id],EventSigns.choice_name(c.id,c.choice)])
		"fair_seating": return GameText.format("Ярмарка · %s",Catalog.FAIR_SEATING[c.value])
		"market_order": return "Разовая закупка еды для рынка"
		"market_payout": return tr("Разовая выплата жителям · %d монет") % Catalog.MARKET_PAYOUT
		"project": return GameText.format("%s · %s (−%d)", [Catalog.DISTRICTS[c.region],Catalog.SCHOOL_NAMES[c.region] if c.project == "school" else Catalog.PROJECTS[c.project].name,Catalog.project_terms(c).cost])
		"tax": return tr("Налог с зарплат: %d%%") % c.value
		"trade":
			if c.has("channel"):
				return GameText.format("%s · %s",["Покупать еду у соседей" if c.channel == "food" else "Продавать материалы соседям","ВКЛ" if c.enabled else "ВЫКЛ"])
			return tr("Торговля: ") + tr({"balanced":"базовое топливо","food":"импорт еды","exports":"экспорт материалов","both":"импорт еды и экспорт материалов"}[c.value])
		"support": return GameText.message("Семьям остаток налога с зарплат после счетов, до 35 монет") if c.get("flexible",false) else tr("Помощь семьям: до %d монет за ход") % c.value
		"auto_credit": return tr("Аварийный заём: ") + tr("включить" if c.value else "выключить")
		"borrow": return tr("Взять в долг: %d") % c.amount
		"repay": return tr("Погасить долг: %d") % c.amount
		"security": return GameText.format("%s (−%d)", [Security.ACTIONS[c.action].name,Security.ACTIONS[c.action].cost]) + (" · "+GameText.message(NeighbourDeals.NAMES[c.partner]) if c.get("partner","") else "")
		"event": return GameText.format("%s: %s", [session.state.event.title,session.state.event.help if c.choice == "help" else session.state.event.wait])
	return str(c.type)

func render_plan(v: VBoxContainer) -> void:
	if session.queued.is_empty():
		v.add_child(label("Новых решений нет",20,INK,true))
		v.add_child(label("Текущие налоги, торговля и начатые стройки продолжат действовать.",15,MUTED,true))
	else:
		for i in range(session.queued.size()):
			var order = session.queued[i]
			v.add_child(label(GameText.format("%d.  %s", [i+1,plan_line(order)]),16,INK,true))
			if order.type=="outreach": v.add_child(button("Изменить решение",func(): AidPanel.open(self)))
			if order.type in ["project","community","outreach","islands","joint","initiative","rebuild","contract","league","league_build","heir","invite","discover","exchange","research","grant"] or order.get("action") in ["food_pact","talk","campaign","purchase","ceasefire"]:
				v.add_child(button("Отменить решение" if order.type in ["outreach","islands","initiative","rebuild","contract","league","league_build","heir","invite","discover","exchange","research","grant"] or order.get("action") in ["talk","campaign","purchase","ceasefire"] else "Снять стройку" if order.type in ["project","community","joint"] else "Отменить договор в плане",func():
					var rest = session.queued.duplicate()
					rest.erase(order)
					if order.type=="outreach":
						rest = rest.filter(func(c):return c.type!="market_order" or c.get("for_outreach")!=true)
					var reason = session.plan_error(rest)
					if reason: show_text("План хода",reason)
					else:
						session.queued = rest
						close_future()
						render()
						open_utility("plan")))
	if forecast_result.ok:
		var p = forecast_result.planned
		preload("res://ui/voices.gd").entry(self,v,p,true)
		var slip = panel(v,Color("e2edde"))
		slip.add_child(label("После следующего хода",18,INK,true))
		if forecast_result.baseline_available and not session.queued.is_empty():
			var note = "При том же ответе на событие, без остальных решений" if not session.state.event.is_empty() else "Без новых решений"
			slip.add_child(label(GameText.format("%s в казне было бы %d. С вашим планом — %d.", [note,forecast_result.baseline.treasury,p.treasury]),15,INK,true))
		for item in [["Казна",session.state.treasury,p.treasury],["Благополучие",session.state.wellbeing,p.wellbeing],["Долг",Simulation.total_debt(session.state),Simulation.total_debt(p)]]:
			slip.add_child(label(GameText.format("%s: %d → %d", item),16,INK,true))
		if p.security.get("ties",{})!=session.state.security.get("ties",{}):
			preload("res://ui/diplomacy.gd").totals(self,slip,session.state,p)
		slip.add_child(label("Прогноз без новых случайных событий.",13,MUTED,true))
	else: v.add_child(label(forecast_result.error,15,ACCENT,true))
	if not session.queued.is_empty():
		v.add_child(button("Снять все решения",func(): close_future(); session.queued.clear(); show_status("План очищен.")))

func render_market_choices(v: VBoxContainer) -> void:
	var view = session.preview()
	var money = world_map.market.food == "Мало денег"
	v.add_child(label("Что изменится после хода",15,INK,true))
	if not session.state.event.is_empty() and not session.queued.any(func(c): return c.type == "event"):
		v.add_child(label(GameText.format("При ответе «%s» на событие", session.state.event.wait),14,MUTED,true))
	if money:
		market_option(v,"Дать семьям деньги","Один раз · платит казна",{"type":"market_payout"})
		market_option(v,"Снизить налог","Больше денег остаётся семьям",{"type":"tax","value":10},view.tax == 10)
	else:
		market_option(v,"Закупить еду","Один раз · платит казна",{"type":"market_order"})
		market_option(v,"Закупать еду у соседей","Каждый ход · платят предприятия",{"type":"trade","channel":"food","enabled":true},Catalog.trade_enabled(view.trade,"food"))
	if world_map.market_pending:
		v.add_child(button("Отменить помощь рынку",func(): close_future(); session.queued = session.queued.filter(func(c): return not c.get("market",false)); render()))

func market_option(v: VBoxContainer, title: String, detail: String, cmd: Dictionary, active: bool = false) -> void:
	cmd.market = true
	var selected = session.queued.any(func(c): return c.type == cmd.type and c.get("market",false))
	var reason = session.plan_error(session.proposed_plan(cmd))
	var suffix = "В плане" if selected else ("Уже действует" if active else reason)
	var card = panel(v,Color("f1ecda"))
	if selected:
		for queued in session.queued:
			if queued.type == cmd.type and queued.get("market",false) and Simulation.valid_market_trends(queued.get("outlook")):
				market_strip(card,queued.outlook)
	elif not suffix:
		var estimate = session.market_estimate(cmd)
		cmd.outlook = estimate.get("actual",{})
		cmd.forecast_evidence = estimate.get("evidence",{})
		if not cmd.outlook.is_empty(): market_strip(card,cmd.outlook)
		else: card.add_child(label("Прогноз пока недоступен",14,MUTED,true))
	var b = button(tr(title) + "\n" + GameText.message(suffix if suffix else detail),func(): close_future(); narrow_page = 0; queue(cmd))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 48
	b.disabled = not suffix.is_empty()
	card.add_child(b)

const MARKET_METRICS = {"food":"Еда","bought":"Покупки","treasury":"Казна"}

func market_cell(parent: Node, key: String, change: int, named: bool) -> void:
	var cell = PanelContainer.new()
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel",box([Color("f9ddc6"),Color("e4e9e2"),Color("c9ebd6")][change+1],6,3))
	parent.add_child(cell)
	var arrow = ["↓","=","↑"][change+1]
	var l = label((tr(MARKET_METRICS[key]) + " " if named else "") + arrow,14 if named else 17,INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.accessibility_name = tr(MARKET_METRICS[key]) + " — " + tr(["меньше","без изменений","больше"][change+1])
	cell.add_child(l)

func market_strip(parent: Node, trends: Dictionary) -> void:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",3)
	parent.add_child(row)
	for key in MARKET_METRICS: market_cell(row,key,trends[key],true)

func render_market_comparison(parent: Node, effect: Dictionary) -> void:
	var has_prediction = effect.has("outlook")
	var verdict = "Без прогноза"
	if has_prediction: verdict = "Как ожидали" if effect.outlook == effect.actual else "Итог отличается"
	parent.add_child(label(GameText.format("%s · %s", [Catalog.MARKET_ACTIONS[effect.action],verdict]),16,INK,true))
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",2)
	parent.add_child(grid)
	grid.add_child(Control.new())
	for key in MARKET_METRICS:
		var heading = label(MARKET_METRICS[key],13,MUTED)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(heading)
	for row in ["outlook","actual"]:
		if not effect.has(row): continue
		grid.add_child(label("Прогноз" if row == "outlook" else "Итог",14,INK))
		for key in MARKET_METRICS:
			if not has_prediction or effect.outlook[key] == effect.actual[key]:
				market_cell(grid,key,effect[row][key],false)
				continue
			var change: int = effect[row][key]
			var why = button(["↓","=","↑"][change+1] + "  ?",show_market_reason.bind(key,effect))
			why.size_flags_horizontal = SIZE_EXPAND_FILL
			why.custom_minimum_size.y = 44
			why.accessibility_name = GameText.format("%s. %s — %s. Почему итог отличается?", ["Прогноз" if row == "outlook" else "Итог",MARKET_METRICS[key],["меньше","без изменений","больше"][change+1]])
			why.tooltip_text = "Почему итог отличается?"
			var highlight = ticket([Color("f9ddc6"),Color("e4e9e2"),Color("c9ebd6")][change+1])
			highlight.border_color = ACCENT
			why.add_theme_stylebox_override("normal",highlight)
			grid.add_child(why)

func show_market_reason(key: String, effect: Dictionary) -> void:
	var card = PanelContainer.new()
	card.set_meta("market_metric",key)
	var style = box(PAPER,12,9)
	style.border_color = INK
	style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel",style)
	var content = VBoxContainer.new()
	card.add_child(content)
	content.add_theme_constant_override("separation",2)
	var heading = HBoxContainer.new()
	content.add_child(heading)
	heading.add_child(label(tr(MARKET_METRICS[key]) + tr(" · почему?"),18,INK,true))
	var close = button("×",world_map.close_reason)
	close.custom_minimum_size = Vector2(44,44)
	close.accessibility_name = "Закрыть подсказку"
	heading.add_child(close)
	var reason: String = effect.get("reasons",{}).get(key,"")
	if reason.is_empty() and key == "bought" and effect.difference == 0:
		reason = Simulation.MarketFeedback.purchase_limit(session.state.report,{})
	if reason.is_empty(): reason = "В этом сохранении есть стрелки, но причина расхождения не записана."
	content.add_child(label(reason,16,INK,true))
	var focus_target = close
	if world_map.market_can_act():
		var caption = "Помочь с покупкой" if world_map.market.food == "Мало денег" else "Пополнить прилавок"
		var help = button(caption,func(): open_utility("market"),true)
		help.custom_minimum_size.y = 44
		content.add_child(help)
		focus_target = help
	world_map.show_reason(card,effect)
	focus_target.grab_focus()

func show_mood() -> void:
	var s = session.state
	var mood = Mood.assess(s)
	var details = GameText.format("%s\nСлабое место: %s.\n\nУсловия жизни: %d/100\nСостояние объектов: %d/100\nКазна: %d · долг: %d\nХудшие отношения: %d/100\nАрмия: %d · дисциплина: %d/100\n\nСмайлик — сигнал по самому слабому из четырёх направлений: жизнь, объекты, финансы, безопасность. Он не заменяет индекс благополучия.\n\nФинансы: 100 минус общий долг (включая просроченные проценты)/3; при казне меньше 30 оценка не выше 35. Безопасность: 25 во время войны или при беспорядках армии; 40 при отношениях ниже 35; иначе 100.\n\nОт 70 — улыбка; 40–69 — внимание; ниже 40 — тревога. Это подсказка модели, не оценка реальной страны.", [mood.name,mood.reason,s.wellbeing,Simulation.average(s,"condition"),s.treasury,Simulation.total_debt(s),s.security.relations,s.security.army,s.security.discipline])
	var advice = {
		"Условия жизни":"Проверь рынок: хватает ли еды и денег на покупки. Потом посмотри услуги.",
		"Дороги и здания":"Постройки изнашиваются. Ремонт поможет им снова работать лучше.",
		"Казна и долг":"Проверь бюджет: сколько приходит налогов и на что уходят деньги.",
		"Безопасность":"Проверь отношения с соседом и дисциплину армии. Переговоры могут помочь сохранить мир."}
	var summary = GameText.format("%s\nСлабое место: %s.",[mood.name,mood.reason])
	summary += "\n\n" + tr(advice[mood.reason])
	summary += "\n\n" + tr("Смайлик предупреждает о самом слабом месте страны. Благополучие отдельно показывает, хватает ли семьям еды и услуг.")
	show_text("Почему такой смайлик?",summary,details)

func learning_level() -> int:
	return 3 if session.full_controls else LearningPath.level(session.state)

func learning_available(feature: String) -> bool:
	return LearningPath.available(session.state,feature,session.full_controls)

func learning_hint(parent: Node, feature: String) -> void:
	parent.add_child(label(feature,20,INK,true))
	parent.add_child(label("Откроется по мере развития острова.",15,MUTED,true))
	parent.add_child(button("Путь острова",func(): open_utility("journey")))

func render_learning_path(parent: Node) -> void:
	var level = LearningPath.level(session.state)
	var explanation = LearningPath.explanation(session.state)
	if not explanation.is_empty(): parent.add_child(label(explanation,15,GREEN,true))
	for i in 4:
		var row = HBoxContainer.new()
		parent.add_child(row)
		var icon = TextureRect.new()
		icon.texture = GameArt.get_icon(["roads","power","school","port"][i])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(52,52)
		row.add_child(icon)
		var copy = VBoxContainer.new()
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(copy)
		copy.add_child(label(("✓ " if i < level else "")+tr(LearningPath.TITLES[i]),17,INK if i <= level else MUTED,true))
		copy.add_child(label(LearningPath.UNLOCKS[i],14,MUTED,true))
	parent.add_child(label(LearningPath.NEXT[level],16,GREEN,true))
	var all_tools = button("Все возможности открыты" if session.full_controls else "Открыть все возможности",func():
		session.full_controls = true
		var error = session.save_game()
		close_future()
		show_status(error if error else "Все возможности открыты",not error.is_empty()))
	all_tools.name = "OpenAllTools"
	all_tools.disabled = session.full_controls
	parent.add_child(all_tools)

func prepare_utility(kind: String, remember: bool = true) -> void:
	var trail = utility_history.duplicate(true)
	var previous_focus = get_viewport().gui_get_focus_owner()
	var root_focus = return_focus
	if remember and is_instance_valid(future_overlay) and overlay_kind != kind:
		var scrolls = future_overlay.find_children("*","ScrollContainer",true,false)
		trail.append({"kind":overlay_kind,"scroll":scrolls[0].scroll_vertical if not scrolls.is_empty() else 0,"focus":str(previous_focus.name) if is_instance_valid(previous_focus) else ""})
	close_future(false)
	utility_history = trail
	overlay_kind = kind
	return_focus = root_focus if root_focus != null else (weakref(previous_focus) if is_instance_valid(previous_focus) else null)
	suspend_background_focus()
	if not playing and is_instance_valid(title_screen): title_screen.set_process_unhandled_key_input(false)

func back_utility() -> void:
	if utility_history.is_empty(): close_future(); return
	var previous = utility_history.pop_back()
	if previous.kind == "guide": show_guide(false)
	else: open_utility(previous.kind,false)
	if not is_instance_valid(future_overlay): return
	var scrolls = future_overlay.find_children("*","ScrollContainer",true,false)
	if not scrolls.is_empty(): scrolls[0].set_deferred("scroll_vertical",previous.scroll)
	var focus = future_overlay.find_child(previous.focus,true,false) if previous.focus else null
	if is_instance_valid(focus): focus.grab_focus.call_deferred()

func back_to_future() -> void:
	if not utility_history.is_empty() and utility_history.back().kind == "future": back_utility()
	else: open_utility("future",false)

func open_utility(kind: String, remember: bool = true) -> void:
	if not session.alternative.is_empty() and kind in ["transfer","replay","future"]: kind = "compare"
	if kind == "goals" and session.state.has("heirs"): kind = "heirs"
	if kind == "updates" and OS.has_feature("google_play"): return
	if kind == "market" and not world_map.market_can_act(): return
	if kind == "sign" and world_map.sign_info.is_empty(): return
	if kind == "changes" and world_map.changes.items.is_empty(): return
	prepare_utility(kind,remember)
	overlay_kind = kind
	future_overlay = Control.new()
	future_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	future_overlay.mouse_filter = MOUSE_FILTER_STOP
	add_child(future_overlay)
	var shade = ColorRect.new()
	shade.color = Color(0.07,0.15,0.2,0.25)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	future_overlay.add_child(shade)
	var card = PanelContainer.new()
	size_utility_card(card,kind)
	future_overlay.set_meta("utility_card",card)
	card.add_theme_stylebox_override("panel",box(PAPER,12,16))
	future_overlay.add_child(card)
	var frame = VBoxContainer.new()
	card.add_child(frame)
	var heading = HBoxContainer.new()
	frame.add_child(heading)
	var titles = {"chapter":"Новая глава","people":"Жители острова","deals":"Заказы соседа","sound":"Звук","details":"Детали страны","plan":"План хода","menu":"Меню игры","country":"Страна","goals":"Цели острова","updates":"Обновления","privacy":"Конфиденциальность","transfer":"Перенести партию"}
	titles.merge({"request":"Просьба жителя","replay":"А если иначе?","compare":"Два пути острова","future":"Мой остров","future_why":"Почему жизнь изменилась?","future_rules":"Что учитывает прогноз?"})
	if kind in ["routes","route_detail"]: titles[kind] = "Пути к ярмарке"
	if kind == "answer": titles.answer = "Событие"
	if kind == "recovery": titles.recovery = "Цена войны" if session.state.security.war else "Восстановление"
	if kind == "initiative": titles.initiative = "Идея жителей"
	if kind == "crossing": titles.crossing = "Два берега"
	if kind == "joint": titles.joint = "Общие стройки"
	if kind == "crisis": titles.crisis = "Три дня помощи"
	if kind == "science_legacy": titles.science_legacy = "Три года спустя"
	if kind == "grants": titles.grants = "Научная репутация"
	if kind == "research": titles.research = "Общие опыты"
	if kind == "discover": titles.discover = "Открытия"
	if kind == "science": titles.science = "Научный центр"
	if kind == "heirs": titles.heirs = "Наследство" if session.state.has("heirs") else "Передача острова"
	if kind == "generation": titles.generation = "20 лет спустя"
	if kind == "leagues": titles.leagues = "Союзы островов"
	if kind == "pairs": titles.pairs = "Соседи между собой"
	if kind == "voices": titles.voices = "Голоса островов"
	if kind == "bargain": titles.bargain = "Условия заказа"
	if kind == "dispute": titles.dispute = "Спор за зерно"
	if kind == "islands": titles.islands = "Архипелаг"
	if kind == "diplomacy": titles.diplomacy = "Дипломатия"
	if kind == "outreach": titles.outreach = "Помощь соседям"
	if kind == "community": titles.community = "Две мечты"
	if kind == "film": titles.film = "Фильм об острове"
	if kind == "celebration": titles.celebration = "Ярмарка открыта!"
	if kind == "licenses": titles.licenses = "Лицензии"
	if kind == "journey": titles.journey = "Путь острова"
	if kind == "goal_power": titles.goal_power = "Запуск станции"
	if kind == "market": titles.market = world_map.market.get("food","Рынок")
	if kind == "sign": titles.sign = EventSigns.caption(world_map.sign_info)
	if kind == "changes": titles.changes = "Причина и результат"
	var title = label(titles[kind],20,INK,true)
	heading.add_child(title)
	var future_detail = kind in ["future_why","future_rules"]
	var close = button("Назад" if future_detail or not utility_history.is_empty() else "Закрыть",back_to_future if future_detail else back_utility)
	close.name = "SheetClose"
	heading.add_child(close)
	close.grab_focus()
	if kind == "film":
		var movie = preload("res://ui/island_finale.gd").new()
		movie.name = "IslandFilm"
		movie.setup(self,frame)
		return
	var scroll = TouchScroll.new()
	scroll.name = "SheetScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_child(scroll)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(v)
	if future_detail:
		if kind == "future_why": FutureStory.render_result(self,v)
		else: FutureStory.render_rules(self,v)
		var back = button("Назад к будущему",back_to_future,true)
		back.name = "FutureBack"
		frame.add_child(back)
		return
	if kind == "future":
		IslandAlbum.render(self,v)
		frame.add_child(button("Вернуться в страну",close_future,true))
		return
	if kind in ["routes","route_detail"]:
		if kind == "routes": route_choice = ""
		var sheet_id = future_overlay.get_instance_id()
		v.minimum_size_changed.connect(func(): resize_overlay.call_deferred(sheet_id))
		preload("res://ui/fair_plans.gd").render(self,v)
		resize_overlay.call_deferred(sheet_id)
		return
	if kind == "request":
		var owner_id = future_overlay.get_instance_id()
		v.minimum_size_changed.connect(func(): resize_overlay.call_deferred(owner_id))
		LifePanel.request(self,v)
		resize_overlay.call_deferred(owner_id)
		return
	if kind == "replay":
		IslandAlbum.moments(self,v)
		return
	if kind == "compare":
		IslandAlbum.compare(self,v)
		return
	if kind == "chapter":
		var chapter_id = future_overlay.get_instance_id()
		v.minimum_size_changed.connect(func(): resize_overlay.call_deferred(chapter_id))
		ChapterPanel.render(self,v)
		resize_overlay.call_deferred(chapter_id)
		return
	if kind == "recovery":
		preload("res://ui/recovery_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "initiative":
		preload("res://ui/initiative_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "crossing":
		preload("res://ui/crossing_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "joint":
		preload("res://ui/joint_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "crisis":
		preload("res://ui/crisis_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "science_legacy":
		preload("res://ui/science_legacy_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "grants":
		preload("res://ui/grant_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "research":
		preload("res://ui/research_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "discover":
		preload("res://ui/discoveries_panel.gd").render(self,v)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "science":
		preload("res://ui/science_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "heirs":
		preload("res://ui/heirs_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "generation":
		preload("res://ui/generation_panel.gd").render(self,v)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "leagues":
		preload("res://ui/league_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "pairs":
		preload("res://ui/port_relations.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "voices":
		preload("res://ui/voices.gd").render(self,v)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "bargain":
		preload("res://ui/bargain.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "dispute":
		preload("res://ui/dispute_panel.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "islands":
		preload("res://ui/island_council.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "diplomacy":
		preload("res://ui/diplomacy.gd").render(self,v,frame)
		resize_overlay.call_deferred(future_overlay.get_instance_id())
		return
	if kind == "outreach":
		var aid_id = future_overlay.get_instance_id()
		v.minimum_size_changed.connect(func(): resize_overlay.call_deferred(aid_id))
		AidPanel.render(self,v,frame)
		resize_overlay.call_deferred(aid_id)
		return
	if kind == "community":
		var pair_id = future_overlay.get_instance_id()
		v.minimum_size_changed.connect(func(): resize_overlay.call_deferred(pair_id))
		preload("res://ui/community_panel.gd").render(self,v)
		resize_overlay.call_deferred(pair_id)
		return
	if kind == "people":
		ChapterPanel.people(self,v)
		return
	if kind == "deals":
		LifePanel.neighbours(self,v)
		return
	if kind == "sound":
		SoundPanel.render(self,v)
		return
	if kind == "changes":
		render_map_change(v)
		return
	if kind == "journey":
		render_learning_path(v)
		return
	if kind == "privacy":
		v.add_child(label("Долгий горизонт работает без аккаунта. Остров, решения и настройки хранятся в памяти устройства. В игре нет рекламы, аналитики и покупок.",16,INK,true))
		v.add_child(label("Код переноса содержит вашу партию. Игра записывает или читает его в буфере обмена только по нажатию. Очистить локальную копию можно в настройках Android, в разделе данных приложения.",16,INK,true))
		if OS.has_feature("google_play"):
			v.add_child(label("По вопросам данных напишите разработчику по адресу поддержки в Google Play.",16,INK,true))
		v.add_child(button("Лицензии",func(): open_utility("licenses")))
		return
	if kind == "licenses":
		var notices = PackedStringArray([Engine.get_license_text(),FileAccess.get_file_as_string("res://art/fonts/OFL.txt")])
		for component in Engine.get_copyright_info():
			notices.append(component.name)
			for part in component.parts:
				notices.append("\n".join(part.copyright) + "\n" + part.license)
		var licenses = Engine.get_license_info()
		for name in licenses:
			notices.append(name + "\n" + licenses[name])
		var legal_text = label("\n\n".join(notices),14,INK,true)
		legal_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(legal_text)
		return
	if kind == "transfer":
		render_transfer(v)
		return
	if kind == "sign":
		render_sign(v)
		return
	if kind == "updates":
		render_android_updates(v)
		return
	if kind == "market":
		render_market_choices(v)
		return
	if kind in ["country","menu","goals","goal_power","answer","celebration"]:
		var overlay_id = future_overlay.get_instance_id()
		v.minimum_size_changed.connect(func(): resize_overlay.call_deferred(overlay_id))
		resize_overlay.call_deferred(overlay_id)
	if kind == "answer":
		render_map_event(v,true)
		return
	if kind == "celebration":
		IslandGoals.celebrate(self,v)
		return
	if kind == "goal_power":
		IslandGoals.power_detail(self,v)
		return
	if kind == "goals":
		IslandGoals.render(self,v)
		return
	if kind == "country":
		CountryMenu.render(self,v)
		var course_button = button("Как играть · короткий курс",start_course,true)
		course_button.name = "StartCourse"
		course_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		frame.add_child(course_button)
		return
	if kind == "plan":
		render_plan(v)
		frame.add_child(button(turn_caption(),func(): close_future(); turn_action(),true))
		return
	if kind == "menu":
		SessionMenu.render(self,v)
		return
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for i in range(3):
		var index = i
		var b = button(["Запасы","Журнал","Отчёт"][i],func(): details_page = index; open_utility("details"),details_page == i)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		tabs.add_child(b)
	if details_page == 1:
		for line in session.state.report.get("news",[]): v.add_child(label(line,15,INK,true))
		for line in session.state.log: v.add_child(label(line,15,INK,true))
	elif details_page == 2:
		render_budget_report(v)
	else:
		var view = session.preview()
		render_quick_needs(v)
		v.add_child(label("Запасы — с учётом плана. Энергия и услуги — за прошедший ход.",14,MUTED,true))
		var grid = GridContainer.new()
		grid.columns = 2
		v.add_child(grid)
		for good in Catalog.GOODS:
			var cell = panel(grid,Color("f2f6f8"))
			icon_heading(cell,good,Catalog.GOOD_NAMES[good])
			var value = str(view.stocks[good])
			if good in ["energy","services"]:
				var r = session.state.report
				value = "Нет отчёта" if r.is_empty() else ("%d/%d" % ([r.energy_available,r.energy_need] if good == "energy" else [r.services_sold,r.service_need]))
			var resource = good
			cell.add_child(button(value,func(): show_resource(resource)))

static func obtainium_link() -> String:
	var config = JSON.parse_string(FileAccess.get_file_as_string("res://data/Fold-updates.json"))
	return "obtainium://app/" + JSON.stringify(config.apps[0]).uri_encode()

func change_game_language(index: int) -> void:
	var path = GameText.settings_path(main_campaign.save_path if main_campaign != null else session.save_path)
	var settings = ConfigFile.new()
	var read_error = settings.load(path)
	if read_error != OK and read_error != ERR_FILE_NOT_FOUND:
		open_utility("menu")
		show_text("Настройки","Не удалось сохранить настройки.")
		return
	var language: String = GameText.LANGUAGES[index]
	settings.set_value("start","language",language)
	if settings.save(path) != OK:
		open_utility("menu")
		show_text("Настройки","Не удалось сохранить настройки.")
		return
	GameText.set_language(language)
	close_future()
	render()
	if is_instance_valid(world_map.reason_card):
		show_market_reason(world_map.reason_card.get_meta("market_metric"),world_map.reason_effect)
	open_utility("menu")

func suspend_background_focus() -> void:
	var background = content_margin if playing else title_screen
	if not is_instance_valid(background): return
	for node in background.find_children("*","Control",true,false):
		if node.focus_mode != FOCUS_NONE:
			suspended_focus.append([weakref(node),node.focus_mode])
			node.focus_mode = FOCUS_NONE

func size_utility_card(card: Control, kind: String) -> void:
	var width = minf(680 if kind == "details" else 420,size.x-24)
	var height = minf(650 if kind == "details" else 510,size.y-24)
	if kind in ["country","menu","goals","goal_power","answer","celebration"]:
		width = minf(680 if size.x >= 620 and kind != "goal_power" else 420,size.x-24)
		if kind == "celebration":
			var picture = card.find_child("FairPicture",true,false)
			if picture: picture.custom_minimum_size.y = clampf(size.y-260,52,170)
		var scroll = card.find_child("SheetScroll",true,false)
		if scroll and scroll.get_child_count():
			height = minf(size.y-24,card.get_combined_minimum_size().y + scroll.get_child(0).get_combined_minimum_size().y - scroll.get_combined_minimum_size().y)
	if kind == "film":
		width = minf(780,size.x-24)
		height = minf(560,size.y-24)
	if kind in ["future","compare"]:
		width = minf(780,size.x-24)
		height = size.y-24
	if kind in ["future_why","future_rules"]:
		height = minf(650,size.y-24)
	if kind == "community": height = minf(760,size.y-24)
	if kind == "deals": height = minf(610,size.y-24)
	if kind in ["request","routes","route_detail","chapter","community","outreach","diplomacy","pairs","leagues","generation","heirs","science","discover","research","grants","science_legacy","crisis","voices","bargain","dispute","islands","joint","crossing","initiative","recovery"]:
		var scroll = card.find_child("SheetScroll",true,false)
		if scroll and scroll.get_child_count():
			height = minf(size.y-24,card.get_combined_minimum_size().y + scroll.get_child(0).get_combined_minimum_size().y - scroll.get_combined_minimum_size().y)
	if kind == "market": height = minf(412,size.y-24)
	if kind == "changes": height = minf(355,size.y-24)
	if kind == "sign":
		var river_choices = world_map.sign_info.stage == "lead" and world_map.sign_info.id == "harvest"
		height = minf(310 if river_choices else 250,size.y-24)
		if size.x >= 610 and size.x > size.y: width = minf(400,size.x*.48)
	card.size = Vector2(width,height)
	card.position = (size-card.size)/2
	if kind == "sign" and size.x < 520 and size.y > height+260: card.position.y = size.y-height-12
	if kind == "sign" and size.x >= 610 and size.x > size.y: card.position.x = size.x-width-12
	if kind == "changes" and size.x < 520 and size.y > height+260: card.position.y = size.y-height-12
	if kind == "changes" and size.x >= 610 and size.x > size.y: card.position.x = size.x-width-12

func render_map_change(v: VBoxContainer) -> void:
	var change = world_map.changes.current()
	if change.is_empty(): return
	v.add_child(label("Ответ в плане" if change.get("planned",false) else ("Нужно решение" if change.get("choice",false) else "За прошедший ход"),13,MUTED))
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",18)
	v.add_child(row)
	for kind in [change.cause,"arrow",change.effect]:
		if kind == "arrow":
			row.add_child(label("×" if change.motion == "stop" else "→",28,INK))
			continue
		var icon = preload("res://ui/cause_icon.gd").new()
		icon.kind = kind
		icon.tint = GREEN if change.tone > 0 else ACCENT
		icon.custom_minimum_size = Vector2(52,52)
		row.add_child(icon)
	v.add_child(label(change.title,20,INK,true))
	v.add_child(label(change.detail,15,INK,true))
	if change.id.begins_with("damage:") or change.id.begins_with("rebuild:"):
		v.add_child(button("Цена войны" if session.state.security.war else "Восстановление",func():open_utility("recovery")))
	if change.id.begins_with("venture:"):
		preload("res://ui/initiative_panel.gd").link(self,v,change.id.get_slice(":",1),0,"Как это работает?","MapVenture")
	if change.id.begins_with("initiative_result:"):
		var key = change.id.get_slice(":",1)
		var story = session.state.get("ideas",{}).get(key,{})
		if story.has("result"):
			var origin = GameText.format("Ход %d",[story.turn])+" · "+GameText.message("Поддержали" if story.support else "Отказали")
			var link = button(origin+" · "+GameText.message(Simulation.Ideas.TITLES[Simulation.Ideas.ALL.find(key)])+"  ›",func():
				idea_key = key
				idea_page = 3
				open_utility("initiative"))
			link.name = "MapIdeaOrigin"
			link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(link)
	if change.get("choice",false):
		var event = Catalog.refresh_legacy_event(session.state.event)
		for choice in ["help","wait"]:
			var answer = choice
			var cmd = {"type":"event","id":event.id,"choice":answer}
			var reason = session.plan_error(session.proposed_plan(cmd))
			var b = button(GameText.message(event.help if answer == "help" else event.wait)+(tr(" · %d монет") % event.cost if answer == "help" and event.cost else ""),func(): close_future(); queue(cmd))
			b.name = "MapEventHelp" if answer == "help" else "MapEventWait"
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.disabled = not reason.is_empty()
			v.add_child(b)
			if reason: v.add_child(label(reason,14,ACCENT,true))
	if world_map.changes.items.size() > 1:
		var navigation = HBoxContainer.new()
		v.add_child(navigation)
		for delta in [-1,1]:
			var direction = delta
			var b = button("←" if delta < 0 else "Следующее →",func(): world_map.changes.next_item(direction); open_utility("changes"))
			b.name = "PreviousMapChange" if delta < 0 else "NextMapChange"
			b.accessibility_name = "Предыдущее изменение" if delta < 0 else "Следующее изменение"
			navigation.add_child(b)

func render_transfer(v: VBoxContainer) -> void:
	v.add_child(label("Скопируйте код в одной версии игры и откройте его в другой на этом устройстве.",16,INK,true))
	var notice = label("",15,GREEN,true)
	var source = session
	if not playing:
		source = GameSession.new()
		source.save_path = session.save_path
		if not source.load_game().is_empty(): source = null
	if source:
		v.add_child(button("Скопировать мою партию",func():
			DisplayServer.clipboard_set(source.transfer_code())
			notice.text = tr("Код скопирован.")))
	var confirm = button("Загрузить эту партию",func():
		var candidate = v.get_meta("candidate")
		candidate.save_path = session.save_path
		var error = candidate.save_game()
		if error:
			notice.text = tr(error)
			return
		close_future()
		enter_game(candidate),true)
	confirm.hide()
	v.add_child(button("Прочитать код из буфера",func():
		var candidate = GameSession.from_transfer(DisplayServer.clipboard_get())
		confirm.visible = candidate != null
		v.set_meta("candidate",candidate)
		notice.text = tr("Остров %d · сыграно кварталов %d. Заменить текущую партию?") % [candidate.state.seed,candidate.state.turn] if candidate else tr("В буфере нет корректного кода партии.")))
	v.add_child(notice)
	v.add_child(confirm)

func render_android_updates(v: VBoxContainer) -> void:
	v.add_child(label("Obtainium проверяет новые версии в фоне, даже когда игра закрыта.",16,INK,true))
	var hint = label("",14,ACCENT,true)
	var open_obtainium = func(link: String):
		if OS.shell_open(link) != OK:
			hint.text = "Установите Obtainium на телефон и попробуйте ещё раз."
			hint.show()
	v.add_child(button("Подключить в Obtainium",open_obtainium.bind(obtainium_link()),true))
	v.add_child(button("Проверить обновление",open_obtainium.bind("obtainium://refresh?id=io.github.evdokimenkoiv.longhorizon")))
	v.add_child(hint)
	hint.hide()
	v.add_child(label("При первой настройке добавьте в Obtainium токен GitHub с правом Contents: Read-only для репозитория long-horizon. Затем подключите игру и подтвердите обновление в Android.",14,MUTED,true))
	v.add_child(button("Скачать Obtainium",func(): OS.shell_open("https://obtainium.imranr.dev/")))
	v.add_child(button("Открыть релизы игры",func(): OS.shell_open(GAME_REPO + "/releases")))

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		navigate_back()
		get_viewport().set_input_as_handled()

func navigate_back() -> void:
	if is_instance_valid(report_dialog) and report_dialog.visible:
		report_dialog.hide()
	elif is_instance_valid(play_course):
		play_course.finish(false)
	elif is_instance_valid(island_setup):
		if island_setup.confirm.visible: island_setup.confirm.hide()
		else: cancel_island_setup()
	elif is_instance_valid(future_overlay):
		back_utility()
	elif choosing_road:
		choosing_road = false
		render()
	elif playing and narrow_page != 0:
		narrow_page = 0
		render()
	elif playing:
		open_utility("menu")
	elif is_instance_valid(title_screen) and title_screen.settings_sheet.visible:
		title_screen.close_settings()
	elif is_instance_valid(title_screen) and title_screen.skip.visible:
		title_screen.finish_intro()
	else:
		request_app_exit()

func request_app_exit() -> void:
	if not playing:
		get_tree().quit()
		return
	var error = session.save_game()
	if error.is_empty(): get_tree().quit()
	else: show_status(error + " Закрытие отменено.",true)

func render_security(v: VBoxContainer, view: Dictionary) -> void:
	preload("res://ui/recovery_panel.gd").entry(self,v,true)
	if learning_available("school"): v.add_child(button("Заказы соседа",func(): open_utility("deals")))
	var m = view.security
	v.add_child(label("Соседние острова",24,INK,true))
	for id in NeighbourDeals.PARTNERS:
		var partner = id
		var text = GameText.message(NeighbourDeals.NAMES[id])+" · "+str(Security.relation(view,id))+"  ›"
		var b = button(text,func():
			selected_partner = partner
			preload("res://ui/diplomacy.gd").open(self))
		b.name = "Diplomacy_"+id
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(b)
	v.add_child(label("Идёт кампания" if m.war else ("Торговый партнёр" if m.relations >= 80 else "Мир · отношения требуют внимания" if m.relations < 35 else "Мир · нейтральные отношения"),16,ACCENT,true))
	var offer = panel(v,Color("e0efdf"))
	offer.add_child(label("Общий договор о еде",18,INK,true))
	var remaining = int(m.get("pact_turns",0))
	if remaining > 0:
		offer.add_child(label("В плане · первая поставка" if remaining == 3 else tr("Осталось поставок по договору: %d") % remaining,15,GREEN,true))
	else:
		offer.add_child(label("Оба острова должны согласиться. Нужно 60 отношений с каждым. Три хода покупаем до 12 порций по 2 монеты.",15,INK,true))
		var error = session.plan_error(session.proposed_plan({"type":"security","action":"food_pact"}))
		var sign_pact = button("В план · договор о еде",func(): queue({"type":"security","action":"food_pact"}))
		sign_pact.disabled = not error.is_empty() or session.state.turn >= Simulation.turn_limit(session.preview())
		offer.add_child(sign_pact)
		if error: offer.add_child(label(error,14,ACCENT,true))
	if session.state.report.has("pact_note"):
		offer.add_child(label(session.state.report.pact_note,14,INK,true))
	if not learning_available("security"):
		learning_hint(v,"Дипломатия и безопасность")
		return
	var grid = GridContainer.new()
	grid.columns = 2
	v.add_child(grid)
	for item in [["Армия",m.army,60],["Дисциплина",m.discipline,100]]:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(cell)
		if compact:
			cell.add_child(label(item[0],13,INK))
			progress_row(cell,"",item[1],item[2],GREEN)
		else:
			progress_row(cell,item[0],item[1],item[2],GREEN)
	v.add_child(label(tr("Сила армии: %d · расходы на неё: %d за ход") % [Security.strength(view),Security.upkeep(view)],16,INK,true))
	if m.war:
		progress_row(v,tr("Кампания %d/4 · цель") % m.elapsed,m.progress,55,Color("cb7951"))
		v.add_child(label("Из-за войны: товаров −20%, поставок −50%. За ход теряем 3 бойца.",15,ACCENT,true))
	elif m.relations < 35:
		v.add_child(label("Риск налёта: нужна боеспособность от 18 или переговоры",15,ACCENT,true))
	if m.army >= 8 and m.discipline < 40:
		v.add_child(label("Беспорядки армии: обучение или возвращение солдат к работе",15,WARNING_INK,true))
	var cards = GridContainer.new()
	cards.columns = 2
	v.add_child(cards)
	for key in Security.ACTIONS:
		if key in ["food_pact","purchase"]: continue
		if key=="ceasefire" and not session.state.security.war: continue
		if key in ["talk","campaign"] and session.state.security.war: continue
		var action_key = key
		var d = Security.ACTIONS[key]
		var short_name = {"recruit":"Набрать солдат","train":"Обучить солдат","talk":"Переговоры","campaign":"Военный поход","ceasefire":"Перемирие","reintegrate":"Вернуть солдат к работе"}[key]
		var b = button(GameText.format("%s\n%d денег", [short_name,d.cost]),func():
			if action_key in ["talk","campaign","ceasefire"]: preload("res://ui/diplomacy.gd").open(self,action_key)
			else:
				selected_security = action_key
				render(),selected_security == key)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		cards.add_child(b)
	if not selected_security.is_empty() and selected_security not in ["talk","campaign","ceasefire"]:
		var d = Security.ACTIONS[selected_security]
		var info = panel(v,Color("fff0dc") if selected_security == "campaign" else Color("e4eff8"))
		info.add_child(label(d.effect,18,INK,true))
		info.add_child(label(d.detail,15,MUTED,true))
		var error = session.plan_error(session.proposed_plan({"type":"security","action":selected_security}))
		var choice = button("Добавить в план",func(): queue({"type":"security","action":selected_security}),true)
		choice.disabled = not error.is_empty() or session.state.turn >= Simulation.turn_limit(session.preview())
		info.add_child(choice)
		if not error.is_empty(): info.add_child(label(error,14,ACCENT,true))
	for c in session.queued:
		if c.type == "security": v.add_child(label(tr("Выбрано: ") + plan_line(c),15,GREEN,true))
	if not session.state.report.is_empty(): v.add_child(label(tr("Последнее: ")+GameText.message(session.state.security.last),14,MUTED,true))
	v.add_child(button("Как сохранить мир?",func(): show_text("Как сохранить мир?", "Переговоры улучшают отношения и помогают торговле. Хорошо обученная армия защищает границу.\n\nВойна уменьшает производство и поставки. Армию нужно оплачивать и после войны.\n\nВ мирное время солдат можно вернуть к работе. Перед этим проверь, хватит ли защиты на границе.", "Можно сочетать разные решения: переговоры и договор, перемирие и возвращение солдат. Одно и то же действие выполняется один раз за квартал.\n\nПереговоры дают +15 выбранному острову и +3 второму. При 80 с обоими предприятия получают на монету больше за материал вне договора.\n\nОборона: боеспособность = армия × дисциплина / 100. При отношениях ниже 35 и боеспособности ниже 18 раз в 4 квартала возможен налёт: состояние приграничного региона −6. В этой модели он происходит по этому правилу, без случайного броска. После кампании или прекращения огня действует пауза 8 кварталов.\n\nКампания: 4 квартала, прогресс каждого хода = (боеспособность −18)/2 +12, в пределах 3–30. От 55 при ненулевой армии — успех: 24 материала и 4 оборудования со склада. Каждый ход армия теряет 3, дисциплина −6. При поражении состояние региона −8.\n\nМирная армия теряет 1 дисциплины за квартал. Если не оплачено содержание — ещё −8. При армии от 8 и дисциплине ниже 40 беспорядки снижают состояние региона на 3 каждый квартал. Возвращение солдат снижает армию на 12, дисциплина +10.\n\nАрмия требует денег даже после победы. Сосед пока моделируется этими правилами: тактики и присоединения территорий нет.")))

func build_caption() -> String:
	return GameText.format("%s · В план за %d", [Catalog.DISTRICTS[selected_region],Catalog.PROJECTS[selected_project].cost])

func render_region(v: VBoxContainer, view: Dictionary) -> void:
	var r = view.regions[selected_region]
	v.add_child(label(GameText.format("%s · %s", [Catalog.DISTRICTS[selected_region],r.name]),21,INK,true))
	if not selected_project.is_empty():
		var places = HBoxContainer.new()
		v.add_child(places)
		for i in range(3):
			var site = i
			var b = button(Catalog.DISTRICTS[i],func(): selected_region = site; render(),i == selected_region)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			places.add_child(b)
	var assets: Array[String] = []
	var finished = session.state.regions[selected_region]
	if finished.built.roads: assets.append(tr("Дороги улучшены · доступность %d/100") % finished.access)
	if finished.built.power: assets.append(tr("Станция · дополнительно %d энергии за последний ход") % finished.extra_energy)
	if finished.built.school: assets.append(GameText.format("%s · навыки %d/100", [Catalog.SCHOOL_NAMES[selected_region],finished.education]))
	if finished.get("grid_out",0): assets.append(tr("Отправлено соседям: %d энергии") % finished.grid_out)
	if finished.get("grid_in",0): assets.append(tr("Из общей сети: %d энергии") % finished.grid_in)
	if selected_region != 2 and session.state.get("study_turns",0): assets.append(tr("Учёба в городе · ходов до возвращения: %d") % session.state.study_turns)
	if selected_region == 0 and session.state.get("graduates",0): assets.append(tr("Теплицы выпускников: %d") % session.state.graduates)
	if finished.built.repair: assets.append(tr("Проведён ремонт · состояние %d/100") % finished.condition)
	if not assets.is_empty() and selected_project.is_empty():
		v.add_child(button("Связи и объекты",func(): show_text(Catalog.DISTRICTS[selected_region],"\n".join(assets))))
	for p in view.projects:
		if int(p.region) == selected_region:
			var started = false
			for existing in session.state.projects:
				if existing.region == selected_region: started = true
			var slip = panel(v,Color("e2edde"))
			slip.add_child(label("Стройка идёт" if started else "Проект в плане",20,INK,true))
			slip.add_child(label(GameText.format("%s · ходов до готовности: %d", [Catalog.SCHOOL_NAMES[selected_region] if p.key == "school" else Catalog.PROJECTS[p.key].name,p.remaining]),16,INK,true))
			if lesson.is_empty(): slip.add_child(label(Catalog.PROJECTS[p.key].description,15,MUTED,true))
			if not started: slip.add_child(button("Проверить план",func(): open_utility("plan")))
			return
	if not selected_project.is_empty():
		if not learning_available(selected_project):
			learning_hint(v,"Станции и договоры" if selected_project == "power" else "Бюджет, кредиты и колледжи")
			return
		var d = Catalog.PROJECTS[selected_project]
		var info = panel(v,Color("f4ebd3"))
		var heading = HBoxContainer.new()
		info.add_child(heading)
		var icon = TextureRect.new()
		icon.texture = GameArt.get_icon(selected_project)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(64,64)
		heading.add_child(icon)
		heading.add_child(label(Catalog.SCHOOL_NAMES[selected_region] if selected_project == "school" else d.name,20,INK,true))
		var effects = {"roads":tr("Качество дорог  %d → %d") % [r.access,mini(100,r.access+15)],"power":tr("Мощность станции  %d → %d") % [r.power,r.power+24],"school":tr("Навыки  %d → %d") % [r.education,mini(100,r.education+12)],"repair":tr("Дороги и здания: состояние до %d/100") % mini(100,r.condition+20)}
		info.add_child(label(effects[selected_project],18,GREEN,true))
		if selected_project == "power": info.add_child(label("Энергия идёт местным производствам и соседним районам.",15,INK,true))
		if selected_project == "school": info.add_child(label(["Теплица на полях → больше еды.","Поля → колледж → домой с проектом теплицы.","Готовит специалистов для услуг в порту."][selected_region],15,INK,true))
		info.add_child(label(tr("Ходов на стройку: %d") % d.turns,15,MUTED))
		var estimate = GameText.format("%s\n\nНа стройку: %d монет, %d материалов, %d оборудования.\nПосле открытия: уход стоит %d монет за ход.", [d.description,d.cost,d.materials,d.equipment,d.upkeep])
		info.add_child(button("Цена и результат",func(): show_text(d.name,estimate)))
		var cmd = {"type":"project","project":selected_project,"region":selected_region,"country":0,"turn":session.state.turn}
		var reason = Simulation.command(view.duplicate(true),cmd)
		if session.tutorial_enabled and selected_region == 0 and selected_project == "roads" and reason.is_empty() and session.state.turn < Simulation.turn_limit(session.preview()) and not finished.built.roads:
			info.add_child(button("Выбрать бригаду на карте",open_road_preview))
		if not reason.is_empty(): info.add_child(label(reason,15,ACCENT,true))
		if not guided_choice():
			var build = button(build_caption(),func(): queue(cmd),true)
			build.disabled = not reason.is_empty() or session.state.turn >= Simulation.turn_limit(session.preview())
			info.add_child(build)
		v.add_child(button("Все проекты",func(): selected_project = ""; project_list = true; render()))
		return
	if not project_list:
		var key = suggest_project(view)
		if selected_region == 2:
			v.add_child(button("Поставки еды через порт",func(): current_tab = 3; narrow_page = 4; render()))
		elif key != "school" and not r.built.school and learning_available("school"):
			v.add_child(button("Открыть агрошколу" if selected_region == 0 else "Открыть городской колледж",func(): selected_project = "school"; render()))
		if guided_choice() and selected_region == lesson.region:
			var d = Catalog.PROJECTS[key]
			v.add_child(label(GameText.format("%s · %d монет · ходов: %d", [d.name,d.cost,d.turns]),17,INK,true))
			v.add_child(button("Все проекты",func(): project_list = true; render()))
			return
		var detail = panel(v,Color("e5edda"))
		detail.add_child(label("ИДЕЯ ДЛЯ РАЙОНА",12,GREEN))
		if key != "":
			var d = Catalog.PROJECTS[key]
			var note = {"roads":tr("Доступность дорог — %d из 100. Улучшение поможет доставлять больше товаров.") % r.access,"power":"Стране не хватает электричества. Станция поднимет мощность, если будет топливо.","school":"Колледж готовит специалистов для местных услуг.","repair":tr("Состояние объектов — %d из 100. Ремонт вернёт часть утраченной мощности.") % r.condition}
			if key == "power":
				var report = forecast_result.planned.report if forecast_result.ok else session.state.report
				if report.get("energy_available",0) >= report.get("energy_need",0): note.power = "Новая станция добавит резерв мощности. Для выработки понадобится топливо."
			detail.add_child(label(note[key],17,INK,true))
			detail.add_child(button(GameText.format("%s · %d монет", [Catalog.SCHOOL_NAMES[selected_region] if key == "school" else d.name,d.cost]),func(): selected_project = key; render(),true))
		else:
			detail.add_child(label("Сейчас можно пропустить стройку и накопить ресурсы.",16,INK,true))
		v.add_child(button("Все проекты",func(): project_list = true; render()))
		return
	v.add_child(label("Все проекты района",20,INK,true))
	var cards = GridContainer.new()
	cards.columns = 2
	v.add_child(cards)
	var titles = {"power":"Электростанция","roads":"Дороги","school":"Колледж","repair":"Ремонт"}
	var benefits = {"power":"Больше энергии","roads":"Лучше доставка","school":"Рост навыков","repair":"Меньше износа"}
	for key in Catalog.LOCAL_PROJECTS[selected_region]:
		if not learning_available(key): continue
		var project_key = key
		var d = Catalog.PROJECTS[key]
		var school_title = ["Агрошкола","Колледж","Морской колледж"][selected_region]
		var benefit = ["Теплица","Практика на полях","Услуги порта"][selected_region] if key == "school" else benefits[key]
		var b = button(GameText.format("%s\n%s\n%d монет · ходов: %d", [school_title if key == "school" else titles[key],benefit,d.cost,d.turns]),func(): selected_project = project_key; render())
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.icon = GameArt.get_icon(key)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",64)
		b.custom_minimum_size.y = 146
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.tooltip_text = tr(d.description)
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.disabled = session.state.turn >= Simulation.turn_limit(session.preview())
		b.add_theme_stylebox_override("normal",ticket({"power":Color("f5dfcc"),"roads":Color("f8e8bf"),"school":Color("e8edda"),"repair":Color("d6ebe5")}[key]))
		cards.add_child(b)

func suggest_project(view: Dictionary) -> String:
	if session.state.turn >= Simulation.turn_limit(session.preview()): return ""
	if lesson.get("region",-1) == selected_region and lesson.get("project","") != "": return lesson.project
	var r = view.regions[selected_region]
	var priorities = Catalog.LOCAL_PROJECTS[selected_region].duplicate()
	if r.condition < 65: priorities.push_front("repair")
	elif selected_region == 1 and r.built.power > 0 and r.built.school == 0: priorities.push_front("school")
	for key in priorities:
		if not learning_available(key): continue
		if Simulation.command(view.duplicate(true),{"country":0,"turn":view.turn,"type":"project","project":key,"region":selected_region}).is_empty(): return key
	return ""

func render_policy(outer_v: VBoxContainer, view: Dictionary) -> void:
	var v = outer_v
	if not learning_available("budget"):
		learning_hint(v,"Бюджет, кредиты и колледжи")
		return
	v.add_child(label("Бюджет страны", 23))
	var pages = GridContainer.new()
	pages.columns = 2
	v.add_child(pages)
	for i in range(4):
		var index = i
		var b = button(["Налоги / выплаты", "Торговля", "Долг", "Отчёт"][i], func(): policy_page = index; render(), policy_page == i)
		b.add_theme_font_size_override("font_size", 14)
		pages.add_child(b)
	if policy_page == 3:
		render_budget_report(v)
		return
	if policy_page == 0:
		v.add_child(label(tr("Налог с зарплат · сейчас %d%%") % session.state.tax, 16, ACCENT))
		var taxes = HBoxContainer.new()
		v.add_child(taxes)
		for rate in [10, 20, 30]:
			var value = rate
			var option = button("%d%%" % rate, func(): queue({"type": "tax", "value": value}), view.tax == rate)
			option.name = "tax_"+str(rate)
			option.custom_minimum_size.x = 48
			option.size_flags_horizontal = SIZE_EXPAND_FILL
			taxes.add_child(option)
		v.add_child(label("Выше налог — больше денег в казне, меньше у семей.",14,MUTED,true))
		v.add_child(label("Помощь семьям · монет за ход", 16, ACCENT, true))
		var support_row = HBoxContainer.new()
		v.add_child(support_row)
		for amount in [0, 15, 35]:
			var value = amount
			var option = button(str(amount), func(): queue({"type": "support", "value": value}), view.support_limit == amount and not view.get("flexible_support",false))
			option.name = "support_"+str(amount)
			option.custom_minimum_size.x = 48
			option.size_flags_horizontal = SIZE_EXPAND_FILL
			support_row.add_child(option)
		var flexible = button("Семьям остаток налога с зарплат после счетов, до 35 монет",func(): queue(preload("res://core/fair_routes.gd").FLEX),view.get("flexible_support",false))
		flexible.name = "FlexibleSupport"
		flexible.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(flexible)
		v.add_child(label("Казна даёт семьям деньги на еду и услуги. Если денег мало, выплатит меньше.",14,MUTED,true))
	elif policy_page == 1:
		for key in ["food","exports"]:
			var channel = key
			var enabled = Catalog.trade_enabled(view.trade,key)
			var name = "Покупать еду у соседей" if key == "food" else "Продавать материалы соседям"
			var toggle = button(GameText.format("%s · %s",[name,"ВКЛ" if enabled else "ВЫКЛ"]),func(): queue({"type":"trade","channel":channel,"enabled":not enabled}),enabled)
			toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			toggle.name = "FoodImportToggle" if key == "food" else "MaterialExportToggle"
			v.add_child(toggle)
		v.add_child(label("Можно покупать еду и продавать материалы одновременно. Деньги тратят и получают предприятия.", 14, MUTED, true))
		ChapterPanel.trade(self,v,view)
		v.add_child(button("Откуда берётся топливо?", func(): show_resource("fuel")))
		if forecast_result.ok:
			var r = forecast_result.planned.report
			var price = int(r.get("material_price",4))
			var pact_units = int(r.get("pact_food",0))
			var parcels = r.get("relief",{}).get("harbor",0)
			var ordinary_food = r.imports.food - pact_units - parcels - r.get("bridge_food",0) - r.get("league_cargo",{}).get("food",0)
			var fuel_price = int(r.get("fuel_price",2))
			var supply = tr("Ожидаемые поставки\nТопливо: %d × %d = %d денег предприятий.\nЕда: %d × 3 = %d денег предприятий.") % [r.imports.fuel,fuel_price,r.imports.fuel*fuel_price,ordinary_food,ordinary_food*3]
			if r.get("league_cargo",{}).has("food"): supply += "\n"+GameText.format("Зерновой путь · еды на склад +%d",[r.league_cargo.food])
			if r.has("bridge_food"): supply += "\n"+GameText.message("По мосту бесплатно ещё 4 еды.")
			if parcels: supply += "\n"+GameText.format("Бесплатных порций · %d",[parcels])
			if pact_units: supply += tr("\nЕда по договору: %d × 2 = %d денег предприятий.") % [pact_units,pact_units*2]
			v.add_child(label(supply + tr("\nЭкспорт материалов: %d. Выручка предприятий: %d.") % [r.exports.materials,r.get("material_revenue",r.exports.materials*price)],15,INK,true))
			v.add_child(label("Деньги за материалы получают предприятия. Казна получает с них налог. 25 материалов остаются для строек.", 14, MUTED, true))
			if Catalog.trade_enabled(view.trade,"exports") and r.exports.materials == 0:
				v.add_child(label("Продавать пока нечего: все материалы нужны в запасе для строек.", 15, ACCENT, true))
	elif policy_page == 2:
		v.add_child(label(tr("Займы сейчас %d · после решений %d / 300") % [session.state.debt, view.debt], 16, ACCENT, true))
		if view.get("interest_arrears",0) > 0:
			v.add_child(label(tr("Неоплаченные проценты: %d · переносятся на следующий ход") % view.interest_arrears,15,WARNING_INK,true))
		var loans = GridContainer.new()
		loans.columns = 2
		v.add_child(loans)
		for amount in [25, 50]:
			var value = amount
			var b = button(tr("Занять %d") % amount, func(): queue({"type": "borrow", "amount": value}))
			b.disabled = view.debt + amount > 300
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			loans.add_child(b)
		for amount in [25, mini(int(view.debt), int(view.treasury))]:
			var value = amount
			var b = button(tr("Вернуть долг · %d") % amount, func(): queue({"type": "repay", "amount": value}))
			b.disabled = amount <= 0 or amount > view.debt or amount > view.treasury
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			loans.add_child(b)
		v.add_child(label("Заём добавит денег в казну. Каждый ход плати 5% за пользование долгом, начиная с этого хода.", 14, MUTED, true))
		v.add_child(button(tr("Автозаём: ") + tr("ВКЛ" if view.auto_credit else "ВЫКЛ"), func(): queue({"type": "auto_credit", "value": not view.auto_credit}), view.auto_credit))
		v.add_child(button("Как работает долг?",func(): show_text("Долг","Заём — деньги сейчас, которые нужно вернуть. Нажми «Вернуть долг», чтобы отдать часть или всю сумму.\n\nКаждый ход казна платит 5% от займа. Доли монеты округляются вверх. Неоплаченные проценты ждут следующего хода; новых процентов на них нет.\n\nМожно занять до 300 монет. Неоплаченные проценты добавляются сверху.\n\nАвтозаём занимает недостающее на уход за постройками, армию и проценты. На стройки и помощь семьям он денег не берёт.")))
	render_forecast(v)

func open_budget(page_index: int) -> void:
	current_tab = 1
	narrow_page = 2
	policy_page = page_index
	render()

func render_forecast(v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	v.add_child(label("ПРОГНОЗ НА СЛЕДУЮЩИЙ ХОД", 14, ACCENT))
	if not forecast_result.ok:
		v.add_child(label(forecast_result.error, 15, MUTED, true))
		return
	var a = forecast_result.baseline
	var b = forecast_result.planned
	var r = b.report
	v.add_child(label(tr("Казна %d → %d") % [session.state.treasury, b.treasury], 25, INK, true))
	if policy_page == 0:
		v.add_child(label(GameText.format("Семьи купят еды %d из %d",[r.food_sold,r.food_need]),16,GREEN if r.food_sold == r.food_need else WARNING_INK,true))
	var operating = r.taxes - r.upkeep - r.support - r.interest
	v.add_child(label(tr("Доходы минус обычные расходы: %+d") % operating, 18, GREEN if operating >= 0 else WARNING_INK, true))
	var bars = BudgetBars.new()
	bars.report = r
	v.add_child(bars)
	if r.support < r.support_limit or r.unmet > 0:
		v.add_child(label(tr("На всё денег не хватит: семьям — %d из %d; неоплаченные счета — %d.") % [r.support, r.support_limit, r.unmet], 15, WARNING_INK, true))
	var details = budget_lines(r) + tr("\n\nПрогноз без новых случайных событий.")
	if forecast_result.baseline_available and not session.queued.is_empty():
		details += tr("\n\nБез новых решений → с твоим планом\nКазна %d → %d\nДеньги семей %d → %d\nБлагополучие %d → %d/100") % [a.treasury,b.treasury,a.households,b.households,a.wellbeing,b.wellbeing]
	elif not forecast_result.baseline_available:
		v.add_child(label("Без денег, добавленных в плане, ответ на событие оплатить нельзя. Выше показан результат со всем твоим планом.", 15, ACCENT, true))
	v.add_child(button("Из чего сложился прогноз?",func(): show_text("Расчёт бюджета",details)))

func budget_lines(r: Dictionary) -> String:
	return ((tr("Лицензия +%d") % r.license_income)+"\n" if r.has("license_income") else "")+tr("Было в казне: %d\nНалог с зарплат: +%d\nНалог с предприятий: +%d\nУход за постройками и армия: −%d\nПомощь семьям: −%d (выбрано %d)\nПроценты по долгу: −%d (нужно %d с учётом старых счетов)\nСтройки, помощь рынку и события: −%d\nЗаймы из плана: +%d\nАвтозаём: +%d\nВозврат долга: −%d\nОсталось: %d · изменение %+d") % [r.treasury_open, r.income_tax, r.business_levy, r.upkeep, r.support, r.support_limit, r.interest, r.interest_due, r.command_spending, r.manual_borrowed, r.borrowed, r.repaid, r.treasury_close, r.balance]

func render_budget_report(v: VBoxContainer) -> void:
	if not session.state.report.is_empty():
		v.add_child(label("ИТОГ ПРОШЕДШЕГО ХОДА", 15, ACCENT))
		v.add_child(label(budget_lines(session.state.report), 16, INK, true))
		v.add_child(label(tr("Из расходов на содержание армия стоит: %d") % session.state.report.get("security_upkeep",0),14,MUTED,true))
	else:
		v.add_child(label("Фактический отчёт появится после хода.", 15, MUTED, true))
	if forecast_result.ok:
		v.add_child(label("ПРОГНОЗ · выбранный пакет", 15, ACCENT))
		v.add_child(label(budget_lines(forecast_result.planned.report), 16, INK, true))
	v.add_child(label("Все суммы — игровые монеты. Налог предприятий: 10% денег, на которые вырос их кошелёк за производство и торговлю. Заём нужно вернуть.", 14, MUTED, true))
	if not session.state.report.is_empty():
		v.add_child(label("Кто кому платил · факт", 16, ACCENT))
		var names = {"treasury": "Казна", "firms": "Предприятия", "households": "Жители", "external": "Внешний мир"}
		var reasons = {"technology:greenhouse":"Капельный полив","technology:solar":"Аккумулятор","technology:ferry":"Парус для парома","license":"Продать лицензию","rebuild":"Вернуть мастеров","pact_food":"Еда по договору с соседом","market_order":"Закупка еды для рынка","market_payout":"Разовая выплата семьям","loan":"Ручной заём", "repayment":"Погашение", "emergency_loan":"Аварийный заём", "fuel_import":"Импорт топлива", "food_import":"Покупать еду у соседей", "wages":"Зарплаты", "income_tax":"Налог с зарплат", "upkeep":"Уход за постройками и армия", "interest":"Проценты", "social_support":"Социальные выплаты", "food_purchase":"Покупка еды", "service_purchase":"Покупка услуг", "material_export":"Продавать материалы соседям", "business_levy":"Сбор предприятий", "event_export":"Экспорт по событию"}
		reasons.crisis_sale = "Продажа еды в неурожай"
		reasons.academy_vouchers = "Покупки за счёт мастерской"
		reasons.fair_visitors = "Билеты гостей ярмарки"
		reasons.grain_sale = "Продажа зерна соседу"
		reasons["prepare:harvest"] = "Подготовка полива"
		reasons["prepare:grid"] = "Проверка электросети"
		for e in session.state.report.ledger:
			var reason = reasons.get(e.reason, "Стройка" if e.reason.begins_with("project:") else (Security.ACTIONS[e.reason.trim_prefix("security:")].name if e.reason.begins_with("security:") else "Ответ на событие"))
			v.add_child(label(GameText.format("%s: %s → %s · %d", [reason, names[e.from], names[e.to], e.amount]), 14, MUTED, true))

func show_text(title: String, text: String, details: String = "") -> void:
	report_dialog.title = GameText.message(title)
	report_content.text = GameText.message(text)
	report_more.text = tr("Показать расчёт")
	report_more.set_meta("details",GameText.message(details))
	report_more.visible = not details.is_empty()
	report_scroll.scroll_vertical = 0
	report_dialog.popup_centered(Vector2i(mini(720, int(size.x)-30), mini(560, int(size.y)-30)))

func show_resource(good: String, use_forecast: bool = false) -> void:
	if good == "services":
		show_living(use_forecast)
		return
	var s = session.state
	var r = s.report
	var heading = "ИТОГ ПРОШЕДШЕГО ХОДА"
	if (r.is_empty() or use_forecast) and forecast_result.ok:
		r = forecast_result.planned.report
		heading = "ПРОГНОЗ СЛЕДУЮЩЕГО ХОДА"
	var text = tr(heading) + "\n\n"
	if good == "energy":
		if not r.is_empty():
			text += tr("Доступно %d; нужно %d; не хватает %d.\n\n") % [r.energy_available, r.energy_need, maxi(0,r.energy_need-r.energy_available)]
			if r.has("grid_loss"): text += tr("Сначала станции питают свой район. Избыток делят соседи с дефицитом. Потери в линиях: %d.\n\n") % r.grid_loss
		text += tr("Энергия производится станциями каждый квартал и не хранится. Выпуск зависит от мощности, состояния станций, топлива и действующих событий. Нехватка энергии ограничивает выпуск еды, материалов и услуг. Большой запас топлива не заменяет исправные станции.")
	else:
		text += tr("На складе сейчас: %d ед.\nПосле подготовленных решений: %d ед.\n\n") % [s.stocks[good], session.preview().stocks[good]]
		if not r.is_empty():
			text += tr("Начало %d · решения %+d\nИзвне +%d · производство +%d\nРасход −%d · экспорт −%d\nКонец квартала: %d ед.\n\n") % [r.opening[good], r.command_stock_delta[good], r.imports[good], r.produced[good], r.used[good], r.exports[good], r.closing[good]]
		if good == "fuel":
			text += tr("Топливо привозят соседи. Предприятия покупают до 18 ед. за ход по 2 монеты; надёжная торговля с Маячным берегом снижает цену до 1. Объём ограничен деньгами предприятий, правилом запаса, событиями и войной. Топливо расходуют станции.")
		elif good == "materials":
			text += tr("Производятся промышленностью. Нужны для оборудования и строек. Экспорт — до 20 по 4 (по 5 при отношениях от 80 в мирное время), с резервом 25. Выручка идёт предприятиям. Поступления извне также включают трофеи успешной кампании.")
		elif good == "food":
			text += tr("Еду производят аграрные предприятия; возможен импорт. Жители покупают по 2 за единицу в пределах денег и предложения. Нехватка еды снижает благополучие.")
		else:
			text += GameText.format("До %d станков за ход. На каждый нужно 2 ед. материалов и %d ед. энергии.",[r.get("workshop_capacity",IslandChapter.workshop_capacity(s)),r.get("unit_energy",Catalog.EQUIPMENT_ENERGY)])
	var explanations = {
		"food":"Еду выращивают на полях и покупают у соседей. На рынке семьи платят за неё своими деньгами. Полный прилавок ещё не значит, что все сыты.",
		"fuel":"Предприятия покупают топливо у соседей через порт. Электростанции сжигают его, чтобы дать свет и запустить производство.",
		"energy":"Станции превращают топливо в энергию. Сначала питают свой район, затем помогают соседним. Энергия нужна каждый ход: накопить её нельзя.",
		"materials":"Заводы делают материалы. Они нужны для строек и сборки станков. Излишки можно продать соседям; деньги получат предприятия.",
		"equipment":"Городская мастерская собирает станки из материалов. Ей нужна энергия, оставшаяся после других производств. Станки нужны для строек."}
	show_text(Catalog.GOOD_NAMES[good],GameText.message(explanations[good]),text)

func show_living(use_forecast: bool = false) -> void:
	var s = session.state
	var text = tr("Благополучие сейчас: %d / 100.\n\n") % s.wellbeing
	var r = s.report
	var predicted = (r.is_empty() or use_forecast) and forecast_result.ok
	if predicted: r = forecast_result.planned.report
	if not r.is_empty():
		text += tr("ПРОГНОЗ ПОКУПОК\n" if predicted else "ПОСЛЕДНИЙ КВАРТАЛ\n") + tr("Еда %d из %d · услуги %d из %d.\n") % [r.food_sold, r.food_need, r.services_sold, r.service_need]
		if r.get("ferry_open",false):
			text += tr("Места на ярмарке используют услуги. Гостям досталось %d, предприятия получили %d монет.\n") % [r.exports.services,r.exports.services*r.get("visitor_fare",Catalog.VISITOR_FARE)]
		text += tr("Еда: ") + GameText.message(Explain.needs(r,"food")) + tr(".\nУслуги: ") + GameText.message(Explain.needs(r,"services")) + ".\n\n"
	text += tr("Индекс постепенно следует за удовлетворением потребностей: еда — 65%, услуги — 35%. Покупки ограничены деньгами жителей и доступными товарами. Налог сокращает деньги, выплаты добавляют их. Если на доступные покупки ещё хватает, индекс не падает просто из-за высокой ставки.\n\nУслуги оказываются каждый квартал и не накапливаются на складе.")
	var brief = tr("Благополучие растёт, когда семьи покупают нужную еду и услуги. На покупки нужны и товары, и деньги. Изменение видно постепенно.")
	if not r.is_empty():
		brief += "\n\n" + tr("Ожидаем после хода:" if predicted else "За прошедший ход:")
		brief += "\n" + tr("Еда: ") + GameText.message(Explain.needs(r,"food")) + "."
		brief += "\n" + tr("Услуги: ") + GameText.message(Explain.needs(r,"services")) + "."
	brief += "\n\n" + tr("Высокий налог оставляет семьям меньше денег. Но если денег всё ещё хватает на покупки, благополучие не падает только из-за налога.")
	show_text("Условия жизни",brief,text)

func render_event(v: VBoxContainer, s: Dictionary) -> void:
	if s.event.is_empty():
		v.add_child(label("Спокойный ход", 24))
		v.add_child(label("Сейчас нет события, требующего ответа. Можно сосредоточиться на развитии и подготовке резервов.", 16, MUTED, true))
		return
	var e = Catalog.refresh_legacy_event(s.event)
	v.add_child(label(e.title, 23, ACCENT, true))
	v.add_child(label(e.body, 16, INK, true))
	if e.id == "grain_ship": grain_terms(v)
	var event_id = str(e.id)
	var help_button = button(tr(e.help) + (tr("\nРасход: %d") % e.cost if e.cost else ""), func(): queue({"type": "event", "id": event_id, "choice": "help"}))
	help_button.disabled = not session.plan_error(session.proposed_plan({"type":"event","id":event_id,"choice":"help"})).is_empty()
	help_button.custom_minimum_size.y = 65
	help_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help_button)
	var wait_button = button(e.wait, func(): queue({"type": "event", "id": event_id, "choice": "wait"}))
	wait_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(wait_button)
	for c in session.queued:
		if c.type == "event":
			v.add_child(label(tr("Выбрано: ") + tr(e.help if c.choice == "help" else e.wait) + tr(". Можно изменить до завершения хода."), 14, GREEN, true))

func select_region(index: int) -> void:
	choosing_road = false
	selected_project = str(lesson.get("project","")) if lesson.get("region",-1) == index else ""
	project_list = false
	selected_region = index
	current_tab = 0
	narrow_page = 1
	render()

func queue(c: Dictionary) -> void:
	choosing_road = false
	if session.state.turn >= Simulation.turn_limit(session.preview()) and c.type != "island_goal":
		show_status("Партия закончилась. Посмотри итоги или начни новый остров.", true)
		return
	var scroll_position = main_scroll.scroll_vertical if is_instance_valid(main_scroll) else 0
	var error = session.queue_command(c)
	if error.is_empty(): game_audio.confirm()
	if error.is_empty() and c.type == "project":
		selected_project = ""
		project_list = false
		if narrow or session.tutorial_enabled: narrow_page = 0
	if error.is_empty() and c.get("action") == "food_pact":
		selected_security = ""
		if narrow: narrow_page = 0
	show_status(error if not error.is_empty() else "Добавлено в план. Нажми «Выполнить план», чтобы выполнить.", not error.is_empty())
	main_scroll.set_deferred("scroll_vertical", scroll_position)

func show_status(text: String, error: bool = false) -> void:
	status_text = text
	status_error = error
	render()

func next_turn() -> void:
	var before = session.state
	choosing_road = false
	var error = session.advance()
	if not error.is_empty():
		if not session.state.event.is_empty():
			current_tab = 2
			narrow_page = 3
		show_status(error, true)
		return
	current_tab = 0
	narrow_page = 0
	selected_project = ""
	project_list = false
	if session.state.turn > 2: first_coach = false
	game_audio.turn(before,session.state)
	album_cache.clear()
	var saved = session.save_game()
	show_status("Квартал завершён. " + ("Партия сохранена." if saved.is_empty() else saved), not saved.is_empty())
	if not session.alternative.is_empty() and session.alternative.steps >= session.alternative.horizon: open_utility("compare")
	elif session.alternative.is_empty() and saved.is_empty() and not before.has("prosperity_turn") and session.state.has("prosperity_turn") and not is_instance_valid(play_course):
		open_utility("celebration")
	elif session.alternative.is_empty() and session.state.turn >= Simulation.turn_limit(session.state) and saved.is_empty() and not is_instance_valid(play_course):
		open_utility("heirs" if session.state.has("heirs") else "film")

func save_game() -> void:
	var error = session.save_game()
	show_status("Партия и подготовленные решения сохранены." if error.is_empty() else error, not error.is_empty())

func load_game() -> void:
	var error = session.load_game()
	if error.is_empty():
		enter_game(session)
	show_status("Партия восстановлена." if error.is_empty() else error, not error.is_empty())

func new_world() -> void:
	if not seed_text.is_valid_int():
		show_text("Код нового мира","Код мира должен быть целым числом.")
		return
	open_island_setup(int(seed_text),session.tutorial_enabled)

func close_future(clear_history: bool = true) -> void:
	if clear_history:
		deal_page = 0
		utility_history.clear()
		overlay_kind = ""
	if not playing and is_instance_valid(title_screen): title_screen.set_process_unhandled_key_input(true)
	for item in suspended_focus:
		var node = item[0].get_ref()
		if is_instance_valid(node): node.focus_mode = item[1]
	suspended_focus.clear()
	if is_instance_valid(future_overlay):
		remove_child(future_overlay)
		future_overlay.queue_free()
		future_overlay = null
	if return_focus != null:
		var node = return_focus.get_ref()
		if is_instance_valid(node) and node.is_inside_tree(): node.grab_focus()
	return_focus = null

func show_epilogue() -> void:
	open_utility("future")

func begin_alternative(index: int) -> void:
	var trial = session.start_alternative(index)
	if trial == null: return
	var error = session.save_game()
	if error:
		show_text("А если иначе?",error)
		return
	if is_instance_valid(play_course): play_course.finish(false)
	close_future()
	main_campaign = session
	session = trial
	album_cache.clear()
	current_tab = 0; narrow_page = 0; choosing_road = false
	selected_project = ""; project_list = false
	goal_focus = ""; selected_security = ""; ferry_expanded = false
	compare_trial = true
	show_status("Эксперимент: выбери другой путь. Основной остров сохранён.")

func end_alternative() -> void:
	if main_campaign == null: return
	if is_instance_valid(play_course): play_course.finish(false)
	close_future()
	session = main_campaign
	main_campaign = null
	album_cache.clear()
	current_tab = 0; narrow_page = 0; choosing_road = false
	selected_project = ""; project_list = false
	goal_focus = ""; selected_security = ""; ferry_expanded = false
	show_status("Ты снова на своём острове. Его решения сохранены.")

func icon_heading(v: Node, kind: String, text: String) -> void:
	var row = HBoxContainer.new()
	v.add_child(row)
	var icon = Symbol.new()
	icon.kind = kind
	icon.tint = {"food":Color("c78b25"),"fuel":Color("758297"),"energy":Color("e1a323"),"materials":Color("cd7154"),"equipment":Color("6578c7"),"services":Color("8f62b4")}.get(kind, GREEN)
	row.add_child(icon)
	row.add_child(label(text, 14, INK, true))
func progress_row(v: Node, text: String, value: int, total: int, color: Color) -> void:
	v.add_child(label(("%d / %d" % [value,total]) if text.is_empty() else (GameText.format("%s · %d/%d", [text,value,total])), 16, INK, true))
	var bar = ProgressBar.new()
	bar.max_value = maxi(1,total)
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size.y = 9
	bar.add_theme_stylebox_override("background", box(Color("dce6eb"), 5, 0))
	bar.add_theme_stylebox_override("fill", box(color, 5, 0))
	v.add_child(bar)

func show_guide(remember: bool = true) -> void:
	prepare_utility("guide",remember)
	future_overlay = PanelContainer.new()
	future_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	future_overlay.add_theme_stylebox_override("panel", box(Color("edf3f6"), 0, 16 if narrow else 32))
	add_child(future_overlay)
	var frame = VBoxContainer.new()
	future_overlay.add_child(frame)
	frame.add_child(label("Страна работает благодаря обмену", 24 if narrow else 32, INK, true))
	frame.add_child(label("Цель — обеспечить еду и услуги, сохранив средства для будущего развития.", 17, MUTED, true))
	var scroll = TouchScroll.new()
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
		card.add_child(label(tr("Сейчас: %d денег") % item[1],19,INK,true))
		card.add_child(label(item[2],16,MUTED,true))
	content.add_child(label("Один ход: от производства к покупкам",22,INK,true))
	var r = forecast_result.planned.report if forecast_result.ok else session.state.report
	var has_report = not r.is_empty()
	content.add_child(label(tr("Суммы ниже — ") + tr("прогноз выбранных решений." if forecast_result.ok else "результат прошедшего хода."),14,MUTED,true))
	var steps = [
		["1 · Топливо → производство", "Предприятия покупают топливо у внешних поставщиков. Станции дают энергию, которая нужна для выпуска товаров. Запас топлива и мощность станций — разные ограничения."],
		["2 · Предприятия → жители", tr("Выплаченные зарплаты: %d. Часть зарплаты затем уходит в казну как налог.") % int(r.get("wages",0)) if has_report else "Предприятия платят зарплаты. Их размер зависит от выпуска и денег предприятий."],
		["3 · Налоги → казна → расходы", tr("Налоги +%d; содержание −%d; выплаты жителям −%d; проценты −%d. Стройки, события и займы проверяйте отдельно в бюджете.") % [r.taxes,r.upkeep,r.support,r.interest] if has_report else "Государство оплачивает содержание, проценты, социальные выплаты и выбранные стройки."],
		["4 · Жители → предприятия", "Жители сначала покупают еду, затем услуги. Цена — 2 за единицу. Покупки ограничены и наличием товаров, и оставшимися деньгами."],
		["5 · Покупки → благополучие", "Потребности: еда — 65% индекса, услуги — 35%. Индекс меняется постепенно. Высокий налог не снижает его напрямую, пока денег на покупки хватает."]]
	for item in steps:
		var card = panel(content)
		card.add_child(label(item[0],18,INK,true))
		card.add_child(label(item[1],16,MUTED,true))
	var why = panel(content,Color("fff0d8"))
	why.add_child(label("Экспорт и высокий налог не гарантируют рост казны",20,ACCENT,true))
	why.add_child(label("Экспортная выручка достаётся предприятиям. Казна получает только налоги и сборы. Если расходы выше сборов, деньги убывают даже при ставке 30%. Заём покрывает разрыв сейчас, но добавляет долг и проценты.",17,INK,true))
	content.add_child(label("Найди, чего не хватает → выбери помощь → посмотри прогноз → нажми «Выполнить план». До этого план можно изменить. Новые здания работают после постройки и требуют денег на уход.",17,INK,true))
	var back = button("Назад" if not utility_history.is_empty() else "Понятно, вернуться к игре",back_utility,true)
	back.name = "GuideBack"
	frame.add_child(back)
	back.grab_focus()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_DPI_CHANGE,NOTIFICATION_APPLICATION_RESUMED] and is_node_ready():
		fit_window.call_deferred()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree():
		get_window().title = tr("Долгий горизонт")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_app_exit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		navigate_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and playing:
		session.save_game()

func capture_and_exit() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	var error = image.save_png(capture_path)
	print("CAPTURE_RESULT=", error, " SIZE=", size)
	get_tree().quit(0 if error == OK else 1)

func click_test_button(container: Node, caption: String) -> void:
	for b in container.find_children("*","Button",true,false):
		if b.text == caption and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return
	assert(false,"Missing action: " + caption)

func test_first_moves() -> void:
	session.save_path = "res://.local/coach-test.json"
	var original_size = get_window().size
	get_window().size = Vector2i(320,740)
	await get_tree().process_frame
	await get_tree().process_frame
	narrow_page = 0
	render()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(lesson.stage == "choose" and lesson.project == "roads")
	assert(world_map.harvest_button.is_visible_in_tree())
	world_map.harvest_button.pressed.emit()
	assert(world_map.route_target.visible and session.queued.is_empty())
	assert(not world_map.harvest_button.visible)
	assert(next_button.text == "В план: дорога · 60 монет")
	get_window().size = Vector2i(900,740)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(choosing_road and session.state.turn == 0 and session.queued.is_empty())
	click_test_button(map_area,"Отмена")
	assert(not choosing_road and session.queued.is_empty())
	get_window().size = Vector2i(320,740)
	await get_tree().process_frame
	await get_tree().process_frame
	find_child("FirstAction",true,false).pressed.emit()
	world_map.route_target.pressed.emit()
	assert(not choosing_road and session.queued.size() == 1 and session.queued[0].region == 0)
	click_test_button(map_area,"Дорога к рынку\n60 монет · 2 х. · отменить")
	assert(session.queued.is_empty())
	await get_tree().process_frame
	var spot = world_map.badge(0,world_map.plate()).get_center()
	assert(world_map.district_at(spot) == 0)
	world_map.map_buttons[0].pressed.emit()
	assert(session.queued.is_empty() and selected_project == "roads")
	# Opening the inner screen with an unconfirmed card must not book a project.
	get_window().size = Vector2i(1200,1000)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not narrow and map_area.visible and inspector.visible)
	assert(selected_region == 0 and selected_project == "roads" and lesson.project == "roads")
	assert(session.state.turn == 0 and session.queued.is_empty())
	click_test_button(content_margin,build_caption())
	get_window().size = Vector2i(320,740)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(narrow and map_area.visible and session.queued.size() == 1 and session.state.turn == 0)
	assert(lesson.stage == "planned" and world_map.work[0].planned)
	open_utility("plan")
	click_test_button(future_overlay,"Снять все решения")
	assert(lesson.stage == "choose" and session.queued.is_empty())
	world_map.map_buttons[0].pressed.emit()
	click_test_button(content_margin,build_caption())
	next_button.pressed.emit()
	assert(lesson.stage == "work" and session.state.projects[0].remaining == 1)
	assert(world_map.road_age.is_empty())
	assert(session.save_game().is_empty())
	var keep = session.state.duplicate(true)
	menu_page = 1
	open_utility("menu")
	var guidance = future_overlay.find_child("MapGuidance",true,false)
	guidance.button_pressed = false
	close_future()
	assert(lesson.is_empty() and session.state == keep)
	var resumed = GameSession.new(11)
	resumed.save_path = session.save_path
	assert(resumed.load_game().is_empty() and not resumed.tutorial_enabled)
	assert(session.save_game().is_empty() and session.load_game().is_empty() and not session.tutorial_enabled)
	resumed.tutorial_enabled = true
	session = resumed
	render()
	var delayed = GameSession.new(42)
	delayed.queue_command({"type":"project","project":"school","region":0})
	assert(FirstMoves.tip(delayed).stage == "busy" and delayed.queued.size() == 1)
	next_button.pressed.emit()
	assert(lesson.project == "power" and world_map.market.crop and world_map.market.food == "Еды хватило")
	assert(world_map.road_age.has(0))
	world_map._process(1.2)
	var travel_time = world_map.road_age[0]
	render()
	assert(world_map.road_age[0] == travel_time)
	# The stall can be full while households struggle to afford food.
	var lean = session.state.duplicate(true)
	lean.report.merge({"food_available":90,"food_affordable":5,"food_sold":5},true)
	lean.wellbeing = lean.history[-2].wellbeing - 1
	var basket = MapView.market_result(lean)
	assert(basket.crop and basket.on_sale and basket.food == "Мало денег" and basket.trend == -1)
	assert(is_equal_approx(basket.basket_fill,5.0/lean.report.food_need))
	lean.regions[0].last_output.food = 0
	lean.report.merge({"food_available":0,"food_affordable":90,"food_sold":0},true)
	lean.wellbeing = lean.history[-2].wellbeing
	basket = MapView.market_result(lean)
	assert(not basket.crop and not basket.on_sale and basket.food == "Мало еды" and basket.trend == 0)
	lean.regions[0].built.roads = 0
	assert(MapView.market_result(lean).food == "Мало еды")
	find_child("Goal_power",true,false).pressed.emit()
	click_test_button(map_area,"Построить электростанцию\n90 монет")
	assert(session.queued.size() == 1 and session.queued[0].project == "power" and narrow_page == 0)
	find_child("Goal_port",true,false).pressed.emit()
	click_test_button(map_area,"Договориться о еде\nДоговор")
	click_test_button(map_area,"Договор о поставках еды\nВ плане · отменить")
	assert(session.queued.size() == 1 and Simulation.island_results(session.state).size() == 1)
	click_test_button(map_area,"Договориться о еде\nДоговор")
	for i in range(4):
		if not session.state.event.is_empty():
			assert(not next_button.disabled and turn_caption() == "Ответить на событие")
			click_test_button(map_area,session.state.event.wait)
		next_button.pressed.emit()
		if i == 2: assert(lesson.stage == "ready" and world_map.light_age.is_empty())
	assert(session.state.turn == 6 and lesson.stage == "lit" and lesson.message.contains(str(session.state.regions[1].extra_energy)))
	assert(world_map.light_age.has(1))
	var dry = GameSession.new(42)
	dry.state = session.state.duplicate(true)
	dry.state.regions[1].extra_energy = 0
	for r in dry.state.regions: r.grid_gain = 0
	world_map.set_regions(dry.state,1,[])
	assert(world_map.light_age.is_empty() and world_map.road_age.has(0))
	assert(FirstMoves.tip(dry).stage == "ready")
	assert(Simulation.island_results(session.state) == {"roads":2,"port":3,"power":6})
	assert(session.save_game().is_empty() and session.load_game().is_empty())
	assert(Simulation.island_results(session.state).size() == 3)
	click_test_button(map_area,"Цели")
	assert(overlay_kind == "goals")
	close_future()
	assert(IslandGoals.progress(session.state).phase == "stability" and session.state.regions[0].built.roads == 1 and session.state.regions[1].built.power == 1)
	get_window().size = original_size
	await get_tree().process_frame
	await get_tree().process_frame
	print("FIRST_MOVES_OK")

func test_market_decisions() -> void:
	var original_size = get_window().size
	get_window().size = Vector2i(320,740)
	await get_tree().process_frame
	await get_tree().process_frame
	for money in [true,false]:
		session = GameSession.new(42)
		session.save_path = "res://.local/market-test.json"
		session.queue_command({"type":"project","region":0,"project":"roads"})
		assert(session.advance().is_empty() and session.advance().is_empty())
		if money:
			session.state.households = 0
			session.state.firms = 0
			session.state.support_limit = 0
		else:
			session.state.stocks.food = 0
			for r in session.state.regions: r.farm = 0
		session.queue_command({"type":"event","id":session.state.event.id,"choice":"wait"})
		assert(session.advance().is_empty())
		current_tab = 0
		narrow_page = 0
		render()
		await get_tree().process_frame
		world_map._process(3)
		assert(food_scene.help.is_visible_in_tree() and food_scene.help.size.y >= 44)
		var before = session.state.duplicate(true)
		food_scene.help.pressed.emit()
		assert(overlay_kind == "market" and session.queued.is_empty())
		var caption = "Дать семьям деньги\nОдин раз · платит казна" if money else "Закупить еду\nОдин раз · платит казна"
		click_test_button(future_overlay,caption)
		assert(session.state == before and session.queued.size() == 1 and next_button.text == "Выполнить план")
		var outlook = session.queued[0].outlook.duplicate()
		assert(session.save_game().is_empty() and session.load_game().is_empty() and session.queued[0].outlook == outlook)
		food_scene.help.pressed.emit()
		click_test_button(future_overlay,"Отменить помощь рынку")
		assert(session.queued.is_empty() and world_map.market_note.is_empty())
		food_scene.help.pressed.emit()
		click_test_button(future_overlay,caption)
		next_button.pressed.emit()
		assert(session.state.turn == before.turn + 1 and session.state.report.market_effect.difference > 0)
		assert(session.state.report.market_effect.actual == outlook and session.state.report.market_effect.outlook == outlook)
		assert(world_map.market_note.contains("купили больше") and map_area.visible)
		assert(session.load_game().is_empty() and session.state.report.has("market_effect"))
	get_window().size = original_size
	await get_tree().process_frame
	await get_tree().process_frame
	print("MARKET_DECISIONS_OK")

func run_ui_test() -> void:
	get_window().size = Vector2i(1280,800)
	await get_tree().process_frame
	await get_tree().process_frame
	await test_first_moves()
	await test_market_decisions()
	session = GameSession.new(42)
	session.tutorial_enabled = false
	selected_project = ""
	selected_region = 0
	session.save_path = "res://.local/ui-test-save.json"
	open_budget(0)
	queue({"type":"support", "value":0})
	queue({"type":"tax", "value":30})
	open_budget(2)
	queue({"type":"borrow", "amount":50})
	assert(session.preview().debt == 50 and session.state.debt == 0)
	open_budget(1)
	show_resource("fuel")
	assert(report_content.text.to_lower().contains("предприятия"))
	report_dialog.hide()
	open_budget(3)
	assert(forecast_result.ok)
	session.queued.clear()
	render()
	world_map.map_buttons[0].pressed.emit()
	assert(current_tab == 0 and narrow_page == 1 and not project_list)
	for b in inspector.find_children("*","Button",true,false):
		if b.text == "Все проекты": b.pressed.emit(); break
	assert(project_list)
	for b in inspector.find_children("*","Button",true,false):
		if b.text.begins_with("Дороги\n"): b.pressed.emit(); break
	assert(selected_project == "roads")
	for b in inspector.find_children("*","Button",true,false):
		if b.text == "Поля · В план за 60": b.pressed.emit(); break
	assert(session.queued.size() == 1)
	assert(world_map.work[0].planned and not session.state.regions[0].built.roads)
	var planned_road = session.queued.duplicate(true)
	open_utility("plan")
	assert(plan_line(session.queued[0]).contains("Обновление дорог") and session.state.projects.is_empty())
	close_future()
	assert(session.queued == planned_road)
	next_button.pressed.emit()
	assert(session.state.turn == 1)
	assert(not world_map.work[0].planned and session.state.projects[0].remaining == 1)
	next_turn()
	assert(session.state.turn == 2)
	assert(not world_map.work.has(0) and world_map.regions[0].built.roads == 1 and session.state.report.news[0].contains("Дорога открыта"))
	assert(not session.state.event.is_empty())
	next_button.pressed.emit()
	assert(overlay_kind == "answer" and session.state.turn == 2)
	future_overlay.find_child("Answer_wait",true,false).pressed.emit()
	next_turn()
	assert(session.state.turn == 3)
	var before = session.state.duplicate(true)
	show_epilogue()
	assert(session.state == before)
	close_future()
	queue({"type": "project", "project": "school", "region": 1})
	var pending_before = session.queued.duplicate(true)
	seed_text = "777"
	menu_page = 0
	open_utility("menu")
	var previous_width = size.x
	get_window().size = Vector2i(740, 420)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(narrow)
	assert(session.state == before)
	assert(session.queued == pending_before and seed_input.text == "777")
	close_future()
	assert(narrow_page == current_tab + 1,"After resizing desktop from %s to %s the selected tab %s is on page %s" % [previous_width,size.x,current_tab,narrow_page])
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
	render()
	await get_tree().process_frame
	await get_tree().process_frame
	for node in content_margin.find_children("*","Control",true,false):
		if node.is_visible_in_tree(): assert(node.get_global_rect().end.x <= size.x+1,"Detailed security exceeds window")
	get_window().size = Vector2i(2560,1440)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(get_window().content_scale_factor > 1.5 and not narrow,"Large-screen text did not scale")
	var map_rect = world_map.get_global_rect()
	for i in range(3):
		assert(world_map.district_at(world_map.badge(i,world_map.plate()).get_center()) == i)
	assert(world_map.district_at(world_map.plate().position+world_map.plate().size*Vector2(.02,.99)) == -1)
	var panel_rect = inspector.get_global_rect()
	for tab_index in range(4):
		current_tab = tab_index
		render()
		await get_tree().process_frame
		await get_tree().process_frame
		assert(map_area.visible and inspector.visible,"Desktop hides map on a tab")
		assert(world_map.get_global_rect().is_equal_approx(map_rect),"Map jumps between tabs")
		assert(inspector.get_global_rect().is_equal_approx(panel_rect),"Inspector changes size between tabs")
		assert(next_button.get_global_rect().end.y <= size.y,"Turn control below viewport")
	for utility in ["menu","details","plan","country","updates"]:
		open_utility(utility)
		await get_tree().process_frame
		await get_tree().process_frame
		assert(future_overlay.get_child(1).get_global_rect().end.y <= size.y,"Utility below viewport")
		close_future()
	get_window().size = Vector2i(320,740)
	await get_tree().process_frame
	await get_tree().process_frame
	for utility in ["menu","details","plan","country","updates"]:
		for page in range(3):
			details_page = page
			open_utility(utility)
			await get_tree().process_frame
			await get_tree().process_frame
			for node in future_overlay.find_children("*","Control",true,false):
				if node.is_visible_in_tree(): assert(node.get_global_rect().end.x <= size.x+1,"Utility exceeds narrow window")
			assert(next_button.focus_mode == FOCUS_NONE,"Background receives keyboard focus")
			var escape = InputEventKey.new()
			escape.keycode = KEY_ESCAPE; escape.pressed = true
			_unhandled_key_input(escape)
			assert(not is_instance_valid(future_overlay),"Escape did not close utility")
	current_tab = 2
	narrow_page = 3
	var saved_event = session.state.event.duplicate(true)
	for definition in Catalog.events():
		session.state.event = GameSession.integers(definition)
		render()
		await get_tree().process_frame
		await get_tree().process_frame
		for node in content_margin.find_children("*","Control",true,false):
			if node.is_visible_in_tree(): assert(node.get_global_rect().end.x <= size.x+1,"Event exceeds narrow window")
		assert(next_button.get_global_rect().end.y <= size.y,"Event moves turn control offscreen")
	session.state.event = saved_event
	print("UI_TEST_OK")
	get_tree().quit()
