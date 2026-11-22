extends SceneTree

var game
var failures = 0
var clicks = 0
var save_path = "res://.local/sign-map-%d.json" % Time.get_ticks_usec()
var capture = "--sign-screenshots" in OS.get_cmdline_user_args()

func _initialize(): call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func frames(count = 6):
	for i in count: await process_frame

func tap(control: Control):
	var at = control.get_global_rect().get_center()
	for down in [true,false]:
		var event = InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	clicks += 1
	await frames()

func snap(id: String):
	await frames()
	if game.food_scene.is_visible_in_tree() and game.food_scene.time < game.food_scene.LENGTH:
		await tap(game.food_scene.replay)
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.local/v30-"+id+".png")
	var screen = Rect2(Vector2.ZERO,game.size).grow(1)
	check(screen.encloses(game.next_button.get_global_rect()),"End turn outside the window")
	var marker = game.world_map.sign_button
	check(marker.is_visible_in_tree() and marker.size.y >= 44 and screen.encloses(marker.get_global_rect()),"Sign is hidden or too small")
	for pin in game.world_map.map_buttons:
		check(not marker.get_rect().intersects(pin.get_rect()),"Sign covers a region button in "+id)

func run():
	root.size = Vector2i(320,740)
	var saved = GameSession.new(42)
	saved.save_path = save_path
	saved.queue_command(Catalog.market_road_order(true))
	saved.advance()
	check(saved.save_game().is_empty(),"Fixture save failed")
	var prefs = ConfigFile.new()
	prefs.set_value("course","offered",true)
	prefs.set_value("start","language","ru")
	prefs.set_value("start","intro_mode",2)
	prefs.save(GameText.settings_path(save_path))
	game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = save_path
	root.add_child(game)
	await frames()
	await tap(game.title_screen.resume_button)
	await snap("ru-river")
	var marker = game.world_map.sign_button
	await tap(marker)
	if not is_instance_valid(game.future_overlay):
		check(false,"Map sign missed the tap")
		quit(1)
		return
	await snap("ru-options")
	var sale = game.future_overlay.find_child("SignChoice_sell",true,false)
	check(sale.text.contains("+16") and sale.size.y >= 44,"Trade terms or touch target missing")
	await tap(sale)
	check(game.session.queued.size() == 1 and game.session.queued[0].choice == "sell" and marker.text.begins_with("✓"),"Map lost the sale order")
	await tap(marker)
	root.size = Vector2i(740,360)
	await snap("ru-landscape")
	root.size = Vector2i(1100,800)
	await snap("ru-open")
	root.size = Vector2i(320,740)
	await frames()
	check(is_instance_valid(game.future_overlay) and game.overlay_kind == "sign","Fold closed the choices")
	var protect = game.future_overlay.find_child("SignChoice_protect",true,false)
	await tap(protect)
	check(game.session.queued.size() == 1 and game.session.queued[0].choice == "protect","Changing the plan left a sale queued")
	game.save_game()
	game.load_game()
	await frames()
	marker = game.world_map.sign_button
	check(marker.text.begins_with("✓") and game.session.state.sign.choice == "","Continue lost or executed the plan")
	await tap(game.next_button)
	if game.food_scene.time < game.food_scene.LENGTH: await tap(game.food_scene.replay)
	check(game.session.state.turn == 2 and marker.text.contains("Пришла засуха") and game.session.state.report.command_spending == 14,"Irrigation did not reach the river")
	await tap(game.next_button)
	if game.food_scene.time < game.food_scene.LENGTH: await tap(game.food_scene.replay)
	check(game.session.state.turn == 3 and marker.text.contains("Полив сработал"),"Missing harvest feedback")
	await tap(marker)
	check(game.future_overlay.find_children("*","Label",true,false).any(func(l): return l.text.contains(str(game.session.state.regions[0].last_output.food))),"Map outcome disagrees with the field")
	game.close_future()
	game.open_utility("menu")
	await frames()
	await tap(game.future_overlay.find_child("MenuTab_1",true,false))
	game.future_overlay.find_child("Language",true,false).item_selected.emit(1)
	game.close_future()
	await frames()
	check(marker.text.contains("Irrigation worked"),"Map did not switch language")
	await tap(marker)
	await snap("en-result")
	game.close_future()
	var grid = GameSession.new(1)
	grid.advance()
	game.session.state = grid.state
	game.session.tutorial_enabled = false
	game.narrow_page = 0
	game.render()
	await frames()
	await tap(marker)
	check(marker.text.contains("Lights flickering") and is_instance_valid(game.future_overlay.find_child("SignChoice_stock",true,false)),"Hidden goals lost the grid decision")
	await tap(game.future_overlay.find_child("SignChoice_stock",true,false))
	await tap(game.next_button)
	await tap(game.next_button)
	await snap("en-grid")
	game.free()
	for suffix in ["",".bak",".settings.cfg"]:
		if FileAccess.file_exists(save_path+suffix): DirAccess.remove_absolute(save_path+suffix)
	print("SIGN_MAP_TESTS: %d clicks, %d failures" % [clicks,failures])
	quit(1 if failures else 0)
