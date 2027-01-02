extends Node
## Глобальное состояние: настройки, сохранения, инвентарь, репутация, клавиши.

signal message(text: String)
signal changed

const SAVE := "user://save.json"
const CFG := "user://settings.cfg"

var settings := {"sens": 1.0, "invert": false, "quality": 1, "scale": 0.85, "distance": 260.0,
	"dynamic": true, "pad_sens": 1.0, "music": 0.6, "sfx": 0.9, "voice": true, "fps": false}
var state := {}
var level := {}
var paused_ui := false
## true, когда последним использовали геймпад (для подсказок на экране).
var pad_active := false

## Геймпады PS4/PS5/Xbox: Godot приводит их к единой раскладке.
const PAD_BUTTONS := {
	"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X, "use": JOY_BUTTON_Y,
	"sprint": JOY_BUTTON_LEFT_STICK, "inspect": JOY_BUTTON_RIGHT_STICK,
	"prev_weapon": JOY_BUTTON_LEFT_SHOULDER, "next_weapon": JOY_BUTTON_RIGHT_SHOULDER,
	"flash": JOY_BUTTON_DPAD_UP, "heal": JOY_BUTTON_DPAD_DOWN, "inventory": JOY_BUTTON_DPAD_RIGHT,
	"map": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START}
const PAD_AXES := {
	"forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"aim": [JOY_AXIS_TRIGGER_LEFT, 1.0], "fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0]}

const ACTIONS := {
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT,
	"jump": KEY_SPACE, "crouch": KEY_CTRL, "use": KEY_E, "flash": KEY_F, "reload": KEY_R,
	"inventory": KEY_TAB, "map": KEY_M, "menu": KEY_ESCAPE, "inspect": KEY_V, "heal": KEY_Q,
	"slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "slot6": KEY_6, "slot7": KEY_7}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in ACTIONS:
		InputMap.add_action(a)
		var e := InputEventKey.new()
		e.physical_keycode = ACTIONS[a]
		InputMap.action_add_event(a, e)
	for pair in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		InputMap.add_action(pair[0])
		var m := InputEventMouseButton.new()
		m.button_index = pair[1]
		InputMap.action_add_event(pair[0], m)
	for a in ["prev_weapon", "next_weapon"]:
		InputMap.add_action(a)
	for a in PAD_BUTTONS:
		var b := InputEventJoypadButton.new()
		b.button_index = PAD_BUTTONS[a]
		b.device = -1
		InputMap.action_add_event(a, b)
	for a in PAD_AXES:
		var ax := InputEventJoypadMotion.new()
		ax.axis = PAD_AXES[a][0]
		ax.axis_value = PAD_AXES[a][1]
		ax.device = -1
		InputMap.action_add_event(a, ax)
		InputMap.action_set_deadzone(a, 0.25)
	var f := FileAccess.open("res://Levels/ashridge.json", FileAccess.READ)
	level = JSON.parse_string(f.get_as_text())
	load_settings()
	new_state()

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		pad_active = true
	elif e is InputEventKey or e is InputEventMouseButton:
		pad_active = false

## Подпись кнопки для подсказок.
func key_name(action: String) -> String:
	var keys := {"use": "E", "reload": "R", "heal": "Q", "map": "M", "menu": "Esc"}
	var pad := {"use": "△ / Y", "reload": "□ / X", "heal": "D-pad ↓", "map": "Share / View", "menu": "Options / Menu"}
	return (pad if pad_active else keys).get(action, action)

func new_state() -> void:
	state = {"quest": 0, "step": 0, "hp": 100.0, "money": 150, "xp": 0, "rep": 0,
		"medkits": 2, "skins": 0, "tapes": [], "cleared": [], "killed": [], "side": {},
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
