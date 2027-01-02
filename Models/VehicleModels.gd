class_name VehicleModels
extends RefCounted
## 3D-модели внедорожника и грузовика с вращающимися колёсами.

static func wheel(r: float) -> MeshInstance3D:
	var k := MeshKit.new()
	k.tube(Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0), r, r, Color(0.07, 0.07, 0.07), 14)
	k.tube(Vector3(-0.19, 0, 0), Vector3(0.19, 0, 0), r * 0.55, r * 0.55, Color(0.45, 0.46, 0.44), 8)
	for i in 4:
		k.box(Vector3.ZERO, Vector3(0.4, r * 1.0, 0.07), Color(0.25, 0.25, 0.25), Vector3(i * PI / 4, 0, 0))
	return k.node()

static func build(kind: String, col: Color) -> Dictionary:
	var k := MeshKit.new()
	var root := Node3D.new()
	var truck := kind == "truck"
	var dark := Color(0.12, 0.12, 0.12)
	var glass := Color(0.3, 0.42, 0.5)
	var length := 6.2 if truck else 4.0
	var wr := 0.55 if truck else 0.44
	k.box(Vector3(0, wr + 0.1, 0), Vector3(1.9, 0.25, length), dark)
	var front := -length / 2
	# капот, решётка, бампер, фары
	k.box(Vector3(0, wr + 0.55, front + 0.65), Vector3(1.75, 0.65, 1.25), col)
	k.box(Vector3(0, wr + 0.5, front + 0.01), Vector3(1.2, 0.45, 0.08), dark)
	k.box(Vector3(0, wr + 0.17, front - 0.08), Vector3(2.05, 0.2, 0.18), dark)
	for x in [-0.72, 0.72]:
		k.ball(Vector3(x, wr + 0.65, front + 0.03), Vector3(0.14, 0.14, 0.08), Color(1, 0.95, 0.7))
		k.ball(Vector3(x, wr + 0.65, length / 2 + 0.02), Vector3(0.1, 0.1, 0.05), Color(0.9, 0.1, 0.05))
		for z in [front + 0.75, length / 2 - 0.75]:
			k.box(Vector3(x * 1.35, wr * 2 + 0.12, z), Vector3(0.38, 0.1, wr * 2 + 0.3), col * 0.8)
	var cab := front + 1.9
	# кабина: двери, стойки, крыша, сиденья, руль
	for x in [-0.88, 0.88]:
		k.box(Vector3(x, wr + 0.55, cab + 0.2), Vector3(0.1, 0.65, 1.6), col)
		k.box(Vector3(x, wr + 1.45, cab - 0.52), Vector3(0.08, 1.2, 0.08), dark, Vector3(0.28, 0, 0))
		k.box(Vector3(x, wr + 1.45, cab + 0.98), Vector3(0.08, 1.2, 0.08), dark)
		k.box(Vector3(x * 0.48, wr + 0.5, cab + 0.55), Vector3(0.65, 0.18, 0.6), dark)
		k.box(Vector3(x * 0.48, wr + 0.9, cab + 0.88), Vector3(0.65, 0.7, 0.14), dark)
	k.box(Vector3(0, wr + 2.02, cab + 0.3), Vector3(1.9, 0.1, 1.55), col)
	k.box(Vector3(0, wr + 0.85, cab - 0.6), Vector3(1.7, 0.18, 0.25), dark)
	for i in 10:
		var a := TAU * i / 10
		var c := Vector3(-0.42, wr + 0.98, cab - 0.35)
		k.tube(c + Vector3(cos(a), sin(a), 0) * 0.2, c + Vector3(cos(a + TAU / 10), sin(a + TAU / 10), 0) * 0.2, 0.025, 0.025, dark, 5, false)
	if truck:
		k.box(Vector3(0, wr + 0.5, length / 2 - 1.6), Vector3(2.15, 0.15, 3.1), col * 0.7)
		k.box(Vector3(0, wr + 1.5, length / 2 - 1.6), Vector3(2.2, 1.9, 3.1), Color(0.3, 0.33, 0.22))
		for z in 3:
			k.box(Vector3(0, wr + 1.5, length / 2 - 3.0 + z * 1.4), Vector3(2.26, 1.96, 0.08), col * 0.6)
	else:
		k.box(Vector3(0, wr + 0.6, length / 2 - 0.5), Vector3(1.85, 0.6, 0.9), col)
		k.tube(Vector3(0, wr + 0.75, length / 2 + 0.06), Vector3(0, wr + 0.75, length / 2 + 0.32), 0.38, 0.38, dark, 12)
		for x in [-0.85, 0.85]:
			k.box(Vector3(x, wr + 2.02, cab + 1.4), Vector3(0.08, 0.08, 1.1), dark)
			k.box(Vector3(x, wr + 1.45, length / 2 - 0.1), Vector3(0.08, 1.2, 0.08), dark)
	var mi := k.node(MeshKit.material("detail", 0.5, 0.2))
	root.add_child(mi)
	var wheels: Array[Node3D] = []
	for z in ([front + 0.75, length / 2 - 2.0, length / 2 - 0.75] if truck else [front + 0.75, length / 2 - 0.75]):
		for x in [-1.05, 1.05]:
			var w := wheel(wr)
			w.position = Vector3(x, wr, z)
			root.add_child(w)
			wheels.append(w)
	return {"root": root, "wheels": wheels, "length": length, "eye": Vector3(-0.42, wr + 1.48, cab + 0.42)}
