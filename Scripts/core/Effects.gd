class_name Effects
extends Node3D
## Трассеры, пыль от попаданий, гильзы и взрывы.

var tracer_mesh := BoxMesh.new()
var case_mesh := BoxMesh.new()
var bit := BoxMesh.new()
var mats := {}

func _ready() -> void:
	tracer_mesh.size = Vector3(0.012, 0.012, 1.0)
	tracer_mesh.material = _mat(Color(1.0, 0.85, 0.45))
	case_mesh.size = Vector3(0.012, 0.012, 0.035)
	case_mesh.material = _mat(Color(0.85, 0.65, 0.25))
	bit.size = Vector3.ONE * 0.06

func _mat(c: Color) -> StandardMaterial3D:
	if not mats.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		mats[c] = m
	return mats[c]

func _temp(mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	mi.global_position = pos
	return mi

func tracer(from: Vector3, to: Vector3) -> void:
	var len := from.distance_to(to)
	if len < 3.0:
		return
	var mi := _temp(tracer_mesh, from)
	var dir := (to - from) / len
	mi.look_at(to, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	mi.scale.z = minf(6.0, len * 0.4)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to - dir * 1.5, minf(0.12, len / 350.0))
	tw.tween_callback(mi.queue_free)

func casing(pos: Vector3, side: Vector3) -> void:
	var mi := _temp(case_mesh, pos)
	var end := pos + side * randf_range(0.4, 0.8) + Vector3(0, -1.2, 0)
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.global_position = pos.lerp(end, t) + Vector3(0, sin(t * PI) * 0.45, 0)
		mi.rotation = Vector3(t * 9.0, t * 5.0, 0), 0.0, 1.0, 0.45)
	tw.tween_callback(mi.queue_free)

func puff(pos: Vector3, color: Color, count := 7, size := 1.0, speed := 2.5) -> void:
	var p := CPUParticles3D.new()
	var m := bit.duplicate() as BoxMesh
	m.size *= size
	m.material = _mat(color)
	p.mesh = m
	p.amount = count
	p.lifetime = 0.45 * pow(size, 0.3)
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.3
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

func explosion(pos: Vector3) -> void:
	puff(pos, Color(1.0, 0.6, 0.1), 40, 7.0, 9.0)
	puff(pos, Color(0.12, 0.11, 0.1), 40, 9.0, 6.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 8.0
	l.omni_range = 30.0
	add_child(l)
	l.global_position = pos + Vector3.UP * 2.0
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.8)
	tw.tween_callback(l.queue_free)
	Sfx.at("explosion", self, pos, 10.0, 600.0)
