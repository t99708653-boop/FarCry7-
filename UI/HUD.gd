class_name HUD
extends Control
## Минималистичный HUD: здоровье, патроны, компас, мини-карта, задача, подсказки.

var main: Node
var map_tex: ImageTexture
var msgs: Array = []
var sub := ""
var sub_t := 0.0
var hit_t := 0.0
var dmg_dir := 0.0
var dmg_t := 0.0
var font: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	Game.message.connect(func(t: String):
		msgs.append([t, 5.0])
		if msgs.size() > 5:
			msgs.pop_front())

func build_map(world: World) -> void:
	var img := Image.create(300, 300, false, Image.FORMAT_RGB8)
	for j in 300:
		for i in 300:
			var h := world.heights[j * World.N + i]
			var c := Color(0.23, 0.32, 0.17).lerp(Color(0.5, 0.47, 0.36), clampf((h - 12.0) / 35.0, 0.0, 1.0))
			if h > 62.0:
				c = Color(0.85, 0.87, 0.9)
			if world.road_w[j * World.N + i] > 0.3:
				c = Color(0.72, 0.6, 0.4)
			if h < 0.1:
				c = Color(0.15, 0.33, 0.45)
			var shade := clampf(1.0 + (h - world.heights[j * World.N + maxi(0, i - 1)]) * 0.07, 0.7, 1.3)
			img.set_pixel(i, j, c * shade)
	map_tex = ImageTexture.create_from_image(img)

func subtitle(t: String) -> void:
	sub = t
	sub_t = clampf(t.length() * 0.07, 4.0, 14.0)

func hit_marker() -> void:
	hit_t = 0.18

func damage_from(pos: Vector3) -> void:
	var d: Vector3 = pos - main.player.global_position
	dmg_dir = atan2(d.x, -d.z) + main.player.yaw
	dmg_t = 1.0

func _process(delta: float) -> void:
	for m in msgs:
		m[1] -= delta
	msgs = msgs.filter(func(m): return m[1] > 0.0)
	sub_t -= delta
	hit_t -= delta
	dmg_t -= delta
	queue_redraw()

func text(pos: Vector2, t: String, s := 20, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = 1000.0
		pos.x -= 500.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		w = 600.0
		pos.x -= 600.0
	draw_string_outline(font, pos, t, align, w, s, 5, Color(0, 0, 0, 0.65 * col.a))
	draw_string(font, pos, t, align, w, s, col)

## Точка мира в координатах картинки карты (0..1).
static func uv(p: Vector3) -> Vector2:
	return Vector2((p.x + 600.0) / 1200.0, (p.z + 600.0) / 1200.0)

func _draw() -> void:
	if not main.in_game:
		return
	var w := size.x
	var h := size.y
	var p: Player = main.player
	var mid := size / 2
	var wp: WeaponSystem = p.weapons
	var orange := Color(1.0, 0.62, 0.2)
	if p.hurt_t > 0.0 or float(Game.state.hp) < 35.0:
		var a := clampf(p.hurt_t + (35.0 - float(Game.state.hp)) / 100.0, 0.0, 0.6)
		for i in 4:
			draw_rect(Rect2(Vector2.ONE * i * 14, size - Vector2.ONE * i * 28), Color(0.6, 0.02, 0.0, a * (1.0 - i * 0.22)), false, 14.0)
	if dmg_t > 0.0:
		draw_arc(mid, 130.0, dmg_dir - PI / 2 - 0.35, dmg_dir - PI / 2 + 0.35, 16, Color(1, 0.15, 0.1, dmg_t), 8.0)
	# прицел
	if wp.id == "sniper" and wp.ads > 0.85 and p.vehicle == null:
		var r := h * 0.45
		draw_arc(mid, r + w * 0.5, 0, TAU, 96, Color.BLACK, w)
		draw_arc(mid, r, 0, TAU, 96, Color.BLACK, 6.0)
		draw_line(mid - Vector2(r, 0), mid + Vector2(r, 0), Color.BLACK, 1.5)
		draw_line(mid - Vector2(0, r), mid + Vector2(0, r), Color.BLACK, 1.5)
	elif wp.ads < 0.5 and p.vehicle == null and not wp.holstered:
		var gap: float = 7.0 + wp.data.get("spread", 0.0) * 300.0
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(mid + d * gap, mid + d * (gap + 7.0), Color(1, 1, 1, 0.85), 2.0)
	if hit_t > 0.0:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * 7, mid + d * 16, orange, 3.0)
	# здоровье
	var hp := clampf(float(Game.state.hp) / Game.max_hp(), 0.0, 1.0)
	draw_rect(Rect2(30, h - 52, 260, 14), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(32, h - 50, 256 * hp, 10), Color(0.85, 0.2, 0.15) if hp < 0.35 else Color(0.9, 0.9, 0.86))
	text(Vector2(30, h - 62), "✚ %d   аптечки: %d [%s]   гранаты: %d [%s]" % [ceili(Game.state.hp), Game.state.medkits, Game.key_name("heal"), Game.state.grenades, Game.key_name("grenade")], 19)
	# патроны
	if p.vehicle:
		text(Vector2(w - 30, h - 40), "%d км/ч   прочность %d" % [absf(p.vehicle.speed) * 3.6, maxf(0, p.vehicle.hp)], 28, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	elif wp.holstered:
		text(Vector2(w - 30, h - 40), "Оружие убрано [%s]" % Game.key_name("holster"), 22, Color(0.85, 0.85, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		text(Vector2(w - 30, h - 74), wp.data.get("name", ""), 19, Color(0.85, 0.85, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
		if wp.data.get("mag", 0) > 0:
			text(Vector2(w - 30, h - 32), "%d / %d" % [wp.in_mag(), wp.reserve()], 40, orange if wp.in_mag() == 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	# компас
	var cw := 420.0
	var heading := fposmod(rad_to_deg(-p.yaw - (p.vehicle.rotation.y if p.vehicle else 0.0)), 360.0)
	draw_rect(Rect2(mid.x - cw / 2, 12, cw, 30), Color(0, 0, 0, 0.35))
	var names := {0: "С", 45: "СВ", 90: "В", 135: "ЮВ", 180: "Ю", 225: "ЮЗ", 270: "З", 315: "СЗ"}
	for a in range(0, 360, 15):
		var d := rad_to_deg(angle_difference(deg_to_rad(heading), deg_to_rad(a)))
		if absf(d) < 70.0:
			var x := mid.x + d * cw / 140.0
			if names.has(a):
				text(Vector2(x, 34), names[a], 17, orange if a == 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				draw_line(Vector2(x, 20), Vector2(x, 32), Color(1, 1, 1, 0.5), 1.0)
	var goal: Vector3 = main.quests.target_pos()
	if goal != Vector3.INF:
		var d: Vector3 = goal - p.global_position
		var bearing := atan2(d.x, -d.z)
		var rel := rad_to_deg(angle_difference(deg_to_rad(heading), bearing))
		var x := mid.x + clampf(rel, -68.0, 68.0) * cw / 140.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 7, 44), Vector2(x + 7, 44), Vector2(x, 54)]), orange)
		var q: Dictionary = main.quests.current()
		text(Vector2(28, 40), q.title.to_upper(), 19, orange)
		text(Vector2(28, 66), "%s · %d м" % [q.text, Vector2(d.x, d.z).length()], 18)
	else:
		text(Vector2(28, 40), "СВОБОДНОЕ ИССЛЕДОВАНИЕ", 19, orange)
	# мини-карта
	var ms := 170.0
	var rect := Rect2(w - ms - 20, 16, ms, ms)
	if map_tex:
		var view := 180.0 / 1200.0
		var c := HUD.uv(p.global_position)
		draw_texture_rect_region(map_tex, rect, Rect2((c - Vector2.ONE * view / 2) * 300.0, Vector2.ONE * view * 300.0))
		var to_mini := func(q: Vector3) -> Vector2:
			return rect.position + ((HUD.uv(q) - c) / view + Vector2.ONE * 0.5) * ms
		for n in main.director.active.values():
			if n.state != "dead" and (n.state in ["combat", "cover"] or n.faction == "reb"):
				var at: Vector2 = to_mini.call(n.global_position)
				if rect.has_point(at):
					draw_circle(at, 3.5, Color(0.3, 0.9, 0.5) if n.faction == "reb" else Color(1, 0.25, 0.2))
		if goal != Vector3.INF:
			var at: Vector2 = to_mini.call(goal)
			draw_circle(at.clamp(rect.position + Vector2(5, 5), rect.end - Vector2(5, 5)), 6.0, orange)
		var ang := deg_to_rad(heading)
		var o := rect.get_center()
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, -9).rotated(ang), o + Vector2(6, 7).rotated(ang), o + Vector2(-6, 7).rotated(ang)]), Color.WHITE)
	draw_rect(rect, Color(1, 1, 1, 0.35), false, 2.0)
	# обнаружение
	var worst := 0.0
	var combat := false
	for n in main.director.active.values():
		if n.hostile_to_player() and n.state != "dead":
			worst = maxf(worst, n.detect)
			combat = combat or (n.state in ["combat", "cover"] and n.target == p)
	if combat:
		text(Vector2(mid.x, 82), "ВАС ОБНАРУЖИЛИ", 20, Color(1, 0.3, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	elif worst > 0.05:
		draw_rect(Rect2(mid.x - 60, 70, 120, 7), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(mid.x - 60, 70, 120 * worst, 7), Color(1, 0.8, 0.2))
	for i in msgs.size():
		text(Vector2(28, 110 + i * 26), msgs[i][0], 18, Color(1, 1, 1, minf(1.0, msgs[i][1])))
	if main.prompt != "":
		text(Vector2(mid.x, mid.y + 80), "[%s]  %s" % [Game.key_name("use"), main.prompt], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if sub_t > 0.0:
		draw_multiline_string_outline(font, Vector2(mid.x - 420, h - 130), sub, HORIZONTAL_ALIGNMENT_CENTER, 840, 20, 3, 6, Color(0, 0, 0, 0.8))
		draw_multiline_string(font, Vector2(mid.x - 420, h - 130), sub, HORIZONTAL_ALIGNMENT_CENTER, 840, 20, 3, Color(1, 0.95, 0.8))
	if Game.pad_active and Game.settings.hints:
		_pad_hints(w, h)
	if Game.settings.fps:
		text(Vector2(mid.x + 340, 34), "%d FPS · NPC %d" % [Engine.get_frames_per_second(), main.director.active.size()], 16)

## Список кнопок геймпада под мини-картой; в машине — свой.
func hint_rows() -> Array:
	var k := func(a: String) -> String: return Game.key_name(a, "pad")
	if main.player.vehicle:
		return [["%s / %s" % [k.call("fire"), k.call("aim")], "газ / назад"], ["Левый стик", "руль"],
			[k.call("jump"), "тормоз"], [k.call("use"), "выйти"], [k.call("menu"), "пауза"]]
	return [[k.call("fire"), "огонь"], [k.call("aim"), "прицел"], [k.call("use"), "действие"],
		[k.call("reload"), "перезарядка"], [k.call("next_weapon"), "сменить оружие"], [k.call("jump"), "прыжок"],
		[k.call("crouch"), "присесть"], [k.call("sprint"), "бег"], [k.call("grenade"), "граната"],
		[k.call("holster"), "убрать оружие"], [k.call("heal"), "аптечка"], [k.call("map"), "карта"], [k.call("menu"), "пауза"]]

func _pad_hints(w: float, _h: float) -> void:
	var rows := hint_rows()
	draw_rect(Rect2(w - 250, 196, 230, rows.size() * 21 + 10), Color(0, 0, 0, 0.35))
	for i in rows.size():
		var y := 215.0 + i * 21
		draw_string(font, Vector2(w - 242, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, 74, 15, Color(1.0, 0.72, 0.3))
		draw_string(font, Vector2(w - 164, y), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, 142, 15, Color.WHITE)
