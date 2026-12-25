extends RefCounted

const P = preload("res://core/island_people.gd")
const L = Simulation.Leagues
const ATLAS = preload("res://art/people/generation-76.png")

static func picture(i,adult,extent):
	var texture = AtlasTexture.new()
	texture.atlas = ATLAS
	var left = [0,512,1000,1536]
	texture.region = Rect2(left[i],480,left[i+1]-left[i]-(6 if i==1 else 0),544) if adult else Rect2(i*512,0,512,480)
	texture.filter_clip = true
	var img = TextureRect.new()
	img.texture = texture
	img.custom_minimum_size = Vector2(extent,extent)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.accessibility_name = GameText.message(P.CHILDREN[i])+" · "+GameText.message(P.CAREERS[i] if adult else "Детство")
	return img

static func entry(game,v):
	var s = game.session.state
	if s.turn<11: return
	var first = 0
	for k in 3:
		if P.career(s,k).trained:
			first = k
			break
	var title = "Экономическое чудо" if s.report.has("miracle") else "Кем станут дети?"
	var b = game.button(GameText.message(title)+"  ›",func():
		game.generation_index = first
		game.open_utility("generation"),s.report.has("miracle"))
	b.name = "NextGeneration"
	b.icon = child_texture(first)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",38)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)

static func child_texture(i):
	var piece = AtlasTexture.new()
	piece.atlas = ATLAS
	piece.region = Rect2(i*512,0,512,480)
	return piece

static func festival_name(s):
	var routes = L.festival(s.report.league_cargo)
	if routes.size()==3: return "Фестиваль четырёх островов"
	if 0 not in routes: return "Морской университет"
	if 1 not in routes: return "Тур по островам"
	return "Выставка изобретений"

static func render(game,v):
	var s = game.session.state
	var i = game.generation_index
	var result = P.career(s,i)
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for k in 3:
		var b = game.button(P.CHILDREN[k],func():
			game.generation_index = k
			game.open_utility("generation",false),k==i)
		b.name = "Child_"+str(k)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var family = game.panel(v,Color("fff8e6"))
	var row = HBoxContainer.new()
	family.add_child(row)
	for adult in [false,true]:
		if adult:
			var arrow = game.label("→",22,game.GREEN)
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(arrow)
		var art = picture(i,adult,88 if game.narrow else 118)
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if adult: art.accessibility_name = GameText.message(result.role)
		row.add_child(art)
	var role = game.label(GameText.message(P.CHILDREN[i])+" · "+GameText.message(result.role),19,game.INK,true)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	family.add_child(role)
	if result.dream>0:
		var memory = game.label(P.LATER[i],15,game.INK,true)
		memory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		family.add_child(memory)
	var note = game.panel(v,Color("def2ec") if result.trained else Color("fff0d6"))
	if result.dream>0:
		note.add_child(game.label(GameText.format("Ход %d",[result.dream])+" · "+GameText.message(P.FIRST_STEP[i]),15,game.INK,true))
	if result.built:
		note.add_child(game.label(GameText.format("Ход %d",[result.built])+" · "+GameText.message(L.SITES[i]),15,game.INK,true))
	if result.dream<0 and result.status in ["regional","together"]:
		note.add_child(game.label(P.TRAINING[i],15,game.INK,true))
	if result.status in ["local","regional","together"]:
		var work = HBoxContainer.new()
		note.add_child(work)
		work.add_child(ChapterPanel.icon(["food","repair","port"][i],30))
		var home = game.label("Я вернулся домой!" if i else "Я вернулась домой!",16,game.GREEN,true)
		home.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		work.add_child(home)
		if result.status=="together":
			for k in 3: work.add_child(preload("res://ui/voices.gd").portrait(k,1,26))
	if not result.trained:
		note.add_child(game.label("Пока работаю вдали от дома.",16,game.INK,true))
	note.add_child(game.label(result.work,17,game.GREEN if result.trained else game.WARNING_INK,true))
	if result.trained and not result.built:
		note.add_child(game.label(GameText.message("Следующий шаг")+" · "+GameText.message(L.SITES[i]),15,game.INK,true))
	v.add_child(game.label("Это возможное будущее. Партия не изменится.",14,game.MUTED,true))
	var count = s.report.get("miracle",0)
	var fair = game.panel(v,Color("fff0c7") if count else Color("edf1f3"))
	if count:
		fair.add_child(game.label(GameText.message(festival_name(s)),17,game.INK,true))
		var names = []
		for k in L.festival(s.report.league_cargo): names.append(GameText.message(L.SITES[k]))
		fair.add_child(game.label(" + ".join(names),15,game.INK,true))
		fair.add_child(game.label(GameText.format("В этом ходу фирмам +%d, каждому соседу +%d",[count*2,count]),16,game.GREEN,true))
	else:
		fair.add_child(game.label("Как открыть экономическое чудо?",16,game.INK,true))
		fair.add_child(game.label("Получи большие грузы от двух союзов за один ход.",15,game.INK,true))
