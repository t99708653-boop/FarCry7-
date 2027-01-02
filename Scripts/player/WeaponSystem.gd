class_name WeaponSystem
extends Node3D
## Оружие от первого лица: модели рук, анимации по ключевым кадрам, патроны, отдача.

const DATA := {
	"machete": {"name": "Мачете «Жнец»", "dmg": 60.0, "rate": 0.6, "ammo": "", "mag": 0, "reload": 0.0, "auto": false, "spread": 0.0, "kick": 0.0, "sound": "swing", "pellets": 1, "price": 0},
	"pistol": {"name": "Пистолет «Вяз-9»", "dmg": 28.0, "rate": 0.22, "ammo": "9mm", "mag": 12, "reload": 1.6, "auto": false, "spread": 0.012, "kick": 1.0, "sound": "shot_pistol", "pellets": 1, "price": 200},
	"smg": {"name": "Пистолет-пулемёт «Шмель»", "dmg": 19.0, "rate": 0.075, "ammo": "4.6", "mag": 30, "reload": 2.0, "auto": true, "spread": 0.028, "kick": 0.55, "sound": "shot_smg", "pellets": 1, "price": 650},
	"rifle": {"name": "Автомат «Кряж-74»", "dmg": 32.0, "rate": 0.11, "ammo": "7.62", "mag": 30, "reload": 2.4, "auto": true, "spread": 0.018, "kick": 0.85, "sound": "shot_rifle", "pellets": 1, "price": 900},
	"shotgun": {"name": "Дробовик «Медведь»", "dmg": 15.0, "rate": 0.9, "ammo": "12g", "mag": 6, "reload": 0.6, "auto": false, "spread": 0.06, "kick": 2.4, "sound": "shot_shotgun", "pellets": 8, "price": 700},
	"dmr": {"name": "Винтовка «Лесник»", "dmg": 68.0, "rate": 0.4, "ammo": ".308", "mag": 10, "reload": 2.6, "auto": false, "spread": 0.004, "kick": 1.7, "sound": "shot_dmr", "pellets": 1, "price": 1100},
	"sniper": {"name": "Снайперская «Тишина»", "dmg": 150.0, "rate": 1.35, "ammo": ".308", "mag": 5, "reload": 3.0, "auto": false, "spread": 0.0015, "kick": 2.8, "sound": "shot_sniper", "pellets": 1, "price": 1800},
}
const ORDER := ["machete", "pistol", "smg", "rifle", "shotgun", "dmr", "sniper"]
const AMMO_PRICE := {"9mm": [24, 30], "7.62": [30, 70], "12g": [12, 50], ".308": [10, 60], "4.6": [60, 70]}

var player: Player
var id := ""
var data: Dictionary
var model: Dictionary
var rig := Node3D.new()
var mag: Node3D
var slide: Node3D
var left: Node3D
var right: Node3D
var flash: MeshInstance3D
var flash_light: OmniLight3D
var anim := {}
var anim_name := ""
var anim_t := 0.0
var anim_len := 1.0
var cooldown := 0.0
var ads := 0.0
var sway := Vector2.ZERO
var bob := 0.0
var reload_speed := 1.0
var pump_after := false
## Оружие убрано: видны только свободные руки.
var holstered := false
var relaxed := Node3D.new()

const GROUPS := {"pistol": "короткий ствол", "smg": "короткий ствол", "rifle": "основное", "shotgun": "основное", "dmr": "дальнобойное", "sniper": "дальнобойное"}

func _ready() -> void:
	add_child(rig)
	add_child(relaxed)
	for s in [-1.0, 1.0]:
		var h := WeaponSystem.hand(s > 0.0)
		h.position = Vector3(s * 0.27, -0.33, -0.42)
		h.rotation = Vector3(-0.15, s * 0.1, -s * 1.1)
		relaxed.add_child(h)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	relaxed.visible = false
	var fk := MeshKit.new()
	for i in 4:
		fk.box(Vector3.ZERO, Vector3(0.012, 0.16, 0.001), Color(1.0, 0.8, 0.35), Vector3(0, 0, i * PI / 4))
	fk.ball(Vector3.ZERO, Vector3(0.028, 0.028, 0.06), Color(1.0, 0.95, 0.7))
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash = fk.node(fm)
	flash.visible = false
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.75, 0.4)
	flash_light.omni_range = 9.0
	flash_light.visible = false

static func hand(right_side: bool) -> Node3D:
	var k := MeshKit.new()
	var skin := Color(0.74, 0.53, 0.4)
	var glove := Color(0.14, 0.13, 0.11)
	var s := 1.0 if right_side else -1.0
	k.box(Vector3(0, -0.005, 0.005), Vector3(0.06, 0.05, 0.08), glove)
	for i in 4:
		var z := -0.028 + i * 0.019
		k.tube(Vector3(s * 0.025, -0.01, z), Vector3(-s * 0.022, 0.025, z - 0.004), 0.0095, 0.009, skin, 6)
	k.tube(Vector3(s * 0.02, 0.0, 0.035), Vector3(-s * 0.025, 0.03, -0.005), 0.012, 0.01, skin, 6)
	var wrist := Vector3(s * 0.02, -0.035, 0.065)
	var elbow := Vector3(s * 0.17, -0.22, 0.33)
	k.tube(Vector3(0, -0.01, 0.03), wrist, 0.03, 0.032, glove, 10)
	k.tube(wrist, wrist.lerp(elbow, 0.3), 0.03, 0.038, skin, 10)
	k.tube(wrist.lerp(elbow, 0.25), elbow, 0.046, 0.062, Color(0.25, 0.3, 0.2), 10)
	return k.node(MeshKit.material("detail", 0.9))

func equip(new_id: String) -> void:
	if new_id == id:
		if holstered:
			unholster()
		return
	holstered = false
	rig.visible = true
	relaxed.visible = false
	id = new_id
	data = DATA[id]
	for ch in rig.get_children():
		rig.remove_child(ch)
		if ch != flash and ch != flash_light:
			ch.queue_free()
	model = WeaponModels.parts(id)
	rig.add_child(model.body)
	mag = model.mag
	slide = model.slide
	rig.add_child(mag)
	rig.add_child(slide)
	right = WeaponSystem.hand(true)
	left = WeaponSystem.hand(false)
	rig.add_child(right)
	rig.add_child(left)
	rig.add_child(flash)
	rig.add_child(flash_light)
	flash.position = model.muzzle
	flash_light.position = model.muzzle
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if data.mag > 0 and not Game.state.mags.has(id):
		Game.state.mags[id] = data.mag
	mag.visible = id != "shotgun"
	_start("draw", 0.5)
	Sfx.play("draw")

func in_mag() -> int:
	return int(Game.state.mags.get(id, 0))

func reserve() -> int:
	return int(Game.state.reserve.get(data.ammo, 0))

func busy() -> bool:
	return anim_name in ["draw", "reload", "shell", "stow"]

# ---------- анимации ----------

func _anim_data(name: String) -> Dictionary:
	var mp: Vector3 = model.mag_pos
	var fore: Vector3 = model.fore
	var to_mag := mp - fore + Vector3(-0.02, -0.07, 0.02)
	var k: float = data.kick
	var V := Vector3.ZERO
	match name:
		"draw", "stow":
			# у каждого типа оружия своё место: кобура, ремень за плечом, ножны за спиной
			var away_p := Vector3(0.1, -0.42, 0.14)
			var away_r := Vector3(-1.3, 0.1, 0.25)
			if id == "machete":
				away_p = Vector3(0.18, 0.12, 0.32)
				away_r = Vector3(1.9, -0.3, -0.5)
			elif id in ["rifle", "shotgun", "dmr", "sniper"]:
				away_p = Vector3(0.28, -0.22, 0.28)
				away_r = Vector3(0.7, -0.9, -1.3)
			elif id == "smg":
				away_p = Vector3(-0.1, -0.42, 0.1)
				away_r = Vector3(-0.6, 0.7, 0.9)
			if name == "draw":
				return {"p": [[0.0, away_p], [1.0, V]], "r": [[0.0, away_r], [0.75, Vector3(0.06, 0, 0)], [1.0, V]]}
			return {"p": [[0.0, V], [1.0, away_p]], "r": [[0.0, V], [0.3, Vector3(0.12, 0.2, 0.2)], [1.0, away_r]], "snd": [[0.5, "draw"]]}
		"fire":
			var a := {"p": [[0.0, V], [0.12, Vector3(0, 0.008 * k, 0.05 * k)], [1.0, V]], "r": [[0.0, V], [0.12, Vector3(0.07 * k, 0, 0.02 * k)], [1.0, V]]}
			if id in ["pistol", "rifle", "smg", "dmr"]:
				a["s"] = [[0.0, V], [0.2, Vector3(0, 0, 0.05)], [0.7, V]]
			elif id == "shotgun":
				var pump := [[0.35, V], [0.55, Vector3(0, 0, 0.11)], [0.65, Vector3(0, 0, 0.11)], [0.85, V]]
				a["s"] = pump
				a["l"] = pump
				a["snd"] = [[0.45, "rack"]]
			elif id == "sniper":
				var bolt := Vector3(0.08, 0.02, 0.05) - (model.grip as Vector3)
				a["rh"] = [[0.25, V], [0.38, bolt], [0.52, bolt + Vector3(0, 0.03, 0.1)], [0.68, bolt + Vector3(0, 0.03, 0.1)], [0.8, bolt], [0.95, V]]
				a["s"] = [[0.38, V], [0.52, Vector3(0, 0, 0.1)], [0.68, Vector3(0, 0, 0.1)], [0.8, V]]
				a["r"] = [[0.0, V], [0.08, Vector3(0.2, 0, 0.05)], [0.3, Vector3(0.05, 0.05, 0.25)], [0.8, Vector3(0.05, 0.05, 0.25)], [1.0, V]]
				a["snd"] = [[0.45, "rack"]]
			elif id == "machete":
				a = {"p": [[0.0, V], [0.2, Vector3(0.1, 0.14, 0.05)], [0.45, Vector3(-0.32, -0.1, -0.16)], [1.0, V]],
					"r": [[0.0, V], [0.2, Vector3(0.5, -0.5, -0.6)], [0.45, Vector3(-0.9, 0.9, 1.2)], [1.0, V]]}
			return a
		"reload":
			var slide_at := (model.sight as float) * Vector3.UP * 0.5 + Vector3(-0.02, 0, 0.0) - fore
			return {
				"p": [[0.0, V], [0.12, Vector3(-0.03, 0.04, 0.02)], [0.74, Vector3(-0.03, 0.04, 0.02)], [1.0, V]],
				"r": [[0.0, V], [0.12, Vector3(0.22, 0.2, 0.5)], [0.72, Vector3(0.18, 0.15, 0.42)], [0.82, Vector3(0.1, -0.1, -0.15)], [1.0, V]],
				"l": [[0.0, V], [0.16, to_mag], [0.3, to_mag + Vector3(0, -0.2, 0.04)], [0.45, to_mag + Vector3(-0.12, -0.5, 0.2)], [0.6, to_mag + Vector3(0, -0.2, 0.03)], [0.72, to_mag], [0.8, slide_at], [0.87, slide_at + Vector3(0, 0, 0.08)], [1.0, V]],
				"m": [[0.16, V], [0.3, Vector3(0, -0.2, 0.04)], [0.45, Vector3(-0.12, -0.5, 0.2)], [0.6, Vector3(0, -0.2, 0.03)], [0.72, V]],
				"s": [[0.8, V], [0.87, Vector3(0, 0, 0.065)], [0.91, V]],
				"snd": [[0.2, "mag_out"], [0.68, "mag_in"], [0.85, "rack"]]}
		"shell":
			return {
				"r": [[0.0, Vector3(0.15, 0.1, 0.35)], [0.75, Vector3(0.18, 0.12, 0.42)], [1.0, Vector3(0.15, 0.1, 0.35)]],
				"l": [[0.0, V], [0.3, to_mag + Vector3(-0.06, -0.25, 0.12)], [0.65, to_mag], [0.8, to_mag + Vector3(0, 0.04, -0.04)], [1.0, V]],
				"m": [[0.3, Vector3(-0.06, -0.25, 0.12)], [0.65, V], [0.8, Vector3(0, 0.04, -0.04)]],
				"snd": [[0.7, "shell"]]}
		"pump":
			var pump := [[0.1, V], [0.4, Vector3(0, 0, 0.11)], [0.7, V]]
			return {"s": pump, "l": pump, "snd": [[0.3, "rack"]]}
		"inspect":
			return {
				"p": [[0.0, V], [0.2, Vector3(-0.12, 0.05, 0.02)], [0.45, Vector3(-0.12, 0.06, 0.0)], [0.65, Vector3(-0.05, 0.07, -0.02)], [0.85, Vector3(-0.05, 0.06, 0)], [1.0, V]],
				"r": [[0.0, V], [0.2, Vector3(0.15, 1.0, 0.5)], [0.45, Vector3(0.25, 1.15, 0.65)], [0.65, Vector3(0.35, -0.5, -0.9)], [0.85, Vector3(0.4, -0.6, -1.0)], [1.0, V]],
				"s": [[0.5, V], [0.55, Vector3(0, 0, 0.035)], [0.62, Vector3(0, 0, 0.035)], [0.67, V]],
				"snd": [[0.53, "rack"]]}
	return {}

func _start(name: String, length: float) -> void:
	anim_name = name
	anim = _anim_data(name)
	anim_t = 0.0
	anim_len = length

func _sample(channel: String, t: float) -> Vector3:
	if not anim.has(channel):
		return Vector3.ZERO
	var keys: Array = anim[channel]
	if t <= keys[0][0]:
		return keys[0][1] if keys[0][0] == 0.0 else Vector3.ZERO
	for i in keys.size() - 1:
		if t <= keys[i + 1][0]:
			var u: float = (t - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			return (keys[i][1] as Vector3).lerp(keys[i + 1][1], smoothstep(0.0, 1.0, u))
	return keys[-1][1] if keys[-1][0] >= 1.0 else Vector3.ZERO

# ---------- действия ----------

func holster() -> void:
	if holstered or anim_name == "stow":
		return
	mag.visible = id != "shotgun"
	_start("stow", 0.5)

func unholster() -> void:
	holstered = false
	rig.visible = true
	relaxed.visible = false
	_start("draw", 0.5)
	Sfx.play("draw")

func toggle_holster() -> void:
	if holstered:
		unholster()
	else:
		holster()

func try_fire(just: bool) -> void:
	if holstered:
		if just:
			unholster()
		return
	if anim_name == "stow":
		return
	if anim_name == "inspect":
		cancel_inspect()
	if cooldown > 0.0 or anim_name == "draw" or anim_name == "reload":
		return
	if (anim_name == "shell" or anim_name == "pump") and in_mag() <= 0:
		return
	if not data.auto and not just:
		return
	if id == "machete":
		cooldown = data.rate
		_start("fire", data.rate * 0.9)
		Sfx.play("swing")
		player.melee(data.dmg)
		return
	if in_mag() <= 0:
		if just:
			Sfx.play("dry")
			reload()
		return
	Game.state.mags[id] = in_mag() - 1
	cooldown = data.rate
	mag.visible = id != "shotgun"
	_start("fire", maxf(0.14, data.rate * 0.95))
	Sfx.play(data.sound)
	flash.visible = true
	flash.rotation.z = randf() * TAU
	flash_light.visible = true
	get_tree().create_timer(0.05).timeout.connect(func() -> void:
		flash.visible = false
		flash_light.visible = false)
	player.shoot(data, flash.global_position, ads)

func reload() -> void:
	if holstered or data.mag == 0 or busy() or in_mag() >= int(data.mag) or reserve() <= 0:
		return
	if id == "shotgun":
		pump_after = in_mag() == 0
		mag.visible = true
		_start("shell", data.reload / reload_speed)
	else:
		_start("reload", data.reload / reload_speed)

func cancel_inspect() -> void:
	if anim_name == "inspect":
		anim_name = ""
		anim = {}

func inspect() -> void:
	if not holstered and (anim_name == "" or anim_name == "fire"):
		_start("inspect", 3.2)

func _finish() -> void:
	var done := anim_name
	anim_name = ""
	anim = {}
	if done == "stow":
		holstered = true
		rig.visible = false
		relaxed.visible = true
	if done == "reload":
		var need := mini(int(data.mag) - in_mag(), reserve())
		Game.state.mags[id] = in_mag() + need
		Game.state.reserve[data.ammo] = reserve() - need
	elif done == "shell":
		Game.state.mags[id] = in_mag() + 1
		Game.state.reserve[data.ammo] = reserve() - 1
		if in_mag() < int(data.mag) and reserve() > 0 and not Input.is_action_pressed("fire"):
			_start("shell", data.reload / reload_speed)
		else:
			mag.visible = false
			if pump_after:
				_start("pump", 0.45)

func update(delta: float, aiming: bool, move_speed: float, mouse: Vector2) -> void:
	if id == "":
		return
	cooldown -= delta
	if holstered:
		ads = move_toward(ads, 0.0, delta * 6.0)
		bob += delta * move_speed * 1.9
		var swing := minf(move_speed, 7.0) * 0.012
		for i in 2:
			var h: Node3D = relaxed.get_child(i)
			h.position.y = -0.36 + sin(bob * 0.5 + i * PI) * swing + minf(move_speed, 7.0) * 0.008
			h.position.z = -0.42 + cos(bob * 0.5 + i * PI) * swing
		return
	var p := Vector3.ZERO
	var r := Vector3.ZERO
	var l := Vector3.ZERO
	var m := Vector3.ZERO
	var s := Vector3.ZERO
	var rh := Vector3.ZERO
	if anim_name != "":
		var before := anim_t / anim_len
		anim_t += delta
		var t := minf(1.0, anim_t / anim_len)
		for ev in anim.get("snd", []):
			if before < ev[0] and t >= ev[0]:
				Sfx.play(ev[1])
		p = _sample("p", t)
		r = _sample("r", t)
		l = _sample("l", t)
		m = _sample("m", t)
		s = _sample("s", t)
		rh = _sample("rh", t)
		if t >= 1.0:
			_finish()
	if aiming:
		cancel_inspect()
	var want := 1.0 if aiming and not busy() and id != "machete" and anim_name != "inspect" else 0.0
	ads = move_toward(ads, want, delta * 6.0)
	sway = sway.lerp(mouse * 0.00035, minf(1.0, delta * 10.0)).limit_length(0.05)
	bob += delta * move_speed * 1.9
	var amp := minf(move_speed, 7.0) * 0.0035 * (1.0 - ads * 0.85)
	var hip := Vector3(0.16, -0.17, -0.40)
	if id == "machete":
		hip = Vector3(0.22, -0.2, -0.42)
	var aim_pos := Vector3(0, -float(model.sight), -0.30)
	var run := 1.0 if move_speed > 5.0 and anim_name == "" else 0.0
	var base := hip.lerp(aim_pos, ads)
	base += Vector3(cos(bob * 0.5) * amp, -absf(sin(bob * 0.5)) * amp, 0)
	base += Vector3(-sway.x, sway.y, 0) * (1.0 - ads * 0.7)
	base.y += sin(Time.get_ticks_msec() * 0.0017) * 0.0025 * (1.0 - ads)
	rig.position = rig.position.lerp(base + p, minf(1.0, delta * 28.0))
	var base_rot := Vector3(run * -0.2, run * 0.55 + 0.03 * (1.0 - ads), 0)
	if id == "machete":
		base_rot += Vector3(0.75, 0.25, -0.2)
	rig.rotation = rig.rotation.lerp(base_rot + r + Vector3(sway.y, -sway.x, 0), minf(1.0, delta * 28.0))
	mag.position = (model.mag_pos as Vector3) + m
	slide.position = s
	right.position = (model.grip as Vector3) + rh
	left.position = (model.fore as Vector3) + l
	left.visible = id != "machete"
	visible = not (id == "sniper" and ads > 0.85)
