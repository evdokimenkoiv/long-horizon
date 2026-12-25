extends SceneTree

var failures = 0

func expect(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,800)
	var path = "res://.local/title-test-%d.json" % Time.get_ticks_usec()
	var game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = path
	root.add_child(game)
	var menu = game.title_screen
	menu.set_process(false)
	expect(not game.playing and menu.progress.is_empty(),"Fresh launch must stop at menu")
	expect(is_instance_valid(menu.film) and menu.skip.visible and not menu.actions.visible,"First launch did not start the film")
	menu._process(3.4)
	menu.layout_screen()
	expect(is_equal_approx(menu.film.time,3.4),"Relayout rewound the film")
	var original_size = root.size
	var same_film = menu.film
	for dim in [Vector2i(320,568),Vector2i(374,873),Vector2i(740,824),Vector2i(824,740),Vector2i(896,414),Vector2i(768,1024),original_size]:
		root.size = dim
		await process_frame
		await process_frame
		await process_frame
		expect(menu.film == same_film and is_equal_approx(menu.film.time,3.4),"Fold restarted the story")
		expect(menu.film.scene_number == 1,"Fold changed the current scene")
		expect(game.get_global_rect().encloses(menu.skip.get_global_rect()),"Skip is outside %s: %s within %s" % [dim,menu.skip.get_global_rect(),game.get_global_rect()])
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(not FileAccess.file_exists(path),"Pausing the title created a save")
	menu.skip.pressed.emit()
	expect(not menu.skip.visible and not game.playing,"Skipping intro started the simulation")
	menu.open_settings()
	menu.seed_field.text = "17"
	menu.intro_choice.select(menu.Intro.INSTANT)
	var saved_prefs = FileAccess.get_file_as_bytes(path+".settings.cfg") if FileAccess.file_exists(path+".settings.cfg") else PackedByteArray()
	menu.replay_button.pressed.emit()
	menu.set_process(false)
	menu._process(2.6)
	expect(is_instance_valid(menu.film) and not menu.settings_sheet.visible and not game.playing,"Preview did not start")
	var cancel_preview = InputEventKey.new()
	cancel_preview.keycode = KEY_ESCAPE
	cancel_preview.pressed = true
	root.push_input(cancel_preview,true)
	await process_frame
	expect(menu.settings_sheet.visible and menu.seed_field.text == "17" and menu.intro_choice.selected == menu.Intro.INSTANT,"Skipping preview lost draft settings")
	menu.replay_button.pressed.emit()
	menu.set_process(false)
	menu._process(7.0)
	expect(menu.settings_sheet.visible and not is_instance_valid(menu.film),"Preview did not return to settings")
	expect(not FileAccess.file_exists(path+".settings.cfg") or FileAccess.get_file_as_bytes(path+".settings.cfg") == saved_prefs,"Preview wrote settings")
	for screen in ["privacy","licenses","transfer"]:
		menu.utility_requested.emit(screen)
		expect(is_instance_valid(game.future_overlay) and game.overlay_kind == screen,"Settings did not open "+screen)
		var cancel = InputEventKey.new()
		cancel.keycode = KEY_ESCAPE
		cancel.pressed = true
		root.push_input(cancel,true)
		await process_frame
		expect(not is_instance_valid(game.future_overlay) and menu.settings_sheet.visible,"Escape dismissed the settings behind "+screen)
	menu.seed_field.text = "abc"
	menu.save_settings()
	expect(menu.settings_sheet.visible and menu.settings_error.visible,"Invalid seed accepted")
	menu.seed_field.text = "17"
	menu.goals_toggle.button_pressed = false
	menu.intro_choice.select(menu.Intro.SHORT)
	menu.save_settings()
	menu.request_new()
	expect(not game.playing and game.island_setup.world_seed == 17,"Opening setup started the simulation or replaced the seed")
	game.island_setup.play_button.pressed.emit()
	expect(game.playing and game.session.state.seed == 17 and not game.session.tutorial_enabled,"New game ignored settings")
	game.session.queue_command({"type":"project","region":0,"project":"roads"})
	var state = game.session.state.duplicate(true)
	var orders = game.session.queued.duplicate(true)
	game.open_title()
	menu = game.title_screen
	expect(menu.progress.seed == 17 and not menu.skip.visible,"Saved game missing from menu")
	var bytes = FileAccess.get_file_as_bytes(path)
	menu.request_new()
	game.island_setup.play_button.pressed.emit()
	expect(game.island_setup.confirm.visible and not game.playing,"New game replaced the existing slot without confirmation")
	game.island_setup.confirm.hide()
	game.island_setup.dismissed.emit()
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(FileAccess.get_file_as_bytes(path) == bytes,"Menu modified the save before a choice")
	menu.resume_game.emit()
	expect(game.playing and game.session.state == state and game.session.queued == orders,"Continue lost progress")
	game.open_title()
	# Cold start with a damaged primary and a valid backup.
	game.free()
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{")
	file.close()
	game = preload("res://ui/main.tscn").instantiate()
	game.session.save_path = path
	root.add_child(game)
	menu = game.title_screen
	expect(menu.progress.seed == 17 and menu.skip.visible and menu.actions.visible and not is_instance_valid(menu.film),"Cold start ignored backup or short intro preference")
	menu._process(1.7)
	expect(not menu.skip.visible and menu.actions.visible,"Short intro did not finish")
	menu.resume_game.emit()
	expect(game.playing and game.session.queued == orders,"Backup failed to restore pending orders")
	game.free()
	# Users who disabled the old animation should still enter the menu immediately.
	var legacy = ConfigFile.new()
	legacy.set_value("start","intro",false)
	legacy.save(path+".settings.cfg")
	for mode in [0,1]:
		game = preload("res://ui/main.tscn").instantiate()
		game.session.save_path = path
		root.add_child(game)
		menu = game.title_screen
		if mode == 0:
			expect(not menu.skip.visible and menu.actions.visible,"Disabled legacy animation was replayed")
			menu.open_settings()
			menu.intro_choice.select(menu.Intro.FILM)
			menu.save_settings()
		else:
			menu._process(6)
			expect(menu.skip.visible and not menu.actions.visible,"Film ended before its last shot")
			menu._process(1.1)
			expect(not menu.skip.visible and menu.actions.visible and not game.playing,"Film did not end at the menu")
		game.free()
	for suffix in ["",".bak",".settings.cfg"]:
		DirAccess.remove_absolute(path+suffix)
	print("TITLE_TESTS: ",failures," failures")
	quit(0 if failures == 0 else 1)
