class_name Devices
extends RefCounted
## Проверка подключённых клавиатуры, мыши и геймпада на Android.

const SOURCE_MOUSE := 0x2002

## Возвращает {keyboard, mouse, pad}; пустой словарь — проверить нельзя.
static func scan() -> Dictionary:
	if OS.get_name() != "Android" or not Engine.has_singleton("JavaClassWrapper"):
		return {}
	var cls = Engine.get_singleton("JavaClassWrapper").wrap("android.view.InputDevice")
	if cls == null:
		return {}
	var ids = cls.getDeviceIds()
	if ids == null:
		return {}
	var r := {"keyboard": false, "mouse": false, "pad": Input.get_connected_joypads().size() > 0}
	for id in ids:
		var d = cls.getDevice(id)
		if d == null or d.isVirtual():
			continue
		if d.getKeyboardType() == 2:
			r.keyboard = true
		if (int(d.getSources()) & SOURCE_MOUSE) == SOURCE_MOUSE:
			r.mouse = true
	return r
