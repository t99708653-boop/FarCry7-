class_name Drops
extends Node3D
## Оружие, лежащее на земле. Сохраняется вместе с игрой и не исчезает само.

var items: Array = []  # {node, weapon, ammo, pos}

func load_state() -> void:
	for d in Game.state.drops:
		_make(d[0], Vector3(d[1], d[2], d[3]), int(d[4]))

func _make(weapon: String, pos: Vector3, ammo: int) -> void:
	var root := Node3D.new()
	var model := WeaponModels.world_model(weapon)
	model.rotation = Vector3(0, randf() * TAU, PI / 2)
	model.scale = Vector3.ONE * 1.25
	model.position.y = 0.08
	root.add_child(model)
	var k := MeshKit.new()
	k.tube(Vector3(0, 0.55, 0), Vector3(0, 0.7, 0), 0.0, 0.07, Color(1.0, 0.7, 0.2), 4)
	k.tube(Vector3(0, 0.7, 0), Vector3(0, 0.85, 0), 0.07, 0.0, Color(1.0, 0.7, 0.2), 4)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mark := k.node(m)
	mark.visibility_range_end = 40.0
	root.add_child(mark)
	root.position = pos
	add_child(root)
	items.append({"node": root, "weapon": weapon, "ammo": ammo, "pos": pos})

func add(weapon: String, pos: Vector3, ammo: int) -> void:
	if weapon == "" or weapon == "machete":
		return
	_make(weapon, pos, ammo)
	# предел памяти: убирается только самое старое и далёкое от игрока
	if items.size() > 60:
		for i in items.size():
			if items[i].pos.distance_to(pos) > 150.0:
				items[i].node.queue_free()
				items.remove_at(i)
				break
	_store()

func remove(item: Dictionary) -> void:
	item.node.queue_free()
	items.erase(item)
	_store()

func nearest(pos: Vector3, radius: float) -> Dictionary:
	var best := {}
	for it in items:
		var d: float = pos.distance_to(it.pos)
		if d < radius:
			radius = d
			best = it
	return best

func _store() -> void:
	Game.state.drops = items.map(func(i): return [i.weapon, i.pos.x, i.pos.y, i.pos.z, i.ammo])
