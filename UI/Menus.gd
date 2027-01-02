class_name Menus
extends Control
## Главное меню, пауза, настройки, инвентарь, карта, диалоги. Мышь, клавиатура, геймпад.

class PadTest extends Control:
	## Живая проверка геймпада: что именно присылает Android.
	var log: Array = []
	func _input(e: InputEvent) -> void:
		if e is InputEventJoypadButton and e.pressed:
			log.push_front("Кнопка %d" % e.button_index)
		elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.6 and e.axis >= 4:
			if log.is_empty() or log[0] != "Ось %d" % e.axis:
				log.push_front("Ось %d" % e.axis)
		elif e is InputEventMouseButton and e.pressed:
			log.push_front("Щелчок мыши %d (так может отзываться тачпад)" % e.button_index)
		log = log.slice(0, 7)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var pads := Input.get_connected_joypads()
		var title := "Геймпад не найден" if pads.is_empty() else Input.get_joy_name(pads[0])
		draw_string(font, Vector2(0, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.62, 0.2))
		for s in 2:
			var c := Vector2(110 + s * 240, 160)
			draw_arc(c, 90, 0, TAU, 40, Color(1, 1, 1, 0.5), 2)
			draw_arc(c, 90.0 * float(Game.settings.dz_left if s == 0 else Game.settings.dz_right), 0, TAU, 24, Color(1, 0.4, 0.3), 2)
			if not pads.is_empty():
				var v := Vector2(Input.get_joy_axis(pads[0], s * 2), Input.get_joy_axis(pads[0], s * 2 + 1))
				draw_circle(c + v * 90.0, 10, Color(1, 0.62, 0.2))
		for i in 2:
			var v := Input.get_joy_axis(pads[0], 4 + i) if not pads.is_empty() else 0.0
			draw_rect(Rect2(500 + i * 50, 70, 30, 180), Color(1, 1, 1, 0.2))
			draw_rect(Rect2(500 + i * 50, 250 - 180 * clampf(v, 0.0, 1.0), 30, 180 * clampf(v, 0.0, 1.0)), Color(1, 0.62, 0.2))
		for i in log.size():
			draw_string(font, Vector2(640, 80 + i * 28), log[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)

class MapView extends Control:
	var main: Node
	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) / 2
		draw_texture_rect(main.hud.map_tex, Rect2(o, Vector2(s, s)), false)
		var font := ThemeDB.fallback_font
		var label := func(at: Vector2, t: String, col: Color) -> void:
			draw_string_outline(font, at + Vector2(-100, -8), t, HORIZONTAL_ALIGNMENT_CENTER, 200, 13, 4, Color(0, 0, 0, 0.8))
			draw_string(font, at + Vector2(-100, -8), t, HORIZONTAL_ALIGNMENT_CENTER, 200, 13, col)
		for pl in Game.level.places:
			if pl.type == "secret" and main.player.global_position.distance_to(Vector3(pl.x, main.player.global_position.y, pl.z)) > 150.0:
				continue
			var at: Vector2 = o + HUD.uv(Vector3(pl.x, 0, pl.z)) * s
			var col := Color.WHITE
			if pl.type in ["outpost", "base", "station"]:
				col = Color(0.4, 0.95, 0.5) if Game.state.cleared.has(pl.id) else Color(1, 0.4, 0.3)
			draw_circle(at, 4.0, col)
			label.call(at, pl.name, col)
		var goal: Vector3 = main.quests.target_pos()
		if goal != Vector3.INF:
			draw_arc(o + HUD.uv(goal) * s, 11.0, 0, TAU, 24, Color(1, 0.62, 0.2), 3.0)
		var me: Vector2 = o + HUD.uv(main.player.global_position) * s
		var a: float = -main.player.yaw
		draw_colored_polygon(PackedVector2Array([me + Vector2(0, -10).rotated(a), me + Vector2(7, 8).rotated(a), me + Vector2(-7, 8).rotated(a)]), Color(1, 0.62, 0.2))

var main: Node
var kind := ""
var box: Control
var root_theme := Theme.new()
## Действие, для которого сейчас ждём новую кнопку.
var capturing := ""
var can_leave := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	root_theme.default_font_size = 22
	for st in [["normal", Color(0.06, 0.07, 0.08, 0.82), Color(1, 1, 1, 0.12)], ["hover", Color(0.93, 0.45, 0.14, 0.92), Color(1, 0.8, 0.5)],
			["pressed", Color(0.7, 0.32, 0.08), Color(1, 0.8, 0.5)], ["focus", Color(0, 0, 0, 0), Color(1, 0.62, 0.2)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.border_color = st[2]
		sb.set_border_width_all(2)
		sb.border_width_left = 6 if st[0] != "focus" else 2
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 22
		sb.content_margin_right = 22
		sb.content_margin_top = 9
		sb.content_margin_bottom = 9
		root_theme.set_stylebox(st[0], "Button", sb)
	theme = root_theme

func close() -> void:
	capturing = ""
	if box:
		box.queue_free()
		box = null
	kind = ""
	Game.paused_ui = false
	main.refresh_mouse()

func _open(k: String, dim := 0.7) -> VBoxContainer:
	close()
	kind = k
	Game.paused_ui = true
	box = Control.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(box)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.04, dim)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.offset_left = 70
	scroll.offset_top = 40
	scroll.offset_right = -70
	scroll.offset_bottom = -30
	scroll.follow_focus = true
	box.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	main.refresh_mouse()
	return v

func _label(v: Node, t: String, s := 22, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 760
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", col)
	v.add_child(l)
	return l

func _button(v: Node, t: String, action: Callable, focus := false) -> Button:
	var b := Button.new()
	b.text = t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(460, 0)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(func():
		Sfx.play("ui")
		action.call())
	v.add_child(b)
	if focus:
		b.grab_focus.call_deferred()
	return b

func main_menu() -> void:
	var v := _open("main", 0.25)
	_label(v, "ПЕПЕЛЬНЫЙ КРЯЖ", 64, Color(1.0, 0.62, 0.2))
	_label(v, "П О С Л Е Д Н Я Я   П Е Р Е Д А Ч А", 24)
	_label(v, " ", 18)
	if Game.has_save():
		_button(v, "Продолжить игру", func(): main.start_game(false), true)
	_button(v, "Новая игра", func(): main.start_game(true), not Game.has_save())
	_button(v, "Настройки", func(): settings("main"))
	_button(v, "Выход", func(): get_tree().quit())
	_label(v, "Клавиатура и мышь или геймпад PS4 / PS5 / Xbox. Сенсорного управления нет.", 16, Color(0.75, 0.75, 0.72))

func pause() -> void:
	var v := _open("pause")
	_label(v, "ПАУЗА", 44, Color(1.0, 0.62, 0.2))
	_button(v, "Продолжить", close, true)
	_button(v, "Сохранить", func():
		main.autosave()
		close()
		Game.say("Игра сохранена"))
	_button(v, "Настройки", func(): settings("pause"))
	_button(v, "Управление", controls)
	_button(v, "В главное меню", func(): main.to_menu())

func controls() -> void:
	var v := _open("controls", 0.85)
	_label(v, "УПРАВЛЕНИЕ", 36, Color(1.0, 0.62, 0.2))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 40)
	v.add_child(g)
	var rows := [["Действие", "Клавиатура и мышь", "Геймпад"], ["Ходьба", "WASD", "Левый стик"], ["Обзор", "Мышь", "Правый стик"]]
	for a in Game.REBINDABLE:
		rows.append([a[1], Game.key_name(a[0], "key"), Game.key_name(a[0], "pad")])
	rows.append(["Смена оружия", "Колесо, 1–7", ""])
	for row in rows:
		for cell in row:
			var l := Label.new()
			l.text = cell
			l.add_theme_font_size_override("font_size", 18)
			g.add_child(l)
	_button(v, "Назад", pause, true)
	_button(v, "Переназначить кнопки", bindings)
	_button(v, "Проверка геймпада", pad_test)

func bindings() -> void:
	var v := _open("bindings", 0.9)
	_label(v, "ПЕРЕНАЗНАЧЕНИЕ", 36, Color(1.0, 0.62, 0.2))
	_label(v, "Выберите действие, затем нажмите клавишу или кнопку геймпада. Esc отменяет.", 18)
	var first := true
	for a in Game.REBINDABLE:
		var id: String = a[0]
		var b := _button(v, "%s:  %s  /  %s" % [a[1], Game.key_name(id, "key"), Game.key_name(id, "pad")], func(): pass, first)
		b.pressed.connect(func():
			b.text = "%s:  нажмите клавишу или кнопку…" % a[1]
			_wait.call_deferred(id))
		first = false
	_button(v, "Сбросить к стандартным", func():
		Game.settings.binds = {}
		Game.apply_binds()
		Game.save_settings()
		bindings())
	_button(v, "Назад", controls)

func _wait(id: String) -> void:
	get_viewport().gui_release_focus()
	capturing = id

func _input(e: InputEvent) -> void:
	if capturing == "" or not e.is_pressed() or e.is_echo():
		return
	var trigger: bool = e is InputEventJoypadMotion and e.axis >= JOY_AXIS_TRIGGER_LEFT and e.axis_value > 0.6
	if not (e is InputEventKey or e is InputEventJoypadButton or trigger):
		return
	get_viewport().set_input_as_handled()
	var id := capturing
	capturing = ""
	if not (e is InputEventKey and e.physical_keycode == KEY_ESCAPE):
		Game.rebind(id, e)
	bindings()

func pad_test() -> void:
	var v := _open("padtest", 0.92)
	_label(v, "ПРОВЕРКА ГЕЙМПАДА", 32, Color(1.0, 0.62, 0.2))
	var t := PadTest.new()
	t.custom_minimum_size = Vector2(1000, 280)
	v.add_child(t)
	_label(v, "Нажимайте кнопки и двигайте стики. Выход: Esc, Options или «Назад».", 18)
	_button(v, "Назад", controls)

func settings(back: String) -> void:
	var v := _open("settings", 0.85)
	_label(v, "НАСТРОЙКИ", 36, Color(1.0, 0.62, 0.2))
	var s: Dictionary = Game.settings
	var cycle := func(title: String, key: String, values: Array, names: Array) -> void:
		var idx := 0
		for i in values.size():
			if typeof(values[i]) == TYPE_BOOL:
				if values[i] == s[key]: idx = i
			elif absf(float(values[i]) - float(s[key])) < absf(float(values[idx]) - float(s[key])):
				idx = i
		var b := _button(v, "%s:  %s" % [title, names[idx]], func(): pass)
		var state := [idx]
		b.pressed.connect(func():
			state[0] = (state[0] + 1) % values.size()
			s[key] = values[state[0]]
			b.text = "%s:  %s" % [title, names[state[0]]]
			Game.save_settings()
			main.apply_settings())
		if v.get_child_count() == 2:
			b.grab_focus.call_deferred()
	var pct := func(a: Array) -> Array: return a.map(func(x): return "%d%%" % roundi(x * 100))
	var yn := ["выкл", "вкл"]
	cycle.call("Графика", "quality", [0, 1, 2], ["низкая", "средняя", "высокая"])
	var sc := [0.5, 0.65, 0.75, 0.85, 1.0]
	cycle.call("Разрешение 3D", "scale", sc, pct.call(sc))
	cycle.call("Дальность", "distance", [160.0, 260.0, 380.0, 520.0], ["160 м", "260 м", "380 м", "520 м"])
	cycle.call("Авто-подстройка под FPS", "dynamic", [false, true], yn)
	var sn := [0.3, 0.5, 0.75, 1.0, 1.3, 1.7, 2.2, 3.0]
	cycle.call("Чувствительность мыши", "sens", sn, pct.call(sn))
	cycle.call("Чувствительность стика", "pad_sens", sn, pct.call(sn))
	var dz := [0.05, 0.1, 0.15, 0.2, 0.25, 0.35]
	cycle.call("Мёртвая зона левого стика", "dz_left", dz, pct.call(dz))
	cycle.call("Мёртвая зона правого стика", "dz_right", dz, pct.call(dz))
	cycle.call("Инверсия вертикали", "invert", [false, true], yn)
	cycle.call("Подсказки геймпада на экране", "hints", [false, true], yn)
	var vol := [0.0, 0.3, 0.6, 0.9, 1.0]
	cycle.call("Музыка", "music", vol, pct.call(vol))
	cycle.call("Звуки", "sfx", vol, pct.call(vol))
	cycle.call("Голосовая озвучка", "voice", [false, true], yn)
	cycle.call("Счётчик FPS", "fps", [false, true], yn)
	_button(v, "Назад", main_menu if back == "main" else pause)

func inventory() -> void:
	var v := _open("inventory")
	_label(v, "ИНВЕНТАРЬ · Артём Лесков", 36, Color(1.0, 0.62, 0.2))
	var st: Dictionary = Game.state
	_label(v, "Уровень %d · опыт %d · деньги %d\nРепутация %d — %s" % [Game.level_num(), st.xp, st.money, st.rep, Game.rep_title()])
	_label(v, "Аптечки: %d · шкуры: %d · кассеты: %d/5" % [st.medkits, st.skins, st.tapes.size()])
	var first := true
	for w in WeaponSystem.ORDER:
		if st.weapons.has(w):
			var d: Dictionary = WeaponSystem.DATA[w]
			var extra: String = "" if d.mag == 0 else "  ·  %d + %d (%s)" % [int(st.mags.get(w, d.mag)), st.reserve[d.ammo], d.ammo]
			_button(v, d.name + extra, func():
				close()
				main.player.select(w), first)
			first = false
	_label(v, "ДОПОЛНИТЕЛЬНЫЕ ЗАДАНИЯ", 24, Color(1.0, 0.62, 0.2))
	var outposts := ["saw", "quarry", "bridge"].filter(func(x): return st.cleared.has(x)).size()
	var sides := ""
	for id in main.quests.SIDES:
		var s: Dictionary = main.quests.side(id)
		var info: Dictionary = main.quests.SIDES[id]
		sides += "%s: %s\n" % [info.title, "выполнено" if s.state == "done" else ("%d/%d" % [s.count, info.need] if s.state == "active" else "не взято (%s)" % info.name)]
	_label(v, sides + "Голоса долины: %d/5 кассет (награда — снайперская)\nСвободные дороги: %d/3 аванпостов\nШкуры оленей покупает торговец" % [st.tapes.size(), outposts], 19)
	_button(v, "Закрыть", close, first)

func world_map() -> void:
	close()
	kind = "map"
	Game.paused_ui = true
	box = Control.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(box)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.04, 0.88)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.add_child(bg)
	var m := MapView.new()
	m.main = main
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.offset_top = 10
	m.offset_bottom = -10
	box.add_child(m)
	main.refresh_mouse()

func dialog(speaker: String, text: String, options: Array) -> void:
	var v := _open("dialog", 0.55)
	# закрыть по Esc можно, только если есть вариант без последствий
	can_leave = options.any(func(o): return not (o[1] as Callable).is_valid())
	_label(v, speaker, 30, Color(1.0, 0.62, 0.2))
	_label(v, text, 22)
	Sfx.speak(text)
	for i in options.size():
		var action: Callable = options[i][1]
		var b := _button(v, "%d.  %s" % [i + 1, options[i][0]], func():
			close()
			if action.is_valid():
				action.call(), i == 0)
		if i < 9:
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_1 + i
			b.shortcut = Shortcut.new()
			b.shortcut.events = [ev]

## Esc / Options / «назад».
func back() -> void:
	match kind:
		"pause", "inventory", "map": close()
		"controls": pause()
		"bindings", "padtest": controls()
		"dialog":
			if can_leave: close()
		"settings":
			if main.in_game: pause()
			else: main_menu()
