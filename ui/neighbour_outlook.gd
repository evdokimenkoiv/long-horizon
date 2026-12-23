extends RefCounted

static func status(eta: int) -> String:
	if eta<0: return "Еды хватает"
	return ["Не хватает еды","Через ход не хватит еды","Через два хода не хватит еды"][eta]

static func render(game,v,s,id,compact=false):
	if not s.has("neighbours"): return
	var e = s.neighbours[id]
	var forecast = Simulation.Neighbours.outlook(s,id)
	if forecast.rows.is_empty(): return
	var warning = forecast.eta>=0
	var card = game.panel(v,Color("fff1d2") if warning else Color("def2ec"))
	var title = status(forecast.eta)
	card.add_child(game.label(title,16,game.WARNING_INK if warning else game.GREEN,true))
	var row = HBoxContainer.new()
	card.add_child(row)
	for i in forecast.rows.size():
		var f = forecast.rows[i]
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var enough = f.fed==f.need
		var text = game.label(GameText.format("Ход %d",[s.turn+1+i]),14,game.INK,true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(text)
		var bar = HBoxContainer.new()
		bar.add_theme_constant_override("separation",0)
		col.add_child(bar)
		for n in [true,false]:
			var amount = f.fed if n else f.need-f.fed
			if not amount: continue
			var block = ColorRect.new()
			block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			block.size_flags_stretch_ratio = amount
			block.color = Color("248164") if n else Color("dc6844")
			block.custom_minimum_size.y = 10
			block.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.add_child(block)
		var state = game.label("✓" if enough else GameText.format("−%d порц.",[f.need-f.fed]),15,game.GREEN if enough else game.WARNING_INK,true)
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(state)
	if compact: return
	var first = forecast.rows[0]
	ChapterPanel.fact(game,card,"food",GameText.format("Запас %d · урожай %d · нужно %d",[e.stock,first.harvest,e.need]))
	ChapterPanel.fact(game,card,"money",GameText.format("В казне %d · купят еды %d",[e.cash,first.bought]))
	if e.has("fed"):
		card.add_child(game.label(GameText.format("Прошлый ход · сыты %d из %d",[e.fed,e.need]),15,game.INK,true))
	if e.farms: card.add_child(game.label(GameText.format("Улучшили фермы · урожай +%d",[e.farms]),14,game.GREEN,true))
	card.add_child(game.label("Прогноз без новых поставок с нашего острова.",14,game.MUTED,true))
