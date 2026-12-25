extends Control
var score = 60

static func assess(s: Dictionary) -> Dictionary:
	# A transparent weakest-link warning, not an extra hidden happiness mechanic.
	var living = int(s.wellbeing)
	var assets = Simulation.average(s,"condition")
	var finance = clampi(100-Simulation.total_debt(s)/3,0,100)
	if s.treasury < 30: finance = mini(finance,35)
	var peace = 25 if s.security.war else (40 if s.security.relations < 35 else 100)
	if s.security.army >= 8 and s.security.discipline < 40: peace = mini(peace,25)
	var values = [living,assets,finance,peace]
	var value = values.min()
	var reason = ["Условия жизни","Дороги и здания","Казна и долг","Безопасность"][values.find(value)]
	return {"score":value,"name":"Всё в порядке" if value >= 70 else ("Нужно внимание" if value >= 40 else "Стране трудно"),"reason":reason}

func _ready() -> void:
	custom_minimum_size = Vector2(60,60)
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c = size/2
	var radius = minf(size.x,size.y)*0.45
	var color = Color("8bd8ad") if score >= 70 else (Color("ffd276") if score >= 40 else Color("f39d87"))
	var ink = Color("244457")
	draw_circle(c,radius,color,true,-1,true)
	for x in [-0.32,0.32]: draw_circle(c+Vector2(x,-0.16)*radius,maxf(1,radius*0.07),ink,true,-1,true)
	if score >= 70: draw_arc(c+Vector2(0,0.05)*radius,radius*0.42,0.15,PI-0.15,20,ink,3,true)
	elif score >= 40: draw_line(c+Vector2(-0.32,0.32)*radius,c+Vector2(0.32,0.32)*radius,ink,3,true)
	else: draw_arc(c+Vector2(0,0.6)*radius,radius*0.35,PI+0.15,TAU-0.15,20,ink,3,true)
