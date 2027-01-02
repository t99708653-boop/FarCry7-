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
var encounter_t := 70.0
var meet_t := 0.0

const LIMITS := [18, 26, 34]

func add(kind: String, faction: String, outfit: String, pos: Vector3, extra := {}) -> Dictionary:
	next_id += 1
	var hp: float = {"heavy": 220.0, "granin": 600.0, "lesch": 350.0, "commander": 180.0, "wolf": 60.0, "deer": 50.0}.get(kind, 100.0)
	var r := {"id": next_id, "kind": kind, "faction": faction, "outfit": outfit, "pos": pos, "pos_now": pos, "hp": hp, "place": "", "alive": true, "wp": 0}
	r.merge(extra, true)
	if faction == "army" and not r.has("weapon"):
		var by_kind := {"heavy": ["rifle", "shotgun"], "commander": ["dmr"], "granin": ["pistol"], "lesch": ["smg"]}
		var pool: Array = by_kind.get(kind, ["rifle", "rifle", "rifle", "smg", "pistol", "rifle", "shotgun", "smg"])
		r.weapon = pool[next_id % pool.size()]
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
			"hamlet":
				for i in 3:
					add("civ", "civ", civ[i % 3], _spot(c, r * 0.6, rng), {"place": pl.id, "job": "work" if i == 0 else ""})
			"village":
				# двое работают у домов, двое разговаривают
				for i in 2:
					add("civ", "civ", civ[i], _spot(c, r * 0.6, rng), {"place": pl.id, "job": "work"})
				var spot := _spot(c + Vector3(5, 0, -8), 4.0, rng)
				for i in 2:
					add("civ", "civ", civ[(i + 1) % 3], spot + Vector3(i * 1.3, 0, 0), {"place": pl.id, "job": "chat", "mate": spot + Vector3((1 - i) * 1.3, 0, 0)})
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
	for s in [["egor", "brod", "trader", Vector3(7, 0, 5)], ["nina", "vysh", "civil_w", Vector3(-6, 0, 6)], ["mila", "lipki", "civil_w", Vector3(4, 0, 4)], ["lev", "vyselki", "ally", Vector3(-4, 0, -4)]]:
		var pl := Game.place(s[1])
		var off: Vector3 = s[3]
		add(s[0], "civ", s[2], _spot(main.world.ground(pl.x + off.x, pl.z + off.z), 1.5, rng), {"static": true, "essential": true})
	if not Game.state.killed.has("lesch"):
		var tw := Game.place("town")
		add("lesch", "army", "ally", _spot(main.world.ground(tw.x + 12, tw.z + 12), 5.0, rng), {"place": "lesch_guard"})
	if not Game.state.killed.has("granin"):
		var st := Game.place("station")
		add("granin", "army", "boss", _spot(main.world.ground(st.x, st.z - 8), 4.0, rng), {"place": "station"})
	_populate_roads(rng)
	# звери
	var cave_c: Vector3 = main.world.ground(cv.x - 40, cv.z - 25)
	for i in 6:
		add("wolf", "wolf", "", _spot(cave_c, 25.0, rng), {})
	for i in 10:
		var c: Vector3 = main.world.ground(rng.randf_range(-420, 420), rng.randf_range(-420, 420))
		add("deer", "deer", "", _spot(c, 15.0, rng), {})
	# транспорт
	for spec in [["jeep", "olhovka", Vector3(9, 0, 14), Color(0.55, 0.2, 0.12)], ["truck", "saw", Vector3(14, 0, -12), Color(0.24, 0.3, 0.2)]]:
		var pl := Game.place(spec[1])
		var off: Vector3 = spec[2]
		spawn_vehicle(spec[0], main.world.ground(pl.x + off.x, pl.z + off.z) + Vector3(0, 0.4, 0), spec[3])
	var colors := [Color(0.2, 0.35, 0.45), Color(0.6, 0.5, 0.2), Color(0.6, 0.6, 0.58), Color(0.35, 0.45, 0.3), Color(0.5, 0.3, 0.45)]
	for i in main.world.parking.size():
		var spot: Array = main.world.parking[i]
		spawn_vehicle("jeep", spot[0] + Vector3(0, 0.4, 0), colors[i % colors.size()])
	# гражданское движение между поселениями: по своей полосе в обе стороны
	var trips := [["olhovka", "town"], ["town", "brod"], ["vysh", "olhovka"], ["town", "mill"], ["lipki", "brod"], ["vysh", "vyselki"], ["mill", "olhovka"]]
	for i in trips.size():
		var path: Array = _trip(trips[i][0], trips[i][1], 1.8)
		var v := spawn_vehicle("truck" if i == 3 else "jeep", path[0], colors[(i + 2) % colors.size()])
		v.drive(path, path.size() * (1 + i % 3) / 5, civ[i % 3])
	# военные машины
	_convoy(0, false)
	_convoy(2, false)
	var third := _trip("north", "quarry", 1.8)
	var car := spawn_vehicle("jeep", third[0], Color(0.22, 0.26, 0.18))
	car.drive(third, third.size() / 2, "soldier")
	car.faction = "army"

func _xz(id: String) -> Vector2:
	var p := Game.place(id)
	return Vector2(p.x, p.z)

func _trip(a: String, b: String, offset: float) -> Array:
	var trim := func(id: String) -> float:
		var p := Game.place(id)
		return float(p.r) + 6.0 if p.type in ["base", "station", "relay"] else 0.0
	return main.world.graph.loop(main.world, _xz(a), _xz(b), offset, trim.call(a), trim.call(b))

## Пешеходы, военные колонны, посты и засады вдоль дорог.
func _populate_roads(rng: RandomNumberGenerator) -> void:
	var civ := ["civil_a", "civil_b", "civil_w"]
	var walks := [["olhovka", "lipki"], ["olhovka", "saw"], ["brod", "mill"], ["town", "mill"], ["vysh", "vyselki"], ["town", "brod"], ["olhovka", "bridge"], ["lipki", "ruins"]]
	for i in walks.size():
		var path := _trip(walks[i][0], walks[i][1], 4.4)
		for j in 2:
			var at: int = (path.size() * (j * 2 + 1) / 4) % path.size()
			add("civ", "civ", civ[(i + j) % 3], path[at], {"route": path, "wp": at + 1, "speed": 1.25 + j * 0.2})
	var marches := [["north", "town"], ["town", "quarry"], ["saw", "vysh"], ["quarry", "station"], ["bridge", "brod"], ["north", "station"]]
	for i in marches.size():
		var path := _trip(marches[i][0], marches[i][1], -2.2)
		var at := path.size() / 3
		for j in 3:
			add("soldier", "army", "soldier" if j else "guard", path[at] + Vector3(j * 1.4, 0.2, j * 0.8), {"route": path, "wp": at + 1, "slot": Vector3((j - 1) * 1.3, 0, j % 2), "speed": 1.4})
	# посты у дорог
	for i in Game.level.posts.size():
		var p: Array = Game.level.posts[i]
		var at: Array = main.world._roadside(Vector2(p[0], p[1]), 7.0)
		var b := Basis(Vector3.UP, at[1])
		for j in 3:
			var off: Vector3 = [Vector3(-2.5, 0, 0.5), Vector3(2.5, 0, 0.5), Vector3(0, 0, -3.2)][j]
			add("soldier", "army", "guard" if j == 2 else "soldier", at[0] + b * off + Vector3(0, 0.2, 0), {"place": "post%d" % i, "job": "work" if j == 1 and i % 2 else ""})
	# группы на окраинах деревень и у важных мест
	var i := 0
	for c in [["brod", Vector2(75, -25)], ["vysh", Vector2(-55, 60)], ["lipki", Vector2(-70, -15)], ["relay", Vector2(30, 35)], ["ruins", Vector2(45, -30)], ["wreck", Vector2(-25, 20)], ["shrine", Vector2(30, 15)], ["olhovka", Vector2(-125, -30)]]:
		var at := _xz(c[0]) + (c[1] as Vector2)
		for j in 3:
			add("soldier", "army", "soldier", _spot(main.world.ground(at.x, at.y), 7.0, rng), {"place": "camp%d" % i})
		i += 1
	# охотники за снайперской позицией
	for p in [Vector2(150, -190), Vector2(-300, 130), Vector2(330, 110)]:
		add("soldier", "army", "guard", _spot(main.world.ground(p.x, p.y), 6.0, rng), {"weapon": "sniper", "place": "nest"})

func spawn_vehicle(kind: String, pos: Vector3, col: Color) -> Vehicle:
	var v := Vehicle.new()
	main.world.add_child(v)
	v.setup(main, kind, pos, col)
	vehicles.append(v)
	return v

func _convoy(ri: int, quest: bool) -> Vehicle:
	var line: Array = main.world.roads[ri]
	var route: Array = main.world.graph.loop(main.world, line[0], line[-1], 1.8, 0.0, 40.0)
	var v := spawn_vehicle("truck", route[1], Color(0.3, 0.14, 0.1) if quest else Color(0.22, 0.26, 0.18))
	v.drive(route, route.size() / 4, "soldier")
	v.faction = "army"
	v.quest = quest
	return v

func spawn_now(r: Dictionary) -> NPC:
	_spawn(r)
	return active[r.id]

func quest_convoy() -> Vehicle:
	for v in vehicles:
		if is_instance_valid(v) and v.quest and not v.wreck:
			return v
	return _convoy(2, true)

func noise(pos: Vector3, radius: float, loud := true) -> void:
	for n in active.values():
		if n.global_position.distance_to(pos) < radius:
			n.hear(pos, loud)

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
				var side := Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
				var at: Vector3 = n.global_position + side
				at.y = maxf(main.world.height(at.x, at.z), n.global_position.y - 0.1)
				var gun: String = r.get("weapon", "rifle")
				main.drops.add(gun, at, int(WeaponSystem.DATA[gun].mag))
				if randf() < 0.35:
					main.world.add_pickup("ammo", "drop", n.global_position - Vector3(0, 0.4, 0) - side)
				main.quests.on_soldier_down()
			"civ", "reb":
				Game.add_rep(-20)
			"wolf":
				Game.add_xp(20)
				Game.state.side["wolves"] = int(Game.state.side.get("wolves", 0)) + 1
				main.quests.on_wolf()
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

## Случайная встреча: вражеская группа появляется за спиной или вдали и идёт мимо.
func encounter() -> bool:
	var p: Player = main.player
	var near := 0
	for n in active.values():
		if n.faction == "army" and n.state != "dead" and n.global_position.distance_to(p.global_position) < 90.0:
			near += 1
	var temp := records.filter(func(r): return r.get("temp", false) and r.alive).size()
	if near >= 4 or temp >= 12:
		return false
	# точка появления берётся прямо с дорожной сети: 70–130 м от игрока, лучше за спиной
	var here := Vector2(p.global_position.x, p.global_position.z)
	var back3 := p.cam.global_basis.z
	var back := Vector2(back3.x, back3.z).normalized()
	var behind: Array[Vector2] = []
	var other: Array[Vector2] = []
	var graph: AStar2D = main.world.graph.astar
	for id in graph.get_point_ids():
		var q := graph.get_point_position(id)
		var d := q.distance_to(here)
		if d < 70.0 or d > 130.0 or main.world.height(q.x, q.y) < 1.5:
			continue
		if (q - here).normalized().dot(back) > -0.2:
			behind.append(q)
		else:
			other.append(q)
	behind.shuffle()
	other.shuffle()
	for q in behind + other:
		var path: Array = main.world.graph.loop(main.world, q, here, -2.0)
		if path.size() < 4:
			continue
		for j in 3:
			add("soldier", "army", "soldier", path[0] + Vector3(j * 1.4, 0.3, 0), {"temp": true, "route": path, "wp": 1, "slot": Vector3((j - 1) * 1.3, 0, 0), "speed": 1.6})
		return true
	# дорог поблизости нет: группа идёт напрямик по бездорожью
	for attempt in 8:
		var a := atan2(back.y, back.x) + randf_range(-1.6, 1.6)
		var at := here + Vector2.from_angle(a) * randf_range(75.0, 110.0)
		if absf(at.x) > 500 or absf(at.y) > 500 or main.world.height(at.x, at.y) < 1.5:
			continue
		var path: Array = []
		for q in [at, at.lerp(here, 0.5), here, at.lerp(here, 0.5)]:
			var v: Vector3 = main.world.ground(q.x, q.y)
			v.y = maxf(v.y, 1.25)
			path.append(v)
		for j in 3:
			add("soldier", "army", "soldier", path[0] + Vector3(j * 1.4, 0.3, 0), {"temp": true, "route": path, "wp": 1, "slot": Vector3((j - 1) * 1.3, 0, 0), "speed": 1.6})
		return true
	return false

## Патруль останавливает встречного жителя для проверки.
func _meetings() -> void:
	for s in active.values():
		if s.faction != "army" or not s.rec.has("route") or s.state not in ["idle", "patrol"]:
			continue
		for c in active.values():
			if c.faction == "civ" and not c.rec.get("essential", false) and c.state in ["idle", "patrol"] and c.global_position.distance_to(s.global_position) < 5.0:
				s.hold(5.0, c.global_position)
				c.hold(5.0, s.global_position)
				meet_t = 25.0
				return

## Неактивные путники продолжают идти по своим маршрутам без моделей и физики.
func _travel(dt: float) -> void:
	for r in records:
		if not r.alive or not r.has("route") or active.has(r.id):
			continue
		var route: Array = r.route
		var to: Vector3 = route[int(r.wp) % route.size()] - r.pos_now
		var step: float = r.get("speed", 1.35) * dt
		if to.length() <= step + 0.5:
			r.wp = (int(r.wp) + 1) % route.size()
		else:
			r.pos_now += to.normalized() * step
		r.pos = r.pos_now

func _process(delta: float) -> void:
	if not main.playing():
		return
	event_t -= delta
	if event_t <= 0.0:
		event_t = randf_range(80.0, 150.0)
		_skirmish()
	encounter_t -= delta
	if encounter_t <= 0.0:
		encounter_t = randf_range(35.0, 65.0)
		encounter()
	t -= delta
	if t > 0.0:
		return
	t = 0.4
	meet_t -= 0.4
	_travel(0.4)
	if meet_t <= 0.0:
		_meetings()
	var pp: Vector3 = main.player.global_position
	var limit: int = LIMITS[Game.settings.quality]
	var want := []
	for r in records:
		var d: float = pp.distance_to(r.pos_now)
		if r.alive and d < 140.0:
			# персонажи заданий всегда в приоритете и не вытесняются толпой
			want.append([d * (0.1 if r.get("essential", false) or r.kind in ["lesch", "granin"] else 1.0), r])
	want.sort_custom(func(a, b): return a[0] < b[0])
	var keep := {}
	for i in mini(limit, want.size()):
		keep[want[i][1].id] = want[i][1]
	for id in active.keys():
		var n: NPC = active[id]
		var d := pp.distance_to(n.global_position)
		var drop: bool = (n.state == "dead" and (n.dead_t > 25.0 or d > 160.0)) or (n.state != "dead" and not keep.has(id) and (d > 165.0 or d > 60.0))
		if drop:
			if n.state != "dead":
				n.rec.pos = n.global_position if n.rec.has("route") else n.home
				n.rec.pos_now = n.global_position
			n.queue_free()
			active.erase(id)
	var made := 0
	for id in keep:
		if not active.has(id) and made < 4 and (active.size() < limit + 4 or keep[id].get("essential", false)):
			_spawn(keep[id])
			made += 1
	records = records.filter(func(r): return not (r.get("temp", false) and (not r.alive or pp.distance_to(r.pos_now) > 230.0) and not active.has(r.id)))
	# подбитые машины вдали убираются
	for v in vehicles.duplicate():
		if v.wreck and not v.quest and pp.distance_to(v.global_position) > 250.0:
			vehicles.erase(v)
			v.queue_free()
