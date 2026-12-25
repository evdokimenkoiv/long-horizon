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

# A family keeps the first result. Only the settled economy can award it.
const DREAMS = ["pie","model","flags"]
const WISH = ["Хочу испечь пирог для всего острова!","Хочу открыть кружок юных строителей!","Хочу встречать паром гирляндой флажков!"]
const LATER = ["Ася испекла первый пирог вместе с мамой!","Тим и мама собрали первый мост из кубиков!","Ян встречает паром с папой. Флажки он сделал сам!"]
const RESULT = ["По твоей дороге привезли урожай. Я испекла пирог!","Выпускники твоего колледжа открыли со мной кружок!","На твою ярмарку приплыл паром. Я украсил причал!"]
const STEPS = [["Дорога","Все сыты","Пирог"],["Колледж","Диплом","Кружок"],["Ярмарка","Паром","Флажки"]]

static func ready_for_dream(s: Dictionary, who: int) -> bool:
	match who:
		0: return s.regions[0].built.roads > 0
		1: return s.regions[1].built.school > 0
		_: return s.has("prosperity_turn")

static func achieved(s: Dictionary, who: int) -> int:
	return s.get("dreams",{}).get(DREAMS[who],-1)

static func record_dreams(s: Dictionary) -> void:
	if s.has("heirs") or s.turn > IslandChapter.turn_limit(s) or not s.report.peaceful_quarter: return
	var r = s.report
	for who in 3:
		if achieved(s,who) >= 0 or not ready_for_dream(s,who): continue
		# Roads open before deliveries. A new fair only receives guests next turn.
		match who:
			0:
				if s.regions[0].last_output.get("food",0) <= 0 or r.food_sold < r.food_need: continue
			1:
				if s.get("graduates",0) <= 0: continue
			2:
				if not r.get("ferry_open",false) or r.exports.services <= 0 or r.services_sold < r.service_need: continue
		if not s.has("dreams"): s.dreams = {}
		s.dreams[DREAMS[who]] = s.turn

static func dream_line(s: Dictionary, who: int) -> String:
	if achieved(s,who) < 0: return WISH[who]
	return LATER[who] if family(s,who) == 2 else RESULT[who]

static func news_dream(s: Dictionary) -> int:
	for who in 3:
		if achieved(s,who) == s.turn: return who
	for who in 3:
		if achieved(s,who) > 0 and s.turn == FAMILY_START[who]+11: return who
	return -1

static func valid_dreams(s: Dictionary) -> bool:
	var stamps = s.get("dreams",{})
	if not stamps is Dictionary: return false
	for key in stamps:
		var who = DREAMS.find(key)
		if who < 0 or not stamps[key] is int or stamps[key] < 1 or stamps[key] > s.turn: return false
		if not s.regions[0].has("built") or not s.regions[1].has("built") or not ready_for_dream(s,who): return false
		if who == 0 and stamps[key] < s.get("island_results",{}).get("roads",0): return false
		if who == 1 and s.get("graduates",0) < 1: return false
		if who == 2 and stamps[key] <= s.prosperity_turn: return false
	return true

# Careers are a possible future, never an age change in the current quarter.
# A childhood achievement and an apprenticeship are independent paths home.
const CHILDREN = ["Ася","Тим","Ян"]
const CAREERS = ["Пекарь","Инженер мостов","Капитан парома"]
const SPECIALISTS = ["Мастер-пекарь","Инженер-наставник","Капитан лайнера"]
const TRAINING = ["Амбар дал муку для моей первой пекарни.","В школе инженеров я научился строить мосты.","В торговом порту я впервые встал за штурвал."]
const OPPORTUNITY = ["Ася сможет открыть пекарню.","Тим сможет учить инженеров.","Ян сможет стать капитаном."]
const LOCAL_WORK = ["Пеку пироги из маминых яблок для соседей.","Чиню мост у школы. Теперь дети идут пешком.","Вожу семьи с острова на остров."]
const REGIONAL_WORK = ["Зерно из общего амбара идёт в пекарни четырёх островов.","Учу инженеров строить мосты между посёлками.","Вожу гостей в торговый порт. На причале снова флажки!"]
const TOGETHER = ["Учу пекарей четырёх островов печь яблочный пирог.","На мастер-классах учу ребят собирать мосты.","Вожу семьи по новому маршруту между четырьмя островами."]
const FIRST_STEP = ["По дороге привезли урожай. Всем хватило еды.","Выпускники колледжа открыли кружок.","На ярмарку приплыл паром с гостями."]
const MISSING = ["Нужна дорога и вдоволь еды на рынке.","Нужны колледж в городе и его выпускники.","Нужен паром с гостями и услуги для жителей."]

static func career(s,who):
	var job = Simulation.Leagues.find(s.get("sea",{}),who)
	var built = job.get("funded",0)
	var dream = achieved(s,who)
	var trained = dream>0 or built>0
	var route = built>0 and job.active and not s.security.war
	var shared = route and s.report.has("miracle") and who in Simulation.Leagues.festival(s.report.league_cargo)
	var status = "away"
	if trained:
		if shared: status = "together"
		elif route: status = "regional"
		elif dream>0: status = "local"
		else: status = "waiting"
	var work = MISSING[who]
	match status:
		"together": work = TOGETHER[who]
		"regional": work = REGIONAL_WORK[who]
		"local": work = LOCAL_WORK[who]
		"waiting": work = "Вернусь, когда снова пойдут рейсы."
	return {"role":SPECIALISTS[who] if route else CAREERS[who],"dream":dream,"built":built,"status":status,"work":work,"trained":trained}
