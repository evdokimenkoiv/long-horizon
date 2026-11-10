extends RefCounted

# A read-only coach. Its only inputs are the live world and the player's real plan.
static func tip(game: GameSession) -> Dictionary:
	var s = game.state
	if not game.tutorial_enabled or s.turn >= 8: return {}
	var valley = s.regions[0]
	var city = s.regions[1]
	if valley.built.roads and city.built.power:
		if city.extra_energy > 0:
			return card("lit",1,"Город зажёгся","Фонари горят: станция дала ещё %d ед. энергии за этот ход." % city.extra_energy)
		return card("ready",1,"Станция готова","Фонари ждут дополнительной выработки. Станции нужно топливо. " + next_action(game))
	var road = not valley.built.roads
	var i = 0 if road else 1
	var key = "roads" if road else "power"
	var noun = "Дорога" if road else "Станция"
	for p in s.projects:
		if p.region != i: continue
		if p.key != key: return card("busy",i,"Район занят","Здесь идёт другая стройка. Можно подождать или пропустить обучение.")
		return card("work",i,noun + " строится","До открытия: %d кв. %s" % [p.remaining,next_action(game)])
	for c in game.queued:
		if c.type != "project" or c.region != i: continue
		if c.project != key: return card("busy",i,"Другой проект в плане","Свой выбор можно оставить. Обучение не мешает ходу.")
		return card("planned",i,noun + " в плане","На карте пока разметка. " + next_action(game))
	var hint = card("choose",i,"Первая дорога" if road else "От дороги к свету",
		"Нажмите «Построить дорогу» у мельницы. Затем добавьте проект в план." if road else
		"Дорога открыта: доступность %d/100, товары легче доставлять. Нажмите на город, чтобы построить станцию." % valley.access)
	var reason = Simulation.command(game.preview(),{"type":"project","project":key,"country":0,"region":i,"turn":s.turn})
	if not reason.is_empty(): return card("blocked",i,noun + " пока недоступна",reason + " Можно вернуться позже.")
	hint.project = key
	return hint

static func next_action(game: GameSession) -> String:
	if not game.state.event.is_empty() and not game.queued.any(func(c): return c.type == "event"):
		return "Нажмите «К событию» и выберите ответ."
	return "Завершите квартал."

static func card(stage: String, region: int, title: String, message: String) -> Dictionary:
	return {"stage":stage,"region":region,"title":title,"message":message,"project":""}
