class_name Roads
extends RefCounted
## Граф дорог: поиск пути между поселениями для жителей, патрулей и машин.

var astar := AStar2D.new()
var ids := {}

func _node(p: Vector2) -> int:
	var key := Vector2i(roundi(p.x), roundi(p.y))
	if not ids.has(key):
		ids[key] = astar.get_available_point_id()
		astar.add_point(ids[key], p)
	return ids[key]

func build(lines: Array) -> void:
	for line in lines:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var n := int(ceil(a.distance_to(b) / 12.0))
			var prev := _node(a)
			for k in range(1, n + 1):
				var cur := _node(b if k == n else a.lerp(b, float(k) / n))
				astar.connect_points(prev, cur)
				prev = cur

func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	return astar.get_point_path(astar.get_closest_point(a), astar.get_closest_point(b))

## Кольцевой маршрут «туда и обратно»: каждая сторона идёт по своей правой полосе.
func loop(world: World, a: Vector2, b: Vector2, offset: float, trim_a := 0.0, trim_b := 0.0) -> Array:
	var p := path(a, b)
	while p.size() > 2 and p[0].distance_to(a) < trim_a:
		p.remove_at(0)
	while p.size() > 2 and p[p.size() - 1].distance_to(b) < trim_b:
		p.remove_at(p.size() - 1)
	var out: Array = []
	for pass_n in 2:
		for i in p.size():
			var dir := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
			var q := p[i] + Vector2(-dir.y, dir.x) * offset
			var at := world.ground(q.x, q.y)
			at.y = maxf(at.y, 1.25)
			out.append(at)
		p.reverse()
	return out
