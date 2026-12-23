extends SceneTree

class MobileWindow extends "res://ui/main.gd":
	func mobile_display() -> bool: return true
	func mobile_density() -> float: return 1.0
	func safe_pixel_rect() -> Rect2i: return Rect2i(get_window().position,get_window().size)

const PROFILES = [Vector2i(320,568),Vector2i(374,873),Vector2i(740,824),Vector2i(896,414),Vector2i(768,1024),Vector2i(1280,800)]
var failures = 0
var clicks = 0
var context = ""
var game
var capture = "--chapter-captures" in OS.get_cmdline_user_args()

func _initialize(): call_deferred("run")

func expect(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		if failures <= 30: push_error(context+" "+message)
	return ok

func frames(n=4):
	for i in n: await process_frame

func snap(tag: String):
	if not capture: return
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v48-"+context+"-"+tag+".png")

func tap(name: String):
	var target = game.find_child(name,true,false)
	if not expect(is_instance_valid(target) and target.is_visible_in_tree(),"Missing "+name): return
	var ancestor = target.get_parent()
	while ancestor != game and ancestor != null:
		if ancestor is ScrollContainer: ancestor.ensure_control_visible(target)
		ancestor = ancestor.get_parent()
	await frames()
	var rect: Rect2 = target.get_global_rect()
	if not expect(game.get_global_rect().grow(1).encloses(rect),"Unreachable "+name+str(rect)): return
	expect(rect.size.y >= 44 and rect.size.x >= 44,"Small touch target "+name)
	for down in [true,false]:
		var input = InputEventMouseButton.new()
		input.position = rect.get_center(); input.global_position = input.position
		input.button_index = MOUSE_BUTTON_LEFT; input.pressed = down
		root.push_input(input,true)
		await process_frame
	clicks += 1
	await frames()

func scan(parent: Node):
	for n in parent.get_children():
		if n is Control and n.is_visible_in_tree():
			if n is Label and n.autowrap_mode != TextServer.AUTOWRAP_OFF:
				expect(n.get_global_rect().end.x <= game.get_global_rect().end.x+2,"Horizontal text overflow "+n.text)
			if n is Label or n is Button:
				expect(n.get_theme_font_size("font_size") >= 14,"Tiny text "+n.text)
				if TranslationServer.get_locale() == "en": expect(RegEx.create_from_string("[А-Яа-яЁё]").search(n.atr(n.text)) == null,"Untranslated "+n.text)
		scan(n)

func settle():
	if not game.session.state.event.is_empty(): game.session.queue_command({"type":"event","id":game.session.state.event.id,"choice":"wait"})
	var error = game.session.advance()
	expect(error.is_empty(),error)
	game.render()
	await frames()

func flow(dim: Vector2i, language: String):
	context = "%dx%d-%s" % [dim.x,dim.y,language]
	root.size = dim
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(MobileWindow)
	var path = "res://.local/chapter-ui-"+context+".json"
	game.session.save_path = path
	var prefs = ConfigFile.new()
	prefs.set_value("start","intro_mode",2); prefs.set_value("start","language",language)
	prefs.set_value("sound","music",0); prefs.set_value("sound","effects",0)
	prefs.save(GameText.settings_path(path))
	root.add_child(game)
	await frames()
	var s = preload("res://tests/test_new_chapter.gd").developed()
	s.save_path = path
	game.enter_game(s)
	await frames()
	await snap("island")
	await tap("ChapterOpen")
	expect(game.overlay_kind == "chapter","Goal sheet did not open")
	await snap("goals"); scan(game.future_overlay)
	var goal = ["harvest","science","trade","craft"][PROFILES.find(dim)%4]
	await tap("Goal_"+goal)
	expect(game.session.preview().chapter.goal == goal and not game.session.state.has("chapter"),"Goal tap did not queue exactly a preview")
	await settle()
	await snap("outlook")
	await tap("ChapterOpen")
	await snap("festival"); scan(game.future_overlay)
	await tap("Chapter_large")
	expect(game.session.preview().chapter.choice == "large","Festival tap did not select the plan")
	await settle(); await settle()
	await tap("ChapterOpen")
	await snap("neighbour"); scan(game.future_overlay)
	await tap("Chapter_food")
	expect(game.session.preview().partner.active.id == "food","Contract tap did not queue real deliveries")
	await settle(); await settle()
	await tap("ChapterOpen")
	await snap("apprentice"); scan(game.future_overlay)
	await tap("Chapter_"+ChapterPanel.RECOMMENDED[goal])
	await settle(); await settle()
	await tap("ChapterOpen")
	await snap("result"); scan(game.future_overlay)
	expect(game.session.state.chapter.stage == 3,"Chapter did not resolve")
	game.close_future()
	game.open_utility("people")
	await tap("Person_1")
	expect(game.selected_person == 1,"Resident portrait selected the wrong person")
	await snap("people"); scan(game.future_overlay)
	game.open_utility("deals")
	await snap("deals"); scan(game.future_overlay)
	game.close_future(); game.open_budget(1)
	await frames()
	await tap("TradeRule_fuel_reserve")
	expect(TradePolicy.mode(game.session.preview(),"fuel") == "reserve","Fuel stock rule not queued")
	await snap("trade"); scan(game.main_scroll)
	game.open_utility("sound")
	await snap("sound"); scan(game.future_overlay)
	await tap("Sound_effects_25")
	await tap("HapticsToggle")
	var audio = root.get_node("GameAudio")
	expect(audio.prefs.effects == 25 and audio.prefs.haptics,"Sound preferences did not persist")
	audio.configure(GameText.settings_path(path))
	expect(audio.prefs.effects == 25 and audio.prefs.haptics,"Sound settings lost on reload")
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var count = audio.cues_played
	audio.confirm()
	expect(audio.cues_played == count and audio.paused,"Background game still played a cue")
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	audio.set_preference("effects",0)
	audio.confirm()
	expect(audio.cues_played == count,"Muted effects still played")
	game.open_utility("chapter")
	var committed = game.session.state.duplicate(true)
	var plan = game.session.queued.duplicate(true)
	root.size = Vector2i(740,824) if dim.x < 600 else Vector2i(374,873)
	await frames(8)
	expect(game.overlay_kind == "chapter" and game.session.queued == plan and game.session.state == committed,"Fold resize lost a chapter or changed the plan")
	expect(audio.cues_played == count,"Folding replayed action sounds")
	await snap("fold"); scan(game.future_overlay)
	game.free(); await frames()
	for suffix in ["",".bak",".settings.cfg"]: DirAccess.remove_absolute(path+suffix)

func run():
	for language in ["ru","en"]:
		for dim in PROFILES: await flow(dim,language)
	# Let the native mixer release looping playback before terminating the tree.
	var audio = root.get_node("GameAudio")
	if DisplayServer.get_name() != "headless":
		for player in audio.layers + [audio.effects]:
			player.stream_paused = false
			player.stop()
		await frames()
		var until = Time.get_ticks_msec()+300
		while Time.get_ticks_msec()<until: await process_frame
	audio.queue_free()

	await frames(8)
	print("CHAPTER_UI_TESTS: ",PROFILES.size()*2," profiles, ",clicks," clicks, ",failures," failures")
	quit(1 if failures else 0)
