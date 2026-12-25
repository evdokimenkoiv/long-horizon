class_name PlayCourse
extends Control

# A small tour of the live island. Navigation never queues an order or ends a
# turn. Players can try the highlighted controls, skip a step, or leave at once.
const COUNT = 8
var host
var step = 0
var card: PanelContainer
var highlight: Panel
var copy: Label
var previous_turn = 0
var previous_plan = 0
var saved_path = ""

func _ready() -> void:
	name = "PlayCourse"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	saved_path = GameText.settings_path(host.session.save_path)
	previous_turn = host.session.state.turn
	previous_plan = host.session.queued.hash()
	highlight = Panel.new()
	highlight.mouse_filter = MOUSE_FILTER_IGNORE
	var outline = host.box(Color(0,0,0,0),12,0)
	outline.border_color = host.GOLD
	outline.set_border_width_all(3)
	highlight.add_theme_stylebox_override("panel",outline)
	add_child(highlight)
	present()

func present() -> void:
	host.close_future()
	host.narrow_page = 0
	host.choosing_road = false
	match step:
		2:
			var lesson = host.FirstMoves.tip(host.session)
			if lesson.get("project") == "roads" and host.session.queued.is_empty(): host.choosing_road = true
		3: pass
		6:
			if host.learning_available("budget"):
				host.current_tab = 1; host.narrow_page = 2; host.policy_page = 0
	host.render()
	if step == 3: host.open_utility("plan")
	if is_instance_valid(card):
		remove_child(card)
		card.queue_free()
	card = PanelContainer.new()
	card.name = "CourseCard"
	card.add_theme_stylebox_override("panel",host.box(host.PAPER,14,12))
	add_child(card)
	var body = VBoxContainer.new()
	card.add_child(body)
	var heading = HBoxContainer.new()
	body.add_child(heading)
	var title = host.label(tr("%d/8 · %s") % [step+1,tr(titles()[step])],17,host.INK,true)
	heading.add_child(title)
	var skip = host.button("Пропустить",func(): finish(false))
	skip.name = "CourseSkip"
	skip.add_theme_font_size_override("font_size",14)
	heading.add_child(skip)
	copy = host.label(description(),15,host.INK,true)
	body.add_child(copy)
	var actions = HBoxContainer.new()
	body.add_child(actions)
	var back = host.button("Назад",func(): step = maxi(0,step-1); present())
	back.name = "CourseBack"; back.disabled = step == 0
	actions.add_child(back)
	var next = host.button("Играть" if step == COUNT-1 else "Дальше",advance,true)
	next.name = "CourseNext"
	next.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(next)
	host.move_child(self,-1)
	next.grab_focus()
	reveal.call_deferred()

func reveal() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(host): return
	var focus = target()
	if is_instance_valid(focus):
		var ancestor = focus.get_parent()
		while ancestor != null:
			if ancestor is ScrollContainer: ancestor.ensure_control_visible(focus)
			ancestor = ancestor.get_parent()
	place()

func titles() -> Array:
	return ["Твоя цель","Три района","До решения","План хода","Время идёт","Что изменилось","Два кошелька","Твой следующий шаг"]

func description() -> String:
	match step:
		0: return "Твоя первая цель — открыть ярмарку. Для этого нужны сытые семьи, свет в домах и деньги на расходы страны."
		1: return "Поля выращивают еду. В городе строим электростанцию. Через порт торгуем с соседями. Нажми любой район."
		2:
			return "Выбери, кто построит дорогу: одна бригада или две. Две быстрее, но дороже. Корзины покажут ожидаемые покупки." if host.choosing_road else "На рынке видно, хватит ли еды и денег семьям. Прогноз показывает ожидаемый результат твоего плана."
		3:
			return "План пока пуст. Выбранные решения появятся здесь. Их можно отменить до конца хода." if host.session.queued.is_empty() else "Решения пока в плане. Проверь расходы и сроки. До конца хода выбор можно отменить."
		4: return "Один ход — три месяца. «Выполнить план» запустит твой план. Стройка займёт несколько ходов."
		5:
			return "Это результат прошедшего хода. Посмотри на груз, покупки и окна. Нажми изменившуюся отметку, чтобы узнать причину." if host.session.state.turn > 0 else "После хода карта покажет результат: груз приедет, покупки изменятся, дома получат свет. Прогноз ещё не итог."
		6: return "Казна оплачивает стройки и содержание. Семьи покупают еду на свои деньги: полный прилавок ещё не значит, что все сыты."
		7:
			if host.session.state.has("prosperity_turn"): return "Первая ярмарка уже открыта. Выбери новую цель главы или просьбу жителя. Курс можно повторить в меню «Страна»."
			return "Построй дорогу, получи свет и еду от соседа. Затем три мирных хода: все купили еду, налогов хватило на счета и выплаты. Ярмарка открыта!"
	return ""

func target() -> Control:
	if not is_instance_valid(host) or host.is_queued_for_deletion(): return null
	match step:
		0,7: return host.find_child("IslandGoal",true,false)
		1: return host.world_map
		2:
			if host.choosing_road:
				var crews = host.find_child("OneCrew",true,false)
				if crews: return crews.get_parent()
			return host.food_scene if is_instance_valid(host.food_scene) and host.food_scene.is_visible_in_tree() else host.world_map
		5:
			if is_instance_valid(host.food_scene) and host.food_scene.is_visible_in_tree(): return host.food_scene
			return host.world_map
		3: return host.future_overlay.get_meta("utility_card") if is_instance_valid(host.future_overlay) else host.next_button
		4: return host.next_button
		6: return host.find_child("TreasuryCaption",true,false)
	return null

func advance() -> void:
	if step == COUNT-1: finish(true); return
	step += 1
	present()

func finish(completed: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(host): return
	var prefs = ConfigFile.new()
	prefs.load(saved_path)
	prefs.set_value("course","offered",true)
	if completed: prefs.set_value("course","completed",true)
	prefs.save(saved_path)
	host.close_future()
	host.choosing_road = false
	host.narrow_page = 0
	host.play_course = null
	get_parent().remove_child(self)
	queue_free()
	host.render()

func _process(_delta: float) -> void:
	if not is_instance_valid(host) or is_queued_for_deletion() or host.is_queued_for_deletion(): return
	if not host.playing: finish(false); return
	if step == 4 and host.session.state.turn > previous_turn:
		step = 5
		present()
	elif step == 2 and host.session.queued.hash() != previous_plan and not host.session.queued.is_empty():
		step = 3
		present()
	previous_turn = host.session.state.turn
	previous_plan = host.session.queued.hash()
	copy.text = tr(description())
	if get_index() != host.get_child_count()-1: host.move_child(self,-1)
	place()

func place() -> void:
	if not is_instance_valid(card) or not is_instance_valid(host) or not is_inside_tree(): return
	var focus = target()
	var focus_rect = Rect2(Vector2(12,12),Vector2(size.x-24,48))
	if is_instance_valid(focus) and focus.is_visible_in_tree():
		focus_rect = focus.get_global_rect()
		var ancestor = focus.get_parent()
		while ancestor is Control:
			if ancestor.clip_contents: focus_rect = focus_rect.intersection(ancestor.get_global_rect())
			ancestor = ancestor.get_parent()
		focus_rect.position -= global_position
		if step == 3: focus_rect.size.y = minf(focus_rect.size.y,100)
	# Keep the focus in view on short phones without scrolling a user's choices.
	highlight.visible = focus_rect.has_area()
	highlight.position = focus_rect.position-Vector2(3,3)
	highlight.size = focus_rect.size+Vector2(6,6)
	var width = minf(350,size.x-24)
	card.size.x = width
	card.size.y = card.get_combined_minimum_size().y
	var x = (size.x-width)/2
	var y = size.y-card.size.y-12
	if is_instance_valid(host.next_button) and host.next_button.is_visible_in_tree():
		y = minf(y,host.next_button.global_position.y-global_position.y-card.size.y-12)
	if size.x > size.y and size.x >= 600:
		x = size.x-width-12 if focus_rect.get_center().x < size.x/2 else 12
		y = (size.y-card.size.y)/2
	elif focus_rect.end.y > y and focus_rect.get_center().y > size.y/2:
		y = 12
	card.position = Vector2(x,clampf(y,8,maxf(8,size.y-card.size.y-8)))

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish(false)
