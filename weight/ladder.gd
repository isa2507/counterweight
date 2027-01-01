class_name WeightLadder
extends RefCounted
## Лестница: ранги, соперники, трофеи и сохранение. Силы в бою ничего из этого не даёт, меняется только вид.

## Дорога лиг: пять лиг по три ступени и «Легенда». Ступень: [с какого числа очков, сила ботов, что даёт].
## Начала лиг те же, что у прежних десяти рангов: старая запись остаётся в своей лиге.
const RANKS := [
	[0, 0.30, []], [30, 0.34, [["chests", 1]]], [65, 0.40, [["coins", 40]]],
	[100, 0.45, [["arena", 3], ["coins", 60]]], [155, 0.49, [["chests", 1]]], [215, 0.54, [["coins", 50]]],
	[280, 0.59, [["arena", 2], ["coins", 80]]], [360, 0.63, [["chests", 2]]], [450, 0.68, [["coins", 60]]],
	[540, 0.73, [["arena", 4], ["coins", 100]]], [650, 0.77, [["chests", 2]]], [760, 0.82, [["coins", 80]]],
	[880, 0.87, [["arena", 0], ["coins", 120]]], [1020, 0.90, [["chests", 3]]], [1180, 0.93, [["coins", 100]]],
	[1350, 0.95, [["chests", 5], ["coins", 300]]],
]
const STEPS := 3
const TOP := 15                       # «Легенда»: дальше очки растут без конца
const LEGEND := 100                   # и за каждые столько сверх прежнего рекорда сундук
const LEAGUES := ["Медная лига", "Портовая лига", "Механическая лига", "Полярная лига", "Обсидиановая лига", "Легенда"]
const ROMAN := ["I", "II", "III"]
## Номер лиги 0..4: «Легенда» играет на арене и бумаге последней.
static func league(r: int) -> int: return mini(r / STEPS, 4)
## Номер герба: у «Легенды» свой, шестой.
static func crest(r: int) -> int: return mini(r / STEPS, 5)
static func title(r: int) -> String: return LEAGUES[5] if r >= TOP else "%s %s" % [LEAGUES[r / STEPS], ROMAN[r % STEPS]]
const ARENAS := ["Сердце горна", "Котельная", "Цех", "Цепной док", "Ледяная кузня"]
const HOME := [1, 3, 2, 4, 0]                     # своя арена каждой лиги: бой за очки идёт только на ней
const PRIZE := [30, 15, 10, 5, 2, -1, -4, -6]     # очки за место из восьми
const EARLY := [30, 16, 11, 8, 5, 3, 1, 0]        # в первой лиге не отнимаем
const HANDS := ["Болт", "Гайка", "Скоба", "Заклёпка"]      # подмастерья: дерутся слабее, в лестнице их нет
const KILL := 7                       # за каждого выбитого: четвёртое место с двумя выбитыми дороже второго без них
const HELP := 3                       # ранил врага, а добил другой: очки за помощь
const FOUGHT := 3                     # столько попаданий, чтобы очки за место засчитали: отсиживаться невыгодно
const LUCK := 8                       # способность лежит в одном сундуке из стольких, чистая удача
const FEATS := [0, 1, 2, 3, 3]        # сколько из трёх соперников лестницы выходят со способностью, по лигам
## Гири - валюта магазина. Приходят только из игры: в сундуке за победу, за новую ступень и за пять побед над одним соперником.
const LOOT := [[60, 15], [30, 30], [10, 100]]      # что в сундуке: из ста сундуков столько-то, гирь в каждом
const RANK_COINS := 40                # столько давали за ранг до версии 32: нужно старым записям
const TROPHY_COINS := 25
const OLD_COINS := 20                 # за каждую вещь прежних бойцов, которых в игре больше нет
const STREAK := 5                     # за каждую победу подряд, начиная со второй, до 15
const TROPHY := 5                     # столько раз выбить соперника самому, чтобы получить за него гири

## Соперники. hero - кем выходит (Heroes.WHO). feats - три его способности, в бой берёт одну. style - прибавки к характеру бота, сила у всех по рангу.
const RIVALS := [
	{"name": "Решётка", "hero": 4, "feats": [Trick.WALL, Trick.SNARE, Trick.TAR], "from": 0, "say": "Сначала запасётся, потом ударит", "style": {"greed": 2.5, "rush": -2.0}},
	{"name": "Гудок", "hero": 0, "feats": [Trick.FIRE, Trick.PULSE, Trick.CHARGE], "from": 0, "say": "Копит смертельный удар", "style": {"load_": [0.0, 0.2, 6.0]}},
	{"name": "Клин", "hero": 3, "feats": [Trick.HOOK, Trick.LINK, Trick.CARRY], "from": 0, "say": "Лезет вплотную", "style": {"rush": 9.0, "gap": -2.0, "load_": [0.6, 1.7, 1.0]}},
	{"name": "Вентиль", "hero": 1, "feats": [Trick.BANK, Trick.DECOY, Trick.VEIL], "from": 1, "say": "Держится далеко", "style": {"rush": 5.0, "gap": 1.5}},
	{"name": "Шип", "hero": 6, "feats": [Trick.TRIPLE, Trick.ZAP, Trick.DRILL], "from": 3, "say": "Бьёт часто и слабо", "style": {"load_": [1.0, 0.4, 0.0], "pause": 0.3}},
	{"name": "Шестерня", "hero": 2, "feats": [Trick.SWAP, Trick.MARK, Trick.HATCH], "from": 4, "say": "Летает по цепи", "style": {"leaps": 8.0, "rush": 3.0}},
	{"name": "Наковальня", "hero": 5, "feats": [Trick.SNARE, Trick.MAGNET, Trick.KICK], "from": 6, "say": "Рвёт ядро тебе в спину", "style": {"yanks": 12.0}},
	{"name": "Якорь", "hero": 7, "feats": [Trick.MIRROR, Trick.WALL, Trick.ICE], "from": 7, "say": "Отбирает ядра на лету", "style": {"brave_": 0.6}},
]

var points := 0
var rank := 0                         # ступень не отнимают, теряются только очки внутри неё
var road := 2                         # запись уже по дороге лиг, а не по прежним десяти рангам
var peak := 0                         # рекорд очков: по нему «Легенда» считает сундуки
var fights := 0
var wins := 0
var streak := 0
var best_streak := 0
var taken := [0, 0, 0, 0, 0, 0, 0, 0] # трофеи прежних версий: счёт с соперниками убран, нужно только старым записям
var hero := 0                         # каким персонажем выходишь: Heroes.WHO
var ball := 0                         # и чьё ядро на цепи
var deep := 0                         # кампания: сколько залов Котельной пройдено за один спуск
var sunk := 0                         # и сколько раз побеждён Литейщик
var coins := 0                        # гири
var drill := false                    # разминку прошёл
var dash := false                     # знает про рывок и новый отбив: прошёл разминку 11-й версии или видел подсказки
var eight := false                    # видел подсказки боя на восьмерых
var edge := false                     # прошёл разминку «Выбей с арены»
var count := 0                        # растёт с каждым сохранением: по нему видно, какая запись новее
var next := [0, 1, 2]                 # кто выйдет в следующем бою
var arena := 1                        # всегда арена своей лиги
var trick := -1                       # способность на F, -1 нет
var jig := 0                          # надетый танец: он на клавише H, им и празднуют победу
var spare := -1                       # и на Q
var skins := []                       # что куплено и что выпало, строками: WeightSkins
var chests := 0                       # неоткрытые сундуки: копятся, сколько угодно
var taught := []                     # какие уроки туториала отработаны
var full := false                     # все персонажи и способности открыты переключателем мастерской; заработанное в skins и taken при этом не меняется
var hearth := false                   # «Сердце горна» было открыто всем до версии 20: открытое не отнимаем
var shop := false                     # «Цех» открыт ещё по старой лестнице, с 4-го ранга: открытое не отнимаем
var web := OS.has_feature("web")
var keep := true                      # для проверок: не сохранять
var all := false                      # мастерская: открыто всё
var duels := WeightDuels.new()        # своя лига у дуэлей
var duel_book: Array:                 # её запись одной строкой чисел
	get: return duels.pack()
	set(v): duels.unpack(v)

func _init() -> void:
	pass

# ---------- бой ----------
func skill() -> float: return RANKS[rank][1]

func floor_() -> int: return RANKS[rank][0]

func top() -> int: return RANKS[rank + 1][0] if rank + 1 < RANKS.size() else -1

## Спуск окончен: rooms - сколько залов пройдено. Возвращает, что за это дали.
const SUNK_FIRST := 150
const SUNK_NEXT := 20
func delve(rooms: int) -> Dictionary:
	var best := rooms > deep
	deep = maxi(deep, rooms)
	var won := rooms == Descent.ROOMS.size()
	var got := 0
	if won:
		got = SUNK_FIRST if sunk == 0 else SUNK_NEXT
		sunk += 1
		coins += got
	save()
	return {"rooms": rooms, "won": won, "first": won and sunk == 1, "coins": got, "best": best}

## Совсем новый человек на компьютере: сначала первый урок.
func raw() -> bool: return WeightView.PC and not drill and fights == 0 and deep == 0 and not full and not all
## Бои за очки открывает первый пройденный зал кампании. Кто уже играл за очки, ничего не теряет.
func ranked() -> bool: return not WeightView.PC or deep > 0 or fights > 0 or full or all
func has_hero(i: int) -> bool: return Heroes.price(i) == 0 or has_skin("hero", i)
func has_ball(i: int) -> bool: return (sunk > 0 or full or all) if i == Heroes.LADLE else has_hero(i)      # ядро приходит вместе с персонажем
func bought(i: int) -> bool: return Heroes.price(i) == 0 or skins.has(WeightSkins.id("hero", i))
## Вторая способность, если она есть и не та же самая.
func second() -> int: return spare if has_trick(spare) and spare != trick else -1

func has_dance(i: int) -> bool: return i == 0 or i > 0 and i < Dance.NAMES.size() and has_skin("dance", i)
func has_jig(i: int) -> bool: return has_dance(i)
func buy_dance(i: int) -> bool:
	if i < 1 or i >= Dance.NAMES.size() or has_dance(i) or coins < Dance.PRICE[i]: return false
	coins -= Dance.PRICE[i]
	skins.append(Dance.id(i))
	jig = i
	save()
	return true

## Положить способность на клавишу: 0 - F, 1 - Q. Лежала на другой - меняются местами.
func put(i: int, n: int) -> void:
	if not has_trick(i): return
	var was := [trick, second()]
	if was[1 - n] == i: was[1 - n] = was[n]
	was[n] = i
	trick = was[0]
	spare = was[1]
	if trick < 0:
		trick = spare
		spare = -1

## Новая ложится на пустую клавишу, а если заняты обе, то на n.
func place(i: int, n := 0) -> void:
	if i == trick or i == second(): return
	put(i, 0 if not has_trick(trick) else 1 if second() < 0 else n)

func has_trick(i: int) -> bool: return i >= 0 and has_skin("trick", i)
func has_skin(kind: String, i: int) -> bool: return all or full or skins.has(WeightSkins.id(kind, i))
func has_arena(i: int) -> bool: return i == HOME[0] or _opened("arena", i) or i == 2 and shop or i == 0 and hearth

func _opened(kind: String, i: int) -> bool: return all or full and kind != "arena" or rank >= rank_of(kind, i)

static func rank_of(kind: String, i: int) -> int:
	for r in RANKS.size():
		if RANKS[r][2].has([kind, i]): return r
	return 0

static func gift(r: int) -> String:              # что даёт ступень, словами
	var out := []
	for g: Array in RANKS[r][2]:
		match g[0]:
			"arena": out.append("арена «%s»" % ARENAS[g[1]])
			"chests": out.append("сундук" if g[1] == 1 else "%d сундука" % g[1] if g[1] < 5 else "%d сундуков" % g[1])
			"coins": out.append(WeightSkins.coins(g[1]))
	return ", ".join(out)

## Награда ступени сразу у тебя.
func _reward(r: int) -> void:
	for g: Array in RANKS[r][2]:
		if g[0] == "chests": chests += g[1]
		elif g[0] == "coins": coins += g[1]

## Кто и где в следующем бою.
func draw_next() -> void:
	var all := range(RIVALS.size()).filter(func(i): return RIVALS[i].from <= rank)
	all.shuffle()
	next = all.slice(0, 3)
	arena = HOME[league(rank)]

## Кто кем выйдет: ты, соперники и подмастерья (-1). Все восемь разные: чей облик уже занят тобой, берёт свободный.
static func cast(mine: int, who: Array) -> Array:
	return Heroes.cast(mine, who.map(func(i: int) -> int: return RIVALS[i].hero if i >= 0 else -1))

## Итог боя. beaten - кого выбил ты.
## Возвращает строки для экрана: [[за что, очки], ...] и что нового.
func result(place: int, beaten: Array, fought := true, helps := 0) -> Dictionary:
	newer()
	var old := points
	var old_rank := rank
	var rows := []
	fights += 1
	var prize: int = (EARLY if rank < STEPS else PRIZE)[place - 1]
	if not fought and rank >= STEPS and prize > 0: rows.append(["%d-е место, но почти без боя" % place, 0])      # отсиделся
	else: rows.append(["Победа" if place == 1 else "%d-е место" % place, prize])
	if not beaten.is_empty(): rows.append(["Выбито: %d" % beaten.size(), KILL * beaten.size()])
	if helps > 0: rows.append(["Помощь: %d" % helps, HELP * helps])
	streak = streak + 1 if place == 1 else 0
	best_streak = maxi(best_streak, streak)
	if place == 1: wins += 1
	if streak > 1: rows.append(["Побед подряд: %d" % streak, mini(STREAK * (streak - 1), 15)])
	var sum := 0
	for r in rows: sum += r[1]
	points = maxi(floor_(), points + sum)
	var purse := coins
	var boxes := chests
	while top() >= 0 and points >= top():
		rank += 1
		_reward(rank)
	var laps := 0                                    # «Легенда»: сундук за каждую новую сотню
	if rank == TOP:
		laps = maxi(0, (points - RANKS[TOP][0]) / LEGEND - maxi(0, peak - RANKS[TOP][0]) / LEGEND)
		chests += laps
	peak = maxi(peak, points)
	boxes = chests - boxes
	draw_next()
	if place == 1: grant()
	save()
	return {"chest": place == 1, "coins": coins - purse, "boxes": boxes, "laps": laps, "rows": rows, "from": old, "to": points, "rank_from": old_rank, "rank_to": rank}

# ---------- сундуки и магазин ----------
## Каких способностей ещё нет.
func crafts() -> Array[String]: return WeightSkins.crafts().filter(func(w: String) -> bool: return not skins.has(w))

## Сундук за победу. Открывать сразу не обязательно: они копятся.
func grant() -> void: chests += 1

## Урок туториала отработан: рядом с ним встанет галочка.
func learn(id: String) -> void:
	if taught.has(id): return
	taught.append(id)
	save()

## Первая способность достаётся каждому, но какая - решает лотерея: у всех шанс равный. Остальные из сундуков.
func owed() -> bool: return not full and not all and not WeightSkins.crafts().is_empty() and crafts().size() == WeightSkins.crafts().size()

func draw_lot() -> String:
	if not owed(): return ""
	var what: String = crafts().pick_random()
	skins.append(what)
	wear(what)
	save()
	return what

## Что лежало в сундуке: способность в одном из восьми, в остальных гири. Повторов способностей не бывает.
## Возвращает "trick_4" или "coins_30"; пустая строка - сундуков нет.
func open_chest(write := true) -> String:
	if chests <= 0: return ""
	chests -= 1
	var arts := crafts()
	var what := ""
	if not arts.is_empty() and randi() % LUCK == 0:
		what = arts.pick_random()
		skins.append(what)
	else:
		var luck := randi() % 100
		for q: Array in LOOT:
			what = WeightSkins.id("coins", q[1])
			luck -= q[0]
			if luck < 0: break
		coins += WeightSkins.number(what)
	if write: save()
	return what

## Все накопленные разом: [сколько было, сколько гирь, какие способности].
func open_all() -> Array:
	var many := chests
	var sum := 0
	var arts := []
	while chests > 0:
		var what := open_chest(false)
		if WeightSkins.kind(what) == "trick": arts.append(WeightSkins.number(what))
		else: sum += WeightSkins.number(what)
	if many > 0: save()
	return [many, sum, arts]

## Купить способность, которой ещё нет. Те же самые лежат в сундуках.
func buy_trick(i: int) -> bool:
	var what := WeightSkins.id("trick", i)
	if i < 0 or i >= Trick.NAMES.size() or skins.has(what) or coins < WeightSkins.CRAFT: return false
	coins -= WeightSkins.CRAFT
	skins.append(what)
	place(i)
	save()
	return true

## Купить персонажа или скин. Скин надевается и без самого персонажа: он сам по себе целый облик.
func buy(i: int) -> bool:
	if i < 0 or i >= Heroes.SOLD or bought(i) or coins < Heroes.price(i): return false
	coins -= Heroes.price(i)
	skins.append(WeightSkins.id("hero", i))
	hero = i
	ball = i
	save()
	return true

func wear(what: String) -> void:
	if WeightSkins.kind(what) == "trick": place(WeightSkins.number(what))
	else: set(WeightSkins.kind(what), WeightSkins.number(what))

# ---------- мастерская ----------
## Ненастоящая лестница для проверки игры: всё открыто, лигу выбирают, запись игрока не трогается.
static func lab(from: WeightLadder) -> WeightLadder:
	var z := WeightLadder.new()
	z.unpack(from.pack())
	z.keep = false
	z.all = true
	z.drill = true
	z.dash = true
	return z

## Открыть в обычном профиле все скины и способности или вернуть как заработано. Ранг, очки и сундуки не трогает.
func unlock(on: bool) -> void:
	newer()
	full = on
	if not has_hero(hero): hero = 0
	if not has_ball(ball): ball = 0
	if not has_trick(trick): trick = -1
	spare = second()
	save()

func jump(n: int) -> void:                       # сразу в эту лигу
	rank = clampi(n * STEPS, 0, RANKS.size() - 1)
	points = RANKS[rank][0]
	draw_next()

# ---------- сохранение ----------
const KEYS := ["points", "rank", "road", "peak", "fights", "wins", "streak", "best_streak", "taken", "hero", "ball", "coins", "drill", "dash", "edge", "eight", "count", "next", "arena", "shop", "duel_book", "skins", "chests", "hearth", "trick", "spare", "jig", "full", "taught", "deep", "sunk"]

func pack() -> String:
	var d := {}
	for k in KEYS: d[k] = get(k)
	return JSON.stringify(d)

# JSON round-trips integers as real numbers. Reject containers/missing fields,
# not valid older numeric saves. Bound pathological numbers before int conversion.
static func _number(v:Variant,fallback:int) -> int:
	if v is int: return clampi(v,-9007199254740991,9007199254740991)
	if v is float:
		if is_nan(v) or is_inf(v): return fallback
		return int(clampf(v,-9007199254740991.0,9007199254740991.0))
	if v is String and v.is_valid_int(): return clampi(v.to_int(),-9007199254740991,9007199254740991)
	return fallback

static func _valid_record(d:Variant) -> bool:
	return d is Dictionary and d.has("points") and _number(d.points,-1)>=0

static func _parse_record(t:String) -> Variant:
	if t.is_empty():return null
	var parser:=JSON.new()
	return parser.data if parser.parse(t)==OK else null

func unpack(t: String) -> bool:
	var d:Variant = _parse_record(t)
	if not _valid_record(d): return false
	for k: String in KEYS:
		if not d.has(k): continue
		var now = get(k)
		if k == "skins" or k == "taught":        # незнакомое из новой версии не выбрасываем
			if d[k] is Array: set(k, d[k].filter(func(w: Variant) -> bool: return w is String and w.length() < 24).slice(0, 400))
		elif now is Array:
			if d[k] is Array and d[k].size() == now.size():
				var fixed:= []
				for i in now.size(): fixed.append(_number(d[k][i],int(now[i])))
				set(k,fixed)
		elif now is bool:
			if d[k] is bool: set(k,d[k])
			elif d[k] is int or d[k] is float: set(k,_number(d[k],int(now))!=0)
			elif d[k] is String and d[k].to_lower() in ["true","false","0","1"]: set(k,d[k].to_lower() in ["true","1"])
		else: set(k,_number(d[k],int(now)))
	points = maxi(0, points)                         # чужая или старая запись не должна уронить игру
	var old_rank := rank
	if not d.has("road"):                            # запись до версии 32: десять рангов стали ступенями
		old_rank = clampi(rank, 0, 9)
		points = maxi(points, [0, 40, 100, 180, 280, 400, 540, 700, 880, 1080][old_rank])
		rank = 0
		while rank < TOP and points >= RANKS[rank + 1][0]: rank += 1
		peak = points
	road = 2
	peak = maxi(peak, points)
	rank = clampi(rank, 0, RANKS.size() - 1)
	if not d.has("shop"): shop = old_rank >= 3           # запись версии 5
	if not d.has("hearth"): hearth = true            # запись до версии 20
	hero = clampi(hero, 0, Heroes.SOLD - 1)
	deep = clampi(deep, 0, Descent.ROOMS.size())
	sunk = maxi(0, sunk)
	ball = clampi(ball, 0, Heroes.LADLE)
	coins = clampi(coins, 0, 9999999)
	arena = HOME[league(rank)]
	for i in taken.size(): taken[i] = maxi(0, taken[i])
	if not d.has("coins"):                           # запись до версии 30: прежних бойцов больше нет, их вещи и трофеи стали гирями
		coins = RANK_COINS * old_rank + TROPHY_COINS * taken.filter(func(n: int) -> bool: return n >= TROPHY).size()
		for w: String in skins: if WeightSkins.kind(w) in WeightSkins.OLD: coins += OLD_COINS
		skins = skins.filter(func(w: String) -> bool: return not WeightSkins.kind(w) in WeightSkins.OLD)
	if not has_hero(hero): hero = 0
	if not has_ball(ball): ball = 0
	if not has_trick(trick): trick = -1
	if not d.has("spare"):                          # запись до второй способности: берём первую из своих
		for i in Trick.NAMES.size(): if spare < 0 and trick >= 0 and i != trick and has_trick(i): spare = i
	spare = second()
	if not has_dance(jig): jig = 0
	chests = clampi(chests, 0, 9999)
	for i in 3: next[i] = clampi(next[i], 0, RIVALS.size() - 1)
	fights=maxi(0,fights);wins=clampi(wins,0,fights)
	streak=clampi(streak,0,wins);best_streak=clampi(maxi(streak,best_streak),0,wins)
	count=maxi(0,count)
	# A malformed legacy point total may be below a saved rank; keep earned rank.
	points=maxi(points,floor_())
	return true

func save() -> void:
	if not keep: return
	count += 1
	if web:
		JavaScriptBridge.eval("window.keepLadder && window.keepLadder(%s)" % JSON.stringify(pack()), true)
		return
	if OS.has_feature("pc"):
		if not _atomic_save("user://ladder.json",pack()):
			count-=1
			push_warning("COUNTERWEIGHT: сохранение не записано; предыдущая запись оставлена.")
		return
	var f := FileAccess.open("user://ladder.json", FileAccess.WRITE)
	if f: f.store_string(pack())

## Write the entire new record first. Preserve one valid prior record, never
## overwrite a good backup with an incomplete/corrupted primary. No deletion
## of the previous good save if the replacement fails.
static func _write_then_replace(path:String,content:String) -> bool:
	var temp:=path+".tmp"
	var f:=FileAccess.open(temp,FileAccess.WRITE)
	if f==null:return false
	f.store_string(content)
	f.flush()
	var good:=f.get_error()==OK
	f.close()
	if not good:return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))==OK

static func _atomic_save(path:String,content:String) -> bool:
	if FileAccess.file_exists(path):
		var old:=FileAccess.get_file_as_string(path)
		if _valid_record(_parse_record(old)):
			if not _write_then_replace(path+".bak",old): return false
	return _write_then_replace(path,content)

func restore() -> void:
	if web: unpack(str(JavaScriptBridge.eval("window.ladder || ''", true)))
	else: _restore_path("user://ladder.json",OS.has_feature("pc"))

func _restore_path(path:String,backup:bool) -> bool:
	if FileAccess.file_exists(path) and unpack(FileAccess.get_file_as_string(path)): return true
	return backup and FileAccess.file_exists(path+".bak") and unpack(FileAccess.get_file_as_string(path+".bak"))

## Запись с другого устройства могла прийти позже запуска. Проверяется только в меню.
func newer() -> bool:
	if not web or not keep: return false
	var t := str(JavaScriptBridge.eval("window.ladderLate || ''", true))
	if t == "": return false
	JavaScriptBridge.eval("window.ladderLate = ''", true)
	var d = JSON.parse_string(t)
	return d is Dictionary and int(d.get("count", 0)) > count and unpack(t)
