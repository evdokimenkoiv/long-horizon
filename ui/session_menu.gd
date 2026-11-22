class_name SessionMenu
extends RefCounted

static func render(host, parent: VBoxContainer) -> void:
	var tabs = HBoxContainer.new()
	parent.add_child(tabs)
	for i in 2:
		var index = i
		var b = host.button(["Партия","Настройки"][i],func(): host.menu_page = index; host.open_utility("menu"),host.menu_page == i)
		b.name = "MenuTab_%d" % i
		b.toggle_mode = true
		b.set_pressed_no_signal(host.menu_page == i)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var grid = GridContainer.new()
	grid.name = "SystemChoices"
	grid.columns = CountryMenu.columns(host.size.x)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	if host.menu_page == 0:
		if not host.session.alternative.is_empty():
			parent.add_child(host.label("Эксперимент не меняет твой основной остров.",15,host.MUTED,true))
			CountryMenu.add(host,grid,"Вернуться на свой остров","MenuReturnMain",host.end_alternative)
			CountryMenu.add(host,grid,"На главный экран","MenuTitle",host.open_title)
			return
		CountryMenu.add(host,grid,"Сохранить партию","MenuSave",func(): host.close_future(); host.save_game())
		CountryMenu.add(host,grid,"Загрузить партию","MenuLoad",func(): host.close_future(); host.load_game())
		CountryMenu.add(host,grid,"Перенести партию","MenuTransfer",func(): host.open_utility("transfer"))
		CountryMenu.add(host,grid,"На главный экран","MenuTitle",host.open_title)
		parent.add_child(host.label("Код нового мира",14,host.MUTED))
		host.seed_input = LineEdit.new()
		host.seed_input.text = host.seed_text
		host.seed_input.max_length = 9
		host.seed_input.custom_minimum_size.y = 48
		host.seed_input.text_changed.connect(func(value): host.seed_text = value)
		parent.add_child(host.seed_input)
		var fresh = host.button("Новый мир",host.new_world)
		fresh.name = "MenuNewWorld"
		parent.add_child(fresh)
	else:
		CountryMenu.add(host,grid,"Звук","MenuSound",func(): host.open_utility("sound"))
		CountryMenu.add(host,grid,"Конфиденциальность","MenuPrivacy",func(): host.open_utility("privacy"))
		if OS.has_feature("android") and not OS.has_feature("google_play"):
			CountryMenu.add(host,grid,"Автообновление игры","MenuUpdates",func(): host.open_utility("updates"))
		parent.add_child(host.label("Язык",14,host.MUTED))
		var languages = GameText.language_picker()
		parent.add_child(languages)
		languages.item_selected.connect(host.change_game_language)
		var tips = CheckButton.new()
		tips.name = "MapGuidance"
		tips.text = TranslationServer.translate("Подсказки на карте")
		tips.button_pressed = host.session.tutorial_enabled
		tips.custom_minimum_size.y = 48
		tips.toggled.connect(func(enabled):
			var previous = host.session.tutorial_enabled
			host.session.tutorial_enabled = enabled
			host.choosing_road = false
			var error = host.session.save_game()
			if error: host.session.tutorial_enabled = previous; tips.set_pressed_no_signal(previous)
			host.render()
			if error: host.show_text("Настройки","Не удалось сохранить настройки."))
		parent.add_child(tips)
	parent.add_child(host.label(TranslationServer.translate("Долгий горизонт · ")+str(ProjectSettings.get_setting("application/config/version")),14,host.MUTED,true))
