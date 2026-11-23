extends SceneTree

func _init() -> void:
	var samples = []
	for strategy in ["baseline", "power", "roads", "school", "repair"]:
		var s = Simulation.create_world(42)
		var snapshots = []
		for turn in range(20):
			var commands = []
			if turn == 0 and strategy != "baseline":
				commands.append({"country":0,"turn":turn,"type":"project","project":strategy,"region":0,"command_id":"project"})
			if not s.event.is_empty():
				commands.append({"country":0,"turn":turn,"type":"event","id":s.event.id,"choice":"wait","command_id":"event:%d" % turn})
			var result = Simulation.step(s, commands)
			assert(result.ok)
			s = result.state
			if turn in [0,3,7,19]:
				snapshots.append({"metrics":Simulation.metrics(s),"energy_ratio":s.report.energy_ratio,"produced":s.report.produced})
		var sample = {"strategy":strategy,"snapshots":snapshots}
		samples.append(sample)
		print(strategy, " ", JSON.stringify(Simulation.metrics(s)))
	var file = FileAccess.open("res://.local/balance-report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(samples, "  "))
	file.close()
	quit()
