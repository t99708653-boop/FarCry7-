class_name Vehicle
extends CharacterBody3D
## Транспорт: управление игроком или езда по маршруту.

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
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.4, built.length)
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
	lights.position = Vector3(0, 1.2, -built.length / 2 - 0.1)
	lights.spot_range = 30.0
	lights.spot_angle = 35.0
	lights.light_energy = 2.5
	lights.visible = false
	add_child(lights)

func damage(amount: float, _at: Vector3, from: Object) -> void:
	if wreck:
		return
	hp -= amount
	if faction == "army" and from is Player:
		main.director.alert(global_position, 40.0, from.global_position)
	if hp <= 0.0:
		wreck = true
		speed = 0.0
		engine.stop()
		lights.visible = false
		main.fx.explosion(global_position + Vector3.UP)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.08, 0.07, 0.06)
		for mi in find_children("*", "MeshInstance3D", true, false):
			mi.material_override = m
		if driven:
			main.leave_vehicle()
			main.player.hurt(45.0)
		main.director.vehicle_destroyed(self)

func _physics_process(delta: float) -> void:
	if not main.playing():
		return
	var throttle := 0.0
	var steer := 0.0
	if wreck:
		pass
	elif driven:
		throttle = Input.get_axis("back", "forward")
		steer = Input.get_axis("right", "left")
		if Game.pad_active:
			var t := Input.get_action_strength("fire") - Input.get_action_strength("aim")
			if absf(t) > 0.1:
				throttle = t
		if Input.is_action_pressed("jump"):
			speed = move_toward(speed, 0.0, 22.0 * delta)
	elif route.size() > 1:
		var to: Vector3 = route[wp % route.size()] - global_position
		to.y = 0
		if to.length() < 7.0:
			wp += 1
		var diff := angle_difference(rotation.y, atan2(-to.x, -to.z))
		steer = clampf(diff * 2.0, -1.0, 1.0)
		throttle = 0.4 if absf(diff) < 0.8 else 0.18
		var ahead := global_position - global_basis.z * 6.0
		if main.player.global_position.distance_to(ahead) < 4.0:
			throttle = 0.0
			speed = move_toward(speed, 0.0, 20.0 * delta)
	var top := 17.0 if kind == "truck" else 23.0
	speed = move_toward(speed, throttle * (top if throttle > 0.0 else 7.0), (9.0 if throttle != 0.0 else 5.0) * delta)
	rotation.y += steer * delta * 1.5 * clampf(speed / 7.0, -1.0, 1.0)
	var fwd := -global_basis.z
	velocity = Vector3(fwd.x, 0, fwd.z).normalized() * speed
	var before := global_position
	move_and_slide()
	if get_slide_collision_count() > 0 and absf(speed) > 4.0:
		var moved := global_position.distance_to(before) / delta
		if moved < absf(speed) * 0.4:
			speed *= 0.3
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
	var running := not wreck and (driven or route.size() > 1)
	if running and not engine.playing:
		engine.play()
	elif not running and engine.playing:
		engine.stop()
	engine.pitch_scale = 0.8 + absf(speed) / 14.0
	engine.volume_db = linear_to_db(maxf(0.001, Game.settings.sfx)) - (4.0 if driven else 0.0)
	lights.visible = running and main.world.night_factor() > 0.4
	if absf(speed) > 5.0:
		for n in main.director.active.values():
			if n.state != "dead" and n.global_position.distance_to(global_position - global_basis.z * 2.2 * signf(speed)) < 1.9:
				n.damage(200.0, n.global_position, self if driven else null)
	if driven and global_position.y < -1.2:
		speed = move_toward(speed, 0.0, 30.0 * delta)
