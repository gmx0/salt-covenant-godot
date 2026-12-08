extends SceneTree

var battle
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event,true)

func click(at: Vector2, button: MouseButton) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.global_position = at
		event.pressed = pressed
		root.push_input(event,true)

func advance(seconds: float) -> void:
	for i in range(roundi(seconds/0.025)):
		if not battle.paused and battle.result.is_empty(): battle.step(0.025)

func goto(squad: int, point: Vector2) -> void:
	key(KEY_1+squad)
	click(point,MOUSE_BUTTON_RIGHT)

func group(point: Vector2) -> void:
	goto(0,point+Vector2(14,14))
	goto(1,point+Vector2(-15,-24))
	goto(2,point+Vector2(-20,22))

func run() -> void:
	battle = load("res://main.tscn").instantiate()
	root.add_child(battle)
	battle.set_process(false)
	check(battle.paused and battle.elapsed==0 and not battle.gate_open(),"Starts planning with the gate locked")
	click(battle.card(1).get_center(),MOUSE_BUTTON_LEFT)
	check(battle.selected==1,"Clickable squad card")
	click(Vector2(900,345),MOUSE_BUTTON_RIGHT)
	check(battle.squads[1].goal==Vector2(900,345),"Orders can be placed while paused")
	advance(2.0)
	check(battle.elapsed==0 and battle.squads[1].pos==battle.UNIT_START[1],"Plan freeze preserves clock and position")
	click(battle.PAUSE_BUTTON.get_center(),MOUSE_BUTTON_LEFT)
	advance(13.0)
	check(battle.foes[2].hp==battle.foes[2].max_hp and battle.sigils[2]==0.0,"Gate guardian is protected before both stones seal")
	key(KEY_R)
	group(battle.STONES[0])
	key(KEY_SPACE)
	advance(11.0)
	check(battle.sigils[0]==battle.CHANNEL and battle.announced,"Fig seals and tide gets a real warning")
	var locked: Vector2 = battle.surge_at
	var elapsed: float = battle.elapsed
	key(KEY_SPACE)
	advance(5.0)
	check(battle.elapsed==elapsed and battle.surge_at==locked,"Pausing during warning preserves timer and marked position")
	key(KEY_SPACE)
	click(battle.WARD_BUTTON.get_center(),MOUSE_BUTTON_LEFT)
	check(battle.ward>0.0,"Ward button arms shield around Cantors")
	var hp: float = battle.squads[0].hp
	advance(3.2)
	check(battle.squads[0].hp==hp and "sheltered 3" in battle.note,"Ward protects all three inside the pulse")
	group(battle.STONES[1])
	advance(9.0)
	check(battle.gate_open() and battle.sigils[1]==battle.CHANNEL,"Sealing Fig and Well unlocks the gate")
	group(battle.STONES[2])
	advance(3.2)
	key(KEY_Q)
	advance(2.0)
	check(battle.foes[2].hp<battle.foes[2].max_hp,"Companies engage the now-unbound guardian")
	advance(11.0)
	check(battle.result=="GATE SEALED","Gate victory. Current: "+battle.result+" progress "+str(battle.sigils))
	var won_at: float = battle.elapsed
	advance(20.0)
	check(battle.elapsed==won_at,"Victory pauses the simulation")
	click(battle.RESET_BUTTON.get_center(),MOUSE_BUTTON_LEFT)
	check(battle.paused and battle.surge_at==Vector2.ZERO and battle.cooldown==0.0 and battle.sigils==[0.0,0.0,0.0] and battle.result=="","Restart resets the board")
	key(KEY_SPACE)
	advance(14.2)
	check(battle.squads[0].hp==102.0 and "struck 2" in battle.note,"Ignoring the marked surge causes damage")
	advance(28.0)
	check(battle.squads[0].hp==0.0,"Repeated disregard can lose a squad")
	advance(65.0)
	check(battle.result in ["COMPANIES LOST","THE GATE OPENS"],"An idle player loses")
	key(KEY_R)
	check(battle.paused and battle.squads[0].hp==170.0,"Defeat restarts cleanly")
	if failures==0: print("SALT COVENANT SMOKE PASSED: orders, pause, gate lock, ward, win, damage, defeat, restart")
	quit(1 if failures else 0)
