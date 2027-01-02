extends SceneTree
## Сквозной тест: godot --path . -s res://Scripts/tests/autotest.gd -- [папка_скриншотов]

var fails := 0
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1

func wait(n: int) -> void:
	for i in n:
		await process_frame

func seconds(s: float) -> void:
	await create_timer(s).timeout

func shot(name: String) -> void:
	if shots == "":
		return
	RenderingServer.render_loop_enabled = true
	await wait(5)
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, name])
	RenderingServer.render_loop_enabled = false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		shots = args[0]
	_run.call_deferred()

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func pad(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)

func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)

func _run() -> void:
	var game := root.get_node("Game")
	DirAccess.remove_absolute("user://save.json")
	var main: Node = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(main)
	await seconds(3.0)
	check(main.menus != null and main.menus.kind == "main", "главное меню открыто")
	check(main.hud.size.x >= 1280.0 and main.menus.box.size.y >= 720.0, "интерфейс на весь экран: %s" % main.hud.size)
	await shot("01_menu")
	await main.start_game(true)
	await seconds(3.0)
	var p = main.player
	check(main.in_game and main.playing(), "новая игра запущена")
	check(main.director.records.size() > 100, "мир населён: %d" % main.director.records.size())
	check(main.director.active.size() > 0, "рядом активные NPC: %d" % main.director.active.size())
	check(p.is_on_floor(), "игрок стоит на земле, y=%.1f" % p.global_position.y)
	await shot("02_start")

	var a: Vector3 = p.global_position
	key(KEY_W, true)
	await seconds(1.5)
	key(KEY_W, false)
	check(p.global_position.distance_to(a) > 2.0, "W двигает игрока: %.1f м" % p.global_position.distance_to(a))
	a = p.global_position
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await seconds(1.5)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	check(p.global_position.distance_to(a) > 2.0, "левый стик двигает игрока: %.1f м" % p.global_position.distance_to(a))

	var w = p.weapons
	check(w.id == "pistol", "в руках пистолет")
	var before: int = w.in_mag()
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seconds(0.3)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seconds(0.3)
	check(w.in_mag() == before - 1, "R2 стреляет: %d -> %d" % [before, w.in_mag()])
	var res: int = w.reserve()
	key(KEY_R, true)
	await seconds(0.7)
	key(KEY_R, false)
	await shot("03_reload")
	await seconds(1.5)
	check(w.in_mag() == 12 and w.reserve() == res - 1, "перезарядка: %d / %d" % [w.in_mag(), w.reserve()])
	pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await wait(2)
	pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	await seconds(0.8)
	check(w.id == "machete", "R1 меняет оружие: " + w.id)

	for id in ["pistol", "smg", "rifle", "shotgun", "dmr", "sniper", "machete"]:
		if not game.state.weapons.has(id):
			game.state.weapons.append(id)
		var ammo: String = w.DATA[id].ammo
		if ammo != "":
			game.state.reserve[ammo] = 90
		w.equip(id)
		await seconds(0.8)
		if ammo != "":
			game.state.mags[id] = 1
			w.reload()
			await seconds(w.data.reload * (w.data.mag if id == "shotgun" else 1) + 1.0)
			check(w.in_mag() == w.data.mag, "перезарядка %s: %d" % [id, w.in_mag()])
		await shot("w_" + id)

	pad(JOY_BUTTON_START, true)
	await wait(3)
	pad(JOY_BUTTON_START, false)
	check(main.menus.kind == "pause" and paused, "Options открывает паузу")
	await shot("04_pause")
	key(KEY_ESCAPE, true)
	await wait(3)
	key(KEY_ESCAPE, false)
	check(main.menus.kind == "" and not paused, "Esc закрывает паузу")
	main.menus.world_map()
	await shot("05_map")
	main.menus.inventory()
	await shot("06_inventory")
	main.menus.settings("pause")
	await shot("07_settings")
	main.menus.close()

	# задания и диалог
	var t: Dictionary = main.director.find("tamara")
	p.global_position = t.pos + Vector3(0, 0.3, 2.2)
	p.yaw = 0.0
	p.pitch = -0.05
	p.reset_physics_interpolation()
	w.equip("rifle")
	await seconds(2.0)
	await shot("08_village")
	check(main.prompt.begins_with("Говорить"), "подсказка у NPC: " + main.prompt)
	key(KEY_E, true)
	await wait(3)
	key(KEY_E, false)
	check(main.menus.kind == "dialog", "диалог открыт")
	await shot("09_dialog")
	main.menus.close()
	main.quests.advance()
	check(main.quests.current().id == "saw", "сюжет идёт дальше")

	# транспорт
	var car = main.director.vehicles[0]
	main.enter_vehicle(car)
	var from: Vector3 = car.global_position
	key(KEY_W, true)
	await seconds(2.5)
	await shot("10_drive")
	key(KEY_W, false)
	check(car.global_position.distance_to(from) > 4.0, "машина едет: %.1f м" % car.global_position.distance_to(from))
	main.leave_vehicle()

	# бой на аванпосту
	var saw: Dictionary = game.place("saw")
	p.global_position = main.world.ground(saw.x + 16.0, saw.z + 22.0) + Vector3(0, 0.5, 0)
	p.yaw = atan2(16.0, 22.0)
	p.pitch = -0.03
	p.reset_physics_interpolation()
	var fought := false
	for i in 40:
		game.state.hp = 100.0
		await seconds(0.25)
		for n in main.director.active.values():
			if n.state in ["combat", "cover"]:
				fought = true
		if fought:
			break
	check(fought, "враги замечают игрока и вступают в бой")
	await seconds(1.0)
	await shot("11_combat")
	var enemies := 0
	for r in main.director.records:
		if r.place == "saw" and r.faction == "army":
			enemies += 1
	for round in 6:
		for n in main.director.active.values():
			if n.rec.place == "saw" and n.faction == "army":
				n.damage(999.0, n.global_position, p)
		for r in main.director.records:
			if r.place == "saw" and r.faction == "army" and r.alive:
				p.global_position = r.pos_now + Vector3(3, 0.5, 3)
		game.state.hp = 100.0
		await seconds(1.0)
		if game.state.cleared.has("saw"):
			break
	check(game.state.cleared.has("saw"), "аванпост освобождён (%d врагов)" % enemies)
	check(game.state.weapons.has("rifle") and main.quests.current().id == "relay", "награда и следующее задание")

	# виды мира
	for view in [["12_town", "town", 55.0], ["13_base", "north", 60.0], ["14_station", "station", 65.0], ["15_cave", "cave", 24.0], ["16_relay", "relay", 30.0]]:
		var pl: Dictionary = game.place(view[1])
		var off := Vector3(-view[2] if view[1] == "cave" else view[2] * 0.5, 0, view[2] * (0.1 if view[1] == "cave" else 0.85))
		p.global_position = main.world.ground(pl.x + off.x, pl.z + off.z) + Vector3(0, 0.5, 0)
		p.yaw = atan2(off.x, off.z)
		p.pitch = 0.05
		p.reset_physics_interpolation()
		game.state.time = 11.0
		for i in 8:
			game.state.hp = 100.0
			await seconds(0.25)
		await shot(view[0])
	game.state.time = 22.5
	main.world.weather = "rain"
	main.world.rain_now = 1.0
	p.torch.visible = true
	await seconds(1.5)
	await shot("17_night_rain")

	main.autosave()
	var q: int = game.state.quest
	game.new_state()
	check(game.load_game() and game.state.quest == q and game.state.cleared.has("saw"), "сохранение и загрузка")
	await main.start_game(false)
	await seconds(1.0)
	check(main.in_game and main.quests.current().id == "relay", "«Продолжить» восстанавливает игру")

	print("ИТОГ: ошибок %d" % fails)
	quit(1 if fails > 0 else 0)
