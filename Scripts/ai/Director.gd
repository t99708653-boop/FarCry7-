class_name Director
extends Node
## Населяет мир, активирует ближайших NPC, устраивает случайные события и колонны.

var main: Node
var records: Array = []
var active := {}  # id записи -> NPC
var vehicles: Array = []
var t := 0.0
var event_t := 45.0
var next_id := 0

func add(kind: String, faction: String, outfit: String, pos: Vector3, extra := {}) -> Dictionary:
	next_id += 1
	var hp: float = {"heavy": 220.0, "granin": 600.0, "lesch": 350.0, "commander": 180.0, "wolf": 60.0, "deer": 50.0}.get(kind, 100.0)
	var r := {"id": next_id, "kind": kind, "faction": faction, "outfit": outfit, "pos": pos, "pos_now": pos, "hp": hp, "place": "", "alive": true}
	r.merge(extra, true)
	records.append(r)
	return r

func _spot(c: Vector3, r: float, rng: RandomNumberGenerator) -> Vector3:
	var space := main.world.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for attempt in 12:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var p: Vector3 = main.world.ground(c.x + cos(a) * d, c.z + sin(a) * d)
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.6
		q.shape = s
		q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
		if space.intersect_shape(q, 1).is_empty():
			return p + Vector3(0, 0.15, 0)
	return main.world.ground(c.x, c.z) + Vector3(0, 1, 0)

func populate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var civ := ["civil_a", "civil_b", "civil_w"]
	for pl in Game.level.places:
		var c: Vector3 = main.world.ground(pl.x, pl.z)
		var r: float = pl.r
		var army := 0
		match pl.type:
			"village":
				for i in 5:
					add("civ", "civ", civ[i % 3], _spot(c, r * 0.5, rng), {"place": pl.id})
				add("trader", "civ", "trader", _spot(c + Vector3(-9, 0, 4), 2.0, rng), {"place": pl.id, "static": true, "essential": true})
			"town":
				for i in 7:
					add("civ", "civ", civ[i % 3], _spot(c, r * 0.6, rng), {"place": pl.id})
				army = 6
			"outpost":
				army = 6
				add("commander", "army", "guard", _spot(c, 8.0, rng), {"place": pl.id})
			"base":
				army = 10
				add("heavy", "army", "heavy", _spot(c, 12.0, rng), {"place": pl.id})
			"station":
				army = 11
				add("heavy", "army", "heavy", _spot(c, 12.0, rng), {"place": pl.id})
				add("heavy", "army", "heavy", _spot(c, 12.0, rng), {"place": pl.id})
		for i in army:
			var extra := {"place": pl.id}
			if i % 2 == 0:
				var route := []
				for k in 4:
					var a := TAU * k / 4 + i
					route.append(main.world.ground(c.x + cos(a) * r * 0.65, c.z + sin(a) * r * 0.65))
				extra["route"] = route
			add("soldier", "army", "soldier" if i % 3 else "guard", _spot(c, r * 0.7, rng), extra)
		if Game.state.cleared.has(pl.id):
			for rec in records:
				if rec.place == pl.id and rec.faction == "army":
					rec.alive = false
			for i in 3:
				add("ally", "reb", "ally", _spot(c, r * 0.4, rng), {"place": pl.id})
	# сюжетные персонажи
	var o := Game.place("olhovka")
	add("tamara", "civ", "civil_w", _spot(main.world.ground(o.x - 5, o.z + 2), 1.5, rng), {"static": true, "essential": true})
	var cv := Game.place("cave")
	add("savely", "civ", "trader", _spot(main.world.ground(cv.x - 12, cv.z - 3), 1.5, rng), {"static": true, "essential": true})
	var n := Game.place("north")
	add("vera", "civ", "civil_b", _spot(main.world.ground(n.x, n.z + 8), 3.0, rng), {"static": true, "essential": true})
	if not Game.state.killed.has("lesch"):
		var tw := Game.place("town")
		add("lesch", "army", "ally", _spot(main.world.ground(tw.x + 12, tw.z + 12), 5.0, rng), {"place": "lesch_guard"})
	if not Game.state.killed.has("granin"):
		var st := Game.place("station")
		add("granin", "army", "boss", _spot(main.world.ground(st.x, st.z - 8), 4.0, rng), {"place": "station"})
	# дорожные патрули
	for ri in [0, 1, 2, 5]:
		var line: Array = main.world.roads[ri]
		var route := []
		for p in line:
			route.append(main.world.ground(p.x + 3.0, p.y + 3.0))
		for p in range(line.size() - 2, 0, -1):
			route.append(route[p])
		var start: Vector3 = route[route.size() / 3]
		for i in 2:
			add("soldier", "army", "soldier", start + Vector3(i * 1.6, 0.3, 0), {"route": route})
	# звери
	var cave_c: Vector3 = main.world.ground(cv.x - 40, cv.z - 25)
	for i in 6:
		add("wolf", "wolf", "", _spot(cave_c, 25.0, rng), {})
	for i in 10:
		var c: Vector3 = main.world.ground(rng.randf_range(-420, 420), rng.randf_range(-420, 420))
		add("deer", "deer", "", _spot(c, 15.0, rng), {})
	# транспорт
	for spec in [["jeep", "olhovka", Vector3(9, 0, 14), Color(0.55, 0.2, 0.12)], ["jeep", "brod", Vector3(-8, 0, 12), Color(0.2, 0.35, 0.45)],
			["jeep", "vysh", Vector3(10, 0, -6), Color(0.6, 0.5, 0.2)], ["truck", "saw", Vector3(14, 0, -12), Color(0.24, 0.3, 0.2)]]:
		var pl := Game.place(spec[1])
		var off: Vector3 = spec[2]
		spawn_vehicle(spec[0], main.world.ground(pl.x + off.x, pl.z + off.z) + Vector3(0, 0.4, 0), spec[3])
	_convoy(0, false)
	_convoy(2, false)

func spawn_vehicle(kind: String, pos: Vector3, col: Color) -> Vehicle:
	var v := Vehicle.new()
	main.world.add_child(v)
	v.setup(main, kind, pos, col)
	vehicles.append(v)
	return v

func _convoy(ri: int, quest: bool) -> Vehicle:
	var line: Array = main.world.roads[ri]
	var route := []
	for p in line:
		route.append(main.world.ground(p.x - 2.0, p.y))
	for p in range(line.size() - 2, 0, -1):
		route.append(main.world.ground(line[p].x + 2.0, line[p].y))
	var v := spawn_vehicle("truck", route[1] + Vector3(0, 0.5, 0), Color(0.3, 0.14, 0.1) if quest else Color(0.22, 0.26, 0.18))
	v.route = route
	v.wp = 2
	v.faction = "army"
	v.quest = quest
	var d: Vector3 = route[2] - route[1]
	v.rotation.y = atan2(-d.x, -d.z)
	return v

func quest_convoy() -> Vehicle:
	for v in vehicles:
		if is_instance_valid(v) and v.quest and not v.wreck:
			return v
	return _convoy(2, true)

func noise(pos: Vector3, radius: float) -> void:
	for n in active.values():
		if n.global_position.distance_to(pos) < radius:
			n.hear(pos)

func alert(pos: Vector3, radius: float, threat: Vector3) -> void:
	for n in active.values():
		if n.global_position.distance_to(pos) < radius:
			n.hear(threat)

func died(n: NPC, by_player: bool) -> void:
	var r: Dictionary = n.rec
	r.alive = false
	if by_player:
		match n.faction:
			"army":
				Game.add_xp(60 if r.kind in ["heavy", "commander"] else 25)
				Game.state.money = int(Game.state.money) + randi_range(8, 25)
				main.world.add_pickup("ammo", "drop", n.global_position - Vector3(0, 0.4, 0))
			"civ", "reb":
				Game.add_rep(-20)
			"wolf":
				Game.add_xp(20)
				Game.state.side["wolves"] = int(Game.state.side.get("wolves", 0)) + 1
				if int(Game.state.side.wolves) == 5:
					Game.state.money = int(Game.state.money) + 250
					Game.add_rep(15)
					Game.say("Задание «Волчья напасть» выполнено: +250")
			"deer":
				Game.state.skins = int(Game.state.skins) + 1
				Game.say("Получена шкура оленя")
	if r.kind in ["lesch", "granin"]:
		Game.state.killed.append(r.kind)
		main.quests.on_kill(r.kind)
	var pid: String = r.place
	if pid != "" and n.faction == "army" and not Game.state.cleared.has(pid):
		var left := records.any(func(x): return x.place == pid and x.faction == "army" and x.alive)
		var pl := Game.place(pid)
		if not left and not pl.is_empty():
			_cleared(pl)

func _cleared(pl: Dictionary) -> void:
	Game.state.cleared.append(pl.id)
	Game.state.money = int(Game.state.money) + 200
	Game.add_xp(150)
	Game.add_rep(12)
	Sfx.play("quest")
	Game.say("Территория освобождена: " + pl.name)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var c: Vector3 = main.world.ground(pl.x, pl.z)
	for i in 3:
		add("ally", "reb", "ally", _spot(c, pl.r * 0.4, rng), {"place": pl.id})
	main.quests.on_cleared(pl.id)
	main.autosave()

func vehicle_destroyed(v: Vehicle) -> void:
	if v.faction == "army":
		Game.add_xp(80)
	if v.quest:
		main.quests.on_convoy()

func find(kind: String) -> Dictionary:
	for r in records:
		if r.kind == kind and r.alive:
			return r
	return {}

func _spawn(r: Dictionary) -> void:
	var n := NPC.new()
	main.world.add_child(n)
	var p: Vector3 = r.pos
	p.y = maxf(p.y, main.world.height(p.x, p.z) + 0.1)
	r.pos = p
	n.setup(main, r)
	active[r.id] = n

func _skirmish() -> void:
	var pp: Vector3 = main.player.global_position
	var a := randf() * TAU
	var c := pp + Vector3(cos(a), 0, sin(a)) * randf_range(60.0, 85.0)
	if absf(c.x) > 500 or absf(c.z) > 500 or main.world.height(c.x, c.z) < 1.5:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 3:
		add("soldier", "army", "soldier", _spot(c + Vector3(12, 0, 0), 5.0, rng), {"temp": true, "event": true})
		add("ally", "reb", "ally", _spot(c - Vector3(12, 0, 0), 5.0, rng), {"temp": true, "event": true})
	Sfx.speak("Внимание: неподалёку перестрелка сопротивления с патрулём.")
	Game.say("Событие: стычка партизан с патрулём неподалёку")

func _process(delta: float) -> void:
	if not main.playing():
		return
	event_t -= delta
	if event_t <= 0.0:
		event_t = randf_range(80.0, 150.0)
		_skirmish()
	t -= delta
	if t > 0.0:
		return
	t = 0.4
	var pp: Vector3 = main.player.global_position
	var limit: int = [14, 20, 28][Game.settings.quality]
	var want := []
	for r in records:
		var d: float = pp.distance_to(r.pos_now)
		if r.alive and d < 150.0:
			want.append([d, r])
	want.sort_custom(func(a, b): return a[0] < b[0])
	var keep := {}
	for i in mini(limit, want.size()):
		keep[want[i][1].id] = want[i][1]
	for id in active.keys():
		var n: NPC = active[id]
		var far := pp.distance_to(n.global_position) > 175.0
		if (n.state == "dead" and (n.dead_t > 25.0 or far)) or (n.state != "dead" and not keep.has(id) and (far or pp.distance_to(n.global_position) > 60.0)):
			if n.state != "dead":
				n.rec.pos = n.global_position
				n.rec.pos_now = n.global_position
			n.queue_free()
			active.erase(id)
	for id in keep:
		if not active.has(id) and active.size() < limit + 4:
			_spawn(keep[id])
	records = records.filter(func(r): return not (r.get("temp", false) and (not r.alive or pp.distance_to(r.pos_now) > 220.0) and not active.has(r.id)))
