extends SceneTree

# Effective window sizes, not panel pixel counts. Both orientations and locales
# run against the production layout with only the OS geometry supplied here.
const PROFILES = [Vector2i(320,568),Vector2i(320,740),Vector2i(360,640),Vector2i(360,780),
	Vector2i(360,800),Vector2i(375,667),Vector2i(384,832),Vector2i(390,844),Vector2i(393,873),
	Vector2i(412,915),Vector2i(414,896),Vector2i(430,932),Vector2i(374,873),Vector2i(700,760),
	Vector2i(740,824),Vector2i(840,926),Vector2i(600,960),Vector2i(601,1007),Vector2i(768,1024),
	Vector2i(800,1280),Vector2i(810,1080),Vector2i(820,1180),Vector2i(853,1280),Vector2i(1024,1366),
	Vector2i(599,960),Vector2i(839,1194),Vector2i(840,1194),Vector2i(480,960),Vector2i(1200,1600)]

class MobileWindow extends "res://ui/main.gd":
	var density = 1.0
	var cutout = Vector4i.ZERO
	func mobile_display() -> bool: return true
	func mobile_density() -> float: return density
	func safe_pixel_rect() -> Rect2i:
		var w = get_window()
		return Rect2i(w.position+Vector2i(cutout.x,cutout.y),w.size-Vector2i(cutout.x+cutout.z,cutout.y+cutout.w))

var game
var context = ""
var failures = 0
var cases = 0
var clicks = 0
var save_path = "res://.local/layout-%d.json" % Time.get_ticks_usec()
var capture = "--layout-captures" in OS.get_cmdline_user_args()

func _initialize(): call_deferred("run")

func frames(n=3):
	for i in n: await process_frame

func expect(ok: bool, reason: String) -> bool:
	if not ok:
		failures += 1
		if failures <= 20: push_error(context+" · "+reason)
	return ok

func snap(tag: String):
	if not capture: return
	await frames(7)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/v31-"+tag+".png")

func tap(target, scroll = false):
	if not expect(is_instance_valid(target) and target.is_visible_in_tree(),"Missing control"): return false
	if scroll:
		var ancestor = target.get_parent()
		while ancestor != game and ancestor != null:
			if ancestor is ScrollContainer: ancestor.ensure_control_visible(target)
			ancestor = ancestor.get_parent()
		await frames()
	var rect = target.get_global_rect()
	if not expect(game.get_global_rect().grow(1).encloses(rect),"Unreachable "+str(target.name)+" "+str(rect)): return false
	for down in [true,false]:
		var input = InputEventMouseButton.new()
		input.position = rect.get_center()
		input.global_position = input.position
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		root.push_input(input,true)
		await process_frame
	clicks += 1
	await frames()
	return true

func named(parent, caption: String):
	for b in parent.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and TranslationServer.translate(b.text) == TranslationServer.translate(caption): return b
	return null

func flow(dim: Vector2i, language: String, density=1.0, inset=Vector4i.ZERO, listing=""):
	context = "%s %s density %s" % [dim,language,density]
	root.size = Vector2i(Vector2(dim)*density)
	game = preload("res://ui/main.tscn").instantiate()
	game.set_script(MobileWindow)
	game.density = density
	game.cutout = inset
	game.session.save_path = save_path
	var prefs = ConfigFile.new()
	prefs.set_value("course","offered",true)
	prefs.set_value("start","language",language)
	prefs.set_value("start","seed","42")
	prefs.set_value("start","intro_mode",2)
	prefs.save(GameText.settings_path(save_path))
	root.add_child(game)
	await frames()
	var expected = Vector2(dim)-Vector2(inset.x+inset.z,inset.y+inset.w)/density
	expect(game.size.is_equal_approx(expected),"Unexpected logical size "+str(game.size))
	if not await tap(game.title_screen.settings_button): return
	if not await tap(game.title_screen.replay_button,true): return
	if not expect(is_instance_valid(game.title_screen.film) and not game.playing,"Intro preview missing"): return
	if not await tap(game.title_screen.skip): return
	if not expect(game.title_screen.settings_sheet.visible,"Skip lost settings"): return
	if not await tap(named(game.title_screen.settings_sheet,"Назад"),true): return
	if not await tap(game.title_screen.new_game_button): return
	if not expect(is_instance_valid(game.island_setup),"New island did not open"): return
	if not await tap(game.island_setup.edit_button): return
	if not await tap(game.island_setup.play_button): return
	if not expect(game.playing,"Start did not reach the game"): return
	var gallery = "store-"+language+"-"+listing+"-"
	if listing: await snap(gallery+"1")
	if dim == Vector2i(896,414) and language == "ru": await snap("01-map")
	if not await tap(game.world_map.harvest_button,true): return
	if not expect(game.choosing_road,"Road marker did not respond"): return
	if listing: await snap(gallery+"2")
	if dim == Vector2i(896,414) and language == "ru": await snap("02-road")
	var allow_scroll = not listing and dim != Vector2i(896,414)
	if not await tap(game.find_child("TwoCrews",true,false),allow_scroll): return
	if not expect(game.extra_road_crew,"Second crew missed"): return
	if not expect(game.food_scene.frame == TurnPresentation.food(game.session.road_delivery_preview().early),"Scene did not follow selected crew"): return
	if dim == Vector2i(374,873):
		var same_scene = game.food_scene
		var picture = same_scene.frame.duplicate(true)
		for fold_size in [Vector2i(740,824),Vector2i(824,740),dim]:
			root.size = fold_size
			await frames(5)
			expect(game.food_scene == same_scene and game.food_scene.frame == picture and game.extra_road_crew,"Folding lost the preview or selected crew")
			expect(game.session.state.turn == 0 and game.session.queued.is_empty(),"Folding a preview executed the order")
	if not await tap(game.find_child("OneCrew",true,false),allow_scroll): return
	if not expect(not game.extra_road_crew,"First crew missed"): return
	if not await tap(game.next_button): return
	if not expect(game.session.queued.size()==1 and not game.choosing_road,"Order not queued"): return
	if not await tap(game.next_button): return
	if not expect(game.session.state.turn==1,"End turn did not respond"): return
	# The learning opening leaves the first three turns free of event cards.
	while game.world_map.sign_info.is_empty() and game.session.state.turn < 8:
		if not await tap(game.next_button): return
	var warning_turn = game.session.state.turn
	if game.food_scene.time < game.food_scene.LENGTH:
		if not await tap(game.food_scene.replay,true): return
	if not await tap(game.world_map.sign_button,true): return
	if not expect(is_instance_valid(game.future_overlay) and game.overlay_kind=="sign","Marker missed"): return
	if listing: await snap(gallery+"3")
	if dim == Vector2i(360,800) and language == "ru": await snap("03-warning")
	var choice = game.future_overlay.find_child("SignChoice_protect",true,false)
	if not await tap(choice,true): return
	if not expect(game.session.queued.size()==1 and game.session.queued[0].choice=="protect","Warning choice missed"): return
	if dim == Vector2i(374,873):
		await tap(game.world_map.sign_button,true)
		var overlay = game.future_overlay
		for fold_size in [Vector2i(740,824),Vector2i(824,740),dim]:
			root.size = fold_size
			await frames(5)
			expect(game.future_overlay == overlay and overlay.get_global_rect().size == game.size,"Fold rebuilt or clipped the open decision")
			expect(game.session.state.turn == warning_turn and game.session.queued.size()==1,"Fold executed or dropped the order")
		game.close_future()
	game.open_utility("journey")
	await frames()
	if not await tap(game.future_overlay.find_child("OpenAllTools",true,false),true): return
	game.open_utility("country")
	await frames()
	if not await tap(named(game.future_overlay,"Бюджет и торговля"),true): return
	if not expect(game.current_tab==1 and game.inspector.is_visible_in_tree(),"Budget failed to open"): return
	if not await tap(game.next_button): return
	if not expect(game.session.state.turn==warning_turn+1 and game.session.state.report.command_spending==14,"Order lost or executed twice"): return
	if not await tap(game.next_button): return
	if not expect(game.session.state.turn==warning_turn+2 and game.session.state.report.has("sign_result"),"Outcome missing"): return
	game.session.tutorial_enabled=false
	game.render()
	await frames()
	if dim == Vector2i(768,1024) and language == "ru": await snap("04-tablet")
	if dim == Vector2i(1280,800) and language == "en": await snap("05-tablet-wide")
	if listing:
		game.open_utility("sign")
		await frames()
		expect(game.overlay_kind == "sign" and game.world_map.sign_info.stage == "result","Missing harvest outcome")
		await snap(gallery+"4")
		if not await tap(named(game.future_overlay,"Закрыть")): return
	game.show_epilogue()
	await frames()
	if not await tap(named(game.future_overlay,"Вернуться в страну")): return
	expect(game.session.state.turn==warning_turn+2 and not is_instance_valid(game.future_overlay),"Epilogue changed the campaign")
	cases += 1

func reset_fixture():
	if is_instance_valid(game): game.free()
	for suffix in ["",".bak",".settings.cfg"]:
		if FileAccess.file_exists(save_path+suffix): DirAccess.remove_absolute(save_path+suffix)

func run():
	for language in ["ru","en"]:
		for profile in PROFILES:
			for dim in [profile,Vector2i(profile.y,profile.x)]:
				await flow(dim,language)
				reset_fixture()
	# Physical pixels at high density, insets on opposing edges.
	await flow(Vector2i(360,640),"ru",3.0,Vector4i(0,72,0,60))
	reset_fixture()
	await flow(Vector2i(800,360),"en",2.0,Vector4i(62,0,24,32))
	reset_fixture()
	for language in ["ru","en"]:
		await flow(Vector2i(360,640),language,3.0,Vector4i.ZERO,"phone")
		reset_fixture()
		await flow(Vector2i(1088,612),language,2.0,Vector4i.ZERO,"tablet7")
		reset_fixture()
		await flow(Vector2i(1280,720),language,1.5,Vector4i.ZERO,"tablet10")
		reset_fixture()
	print("MOBILE_LAYOUT_TESTS: %d profiles, %d completed cases, %d clicks, %d failures" % [PROFILES.size(),cases,clicks,failures])
	quit(1 if failures else 0)
