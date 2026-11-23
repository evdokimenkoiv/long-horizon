extends RefCounted

# A read-only coach. Its only inputs are the live world and the player's real plan.
static func tip(game: GameSession) -> Dictionary:
	var s = game.state
	if not game.tutorial_enabled or s.turn >= 8: return {}
	var valley = s.regions[0]
	var city = s.regions[1]
	# A random island may be limited by power rather than roads. Do not promise
	# extra purchases from acceleration when the real comparison shows none.
	if s.turn == 0 and s.get("opening") == "first_harvest":
		var outlook = game.road_delivery_preview()
		if not outlook.has("error") and outlook.in_baskets <= 0:
			var delivery = card("choose",2,"Еда от соседей","Начните с поставок в порт.")
			delivery.action = "food_pact"
			return delivery
	if valley.built.roads and not city.built.power and Simulation.island_results(s).has("power"):
		return card("lit",1,"Город получил свет","Соседняя станция снабдила город по сети.")
	if valley.built.roads and city.built.power:
		if city.extra_energy > 0:
			return card("lit",1,"Город зажёгся",TranslationServer.translate("В домах горит свет · +%d энергии за ход") % city.extra_energy)
		return card("ready",1,"Станция готова","Станция построена. На следующем ходу она даст энергию, если хватит топлива.")
	var road = not valley.built.roads
	var i = 0 if road else 1
	var key = "roads" if road else "power"
	var noun = TranslationServer.translate("Дорога" if road else "Электростанция")
	for p in s.projects:
		if p.region != i: continue
		if p.key != key: return card("busy",i,"Район занят","Здесь уже строится другой объект.")
		return card("work",i,noun + TranslationServer.translate(" строится"),GameText.format("%s · ходов до готовности: %d", [noun,p.remaining]))
	for c in game.queued:
		if c.type != "project" or c.region != i: continue
		if c.project != key: return card("busy",i,"Другой проект в плане","В этом районе запланирована другая стройка.")
		return card("planned",i,noun + TranslationServer.translate(" в плане"),GameText.format("%s в плане. Стройка начнётся в конце хода.", noun))
	var hint = card("choose",i,"Первая дорога" if road else "Электростанция для города",
		"Построй дорогу от полей к рынку." if road else
		"Дорога готова. Построй электростанцию в городе.")
	var reason = Simulation.command(game.preview(),{"type":"project","project":key,"country":0,"region":i,"turn":s.turn})
	if not reason.is_empty(): return card("blocked",i,noun + TranslationServer.translate(" пока недоступна"),GameText.message(reason) + TranslationServer.translate(" Можно вернуться позже."))
	hint.project = key
	return hint

static func card(stage: String, region: int, title: String, message: String) -> Dictionary:
	return {"stage":stage,"region":region,"title":title,"message":message,"project":""}
