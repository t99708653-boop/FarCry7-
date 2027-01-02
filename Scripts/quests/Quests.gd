class_name Quests
extends Node
## Основной сюжет, диалоги и торговля.

var main: Node
var convoy: Vehicle

const MAIN := [
	{"id": "tamara", "title": "Пепел на дороге", "text": "Поговорите с Тамарой в Ольховке", "type": "talk", "who": "tamara", "place": "olhovka"},
	{"id": "saw", "title": "Железный аргумент", "text": "Освободите Лесопилку от солдат Гранина", "type": "clear", "place": "saw"},
	{"id": "relay", "title": "Голос в эфире", "text": "Включите пульт у старого ретранслятора", "type": "use", "place": "relay"},
	{"id": "savely", "title": "Последний радист", "text": "Найдите Савелия у Волчьей пещеры", "type": "talk", "who": "savely", "place": "cave"},
	{"id": "convoy", "title": "Медная колонна", "text": "Уничтожьте рыжий грузовик с оборудованием", "type": "convoy", "place": "quarry"},
	{"id": "north", "title": "Гарнизон «Север»", "text": "Зачистите гарнизон, где держат Веру", "type": "clear", "place": "north"},
	{"id": "vera", "title": "Сестра", "text": "Поговорите с Верой в гарнизоне", "type": "talk", "who": "vera", "place": "north"},
	{"id": "map", "title": "Карта мин", "text": "Освободите Карьер: там сейф с картой мин", "type": "clear", "place": "quarry"},
	{"id": "lesch", "title": "Крыса в штабе", "text": "Остановите Леща в Староречье", "type": "kill", "who": "lesch", "place": "town"},
	{"id": "granin", "title": "Диктор", "text": "Возьмите станцию «Эфир» и найдите Гранина", "type": "kill", "who": "granin", "place": "station"},
	{"id": "end", "title": "Последняя передача", "text": "Подойдите к пульту станции и решите судьбу долины", "type": "use", "place": "station"},
]

const INTRO := "Долина Вельгар. Три недели назад пропала связь. Потом заговорил Диктор. Артём Лесков, радиоинженер, возвращается домой за сестрой."

func current() -> Dictionary:
	var i := int(Game.state.quest)
	return MAIN[i] if i < MAIN.size() else {}

func start() -> void:
	# цели, выполненные заранее, засчитываются
	_skip_done()
	if current().get("type") == "convoy":
		convoy = main.director.quest_convoy()

func target_pos() -> Vector3:
	var q := current()
	if q.is_empty():
		return Vector3.INF
	if q.type == "convoy" and is_instance_valid(convoy):
		return convoy.global_position
	if q.has("who"):
		var r: Dictionary = main.director.find(q.who)
		if not r.is_empty():
			return r.pos_now
	if q.type == "use":
		return console_pos(q.place)
	var pl := Game.place(q.place)
	return main.world.ground(pl.x, pl.z)

func console_pos(place: String) -> Vector3:
	var pl := Game.place(place)
	var off := Vector3(0, 0, 3.0) if place == "relay" else Vector3(0, 0, -pl.r * 0.68 + 3.0)
	return main.world.ground(pl.x + off.x, pl.z + off.z) + Vector3(0, 1.0, 0)

func advance() -> void:
	var q := current()
	if q.is_empty():
		return
	Game.state.quest = int(Game.state.quest) + 1
	Game.add_xp(200)
	Game.state.money = int(Game.state.money) + 150
	Sfx.play("quest")
	match q.id:
		"saw":
			give_weapon("rifle", "7.62", 120)
			radio("Тамара", "Автомат твой. Поймай сигнал на старом ретрансляторе, к северо-западу.")
		"convoy":
			give_weapon("dmr", ".308", 40)
			radio("Савелий", "Горит красиво. Веру держат в гарнизоне «Север». Иди, пока они не опомнились.")
		"map":
			radio("Вера", "Карта у тебя. Но Лещ узнал про передатчик. Он хочет взорвать мачту с минами или без. Останови его.")
		"lesch":
			give_weapon("shotgun", "12g", 30)
			radio("Гранин", "Вы убили моего лучшего покупателя, Артём. Приходите. Эфир ждёт.")
		"granin":
			radio("Вера", "Всё. Пульт у подножия мачты. До полуночи нужно решить, что уйдёт в эфир.")
	if not current().is_empty():
		Game.say("Новая задача: " + current().title)
	_skip_done()
	if current().get("type") == "convoy":
		convoy = main.director.quest_convoy()
	main.autosave()

func _skip_done() -> void:
	var q := current()
	if q.is_empty():
		return
	if (q.type == "clear" and Game.state.cleared.has(q.place)) or (q.type == "kill" and Game.state.killed.has(q.who)):
		advance()

func give_weapon(w: String, ammo: String, count: int) -> void:
	if not Game.state.weapons.has(w):
		Game.state.weapons.append(w)
		Game.say("Получено: " + WeaponSystem.DATA[w].name)
	Game.state.reserve[ammo] = int(Game.state.reserve.get(ammo, 0)) + count

func radio(who: String, text: String) -> void:
	main.hud.subtitle(who + ": " + text)
	Sfx.speak(text)

func on_cleared(place: String) -> void:
	var q := current()
	if q.get("type") == "clear" and q.place == place:
		advance()

func on_kill(who: String) -> void:
	var q := current()
	if q.get("type") == "kill" and q.who == who:
		advance()

func on_convoy() -> void:
	if current().get("type") == "convoy":
		advance()

func use_console() -> void:
	var q := current()
	if q.id == "relay":
		radio("Вера (запись)", "Артём, если ты это слышишь: не ищи меня. И что бы тебе ни сказали, не трогай мачту.")
		advance()
	elif q.id == "end":
		main.menus.dialog("Пульт станции «Эфир»", "Записи Гранина, приказы и карта минных полей у вас. Что уйдёт в эфир в полночь?", [
			["Передать отбой и обнародовать все записи", func(): _ending("voice")],
			["Передать отбой, обесточить и взорвать мачту", func(): _ending("silence")],
			["Ещё подумать", Callable()]])

func _ending(which: String) -> void:
	Game.state.ending = which
	var text := "Долина услышала всё. Через неделю пришли следователи. Вера дала показания первой: она строила передатчик под угрозой, но строила. Артём ждёт её у здания суда." if which == "voice" else "Мачта рухнула после последнего отбоя. Мины молчат. Записи сгорели вместе с пультом, и половина людей Гранина ушла чистыми. Зато этой ночью в долине впервые тихо."
	Game.state.quest = MAIN.size()
	main.autosave()
	Sfx.speak(text)
	main.menus.dialog("Конец: «%s»" % ("Голос долины" if which == "voice" else "Тишина"), text, [["Остаться в долине", Callable()], ["В главное меню", func(): main.to_menu()]])

func talk(npc: NPC) -> void:
	var kind: String = npc.rec.kind
	var q := current()
	var mine: bool = q.get("who", "") == kind and q.get("type") == "talk"
	var d := func(who: String, text: String, options: Array): main.menus.dialog(who, text, options)
	var done := func(): advance()
	match kind:
		"tamara":
			if mine:
				d.call("Тамара", "Артёмка... Вера жива, я слышала её голос по радио. Гранин называет себя Диктором: каждую полночь читает имена тех, кто ему не угодил. Утром их нет.", [
					["Где моя сестра?", func(): d.call("Тамара", "Этого никто не знает. Но на Лесопилке у солдат списки и оружие. Выбей их, и люди начнут говорить. Лещ из сопротивления поможет по рации.", [["Займусь Лесопилкой", done]])],
					["Кто такой Гранин?", func(): d.call("Тамара", "Двадцать лет вёл ночные эфиры на местном радио. Вежливый был человек. Потом приехали грузовики, и оказалось, что у него своя армия.", [["Понятно. Начну с Лесопилки", done]])]])
			else:
				d.call("Тамара", "Береги себя. У нас %s." % ("ты теперь свой" if int(Game.state.rep) >= 20 else "к чужим пока присматриваются"), [["До встречи", Callable()]])
		"savely":
			if mine:
				d.call("Савелий", "Сорок лет в эфире, и такого не слышал. В полночь станция шлёт не только голос, а ещё тихий тон. Сегодня по дороге идёт рыжий грузовик с блоками для усилителя.", [["Не доедет", done]])
			else:
				d.call("Савелий", "Тише. Волки и солдаты слышат одинаково хорошо.", [["Уже ухожу", Callable()]])
		"vera":
			if mine:
				d.call("Вера", "Я же просила не приходить. Меня не держат. Усилитель собрала я сама.", [["Ты работаешь на него?", func():
					d.call("Вера", "Под каждой деревней лежат заряды. Пока в полночь уходит тихий тон, они спят. Замолчит станция, и долины не станет. Гранин болен, а передатчик старый. Я чиню его, чтобы все дожили до утра.", [
						["И как это остановить?", func(): d.call("Вера", "Нужна карта мин из сейфа в Карьере. С ней можно подать настоящий отбой. И не говори Лещу. Кажется, он продаёт долину наёмникам.", [["Достану карту", done]])]])]])
			elif int(Game.state.quest) < 6:
				d.call("Вера", "Уходи. Сейчас не время.", [["...", Callable()]])
			else:
				d.call("Вера", "Я буду на связи. Делай, что решил.", [["Держись", Callable()]])
		"trader":
			shop()
		"ally":
			d.call("Партизан", "Эту точку держим мы. Передохни.", [["Пополнить патроны", func():
				for a in Game.state.reserve:
					Game.state.reserve[a] = maxi(int(Game.state.reserve[a]), int(WeaponSystem.AMMO_PRICE[a][0]))
				Sfx.play("pickup")], ["Бывай", Callable()]])
		_:
			var lines := ["Ночью не включай радио. Просто не включай.", "Олени ушли к реке, а волки за ними.", "Говорят, на «Борту семнадцать» осталось добро.", "Солдаты берут бензин в Карьере и не платят."]
			if int(Game.state.rep) >= 30:
				lines = ["Это ты освободил наших? Спасибо!", "Если что, двери для тебя открыты."]
			elif int(Game.state.rep) < -10:
				lines = ["Уходи. Нам такие гости не нужны."]
			d.call("Житель", lines[npc.rec.id % lines.size()], [["Ясно", Callable()]])

func price(base: int) -> int:
	return int(base * (1.0 - clampf(int(Game.state.rep) / 300.0, -0.15, 0.25)))

func shop() -> void:
	var options: Array = []
	var buy := func(cost: int, action: Callable) -> void:
		if int(Game.state.money) < cost:
			Game.say("Не хватает денег")
		else:
			Game.state.money = int(Game.state.money) - cost
			action.call()
			Sfx.play("pickup")
		shop()
	var med := price(60)
	options.append(["Аптечка — %d" % med, func(): buy.call(med, func(): Game.state.medkits = int(Game.state.medkits) + 1)])
	var need := {}
	for w in Game.state.weapons:
		var a: String = WeaponSystem.DATA[w].ammo
		if a != "":
			need[a] = true
	for a in need:
		var n: int = WeaponSystem.AMMO_PRICE[a][0]
		var c := price(WeaponSystem.AMMO_PRICE[a][1])
		options.append(["Патроны %s ×%d — %d" % [a, n, c], func(): buy.call(c, func(): Game.state.reserve[a] = int(Game.state.reserve[a]) + n)])
	for w in ["smg", "shotgun", "dmr", "sniper"]:
		if not Game.state.weapons.has(w):
			var c := price(WeaponSystem.DATA[w].price)
			options.append(["%s — %d" % [WeaponSystem.DATA[w].name, c], func(): buy.call(c, func(): give_weapon(w, WeaponSystem.DATA[w].ammo, int(WeaponSystem.DATA[w].mag) * 3))])
	if int(Game.state.skins) > 0:
		options.append(["Продать шкуры (%d) — +%d" % [Game.state.skins, int(Game.state.skins) * 45], func():
			Game.state.money = int(Game.state.money) + int(Game.state.skins) * 45
			Game.state.skins = 0
			shop()])
	options.append(["Закрыть", Callable()])
	main.menus.dialog("Торговец · у вас %d" % Game.state.money, "Всё проверенное. Почти всё стреляет.", options)
