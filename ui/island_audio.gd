extends Node

const DEFAULTS = {"music":25,"effects":60,"haptics":false}
var prefs = DEFAULTS.duplicate()
var settings_path = "user://start_settings.cfg"
var layers: Array[AudioStreamPlayer] = []
var effects = AudioStreamPlayer.new()
var level = 0
var paused = false
var cues_played = 0
var last_cue = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 3:
		var player = AudioStreamPlayer.new()
		var stream: AudioStreamWAV = load("res://art/audio/island-"+str(i)+".wav").duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.mix_rate*16
		player.stream = stream
		add_child(player)
		layers.append(player)
		if DisplayServer.get_name() != "headless": player.play()
	add_child(effects)
	configure(settings_path)

func configure(path: String) -> void:
	settings_path = path
	var file = ConfigFile.new()
	file.load(path)
	for key in DEFAULTS:
		var value = file.get_value("sound",key,DEFAULTS[key])
		prefs[key] = (value if value is bool else false) if key == "haptics" else (clampi(value,0,100) if value is int else DEFAULTS[key])
	apply_volume()

func set_preference(key: String, value: Variant) -> Error:
	if key not in DEFAULTS: return ERR_INVALID_PARAMETER
	if key == "haptics" and not value is bool: return ERR_INVALID_PARAMETER
	if key != "haptics" and (not value is int or value < 0 or value > 100): return ERR_INVALID_PARAMETER
	var file = ConfigFile.new()
	file.load(settings_path)
	file.set_value("sound",key,value)
	var error = file.save(settings_path)
	if error != OK: return error
	prefs[key] = value
	apply_volume()
	return OK

func apply_volume() -> void:
	for i in layers.size():
		layers[i].volume_linear = float(prefs.music)/100 * (1.0 if i <= level else 0.0)
		layers[i].stream_paused = paused
	effects.volume_linear = float(prefs.effects)/100
	effects.stream_paused = paused

func island(s: Dictionary) -> void:
	level = 2 if s.has("prosperity_turn") else (1 if not Simulation.island_results(s).is_empty() else 0)
	apply_volume()

func play_cue(kind: String) -> void:
	if paused or prefs.effects == 0: return
	if kind not in ["confirm","arrival","power","build","goal","warning"]: return
	effects.stream = load("res://art/audio/"+kind+".wav")
	if DisplayServer.get_name() != "headless": effects.play()
	cues_played += 1; last_cue = kind

func confirm() -> void:
	play_cue("confirm")
	if prefs.haptics and not paused and (OS.has_feature("android") or OS.has_feature("ios")): Input.vibrate_handheld(20,0.3)

func turn(before: Dictionary, after: Dictionary) -> void:
	island(after)
	var r: Dictionary = after.report
	if (not before.has("prosperity_turn") and after.has("prosperity_turn")) or (not before.get("chapter",{}).get("won",false) and after.get("chapter",{}).get("won",false)):
		play_cue("goal")
	elif r.has("contract") and not r.contract.ok: play_cue("warning")
	elif r.map_changes.any(func(c): return c.id.begins_with("completed:")): play_cue("build")
	elif after.regions[1].extra_energy > before.regions[1].extra_energy: play_cue("power")
	elif r.exports.food > 0 or r.exports.materials > 0: play_cue("arrival")
	else: play_cue("confirm")

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		paused = true
		apply_volume()
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		paused = false
		apply_volume()

func _exit_tree() -> void:
	effects.stop()
	effects.stream = null
	for player in layers:
		player.stop()
		player.stream = null
	layers.clear()
