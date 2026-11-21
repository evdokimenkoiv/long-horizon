class_name SoundPanel
extends RefCounted

static func render(game, v: Node) -> void:
	var audio = game.get_node("/root/GameAudio")
	for key in ["music","effects"]:
		var channel = key
		v.add_child(game.label("Музыка острова" if key == "music" else "Звуки решений",18,game.INK,true))
		var row = HBoxContainer.new()
		v.add_child(row)
		for volume in [0,25,60]:
			var value = volume
			var b = game.button({0:"Выкл.",25:"Тихо",60:"Обычно"}[volume],func():
				var error = audio.set_preference(channel,value)
				if error != OK: game.show_text("Звук","Не удалось сохранить настройки."); return
				if channel == "effects": audio.play_cue("confirm")
				game.open_utility("sound"),audio.prefs[key] == volume)
			b.name = "Sound_"+key+"_"+str(volume)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
	var haptics = CheckButton.new()
	haptics.text = "Лёгкая вибрация"
	haptics.button_pressed = audio.prefs.haptics
	haptics.custom_minimum_size.y = 48
	haptics.name = "HapticsToggle"
	v.add_child(haptics)
	haptics.toggled.connect(func(enabled):
		if audio.set_preference("haptics",enabled) != OK: game.show_text("Звук","Не удалось сохранить настройки.")
		elif enabled: audio.confirm())
	v.add_child(game.label("Вибрация — на поддерживаемых телефонах. При сворачивании игры звук приостанавливается.",14,game.MUTED,true))
	v.add_child(game.button("Послушать остров",func(): audio.play_cue("goal")))
