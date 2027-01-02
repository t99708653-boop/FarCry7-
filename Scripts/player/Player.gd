class_name Player
extends CharacterBody3D
## Персонаж от первого лица: клавиатура+мышь или геймпад, стрельба, плавание, фонарь.

var main: Node
var cam := Camera3D.new()
var weapons := WeaponSystem.new()
var shape := CollisionShape3D.new()
var torch := SpotLight3D.new()
var yaw := 0.0
var pitch := 0.0
var mouse_acc := Vector2.ZERO
var crouching := false
var pad_crouch := false
var pad_sprint := false
var sprint_moved := false
var vehicle: Node3D
var step_dist := 0.0
var hurt_t := 0.0
var shake := 0.0
var dead := false
var key_crouch := false
var key_sprint := false
## Короткая блокировка после меню, чтобы кнопка не сработала дважды.
var lock_t := 0.0
var toggle_t := 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.5
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	cam.fov = 75.0
	cam.near = 0.04
	cam.position.y = 1.65
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.top_level = true
	add_child(cam)
	weapons.player = self
	cam.add_child(weapons)
	torch.spot_range = 35.0
	torch.spot_angle = 30.0
	torch.light_energy = 3.0
	torch.visible = false
	cam.add_child(torch)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey:
		if e.is_action("crouch"): key_crouch = e.pressed
		if e.is_action("sprint"): key_sprint = e.pressed
	if dead or not main.playing() or lock_t > 0.0 or e.is_echo():
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# тачпад геймпада приходит как мышь — при игре с геймпада не крутим им камеру
		if not Game.pad_active:
			look(e.screen_relative)
		return
	if e is InputEventMouseButton and e.pressed and vehicle == null and not Game.pad_active:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle(1)
	if e.is_action_pressed("prev_weapon") and vehicle == null:
		cycle(-1)
	elif e.is_action_pressed("next_weapon") and vehicle == null and _once():
		cycle(1)
	elif e.is_action_pressed("holster") and vehicle == null and _once():
		weapons.toggle_holster()
	elif e.is_action_pressed("grenade") and vehicle == null and _once():
		throw_grenade()
	elif e.is_action_pressed("flash"):
		torch.visible = not torch.visible
		Sfx.play("ui")
	elif e.is_action_pressed("reload"):
		weapons.reload()
	elif e.is_action_pressed("inspect"):
		weapons.inspect()
	elif e.is_action_pressed("heal"):
		heal()
	elif not e is InputEventKey and e.is_action_pressed("crouch") and _once():
		pad_crouch = not pad_crouch
	elif not e is InputEventKey and e.is_action_pressed("sprint"):
		pad_sprint = true
	else:
		for i in 7:
			if e.is_action_pressed("slot%d" % (i + 1)):
				select(WeaponSystem.ORDER[i])

func _once() -> bool:
	if toggle_t > 0.0:
		return false
	toggle_t = 0.15
	return true

func throw_grenade() -> void:
	if int(Game.state.grenades) <= 0:
		Game.say("Гранат нет")
		return
	Game.state.grenades = int(Game.state.grenades) - 1
	var g := Grenade.new()
	g.main = main
	main.world.add_child(g)
	g.global_position = cam.global_position + forward() * 0.6
	g.vel = forward() * 15.0 + Vector3(0, 3.5, 0)
	Sfx.play("swing")

func look(rel: Vector2) -> void:
	var s: float = 0.0022 * Game.settings.sens * (cam.fov / 75.0)
	yaw -= rel.x * s
	pitch = clampf(pitch - rel.y * s * (-1.0 if Game.settings.invert else 1.0), -1.5, 1.5)
	mouse_acc += rel

## Правый стик: мёртвая зона и квадратичная кривая; на враге камера чуть замедляется.
func _pad_look(delta: float) -> void:
	var best := Vector2(Game.pad_axis(JOY_AXIS_RIGHT_X), Game.pad_axis(JOY_AXIS_RIGHT_Y))
	var len := best.length()
	var dz: float = Game.settings.dz_right
	if len < dz:
		return
	var k := pow(clampf((len - dz) / (1.0 - dz), 0.0, 1.0), 2.0)
	var out := best / len * k * float(Game.settings.pad_sens) * (cam.fov / 75.0) * delta
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + forward() * 70.0, 1 | 2, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h and h.collider is NPC and h.collider.hostile_to_player():
		out *= 0.55
	yaw -= out.x * 3.2
	pitch = clampf(pitch - out.y * 2.2 * (-1.0 if Game.settings.invert else 1.0), -1.5, 1.5)
	mouse_acc += out * 900.0

func cycle(dir: int) -> void:
	var owned: Array = WeaponSystem.ORDER.filter(func(w): return Game.state.weapons.has(w))
	var i := owned.find(weapons.id)
	select(owned[posmod(i + dir, owned.size())])

func select(w: String) -> void:
	if Game.state.weapons.has(w) and vehicle == null:
		weapons.equip(w)
		Game.state.weapon = WeaponSystem.ORDER.find(w)

func heal() -> void:
	if int(Game.state.medkits) > 0 and float(Game.state.hp) < Game.max_hp():
		Game.state.medkits = int(Game.state.medkits) - 1
		Game.state.hp = minf(Game.max_hp(), float(Game.state.hp) + 60.0)
		Sfx.play("pickup")
		Game.say("Аптечка использована")

func hurt(amount: float) -> void:
	if dead:
		return
	Game.state.hp = float(Game.state.hp) - amount
	hurt_t = 0.6
	shake = 0.03
	Sfx.play("hurt", -3.0)
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, 0.4, 0.7, 0.2)
	if float(Game.state.hp) <= 0.0:
		dead = true
		main.player_died()

func eye() -> Vector3:
	return global_position + Vector3(0, 1.1 if crouching else 1.65, 0)

func forward() -> Vector3:
	return -cam.global_basis.z

func shoot(data: Dictionary, muzzle: Vector3, ads: float) -> void:
	var space := get_world_3d().direct_space_state
	var moving := Vector2(velocity.x, velocity.z).length()
	var spread: float = data.spread * lerpf(1.0, 0.3, ads) * (1.0 + moving * 0.18) * (0.75 if crouching else 1.0)
	if int(data.pellets) > 1:
		spread = data.spread
	var from := cam.global_position
	for i in int(data.pellets):
		var dir := (forward() + cam.global_basis.x * randfn(0, spread * 0.6) + cam.global_basis.y * randfn(0, spread * 0.6)).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 400.0, 1 | 2, [get_rid()])
		var h := space.intersect_ray(q)
		var end := from + dir * 120.0
		if h:
			end = h.position
			var col: Object = h.collider
			if col.has_method("damage"):
				col.damage(data.dmg * (1.0 + 0.02 * (Game.level_num() - 1)), h.position, self)
				main.hud.hit_marker()
				main.fx.puff(h.position, Color(0.5, 0.05, 0.03))
			else:
				main.fx.puff(h.position, Color(0.55, 0.47, 0.36))
		if i % 3 == 0:
			main.fx.tracer(muzzle, end)
	pitch += data.kick * 0.011 * lerpf(1.0, 0.65, ads)
	yaw += randf_range(-0.005, 0.005) * data.kick
	shake = 0.006 * data.kick
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, 0.15 * data.kick, 0.2 * data.kick, 0.08)
	main.fx.casing(muzzle - forward() * 0.35, cam.global_basis.x)
	main.director.noise(global_position, 75.0)

func melee(dmg: float) -> void:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + forward() * 2.6, 1 | 2, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h and h.collider.has_method("damage"):
		var t: Object = h.collider
		var silent: bool = t is NPC and t.state != "combat" and crouching
		t.damage(dmg * (5.0 if silent else 1.0), h.position, self)
		Sfx.play("hit")
		main.hud.hit_marker()
		if silent:
			Game.say("Бесшумное устранение")

func _physics_process(delta: float) -> void:
	if dead or not main.playing():
		return
	if vehicle:
		global_position = vehicle.global_position + Vector3(0, 0.2, 0)
		return
	var input := Input.get_vector("left", "right", "forward", "back")
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	crouching = key_crouch or pad_crouch
	var cap: CapsuleShape3D = shape.shape
	var h := 1.2 if crouching else 1.8
	if not is_equal_approx(cap.height, h):
		cap.height = h
		shape.position.y = h / 2
	var water := global_position.y < -0.8
	# L3 можно нажать и до, и во время движения; бег выключается при остановке
	if input.y <= -0.3:
		sprint_moved = true
	elif sprint_moved:
		pad_sprint = false
		sprint_moved = false
	var sprint := (key_sprint or pad_sprint) and input.y < 0.0 and not crouching and weapons.ads < 0.5
	var speed := 2.2 if crouching else (7.0 if sprint else 4.2)
	if weapons.ads > 0.5:
		speed = minf(speed, 2.6)
	if water:
		speed = 2.4
	velocity.x = lerpf(velocity.x, dir.x * speed, minf(1.0, delta * 12.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, minf(1.0, delta * 12.0))
	if water:
		velocity.y = lerpf(velocity.y, (-1.15 - global_position.y) * 2.0 + (3.0 if Input.is_action_pressed("jump") else 0.0), delta * 5.0)
	elif is_on_floor():
		velocity.y = 5.4 if Input.is_action_just_pressed("jump") and lock_t <= 0.0 else 0.0
	else:
		velocity.y -= 14.0 * delta
	move_and_slide()
	var ground: float = main.world.height(global_position.x, global_position.z)
	if global_position.y < ground - 1.5:
		global_position.y = ground + 0.2
	global_position.x = clampf(global_position.x, -560.0, 560.0)
	global_position.z = clampf(global_position.z, -560.0, 560.0)
	var flat := Vector2(velocity.x, velocity.z).length()
	if (is_on_floor() or water) and flat > 1.0:
		step_dist += flat * delta
		if step_dist > (2.1 if sprint else 1.7):
			step_dist = 0.0
			var id := "splash" if global_position.y < 0.0 else ("step_road" if global_position.y < 1.4 else "step_grass")
			Sfx.play(id, -12.0 if crouching else -6.0)
			if not crouching:
				main.director.noise(global_position, 14.0 if sprint else 7.0, false)

func _process(delta: float) -> void:
	if not main.playing():
		return
	hurt_t = maxf(0.0, hurt_t - delta)
	lock_t -= delta
	toggle_t -= delta
	shake = move_toward(shake, 0.0, delta * 0.12)
	if not dead and float(Game.state.hp) < Game.max_hp() * 0.35:
		Game.state.hp = float(Game.state.hp) + delta * 2.0
	if not dead:
		_pad_look(delta)
	var jitter := Vector3(randf_range(-shake, shake), randf_range(-shake, shake), 0)
	if vehicle:
		cam.global_position = vehicle.global_transform * (vehicle.eye as Vector3)
		cam.global_basis = Basis(Vector3.UP, vehicle.rotation.y + yaw) * Basis(Vector3.RIGHT, pitch)
		weapons.visible = false
		mouse_acc = Vector2.ZERO
		return
	var base: Vector3 = get_global_transform_interpolated().origin
	var target_y := 1.05 if crouching else 1.65
	cam.position = Vector3(base.x, base.y + lerpf(cam.position.y - base.y, target_y, minf(1.0, delta * 12.0)), base.z)
	cam.rotation = Vector3(pitch, yaw, 0) + jitter
	var armed := not dead and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Game.pad_active)
	var aiming := armed and Input.is_action_pressed("aim")
	if armed and lock_t <= 0.0 and Input.is_action_pressed("fire"):
		weapons.try_fire(Input.is_action_just_pressed("fire"))
	weapons.reload_speed = 1.0 + (Game.level_num() - 1) * 0.05
	weapons.update(delta, aiming, Vector2(velocity.x, velocity.z).length(), mouse_acc)
	mouse_acc = Vector2.ZERO
	var zoom := 18.0 if weapons.id == "sniper" else (42.0 if weapons.id == "dmr" else 55.0)
	cam.fov = lerpf(75.0, zoom, weapons.ads)
