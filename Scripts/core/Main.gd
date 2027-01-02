extends Node
## Связывает все системы: меню, игру, взаимодействие, музыку, производительность.

var world: World
var player: Player
var director: Director
var quests: Quests
var fx: Effects
var drops: Drops
var hud: HUD
var menus: Menus
var in_game := false
var prompt := ""
var prompt_action := Callable()
var menu_cam := Camera3D.new()
var overlay: ColorRect
var overlay_label: Label
var dev_t := 0.0
var perf_t := 0.0
var auto_t := 60.0
var dyn_scale := 1.0
var dyn_dist := 1.0
var loading: Label
## Устройства, от которых реально приходил ввод (страховка, если опрос Android ошибётся).
var seen := {"keyboard": false, "mouse": false}
var last_scan := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	add_child(layer)
	loading = Label.new()
	loading.text = "ПЕПЕЛЬНЫЙ КРЯЖ\nЗагрузка долины…"
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_theme_font_size_override("font_size", 36)
	layer.add_child(loading)
	await get_tree().process_frame
	await get_tree().process_frame
	hud = HUD.new()
	hud.main = self
	layer.add_child(hud)
	menus = Menus.new()
	menus.main = self
	layer.add_child(menus)
	_build_overlay(layer)
	_build_session()
	loading.hide()
	menus.main_menu()

func _build_overlay(layer: CanvasLayer) -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0.03, 0.04, 0.05, 0.96)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.hide()
	layer.add_child(overlay)
	overlay_label = Label.new()
	overlay_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 30)
	overlay.add_child(overlay_label)

## Создаёт мир заново (для меню, новой игры и загрузки).
func _build_session() -> void:
	# fx и player — дети world и удаляются вместе с ним
	if world:
		director.free()
		quests.free()
		world.free()
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	hud.build_map(world)
	fx = Effects.new()
	world.add_child(fx)
	player = Player.new()
	player.main = self
	var pos: Array = Game.state.pos
	var sp: Array = pos if pos.size() == 3 else Game.level.spawn
	player.position = Vector3(pos[0], pos[1] + 0.3, pos[2]) if pos.size() == 3 else world.ground(sp[0], sp[1]) + Vector3(0, 0.5, 0)
	world.add_child(player)
	drops = Drops.new()
	world.add_child(drops)
	drops.load_state()
	quests = Quests.new()
	quests.main = self
	add_child(quests)
	director = Director.new()
	director.main = self
	director.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(director)
	var w: String = WeaponSystem.ORDER[int(Game.state.weapon)]
	player.weapons.equip(w)
	if not menu_cam.is_inside_tree():
		add_child(menu_cam)
	menu_cam.far = 600.0
	menu_cam.current = true
	in_game = false
	apply_settings()

func start_game(fresh: bool) -> void:
	loading.text = "Загрузка…"
	loading.show()
	menus.close()
	await get_tree().process_frame
	await get_tree().process_frame
	if fresh:
		Game.new_state()
	else:
		Game.load_game()
	_build_session()
	_prewarm()
	await get_tree().physics_frame
	await get_tree().physics_frame
	director.populate()
	quests.start()
	quests.ensure_targets()
	in_game = true
	player.cam.current = true
	loading.hide()
	refresh_mouse()
	if fresh:
		hud.subtitle(Quests.INTRO)
		Sfx.speak(Quests.INTRO)
		autosave()

## Строит модели и эффекты заранее, за экраном загрузки, чтобы не было рывков в игре.
func _prewarm() -> void:
	for outfit in Humanoid.OUTFITS:
		for part in ["hips", "torso", "head", "arm", "fore", "leg", "shin"]:
			Humanoid._mesh(outfit, part)
	for w in WeaponSystem.ORDER:
		WeaponModels.world_model(w).free()
	var at := player.position + Vector3(0, 1.5, -3)
	fx.puff(at, Color(0.5, 0.05, 0.03))
	fx.puff(at, Color(0.55, 0.47, 0.36))
	fx.tracer(at, at + Vector3(0, 0, -20))
	fx.casing(at, Vector3.RIGHT)

func to_menu() -> void:
	autosave()
	in_game = false
	menu_cam.current = true
	Sfx.stop_loops()
	menus.main_menu()

func playing() -> bool:
	return in_game and not Game.paused_ui and not overlay.visible

func autosave() -> void:
	if not in_game or player.dead:
		return
	var p := player.global_position
	Game.state.pos = [p.x, p.y, p.z]
	Game.save_game()

func refresh_mouse() -> void:
	var want := Input.MOUSE_MODE_CAPTURED if playing() else Input.MOUSE_MODE_VISIBLE
	if playing() and player:
		player.lock_t = 0.25
	Input.mouse_mode = want

func apply_settings() -> void:
	var s: Dictionary = Game.settings
	var vp := get_viewport()
	vp.scaling_3d_scale = clampf(float(s.scale) * dyn_scale, 0.4, 1.0)
	vp.msaa_3d = Viewport.MSAA_2X if int(s.quality) == 2 else Viewport.MSAA_DISABLED
	Engine.max_fps = 60
	if InputMap.has_action("forward"):
		for a in ["forward", "back", "left", "right"]:
			InputMap.action_set_deadzone(a, float(s.dz_left))
	var far := float(s.distance) * dyn_dist
	if player:
		player.cam.far = far * 1.7

func player_died() -> void:
	leave_vehicle()
	var best := Game.place("olhovka")
	for pl in Game.level.places:
		if pl.type == "village" and player.global_position.distance_to(world.ground(pl.x, pl.z)) < player.global_position.distance_to(world.ground(best.x, best.z)):
			best = pl
	var lost := int(Game.state.money) / 10
	menus.dialog("Вы погибли", "Местные вытащили вас и отнесли в деревню. Потеряно денег: %d." % lost, [["Очнуться", func():
		Game.state.money = int(Game.state.money) - lost
		Game.state.hp = Game.max_hp()
		player.global_position = world.ground(best.x, best.z + 6) + Vector3(0, 0.6, 0)
		player.reset_physics_interpolation()
		player.dead = false
		for n in director.active.values():
			n.target = null
			n.detect = 0.0
			if n.state in ["combat", "cover"]:
				n.state = "idle"
		autosave()]])

# ---------- взаимодействие ----------

func take_drop(item: Dictionary) -> void:
	var w: String = item.weapon
	var ammo: String = WeaponSystem.DATA[w].ammo
	Game.state.reserve[ammo] = int(Game.state.reserve.get(ammo, 0)) + int(item.ammo)
	var fresh: bool = not Game.state.weapons.has(w)
	drops.remove(item)
	if fresh:
		acquire(w)
		player.weapons.equip(w)
		Game.state.weapon = WeaponSystem.ORDER.find(w)
	Sfx.play("pickup")

## Добавляет оружие; другое из той же группы остаётся лежать на земле.
func acquire(w: String) -> void:
	if Game.state.weapons.has(w):
		return
	var swapped := false
	for old in Game.state.weapons.duplicate():
		if WeaponSystem.GROUPS.get(old, "?") == WeaponSystem.GROUPS.get(w, "-"):
			Game.state.weapons.erase(old)
			var at := player.global_position - player.global_basis.z * 0.2 + Basis(Vector3.UP, player.yaw) * Vector3(0.7, 0, -0.9)
			at.y = maxf(world.height(at.x, at.z), player.global_position.y)
			drops.add(old, at, 0)
			swapped = swapped or player.weapons.id == old
	Game.state.weapons.append(w)
	Game.say("Получено: " + WeaponSystem.DATA[w].name)
	if swapped:
		player.weapons.equip(w)
		Game.state.weapon = WeaponSystem.ORDER.find(w)

func enter_vehicle(v: Vehicle) -> void:
	# водителя высаживают
	v._eject(v.faction == "army")
	player.vehicle = v
	v.driven = true
	v.route = []
	player.shape.disabled = true
	player.yaw = 0.0
	player.pitch = -0.05

func leave_vehicle() -> void:
	var v: Vehicle = player.vehicle
	if v == null:
		return
	v.driven = false
	player.vehicle = null
	var side := v.global_position - v.global_basis.x * 2.4
	side.y = maxf(world.height(side.x, side.z), v.global_position.y) + 0.4
	player.global_position = side
	player.reset_physics_interpolation()
	player.shape.disabled = false
	player.velocity = Vector3.ZERO
	player.yaw = v.rotation.y

func _find_interaction() -> void:
	prompt = ""
	prompt_action = Callable()
	if player.dead:
		return
	if player.vehicle:
		prompt = "Выйти из машины"
		prompt_action = leave_vehicle
		return
	var p := player.global_position
	var q: Dictionary = quests.current()
	if q.get("type") == "use" and p.distance_to(quests.console_pos(q.place)) < 5.0:
		prompt = "Включить пульт"
		prompt_action = quests.use_console
		return
	var item := drops.nearest(p, 2.4)
	if not item.is_empty():
		var d: Dictionary = WeaponSystem.DATA[item.weapon]
		var old := ""
		for w in Game.state.weapons:
			if w != item.weapon and WeaponSystem.GROUPS.get(w, "?") == WeaponSystem.GROUPS[item.weapon]:
				old = WeaponSystem.DATA[w].name
		if Game.state.weapons.has(item.weapon):
			prompt = "Забрать патроны %s (+%d)" % [d.ammo, item.ammo]
		elif old != "":
			prompt = "Сменить %s на %s" % [old, d.name]
		else:
			prompt = "Подобрать: " + d.name
		prompt_action = take_drop.bind(item)
	var best := 3.2
	for n in director.active.values():
		var d: float = p.distance_to(n.global_position)
		if d < best and n.faction in ["civ", "reb"] and (n.state in ["idle", "patrol"] or n.rec.get("essential", false)) and n.state != "dead":
			if item.is_empty() or n.rec.get("essential", false):
				pass
			else:
				continue
			best = d
			var who: String = {"tamara": "Тамарой", "savely": "Савелием", "vera": "Верой", "trader": "торговцем", "ally": "партизаном", "egor": "Егором", "nina": "Ниной", "mila": "Милой", "lev": "Львом"}.get(n.rec.kind, "жителем")
			prompt = "Говорить с " + who
			prompt_action = quests.talk.bind(n)
	if prompt != "":
		return
	for v in director.vehicles:
		if is_instance_valid(v) and not v.wreck and not v.quest and p.distance_to(v.global_position) < 4.2 and absf(v.speed) < 8.0:
			prompt = "Сесть за руль"
			prompt_action = enter_vehicle.bind(v)
			return

func _pickups() -> void:
	var p := player.global_position + Vector3(0, 0.6, 0)
	for item in world.pickups.duplicate():
		item.node.rotate_y(0.05)
		if p.distance_to(item.pos) > 1.7:
			continue
		match item.type:
			"ammo":
				for w in Game.state.weapons:
					var a: String = WeaponSystem.DATA[w].ammo
					if a != "":
						Game.state.reserve[a] = int(Game.state.reserve[a]) + int(WeaponSystem.DATA[w].mag)
				Game.state.grenades = mini(5, int(Game.state.grenades) + (0 if item.id == "drop" else 1))
				Game.say("Подобраны патроны")
			"med":
				Game.state.medkits = int(Game.state.medkits) + 1
				Game.say("Подобрана аптечка")
			"tape":
				Game.state.tapes.append(item.id)
				Game.add_xp(100)
				var lines := {"t1": "Гранин: проба эфира. Раз, два. Меня кто-нибудь слышит?", "t2": "Савелий: тон идёт ровно в полночь. Это не помеха.", "t3": "Пилот: груз похож на взрывчатку. Заказчик из долины.", "t4": "Вера: если он умрёт, кто подаст отбой?", "t5": "Лещ: мачта за деньги. Деревни не моя забота."}
				quests.radio("Кассета", lines[item.id])
				if Game.state.tapes.size() == 5:
					quests.give_weapon("sniper", ".308", 30)
		Sfx.play("pickup")
		item.node.queue_free()
		world.pickups.erase(item)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.physical_keycode >= KEY_A and e.physical_keycode <= KEY_Z:
		seen.keyboard = true
	elif e is InputEventMouse:
		seen.mouse = true
	if hud == null or menus == null or overlay.visible or menus.capturing != "":
		return
	if e.is_action_pressed("menu") or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_B and menus.kind != "" and menus.kind != "main" and menus.kind != "dialog"):
		if menus.kind != "":
			menus.back()
		elif in_game:
			menus.pause()
		get_viewport().set_input_as_handled()
		return
	if not in_game or player.dead:
		return
	for pair in [["inventory", menus.inventory], ["map", menus.world_map]]:
		if e.is_action_pressed(pair[0]):
			if menus.kind == pair[0]:
				menus.close()
			elif menus.kind == "":
				pair[1].call()
			get_viewport().set_input_as_handled()
			return
	if menus.kind == "":
		if e.is_action_pressed("use") and prompt_action.is_valid():
			prompt_action.call()
			get_viewport().set_input_as_handled()
		elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			refresh_mouse()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# правая кнопка мыши на некоторых телефонах приходит как «назад»
		# на геймпаде «назад» уже обработано самой кнопкой
		if not playing() and menus and not Game.pad_active:
			menus.back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player:
			autosave()

func _check_devices() -> void:
	# с геймпадом опрашивать Android не нужно: этот опрос вызывал подтормаживания
	if Game.pad_id >= 0:
		if overlay.visible:
			overlay.visible = false
			refresh_mouse()
		return
	var d := Devices.scan()
	var raw := d.duplicate()
	if d.is_empty():
		return
	for k in seen:
		# устройство отключили — прежний ввод больше не считается
		if last_scan.get(k, false) and not d[k]:
			seen[k] = false
		d[k] = d[k] or seen[k]
	last_scan = raw
	var ok: bool = d.pad or (d.keyboard and d.mouse)
	if ok == overlay.visible:
		overlay.visible = not ok
		refresh_mouse()
	if not ok:
		var need := PackedStringArray()
		if not d.keyboard: need.append("клавиатуру")
		if not d.mouse: need.append("мышь")
		overlay_label.text = "Подключите %s по Bluetooth или USB\nлибо геймпад PS4 / PS5 / Xbox\n\nИгра приостановлена. Сенсорного управления нет." % " и ".join(need)

func _music(delta: float) -> void:
	if not in_game:
		Sfx.loop("music_menu", 1.0, true)
		return
	Sfx.loop("music_menu", 0.0, true)
	var combat := false
	for n in director.active.values():
		if n.state in ["combat", "cover"] and n.target == player:
			combat = true
	var night := world.night_factor()
	Sfx.loop("music_combat", 1.0 if combat else 0.0, true)
	Sfx.loop("music_world", 0.0 if combat else 0.45, true)
	Sfx.loop("amb_day", 0.7 * (1.0 - night) * (1.0 - world.rain_now))
	Sfx.loop("amb_night", 0.7 * night * (1.0 - world.rain_now))
	Sfx.loop("amb_wind", 0.25 + clampf((player.global_position.y - 15.0) / 40.0, 0.0, 0.7))
	Sfx.loop("amb_rain", world.rain_now)

## Динамически снижает разрешение и дальность, если кадров мало.
func _performance(delta: float) -> void:
	perf_t += delta
	if perf_t < 6.0 or not Game.settings.dynamic:
		return
	perf_t = 0.0
	var fps := Engine.get_frames_per_second()
	if fps < 27 and (dyn_scale > 0.65 or dyn_dist > 0.6):
		dyn_scale = maxf(0.65, dyn_scale - 0.08)
		dyn_dist = maxf(0.6, dyn_dist - 0.1)
		apply_settings()
	elif fps > 57 and (dyn_scale < 1.0 or dyn_dist < 1.0):
		dyn_scale = minf(1.0, dyn_scale + 0.05)
		dyn_dist = minf(1.0, dyn_dist + 0.08)
		apply_settings()

func _process(delta: float) -> void:
	if world == null or menus == null or director == null:
		return
	dev_t -= delta
	if dev_t <= 0.0:
		dev_t = 3.0
		_check_devices()
	_music(delta)
	var paused := in_game and (Game.paused_ui or overlay.visible)
	if get_tree().paused != paused:
		get_tree().paused = paused
	hud.visible = in_game and menus.kind in ["", "dialog"]
	if not in_game:
		var t := Time.get_ticks_msec() * 0.00004
		var c := world.ground(-70, 330)
		menu_cam.global_position = c + Vector3(cos(t) * 75.0, 26.0, sin(t) * 75.0)
		menu_cam.look_at(c + Vector3(0, 4, 0))
		world.update_sky(delta * 0.2, menu_cam.global_position)
		return
	if not playing():
		return
	_performance(delta)
	var cam_pos := player.cam.global_position
	world.update_sky(delta, cam_pos)
	world.update_grass(cam_pos)
	_find_interaction()
	_pickups()
	auto_t -= delta
	if auto_t <= 0.0:
		auto_t = 60.0
		autosave()
