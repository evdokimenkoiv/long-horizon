extends RefCounted

# Signed contributions to each arrow: the same quarter with and without the measure.
static func evidence(r: Dictionary, base: Dictionary) -> Dictionary:
	var food = {
		"order":r.command_stock_delta.food-base.command_stock_delta.food,
		"imports":r.imports.food-base.imports.food,
		"harvest":r.produced.food-base.produced.food}
	var cash = {
		"tax":r.taxes-base.taxes, "decision":base.command_spending-r.command_spending,
		"support":base.support-r.support, "upkeep":base.upkeep-r.upkeep,
		"interest":base.interest-r.interest, "loan":r.borrowed-base.borrowed}
	# Sold = supply minus food beyond need, minus food beyond the household budget.
	var buying = {
		"supply":r.food_available-base.food_available,
		"need":maxi(0,base.food_available-base.food_need)-maxi(0,r.food_available-r.food_need),
		"budget":maxi(0,mini(base.food_available,base.food_need)-base.food_affordable)-maxi(0,mini(r.food_available,r.food_need)-r.food_affordable)}
	return {"food":food,"bought":buying,"treasury":cash,"paid_support":r.support}

# If several things changed, name the largest contribution in the direction of the miss.
static func driver(now: Dictionary, then: Dictionary, direction: int) -> String:
	var largest = 0
	var cause = ""
	for key in now:
		if not then.get(key) is int: return ""
		var contribution = direction * (now[key]-then[key])
		if contribution > largest:
			largest = contribution
			cause = key
	return cause

static func purchase_limit(r: Dictionary, then: Dictionary) -> String:
	if r.food_sold == r.food_need:
		return "Семьи и без этой меры купили всю нужную еду. Больше им не требовалось."
	if not r.has("food_affordable") or not r.has("food_available"): return ""
	if r.food_sold == r.food_affordable and r.food_available > r.food_sold:
		if then.get("paid_support") is int and r.support < then.paid_support:
			return "Выплаты оказались меньше ожидаемых. Еда осталась на прилавке, а у семей не хватило денег на неё."
		return "Еда осталась на прилавке. У семей не хватило денег, чтобы купить больше."
	if r.food_sold == r.food_available and r.food_affordable > r.food_sold:
		return "Жители забрали всю еду с прилавка. Они могли купить ещё, но запас закончился."
	return ""

static func reason(metric: String, direction: int, now: Dictionary, then: Dictionary, r: Dictionary, base: Dictionary) -> String:
	if metric == "bought" and r.food_sold == base.food_sold:
		var limit = purchase_limit(r,then)
		if limit: return limit
	if not then.get(metric) is Dictionary:
		return "В прежнем прогнозе сохранилась только стрелка. Подробностей для сравнения нет."
	var key = driver(now[metric],then[metric],direction)
	var more = direction > 0
	match key:
		"imports": return "Поставки из-за границы прибавили рынку больше еды, чем ожидали." if more else "Прибавка от поставок из-за границы оказалась меньше, чем ожидали."
		"harvest": return "После решения местные поля дали рынку больше еды, чем обещал прогноз." if more else "Местные поля пополнили прилавки слабее, чем обещал прогноз."
		"order": return "По разовым поставкам на рынок пришло больше дополнительной еды, чем ожидали." if more else "Разовые поставки принесли меньше дополнительной еды, чем ожидали."
		"supply": return "Мера добавила больше еды на прилавках, чем ожидали. Это отразилось на покупках." if more else "Мера дала рынку меньше дополнительной еды, чем ожидали. Жители купили меньше ожидаемого."
		"need": return "Семьям пригодилось больше еды из поставки, чем ожидали." if more else "Часть прибавки осталась на прилавке. Семьям уже хватало еды."
		"budget": return "На покупки у семей хватило денег. Они смогли взять больше еды благодаря мере, чем ожидали." if more else "На часть еды у семей не хватило денег. Поэтому мера помогла покупкам слабее, чем ожидали."
		"tax": return "Налоги принесли казне больше дополнительных денег, чем ожидали." if more else "От меры в казну поступило меньше налогов, чем ожидали."
		"loan": return "Недостающие деньги пришлось занять. Заём пополнил казну сильнее, чем ожидали." if more else "Заём пополнил казну слабее, чем ожидали."
		"decision": return "Дополнительные расходы на решения оказались меньше, чем ожидали." if more else "На решения понадобилось больше дополнительных денег из казны, чем ожидали."
		"support": return "Выплаты жителям оставили в казне больше денег, чем предполагал прогноз." if more else "На выплаты жителям ушло больше дополнительных денег, чем предполагал прогноз."
		"upkeep": return "Содержание страны обошлось казне дешевле относительно прогноза меры." if more else "Дополнительные расходы на содержание оказались выше, чем ожидали."
		"interest": return "Проценты по долгу оставили в казне больше денег, чем ожидали." if more else "На проценты по долгу ушло больше дополнительных денег, чем ожидали."
	return "Изменились сразу несколько условий. Выделить причину по сохранённым данным не удалось."
