extends SceneTree

# Reproducible UX audit: identical world, policies varied, no user save accessed.
func _init() -> void:
	var cases = []
	for treasury in [250, 0]:
		for tax in [20, 30]:
			for trade in ["balanced", "exports"]:
				var s = Simulation.create_world(42)
				# Move the difference into the external account to preserve money accounting.
				s.external += s.treasury - treasury
				s.treasury = treasury
				var commands = [
					{"country":0,"turn":0,"type":"tax","value":tax,"command_id":"tax"},
					{"country":0,"turn":0,"type":"trade","value":trade,"command_id":"trade"}]
				var r = Simulation.step(s, commands)
				assert(r.ok)
				var out = r.state
				var row = {"opening_treasury":treasury,"tax":tax,"trade":trade,
					"closing_treasury":out.treasury,"taxes":out.report.taxes,
					"upkeep":out.report.upkeep,"support":out.report.support,
					"borrowed":out.report.borrowed,"wellbeing":out.wellbeing,
					"households":out.households,"firms":out.firms,
					"fuel_imported":out.report.imports.fuel,"fuel_used":out.report.used.fuel,
					"fuel_closing":out.stocks.fuel,"export_units":out.report.exports.materials}
				cases.append(row)
				print(JSON.stringify(row))
	var file = FileAccess.open("res://.local/ux-economy-audit.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(cases, "  "))
	file.close()
	quit()
