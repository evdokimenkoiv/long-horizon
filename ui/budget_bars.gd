extends Control
var report: Dictionary = {}

func _ready() -> void:
	custom_minimum_size.y = 164
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if report.is_empty(): return
	var rows = [
		["Налоги и лицензия" if report.has("license_income") else "Доходы: налоги",int(report.taxes)+report.get("license_income",0),Color("21846b")],
		["Текущие расходы",int(report.upkeep+report.support+report.interest),Color("358dc0")],
		["Разовые решения",int(report.command_spending),Color("8a65ba")],
		["Займы — не доход",int(report.manual_borrowed+report.borrowed),Color("c48225")]]
	var ceiling = 1
	for row in rows: ceiling = maxi(ceiling,row[1])
	var font = get_theme_default_font()
	for i in range(rows.size()):
		var row = rows[i]
		var y = i*40.0
		draw_string(font,Vector2(0,y+15),tr(row[0]),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("214155"))
		draw_string(font,Vector2(size.x-45,y+15),str(row[1]),HORIZONTAL_ALIGNMENT_RIGHT,45,14,Color("214155"))
		draw_rect(Rect2(0,y+23,size.x,7),Color("e2eaee"))
		draw_rect(Rect2(0,y+23,size.x*float(row[1])/ceiling,7),row[2])
