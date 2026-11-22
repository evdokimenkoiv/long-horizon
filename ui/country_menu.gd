class_name CountryMenu
extends RefCounted

static func render(host, parent: VBoxContainer) -> void:
	var tabs = HBoxContainer.new()
	parent.add_child(tabs)
	for i in 3:
		var index = i
		var b = host.button(["Действия","Остров","Ещё"][i],func(): host.country_page = index; host.open_utility("country"),host.country_page == i)
		b.name = "CountryTab_%d" % i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var grid = GridContainer.new()
	grid.name = "CountryChoices"
	grid.columns = 2 if host.country_page == 1 or host.size.y < 480 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	match host.country_page:
		0:
			for item in [["Развитие регионов",0],["Бюджет и торговля",1],["События",2],["Соседи и безопасность",3]]:
				var index: int = item[1]
				if index == 1 and not host.learning_available("budget"): continue
				if index == 2 and host.learning_level() == 0 and host.session.state.event.is_empty(): continue
				add(host,grid,item[0],"CountryAction_%d" % index,func(): host.close_future(); host.current_tab = index; host.narrow_page = index+1; host.render())
			if host.learning_available("school"): add(host,grid,"Заказы соседа","CountryDeals",func(): host.open_utility("deals"))
		1:
			if not ResidentRequests.active(host.session.state).is_empty(): add(host,grid,"Просьба жителя","CountryRequest",func(): host.open_utility("request"))
			add(host,grid,"Жители острова","CountryPeople",func(): host.open_utility("people"))
			add(host,grid,"Мой остров","CountryAlbum",host.show_epilogue)
			if not host.session.journal.moments.is_empty(): add(host,grid,"А если иначе?","CountryReplay",func(): host.open_utility("replay"))
			if host.session.state.has("chapter") or IslandChapter.available(host.session.state): add(host,grid,"Новая глава","CountryChapter",func(): host.open_utility("chapter"))
			if host.session.state.has("learning_stage"): add(host,grid,"Путь острова","CountryJourney",func(): host.open_utility("journey"))
		2:
			add(host,grid,"Потребности, запасы и отчёты","CountryDetails",func(): host.open_utility("details"))
			add(host,grid,"Звук","CountrySound",func(): host.open_utility("sound"))
			add(host,grid,"Меню партии","CountryMenu",func(): host.open_utility("menu"))

static func add(host, grid: GridContainer, caption: String, id: String, action: Callable) -> void:
	var b = host.button(caption,action)
	b.name = id
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(b)
