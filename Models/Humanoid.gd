class_name Humanoid
extends Node3D
## 3D-модель человека с суставами и процедурной анимацией.

const OUTFITS := {
	"civil_a": [Color(0.55, 0.22, 0.18), Color(0.2, 0.23, 0.32), Color(0.16, 0.1, 0.07), ""],
	"civil_b": [Color(0.25, 0.38, 0.45), Color(0.33, 0.27, 0.2), Color(0.55, 0.42, 0.2), ""],
	"civil_w": [Color(0.62, 0.55, 0.4), Color(0.34, 0.16, 0.22), Color(0.28, 0.12, 0.06), "scarf"],
	"trader": [Color(0.4, 0.3, 0.16), Color(0.18, 0.18, 0.16), Color(0.5, 0.5, 0.5), "hat"],
	"ally": [Color(0.5, 0.4, 0.22), Color(0.25, 0.24, 0.18), Color(0.12, 0.08, 0.05), "band"],
	"soldier": [Color(0.24, 0.28, 0.2), Color(0.2, 0.22, 0.17), Color(0.1, 0.1, 0.1), "helmet"],
	"guard": [Color(0.18, 0.2, 0.22), Color(0.15, 0.16, 0.17), Color(0.1, 0.1, 0.1), "cap"],
	"heavy": [Color(0.22, 0.2, 0.16), Color(0.16, 0.15, 0.12), Color(0.1, 0.1, 0.1), "helmet"],
	"boss": [Color(0.75, 0.72, 0.65), Color(0.72, 0.69, 0.62), Color(0.6, 0.6, 0.62), "phones"],
}
static var _cache := {}

var hips: Node3D
var torso: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var gun: MeshInstance3D
var phase := 0.0
var aim_blend := 0.0
var death_t := 0.0
var recoil := 0.0

static func _mesh(outfit: String, part: String) -> ArrayMesh:
	var key := outfit + part
	if _cache.has(key):
		return _cache[key]
	var o: Array = OUTFITS[outfit]
	var shirt: Color = o[0]
	var pants: Color = o[1]
	var hair: Color = o[2]
	var hat: String = o[3]
	var skin := Color(0.76, 0.55, 0.42)
	var boot := Color(0.12, 0.09, 0.07)
	var army := outfit in ["soldier", "guard", "heavy"]
	var k := MeshKit.new()
	match part:
		"hips":
			k.ball(Vector3.ZERO, Vector3(0.18, 0.13, 0.13), pants)
			k.box(Vector3(0, 0.07, 0), Vector3(0.34, 0.07, 0.25), boot)
		"torso":
			k.tube(Vector3(0, 0.02, 0), Vector3(0, 0.3, 0), 0.15, 0.2, shirt, 10)
			k.tube(Vector3(0, 0.3, 0), Vector3(0, 0.52, 0), 0.2, 0.17, shirt, 10)
			k.ball(Vector3(0, 0.5, 0), Vector3(0.25, 0.09, 0.13), shirt)
			k.tube(Vector3(0, 0.52, 0), Vector3(0, 0.62, 0), 0.06, 0.055, skin, 8, false)
			if army:
				k.box(Vector3(0, 0.3, -0.16), Vector3(0.32, 0.34, 0.07), Color(0.14, 0.16, 0.11))
				for x in [-0.1, 0.0, 0.1]:
					k.box(Vector3(x, 0.17, -0.2), Vector3(0.08, 0.12, 0.05), Color(0.2, 0.2, 0.13))
				k.box(Vector3(0.17, 0.46, 0), Vector3(0.1, 0.03, 0.15), Color(0.65, 0.12, 0.08))
			else:
				k.box(Vector3(0, 0.3, 0.19), Vector3(0.26, 0.3, 0.12), Color(0.3, 0.24, 0.16))
		"head":
			k.ball(Vector3(0, 0.13, 0), Vector3(0.115, 0.14, 0.12), skin, 10, 8)
			k.ball(Vector3(0, 0.18, 0.015), Vector3(0.125, 0.11, 0.13), hair, 10, 6)
			for x in [-0.043, 0.043]:
				k.ball(Vector3(x, 0.15, -0.108), Vector3(0.018, 0.012, 0.012), Color(0.08, 0.06, 0.05), 6, 4)
				k.box(Vector3(x, 0.175, -0.112), Vector3(0.05, 0.012, 0.015), hair * 0.7)
				k.ball(Vector3(x * 2.7, 0.13, 0), Vector3(0.02, 0.035, 0.025), skin * 0.9, 6, 4)
			k.tube(Vector3(0, 0.14, -0.11), Vector3(0, 0.1, -0.135), 0.014, 0.022, skin * 0.93, 5)
			k.box(Vector3(0, 0.065, -0.105), Vector3(0.055, 0.012, 0.012), Color(0.45, 0.24, 0.2))
			match hat:
				"helmet":
					k.ball(Vector3(0, 0.22, 0), Vector3(0.15, 0.11, 0.16), Color(0.2, 0.24, 0.16), 10, 6)
					k.tube(Vector3(0, 0.205, 0), Vector3(0, 0.23, 0), 0.165, 0.155, Color(0.17, 0.2, 0.13), 10)
				"cap":
					k.ball(Vector3(0, 0.23, 0), Vector3(0.13, 0.07, 0.135), Color(0.4, 0.08, 0.06))
					k.box(Vector3(0, 0.225, -0.15), Vector3(0.14, 0.02, 0.1), Color(0.4, 0.08, 0.06))
				"hat":
					k.tube(Vector3(0, 0.23, 0), Vector3(0, 0.25, 0), 0.22, 0.21, boot, 12)
					k.tube(Vector3(0, 0.25, 0), Vector3(0, 0.34, 0), 0.12, 0.1, boot, 10)
				"band":
					k.tube(Vector3(0, 0.205, 0), Vector3(0, 0.24, 0), 0.128, 0.128, Color(0.9, 0.6, 0.1), 10, false)
				"scarf":
					k.ball(Vector3(0, 0.19, 0.02), Vector3(0.14, 0.12, 0.145), Color(0.65, 0.2, 0.15))
				"phones":
					for x in [-0.125, 0.125]:
						k.ball(Vector3(x, 0.13, 0), Vector3(0.035, 0.06, 0.05), Color(0.1, 0.1, 0.1))
					k.box(Vector3(0, 0.29, 0), Vector3(0.26, 0.025, 0.04), Color(0.1, 0.1, 0.1))
		"arm":
			k.ball(Vector3.ZERO, Vector3(0.075, 0.08, 0.075), shirt)
			k.tube(Vector3.ZERO, Vector3(0, -0.28, 0), 0.065, 0.05, shirt, 8)
		"fore":
			k.ball(Vector3.ZERO, Vector3.ONE * 0.05, shirt)
			k.tube(Vector3.ZERO, Vector3(0, -0.2, 0), 0.05, 0.04, shirt, 8)
			k.tube(Vector3(0, -0.2, 0), Vector3(0, -0.27, 0), 0.035, 0.03, skin, 8)
			k.ball(Vector3(0, -0.31, 0), Vector3(0.04, 0.055, 0.035), skin)
		"leg":
			k.tube(Vector3.ZERO, Vector3(0, -0.43, 0), 0.095, 0.068, pants, 8)
		"shin":
			k.ball(Vector3.ZERO, Vector3.ONE * 0.068, pants)
			k.tube(Vector3.ZERO, Vector3(0, -0.34, 0), 0.068, 0.052, pants, 8)
			k.tube(Vector3(0, -0.28, 0), Vector3(0, -0.45, 0), 0.065, 0.062, boot, 8)
			k.box(Vector3(0, -0.445, -0.06), Vector3(0.12, 0.08, 0.24), boot)
	var m := k.mesh()
	_cache[key] = m
	return m

func _part(parent: Node3D, outfit: String, part: String, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var mi := MeshInstance3D.new()
	mi.mesh = Humanoid._mesh(outfit, part)
	mi.visibility_range_end = 220.0
	pivot.add_child(mi)
	parent.add_child(pivot)
	return pivot

func build(outfit: String, armed: bool, weapon := "rifle") -> void:
	hips = _part(self, outfit, "hips", Vector3(0, 0.95, 0))
	torso = _part(hips, outfit, "torso", Vector3(0, 0.05, 0))
	head = _part(torso, outfit, "head", Vector3(0, 0.58, 0))
	for s in [-1.0, 1.0]:
		var a := _part(torso, outfit, "arm", Vector3(s * 0.25, 0.48, 0))
		arms.append(a)
		elbows.append(_part(a, outfit, "fore", Vector3(0, -0.28, 0)))
		var l := _part(hips, outfit, "leg", Vector3(s * 0.1, -0.02, 0))
		legs.append(l)
		knees.append(_part(l, outfit, "shin", Vector3(0, -0.43, 0)))
	if armed:
		gun = WeaponModels.world_model(weapon)
		torso.add_child(gun)
		gun.position = Vector3(0.12, 0.2, -0.25)
		gun.rotation = Vector3(-0.3, 0.5, 0)

## speed — м/с; aiming, crouch, talking — состояние.
func animate(delta: float, speed: float, aiming: bool, crouch: bool, talking := false) -> void:
	var move := clampf(speed / 1.6, 0.0, 1.0)
	var run := clampf((speed - 2.0) / 2.5, 0.0, 1.0)
	phase += delta * (2.0 + speed * 2.1)
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 5.0)
	recoil = move_toward(recoil, 0.0, delta * 2.0)
	var sw := sin(phase) * move * (0.5 + run * 0.35)
	var cr := 1.0 if crouch else 0.0
	hips.position.y = 0.95 - cr * 0.35 + absf(cos(phase)) * 0.05 * move
	torso.rotation.x = -run * 0.22 - cr * 0.25
	torso.rotation.y = sin(phase) * 0.08 * move * (1.0 - aim_blend)
	torso.scale.y = 1.0 + sin(phase * 0.5) * 0.008
	head.rotation.y = sin(phase * 0.23) * 0.35 * (1.0 - move) * (1.0 - aim_blend)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		legs[i].rotation.x = sw * s + cr * 1.0
		knees[i].rotation.x = -maxf(0.0, -cos(phase) * s) * move * (0.9 + run * 0.7) - cr * 1.6
		var free := Vector3(-sw * s * 0.8, 0, s * 0.08)
		var elbow := 0.25 + run * 1.0
		if talking and i == 1:
			free = Vector3(0.5 + sin(phase * 1.7) * 0.2, 0, 0.15)
			elbow = 1.1
		if gun:
			var ready := Vector3(0.35 + sw * s * 0.1, 0, -s * 0.12)
			var aim := Vector3(1.25 + recoil, 0, -s * (0.35 if i == 0 else 0.05))
			free = ready.lerp(aim, aim_blend)
			elbow = lerpf(1.15, 0.45 if i == 0 else 0.25, aim_blend)
		arms[i].rotation = free
		elbows[i].rotation.x = elbow
	if gun:
		gun.position = Vector3(0.12, 0.2, -0.25).lerp(Vector3(0.14, 0.44, -0.42 + recoil * 0.3), aim_blend)
		gun.rotation = Vector3(-0.3, 0.5, 0).lerp(Vector3(recoil, 0.0, 0), aim_blend)

## Работа по хозяйству: наклоны и движения руками.
func work(delta: float) -> void:
	phase += delta * 3.0
	var s := sin(phase)
	hips.position.y = 0.88
	torso.rotation.x = -0.55 - s * 0.12
	legs[0].rotation.x = 0.25
	legs[1].rotation.x = -0.15
	knees[0].rotation.x = -0.35
	knees[1].rotation.x = -0.1
	for i in 2:
		arms[i].rotation = Vector3(0.9 + s * 0.45, 0, 0)
		elbows[i].rotation.x = 0.5 - s * 0.3

## Поза за рулём.
func sit() -> void:
	hips.position.y = 0.55
	for i in 2:
		legs[i].rotation.x = 1.45
		knees[i].rotation.x = -1.35
		arms[i].rotation = Vector3(0.95, 0, (-1.0 if i == 0 else 1.0) * -0.12)
		elbows[i].rotation.x = 0.55

func die(delta: float) -> void:
	death_t = minf(1.0, death_t + delta * 1.8)
	var e := death_t * death_t
	rotation.x = e * PI / 2
	position.y = e * 0.18
	arms[0].rotation = Vector3(0.3, 0, -e * 1.3)
	arms[1].rotation = Vector3(-0.2, 0, e * 1.1)
	knees[0].rotation.x = -e * 0.7
