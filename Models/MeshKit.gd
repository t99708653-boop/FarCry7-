class_name MeshKit
extends RefCounted
## Конструктор low-poly 3D-моделей: копит треугольники с цветами вершин.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var solids: Array = []  # [Transform3D, Vector3] — коробки для коллизий

static var _mats := {}

static func material(tex := "detail", rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [tex, rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.metallic = metal
		m.albedo_texture = load("res://Textures/%s.png" % tex)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.6
		_mats[key] = m
	return _mats[key]

func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, na: Vector3, nb: Vector3, nd: Vector3) -> void:
	# Godot считает лицевой стороной обход по часовой стрелке.
	if (b - a).cross(d - a).dot(na + nb + nd) > 0.0:
		var t := b; b = d; d = t
		var tn := nb; nb = nd; nd = tn
	v.append(a); v.append(b); v.append(d)
	n.append(na); n.append(nb); n.append(nd)
	c.append(col); c.append(col); c.append(col)

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, nrm: Vector3) -> void:
	tri(a, b, d, col, nrm, nrm, nrm)
	tri(a, d, e, col, nrm, nrm, nrm)

func box(pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO, solid := false) -> MeshKit:
	var xf := Transform3D(Basis.from_euler(rot), pos)
	var h := size * 0.5
	for axis in 3:
		for s in [-1.0, 1.0]:
			var nl := Vector3.ZERO; nl[axis] = s
			var u := Vector3.ZERO; u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var w := Vector3.ZERO; w[(axis + 2) % 3] = h[(axis + 2) % 3]
			var o := nl * h[axis]
			quad(xf * (o - u - w), xf * (o + u - w), xf * (o + u + w), xf * (o - u + w), col, xf.basis * nl)
	if solid:
		solids.append([xf, size])
	return self

## Цилиндр/конус между двумя точками.
func tube(a: Vector3, b: Vector3, r1: float, r2: float, col: Color, seg := 8, caps := true) -> MeshKit:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := axis.cross(side)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := side * cos(a0) + up * sin(a0)
		var d1 := side * cos(a1) + up * sin(a1)
		tri(a + d0 * r1, a + d1 * r1, b + d1 * r2, col, d0, d1, d1)
		tri(a + d0 * r1, b + d1 * r2, b + d0 * r2, col, d0, d1, d0)
		if caps:
			tri(a, a + d0 * r1, a + d1 * r1, col, -axis, -axis, -axis)
			tri(b, b + d0 * r2, b + d1 * r2, col, axis, axis, axis)
	return self

func ball(pos: Vector3, r: Vector3, col: Color, seg := 8, rings := 6, rough := 0.0) -> MeshKit:
	var pt := func(i: int, j: int) -> Vector3:
		var th := PI * j / rings
		var ph := TAU * (i % seg) / seg
		var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		var k := 1.0
		if rough > 0.0 and j > 0 and j < rings:
			k += sin((i % seg) * 12.9898 + j * 78.233) * rough
		return d * k
	for j in rings:
		for i in seg:
			var p0: Vector3 = pt.call(i, j)
			var p1: Vector3 = pt.call(i + 1, j)
			var p2: Vector3 = pt.call(i + 1, j + 1)
			var p3: Vector3 = pt.call(i, j + 1)
			tri(pos + p0 * r, pos + p1 * r, pos + p2 * r, col, p0, p1, p2)
			tri(pos + p0 * r, pos + p2 * r, pos + p3 * r, col, p0, p2, p3)
	return self

func mesh(mat: Material = null) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	if v.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat if mat else MeshKit.material())
	return m

func node(mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(mat)
	return mi

## Узел с мешем и статическими коллизиями.
func body(mat: Material = null, range_end := 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var mi := node(mat)
	if range_end > 0.0:
		mi.visibility_range_end = range_end
	sb.add_child(mi)
	for s in solids:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = s[1]
		cs.shape = sh
		cs.transform = s[0]
		sb.add_child(cs)
	return sb
