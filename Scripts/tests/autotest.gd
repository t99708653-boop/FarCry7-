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

var main: Node
var p: Node
var game: Node

func tap_key(code: Key) -> void:
	key(code, true)
	await wait(4)
	key(code, false)
	await wait(4)

func tap_pad(b: JoyButton) -> void:
	pad(b, true)
	await wait(4)
	pad(b, false)
	await wait(4)

## Нажимает в открытом диалоге вариант, содержащий текст.
func choose(text: String) -> bool:
	if main.menus.box == null:
		print("    нет диалога для: " + text)
		return false
	for b in main.menus.box.find_children("*", "Button", true, false):
		if text in b.text:
			b.pressed.emit()
			await wait(4)
			return true
	print("    нет варианта: " + text)
	return false

func go(at: Vector3, yaw := 0.0) -> void:
	p.global_position = at + Vector3(0, 0.4, 0)
	p.yaw = yaw
	p.pitch = -0.05
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	game.state.hp = 100000.0
	await seconds(1.2)

## Подойти к персонажу задания и заговорить клавишей E.
func speak_to(kind: String) -> bool:
	var r: Dictionary = main.director.find(kind)
	for attempt in 4:
		await go(r.pos_now + Vector3(0, 0, 2.0))
		if main.prompt.begins_with("Говорить"):
			break
	await tap_key(KEY_E)
	return main.menus.kind == "dialog"

func kill(records: Array) -> void:
	for r in records:
		if not r.alive:
			continue
		await go(r.pos_now + Vector3(3, 0, 3))
		for i in 5:
			if main.director.active.has(r.id):
				break
			await seconds(0.5)
		if main.director.active.has(r.id):
			main.director.active[r.id].damage(999999.0, main.director.active[r.id].global_position, p)
		await wait(3)

func clear_place(id: String) -> void:
	await kill(main.director.records.filter(func(r): return r.place == id and r.faction == "army"))

func quest_id() -> String:
	return main.quests.current().get("id", "")

## Препятствия на дорожном полотне (дома, заборы, ящики).
func blocked_road_points() -> Array:
	var out := []
	var space: PhysicsDirectSpaceState3D = main.world.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.0, 2.0)
	for line in main.world.roads:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			for s in int(a.distance_to(b) / 2.0):
				var q: Vector2 = a.lerp(b, s * 2.0 / a.distance_to(b))
				var pq := PhysicsShapeQueryParameters3D.new()
				pq.shape = shape
				pq.transform = Transform3D(Basis(), Vector3(q.x, main.world.road_y(q.x, q.y) + 1.4, q.y))
				pq.collision_mask = 1
				for hit in space.intersect_shape(pq, 4):
					if hit.collider is StaticBody3D and not hit.collider.get_child(0) is CollisionShape3D:
						var end_trim := false
						for pl in game.level.places:
							if pl.type in ["base", "station", "relay", "secret", "cave", "ruins"] and q.distance_to(Vector2(pl.x, pl.z)) < pl.r:
								end_trim = true
						if not end_trim:
							out.append(Vector2i(q))
							break
	return out

func _run() -> void:
	game = root.get_node("Game")
	DirAccess.remove_absolute("user://save.json")
	DirAccess.remove_absolute("user://settings.cfg")
	game.settings.binds = {}
	game.apply_binds()
	main = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(main)
	await seconds(3.0)
	check(main.menus != null and main.menus.kind == "main", "главное меню открыто")
	check(main.hud.size.x >= 1280.0 and main.menus.box.size.y >= 720.0, "интерфейс на весь экран")
	await shot("01_menu")
	await main.start_game(true)
	await seconds(3.0)
	p = main.player
	check(main.in_game and main.playing(), "новая игра запущена")
	check(main.director.records.size() > 180, "мир населён: %d персонажей" % main.director.records.size())
	check(main.director.active.size() > 0 and main.director.active.size() <= 30, "активных NPC: %d" % main.director.active.size())
	check(p.is_on_floor(), "игрок стоит на земле")
	await shot("02_start")

	print("--- клавиатура и мышь")
	var a: Vector3 = p.global_position
	key(KEY_W, true)
	await seconds(1.5)
	key(KEY_W, false)
	check(p.global_position.distance_to(a) > 2.0, "WASD")
	await tap_key(KEY_H)
	await seconds(0.9)
	check(p.weapons.holstered, "H убирает оружие")
	await shot("03_holstered")
	await tap_key(KEY_H)
	await seconds(0.9)
	check(not p.weapons.holstered, "H достаёт оружие")
	var gr: int = game.state.grenades
	p.pitch = 0.2
	await tap_key(KEY_G)
	check(int(game.state.grenades) == gr - 1, "G бросает гранату")
	game.state.hp = 100000.0
	await seconds(3.0)

	print("--- геймпад")
	a = p.global_position
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await seconds(1.2)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	check(p.global_position.distance_to(a) > 2.0, "левый стик")
	var before: int = p.weapons.in_mag()
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seconds(0.3)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seconds(0.3)
	check(p.weapons.in_mag() == before - 1, "R2 — один выстрел из пистолета")
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seconds(0.6)
	check(p.weapons.ads > 0.9, "L2 — прицел")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await tap_pad(JOY_BUTTON_X)
	await seconds(2.2)
	check(p.weapons.in_mag() == 12, "Square — перезарядка")
	var gun: String = p.weapons.id
	await tap_pad(JOY_BUTTON_Y)
	await seconds(0.8)
	check(p.weapons.id != gun, "Triangle — смена оружия")
	await tap_pad(JOY_BUTTON_DPAD_LEFT)
	await seconds(0.9)
	check(p.weapons.holstered, "D-pad влево — убрать оружие")
	await tap_pad(JOY_BUTTON_DPAD_LEFT)
	await seconds(0.9)
	await tap_pad(JOY_BUTTON_B)
	await seconds(0.3)
	check(p.crouching, "Circle — присесть")
	await tap_pad(JOY_BUTTON_B)
	await seconds(0.3)
	check(not p.crouching, "Circle — встать (без двойного срабатывания)")
	var y0: float = p.global_position.y
	var top := y0
	pad(JOY_BUTTON_A, true)
	for i in 12:
		await seconds(0.05)
		top = maxf(top, p.global_position.y)
	pad(JOY_BUTTON_A, false)
	check(top - y0 > 0.3, "Cross — прыжок")
	await seconds(1.0)
	gr = game.state.grenades
	await tap_pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(int(game.state.grenades) == gr - 1, "R1 — граната")
	await seconds(3.0)
	await tap_pad(JOY_BUTTON_LEFT_STICK)
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await seconds(1.0)
	check(Vector2(p.velocity.x, p.velocity.z).length() > 5.5, "L3 — бег")
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await seconds(0.5)
	await tap_pad(JOY_BUTTON_START)
	check(main.menus.kind == "pause", "Options — пауза")
	await tap_pad(JOY_BUTTON_B)
	await seconds(0.3)
	check(main.menus.kind == "" and not p.crouching, "Circle закрывает меню и не срабатывает в игре")
	await tap_pad(JOY_BUTTON_TOUCHPAD)
	check(main.menus.kind == "map", "тачпад — карта (если Android присылает кнопку)")
	await shot("04_map")
	await tap_pad(JOY_BUTTON_TOUCHPAD)
	await tap_pad(JOY_BUTTON_BACK)
	check(main.menus.kind == "map", "Share — запасная кнопка карты")
	main.menus.close()
	await tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check(main.menus.kind == "inventory", "D-pad вправо — инвентарь")
	main.menus.close()
	check(game.key_name("jump", "pad") == "✕" and game.key_name("use", "pad") == "L1", "значки PlayStation")

	print("--- ложные нажатия и подсказки")
	check(not game.is_real_pad_name("Wireless Controller Motion Sensors") and not game.is_real_pad_name("Wireless Controller Touchpad") and game.is_real_pad_name("Wireless Controller"), "датчики и тачпад не считаются геймпадом")
	await tap_pad(JOY_BUTTON_DPAD_UP)
	await tap_pad(JOY_BUTTON_DPAD_UP)
	game.pad_id = 0
	game.apply_binds()
	await tap_pad(JOY_BUTTON_Y)
	if p.weapons.id == "machete":
		await seconds(0.8)
		await tap_pad(JOY_BUTTON_Y)
	await seconds(0.9)
	var mag: int = p.weapons.in_mag()
	var ghost := InputEventJoypadMotion.new()
	ghost.device = 5
	ghost.axis = JOY_AXIS_TRIGGER_RIGHT
	ghost.axis_value = 1.0
	Input.parse_input_event(ghost)
	await seconds(0.4)
	check(p.weapons.in_mag() == mag, "оси чужого устройства не стреляют")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await seconds(0.4)
	click.pressed = false
	Input.parse_input_event(click)
	check(p.weapons.in_mag() == mag and game.pad_active, "щелчок тачпада не стреляет при игре с геймпада")
	game.pad_id = -1
	game.apply_binds()
	var yaw0: float = p.yaw
	await tap_pad(JOY_BUTTON_RIGHT_STICK)
	await wait(4)
	check(p.weapons.anim_name != "inspect" and game.key_name("inspect", "pad") == "—" and p.yaw == yaw0, "R3 больше не запускает осмотр")
	p.weapons.inspect()
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seconds(0.4)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(p.weapons.anim_name != "inspect", "выстрел прерывает осмотр")
	check(main.hud.hint_rows().size() >= 12 and game.pad_active, "подсказки геймпада на экране")
	await shot("03b_hints")
	await tap_key(KEY_SHIFT)
	check(not game.pad_active, "клавиатура возвращает подсказки клавиш и мышь")

	print("--- переназначение")
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	game.rebind("jump", j)
	check(game.key_name("jump", "key") == "J", "клавиша переназначена")
	var sq := InputEventJoypadButton.new()
	sq.button_index = JOY_BUTTON_X
	game.rebind("holster", sq)
	check(game.key_name("holster", "pad") == "□" and game.key_name("reload", "pad") == "D-pad ←", "кнопки меняются местами без конфликта")
	game.load_settings()
	game.apply_binds()
	check(game.key_name("jump", "key") == "J", "раскладка сохраняется")
	main.menus.bindings()
	await shot("05_bindings")
	main.menus.pad_test()
	await shot("06_padtest")
	main.menus.close()
	game.settings.binds = {}
	game.apply_binds()
	game.save_settings()

	print("--- персонажи заданий не убегают")
	var t: Dictionary = main.director.find("tamara")
	await go(t.pos_now + Vector3(0, 0, 3.0))
	var tn = main.director.active.get(t.id)
	check(tn != null, "Тамара рядом")
	var home: Vector3 = tn.global_position
	main.director.noise(p.global_position, 60.0, false)
	main.director.noise(p.global_position, 60.0, true)
	tn.damage(50.0, tn.global_position, p)
	key(KEY_SHIFT, true)
	key(KEY_W, true)
	await seconds(0.25)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	await seconds(2.5)
	check(tn.state != "flee" and tn.global_position.distance_to(home) < 2.5, "после выстрелов и бега Тамара на месте (%s)" % tn.state)
	check(tn.marker.visible, "над ней значок задания")

	print("--- подбор и замена оружия")
	await go(main.world.ground(-40, 370))
	var at: Vector3 = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -1.2)
	main.drops.add("smg", at, 30)
	await seconds(0.6)
	check(main.prompt.begins_with("Сменить"), "подсказка замены: " + main.prompt)
	await shot("07_drop")
	await tap_pad(JOY_BUTTON_LEFT_SHOULDER)
	check(game.state.weapons.has("smg") and not game.state.weapons.has("pistol"), "L1 подбирает, пистолет заменён")
	check(main.drops.items.any(func(i): return i.weapon == "pistol"), "пистолет остался на земле")
	var ammo_before: int = game.state.reserve["4.6"]
	main.drops.add("smg", p.global_position, 30)
	await seconds(0.6)
	for item in main.drops.items:
		if item.weapon == "smg":
			main.take_drop(item)
			break
	check(int(game.state.reserve["4.6"]) == ammo_before + 30, "патроны берутся отдельно")
	var enemy: Dictionary = main.director.records.filter(func(r): return r.faction == "army" and r.alive and r.place.begins_with("post"))[0]
	var n_drops: int = main.drops.items.size()
	await kill([enemy])
	check(main.drops.items.size() == n_drops + 1, "у убитого врага остаётся оружие")

	print("--- дороги, машины, жители")
	var blocked := blocked_road_points()
	check(blocked.size() == 0, "дороги свободны, помех: %d %s" % [blocked.size(), blocked.slice(0, 8)])
	await go(main.world.ground(-40, 370))
	var cars: Array = main.director.vehicles.filter(func(v): return v.route.size() > 1)
	var car_from := cars.map(func(v): return v.global_position)
	var car_path := cars.map(func(v): return 0.0)
	var walkers: Array = main.director.records.filter(func(r): return r.has("route"))
	walkers = walkers.filter(func(r): return r.route.size() > 4)
	var walk_len := walkers.map(func(r): return 0.0)
	var walk_last := walkers.map(func(r): return r.pos_now)
	var last := car_from.duplicate()
	for i in 20:
		game.state.hp = 100000.0
		await seconds(4.0)
		for c in cars.size():
			if is_instance_valid(cars[c]):
				car_path[c] += last[c].distance_to(cars[c].global_position)
				last[c] = cars[c].global_position
		for w in walkers.size():
			walk_len[w] += walk_last[w].distance_to(walkers[w].pos_now)
			walk_last[w] = walkers[w].pos_now
	Engine.time_scale = 1.0
	var good := 0
	for c in cars.size():
		if car_path[c] > 150.0:
			good += 1
	check(cars.size() >= 8 and good >= cars.size() - 2, "машины ездят между поселениями: %d из %d" % [good, cars.size()])
	var moved := 0
	var alive := 0
	for i in walkers.size():
		if walkers[i].alive:
			alive += 1
			if walk_len[i] > 50.0:
				moved += 1
	check(moved >= alive * 0.7, "путники идут по дорогам: %d из %d" % [moved, alive])
	# освобождаем округу: встреча не создаётся, пока рядом уже есть враги
	await go(main.world.ground(-40, 370))
	for r in main.director.records:
		if r.get("temp", false):
			r.alive = false
	for n in main.director.active.values():
		if n.faction == "army":
			n.state = "dead"
	var active_before: int = main.director.records.size()
	check(main.director.encounter() and main.director.records.size() == active_before + 3, "случайная встреча с врагами создаётся")
	for i in 8:
		main.director.encounter()
	var temps: int = main.director.records.filter(func(r): return r.get("temp", false) and r.alive).size()
	check(temps <= 12 + 2, "временные враги ограничены: %d" % temps)

	print("--- весь сюжет")
	check(quest_id() == "tamara", "задание 1")
	check(await speak_to("tamara"), "разговор с Тамарой")
	await shot("08_dialog")
	await choose("Где моя сестра")
	await choose("Займусь")
	check(quest_id() == "saw", "Тамара → Лесопилка")
	await clear_place("saw")
	check(quest_id() == "relay", "Лесопилка → ретранслятор")
	await go(main.quests.console_pos("relay") - Vector3(0, 1.0, -2.0))
	await tap_key(KEY_E)
	check(quest_id() == "savely", "пульт → Савелий")
	check(await speak_to("savely"), "разговор с Савелием")
	await choose("Не доедет")
	check(quest_id() == "convoy", "Савелий → колонна")
	check(is_instance_valid(main.quests.convoy), "грузовик колонны есть")
	main.autosave()
	await main.start_game(false)
	await seconds(1.0)
	p = main.player
	check(quest_id() == "convoy" and is_instance_valid(main.quests.convoy), "после загрузки колонна на месте")
	await go(main.quests.convoy.global_position + Vector3(12, 0, 12))
	main.quests.convoy.damage(99999.0, Vector3.ZERO, p)
	await wait(5)
	check(quest_id() == "north", "колонна → гарнизон")
	await clear_place("north")
	check(quest_id() == "vera", "гарнизон → Вера")
	check(await speak_to("vera"), "разговор с Верой")
	await choose("Ты работаешь")
	await choose("остановить")
	await choose("Достану")
	check(quest_id() == "map", "Вера → карта мин")
	await clear_place("quarry")
	check(quest_id() == "lesch", "Карьер → Лещ")
	await kill([main.director.find("lesch")])
	check(quest_id() == "granin", "Лещ → Гранин")
	await kill([main.director.find("granin")])
	check(quest_id() == "end", "Гранин → последняя передача")
	for ending in [["обнародовать", "voice"], ["взорвать", "silence"]]:
		game.state.quest = 10
		await go(main.quests.console_pos("station") - Vector3(0, 1.0, -2.0))
		await tap_key(KEY_E)
		await shot("09_ending_" + ending[1])
		await choose(ending[0])
		check(game.state.ending == ending[1], "концовка «%s»" % ending[1])
		await choose("Остаться")

	print("--- побочные задания")
	for id in ["egor", "nina", "lev"]:
		check(await speak_to(id), "разговор: " + id)
		await choose("Берусь")
	for i in 5:
		main.quests.on_wolf()
	check(await speak_to("mila"), "разговор: mila")
	await choose("Отдать")
	for i in 10:
		main.quests.on_soldier_down()
	for id in ["egor", "nina", "lev"]:
		var money: int = game.state.money
		await speak_to(id)
		await choose("Завершить")
		check(int(game.state.money) > money, "задание сдано: " + id)

	print("--- торговля и сохранение")
	game.state.money = 5000
	check(await speak_to("trader"), "торговец")
	var g0: int = game.state.grenades
	await choose("Граната")
	check(int(game.state.grenades) == g0 + 1, "покупка гранаты")
	await choose("Дробовик") if not game.state.weapons.has("shotgun") else await choose("Аптечка")
	await choose("Закрыть")
	main.autosave()
	var snapshot := [game.state.weapons.duplicate(), main.drops.items.size(), int(game.state.money)]
	game.new_state()
	await main.start_game(false)
	await seconds(1.0)
	p = main.player
	check(game.state.weapons.size() == snapshot[0].size() and main.drops.items.size() == snapshot[1] and int(game.state.money) == snapshot[2], "сохранены оружие, вещи на земле и деньги")
	check(game.state.sides.size() == 4 or game.state.sides.size() == 3, "сохранены побочные задания")

	print("--- виды")
	for view in [["10_road", Vector2(-55, 270), 0.25], ["11_town", Vector2(92, -45), 0.15], ["12_fuel", Vector2(14, -205), -0.9], ["13_post", Vector2(-60, 300), -0.2], ["14_village", Vector2(-55, 365), 0.35]]:
		game.state.time = 11.0
		main.world.weather = "clear"
		var v: Vector2 = view[1]
		await go(main.world.ground(v.x, v.y), view[2])
		await seconds(2.0)
		await shot(view[0])
	for v in main.director.vehicles:
		if v.route.size() > 1 and v.driver:
			v.global_position = v.route[3]
			await go(v.global_position - v.global_basis.z * 9.0 + v.global_basis.x * 4.0, v.rotation.y + PI + 0.4)
			await shot("15_car")
			var w0: int = main.director.records.size()
			main.enter_vehicle(v)
			check(v.driven and v.driver == null and main.director.records.size() == w0 + 1, "водитель вышел, машину можно взять")
			await seconds(1.0)
			main.leave_vehicle()
			break

	print("ИТОГ: ошибок %d" % fails)
	quit(1 if fails > 0 else 0)
