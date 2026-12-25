class_name GameSession
extends RefCounted

var state: Dictionary
var queued: Array = []
var next_id = 1
var tutorial_enabled = true
var full_controls = false
var save_path = "user://campaign.json"
var journal: Dictionary = {}
# A trial has its own save path and never owns the main campaign's save file.
var alternative: Dictionary = {}
var crisis_orders: Dictionary = {}

func _init(seed_value: int = 42, start_points: Variant = null, first_harvest: bool = false) -> void:
	state = Simulation.create_world(seed_value,start_points,first_harvest)
	journal = IslandChronicle.initial(state)

func preview() -> Dictionary:
	var copy = state.duplicate(true)
	var import_factor = Simulation.imports_for_plan(state,queued)
	for c in queued:
		Simulation.command(copy, c, import_factor)
	return copy

func proposed_plan(c: Dictionary) -> Array:
	var candidate = queued.duplicate(true)
	if c.get("type") in ["trade","trade_rule"] and c.has("channel"):
		candidate = candidate.filter(func(old): return old.type != c.type or old.get("channel") != c.channel)
	elif c.get("type") == "security":
		candidate = candidate.filter(func(old): return old.type != "security" or old.get("action") != c.get("action"))
	elif c.get("type") == "contract":
		candidate = candidate.filter(func(old): return old.type != "contract" or old.get("partner","harbor") != c.get("partner","harbor"))
	elif c.get("type", "") in ["islands","outreach","tax", "trade", "event", "support", "auto_credit","market_payout","market_order","fair_seating","prepare_sign","island_goal","chapter_choice","resident_request"]:
		candidate = candidate.filter(func(old): return old.type != c.type)
	if c.get("type") == "outreach":
		# Only replace a purchase added by this panel. Independent market orders stay.
		candidate = candidate.filter(func(old):return old.type!="market_order" or old.get("for_outreach")!=true)
		if c.get("buy")==true and not candidate.any(func(old):return old.type=="market_order"):
			candidate.append({"type":"market_order","for_outreach":true,"turn":state.turn,"country":0,"command_id":"%d:%d:food" % [state.turn,next_id]})
	if c.get("type") == "fair_seating" and state.has("prosperity_turn") and state.turn < Simulation.turn_limit(preview()):
		if c.get("value") == state.get("fair_seating","residents"): return candidate
	var cmd = c.duplicate(true)
	if cmd.get("type")=="outreach": cmd.erase("buy")
	cmd.country = 0
	cmd.turn = int(state.turn)
	cmd.command_id = "%d:%d" % [int(state.turn), next_id]
	candidate.append(cmd)
	return candidate

func plan_error(candidate: Array) -> String:
	if candidate.size() > 32:
		return "Слишком много решений в одном квартале. Завершите ход или отмените выборы."
	var copy = state.duplicate(true)
	var import_factor = Simulation.imports_for_plan(state,candidate)
	for item in candidate:
		var error = Simulation.command(copy, item, import_factor)
		if not error.is_empty():
			return error
	return ""

func queue_command(c: Dictionary) -> String:
	var candidate = proposed_plan(c)
	var error = plan_error(candidate)
	if not error.is_empty(): return error
	next_id += 1
	queued = candidate
	return ""

func market_projection(c: Dictionary) -> Dictionary:
	return market_estimate(c).get("actual",{})

func road_delivery_preview() -> Dictionary:
	if not state.event.is_empty() and not queued.any(func(item): return item.type == "event"):
		return {"error":"Сначала выбери ответ на событие"}
	var reports = []
	var early_cargo = false
	for fast in [false,true]:
		var plan = proposed_plan(Catalog.market_road_order(fast))
		var result = Simulation.step(state,plan,false)
		if not result.ok: return {"error":result.error}
		reports.append(result.state.report)
		if fast: early_cargo = result.state.regions[0].last_output.food > 0
	var ordinary: Dictionary = reports[0]
	var early: Dictionary = reports[1]
	return {"early_cargo":early_cargo,"food_need":early.food_need,
		"ordinary":ordinary,"early":early,
		"ordinary_basket":ordinary.food_sold,"early_basket":early.food_sold,
		"on_stall":early.food_available - ordinary.food_available,
		"in_baskets":early.food_sold - ordinary.food_sold,
		"already_fed":ordinary.food_sold == ordinary.food_need,
		"short_of_cash":early.food_affordable < mini(early.food_need,early.food_available)}

func market_estimate(c: Dictionary) -> Dictionary:
	var plan = proposed_plan(c)
	if not state.event.is_empty() and not plan.any(func(item): return item.type == "event"):
		# Explicitly conditional in the picker; this answer is never queued for the player.
		plan.append({"country":0,"type":"event","id":state.event.id,"choice":"wait","turn":state.turn,"command_id":"market-preview-event"})
	var result = Simulation.step(state,plan,false)
	if not result.ok: return {}
	return result.state.report.get("market_effect",{})

func forecast() -> Dictionary:
	# Same current event answer in both alternatives; never draw or disclose a future event.
	var common = queued.filter(func(c): return c.type in ["event","chapter_choice"])
	var baseline = Simulation.step(state, common, false)
	var planned = Simulation.step(state, queued, false)
	if not planned.ok:
		return {"ok": false, "error": "Прогноз недоступен: " + planned.error}
	return {"ok": true, "baseline_available": baseline.ok, "baseline": baseline.state if baseline.ok else {}, "planned": planned.state}

func advance() -> String:
	if not alternative.is_empty() and alternative.steps >= alternative.horizon: return "Эксперимент завершён. Сравните острова."
	if int(state.turn) >= Simulation.turn_limit(preview()):
		return "Партия закончилась. Посмотри итоги или начни новый остров."
	var result = Simulation.step(state, queued)
	if not result.ok:
		return result.error
	if alternative.is_empty():
		IslandChronicle.record(journal,state,queued,result.state)
	else:
		var orders: Array = alternative.orders if alternative.steps == 0 else IslandChronicle.quiet_orders(alternative.baseline)
		var original = Simulation.step(alternative.baseline,orders)
		if not original.ok: return original.error
		alternative.baseline = original.state
		alternative.steps += 1
	state = result.state
	queued.clear()
	return ""

func start_alternative(index: int) -> GameSession:
	if not alternative.is_empty() or index < 0 or index >= journal.moments.size(): return null
	var moment: Dictionary = journal.moments[index]
	var trial = GameSession.new(state.seed)
	trial.state = moment.before.duplicate(true)
	trial.state.experiment_weather = moment.before.rng
	trial.journal = IslandChronicle.initial(trial.state)
	trial.alternative = {"baseline":trial.state.duplicate(true),"orders":moment.commands.duplicate(true),"steps":0,"horizon":mini(3,Simulation.turn_limit(moment.after)-trial.state.turn)}
	trial.tutorial_enabled = false
	trial.full_controls = true
	trial.save_path = save_path + ".experiment"
	trial.next_id = next_id
	return trial

func pass_island() -> GameSession:
	if not Simulation.Heirs.eligible(self): return null
	var island = Simulation.Heirs.project(state)
	if not island or not valid_state(island): return null
	var next = GameSession.new(state.seed)
	var text = serialized_game()
	island.heirs.archive = text.sha256_text()
	next.state = island
	next.next_id = next_id
	next.full_controls = true
	next.tutorial_enabled = tutorial_enabled
	next.save_path = save_path
	next.journal = IslandChronicle.initial(island)
	if decode_save(next.serialized_game()).is_empty(): return null
	# Keep the entire parents' campaign outside the rotating .bak slot.
	var archive = save_path+".parents-"+island.heirs.archive
	if not FileAccess.file_exists(archive):
		var file = FileAccess.open(archive,FileAccess.WRITE)
		if not file: return null
		file.store_string(text)
		file.close()
	if FileAccess.get_file_as_string(archive)!=text: return null
	if next.save_game()!="": return null
	return next

func parent_archive() -> String:
	var id = state.get("heirs",{}).get("archive","")
	if id.length()!=64 or not id.is_valid_hex_number(false): return ""
	var path = save_path+".parents-"+id
	return path if FileAccess.file_exists(path) else ""

func parent_code() -> String:
	var path = parent_archive()
	if not path: return ""
	var text = FileAccess.get_file_as_string(path)
	if text.sha256_text()!=state.heirs.archive or decode_save(text).is_empty(): return ""
	return "LH1-"+Marshalls.raw_to_base64(text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))

func save_game() -> String:
	var text = serialized_game()
	var temp = save_path + ".tmp"
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "Не удалось записать сохранение."
	file.store_string(text)
	file.flush()
	file.close()
	if not JSON.parse_string(FileAccess.get_file_as_string(temp)) is Dictionary:
		return "Проверка сохранения не пройдена."
	var backup = save_path + ".bak"
	var primary_exists = FileAccess.file_exists(save_path)
	# A recovered campaign may have a damaged primary and its only good copy in .bak.
	if primary_exists and (not FileAccess.file_exists(backup) or not _read_save(save_path).is_empty()):
		var rotated = DirAccess.rename_absolute(save_path, backup)
		if rotated != OK:
			return "Не удалось создать резервную копию."
	var replaced = DirAccess.rename_absolute(temp, save_path)
	if replaced != OK:
		if not FileAccess.file_exists(save_path) and FileAccess.file_exists(backup):
			DirAccess.copy_absolute(backup, save_path)
		return "Не удалось завершить сохранение."
	return ""

func serialized_game() -> String:
	var data = {"schema":1,"state":state,"queued":queued,"next_id":next_id,"tutorial_enabled":tutorial_enabled,"full_controls":full_controls,"journal":journal,"alternative":alternative}
	if crisis_orders: data.crisis_orders = crisis_orders
	return JSON.stringify(data)

func transfer_code() -> String:
	return "LH1-" + Marshalls.raw_to_base64(serialized_game().to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))

static func from_transfer(code: String) -> GameSession:
	code = code.strip_edges()
	if not code.begins_with("LH1-") or code.length() < 28 or code.length() > 250000 or code.length() % 4 != 0:
		return null
	var packed = Marshalls.base64_to_raw(code.substr(4))
	if packed.size() < 18 or packed[0] != 31 or packed[1] != 139: return null
	var bytes = packed.decompress_dynamic(2000000,FileAccess.COMPRESSION_GZIP)
	if bytes.is_empty(): return null
	var data = decode_save(bytes.get_string_from_utf8())
	if data.is_empty(): return null
	if not data.get("alternative",{}).is_empty(): return null # Only the main island can be imported.
	var game = GameSession.new()
	game.state = data.state
	game.queued = data.queued
	game.next_id = data.next_id
	game.tutorial_enabled = data.get("tutorial_enabled",false) == true
	game.full_controls = data.get("full_controls",false) == true
	game.journal = data.get("journal",IslandChronicle.initial(game.state))
	game.alternative = data.get("alternative",{})
	game.crisis_orders = data.get("crisis_orders",{})
	return game

static func integers(value):
	if value is Dictionary:
		var result = {}
		for key in value:
			result[key] = integers(value[key])
		return result
	if value is Array:
		var result = []
		for item in value:
			result.append(integers(item))
		return result
	if value is float:
		return int(value) if is_finite(value) and value == floor(value) else value
	return value

static func valid_state(s) -> bool:
	if not s is Dictionary:
		return false
	if s.has("chapter") and not IslandChapter.valid(s.chapter): return false
	if s.has("heirs") and (not Simulation.Heirs.valid(s) or not Simulation.Science.valid(s) or not Simulation.Discoveries.valid(s) or not Simulation.Exchange.valid(s) or not Simulation.Research.valid(s) or not Simulation.Grants.valid(s)): return false
	if s.has("partner") and not NeighbourDeals.valid(s.partner): return false
	if s.has("academy") and not NeighbourDeals.valid(s.academy): return false
	for partner in NeighbourDeals.PARTNERS:
		if not NeighbourDeals.valid_dream(s,partner): return false
	if s.has("requests") and not ResidentRequests.valid(s.requests,s.get("turn",-1)): return false
	if s.has("experiment_weather") and (not s.experiment_weather is int or s.experiment_weather < 1 or s.experiment_weather >= 2147483647): return false
	if s.has("trade_rules") and not TradePolicy.valid(s.trade_rules): return false
	if s.has("opening") and s.opening != "first_harvest": return false
	if s.has("learning_stage") and (not s.learning_stage is int or s.learning_stage < 0 or s.learning_stage > 3): return false
	if s.has("origin"):
		if not s.origin is Dictionary or s.origin.get("version") != IslandOrigin.VERSION or not IslandOrigin.valid(s.origin.get("points")):
			return false
	for key in ["version", "seed", "rng", "turn", "treasury", "firms", "households", "external", "debt", "tax", "wellbeing", "trust"]:
		if not s.get(key) is int or absi(s[key]) > 2147483647:
			return false
	if s.version != Catalog.RULES_VERSION or s.turn < 0 or s.turn > Simulation.turn_limit(s) or s.rng <= 0 or s.rng >= 2147483647:
		return false
	if s.has("chapter"):
		if not s.get("prosperity_turn") is int or s.chapter.started > s.turn or s.chapter.started < s.prosperity_turn: return false
		if s.chapter.choice != "" and (s.chapter.due <= s.turn or s.chapter.due > Simulation.turn_limit(s)): return false
		for outcome in s.chapter.outcomes:
			if outcome.turn > s.turn: return false
	if s.has("partner"):
		if s.partner.last_delivery > s.turn: return false
		if s.partner.has("active") and s.partner.active.signed > s.turn: return false
		for receipt in s.partner.history:
			if receipt.turn > s.turn: return false
	if s.has("academy"):
		if s.academy.last_delivery > s.turn: return false
		if s.academy.has("active") and (s.academy.active.signed > s.turn or s.academy.active.id != "equipment"): return false
		for receipt in s.academy.history:
			if receipt.turn > s.turn or receipt.get("partner") != "academy": return false
	if not Simulation.Security.valid(s.get("security")): return false
	for field in ["study_turns","graduates"]:
		var value = s.get(field,0)
		if not value is int or value < 0 or value > (2 if field == "study_turns" else 10000): return false
	var results = s.get("island_results",{})
	if not results is Dictionary: return false
	for key in results:
		if key not in ["roads","power","port"] or not results[key] is int or results[key] < 0 or results[key] > s.turn: return false
	var streak = s.get("stable_quarters",0)
	var stage = s.get("fair_stage",0)
	if not stage is int or stage < 0 or stage > 3: return false
	if not s.get("ship_offered",false) is bool: return false
	if s.has("ship_due") and (not s.ship_due is int or s.ship_due < 1 or s.ship_due > Simulation.turn_limit(s)+2): return false
	if not streak is int or streak < 0 or streak > 3 or (streak > 0 and results.size() != 3): return false
	if (streak == 3) != s.has("prosperity_turn"): return false
	if s.has("prosperity_turn") and (not s.prosperity_turn is int or s.prosperity_turn < 3 or s.prosperity_turn > s.turn): return false
	if s.has("fair_seating") and (not s.has("prosperity_turn") or not Catalog.FAIR_SEATING.has(s.fair_seating)): return false
	if s.tax not in [10, 20, 30] or s.get("trade") not in Catalog.TRADE_MODES:
		return false
	if not s.get("flexible_support",false) is bool or (s.get("flexible_support",false) and s.get("support_limit") != 35): return false
	if not s.get("support_limit") is int or s.support_limit not in [0, 15, 35] or not s.get("auto_credit") is bool:
		return false
	for key in ["treasury", "firms", "households", "debt", "wellbeing", "trust"]:
		if s[key] < 0:
			return false
	if s.wellbeing > 100 or s.trust > 100 or s.debt > 300:
		return false
	if not s.get("interest_arrears",0) is int or s.get("interest_arrears",0) < 0 or s.get("interest_arrears",0) > 1000000: return false
	if not s.get("stocks") is Dictionary or not s.get("regions") is Array or s.regions.size() != 3:
		return false
	for good in Catalog.GOODS:
		if not s.stocks.get(good) is int or s.stocks[good] < 0 or s.stocks[good] > 1000000:
			return false
	for i in range(3):
		var r = s.regions[i]
		if not r is Dictionary or not r.get("name") is String or not r.get("role") is String or not r.get("last_limit") is String or not r.get("last_output") is Dictionary:
			return false
		for key in ["id", "population", "farm", "power", "industry", "service", "access", "condition", "education", "upkeep"]:
			if not r.get(key) is int or r[key] < 0 or r[key] > 100000:
				return false
		if r.id != i or r.access > 100 or r.condition > 100 or r.education > 100:
			return false
		if r.has("built"):
			for field in ["grid_gain","grid_in","grid_out","generated_energy","used_fuel"]:
				if not r.get(field,0) is int or r.get(field,0) < 0: return false
			if not r.built is Dictionary or not r.get("extra_energy") is int or r.extra_energy < 0: return false
			for key in Catalog.PROJECTS:
				if not r.built.get(key) is int or r.built[key] < 0 or r.built[key] > 10000: return false
	if not IslandPeople.valid_dreams(s) or not Simulation.Community.valid(s): return false
	for key in ["projects", "shocks", "seen", "history", "log"]:
		if not s.get(key) is Array or s[key].size() > 200:
			return false
	if not s.get("event") is Dictionary or not s.get("report") is Dictionary:
		return false
	if s.has("sign"):
		var sign = s.sign
		if not sign is Dictionary or not sign.get("due") is int or sign.due % 3 != 2 or sign.due >= Simulation.turn_limit(s): return false
		if sign.due not in [s.turn,s.turn+1] or not EventSigns.valid_record(sign,sign.due == s.turn): return false
		if sign.due > s.turn and (sign.choice != "" or not s.event.is_empty()): return false
		if sign.due == s.turn and sign.hit and (sign.choice == "") != (s.event.get("id") == sign.id): return false
	if not Simulation.Joint.valid(s) or not Simulation.Sea.valid(s) or not Simulation.Neighbours.valid(s) or not Simulation.Outreach.valid(s) or not Simulation.Solidarity.valid(s): return false
	if not Simulation.Recovery.valid(s): return false
	if not Simulation.Ideas.valid(s) or not Simulation.Crossing.valid(s): return false
	if s.report.has("sign_result"):
		var done = s.report.sign_result
		if not EventSigns.valid_record(done,true) or done.get("due") != s.turn-1 or (done.hit and done.choice == ""): return false
	if not s.report.is_empty():
		if s.report.has("map_changes"):
			if not s.report.map_changes is Array or s.report.map_changes.size() > 96: return false
			for item in s.report.map_changes:
				if not MapChanges.valid(item): return false
		if s.report.has("map_conditions"):
			if not s.report.map_conditions is Array or s.report.map_conditions.size() > 100: return false
			for item in s.report.map_conditions:
				if not item is Dictionary or item.get("kind") not in MapChanges.SHOCKS or not item.get("factor") is int or item.factor < 0 or item.factor > 100: return false
		if s.report.has("pact_food") or s.report.has("pact_note"):
			if not s.report.get("pact_food") is int or s.report.pact_food < 0 or s.report.pact_food > 12 or not s.report.get("pact_note") is String: return false
		if s.report.has("market_effect"):
			var effect = s.report.market_effect
			if not effect is Dictionary or not Catalog.MARKET_ACTIONS.has(effect.get("action")) or not effect.get("difference") is int: return false
			for key in ["actual","outlook"]:
				if effect.has(key) and not Simulation.valid_market_trends(effect[key]): return false
			if effect.has("reasons"):
				if not effect.reasons is Dictionary: return false
				for key in effect.reasons:
					if key not in ["food","bought","treasury"] or not effect.reasons[key] is String: return false
		if s.report.has("news"):
			if not s.report.news is Array or s.report.news.size() > 80: return false
			for line in s.report.news:
				if not line is String: return false
		for key in ["taxes", "upkeep", "support", "interest", "balance", "borrowed", "treasury_open", "treasury_close", "command_spending", "income_tax", "business_levy", "manual_borrowed", "repaid", "support_limit", "unmet", "interest_due", "energy_available", "energy_need", "wages", "food_sold", "food_need", "services_sold", "service_need"]:
			if not s.report.get(key) is int:
				return false
		for key in ["opening", "command_stock_delta", "imports", "exports", "produced", "used", "closing"]:
			if not s.report.get(key) is Dictionary:
				return false
			for good in Catalog.GOODS:
				if not s.report[key].get(good) is int:
					return false
		if s.report.has("miracle"):
			var shipment = s.report.get("league_cargo")
			if not shipment is Dictionary or not s.report.miracle is int or s.report.miracle not in [2,3]: return false
			for amount in shipment.values():
				if not amount is int: return false
			if Simulation.Leagues.festival(shipment).size()!=s.report.miracle: return false
		if s.report.has("league_cargo"):
			var cargo = s.report.league_cargo
			if not cargo is Dictionary or not cargo or not s.has("sea"): return false
			for good in cargo:
				var idx = Simulation.Leagues.GOODS.find(good)
				if idx<0 or not cargo[good] is int or cargo[good]!=Simulation.Leagues.shipment(idx,Simulation.Leagues.find(s.sea,idx),s.turn): return false
				if not Simulation.Leagues.find(s.sea,idx).get("joined",0) or s.report.imports[good]<cargo[good]: return false
		if s.report.has("road_effect"):
			var road_effect = s.report.road_effect
			if not road_effect is Dictionary: return false
			for key in ["food_available","food_sold","food_affordable","food_need"]:
				if not road_effect.get(key) is int or road_effect[key] < 0 or road_effect[key] > 1000000: return false
			if road_effect.food_sold > mini(road_effect.food_need,mini(road_effect.food_available,road_effect.food_affordable)): return false
		if s.report.has("voices") and (not s.has("sea") or not Simulation.Characters.valid(s.report.voices)): return false
		if s.report.has("relation_changes"):
			if not s.report.relation_changes is Dictionary: return false
			for id in s.report.relation_changes:
				var delta = s.report.relation_changes[id]
				if id not in NeighbourDeals.PARTNERS or not delta is int or delta < -100 or delta > 100: return false
		if s.report.has("partner_machine"):
			if not s.report.partner_machine is bool or not s.report.partner_machine: return false
			if s.report.get("workshop_capacity",0) not in [6,7] or s.report.produced.equipment!=s.report.workshop_capacity: return false
		if s.report.get("unit_energy",2) not in [1,2] or s.report.get("workshop_capacity",5) not in [5,6,7]: return false
		if s.report.has("visitor_fare") and (not s.report.visitor_fare is int or s.report.visitor_fare not in [2,3,4]): return false
		if s.report.has("ferry_open"):
			if not s.report.ferry_open is bool or not s.has("prosperity_turn") or s.turn <= s.prosperity_turn: return false
			var guests = s.report.exports.services
			var limit = s.report.get("ferry_limit",Catalog.FERRY_SEATS)
			if not limit is int or limit not in [6,12] or (limit == 12 and not s.has("chapter")): return false
			if guests < 0 or guests > limit or (not s.report.ferry_open and guests != 0): return false
		if s.report.has("contract") and (not NeighbourDeals.valid_receipt(s.report.contract) or s.report.contract.turn != s.turn): return false
		if s.report.has("contracts"):
			if not s.report.contracts is Array or s.report.contracts.size() > 2: return false
			var partners = []
			for receipt in s.report.contracts:
				if not NeighbourDeals.valid_receipt(receipt) or receipt.turn != s.turn or receipt.get("partner","harbor") in partners: return false
				partners.append(receipt.get("partner","harbor"))
		if s.report.has("fuel_price") and (not s.report.fuel_price is int or s.report.fuel_price not in [1,2]): return false
		if not s.report.get("ledger") is Array or s.report.ledger.size() > 100:
			return false
		for entry in s.report.ledger:
			if not entry is Dictionary or not entry.get("reason") is String or not entry.get("amount") is int or entry.amount < 0 or entry.get("from") not in ["treasury", "firms", "households", "external"] or entry.get("to") not in ["treasury", "firms", "households", "external"]:
				return false
	var project_regions = []
	for p in s.projects:
		if not p is Dictionary or not Catalog.PROJECTS.has(p.get("key")) or not p.get("region") is int or p.region not in [0, 1, 2] or p.region in project_regions:
			return false
		if not p.get("remaining") is int or p.remaining < 1 or p.remaining > 4:
			return false
		project_regions.append(p.region)
	for shock in s.shocks:
		if not shock is Dictionary or shock.get("kind") not in ["food", "energy", "imports", "services", "materials"]:
			return false
		if not shock.get("factor") is int or shock.factor < 0 or shock.factor > 100 or not shock.get("remaining") is int or shock.remaining < 1 or shock.remaining > 10:
			return false
	if not s.event.is_empty():
		var found = false
		var event_copy = Catalog.refresh_legacy_event(s.event)
		for definition in Catalog.events()+[Catalog.GRAIN_OFFER]:
			if definition.id == s.event.get("id") and integers(definition) == event_copy:
				found = true
		if not found:
			return false
	for line in s.log:
		if not line is String:
			return false
	return true

func saved_progress() -> Dictionary:
	var loaded = _read_save(save_path)
	if loaded.is_empty(): loaded = _read_save(save_path + ".bak")
	if loaded.is_empty(): return {}
	return {"turn":loaded.state.turn,"seed":loaded.state.seed,"limit":Simulation.turn_limit(loaded.state)}

func load_game() -> String:
	var loaded = _read_save(save_path)
	var recovered = false
	if loaded.is_empty():
		loaded = _read_save(save_path + ".bak")
		recovered = not loaded.is_empty()
	if loaded.is_empty():
		return "Нет корректного сохранения этой версии. Текущая партия сохранена в памяти."
	if loaded.get("migrated", false):
		var original_path = save_path + ".bak" if recovered else save_path
		var suffix = ".rules-v%d" % loaded.get("migrated_from",1)
		var archive = save_path + suffix + ".json"
		if FileAccess.file_exists(archive) and FileAccess.get_file_as_bytes(archive) != FileAccess.get_file_as_bytes(original_path):
			archive = save_path + suffix + "-" + FileAccess.get_file_as_string(original_path).sha256_text().substr(0, 12) + ".json"
		if not FileAccess.file_exists(archive) and DirAccess.copy_absolute(original_path, archive) != OK:
			return "Не удалось сохранить копию старой версии. Загрузка отменена."
	state = loaded.state
	queued = loaded.queued
	next_id = loaded.next_id
	# Existing campaigns predate the coach: never interrupt them on upgrade.
	tutorial_enabled = loaded.get("tutorial_enabled",false) == true
	full_controls = loaded.get("full_controls",false) == true
	journal = loaded.get("journal",IslandChronicle.initial(state))
	alternative = loaded.get("alternative",{})
	crisis_orders = loaded.get("crisis_orders",{})
	if recovered:
		state.log.append("Основной файл недоступен: загружена резервная копия.")
	return ""

func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 2000000:
		return {}
	var contents = file.get_as_text()
	file.close()
	return decode_save(contents)

static func decode_save(contents: String) -> Dictionary:
	var parser = JSON.new()
	var parse_error = parser.parse(contents)
	if parse_error != OK:
		return {}
	var data = integers(parser.data)
	if data is Dictionary:
		data.erase("migrated")
		data.erase("migrated_from")
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 1:
		data.state.version = 2
		data.migrated_from = 1
		data.state.support_limit = 35
		data.state.auto_credit = true
		data.state.report = {}
		if data.state.get("log") is Array:
			data.state.log = ["Сохранение 0.1 обновлено: лимит выплат оставлен 35, аварийный заём включён. Выплаты теперь поступают до покупок. Старый отчёт скрыт; новая сверка появится после хода. Исходный файл сохранён отдельно."]
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 2:
		if not data.has("migrated_from"): data.migrated_from = 2
		data.state.version = Catalog.RULES_VERSION
		data.state.security = Simulation.Security.initial()
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 3:
		data.state.version = Catalog.RULES_VERSION
		data.migrated_from = 3
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 4:
		data.state.version = Catalog.RULES_VERSION
		data.migrated_from = 4
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 5:
		data.state.version = Catalog.RULES_VERSION
		data.migrated_from = 5
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 6:
		data.state.version = Catalog.RULES_VERSION
		data.migrated_from = 6
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 7:
		data.state.version = Catalog.RULES_VERSION
		data.migrated_from = 7
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("version") == 8:
		data.state.version = Catalog.RULES_VERSION
		data.migrated_from = 8
		data.migrated = true
	if data is Dictionary and data.get("state") is Dictionary and data.state.get("event") is Dictionary:
		data.state.event = Catalog.refresh_legacy_event(data.state.event)
	if data is Dictionary and data.has("full_controls") and not data.full_controls is bool: return {}
	if not data is Dictionary or data.get("schema") != 1 or not valid_state(data.get("state")):
		return {}
	# Older saves recorded capacity, access and upkeep, but not the drawing layer.
	# Saves made before the island constructor used the classic capacities for every seed.
	var initial = Simulation.create_world(data.state.seed,data.state.get("origin",{}).get("points",IslandOrigin.CLASSIC))
	for r in data.state.regions:
		if r.has("built"): continue
		var base = initial.regions[r.id]
		var power = maxi(0,(r.power-base.power)/24)
		var roads = maxi(0,ceili(float(r.access-base.access)/15))
		var school = maxi(0,(r.service-base.service)/6)
		r.built = {"power":power,"roads":roads,"school":school,"repair":maxi(0,r.upkeep-5*power-3*roads-4*school)}
		r.extra_energy = 0
	if data.get("migrated",false) and data.get("migrated_from",0) <= 5:
		for r in data.state.regions:
			# One repair used to add one permanent unit of upkeep. Remove that
			# surcharge once, while retaining buildings and their actual upkeep.
			r.upkeep = maxi(0,r.upkeep-r.built.repair)
	if not data.get("queued") is Array or data.queued.size() > 32 or not data.get("next_id") is int or data.next_id < 1:
		return {}
	var copy = data.state.duplicate(true)
	var ids = {}
	var import_factor = Simulation.imports_for_plan(data.state,data.queued)
	for c in data.queued:
		if not c is Dictionary or not c.get("command_id") is String or ids.has(c.command_id):
			return {}
		ids[c.command_id] = true
		if not Simulation.command(copy, c, import_factor).is_empty():
			return {}
	if data.has("journal") and not IslandChronicle.valid(data.journal,data.state): return {}
	if data.has("alternative"):
		var a = data.alternative
		if not a is Dictionary: return {}
		if not a.is_empty():
			if not GameSession.valid_state(a.get("baseline")) or not a.get("orders") is Array or a.orders.size() > 32: return {}
			if not a.get("steps") is int or not a.get("horizon") is int or a.horizon < 1 or a.horizon > 3 or a.steps < 0 or a.steps > a.horizon: return {}
			if not data.state.has("experiment_weather") or a.baseline.get("experiment_weather") != data.state.experiment_weather or a.baseline.turn != data.state.turn or a.baseline.seed != data.state.seed: return {}
			if not data.has("journal") or data.journal.start.turn+a.steps != data.state.turn: return {}
			var original: Dictionary = data.journal.start.duplicate(true)
			var imports = Simulation.imports_for_plan(original,a.orders)
			for c in a.orders:
				if not c is Dictionary or not Simulation.command(original,c,imports).is_empty(): return {}
	if data.has("crisis_orders"):
		if data.queued or data.get("alternative",{}) or not preload("res://core/crisis_chapter.gd").valid(data.state,data.crisis_orders): return {}
	return data
