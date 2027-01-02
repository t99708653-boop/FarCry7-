class_name PropModels
extends RefCounted
## Здания, деревья, камни и объекты окружения.

const WOOD := Color(0.42, 0.29, 0.18)
const DARK := Color(0.2, 0.15, 0.11)
const METAL := Color(0.3, 0.33, 0.33)
const CONCRETE := Color(0.55, 0.54, 0.5)
const GLASS := Color(0.16, 0.24, 0.3)

static func pine(far := false) -> ArrayMesh:
	var k := MeshKit.new()
	var seg := 5 if far else 8
	k.tube(Vector3(0, -0.5, 0), Vector3(0, 3.0, 0), 0.28, 0.18, WOOD * 0.8, seg, false)
	for i in (2 if far else 5):
		var y := 1.8 + i * (2.6 if far else 1.15)
		var r := 2.3 - i * (0.9 if far else 0.36)
		var h := 3.6 if far else 2.0
		k.tube(Vector3(0, y, 0), Vector3(0, y + h, 0), r, 0.02, Color(0.14, 0.27 + i * 0.015, 0.17), seg, not far)
	return k.mesh()

static func birch(far := false) -> ArrayMesh:
	var k := MeshKit.new()
	var seg := 5 if far else 7
	k.tube(Vector3(0, -0.5, 0), Vector3(0.1, 4.5, 0), 0.2, 0.1, Color(0.82, 0.8, 0.74), seg, false)
	if not far:
		for i in 6:
			k.box(Vector3(0, 0.5 + i * 0.6, 0.18 - i * 0.012), Vector3(0.18, 0.07, 0.03), DARK)
	for b in ([[0.0, 5.0, 0.0, 1.9]] if far else [[0.0, 4.4, 0.2, 1.3], [0.8, 5.0, -0.3, 1.1], [-0.6, 5.5, -0.1, 1.15], [0.1, 6.2, 0.2, 0.85]]):
		k.ball(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[3] * 1.1, b[3]), Color(0.46, 0.5, 0.16), seg, 4, 0.25)
	return k.mesh()

static func rock() -> ArrayMesh:
	var k := MeshKit.new()
	k.ball(Vector3(0, 0.35, 0), Vector3(1.2, 0.85, 1.0), Color(0.46, 0.45, 0.43), 7, 5, 0.22)
	return k.mesh(MeshKit.material("rock"))

static func bush() -> ArrayMesh:
	var k := MeshKit.new()
	for o in [Vector3(0, 0.4, 0), Vector3(0.45, 0.3, 0.2), Vector3(-0.35, 0.3, -0.25)]:
		k.ball(o, Vector3(0.55, 0.5, 0.55), Color(0.2, 0.33, 0.13), 6, 4, 0.3)
	return k.mesh()

static func grass() -> ArrayMesh:
	var k := MeshKit.new()
	for i in 7:
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a)) * (0.08 + i * 0.05)
		var s := Vector3(cos(a + 1.5), 0, sin(a + 1.5)) * 0.022
		var tip := o * 1.5 + Vector3(0, 0.16 + (i % 3) * 0.07, 0)
		var col := Color(0.42, 0.52, 0.2)
		k.tri(o - s, o + s, tip, col, Vector3.UP, Vector3.UP, Vector3.UP)
	var m := MeshKit.material("detail").duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return k.mesh(m)

## Дом с дверным проёмом, окнами, крышей и мебелью.
static func house(k: MeshKit, at: Vector3, yaw: float, w: float, d: float, wall: Color, roof: Color, ruined := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	var put := func(p: Vector3, s: Vector3, col: Color, solid: bool, tilt := 0.0) -> void:
		k.box(xf * p, s, col, (xf.basis * Basis(Vector3.BACK, tilt)).get_euler(), solid)
	var h := 3.0
	put.call(Vector3(0, -0.35, 0), Vector3(w + 0.3, 1.0, d + 0.3), DARK, true)
	put.call(Vector3(0, h / 2, -d / 2), Vector3(w, h, 0.25), wall, true)
	put.call(Vector3(-w / 2, h / 2, 0), Vector3(0.25, h, d), wall, true)
	put.call(Vector3(w / 2, h / 2 * (0.5 if ruined else 1.0), 0), Vector3(0.25, h * (0.5 if ruined else 1.0), d), wall, true)
	var side := (w - 1.5) / 2.0
	for s in [-1.0, 1.0]:
		put.call(Vector3(s * (0.75 + side / 2), h / 2, d / 2), Vector3(side, h, 0.25), wall, true)
		put.call(Vector3(s * (0.75 + side / 2), 1.6, d / 2 + 0.14), Vector3(1.1, 0.95, 0.06), Color(0.85, 0.82, 0.7), false)
		put.call(Vector3(s * (0.75 + side / 2), 1.6, d / 2 + 0.17), Vector3(0.9, 0.75, 0.05), GLASS, false)
		put.call(Vector3(s * (w / 2 + 0.14), 1.6, -0.5), Vector3(0.06, 0.9, 1.1), GLASS, false)
		put.call(Vector3(s * 0.8, 1.25, d / 2 + 0.1), Vector3(0.14, 2.5, 0.14), DARK, false)
	put.call(Vector3(0, 2.7, d / 2), Vector3(1.5, 0.6, 0.25), wall, true)
	# стол, лавка, полка
	put.call(Vector3(-w / 4, 0.8, -d / 4), Vector3(1.4, 0.1, 0.8), WOOD, true)
	put.call(Vector3(-w / 4, 0.4, -d / 4), Vector3(0.15, 0.75, 0.15), DARK, false)
	put.call(Vector3(w / 4, 0.45, -d / 2 + 0.6), Vector3(2.0, 0.4, 0.8), Color(0.3, 0.36, 0.3), true)
	put.call(Vector3(w / 4, 1.9, -d / 2 + 0.3), Vector3(1.6, 0.08, 0.35), WOOD, false)
	if ruined:
		put.call(Vector3(-w / 4, h + 0.4, 0), Vector3(w / 2 + 0.3, 0.14, d + 0.5), roof * 0.5, false, 0.35)
		return
	put.call(Vector3(0, h + 0.06, 0), Vector3(w + 0.1, 0.12, d + 0.1), DARK, true)
	var slope := 0.55
	var len := (w / 2 + 0.5) / cos(slope)
	for s in [-1.0, 1.0]:
		put.call(Vector3(s * (w / 4 + 0.22), h + (w / 4) * tan(slope) + 0.15, 0), Vector3(len, 0.14, d + 0.9), roof, false, -s * slope)
	for i in 4:
		var gw := w * (1.0 - (i + 0.5) / 4.0)
		var gh := (w / 2) * tan(slope) / 4.0
		for z in [-d / 2, d / 2]:
			put.call(Vector3(0, h + gh * (i + 0.5), z), Vector3(gw, gh, 0.2), wall * 0.9, false)
	put.call(Vector3(w / 4, h + 1.7, -d / 4), Vector3(0.5, 1.6, 0.5), Color(0.5, 0.25, 0.18), false)

static func tower(k: MeshKit, at: Vector3) -> void:
	for x in [-1.4, 1.4]:
		for z in [-1.4, 1.4]:
			k.box(at + Vector3(x, 2.5, z), Vector3(0.25, 6.0, 0.25), WOOD, Vector3.ZERO, true)
	k.box(at + Vector3(0, 5.5, 0), Vector3(3.6, 0.2, 3.6), WOOD)
	for s in [-1.75, 1.75]:
		k.box(at + Vector3(s, 6.1, 0), Vector3(0.1, 1.0, 3.6), DARK)
		k.box(at + Vector3(0, 6.1, s), Vector3(3.6, 1.0, 0.1), DARK)
	k.tube(at + Vector3(0, 7.6, 0), at + Vector3(0, 8.8, 0), 2.8, 0.05, Color(0.28, 0.33, 0.22), 4)

static func radio_mast(k: MeshKit, at: Vector3, height: float) -> void:
	var steps := int(height / 4.0)
	for i in steps:
		var r0 := lerpf(2.2, 0.35, float(i) / steps)
		var r1 := lerpf(2.2, 0.35, float(i + 1) / steps)
		var col := Color(0.75, 0.2, 0.15) if i % 2 == 0 else Color(0.85, 0.85, 0.8)
		for j in 4:
			var a := TAU * j / 4.0
			var b := TAU * (j + 1) / 4.0
			var p := at + Vector3(cos(a) * r0, i * 4.0, sin(a) * r0)
			var q := at + Vector3(cos(a) * r1, (i + 1) * 4.0, sin(a) * r1)
			k.tube(p, q, 0.09, 0.09, col, 4, false)
			k.tube(p, at + Vector3(cos(b) * r1, (i + 1) * 4.0, sin(b) * r1), 0.04, 0.04, col, 3, false)
	k.tube(at + Vector3(0, height, 0), at + Vector3(0, height + 4, 0), 0.08, 0.04, METAL, 4)
	k.ball(at + Vector3(0, height + 4, 0), Vector3.ONE * 0.3, Color(1, 0.1, 0.05), 6, 4)
	k.box(at + Vector3(0, 1, 0), Vector3(1.6, 2.0, 1.6), METAL, Vector3.ZERO, true)

static func crate(k: MeshKit, at: Vector3, s := 1.0, yaw := 0.0) -> void:
	k.box(at + Vector3(0, s / 2, 0), Vector3.ONE * s, Color(0.35, 0.37, 0.2), Vector3(0, yaw, 0), true)
	k.box(at + Vector3(0, s / 2, 0), Vector3(s * 1.03, s * 0.12, s * 1.03), DARK, Vector3(0, yaw, 0))

static func barrel(k: MeshKit, at: Vector3, col := Color(0.55, 0.16, 0.1)) -> void:
	k.tube(at, at + Vector3(0, 1.1, 0), 0.38, 0.38, col, 10)
	for y in [0.25, 0.85]:
		k.tube(at + Vector3(0, y, 0), at + Vector3(0, y + 0.07, 0), 0.41, 0.41, METAL, 10)
	k.solids.append([Transform3D(Basis(), at + Vector3(0, 0.55, 0)), Vector3(0.7, 1.1, 0.7)])

static func sandbags(k: MeshKit, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for row in 3:
		for i in 5 - row:
			k.ball(at + b * Vector3((i - (4 - row) / 2.0) * 0.62, 0.17 + row * 0.3, 0), Vector3(0.36, 0.19, 0.3), Color(0.55, 0.47, 0.3), 6, 4)
	k.solids.append([Transform3D(b, at + Vector3(0, 0.55, 0)), Vector3(3.0, 1.1, 0.55)])

static func tent(k: MeshKit, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for s in [-1.0, 1.0]:
		k.box(at + b * Vector3(s * 0.9, 1.05, 0), Vector3(2.7, 0.08, 4.0), Color(0.3, 0.34, 0.2), (b * Basis(Vector3.BACK, -s * 0.9)).get_euler(), true)
	k.box(at + b * Vector3(0, 0.25, -0.8), Vector3(0.9, 0.4, 1.9), Color(0.25, 0.28, 0.35), b.get_euler())

static func cassette() -> MeshInstance3D:
	var k := MeshKit.new()
	k.box(Vector3.ZERO, Vector3(0.36, 0.23, 0.05), Color(0.95, 0.55, 0.1))
	k.box(Vector3(0, 0.02, 0.03), Vector3(0.27, 0.1, 0.01), DARK)
	for x in [-0.07, 0.07]:
		k.tube(Vector3(x, 0.02, 0.03), Vector3(x, 0.02, 0.045), 0.03, 0.03, Color.WHITE, 8)
	return k.node()

static func supply(kind: String) -> MeshInstance3D:
	var k := MeshKit.new()
	if kind == "med":
		k.box(Vector3.ZERO, Vector3(0.5, 0.32, 0.2), Color(0.85, 0.85, 0.82))
		k.box(Vector3(0, 0, 0.11), Vector3(0.22, 0.07, 0.01), Color(0.8, 0.1, 0.1))
		k.box(Vector3(0, 0, 0.11), Vector3(0.07, 0.22, 0.01), Color(0.8, 0.1, 0.1))
	else:
		k.box(Vector3.ZERO, Vector3(0.55, 0.3, 0.3), Color(0.25, 0.32, 0.18))
		k.box(Vector3(0, 0.17, 0), Vector3(0.57, 0.05, 0.32), Color(0.8, 0.65, 0.2))
	return k.node()
