class_name Vehicle
extends CharacterBody3D
## Транспорт: игрок за рулём, водители-NPC на маршрутах, стоянка. Далёкие машины упрощены.

var main: Node
var kind := "jeep"
var faction := "neutral"
var wheels: Array[Node3D] = []
var eye := Vector3.ZERO
var speed := 0.0
var hp := 300.0
var driven := false
var route: Array = []
var wp := 0
var quest := false
var wreck := false
var engine: AudioStreamPlayer3D
var lights: SpotLight3D
var driver: Humanoid
var driver_outfit := ""
var length := 4.0
var settle := 20
var blocked_t := 0.0
var dismounted := false

func setup(m: Node, k: String, pos: Vector3, col: Color) -> void:
	main = m
	kind = k
	hp = 450.0 if k == "truck" else 280.0
	collision_layer = 1
	collision_mask = 1 | 4
	var built := VehicleModels.build(k, col)
	add_child(built.root)
	wheels = built.wheels
	eye = built.eye
	length = built.length
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.4, length)
	cs.shape = box
	cs.position.y = 1.35
	add_child(cs)
	position = pos
	engine = AudioStreamPlayer3D.new()
	var s: AudioStreamWAV = Sfx.stream("engine").duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	engine.stream = s
	engine.max_distance = 90.0
	add_child(engine)
	lights = SpotLight3D.new()
	lights.position = Vector3(0, 1.2, -length / 2 - 0.1)
	lights.spot_range = 30.0
	lights.spot_angle = 35.0
	lights.light_energy = 2.5
	lights.visible = false
	add_child(lights)

## Сажает водителя и пускает по маршруту.
func drive(path: Array, start: int, outfit: String) -> void:
	route = path
	wp = (start + 1) % path.size()
	position = path[start % path.size()] + Vector3(0, 0.3, 0)
	var d: Vector3 = path[wp] - path[start % path.size()]
	rotation.y = atan2(-d.x, -d.z)
	set_driver(outfit)

func set_driver(outfit: String) -> void:
	driver_outfit = outfit
	if driver:
		driver.queue_free()
		driver = null
	if outfit == "":
		return
	driver = Humanoid.new()
	add_child(driver)
	driver.build(outfit, false)
	driver.sit()
	driver.position = Vector3(eye.x, eye.y - 1.48, eye.z + 0.05)

## Водитель выходит из машины пешим NPC.
func _eject(hostile: bool) -> void:
	if driver_outfit == "":
		return
	var at := global_position - global_basis.x * 2.4 + Vector3(0, 0.3, 0)
	var r: Dictionary = main.director.add("soldier" if hostile else "civ", "army" if hostile else "civ", driver_outfit, at, {"temp": true})
	if not hostile:
		main.director.spawn_now(r).hear(main.player.global_position)
	set_driver("")

func damage(amount: float, _at: Vector3, from: Object) -> void:
	if wreck:
		return
	hp -= amount
	if faction == "army" and from is Player:
		main.director.alert(global_position, 40.0, from.global_position)
		dismount()
	if hp <= 0.0:
		wreck = true
		speed = 0.0
		route = []
		engine.stop()
		lights.visible = false
		set_driver("")
		main.fx.explosion(global_position + Vector3.UP)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.08, 0.07, 0.06)
		for mi in find_children("*", "MeshInstance3D", true, false):
			mi.material_override = m
		if driven:
			main.leave_vehicle()
			main.player.hurt(45.0)
		main.director.vehicle_destroyed(self)

## Военные выпрыгивают из кузова.
func dismount() -> void:
	if dismounted or quest or faction != "army" or route.is_empty():
		return
	dismounted = true
	for i in 2:
		var at := global_position + global_basis.x * (2.6 if i == 0 else -2.6) + global_basis.z * 1.5 + Vector3(0, 0.4, 0)
		main.director.add("soldier", "army", "soldier", at, {"temp": true, "weapon": ["rifle", "smg"][i]})

## Что-то прямо по курсу: игрок, человек или другая машина.
func _obstacle() -> bool:
	var fwd := -global_basis.z
	var reach := length / 2 + 2.0 + absf(speed) * 0.5
	var things: Array = [main.player]
	things.append_array(main.director.active.values())
	things.append_array(main.director.vehicles)
	for o in things:
		if o == self or not is_instance_valid(o) or (o is NPC and o.state == "dead") or (o is Player and o.vehicle != null):
			continue
		var to: Vector3 = o.global_position - global_position
		var ahead := to.dot(fwd)
		if ahead > 0.0 and ahead < reach + (2.0 if o is Vehicle else 0.0) and absf(to.dot(global_basis.x)) < 1.9:
			return true
	return false

## Дешёвое движение вдали: без физики, точно по маршруту.
func _far_step(delta: float) -> void:
	var to: Vector3 = route[wp % route.size()] - global_position
	var step := 9.0 * delta
	if Vector2(to.x, to.z).length() <= step:
		wp = (wp + 1) % route.size()
	else:
		global_position += to.normalized() * step
		rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	speed = 9.0

func _physics_process(delta: float) -> void:
	if not main.playing():
		return
	var pd := global_position.distance_to(main.player.global_position)
	var auto := not driven and not wreck and route.size() > 1
	visible = pd < float(Game.settings.distance) + 40.0
	if auto and pd > 110.0:
		engine.stop()
		lights.visible = false
		_far_step(delta)
		return
	if not auto and not driven:
		# стоящая машина не тратит ресурсы, когда уже опустилась на землю
		if settle <= 0 and absf(speed) < 0.1:
			if engine.playing:
				engine.stop()
			lights.visible = false
			return
		settle -= 1
	var throttle := 0.0
	var steer := 0.0
	if wreck:
		pass
	elif driven:
		settle = 40
		throttle = Input.get_axis("back", "forward")
		steer = Input.get_axis("right", "left")
		if Game.pad_active:
			var t := Input.get_action_strength("fire") - Input.get_action_strength("aim")
			if absf(t) > 0.1:
				throttle = t
		if Input.is_action_pressed("jump"):
			speed = move_toward(speed, 0.0, 22.0 * delta)
	elif auto:
		var to: Vector3 = route[wp % route.size()] - global_position
		to.y = 0
		if to.length() < 5.5:
			wp = (wp + 1) % route.size()
		var diff := angle_difference(rotation.y, atan2(-to.x, -to.z))
		steer = clampf(diff * 2.2, -1.0, 1.0)
		throttle = 0.45 if absf(diff) < 0.5 else 0.16
		if faction == "army" and pd < 22.0 and not dismounted:
			dismount()
		if _obstacle():
			throttle = 0.0
			speed = move_toward(speed, 0.0, 24.0 * delta)
			blocked_t += delta
			# затор, который игрок не видит вблизи, рассасывается
			if blocked_t > 8.0 and pd > 25.0:
				global_position = route[(wp + 2) % route.size()] + Vector3(0, 0.3, 0)
				wp = (wp + 3) % route.size()
				blocked_t = 0.0
		else:
			blocked_t = maxf(0.0, blocked_t - delta)
	var top := 17.0 if kind == "truck" else 23.0
	speed = move_toward(speed, throttle * (top if throttle > 0.0 else 7.0), (9.0 if throttle != 0.0 else 5.0) * delta)
	var turn := clampf(speed / (3.5 if auto else 7.0), -1.0, 1.0)
	rotation.y += steer * delta * (2.2 if auto else 1.5) * turn
	var fwd := -global_basis.z
	velocity = Vector3(fwd.x, 0, fwd.z).normalized() * speed
	var before := global_position
	move_and_slide()
	if get_slide_collision_count() > 0 and absf(speed) > 4.0:
		if global_position.distance_to(before) / delta < absf(speed) * 0.4:
			speed *= 0.3
			if auto and pd > 30.0:
				global_position = route[wp % route.size()] + Vector3(0, 0.3, 0)
	var from := global_position + Vector3(0, 2.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 8, 0), 1, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var ground: float = main.world.height(global_position.x, global_position.z)
	var y := maxf(ground, h.position.y if h and h.position.y < global_position.y + 1.0 else ground)
	global_position.y = lerpf(global_position.y, maxf(y, -1.6), minf(1.0, delta * 10.0))
	var f := Vector3(fwd.x, 0, fwd.z).normalized()
	var front: float = main.world.height(global_position.x + f.x * 2.0, global_position.z + f.z * 2.0)
	var back: float = main.world.height(global_position.x - f.x * 2.0, global_position.z - f.z * 2.0)
	var on_ground := absf(global_position.y - ground) < 0.6
	rotation.x = lerpf(rotation.x, atan2(front - back, 4.0) if on_ground else 0.0, minf(1.0, delta * 6.0))
	for w in wheels:
		w.rotate_x(-speed * delta / 0.48)
	var running := not wreck and (driven or auto)
	if running and not engine.playing:
		engine.play()
	elif not running and engine.playing:
		engine.stop()
	engine.pitch_scale = 0.8 + absf(speed) / 14.0
	engine.volume_db = linear_to_db(maxf(0.001, Game.settings.sfx)) - (4.0 if driven else 0.0)
	lights.visible = running and pd < 90.0 and main.world.night_factor() > 0.4
	if driven and absf(speed) > 5.0:
		for n in main.director.active.values():
			if n.state != "dead" and n.global_position.distance_to(global_position - global_basis.z * 2.2 * signf(speed)) < 1.9:
				n.damage(200.0, n.global_position, self)
	if driven and global_position.y < -1.2:
		speed = move_toward(speed, 0.0, 30.0 * delta)
