class_name IslandPeople
extends RefCounted

const NAMES = ["Мира · фермер","Лена · студентка","Лев · порт"]
const ICONS = [["food","roads","school","port"],["family","school","food","repair"],["port","services","food","flag"]]
const STORIES = [
	["Урожай ждёт дорогу к рынку.","Дорога готова. Урожай быстрее добирается до прилавка.","На полях появилась теплица: знаний хватило на новое дело.","Урожай покупают соседи. Часть еды всегда остаётся дома."],
	["Хочу учиться дома, на нашем острове.","В городском колледже началась учёба.","Выпускники вернулись домой и открыли теплицу.","Первое своё дело открыто. Результат зависит от сырья и энергии."],
	["Готовлю причал к новым рейсам.","На ярмарку ходит паром. Места нужны и гостям, и жителям.","Первая обещанная поставка пришла вовремя.","Соседи знают: нашему слову можно верить."]]

static func stage(s: Dictionary, who: int) -> int:
	var facts = milestones(s,who)
	for i in range(3,-1,-1):
		if facts[i]: return i
	return 0

static func story(s: Dictionary, who: int) -> String:
	var current = stage(s,who)
	if who == 1 and current == 3:
		if IslandChapter.invested(s.chapter,"lab"): return "В лаборатории я учу ребят со всего острова."
		if IslandChapter.invested(s.chapter,"bridges"): return "Мы починили мосты. Теперь проще добираться на занятия."
	if who == 1 and current == 1 and s.regions[1].built.school == 0:
		return "Учимся у преподавателей с соседнего острова."
	return STORIES[who][current]

static func milestones(s: Dictionary, who: int) -> Array:
	match who:
		0:
			return [true,s.regions[0].built.roads > 0,s.get("graduates",0)+s.regions[0].built.school+IslandChapter.greenhouses(s) > 0,s.get("partner",{}).get("food_sent",0) > 0]
		1:
			return [true,s.regions[1].built.school > 0 or NeighbourDeals.view(s,"academy").met > 0,s.get("graduates",0) > 0,s.get("chapter",{}).get("stage",0) == 3 and s.chapter.outcomes[2].choice != "pass"]
		2:
			var p = NeighbourDeals.view(s)
			return [true,s.has("prosperity_turn"),p.met > 0,p.reputation >= 65 and p.met >= 2]
	return [true,false,false,false]

static func moments(before: Dictionary, after: Dictionary) -> Array:
	var result = []
	for who in 3:
		var current = stage(after,who)
		if current > stage(before,who):
			result.append(MapChanges.cue("person:"+str(who),who,"family",ICONS[who][current],NAMES[who],story(after,who),1))
	return result

# Personal stories use elapsed quarters and permanent milestones only.
# No extra save fields, no penalties for a struggling island.
const FAMILY = [
	["Мы с мужем ждём дочку.","У нас родилась Ася!","Ася уже сама выбирает яблоки для пирога."],
	["Мы с женихом выбрали дом у реки.","Мы поженились! Во дворе посадили яблоню.","Наш сын Тим просит научить его строить мосты."],
	["Мы с женой готовим детскую.","У нас родился Ян!","Ян встречает меня с рейса и машет флажком."]]

const FAMILY_START = [4,8,6]

static func family_news(s: Dictionary) -> int:
	for who in 3:
		if s.turn-FAMILY_START[who] in [3,11]: return who
	return -1

static func family(s: Dictionary, who: int) -> int:
	# Separate, staggered lives. No payment or quest is required to start a family.
	var age = s.turn - FAMILY_START[who]
	if age < 0: return -1
	if age < 3: return 0
	if age < 11: return 1
	return 2

static func role(s: Dictionary, who: int) -> String:
	var progress = milestones(s,who)
	if who == 0:
		if progress[3]: return "Мира · поставщик"
		if progress[2]: return "Мира · агроном"
	if who == 1:
		if progress[3]:
			return {"lab":"Лена · преподаватель","bridges":"Лена · инженер","workshop":"Лена · механик","greenhouse":"Лена · агроном"}[s.chapter.outcomes[2].choice]
		if progress[2] or ResidentRequests.memory(s,1) >= 0: return "Лена · наставница"
	if who == 2:
		if progress[2]: return "Лев · капитан"
		if progress[1]: return "Лев · паромщик"
	return NAMES[who]
