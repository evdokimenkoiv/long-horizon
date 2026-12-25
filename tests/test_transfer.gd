extends SceneTree

var failures = 0
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func _initialize():
	var game = GameSession.new(42)
	game.save_path = "res://.local/transfer-%d.json" % Time.get_ticks_usec()
	game.queue_command(Catalog.market_road_order(true))
	game.advance()
	game.queue_command({"type":"prepare_sign","id":"harvest","choice":"protect"})
	game.tutorial_enabled = false
	var code = game.transfer_code()
	var imported = GameSession.from_transfer(code)
	check(imported != null and imported.state == game.state and imported.queued == game.queued and imported.next_id == game.next_id and not imported.tutorial_enabled,"Transfer lost a pending decision or settings")
	if imported:
		var old = GameSession.new(1)
		old.save_path = game.save_path
		old.save_game()
		imported.save_path = old.save_path
		check(imported.save_game().is_empty() and old.load_game().is_empty() and old.state==game.state,"Transfer did not survive restarting")
		check(old.advance().is_empty() and old.state.report.command_spending == 14,"Transferred decision applied incorrectly")
		var backup = GameSession.new(0)
		backup.save_path = game.save_path+".bak"
		check(backup.load_game().is_empty() and backup.state.seed == 1,"Previous island was not backed up")
	for bad in ["", "LH1-short", "LH1-"+Marshalls.raw_to_base64("{}".to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)), code.repeat(300)]:
		check(GameSession.from_transfer(bad) == null,"Invalid transfer accepted")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(game.save_path+suffix): DirAccess.remove_absolute(game.save_path+suffix)
	print("TRANSFER_TESTS: %d failures" % failures)
	quit(1 if failures else 0)
