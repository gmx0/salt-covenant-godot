extends Node2D
## One fictional skirmish. All geometry and markings are original vector drawing.

const FIELD := Rect2(24,124,1072,444)
const LIMIT := 104.0
const PERIOD := 14.0
const WARNING := 4.0
const SURGE_RADIUS := 104.0
const WARD_RADIUS := 118.0
const CHANNEL := 3.5
const INK := Color("#0c171e")
const PANEL := Color("#132730")
const LINE := Color("#426370")
const PAPER := Color("#ebdfbd")
const MUTE := Color("#b2c4bf")
const TEAL := Color("#6fd8ce")
const AMBER := Color("#f5ba72")
const HAZARD := Color("#f08f9f")
const RED := Color("#b45c83")
const COLORS := [Color("#f5ba72"),Color("#8fdbe6"),Color("#b6e199")]
const NAMES := ["Shield Line","Sling Band","Cantors"]
const ROLES := ["Tough close range","Long reach, low health","Ward against tides [Q]"]
const STONES := [Vector2(425,250),Vector2(425,447),Vector2(867,346)]
const LABELS := ["01  FIG STONE","02  WELL STONE","03  SUNKEN GATE"]
const PAUSE_BUTTON := Rect2(900,65,102,38)
const RESET_BUTTON := Rect2(1010,65,85,38)
const WARD_BUTTON := Rect2(904,594,192,52)
const UNIT_START := [Vector2(144,254),Vector2(125,348),Vector2(143,439)]
const MOVES := [66.0,83.0,75.0]
const HP := [170.0,92.0,112.0]
const REACH := [62.0,162.0,94.0]
const FORCE := [38.0,30.0,19.0]
const TEXTURE_SEED := 84031

var squads: Array[Dictionary] = []
var foes: Array[Dictionary] = []
var sigils: Array[float] = []
var ground_marks: Array[Vector2] = []
var strikes: Array[Dictionary] = []
var selected := 0
var elapsed := 0.0
var next_surge := PERIOD
var surge_at := Vector2.ZERO
var announced := false
var surge_flash := 0.0
var ward := 0.0
var cooldown := 0.0
var paused := true
var result := ""
var note := ""

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TEXTURE_SEED
	for i in range(235):
		ground_marks.append(Vector2(rng.randf_range(31,1068),rng.randf_range(134,556)))
	reset()

func reset() -> void:
	squads.clear()
	foes.clear()
	strikes.clear()
	sigils.assign([0.0,0.0,0.0])
	for i in range(3):
		squads.append({"pos":UNIT_START[i],"goal":UNIT_START[i],"hp":HP[i],"swing":0.0})
	for i in range(3):
		var hp: float = [105.0,112.0,285.0][i]
		foes.append({"pos":STONES[i]+Vector2(27,0),"hp":hp,"max_hp":hp,"swing":0.0,"site":i})
	selected = 0
	elapsed = 0.0
	next_surge = PERIOD
	announced = false
	surge_at = Vector2.ZERO
	surge_flash = 0.0
	ward = 0.0
	cooldown = 0.0
	paused = true
	result = ""
	note = "Orders accepted while paused. Seal Fig and Well, then the Sunken Gate."
	queue_redraw()

func card(i: int) -> Rect2:
	return Rect2(24+289*i,590,277,64)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1,KEY_2,KEY_3: choose(int(e.physical_keycode-KEY_1))
			KEY_Q: cast_ward()
			KEY_SPACE: toggle_pause()
			KEY_R: reset()
		queue_redraw()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if PAUSE_BUTTON.has_point(e.position): toggle_pause()
			elif RESET_BUTTON.has_point(e.position): reset()
			elif WARD_BUTTON.has_point(e.position): cast_ward()
			elif result.is_empty():
				for i in range(3):
					if card(i).has_point(e.position):
						choose(i)
						break
					if Vector2(squads[i].pos).distance_to(e.position)<25:
						choose(i)
						break
		elif e.button_index == MOUSE_BUTTON_RIGHT and FIELD.has_point(e.position):
			order(e.position)
		queue_redraw()

func choose(i: int) -> void:
	if result.is_empty():
		if squads[i].hp<=0:
			note = NAMES[i]+" is lost."
		else:
			selected = i
			note = NAMES[i]+" selected. Right-click ground to move."

func order(at: Vector2) -> void:
	if not result.is_empty(): return
	if squads[selected].hp<=0:
		note = "Select a living company first."
		return
	squads[selected].goal = at.clamp(FIELD.position+Vector2(18,22),FIELD.end-Vector2(18,22))
	note = NAMES[selected]+" ordered to move."

func toggle_pause() -> void:
	if not result.is_empty(): return
	paused = not paused
	note = "Orders accepted while paused." if paused else "Companies engage on their own. Hold each circle to seal it."

func cast_ward() -> void:
	if not result.is_empty(): return
	if squads[2].hp<=0:
		note = "The Cantors are lost. Ward unavailable."
	elif paused:
		note = "Unpause to cast the tide ward."
	elif cooldown>0:
		note = "The ward is still recovering."
	else:
		ward = 5.0
		cooldown = 12.0
		note = "Ward raised for 5 seconds. Stay near the Cantors."

func _process(delta: float) -> void:
	if not paused and result.is_empty():
		var frame := minf(delta,0.1)
		while frame>0.0001 and result.is_empty():
			var dt := minf(frame,0.025)
			step(dt)
			frame -= dt
	queue_redraw()

func gate_open() -> bool:
	return sigils[0]>=CHANNEL and sigils[1]>=CHANNEL

func living_near(point: Vector2, reach: float) -> int:
	var nearest := -1
	for i in range(squads.size()):
		var d := point.distance_to(squads[i].pos)
		if squads[i].hp>0 and d<=reach:
			nearest = i
			reach = d
	return nearest

func target_near(point: Vector2, reach: float) -> int:
	var nearest := -1
	for i in range(foes.size()):
		if foes[i].hp<=0 or (i==2 and not gate_open()): continue
		var d := point.distance_to(foes[i].pos)
		if d<=reach:
			nearest = i
			reach = d
	return nearest

func warded(at: Vector2) -> bool:
	return ward>0 and squads[2].hp>0 and at.distance_to(squads[2].pos)<=WARD_RADIUS

func step(dt: float) -> void:
	elapsed += dt
	ward = maxf(0,ward-dt)
	cooldown = maxf(0,cooldown-dt)
	surge_flash = maxf(0,surge_flash-dt)
	for impact in strikes:
		impact.left -= dt
	strikes = strikes.filter(func(impact: Dictionary): return impact.left>0)
	for i in range(squads.size()):
		var unit := squads[i]
		if unit.hp<=0: continue
		unit.pos = Vector2(unit.pos).move_toward(unit.goal,MOVES[i]*dt)
		unit.swing = maxf(0,unit.swing-dt)
		var near := target_near(unit.pos,REACH[i])
		if near>=0 and unit.swing<=0:
			foes[near].hp = maxf(0,foes[near].hp-FORCE[i])
			unit.swing = [1.15,1.0,1.25][i]
			strikes.append({"from":unit.pos,"to":foes[near].pos,"left":0.17,"color":COLORS[i]})
	for i in range(foes.size()):
		var enemy := foes[i]
		if enemy.hp<=0 or (i==2 and not gate_open()): continue
		enemy.swing = maxf(0,enemy.swing-dt)
		var near := living_near(enemy.pos,128.0 if i==2 else 73.0)
		if near>=0 and enemy.swing<=0:
			squads[near].hp = maxf(0,squads[near].hp-(24.0 if i==2 else 13.0))
			enemy.swing = 1.25
			strikes.append({"from":enemy.pos,"to":squads[near].pos,"left":0.22,"color":HAZARD})
	if not announced and elapsed>=next_surge-WARNING:
		var nearest := selected
		if squads[nearest].hp<=0: nearest = living_near(STONES[2],2000.0)
		if nearest>=0:
			surge_at = squads[nearest].pos
			announced = true
			note = "Tide marked "+NAMES[nearest]+". Move outside the ring or cast Ward!"
	if announced and elapsed>=next_surge:
		var protected := 0
		var struck := 0
		for u in squads:
			if u.hp<=0 or Vector2(u.pos).distance_to(surge_at)>SURGE_RADIUS: continue
			if warded(u.pos):
				protected += 1
			else:
				u.hp = maxf(0,u.hp-68.0)
				struck += 1
		note = "Tide struck %d. Ward sheltered %d." % [struck,protected] if struck+protected>0 else "The marked tide missed every company."
		announced = false
		surge_flash = 0.7
		next_surge += PERIOD
	for i in range(3):
		if sigils[i]>=CHANNEL or (i==2 and not gate_open()): continue
		if foes[i].hp<=0 and living_near(STONES[i],52.0)>=0:
			sigils[i] = minf(CHANNEL,sigils[i]+dt)
			if sigils[i]>=CHANNEL:
				note = LABELS[i].substr(4)+" sealed."
				if i<2:
					for u in squads:
						if u.hp>0 and Vector2(u.pos).distance_to(STONES[i])<80.0:
							var index := squads.find(u)
							u.hp = minf(HP[index],u.hp+30.0)
		else:
			sigils[i] = maxf(0,sigils[i]-dt*0.65)
	if sigils[2]>=CHANNEL:
		result = "GATE SEALED"
		note = "The giants' voices fall quiet. The shoreline is yours."
	elif living_near(FIELD.get_center(),2000.0)<0:
		result = "COMPANIES LOST"
		note = "No company remains to hold the salt line."
	elif elapsed>=LIMIT:
		result = "THE GATE OPENS"
		note = "The last tide broke the covenant. Return to the opening plan."

func text_at(at: Vector2, value: String, size: int, color: Color = PAPER) -> void:
	draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func center_at(at: Vector2, value: String, size: int, color: Color = PAPER) -> void:
	var w := ThemeDB.fallback_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	text_at(at-Vector2(w/2.0,0.0),value,size,color)

func ring(at: Vector2, radius: float, color: Color, width: float = 1.0) -> void:
	draw_arc(at,radius,0.0,TAU,64,color,width,true)

func tile(area: Rect2, fill: Color, edge: Color = LINE) -> void:
	draw_rect(area,fill)
	draw_rect(area,edge,false,1.5)

func bar(at: Vector2, w: float, fraction: float, color: Color) -> void:
	draw_rect(Rect2(at,Vector2(w,5)),INK)
	draw_rect(Rect2(at,Vector2(w*clampf(fraction,0.0,1.0),5)),color)

func badge(area: Rect2, title: String, active: bool = false) -> void:
	tile(area, Color("#31463f") if active else PANEL, TEAL if active else LINE)
	center_at(area.get_center()+Vector2(0,5),title,14,TEAL if active else PAPER)

func _draw() -> void:
	draw_rect(Rect2(0,0,1120,720),INK)
	text_at(Vector2(24,28),"THE COASTAL CHRONICLES    /    FIELD TABLE 01",13,TEAL)
	text_at(Vector2(22,77),"Salt Covenant",42)
	text_at(Vector2(25,103),"Seal the two stones, then close the gate before the last tide.",17,MUTE)
	var sealed := sigils.count(CHANNEL)
	text_at(Vector2(650,34),"%d / 3 SEALED  |  %03d s LEFT" % [sealed,maxi(0,ceili(LIMIT-elapsed))],17,PAPER)
	var tide_label := "TIDE MARKED  |  %02d s" if announced else "NEXT TIDE IN %02d s"
	text_at(Vector2(650,57),tide_label % maxi(0,ceili(next_surge-elapsed)),14,HAZARD)
	badge(PAUSE_BUTTON,"RUN [SPACE]" if paused else "PAUSE [SPACE]",paused)
	badge(RESET_BUTTON,"RESET [R]")
	tile(FIELD,Color("#354641"))
	draw_colored_polygon(PackedVector2Array([Vector2(930,125),Vector2(956,209),Vector2(921,291),Vector2(961,378),Vector2(929,455),Vector2(964,567),Vector2(1095,567),Vector2(1095,125)]),Color("#21434c"))
	for i in range(8):
		var y := 153+i*55
		draw_polyline(PackedVector2Array([Vector2(974,y),Vector2(1011,y-10),Vector2(1040,y-4),Vector2(1084,y-13)]),Color("#396775"),1.5,true)
	for pos in ground_marks:
		if pos.x<923:
			draw_line(pos,pos+Vector2(3,1),Color(0.50,0.59,0.45,0.24),1.0,true)
	for i in range(3):
		var point: Vector2 = STONES[i]
		draw_dashed_line(Vector2(177,349) if i<2 else STONES[i-1],point,Color(0.78,0.73,0.54,0.28),2.0,8.0)
		if i==2: draw_dashed_line(STONES[0],point,Color(0.78,0.73,0.54,0.28),2.0,8.0)
		var color := TEAL if sigils[i]>=CHANNEL else (AMBER if i!=2 or gate_open() else MUTE)
		draw_circle(point,52,Color(color,0.10))
		ring(point,52,color,1.6)
		ring(point,37,Color(color,0.5))
		for j in range(6):
			var arm := Vector2.from_angle(j*TAU/6.0)
			draw_line(point+arm*39.0,point+arm*50.0,color,2.0,true)
		bar(point+Vector2(-37,-67),74,sigils[i]/CHANNEL,color)
		center_at(point+Vector2(0,-78),LABELS[i],16,color)
		var state := "SEALED" if sigils[i]>=CHANNEL else ("BOUND TO BOTH STONES" if i==2 and not gate_open() else ("GUARD PRESENT" if foes[i].hp>0 else "HOLD THE CIRCLE"))
		center_at(point+Vector2(0,72),state,13,color)
	if (announced or surge_flash>0) and not surge_at.is_zero_approx():
		draw_circle(surge_at,SURGE_RADIUS,Color(HAZARD,0.10+0.26*surge_flash))
		ring(surge_at,SURGE_RADIUS,HAZARD,2.5)
		if announced:
			ring(surge_at,SURGE_RADIUS*clampf((next_surge-elapsed)/WARNING,0.05,1.0),HAZARD,1.5)
			var label_pos := (surge_at+Vector2(0,-SURGE_RADIUS-10)).clamp(Vector2(113,151),Vector2(1000,548))
			center_at(label_pos,"TIDE  %.1f" % maxf(0,next_surge-elapsed),18,HAZARD)
	for i in range(foes.size()):
		var enemy := foes[i]
		var at: Vector2 = enemy.pos
		if enemy.hp<=0:
			draw_line(at-Vector2(6,6),at+Vector2(6,6),LINE,2.0,true)
			draw_line(at-Vector2(6,-6),at+Vector2(6,-6),LINE,2.0,true)
			continue
		var r := 23.0 if i==2 else 13.0
		for j in range(7):
			var a := Vector2.from_angle(j*TAU/7.0+elapsed*0.14)
			draw_line(at+a*r*0.7,at+a*r*1.5,RED,3.0,true)
		draw_circle(at,r,INK)
		ring(at,r,RED,2.0)
		draw_circle(at,3,HAZARD)
		bar(at+Vector2(-20,r+11),40,enemy.hp/enemy.max_hp,HAZARD)
	if ward>0 and squads[2].hp>0:
		draw_circle(squads[2].pos,WARD_RADIUS,Color(TEAL,0.13))
		ring(squads[2].pos,WARD_RADIUS,TEAL,2.0)
	for i in range(squads.size()):
		var unit := squads[i]
		var at: Vector2 = unit.pos
		var color: Color = COLORS[i]
		if unit.hp<=0:
			center_at(at+Vector2(0,4),"×",22,MUTE)
			continue
		if i==selected:
			if at.distance_to(unit.goal)>4:
				draw_dashed_line(at,unit.goal,Color(color,0.7),2,8)
				ring(unit.goal,8,color,2.0)
			ring(at,26,PAPER,2.0)
		for j in range(5):
			var origin := at+Vector2.from_angle(j*TAU/5.0-PI/2)*13
			draw_circle(origin,5.2,INK)
			draw_circle(origin,3.7,color)
		draw_circle(at,9,INK)
		center_at(at+Vector2(0,5),str(i+1),13,color)
		bar(at+Vector2(-18,28),36,unit.hp/HP[i],color)
	for hit in strikes:
		draw_line(hit.from,hit.to,Color(hit.color,clampf(hit.left/0.15,0,1)),2.5,true)
	for i in range(squads.size()):
		var area := card(i)
		var color: Color = COLORS[i] if squads[i].hp>0 else MUTE
		tile(area,Color("#293b3b") if i==selected else PANEL,color if i==selected else LINE)
		text_at(area.position+Vector2(13,25),"%d  %s" % [i+1,NAMES[i]],19,color)
		text_at(area.position+Vector2(13,47),ROLES[i] if squads[i].hp>0 else "LOST",13,MUTE)
		bar(area.position+Vector2(176,37),86,squads[i].hp/HP[i],color)
		text_at(area.position+Vector2(210,24),str(ceili(squads[i].hp)),13,color)
	badge(WARD_BUTTON,"WARD ACTIVE" if ward>0 else ("WARD IN %d s" % ceili(cooldown) if cooldown>0 else "CAST WARD [Q]"),ward>0)
	text_at(Vector2(25,681),note,18,PAPER)
	text_at(Vector2(25,705),"1–3 or click to select    /    Right-click to move    /    Q ward    /    SPACE pause    /    R restart",13,MUTE)
	if not result.is_empty():
		draw_rect(FIELD,Color(INK,0.76))
		tile(Rect2(275,256,570,171),PANEL,TEAL if result=="GATE SEALED" else HAZARD)
		center_at(Vector2(560,312),result,37,TEAL if result=="GATE SEALED" else HAZARD)
		center_at(Vector2(560,351),note,16)
		center_at(Vector2(560,394),"Press R or click Reset to try again.",15,MUTE)
