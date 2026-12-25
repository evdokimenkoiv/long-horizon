class_name GameText
extends RefCounted

const LANGUAGES = ["ru", "en"]
const NAMES = ["Русский", "English"]
const FACE = preload("res://art/fonts/Inter.ttf")
const HEADLINE = preload("res://art/fonts/Inter-Semibold.tres")

# Save files store reports as fully formatted Russian sentences. Decode only those
# historical formats here. New interface strings are translated before formatting.
const REPORT_FORMATS = [
	"Начат проект «%s»: %s. Расход %d.",
	"%s: начат проект «%s». Из казны — %d монет.",
	"%s: %s (−%d из казны).",
	"Сосед привёз еду. Предприятия купили %d ед. за %d монет.",
	"%s: в домах зажглись окна. Новая мощность дала ещё %d ед. энергии.",
	"%s: окна погасли. В этом квартале расширение станции не дало дополнительной энергии.",
	"Энергия: обеспечено %d%% потребности",
	"Доступность дорог %d%% · состояние %d%%",
	"Для обязательных расходов взят заём %d; долг теперь %d.",
	"Не профинансировано обязательств: %d. Состояние активов снижается быстрее.",
	"Завершён проект «%s» в регионе %s. %s",
	"Энергии хватает: доступно %d, нужно %d.",
	"Не хватает энергии: доступно %d, нужно %d. Нехватка ограничивает выпуск.",
	"Жители приобрели: еда %d из %d, услуги %d из %d. Благополучие: %d → %d; оно зависит от покупок, а не напрямую от ставки налога.",
	"Казна %d → %d (%+d). Налоги +%d, содержание −%d, выплаты жителям −%d, проценты −%d, решения −%d, займы +%d, погашение −%d.",
	"Выплаты жителям: план %d, выплачено %d. Не хватает %d; займами социальные выплаты автоматически не покрываются.",
	"Налог %d%%: из зарплат в казну поступило %d монет.",
	"Предприятия купили %d топлива и %d еды, продали %d материалов. Выручка %d — у предприятий.",
	"Жителям перевели %d из запланированных %d монет на покупки.",
	"Долг %d → %d. За квартал уплачено процентов: %d.",
	"Аварийный заём %s. Автоматически занято: %d.",
	"%s: строится %s. Осталось кварталов: %d.",
	"Казна %d → %d. Налоги +%d, содержание −%d, выплаты −%d, проценты −%d",
	", лицензия +%d",
	"Лицензия +%d",
	", решения −%d",
	", займы +%d",
	", погашение −%d",
	"До новой кампании: %d кв.",
	"Кампания %d/4 · прогресс %d/55 · потери 3 бойца",
	"%s: %s %d → %d. %s",
	"%s: %s",
]
static var report_patterns: Array[RegEx] = []
static var report_slots: Array[Array] = []
static var cyrillic = RegEx.create_from_string("[А-Яа-яЁё]")

static func settings_path(save_path: String) -> String:
	return "user://start_settings.cfg" if save_path == "user://campaign.json" else save_path + ".settings.cfg"

static func load_language(path: String) -> void:
	var config = ConfigFile.new()
	config.load(path)
	var system_language = OS.get_locale_language()
	var preferred = config.get_value("start", "language", system_language)
	set_language(preferred if preferred in LANGUAGES else "ru")

static func set_language(language: String) -> void:
	TranslationServer.set_locale(language)
	if language == "ru" or not report_patterns.is_empty(): return
	for source in REPORT_FORMATS:
		var pattern = ""
		var numeric: Array[bool] = []
		var offset = 0
		while offset < source.length():
			var token = source.substr(offset, 2)
			if source.substr(offset, 3) == "%+d":
				pattern += "([+-]?[0-9]+)"
				numeric.append(true)
				offset += 3
			elif token in ["%s", "%d", "%%"]:
				pattern += {"%s": "(.+?)", "%d": "(-?[0-9]+)", "%%": "%"}[token]
				if token != "%%": numeric.append(token == "%d")
				offset += 2
			else:
				var ch = source[offset]
				pattern += ("\\" if ch in "\\.^$|?*+()[]{}" else "") + ch
				offset += 1
		report_patterns.append(RegEx.create_from_string("^" + pattern + "$"))
		report_slots.append(numeric)

static func language_picker() -> OptionButton:
	var picker = OptionButton.new()
	picker.name = "Language"
	picker.accessibility_name = TranslationServer.translate("Сменить язык")
	picker.custom_minimum_size.y = 44
	for caption in NAMES: picker.add_item(caption)
	picker.select(LANGUAGES.find(TranslationServer.get_locale()))
	return picker

static func format(source: String, values: Variant) -> String:
	var args: Array = values.duplicate() if values is Array else [values]
	for i in args.size():
		if args[i] is String or args[i] is StringName: args[i] = message(args[i])
	return String(TranslationServer.translate(source)) % args

static func message(source: String) -> String:
	if TranslationServer.get_locale() == "ru" or cyrillic.search(source) == null: return source
	var translated = String(TranslationServer.translate(source))
	if translated != source: return translated
	if source.ends_with("."):
		var stem = source.trim_suffix(".")
		translated = TranslationServer.translate(stem)
		if translated != stem: return translated + "."
	# Project names in some old construction entries were lowercased.
	var initial_cap = source.left(1).to_upper() + source.substr(1)
	if initial_cap != source:
		translated = TranslationServer.translate(initial_cap)
		if translated != initial_cap: return translated.to_lower()
	# Several saved budget items share one line with a variable number of entries.
	if source.begins_with("Казна ") and source.ends_with(".") and source.contains("проценты −") and not source.contains("("):
		var head = source.trim_suffix(".")
		var split_at = head.find("проценты −")
		split_at = head.find(", ", split_at)
		if split_at < 0: return message(head) + "."
		var result = message(head.left(split_at))
		for entry in head.substr(split_at + 2).split(", "): result += message(", " + entry)
		return result + "."
	for suffix in [" Договор завершён.", " Можно вернуться позже.", " Новый мир не создан.", " Закрытие отменено."]:
		if source != suffix and source.ends_with(suffix): return message(source.trim_suffix(suffix)) + message(suffix)
	for prefix in ["Груз не пришёл. ", "Не хватает ресурса: ", "Прогноз недоступен: ", "Квартал завершён. "]:
		if source != prefix and source.begins_with(prefix): return message(prefix) + message(source.trim_prefix(prefix))
	for i in report_patterns.size():
		var matched = report_patterns[i].search(source)
		if matched == null: continue
		var args = []
		var slots = report_slots[i]
		for j in slots.size():
			var raw = matched.get_string(j + 1)
			args.append(raw.to_int() if slots[j] else raw)
		return format(REPORT_FORMATS[i], args)
	return source
