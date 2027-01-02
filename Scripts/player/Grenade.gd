class_name Grenade
extends Node3D
## Осколочная граната: полёт с отскоками и взрыв по площади.

var main: Node
var vel := Vector3.ZERO
var fuse := 2.4

func _ready() -> void:
	var k := MeshKit.new()
	k.ball(Vector3.ZERO, Vector3(0.07, 0.085, 0.07), Color(0.22, 0.27, 0.14), 8, 6)
	k.box(Vector3(0, 0.1, 0), Vector3(0.04, 0.04, 0.04), Color(0.5, 0.5, 0.5))
	add_child(k.node())

func _physics_process(delta: float) -> void:
	vel.y -= 13.0 * delta
	var to := global_position + vel * delta
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, 1))
	if h:
		vel = vel.bounce(h.normal) * 0.4
		global_position = h.position + h.normal * 0.08
	else:
		global_position = to
	rotate_x(delta * 9.0)
	fuse -= delta
	if fuse <= 0.0:
		explode()

func explode() -> void:
	var at := global_position
	main.fx.explosion(at)
	for n in main.director.active.values():
		var d: float = n.global_position.distance_to(at)
		if d < 8.0 and n.state != "dead":
			n.damage(260.0 * (1.0 - d / 9.0), n.global_position + Vector3.UP, main.player)
	for v in main.director.vehicles:
		if is_instance_valid(v) and v.global_position.distance_to(at) < 8.0:
			v.damage(220.0, at, main.player)
	var pd: float = main.player.global_position.distance_to(at)
	if pd < 6.0:
		main.player.hurt(55.0 * (1.0 - pd / 7.0))
	main.director.noise(at, 130.0)
	queue_free()
