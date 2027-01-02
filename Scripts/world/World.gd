class_name World
extends Node3D
## Открытый мир: рельеф с LOD, вода, дороги, растительность, поселения, небо и погода.

const SIZE := 1200.0
const STEP := 4.0
const N := 301
const CHUNK := 20

var heights := PackedFloat32Array()
var road_w := PackedFloat32Array()
var roads: Array = []
var river: Array = []
var covers: Array[Vector3] = []
var pickups: Array = []  # {node, type, id, pos}
var terrain_mat: ShaderMaterial
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var rain: CPUParticles3D
var grass: MultiMeshInstance3D
var weather := "clear"
var weather_t := 90.0
var fog_now := 0.002
var rain_now := 0.0
var grass_at := Vector3(1e9, 0, 0)
var noise := FastNoiseLite.new()
var big := FastNoiseLite.new()
var lamps: Array[OmniLight3D] = []
var graph := Roads.new()
var signs: Array = []
## Места парковки: [позиция, угол].
var parking: Array = []

func _ready() -> void:
	noise.seed = 1312
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	big.seed = 77
	big.frequency = 0.0028
	for r in Game.level.roads:
		var line: Array = []
		for p in r:
			line.append(Vector2(p[0], p[1]))
		roads.append(line)
	for p in Game.level.river:
		river.append(Vector2(p[0], p[1]))
	_gen_heights()
	_build_terrain()
	_build_water()
	graph.build(roads)
	_build_places()
	_build_bridges()
	_build_road_surface()
	_build_infrastructure()
	_build_vegetation()
	_build_sky()
	_build_pickups()

# ---------- рельеф ----------

static func seg_dist(p: Vector2, line: Array) -> Array:
	var best := 1e9
	var at := Vector2.ZERO
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := p.distance_to(q)
		if d < best:
			best = d
			at = q
	return [best, at]

func _base(x: float, z: float) -> float:
	var h := 8.0 + big.get_noise_2d(x, z) * 16.0
	var edge := maxf(absf(x), absf(z))
	var m := smoothstep(440.0, 590.0, edge)
	h += m * (60.0 + noise.get_noise_2d(x * 1.7, z * 1.7) * 45.0)
	# горный отрог в центре-востоке
	var ridge := Vector2(x - 190.0, (z + 230.0) * 0.6).length()
	h += maxf(0.0, 1.0 - ridge / 120.0) * 38.0
	return maxf(h, 2.5)

func _gen_heights() -> void:
	heights.resize(N * N)
	road_w.resize(N * N)
	var lake: Dictionary = Game.level.lake
	var lc := Vector2(lake.x, lake.z)
	for j in N:
		for i in N:
			var x := i * STEP - SIZE / 2
			var z := j * STEP - SIZE / 2
			var p := Vector2(x, z)
			var h := _base(x, z) + noise.get_noise_2d(x, z) * 3.5
			var rw := 0.0
			for r in roads:
				var s := World.seg_dist(p, r)
				if s[0] < 16.0:
					var q: Vector2 = s[1]
					h = lerpf(h, _base(q.x, q.y), 1.0 - smoothstep(5.0, 16.0, s[0]))
					rw = maxf(rw, 1.0 - smoothstep(3.0, 7.0, s[0]))
			for pl in Game.level.places:
				var d := p.distance_to(Vector2(pl.x, pl.z))
				if d < pl.r * 1.6:
					var target := maxf(_base(pl.x, pl.z), 3.0)
					h = lerpf(h, target, 1.0 - smoothstep(pl.r * 0.9, pl.r * 1.6, d))
			var rd: float = World.seg_dist(p, river)[0] + noise.get_noise_2d(x * 3.0, z * 3.0) * 4.0
			if rd < 34.0:
				h = lerpf(h, -2.6, 1.0 - smoothstep(9.0, 34.0, rd))
			var ld := p.distance_to(lc) / float(lake.r)
			if ld < 1.4:
				h = lerpf(h, -4.0, 1.0 - smoothstep(0.65, 1.4, ld))
			heights[j * N + i] = h
			road_w[j * N + i] = rw

func height(x: float, z: float) -> float:
	var fx := clampf((x + SIZE / 2) / STEP, 0.0, N - 1.001)
	var fz := clampf((z + SIZE / 2) / STEP, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var w := fz - j
	var a := heights[j * N + i]
	var b := heights[j * N + i + 1]
	var c := heights[(j + 1) * N + i]
	var d := heights[(j + 1) * N + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), w)

func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)

func _h(i: int, j: int) -> float:
	return heights[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]

func _vcolor(i: int, j: int) -> Color:
	var h := _h(i, j)
	var x := i * STEP - SIZE / 2
	var z := j * STEP - SIZE / 2
	var tint := noise.get_noise_2d(x * 2.3 + 500.0, z * 2.3)
	var col := Color(0.34, 0.43, 0.17).lerp(Color(0.5, 0.45, 0.2), clampf(tint * 2.0, 0.0, 1.0))
	var dirt := 0.0
	var rw := road_w[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]
	if rw > 0.0:
		col = col.lerp(Color(0.5, 0.39, 0.27), rw)
		dirt = rw
	if h < 1.3:
		col = Color(0.62, 0.54, 0.38)
		dirt = 1.0
	if h > 34.0:
		var k := smoothstep(34.0, 46.0, h)
		col = col.lerp(Color(0.48, 0.45, 0.42), k)
		dirt = maxf(dirt, k)
	if h > 66.0:
		col = col.lerp(Color(0.95, 0.97, 1.0), smoothstep(66.0, 74.0, h))
		dirt = 1.0
	col.a = dirt
	return col

func _chunk_mesh(ci: int, cj: int, step: int, origin: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var count := CHUNK / step + 1
	for b in count:
		for a in count:
			var i := ci * CHUNK + a * step
			var j := cj * CHUNK + b * step
			verts.append(Vector3(i * STEP - SIZE / 2, _h(i, j), j * STEP - SIZE / 2) - origin)
			norms.append(Vector3(_h(i - step, j) - _h(i + step, j), 2.0 * step * STEP, _h(i, j - step) - _h(i, j + step)).normalized())
			cols.append(_vcolor(i, j))
	for b in count - 1:
		for a in count - 1:
			var k := b * count + a
			idx.append_array(PackedInt32Array([k, k + 1, k + count, k + 1, k + count + 1, k + count]))
	if step > 1:
		# «юбка» закрывает щели между уровнями детализации
		var edge: Array = []
		for a in count: edge.append(a)
		for b in range(1, count): edge.append(b * count + count - 1)
		for a in range(count - 2, -1, -1): edge.append((count - 1) * count + a)
		for b in range(count - 2, -1, -1): edge.append(b * count)
		for e in edge.size() - 1:
			var p: int = edge[e]
			var q: int = edge[e + 1]
			var base := verts.size()
			for src in [p, q]:
				verts.append(verts[src] - Vector3(0, 6, 0))
				norms.append(norms[src])
				cols.append(cols[src])
			idx.append_array(PackedInt32Array([p, base, q, q, base, base + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, terrain_mat)
	return m

func _build_terrain() -> void:
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://Materials/terrain.gdshader")
	for t in ["grass", "dirt", "rock"]:
		terrain_mat.set_shader_parameter(t + "_tex", load("res://Textures/%s.png" % t))
	var count := (N - 1) / CHUNK
	for cj in count:
		for ci in count:
			var origin := Vector3((ci + 0.5) * CHUNK * STEP - SIZE / 2, 0, (cj + 0.5) * CHUNK * STEP - SIZE / 2)
			for lod in 2:
				var mi := MeshInstance3D.new()
				mi.mesh = _chunk_mesh(ci, cj, 1 if lod == 0 else 5, origin)
				mi.position = origin
				if lod == 0:
					mi.visibility_range_end = 190.0
				else:
					mi.visibility_range_begin = 190.0
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	var data := PackedFloat32Array()
	data.resize(N * N)
	for k in N * N:
		data[k] = heights[k] / STEP
	shape.map_data = data
	cs.shape = shape
	cs.scale = Vector3.ONE * STEP
	body.add_child(cs)
	add_child(body)

func _build_water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://Materials/water.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_bridges() -> void:
	var k := MeshKit.new()
	for r in roads:
		for s in r.size() - 1:
			var a: Vector2 = r[s]
			var b: Vector2 = r[s + 1]
			var len := a.distance_to(b)
			var dir := (b - a) / len
			var yaw := atan2(dir.x, dir.y)
			var t := 0.0
			while t < len:
				var p := a + dir * t
				if height(p.x, p.y) < 1.2:
					k.box(Vector3(p.x, 1.05, p.y), Vector3(7.0, 0.35, 3.1), PropModels.WOOD, Vector3(0, yaw, 0), true)
					for side in [-3.4, 3.4]:
						var o := Vector3(p.x, 0, p.y) + Basis(Vector3.UP, yaw) * Vector3(side, 0, 0)
						k.box(o + Vector3(0, 1.75, 0), Vector3(0.12, 0.12, 3.1), PropModels.DARK, Vector3(0, yaw, 0))
						k.box(o + Vector3(0, -0.2, 0), Vector3(0.3, 3.8, 0.3), PropModels.DARK)
				t += 3.0
	add_child(k.body(null, 400.0))

# ---------- поселения ----------

func _campfire(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = 13.0
	l.position = p + Vector3(0, 1.4, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	add_child(l)
	lamps.append(l)
	var k := MeshKit.new()
	for i in 6:
		var a := i * TAU / 6
		k.tube(p + Vector3(cos(a), 0.05, sin(a)) * 0.6, p + Vector3(0, 0.4, 0), 0.08, 0.05, PropModels.DARK, 5)
	add_child(k.node())
	var glow := MeshKit.new()
	glow.tube(p + Vector3(0, 0.1, 0), p + Vector3(0, 0.75, 0), 0.22, 0.01, Color(1.0, 0.55, 0.1), 7)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(glow.node(m))

func near_road(p: Vector3, dist: float) -> bool:
	var q := Vector2(p.x, p.z)
	for r in roads:
		if World.seg_dist(q, r)[0] < dist:
			return true
	return false

## Углы, под которыми дороги пересекают ограду: там нужны ворота.
func _gates(c: Vector3, r: float) -> Array:
	var out := [PI / 2, -PI / 2]
	for line in roads:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var steps := int(a.distance_to(b) / 2.0) + 1
			for s in steps + 1:
				var p := a.lerp(b, float(s) / steps) - Vector2(c.x, c.z)
				if absf(p.length() - r) < 1.5:
					out.append(atan2(p.y, p.x))
	return out

func _fence(k: MeshKit, c: Vector3, r: float, gates: Array) -> void:
	var count := int(TAU * r / 3.2)
	for i in count:
		var a := TAU * i / count
		var skip := false
		for g in gates:
			if absf(angle_difference(a, g)) < 6.5 / r:
				skip = true
		if skip:
			continue
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = height(p.x, p.z)
		k.box(p + Vector3(0, 1.1, 0), Vector3(3.15, 2.4, 0.18), PropModels.CONCRETE, Vector3(0, -a + PI / 2, 0), true)
		k.box(p + Vector3(0, 2.45, 0), Vector3(3.15, 0.08, 0.08), PropModels.DARK, Vector3(0, -a + PI / 2, 0))

func _block(k: MeshKit, at: Vector3, w: float, d: float, floors: int, col: Color) -> void:
	var h := floors * 3.0
	k.box(at + Vector3(0, h / 2 - 0.4, 0), Vector3(w, h + 0.8, d), col, Vector3.ZERO, true)
	k.box(at + Vector3(0, h + 0.15, 0), Vector3(w + 0.5, 0.3, d + 0.5), col * 0.6)
	for f in floors:
		var y := f * 3.0 + 1.6
		for i in int(w / 2.6):
			var x := -w / 2 + 1.5 + i * 2.6
			for z in [-d / 2 - 0.03, d / 2 + 0.03]:
				if f == 0 and i == 1:
					k.box(at + Vector3(x, 1.1, z), Vector3(1.2, 2.2, 0.07), PropModels.DARK)
				else:
					k.box(at + Vector3(x, y, z), Vector3(1.3, 1.4, 0.06), PropModels.GLASS)
					k.box(at + Vector3(x, y - 0.75, z), Vector3(1.5, 0.12, 0.2), col * 0.75)

func _build_places() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var walls := [Color(0.72, 0.65, 0.5), Color(0.5, 0.36, 0.24), Color(0.62, 0.7, 0.68), Color(0.7, 0.45, 0.35)]
	var roofs := [Color(0.45, 0.17, 0.12), Color(0.2, 0.28, 0.3), Color(0.3, 0.22, 0.16)]
	for pl in Game.level.places:
		var k := MeshKit.new()
		var c := ground(pl.x, pl.z)
		var r: float = pl.r
		match pl.type:
			"village":
				var count := int(r / 7.0)
				for i in count:
					var a := TAU * i / count + 0.35
					var p := c + Vector3(cos(a), 0, sin(a)) * r * 0.72
					for attempt in 12:
						if not near_road(p, 10.0):
							break
						a += 0.17
						p = c + Vector3(cos(a), 0, sin(a)) * r * 0.72
					if near_road(p, 10.0):
						continue
					PropModels.house(k, p, atan2(c.x - p.x, c.z - p.z), rng.randf_range(5.5, 7.5), rng.randf_range(5.0, 6.0), walls[i % 4], roofs[i % 3])
					covers.append(p + Vector3(cos(a + 0.4), 0, sin(a + 0.4)) * 4.5)
				k.tube(c + Vector3(6, -0.3, 2), c + Vector3(6, 1.0, 2), 1.1, 1.1, PropModels.CONCRETE, 10)
				k.box(c + Vector3(6, 2.4, 2), Vector3(2.6, 0.15, 2.0), roofs[0])
				for x in [4.9, 7.1]:
					k.box(c + Vector3(x, 1.4, 2), Vector3(0.14, 2.2, 0.14), PropModels.WOOD)
				for i in 10:
					var p := c + Vector3(rng.randf_range(-r, r) * 0.45, 0, rng.randf_range(-r, r) * 0.45)
					if near_road(p, 5.0): continue
					if i % 2 == 0: PropModels.crate(k, p, rng.randf_range(0.6, 1.1), rng.randf() * PI)
					else: PropModels.barrel(k, p, Color(0.2, 0.3, 0.4))
					covers.append(p)
				_campfire(c + Vector3(-5, 0, -3))
			"town":
				for gx in [-2, -1, 1, 2]:
					for gz in [-2, -1, 1, 2]:
						var p := c + Vector3(gx * 27.0, 0, gz * 25.0)
						p.y = height(p.x, p.z)
						if near_road(p, 11.0):
							continue
						if (gx + gz) % 3 == 0:
							PropModels.house(k, p, PI if gz > 0 else 0.0, 9.0, 7.0, walls[rng.randi() % 4], roofs[1], rng.randf() < 0.3)
						else:
							_block(k, p, rng.randf_range(10.0, 14.0), rng.randf_range(8.0, 11.0), rng.randi_range(2, 4), walls[rng.randi() % 4] * 0.85)
						covers.append(p + Vector3(8, 0, 6))
				k.box(c + Vector3(-14, 0.4, 0), Vector3(5, 0.8, 5), PropModels.CONCRETE, Vector3.ZERO, true)
				k.tube(c + Vector3(-14, 0.8, 0), c + Vector3(-14, 9, 0), 0.8, 0.3, PropModels.CONCRETE, 8)
				for i in 14:
					var p := c + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
					p.y = height(p.x, p.z)
					if near_road(p, 5.0): continue
					if i % 2 == 0: PropModels.sandbags(k, p, rng.randf() * PI)
					else: PropModels.crate(k, p, 1.1, rng.randf())
					covers.append(p)
				_campfire(c + Vector3(4, 0, 9))
			"hamlet":
				var placed := 0
				for i in 10:
					var a := TAU * i / 10 + 0.5
					var p := c + Vector3(cos(a), 0, sin(a)) * r * 0.72
					p.y = height(p.x, p.z)
					if placed >= 3 or near_road(p, 9.0) or (i > 0 and i % 3 != 0):
						continue
					placed += 1
					PropModels.house(k, p, atan2(c.x - p.x, c.z - p.z), 6.0, 5.0, walls[(i + 1) % 4], roofs[i % 3])
					PropModels.crate(k, p + Vector3(cos(a + 1.2), 0, sin(a + 1.2)) * 5.0, 0.8, a)
					covers.append(p + Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * 4.0)
			"outpost":
				PropModels.tower(k, c + Vector3(-r * 0.5, 0, -r * 0.4))
				PropModels.tent(k, c + Vector3(r * 0.4, 0, -r * 0.3), 0.4)
				PropModels.tent(k, c + Vector3(r * 0.35, 0, r * 0.35), -0.7)
				if pl.id == "saw":
					PropModels.house(k, c + Vector3(-12, 0, 10), 2.4, 9, 7, walls[1], roofs[2])
					for i in 12:
						k.tube(c + Vector3(6 + (i % 4) * 0.7, 0.35 + (i / 4) * 0.62, 12), c + Vector3(6 + (i % 4) * 0.7, 0.35 + (i / 4) * 0.62, 18), 0.34, 0.34, PropModels.WOOD, 8)
				for i in 8:
					var a := TAU * i / 8 + 0.2
					var p := c + Vector3(cos(a), 0, sin(a)) * r * 0.62
					p.y = height(p.x, p.z)
					if near_road(p, 5.0): continue
					if i % 3 == 0: PropModels.crate(k, p, 1.2, a)
					else: PropModels.sandbags(k, p, -a + PI / 2)
					covers.append(p)
				for i in 4:
					var bp := c + Vector3(3 + i, 0, -6)
					if not near_road(bp, 3.0):
						PropModels.barrel(k, bp)
				_campfire(c)
			"base", "station":
				_fence(k, c, r, _gates(c, r))
				for x in [-0.45, 0.45]:
					PropModels.house(k, c + Vector3(x * r, 0, -r * 0.35), 0.0, 13, 8, Color(0.4, 0.42, 0.34), roofs[1])
				PropModels.tower(k, c + Vector3(-r * 0.62, 0, r * 0.5))
				PropModels.tower(k, c + Vector3(r * 0.62, 0, -r * 0.5))
				for i in 14:
					var p := c + Vector3(rng.randf_range(-r, r) * 0.55, 0, rng.randf_range(-r * 0.1, r * 0.6))
					if near_road(p, 5.0): continue
					if i % 3 == 0: PropModels.sandbags(k, p, rng.randf() * PI)
					elif i % 3 == 1: PropModels.crate(k, p, 1.2, rng.randf())
					else: PropModels.barrel(k, p)
					covers.append(p)
				if pl.type == "station":
					PropModels.radio_mast(k, c + Vector3(0, 0, -r * 0.68), 64.0)
					_block(k, c + Vector3(18, 0, 16), 12, 10, 2, Color(0.5, 0.52, 0.5))
				else:
					for i in 3:
						PropModels.tent(k, c + Vector3(-18 + i * 9, 0, 24), 0.0)
				_campfire(c + Vector3(2, 0, 6))
			"relay":
				PropModels.radio_mast(k, c, 32.0)
				PropModels.house(k, c + Vector3(9, 0, 4), -1.8, 5, 5, walls[2], roofs[1], true)
			"ruins":
				for i in 4:
					var a := TAU * i / 4 + 0.7
					var p := c + Vector3(cos(a), 0, sin(a)) * r * 0.6
					PropModels.house(k, p, atan2(c.x - p.x, c.z - p.z), 8, 6, Color(0.35, 0.33, 0.3), PropModels.DARK, true)
					covers.append(p + Vector3(5, 0, 0))
				for i in 8:
					k.tube(c + Vector3(-9 + i * 2.6, -0.2, -2), c + Vector3(-9 + i * 2.6, 1.0 + (i * 37 % 5) * 0.8, -2), 0.35, 0.35, PropModels.CONCRETE, 8)
					k.solids.append([Transform3D(Basis(), c + Vector3(-9 + i * 2.6, 1, -2)), Vector3(0.6, 2, 0.6)])
			"cave":
				var rocks := MeshKit.new()
				for ring in 4:
					var rr := 11.0 - ring * 2.6
					var cnt := 14 - ring * 3
					for i in cnt:
						var a := TAU * i / cnt + ring * 0.3
						if ring < 2 and absf(angle_difference(a, PI)) < 0.45:
							continue
						var p := c + Vector3(cos(a) * rr, 0.8 + ring * 2.0, sin(a) * rr)
						rocks.ball(p, Vector3(3.0, 2.3, 3.0), Color(0.4, 0.38, 0.35), 7, 5, 0.25)
						rocks.solids.append([Transform3D(Basis(Vector3.UP, -a), p), Vector3(3.6, 3.0, 4.2)])
				rocks.ball(c + Vector3(0, 7.6, 0), Vector3(6, 2.2, 6), Color(0.38, 0.36, 0.33), 10, 5, 0.2)
				add_child(rocks.body(MeshKit.material("rock"), 500.0))
				PropModels.crate(k, c + Vector3(4, 0, 2), 1.0, 0.3)
				_campfire(c + Vector3(1, 0, -2))
			"secret":
				if pl.id == "wreck":
					k.tube(c + Vector3(-8, 1.2, 0), c + Vector3(6, 1.8, 2), 1.5, 1.3, Color(0.6, 0.62, 0.58), 12)
					k.tube(c + Vector3(6, 1.8, 2), c + Vector3(10, 2.2, 2.6), 1.3, 0.3, Color(0.5, 0.52, 0.48), 12)
					k.box(c + Vector3(-2, 1.0, 5.5), Vector3(3, 0.2, 9), Color(0.55, 0.57, 0.53), Vector3(0.12, 0.15, 0), true)
					k.box(c + Vector3(-1, 0.4, -6), Vector3(2.6, 0.2, 7), Color(0.35, 0.36, 0.34), Vector3(-0.08, -0.5, 0), true)
					k.box(c + Vector3(9, 3.6, 2.4), Vector3(2, 2.6, 0.2), Color(0.7, 0.2, 0.15))
					k.solids.append([Transform3D(Basis(Vector3.UP, -0.14), c + Vector3(-1, 1.4, 1)), Vector3(14, 2.8, 2.8)])
				else:
					for i in 9:
						var a := TAU * i / 9
						var p := c + Vector3(cos(a), 0, sin(a)) * 8.0
						p.y = height(p.x, p.z)
						k.box(p + Vector3(0, 1.6, 0), Vector3(1.2, 3.6 + (i % 3), 0.7), Color(0.35, 0.38, 0.36), Vector3(0.06 * (i % 3 - 1), -a, 0.05), true)
					k.box(c + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 1.4), Color(0.3, 0.32, 0.3), Vector3.ZERO, true)
		add_child(k.body(null, 650.0))

# ---------- дорожное полотно и инфраструктура ----------

func road_y(x: float, z: float) -> float:
	return maxf(height(x, z) + 0.09, 1.25)

## Асфальт с разметкой и грунтовые колеи поверх рельефа, участками для отсечения.
func _build_road_surface() -> void:
	var asphalt: Array = Game.level.asphalt
	var flat := StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo = true
	flat.albedo_texture = load("res://Textures/detail.png")
	flat.uv1_triplanar = true
	flat.uv1_scale = Vector3.ONE * 0.4
	for ri in roads.size():
		var hard: bool = ri in asphalt or asphalt.has(float(ri))
		var line: Array = roads[ri]
		for s in line.size() - 1:
			var a: Vector2 = line[s]
			var b: Vector2 = line[s + 1]
			var length := a.distance_to(b)
			var dir := (b - a) / length
			var nrm := Vector2(-dir.y, dir.x)
			var start := 0.0
			while start < length:
				var k := MeshKit.new()
				var mid := a + dir * minf(length, start + 30.0)
				var origin := Vector3(mid.x, 0, mid.y)
				var t := start
				while t < minf(length, start + 60.0):
					var t2 := minf(length, t + 2.0)
					var strips := [[-3.2, 0.0, Color(0.2, 0.2, 0.21)], [0.0, 3.2, Color(0.2, 0.2, 0.21)]] if hard else [[-1.5, -0.6, Color(0.36, 0.27, 0.18)], [0.6, 1.5, Color(0.36, 0.27, 0.18)]]
					if hard:
						strips.append([-2.95, -2.75, Color(0.85, 0.85, 0.8)])
						strips.append([2.75, 2.95, Color(0.85, 0.85, 0.8)])
						if fmod(t, 6.0) < 3.0:
							strips.append([-0.1, 0.1, Color(0.95, 0.8, 0.2)])
					for i in strips.size():
						var st: Array = strips[i]
						var lift := 0.015 if hard and i > 1 else 0.0
						var q: Array = []
						for pair in [[t, st[0]], [t2, st[0]], [t2, st[1]], [t, st[1]]]:
							var p: Vector2 = a + dir * pair[0] + nrm * pair[1]
							q.append(Vector3(p.x, road_y(p.x, p.y) + lift, p.y) - origin)
						k.quad(q[0], q[1], q[2], q[3], st[2], Vector3.UP)
					t = t2
				var mi := k.node(flat)
				mi.position = origin
				mi.visibility_range_end = 320.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				start += 60.0

func _label(text: String, at: Vector3, yaw: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.pixel_size = 0.006
	l.outline_size = 0
	l.modulate = Color(0.08, 0.1, 0.12)
	l.position = at
	l.rotation.y = yaw
	l.double_sided = false
	l.visibility_range_end = 90.0
	add_child(l)

## Знаки с названиями, остановки, АЗС, киоски, стоянки и посты на дорогах.
func _build_infrastructure() -> void:
	var k := MeshKit.new()
	for pl in Game.level.places:
		if pl.type in ["secret", "cave"]:
			continue
		var c := Vector2(pl.x, pl.z)
		var placed := 0
		for line in roads:
			for i in line.size() - 1:
				var a: Vector2 = line[i]
				var b: Vector2 = line[i + 1]
				for end in [[a, b], [b, a]]:
					if placed >= 3 or end[0].distance_to(c) > 2.0:
						continue
					var dir: Vector2 = (end[1] - end[0]).normalized()
					var p: Vector2 = c + dir * (float(pl.r) + 10.0) + Vector2(-dir.y, dir.x) * 5.0
					var at := ground(p.x, p.y)
					var yaw := atan2(dir.x, dir.y)
					var face := Basis(Vector3.UP, yaw)
					k.box(at + Vector3(0, 1.0, 0), Vector3(0.14, 2.0, 0.14), PropModels.METAL)
					k.box(at + Vector3(0, 2.25, 0), Vector3(2.8, 0.75, 0.08), Color(0.9, 0.9, 0.85), Vector3(0, yaw, 0))
					_label(pl.name.capitalize(), at + Vector3(0, 2.25, 0) + face.z * 0.06, yaw)
					_label(pl.name.capitalize(), at + Vector3(0, 2.25, 0) - face.z * 0.06, yaw + PI)
					signs.append(at)
					placed += 1
	# стоянки у крупных поселений
	for id in ["olhovka", "brod", "vysh", "town", "town", "lipki", "mill"]:
		var pl := Game.place(id)
		var n := parking.filter(func(x): return x[2] == id).size()
		for attempt in 24:
			var a := attempt * 0.9 + n * 2.6
			var p := Vector3(pl.x, 0, pl.z) + Vector3(cos(a), 0, sin(a)) * (float(pl.r) * 0.45 + 6.0)
			p.y = height(p.x, p.z)
			if near_road(p, 7.0) or _blocked(p):
				continue
			k.box(p + Vector3(0, 0.02, 0), Vector3(4.4, 0.08, 6.4), Color(0.24, 0.24, 0.25))
			for s in [-2.1, 2.1]:
				k.box(p + Vector3(s, 0.08, 0), Vector3(0.12, 0.02, 5.8), Color(0.85, 0.85, 0.8))
			parking.append([p, 0.0, id])
			break
	# автобусные остановки и киоски вдоль асфальта
	for spot in [Vector2(-52, 272), Vector2(82, -40), Vector2(228, 172), Vector2(-42, -258)]:
		var at := _roadside(spot, 7.5)
		var p: Vector3 = at[0]
		var yaw: float = at[1]
		var b := Basis(Vector3.UP, yaw)
		k.box(p + b * Vector3(0, 1.2, 1.0), Vector3(3.2, 2.4, 0.15), Color(0.3, 0.45, 0.55), Vector3(0, yaw, 0), true)
		k.box(p + b * Vector3(0, 2.45, 0.35), Vector3(3.6, 0.12, 1.8), PropModels.METAL, Vector3(0, yaw, 0))
		k.box(p + b * Vector3(0, 0.45, 0.6), Vector3(2.6, 0.12, 0.5), PropModels.WOOD, Vector3(0, yaw, 0))
	# АЗС у развилки
	var fuel := _roadside(Vector2(30, -215), 13.0)
	var f: Vector3 = fuel[0]
	for x in [-3.5, 3.5]:
		k.box(f + Vector3(x, 1.9, 0), Vector3(0.3, 3.8, 0.3), PropModels.CONCRETE, Vector3.ZERO, true)
		k.box(f + Vector3(x * 0.4, 0.8, 0), Vector3(0.7, 1.6, 0.5), Color(0.75, 0.15, 0.1), Vector3.ZERO, true)
	k.box(f + Vector3(0, 3.9, 0), Vector3(9.0, 0.4, 5.5), Color(0.85, 0.82, 0.7))
	PropModels.house(k, f + Vector3(0, 0, -7.5), 0.0, 6.0, 4.5, Color(0.65, 0.65, 0.6), Color(0.6, 0.18, 0.12))
	_label("АЗС «Вельгар»", f + Vector3(0, 3.9, 2.8), 0.0)
	# военные посты: мешки, будка и шлагбаум на обочине
	for post in Game.level.posts:
		var at := _roadside(Vector2(post[0], post[1]), 7.0)
		var p: Vector3 = at[0]
		var yaw: float = at[1]
		var b := Basis(Vector3.UP, yaw)
		PropModels.sandbags(k, p + b * Vector3(-2.5, 0, -1.0), yaw)
		PropModels.sandbags(k, p + b * Vector3(2.5, 0, -1.0), yaw)
		PropModels.crate(k, p + b * Vector3(0, 0, 2.0), 1.0, yaw)
		k.box(p + b * Vector3(-1.0, 1.0, -2.6), Vector3(2.6, 0.12, 0.12), Color(0.85, 0.2, 0.1), Vector3(0, yaw, 0.35))
		covers.append(p + b * Vector3(-2.5, 0, 0.4))
		covers.append(p + b * Vector3(2.5, 0, 0.4))
	add_child(k.body(null, 300.0))

## Точка на обочине и разворот лицом к дороге.
func _roadside(near: Vector2, off: float) -> Array:
	var best := 1e9
	var q := Vector2.ZERO
	var dir := Vector2.RIGHT
	for line in roads:
		for i in line.size() - 1:
			var p := Geometry2D.get_closest_point_to_segment(near, line[i], line[i + 1])
			if near.distance_to(p) < best:
				best = near.distance_to(p)
				q = p
				dir = (line[i + 1] - line[i]).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	if nrm.dot(near - q) < 0.0:
		nrm = -nrm
	var at := q + nrm * off
	return [ground(at.x, at.y), atan2(nrm.x, nrm.y)]

## Занято ли место домом или другой постройкой.
func _blocked(p: Vector3) -> bool:
	for body in get_children():
		if body is StaticBody3D:
			for cs in body.get_children():
				if cs is CollisionShape3D and cs.shape is BoxShape3D:
					if Vector2(cs.position.x - p.x, cs.position.z - p.z).length() < maxf(cs.shape.size.x, cs.shape.size.z) * 0.5 + 4.0:
						return true
	return false

# ---------- растительность ----------

func _clear_spot(p: Vector2) -> bool:
	var h := height(p.x, p.y)
	if h < 1.4 or h > 52.0:
		return false
	for r in roads:
		if World.seg_dist(p, r)[0] < 8.0:
			return false
	for pl in Game.level.places:
		if p.distance_to(Vector2(pl.x, pl.z)) < pl.r * 1.1 + 3.0:
			return false
	return true

func _multi(mesh: Mesh, xfs: Array, origin: Vector3, from: float, to: float, shadows: bool) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		var t: Transform3D = xfs[i]
		t.origin -= origin
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_vegetation() -> void:
	var kinds := {"pine": [PropModels.pine(), PropModels.pine(true)], "birch": [PropModels.birch(), PropModels.birch(true)]}
	var rock := PropModels.rock()
	var bush := PropModels.bush()
	var rng := RandomNumberGenerator.new()
	var cell := 75.0
	var count := int(SIZE / cell)
	for cj in count:
		for ci in count:
			rng.seed = cj * 100 + ci + 5
			var x0 := ci * cell - SIZE / 2
			var z0 := cj * cell - SIZE / 2
			var origin := ground(x0 + cell / 2, z0 + cell / 2)
			var lists := {"pine": [], "birch": [], "rock": [], "bush": []}
			var body := StaticBody3D.new()
			var forest := big.get_noise_2d(x0 * 2.5 + 900.0, z0 * 2.5)
			var trees := int(clampf(16.0 + forest * 70.0, 4.0, 38.0))
			for i in trees + 12:
				var p := Vector2(x0 + rng.randf() * cell, z0 + rng.randf() * cell)
				if not _clear_spot(p):
					continue
				var s := rng.randf_range(0.75, 1.35)
				var at := ground(p.x, p.y)
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), at)
				var kind := "bush"
				if i < trees:
					kind = "birch" if noise.get_noise_2d(p.x * 0.7, p.y * 0.7) > 0.12 else "pine"
				elif i < trees + 5:
					kind = "rock"
				lists[kind].append(xf)
				if kind != "bush":
					var cs := CollisionShape3D.new()
					var sh := CylinderShape3D.new()
					sh.radius = 0.9 * s if kind == "rock" else 0.28 * s
					sh.height = 1.4 * s if kind == "rock" else 4.0
					cs.shape = sh
					cs.position = at + Vector3(0, sh.height / 2 - 0.1, 0)
					body.add_child(cs)
					if kind == "rock" and s > 1.0:
						covers.append(at)
			for kind in kinds:
				_multi(kinds[kind][0], lists[kind], origin, 0.0, 100.0, true)
				_multi(kinds[kind][1], lists[kind], origin, 100.0, 420.0, false)
			_multi(rock, lists.rock, origin, 0.0, 240.0, true)
			_multi(bush, lists.bush, origin, 0.0, 110.0, false)
			add_child(body)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = PropModels.grass()
	grass = MultiMeshInstance3D.new()
	grass.multimesh = mm
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.custom_aabb = AABB(Vector3(-600, -10, -600), Vector3(1200, 120, 1200))
	add_child(grass)

func update_grass(center: Vector3) -> void:
	var amount: int = [0, 700, 1600][Game.settings.quality]
	if center.distance_to(grass_at) < 7.0 and grass.multimesh.instance_count == amount:
		return
	grass_at = center
	var mm := grass.multimesh
	if mm.instance_count != amount:
		mm.instance_count = amount
	if amount == 0:
		return
	var side := int(ceil(sqrt(float(amount))))
	var sp := 44.0 / side
	var bx := floorf(center.x / sp) * sp
	var bz := floorf(center.z / sp) * sp
	for i in amount:
		var x := bx + (i % side - side / 2) * sp
		var z := bz + (i / side - side / 2) * sp
		var seed := absi(int(x / sp) * 73856093 ^ int(z / sp) * 19349663)
		x += (seed % 100) / 100.0 * sp
		z += (seed / 100 % 100) / 100.0 * sp
		var h := height(x, z)
		var ii := clampi(int((x + SIZE / 2) / STEP), 0, N - 1)
		var jj := clampi(int((z + SIZE / 2) / STEP), 0, N - 1)
		var s := 0.7 + (seed % 7) * 0.12
		if h < 1.4 or h > 40.0 or road_w[jj * N + ii] > 0.2:
			s = 0.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, seed % 628 / 100.0).scaled(Vector3.ONE * s), Vector3(x, h, z)))

# ---------- предметы ----------

func add_pickup(type: String, id: String, pos: Vector3) -> void:
	if type == "tape" and Game.state.tapes.has(id):
		return
	var node: MeshInstance3D = PropModels.cassette() if type == "tape" else PropModels.supply(type)
	node.position = pos + Vector3(0, 0.6, 0)
	node.visibility_range_end = 120.0
	add_child(node)
	pickups.append({"node": node, "type": type, "id": id, "pos": node.position})

func _build_pickups() -> void:
	var spots := {"t1": ["ruins", Vector3(0, 0, 3)], "t2": ["cave", Vector3(4.0, 0.7, 2)], "t3": ["wreck", Vector3(2, 0, -3.5)], "t4": ["shrine", Vector3(0, 0.6, 0)], "t5": ["relay", Vector3(-3, 0, 3)]}
	for id in spots:
		var pl := Game.place(spots[id][0])
		var o: Vector3 = spots[id][1]
		add_pickup("tape", id, ground(pl.x + o.x, pl.z + o.z) + Vector3(0, o.y, 0))
	for pl in Game.level.places:
		add_pickup("ammo", "a_" + pl.id, ground(pl.x - 2.5, pl.z + 3.0))
		if pl.type in ["ruins", "village", "base", "secret", "cave"]:
			add_pickup("med", "m_" + pl.id, ground(pl.x + 2.5, pl.z + 4.0))

# ---------- небо и погода ----------

func _build_sky() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_sky_affect = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	rain = CPUParticles3D.new()
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.5, 0.012)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.75, 0.82, 0.9, 0.35)
	drop.material = dm
	rain.mesh = drop
	rain.amount = 500
	rain.lifetime = 0.7
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(16, 1, 16)
	rain.direction = Vector3.DOWN
	rain.spread = 3.0
	rain.gravity = Vector3(0, -10, 0)
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 20.0
	rain.emitting = false
	add_child(rain)

func night_factor() -> float:
	var t: float = Game.state.time
	return clampf(1.0 - smoothstep(4.5, 7.0, t) + smoothstep(18.0, 20.5, t), 0.0, 1.0)

func update_sky(delta: float, cam: Vector3) -> void:
	Game.state.time = fmod(float(Game.state.time) + delta / 40.0, 24.0)
	weather_t -= delta
	if weather_t <= 0.0:
		weather_t = randf_range(70.0, 160.0)
		weather = ["clear", "clear", "overcast", "fog", "rain"][randi() % 5]
	var night := night_factor()
	var t: float = Game.state.time
	var gray := 0.0 if weather == "clear" else (0.75 if weather == "rain" else 0.55)
	var dusk := maxf(0.0, 1.0 - absf(t - 6.2) / 1.6) + maxf(0.0, 1.0 - absf(t - 19.0) / 1.6)
	var top := Color(0.24, 0.45, 0.76).lerp(Color(0.42, 0.46, 0.5), gray).lerp(Color(0.015, 0.025, 0.07), night)
	var hor := Color(0.66, 0.76, 0.86).lerp(Color(0.58, 0.6, 0.62), gray).lerp(Color(0.95, 0.52, 0.28), dusk * (1.0 - gray)).lerp(Color(0.06, 0.08, 0.14), night)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = hor * 0.5
	var elev := sin((t - 6.0) / 24.0 * TAU)
	sun.rotation = Vector3(-maxf(0.18, absf(elev)) * 1.2, 0.6 + t / 24.0 * 1.8, 0)
	sun.light_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.58, 0.3), dusk).lerp(Color(0.45, 0.55, 0.85), night)
	sun.light_energy = lerpf(0.9, 0.22, night) * (1.0 - gray * 0.55)
	sun.shadow_enabled = Game.settings.quality > 0
	sun.directional_shadow_max_distance = 40.0 if Game.settings.quality == 1 else 80.0
	env.ambient_light_color = Color(0.62, 0.68, 0.78).lerp(Color(0.2, 0.25, 0.42), night)
	env.ambient_light_energy = lerpf(0.52, 0.5, night)
	env.fog_light_color = hor
	var view: float = Game.settings.distance
	var target_fog := 0.55 / view * (3.2 if weather == "fog" else (1.7 if weather == "rain" else 1.0))
	fog_now = lerpf(fog_now, target_fog, minf(1.0, delta * 0.25))
	env.fog_density = fog_now
	rain_now = move_toward(rain_now, 1.0 if weather == "rain" else 0.0, delta * 0.2)
	terrain_mat.set_shader_parameter("wet", rain_now)
	rain.emitting = rain_now > 0.3
	rain.global_position = cam + Vector3(0, 9, 0)
	for l in lamps:
		l.light_energy = (0.4 + night * 1.8) * randf_range(0.9, 1.1)
		l.visible = Game.settings.quality > 0 or night > 0.3
