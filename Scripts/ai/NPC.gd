class_name NPC
extends CharacterBody3D
## ИИ: маршруты, обнаружение, бой, укрытия, бегство, звери.

var main: Node
var rec: Dictionary  # запись Director: kind, faction, pos, hp, route...
var faction := "civ"
var state := "idle"
var hp := 100.0
var model: Node3D
var legs4: Array[Node3D] = []
var detect := 0.0
var target: Node3D
var last_seen := Vector3.ZERO
var lost_t := 0.0
var think_t := 0.0
var fire_t := 1.0
var burst := 0
var state_t := 0.0
var cover := Vector3.ZERO
var wp := 0
var goal := Vector3.ZERO
var stuck_t := 0.0
var side := 1.0
var dead_t := 0.0
var speed_now := 0.0
var home := Vector3.ZERO
var hold_t := 0.0
var hold_at := Vector3.ZERO
var stuck_n := 0
var marker: Label3D

## Урон, очередь, пауза, дальность и звук для оружия противника.
const GUNS := {"pistol": [6.0, 1, 0.9, "shot_pistol"], "smg": [4.5, 4, 0.9, "shot_smg"], "rifle": [7.0, 3, 1.2, "shot_rifle"],
	"shotgun": [16.0, 1, 1.4, "shot_shotgun"], "dmr": [14.0, 1, 1.5, "shot_dmr"], "sniper": [30.0, 1, 3.0, "shot_sniper"]}

func setup(m: Node, record: Dictionary) -> void:
	main = m
	rec = record
	faction = rec.faction
	hp = rec.hp
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var animal := faction in ["wolf", "deer"]
	cap.radius = 0.4 if animal else 0.33
	cap.height = 1.0 if animal else 1.8
	cs.shape = cap
	cs.position.y = cap.height / 2
	add_child(cs)
	if animal:
		_build_animal(faction == "deer")
	else:
		var h := Humanoid.new()
		add_child(h)
		h.build(rec.outfit, faction in ["army", "reb"] or rec.kind == "lesch", rec.get("weapon", "rifle"))
		model = h
	if rec.get("essential", false):
		marker = Label3D.new()
		marker.text = "!"
		marker.font_size = 96
		marker.pixel_size = 0.005
		marker.modulate = Color(1.0, 0.75, 0.15)
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.position.y = 2.25
		marker.visible = false
		add_child(marker)
	position = rec.pos_now if rec.has("route") else rec.pos
	rotation.y = randf() * TAU
	home = rec.pos
	goal = rec.pos

func _build_animal(deer: bool) -> void:
	model = Node3D.new()
	add_child(model)
	var col := Color(0.52, 0.33, 0.18) if deer else Color(0.32, 0.31, 0.3)
	var k := MeshKit.new()
	var y := 0.95 if deer else 0.62
	k.ball(Vector3(0, y, 0), Vector3(0.26, 0.28, 0.6), col)
	k.tube(Vector3(0, y + 0.1, -0.45), Vector3(0, y + (0.55 if deer else 0.25), -0.7), 0.13, 0.09, col)
	var hy := y + (0.62 if deer else 0.3)
	k.ball(Vector3(0, hy, -0.76), Vector3(0.12, 0.12, 0.16), col)
	k.tube(Vector3(0, hy - 0.03, -0.85), Vector3(0, hy - 0.06, -1.05), 0.08, 0.04, col * 0.8)
	for x in [-0.07, 0.07]:
		k.tube(Vector3(x, hy + 0.08, -0.74), Vector3(x * 1.4, hy + 0.23, -0.72), 0.04, 0.0, col * 0.7, 5)
		k.ball(Vector3(x, hy + 0.03, -0.9), Vector3.ONE * 0.018, Color(0.05, 0.04, 0.03) if deer else Color(0.9, 0.7, 0.1), 5, 4)
		if deer:
			k.tube(Vector3(x, hy + 0.1, -0.72), Vector3(x * 5.0, hy + 0.55, -0.6), 0.022, 0.008, Color(0.8, 0.72, 0.55), 5)
			k.tube(Vector3(x * 3.0, hy + 0.33, -0.66), Vector3(x * 3.5, hy + 0.55, -0.85), 0.015, 0.005, Color(0.8, 0.72, 0.55), 5)
	k.tube(Vector3(0, y + 0.05, 0.55), Vector3(0, y - (0.0 if deer else 0.2), 0.85), 0.07, 0.03, col)
	model.add_child(k.node())
	for z in [-0.38, 0.4]:
		for x in [-0.16, 0.16]:
			var pivot := Node3D.new()
			pivot.position = Vector3(x, y - 0.1, z)
			var l := MeshKit.new()
			l.tube(Vector3.ZERO, Vector3(0, -(y - 0.1), 0), 0.075, 0.035, col * 0.85, 6)
			pivot.add_child(l.node())
			model.add_child(pivot)
			legs4.append(pivot)

func hostile_to_player() -> bool:
	return faction in ["army", "wolf"]

func _hostiles(other: String) -> bool:
	if faction == "army": return other in ["player", "reb"]
	if faction == "reb": return other == "army"
	if faction == "wolf": return other in ["player", "civ", "deer"]
	return false

func _sight(to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.55, 0), to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _perceive(dt: float) -> void:
	var player: Player = main.player
	var night: float = main.world.night_factor()
	var range_m := lerpf(62.0, 32.0, night)
	if player.torch.visible:
		range_m = maxf(range_m, 55.0)
	if main.world.weather in ["fog", "rain"]:
		range_m *= 0.65
	if faction == "wolf":
		range_m = 28.0
	var best: Node3D = null
	var bd := 1e9
	var list: Array = main.director.active.values()
	list.append(player)
	for o in list:
		if o == self:
			continue
		var f: String = "player" if o is Player else o.faction
		if not _hostiles(f) or (o is NPC and o.state == "dead") or (o is Player and o.dead):
			continue
		var d := global_position.distance_to(o.global_position)
		var r := range_m * (0.5 if o is Player and o.crouching else 1.0)
		if d > r or d >= bd:
			continue
		var to: Vector3 = o.global_position - global_position
		var facing := (-global_basis.z).dot(Vector3(to.x, 0, to.z).normalized())
		if facing < 0.35 and d > 7.0 and state != "combat":
			continue
		if not _sight(o.global_position + Vector3(0, 1.0, 0)):
			continue
		best = o
		bd = d
	if best:
		var rate := clampf(28.0 / maxf(bd, 4.0), 0.35, 4.0)
		if best is Player and best.crouching:
			rate *= 0.5
		detect = minf(1.0, detect + dt * rate)
		last_seen = best.global_position
		if detect >= 1.0 or state == "combat":
			if state != "combat" and state != "cover":
				state = "combat"
				fire_t = randf_range(0.5, 1.1)
				if faction == "wolf":
					Sfx.at("growl", main, global_position, 4.0, 60.0)
				else:
					main.director.alert(global_position, 30.0, best.global_position)
			target = best
			lost_t = 0.0
	else:
		detect = maxf(0.0, detect - dt * 0.25)
		lost_t += dt

## Услышал выстрел или крик.
func hear(pos: Vector3, loud := true) -> void:
	if state == "dead" or state == "combat" or state == "cover":
		return
	# персонажи заданий никогда не убегают; шаги пугают только зверей
	if rec.get("essential", false) or (faction == "civ" and not loud):
		return
	if faction in ["civ", "deer"]:
		state = "flee"
		last_seen = pos
		state_t = 8.0
	elif faction in ["army", "reb"]:
		state = "search"
		last_seen = pos + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		state_t = 14.0
		detect = maxf(detect, 0.35)

func damage(amount: float, at: Vector3, from: Object) -> void:
	if state == "dead":
		return
	if at.y - global_position.y > 1.5 and faction in ["army", "reb", "civ"]:
		amount *= 2.5
	if rec.kind == "lesch" or rec.kind == "granin":
		amount *= 0.8
	if rec.get("essential", false):
		return
	hp -= amount
	rec.hp = hp
	var src: Vector3 = from.global_position if from is Node3D else global_position
	if hp <= 0.0:
		state = "dead"
		collision_layer = 0
		velocity = Vector3.ZERO
		main.director.died(self, from is Player or from is Vehicle)
		return
	if faction in ["civ", "deer"]:
		state = "flee"
		state_t = 10.0
		last_seen = src
	else:
		detect = 1.0
		last_seen = src
		if from is Player and faction == "reb":
			faction = "army"  # союзник, в которого стреляли, становится врагом
		if state != "cover":
			state = "combat"
			if from is Node3D:
				target = from as Node3D
			if hp < 60.0 or randf() < 0.35:
				_take_cover()
	main.director.alert(global_position, 25.0, src)

func _take_cover() -> void:
	var best := Vector3.ZERO
	var bd := 22.0
	for c in main.world.covers:
		var d := global_position.distance_to(c)
		if d < bd:
			var away: Vector3 = c - last_seen
			away.y = 0
			best = c + away.normalized() * 1.4
			bd = d
	if best != Vector3.ZERO:
		cover = best
		state = "cover"
		state_t = randf_range(4.0, 7.0)

## Остановиться и повернуться (разговор, проверка документов).
func hold(seconds: float, at: Vector3) -> void:
	if state in ["idle", "patrol"]:
		hold_t = seconds
		hold_at = at

func _move(to: Vector3, speed: float, delta: float) -> bool:
	var d := to - global_position
	d.y = 0
	if d.length() < 0.8:
		return true
	var dir := d.normalized()
	var from := global_position + Vector3(0, 0.6, 0)
	var space := get_world_3d().direct_space_state
	for a in [0.0, 0.7, -0.7, 1.4, -1.4, 2.3]:
		var t := dir.rotated(Vector3.UP, a * side)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + t * 1.6, 1)).is_empty():
			dir = t
			break
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	speed_now = speed
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 8.0))
	if get_real_velocity().length() < speed * 0.25:
		stuck_t += delta
		if stuck_t > 1.2:
			side = -side
			stuck_t = 0.0
			stuck_n += 1
			goal = home
			# застрял всерьёз: перескочить к следующей точке, пока игрок не видит
			if stuck_n >= 3 and global_position.distance_to(main.player.global_position) > 30.0:
				var route: Array = rec.get("route", [])
				global_position = (route[int(rec.get("wp", 0)) % route.size()] if route.size() > 1 else home) + Vector3(0, 0.2, 0)
				reset_physics_interpolation()
				stuck_n = 0
	else:
		stuck_t = 0.0
		stuck_n = 0
	return false

func _face(pos: Vector3, delta: float) -> void:
	var d := pos - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 7.0))

func _shoot() -> void:
	if not is_instance_valid(target):
		return
	var d := global_position.distance_to(target.global_position)
	var muzzle := global_position + Vector3(0, 1.45, 0) - global_basis.z * 0.7
	var aim: Vector3 = target.global_position + Vector3(0, 1.1, 0)
	if target is Player:
		aim = target.eye() - Vector3(0, 0.35, 0)
	if not _sight(aim):
		return
	var gun: Array = GUNS[rec.get("weapon", "rifle")]
	Sfx.at(gun[3], main, muzzle, -2.0)
	var chance := clampf(0.62 - d * 0.008, 0.07, 0.55)
	if target is Player:
		chance *= 1.0 - clampf(Vector2(target.velocity.x, target.velocity.z).length() * 0.07, 0.0, 0.45)
		if target.vehicle:
			chance *= 0.5
	(model as Humanoid).recoil = 0.18
	if randf() < chance:
		var dmg: float = gun[0] * (1.4 if rec.kind == "heavy" else 1.0)
		if rec.get("weapon", "") == "shotgun":
			dmg *= clampf(1.4 - d / 25.0, 0.15, 1.0)
		if target is Player:
			target.hurt(dmg)
			main.hud.damage_from(global_position)
		else:
			target.damage(dmg * 2.2, aim, self)
	else:
		aim += Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.2), randf_range(-1.5, 1.5))
	main.fx.tracer(muzzle, aim)

func _physics_process(delta: float) -> void:
	if not main.playing():
		return
	if state == "dead":
		dead_t += delta
		if model is Humanoid:
			model.die(delta)
		else:
			model.rotation.z = minf(PI / 2, model.rotation.z + delta * 4.0)
		return
	think_t -= delta
	if think_t <= 0.0:
		think_t = 0.25 + randf() * 0.08
		if marker:
			marker.visible = main.quests.wants_talk(rec.kind)
		if faction in ["army", "reb", "wolf"]:
			_perceive(0.29)
		elif faction == "deer" and global_position.distance_to(main.player.global_position) < (7.0 if main.player.crouching else 22.0):
			state = "flee"
			state_t = 5.0
			last_seen = main.player.global_position
	if is_instance_valid(target) and ((target is NPC and target.state == "dead") or (target is Player and target.dead)):
		target = null
		if state == "combat" or state == "cover":
			state = "idle"
			detect = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	speed_now = 0.0
	var aiming := false
	var crouch := false
	var talking := false
	var working := false
	state_t -= delta
	match state:
		"idle", "patrol":
			var route: Array = rec.get("route", [])
			var pd := global_position.distance_to(main.player.global_position)
			var polite: bool = faction == "civ" and not main.player.dead and pd < (5.0 if rec.get("essential", false) else 2.8)
			hold_t -= delta
			if polite:
				_face(main.player.global_position, delta)
				talking = rec.get("essential", false)
			elif hold_t > 0.0:
				_face(hold_at, delta)
				talking = true
			elif route.size() > 1:
				var i := int(rec.get("wp", 0)) % route.size()
				if _move(route[i] + (rec.get("slot", Vector3.ZERO) as Vector3), rec.get("speed", 1.35), delta):
					rec.wp = i + 1
			elif rec.get("job", "") == "work":
				if global_position.distance_to(home) > 1.5:
					_move(home, 1.2, delta)
				else:
					working = true
			elif rec.get("job", "") == "chat":
				if _move(home, 1.2, delta):
					_face(rec.mate, delta)
					talking = true
			elif rec.get("static", false):
				# персонаж занят своими делами рядом с домом и возвращается после разговора
				if state_t <= 0.0:
					state_t = randf_range(5.0, 12.0)
					goal = home + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6))
				_move(goal, 0.8, delta)
			else:
				if state_t <= 0.0:
					state_t = randf_range(3.0, 10.0)
					goal = home + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
				_move(goal, 1.1 if faction != "wolf" else 2.0, delta)
		"search":
			if _move(last_seen, 2.4, delta):
				rotation.y += delta * 1.4
			aiming = true
			if state_t <= 0.0:
				state = "idle"
		"flee":
			var away := global_position - last_seen
			away.y = 0
			_move(global_position + away.normalized() * 10.0, 5.2 if faction == "deer" else 3.8, delta)
			if state_t <= 0.0:
				state = "idle"
				rec.pos = global_position
		"combat":
			if lost_t > 5.0 or not is_instance_valid(target):
				state = "search"
				state_t = 12.0
			elif faction == "wolf":
				var d := global_position.distance_to(target.global_position)
				if d > 1.7:
					_move(target.global_position, 5.6, delta)
				else:
					_face(target.global_position, delta)
					fire_t -= delta
					if fire_t <= 0.0:
						fire_t = 1.1
						Sfx.at("growl", main, global_position, 0.0, 40.0)
						if target is Player: target.hurt(12.0)
						else: target.damage(25.0, target.global_position + Vector3.UP, self)
			else:
				aiming = true
				var d := global_position.distance_to(target.global_position)
				if d > 34.0:
					_move(target.global_position, 3.4, delta)
				elif lost_t > 0.6:
					_move(last_seen, 2.6, delta)
				else:
					_face(target.global_position, delta)
				fire_t -= delta
				if fire_t <= 0.0 and lost_t < 0.5:
					_shoot()
					burst += 1
					var gun: Array = GUNS[rec.get("weapon", "rifle")]
					fire_t = 0.14
					if burst >= gun[1]:
						burst = 0
						fire_t = gun[2] * randf_range(0.7, 1.4)
		"cover":
			if _move(cover, 4.0, delta):
				crouch = fmod(state_t, 2.6) > 1.1
				aiming = not crouch
				_face(last_seen, delta)
				if aiming and is_instance_valid(target) and lost_t < 1.0:
					fire_t -= delta
					if fire_t <= 0.0:
						_shoot()
						fire_t = 0.35
			if state_t <= 0.0:
				state = "combat"
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 12.0 * delta
	var far := global_position.distance_squared_to(main.player.global_position) > 2025.0
	var g: float = main.world.height(global_position.x, global_position.z)
	if far and state in ["idle", "patrol"]:
		# далёкие NPC не считают столкновения
		global_position += Vector3(velocity.x, 0, velocity.z) * delta
		global_position.y = maxf(g, 1.23) if rec.has("route") else g
	else:
		move_and_slide()
		if global_position.y < g - 0.8:
			global_position.y = g
	rec.pos_now = global_position
	var near := global_position.distance_squared_to(main.player.global_position) < 1600.0
	if model is Humanoid:
		# вдали анимация обновляется редко, совсем далеко — не обновляется
		if near or (Engine.get_physics_frames() % 4 == 0 and global_position.distance_squared_to(main.player.global_position) < 8100.0):
			if working and speed_now == 0.0:
				model.work(delta if near else delta * 4.0)
			else:
				model.animate(delta if near else delta * 4.0, speed_now, aiming, crouch, talking)
	else:
		var ph := Time.get_ticks_msec() * 0.004 * speed_now
		for i in legs4.size():
			legs4[i].rotation.x = sin(ph + (PI if i in [1, 2] else 0.0)) * clampf(speed_now, 0.0, 1.0) * 0.6
