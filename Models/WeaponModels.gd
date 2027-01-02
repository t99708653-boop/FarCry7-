class_name WeaponModels
extends RefCounted
## 3D-модели оружия: корпус, магазин и подвижная часть (затвор/цевьё) раздельно.

const STEEL := Color(0.22, 0.23, 0.25)
const BLACK := Color(0.09, 0.09, 0.1)
const WOOD := Color(0.4, 0.22, 0.1)
const TAN := Color(0.42, 0.36, 0.24)
static var _world := {}

static func metal() -> Material:
	return MeshKit.material("detail", 0.4, 0.55)

## Возвращает {body, mag, slide, muzzle, mag_pos, grip, fore, sight}.
static func parts(id: String) -> Dictionary:
	var b := MeshKit.new()
	var m := MeshKit.new()
	var s := MeshKit.new()
	var r := {"muzzle": Vector3(0, 0.02, -0.5), "mag_pos": Vector3(0, -0.07, -0.08),
		"grip": Vector3(0, -0.08, 0.06), "fore": Vector3(0, -0.04, -0.25), "sight": 0.075}
	match id:
		"machete":
			b.tube(Vector3(0, -0.02, 0.12), Vector3(0, 0, -0.02), 0.022, 0.024, WOOD, 8)
			b.box(Vector3(0, 0, -0.03), Vector3(0.03, 0.08, 0.02), BLACK)
			b.box(Vector3(0, 0.005, -0.25), Vector3(0.008, 0.062, 0.42), Color(0.6, 0.63, 0.66))
			b.box(Vector3(0, 0.02, -0.47), Vector3(0.008, 0.05, 0.08), Color(0.6, 0.63, 0.66), Vector3(0.45, 0, 0))
			b.box(Vector3(0, -0.027, -0.25), Vector3(0.009, 0.008, 0.42), Color(0.9, 0.92, 0.95))
			r.grip = Vector3(0, -0.01, 0.06)
			r.fore = Vector3(-0.3, -0.25, -0.1)
		"pistol":
			b.box(Vector3(0, -0.005, -0.05), Vector3(0.034, 0.035, 0.19), STEEL)
			b.box(Vector3(0, -0.075, 0.035), Vector3(0.034, 0.12, 0.05), BLACK, Vector3(-0.22, 0, 0))
			b.box(Vector3(0, -0.04, -0.025), Vector3(0.01, 0.008, 0.07), BLACK)
			b.tube(Vector3(0, 0.025, -0.14), Vector3(0, 0.025, -0.175), 0.009, 0.009, BLACK, 8)
			s.box(Vector3(0, 0.032, -0.045), Vector3(0.038, 0.042, 0.21), BLACK)
			s.box(Vector3(0, 0.06, -0.14), Vector3(0.006, 0.014, 0.01), STEEL)
			for x in [-0.009, 0.009]:
				s.box(Vector3(x, 0.06, 0.045), Vector3(0.007, 0.014, 0.012), STEEL)
			for i in 4:
				s.box(Vector3(0, 0.032, 0.02 + i * 0.012), Vector3(0.041, 0.035, 0.004), STEEL)
			m.box(Vector3(0, -0.02, 0), Vector3(0.028, 0.11, 0.038), STEEL, Vector3(-0.22, 0, 0))
			m.box(Vector3(0, -0.078, 0.013), Vector3(0.038, 0.014, 0.052), BLACK, Vector3(-0.22, 0, 0))
			r.muzzle = Vector3(0, 0.025, -0.18)
			r.mag_pos = Vector3(0, -0.05, 0.03)
			r.fore = Vector3(-0.03, -0.09, 0.05)
			r.sight = 0.066
		"rifle", "smg":
			var small := id == "smg"
			var body_col := STEEL if not small else TAN
			b.box(Vector3(0, 0, -0.05), Vector3(0.05, 0.08, 0.28), body_col)
			b.box(Vector3(0, 0.048, -0.05), Vector3(0.036, 0.022, 0.24), BLACK)
			b.box(Vector3(0, -0.08, 0.07), Vector3(0.034, 0.11, 0.045), BLACK, Vector3(-0.28, 0, 0))
			var bl := 0.34 if not small else 0.14
			b.tube(Vector3(0, 0.015, -0.18), Vector3(0, 0.015, -0.18 - bl), 0.012, 0.012, BLACK, 8)
			b.box(Vector3(0, 0, -0.27 if not small else -0.23), Vector3(0.052, 0.055, 0.17 if not small else 0.08), WOOD if not small else BLACK)
			if small:
				b.box(Vector3(0, 0.01, 0.17), Vector3(0.012, 0.012, 0.17), BLACK)
				b.box(Vector3(0, -0.01, 0.255), Vector3(0.03, 0.09, 0.015), BLACK)
			else:
				b.box(Vector3(0, -0.018, 0.2), Vector3(0.04, 0.075, 0.23), WOOD, Vector3(-0.12, 0, 0))
				b.box(Vector3(0, 0.04, -0.28), Vector3(0.03, 0.025, 0.18), WOOD)
			b.box(Vector3(0, 0.075, -0.18 - bl * 0.8), Vector3(0.008, 0.06, 0.012), BLACK)
			for x in [-0.012, 0.012]:
				b.box(Vector3(x, 0.07, 0.06), Vector3(0.008, 0.026, 0.014), BLACK)
			s.box(Vector3(0.033, 0.022, -0.01), Vector3(0.022, 0.016, 0.035), Color(0.55, 0.56, 0.58))
			if small:
				m.box(Vector3(0, -0.08, 0), Vector3(0.028, 0.17, 0.04), BLACK)
			else:
				for i in 4:
					m.box(Vector3(0, -0.03 - i * 0.045, -i * i * 0.006), Vector3(0.032, 0.055, 0.065), Color(0.16, 0.13, 0.11), Vector3(i * 0.13, 0, 0))
			r.muzzle = Vector3(0, 0.015, -0.19 - bl)
			r.mag_pos = Vector3(0, -0.035, -0.1)
			r.fore = Vector3(0, -0.035, -0.27 if not small else -0.22)
			r.sight = 0.085
		"shotgun":
			b.box(Vector3(0, 0, 0), Vector3(0.05, 0.085, 0.2), STEEL)
			b.tube(Vector3(0, 0.025, -0.1), Vector3(0, 0.025, -0.62), 0.017, 0.017, BLACK, 10)
			b.tube(Vector3(0, -0.018, -0.1), Vector3(0, -0.018, -0.52), 0.015, 0.015, STEEL, 10)
			b.box(Vector3(0, -0.04, 0.2), Vector3(0.044, 0.08, 0.28), WOOD, Vector3(-0.22, 0, 0))
			b.box(Vector3(0, -0.07, 0.08), Vector3(0.036, 0.08, 0.05), WOOD, Vector3(-0.4, 0, 0))
			b.ball(Vector3(0, 0.048, -0.6), Vector3.ONE * 0.007, Color(0.9, 0.7, 0.2), 6, 4)
			s.tube(Vector3(0, -0.018, -0.22), Vector3(0, -0.018, -0.38), 0.03, 0.03, WOOD, 10)
			for i in 5:
				s.tube(Vector3(0, -0.018, -0.24 - i * 0.027), Vector3(0, -0.018, -0.25 - i * 0.027), 0.033, 0.033, BLACK, 10)
			m.tube(Vector3(0, 0, 0.03), Vector3(0, 0, -0.035), 0.014, 0.014, Color(0.7, 0.1, 0.08), 8)
			m.tube(Vector3(0, 0, 0.045), Vector3(0, 0, 0.03), 0.015, 0.015, Color(0.8, 0.62, 0.2), 8)
			r.muzzle = Vector3(0, 0.025, -0.63)
			r.mag_pos = Vector3(0, -0.055, -0.02)
			r.fore = Vector3(0, -0.04, -0.3)
			r.sight = 0.052
		"dmr", "sniper":
			var sn := id == "sniper"
			var col := Color(0.24, 0.3, 0.2) if sn else WOOD
			b.box(Vector3(0, -0.01, -0.05), Vector3(0.046, 0.065, 0.4), col)
			b.box(Vector3(0, -0.035, 0.24), Vector3(0.044, 0.085, 0.25), col, Vector3(-0.14, 0, 0))
			b.box(Vector3(0, -0.075, 0.08), Vector3(0.034, 0.09, 0.045), BLACK, Vector3(-0.3, 0, 0))
			b.box(Vector3(0, 0.032, -0.03), Vector3(0.036, 0.036, 0.22), STEEL)
			b.tube(Vector3(0, 0.03, -0.14), Vector3(0, 0.03, -0.75 if sn else -0.66), 0.013, 0.012, BLACK, 8)
			if sn:
				b.box(Vector3(0, 0.03, -0.76), Vector3(0.04, 0.03, 0.06), BLACK)
			b.tube(Vector3(0, 0.1, 0.07), Vector3(0, 0.1, -0.17), 0.024, 0.024, BLACK, 10, false)
			b.tube(Vector3(0, 0.1, -0.17), Vector3(0, 0.1, -0.23), 0.024, 0.036, BLACK, 10, false)
			b.tube(Vector3(0, 0.1, 0.07), Vector3(0, 0.1, 0.11), 0.024, 0.03, BLACK, 10, false)
			for z in [0.03, -0.12]:
				b.box(Vector3(0, 0.065, z), Vector3(0.014, 0.04, 0.02), BLACK)
			s.tube(Vector3(0.02, 0.035, 0.04), Vector3(0.075, 0.015, 0.05), 0.007, 0.007, STEEL, 6)
			s.ball(Vector3(0.08, 0.012, 0.052), Vector3.ONE * 0.014, STEEL, 6, 4)
			m.box(Vector3(0, -0.035, 0), Vector3(0.032, 0.07, 0.075), BLACK)
			r.muzzle = Vector3(0, 0.03, -0.8 if sn else -0.67)
			r.mag_pos = Vector3(0, -0.04, -0.07)
			r.fore = Vector3(0, -0.045, -0.24)
			r.sight = 0.1
	r["body"] = b.node(metal())
	r["mag"] = m.node(metal())
	r["slide"] = s.node(metal())
	return r

## Упрощённая модель для рук NPC.
static func world_model(id: String) -> MeshInstance3D:
	if not _world.has(id):
		var p := parts(id)
		var st := MeshKit.new()
		for key in ["body", "mag", "slide"]:
			var mesh: ArrayMesh = p[key].mesh
			if mesh.get_surface_count() > 0:
				var a := mesh.surface_get_arrays(0)
				var off: Vector3 = p.mag_pos if key == "mag" else Vector3.ZERO
				for vert in a[Mesh.ARRAY_VERTEX]:
					st.v.append(vert + off)
				st.n.append_array(a[Mesh.ARRAY_NORMAL])
				st.c.append_array(a[Mesh.ARRAY_COLOR])
			p[key].free()
		_world[id] = st.mesh(metal())
	var mi := MeshInstance3D.new()
	mi.mesh = _world[id]
	mi.visibility_range_end = 90.0
	return mi
