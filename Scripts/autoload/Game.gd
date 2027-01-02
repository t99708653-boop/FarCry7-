extends Node
## Глобальное состояние: настройки, сохранения, инвентарь, репутация, клавиши.

signal message(text: String)
signal changed

const SAVE := "user://save.json"
const CFG := "user://settings.cfg"

var settings := {"sens": 1.0, "invert": false, "quality": 1, "scale": 0.75, "distance": 160.0,
	"dynamic": true, "pad_sens": 1.0, "dz_left": 0.25, "dz_right": 0.2, "hints": true, "binds": {}, "music": 0.6, "sfx": 0.9, "voice": true, "fps": false}
var state := {}
var level := {}
var paused_ui := false
## true, когда последним использовали геймпад (для подсказок на экране).
var pad_active := false
## Номер настоящего геймпада; -1 — ещё не определён.
var pad_id := -1
## Android показывает датчики движения и тачпад DualShock как отдельные «геймпады».
const FAKE_PADS := ["motion", "sensor", "touchpad", "accelerometer", "gyro", "mouse", "keyboard"]

## Клавиши по умолчанию.
const ACTIONS := {
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT,
	"jump": KEY_SPACE, "grenade": KEY_G, "holster": KEY_H, "crouch": KEY_CTRL, "use": KEY_E, "flash": KEY_F, "reload": KEY_R,
	"inventory": KEY_TAB, "map": KEY_M, "menu": KEY_ESCAPE, "inspect": KEY_V, "heal": KEY_Q,
	"slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "slot6": KEY_6, "slot7": KEY_7}

## Раскладка геймпада по умолчанию (PS4/PS5; Xbox приводится Godot к той же схеме).
const PAD_BUTTONS := {
	"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X, "next_weapon": JOY_BUTTON_Y,
	"use": JOY_BUTTON_LEFT_SHOULDER, "grenade": JOY_BUTTON_RIGHT_SHOULDER,
	"sprint": JOY_BUTTON_LEFT_STICK,
	"flash": JOY_BUTTON_DPAD_UP, "heal": JOY_BUTTON_DPAD_DOWN, "holster": JOY_BUTTON_DPAD_LEFT,
	"inventory": JOY_BUTTON_DPAD_RIGHT, "map": JOY_BUTTON_TOUCHPAD, "menu": JOY_BUTTON_START}
const PAD_AXES := {
	"forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"aim": [JOY_AXIS_TRIGGER_LEFT, 1.0], "fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0]}
## Действия, которые можно переназначить.
const REBINDABLE := [["use", "Взаимодействие"], ["jump", "Прыжок / тормоз"], ["crouch", "Присесть"], ["sprint", "Бег"],
	["reload", "Перезарядка"], ["next_weapon", "Следующее оружие"], ["holster", "Убрать / достать оружие"], ["grenade", "Граната"],
	["fire", "Огонь"], ["aim", "Прицел"], ["inspect", "Осмотр оружия"], ["flash", "Фонарик"], ["heal", "Аптечка"],
	["map", "Карта"], ["inventory", "Инвентарь"], ["menu", "Пауза"]]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in ACTIONS:
		InputMap.add_action(a)
	for a in ["prev_weapon", "next_weapon", "fire", "aim"]:
		InputMap.add_action(a)
	var f := FileAccess.open("res://Levels/ashridge.json", FileAccess.READ)
	level = JSON.parse_string(f.get_as_text())
	load_settings()
	pad_id = _first_pad()
	apply_binds()
	new_state()
	Input.joy_connection_changed.connect(_on_joy_changed)

func is_real_pad_name(pad_name: String) -> bool:
	var n := pad_name.to_lower()
	return not FAKE_PADS.any(func(w): return w in n)

func _first_pad() -> int:
	for d in Input.get_connected_joypads():
		if is_real_pad_name(Input.get_joy_name(d)):
			return d
	return -1

## Стики читаются только с настоящего геймпада.
func pad_axis(axis: JoyAxis) -> float:
	return Input.get_joy_axis(pad_id, axis) if pad_id >= 0 else 0.0

func release_all() -> void:
	for a in InputMap.get_actions():
		Input.action_release(a)

func _on_joy_changed(_device: int, _connected: bool) -> void:
	# отключение посреди нажатия не должно оставлять кнопку «залипшей»
	release_all()
	pad_id = _first_pad()
	if pad_id < 0:
		pad_active = false
	apply_binds()

func _set_pad_active(v: bool) -> void:
	if v == pad_active:
		return
	pad_active = v
	# при игре с геймпада щелчки мыши (тачпад) не должны стрелять
	Input.action_release("fire")
	Input.action_release("aim")
	apply_binds()

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.pressed:
		# кнопки есть только у настоящего геймпада: он и становится основным
		if e.device != pad_id and e.device in Input.get_connected_joypads():
			pad_id = e.device
			apply_binds()
		_set_pad_active(true)
	elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.6 and (pad_id < 0 or e.device == pad_id):
		_set_pad_active(true)
	elif e is InputEventKey and e.pressed:
		_set_pad_active(false)
	elif e is InputEventMouseButton and e.pressed and pad_id < 0:
		_set_pad_active(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()

## Строит карту ввода из раскладки по умолчанию и переназначений игрока.
func apply_binds() -> void:
	var binds: Dictionary = settings.binds
	var device := pad_id if pad_id >= 0 else -1
	for a in InputMap.get_actions():
		if str(a).begins_with("ui_"):
			for e in InputMap.action_get_events(a):
				if e is InputEventJoypadButton or e is InputEventJoypadMotion:
					e.device = device
			continue
		InputMap.action_erase_events(a)
		var key: int = int(binds.get(a + ":key", ACTIONS.get(a, 0)))
		if key != 0:
			var k := InputEventKey.new()
			k.physical_keycode = key
			InputMap.action_add_event(a, k)
		if a in ["fire", "aim"] and not binds.has(a + ":key") and not pad_active:
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT if a == "fire" else MOUSE_BUTTON_RIGHT
			InputMap.action_add_event(a, m)
		var pad: Array = binds.get(a + ":pad", [])
		# Android не всегда передаёт тачпад, поэтому Share тоже открывает карту, пока свободна
		if a == "map" and not binds.values().any(func(v): return v is Array and v.size() > 1 and v[0] == "b" and int(v[1]) == JOY_BUTTON_BACK):
			var share := InputEventJoypadButton.new()
			share.button_index = JOY_BUTTON_BACK
			share.device = device
			InputMap.action_add_event(a, share)
		if pad.is_empty():
			if PAD_BUTTONS.has(a): pad = ["b", PAD_BUTTONS[a]]
			elif PAD_AXES.has(a): pad = ["a", PAD_AXES[a][0], PAD_AXES[a][1]]
		if not pad.is_empty():
			if pad[0] == "b":
				var j := InputEventJoypadButton.new()
				j.button_index = int(pad[1])
				j.device = device
				InputMap.action_add_event(a, j)
			else:
				var ax := InputEventJoypadMotion.new()
				ax.axis = int(pad[1])
				ax.axis_value = float(pad[2])
				ax.device = device
				InputMap.action_add_event(a, ax)
		var stick: bool = a in ["forward", "back", "left", "right"]
		InputMap.action_set_deadzone(a, float(settings.dz_left) if stick else 0.5)

## Назначает клавишу или кнопку; прежний владелец той же кнопки получает старую.
func rebind(action: String, e: InputEvent) -> void:
	var binds: Dictionary = settings.binds.duplicate()
	var slot := ":key" if e is InputEventKey else ":pad"
	var value: Variant
	if e is InputEventKey:
		value = e.physical_keycode
	elif e is InputEventJoypadButton:
		value = ["b", e.button_index]
	else:
		value = ["a", e.axis, signf(e.axis_value)]
	var old: Variant = _bound(action, slot)
	for other in REBINDABLE:
		if other[0] != action and str(_bound(other[0], slot)) == str(value):
			binds[other[0] + slot] = old
	binds[action + slot] = value
	settings.binds = binds
	apply_binds()
	save_settings()

func _bound(action: String, slot: String) -> Variant:
	for e in InputMap.action_get_events(action):
		if slot == ":key" and e is InputEventKey:
			return e.physical_keycode
		if slot == ":pad" and e is InputEventJoypadButton:
			return ["b", e.button_index]
		if slot == ":pad" and e is InputEventJoypadMotion:
			return ["a", e.axis, signf(e.axis_value)]
	return 0 if slot == ":key" else []

func is_xbox() -> bool:
	for d in Input.get_connected_joypads():
		var n := Input.get_joy_name(d).to_lower()
		if "xbox" in n or "x-box" in n or "xinput" in n:
			return true
	return false

## Подпись кнопки с учётом того, чем играют и что переназначено.
func key_name(action: String, force := "") -> String:
	var pad := pad_active if force == "" else force == "pad"
	var v: Variant = _bound(action, ":pad" if pad else ":key")
	if not pad:
		if int(v) == 0:
			return {"fire": "ЛКМ", "aim": "ПКМ", "next_weapon": "колесо"}.get(action, "—")
		return OS.get_keycode_string(int(v))
	if v.is_empty():
		return "—"
	var xb := is_xbox()
	if v[0] == "a":
		return {4: "LT" if xb else "L2", 5: "RT" if xb else "R2"}.get(int(v[1]), "Стик %d" % int(v[1]))
	var ps := ["✕", "○", "□", "△", "Share", "PS", "Options", "L3", "R3", "L1", "R1", "D-pad ↑", "D-pad ↓", "D-pad ←", "D-pad →"]
	var xs := ["A", "B", "X", "Y", "View", "Xbox", "Menu", "LS", "RS", "LB", "RB", "D-pad ↑", "D-pad ↓", "D-pad ←", "D-pad →"]
	var i := int(v[1])
	if i == JOY_BUTTON_TOUCHPAD:
		return "Тачпад"
	return (xs if xb else ps)[i] if i < ps.size() else "Кнопка %d" % i

func new_state() -> void:
	state = {"quest": 0, "step": 0, "hp": 100.0, "money": 150, "xp": 0, "rep": 0,
		"medkits": 2, "skins": 0, "grenades": 3, "drops": [], "sides": {}, "tapes": [], "cleared": [], "killed": [], "side": {},
		"weapons": ["machete", "pistol"], "weapon": 1, "mags": {}, "reserve": {"9mm": 60, "7.62": 0, "12g": 0, ".308": 0, "4.6": 0},
		"pos": [], "time": 9.0, "ending": ""}

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		for k in settings:
			settings[k] = c.get_value("s", k, settings[k])

func save_settings() -> void:
	var c := ConfigFile.new()
	for k in settings:
		c.set_value("s", k, settings[k])
	c.save(CFG)

func has_save() -> bool:
	return FileAccess.file_exists(SAVE)

func save_game() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))

func load_game() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	new_state()
	for k in data:
		state[k] = data[k]
	return true

func say(text: String) -> void:
	message.emit(text)

func level_num() -> int:
	return 1 + int(sqrt(float(state.xp) / 120.0))

func max_hp() -> float:
	return 100.0 + (level_num() - 1) * 10.0

func add_xp(v: int) -> void:
	var before := level_num()
	state.xp = int(state.xp) + v
	if level_num() > before:
		say("Новый уровень %d: больше здоровья, быстрее перезарядка" % level_num())
		state.hp = max_hp()
	changed.emit()

func add_rep(v: int) -> void:
	state.rep = clampi(int(state.rep) + v, -100, 100)
	say("Репутация %s%d" % ["+" if v > 0 else "", v])

func rep_title() -> String:
	var r := int(state.rep)
	if r < -10: return "Чужак с дурной славой"
	if r < 20: return "Приезжий"
	if r < 50: return "Свой"
	return "Защитник долины"

func place(id: String) -> Dictionary:
	for p in level.places:
		if p.id == id:
			return p
	return {}
