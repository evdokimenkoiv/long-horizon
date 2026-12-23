class_name ResidentRequests
extends RefCounted

# Optional ambitions observe the real economy. Accepting one never creates goods,
# happiness, money or a second version of a construction command.
const IDS = ["market", "study", "welcome"]
const TITLES = ["Корзины для каждой семьи", "Учиться на своём острове", "Гости, которым рады"]
const WISHES = ["Хочу, чтобы семьи уходили с полными корзинами.", "Хочу освоить новое дело здесь, дома.", "Пусть гости приезжают, а жителям хватает мест."]
const ICONS = ["food", "school", "port"]

const THANKS = [
	"Два раза подряд все ушли с полными корзинами. Теперь я знаю, ради кого встаю на рассвете!",
	"Я освоила новое дело и осталась дома. Теперь могу учить других!",
	"Снова полный причал гостей. А для наших тоже нашлись места!",
]

static func memory(s: Dictionary, who: int) -> int:
	for done in view(s).done:
		if done.id == IDS[who]: return done.turn
	return -1

static func reply(s: Dictionary, a: Dictionary) -> String:
	var r = s.report
	if a.id == "study":
		if a.progress > 0: return "Половину уже умею! Ещё немного практики."
		return "Мне нужны уроки. Позовём преподавателей или откроем колледж?"
	if not r.get("peaceful_quarter",true): return "Пока идёт война, придётся подождать мира."
	if a.id == "market":
		if a.progress > 0: return "Сегодня все с корзинами! Повторим ещё раз?"
		if r.food_available < r.food_need and r.food_affordable < r.food_need: return "Не всем хватило еды и денег. Проверь рынок."
		if r.food_available < r.food_need: return "Еду раскупили. В следующий раз нужно привезти больше."
		return "Еда осталась на прилавке. Не всем хватило денег."
	if a.progress > 0: return "Всем хватило мест! Встретим ещё один паром?"
	if r.service_affordable < r.service_need: return "У наших не хватило денег на услуги."
	if r.service_available < r.service_need: return "Не хватило мест для своих. Оставим им места первыми?"
	return "Нашим мест хватило. Теперь нужны места для гостей."

static func view(s: Dictionary) -> Dictionary:
	return s.get("requests", {"next":0,"done":[],"skipped":[],"last_turn":-10})

static func active(s: Dictionary) -> Dictionary:
	return view(s).get("active", {})

static func respond(s: Dictionary, choice) -> String:
	var a = active(s)
	if a.is_empty() or a.accepted: return "Эта просьба уже не ждёт ответа."
	if choice not in ["accept","skip"]: return "Выберите ответ жителю."
	if choice == "accept":
		a.accepted = true
		a.education = s.regions[1].education
	else:
		s.requests.skipped.append(a.id)
		s.requests.last_turn = s.turn
		s.requests.erase("active")
	return ""

static func after_turn(s: Dictionary) -> Array:
	var cues = []
	if not s.has("requests"): s.requests = view(s).duplicate(true)
	var q: Dictionary = s.requests
	var a = active(s)
	if not a.is_empty() and a.accepted:
		var r: Dictionary = s.report
		match a.id:
			"market": a.progress = mini(2,a.progress+1) if r.food_sold == r.food_need and r.peaceful_quarter else 0
			"study": a.progress = 2 if s.regions[1].education >= mini(100,a.education+4) else clampi((s.regions[1].education-a.education)/2,0,1)
			"welcome": a.progress = mini(2,a.progress+1) if r.services_sold == r.service_need and r.exports.services > 0 and r.peaceful_quarter else 0
		if a.progress == 2:
			var who = IDS.find(a.id)
			q.done.append({"id":a.id,"turn":s.turn})
			q.last_turn = s.turn
			q.erase("active")
			cues.append(MapChanges.cue("request:"+a.id,who,"family",ICONS[who],TITLES[who],THANKS[who],1))
	# Give tutorial unlocks, events and chapter choices their own moment.
	if not q.has("active") and q.next < 3 and s.turn >= 4 and s.turn < Simulation.turn_limit(s)-1 and s.turn >= q.last_turn+2:
		if LearningPath.level(s) < 2 or s.report.has("learning_unlocked") or not s.event.is_empty() or IslandChapter.needs_choice(s): return cues
		if q.next == 2 and not s.has("prosperity_turn"): return cues
		q.active = {"id":IDS[q.next],"offered":s.turn,"accepted":false,"education":s.regions[1].education,"progress":0}
		q.next += 1
	return cues

static func valid(q, turn: int) -> bool:
	if not q is Dictionary or not q.get("next") is int or q.next < 0 or q.next > 3: return false
	if not q.get("last_turn") is int or q.last_turn < -10 or q.last_turn > turn: return false
	if not q.get("done") is Array or not q.get("skipped") is Array or q.done.size()+q.skipped.size() > 3: return false
	var ids = []
	for d in q.done:
		if not d is Dictionary or d.get("id") not in IDS or not d.get("turn") is int or d.turn < 0 or d.turn > turn: return false
		ids.append(d.id)
	for id in q.skipped:
		if id not in IDS: return false
		ids.append(id)
	if q.has("active"):
		var a = q.active
		if not a is Dictionary or a.get("id") not in IDS or not a.get("accepted") is bool: return false
		for key in ["offered","education","progress"]:
			if not a.get(key) is int or a[key] < 0: return false
		if a.offered > turn or a.education > 100 or a.progress > 1 or (not a.accepted and a.progress != 0): return false
		ids.append(a.id)
	if ids.size() != q.next: return false
	for i in q.next:
		if ids.count(IDS[i]) != 1: return false
	return true
