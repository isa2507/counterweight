class_name WeightLadder
extends RefCounted
## Лестница: ранги, соперники, трофеи и сохранение. Силы в бою ничего из этого не даёт, меняется только вид.

## Ранг: [имя, с какого числа очков, сила ботов, что открывает].
const RANKS := [
	["Новичок", 0, 0.30, []],
	["Подручный", 40, 0.38, [["core", 1]]],
	["Кочегар", 100, 0.45, [["arena", 3], ["metal", 1]]],
	["Литейщик", 180, 0.52, [["core", 2]]],
	["Кузнец", 280, 0.59, [["arena", 2]]],
	["Цепник", 400, 0.66, [["metal", 2]]],
	["Молотобоец", 540, 0.73, [["arena", 4], ["core", 3]]],
	["Мастер", 700, 0.80, [["metal", 3]]],
	["Гроссмейстер", 880, 0.87, [["core", 4]]],
	["Чемпион", 1080, 0.94, [["metal", 4]]],
]
## Лиги: по два ранга, у каждой свой кубок. Кубок, как и ранг, не отнимают.
const LEAGUES := ["Медная лига", "Портовая лига", "Механическая лига", "Полярная лига", "Обсидиановая лига"]
static func league(r: int) -> int: return r / 2
const CORES := ["Гладкое", "Ребристое", "Шипастое", "Жернов", "Гранёное"]
const METALS := ["Чугун", "Медь", "Латунь", "Белая сталь", "Золото"]
const ARENAS := ["Литейная", "Котельная", "Цех", "Цепной док", "Ледяная кузня"]
const PRIZE := [30, 18, 11, 6, 2, -1, -4, -6]     # очки за место из восьми
const EARLY := [30, 18, 12, 8, 5, 3, 1, 0]        # на первых двух рангах не отнимаем
const HANDS := ["Болт", "Гайка", "Скоба", "Заклёпка"]      # подмастерья: дерутся слабее, в лестнице их нет
const KILL := 5                       # за каждого выбитого: охотиться выгоднее, чем прятаться
const REVENGE := 8
const STREAK := 5                     # за каждую победу подряд, начиная со второй, до 15
const TROPHY := 5                     # столько раз выбить соперника самому, чтобы получить его шлем

## Соперники. Шлем 0 - твой. style - прибавки к характеру бота, сила у всех по рангу.
const RIVALS := [
	{"name": "Решётка", "from": 0, "say": "Сначала запасётся, потом ударит", "style": {"greed": 2.5, "rush": -2.0}},
	{"name": "Колокол", "from": 0, "say": "Копит силу 3 и бьёт один раз", "style": {"load_": [0.0, 0.2, 6.0]}},
	{"name": "Клин", "from": 0, "say": "Лезет вплотную", "style": {"rush": 9.0, "gap": -2.0, "load_": [0.6, 1.7, 1.0]}},
	{"name": "Вентиль", "from": 1, "say": "Держится далеко", "style": {"rush": 5.0, "gap": 1.5}},
	{"name": "Шип", "from": 2, "say": "Бьёт часто и слабо", "style": {"load_": [1.0, 0.4, 0.0], "pause": 0.3}},
	{"name": "Шестерня", "from": 3, "say": "Летает по цепи", "style": {"leaps": 8.0, "rush": 3.0}},
	{"name": "Наковальня", "from": 4, "say": "Рвёт ядро тебе в спину", "style": {"yanks": 12.0}},
	{"name": "Якорь", "from": 5, "say": "Отбирает ядра на лету", "style": {"brave_": 0.6}},
]

var points := 0
var rank := 0                         # ранг не отнимают, теряются только очки внутри него
var fights := 0
var wins := 0
var streak := 0
var best_streak := 0
var foe := -1                         # кто выбил тебя в прошлый раз: придёт снова
var taken := [0, 0, 0, 0, 0, 0, 0, 0] # сколько раз ты выбил каждого
var lost := [0, 0, 0, 0, 0, 0, 0, 0]  # сколько раз каждый выбил тебя
var helm := 0                         # 0 свой, 1..8 шлем соперника
var core := 0
var metal := 0
var drill := false                    # разминку прошёл
var dash := false                     # знает про рывок и новый отбив: прошёл разминку 11-й версии или видел подсказки
var eight := false                    # видел подсказки боя на восьмерых
var edge := false                     # прошёл разминку «Выбей с арены»
var count := 0                        # растёт с каждым сохранением: по нему видно, какая запись новее
var next := [0, 1, 2]                 # кто выйдет в следующем бою
var arena := 1
var shop := false                     # «Цех» открыт ещё по старой лестнице, с 4-го ранга: открытое не отнимаем
var web := OS.has_feature("web")
var keep := true                      # для проверок: не сохранять
var all := false                      # мастерская: открыто всё

func _init() -> void:
	pass

# ---------- бой ----------
func skill() -> float: return RANKS[rank][2]

func floor_() -> int: return RANKS[rank][1]

func top() -> int: return RANKS[rank + 1][1] if rank + 1 < RANKS.size() else -1

func has_core(i: int) -> bool: return i == 0 or _opened("core", i)
func has_metal(i: int) -> bool: return i == 0 or _opened("metal", i)
func has_helm(i: int) -> bool: return i == 0 or all or taken[i - 1] >= TROPHY
func has_arena(i: int) -> bool: return i < 2 or _opened("arena", i) or (i == 2 and shop)

func _opened(kind: String, i: int) -> bool: return all or rank >= rank_of(kind, i)

static func rank_of(kind: String, i: int) -> int:
	for r in RANKS.size():
		if RANKS[r][3].has([kind, i]): return r
	return 0

static func gift(r: int) -> String:              # что открывает ранг, словами
	var out := []
	for g: Array in RANKS[r][3]:
		out.append("%s «%s»" % [{"core": "ядро", "metal": "броня", "arena": "арена"}[g[0]], {"core": CORES, "metal": METALS, "arena": ARENAS}[g[0]][g[1]]])
	return ", ".join(out)

## Кто и где в следующем бою. Обидчик приходит обязательно.
func draw_next() -> void:
	var all := range(RIVALS.size()).filter(func(i): return RIVALS[i].from <= rank and i != foe)
	all.shuffle()
	next = all.slice(0, 2 if foe >= 0 else 3)
	if foe >= 0: next.push_front(foe)
	var open := range(ARENAS.size()).filter(func(i): return has_arena(i) and i != arena)
	arena = open.pick_random()

## Итог боя. killer - кто выбил тебя (номер соперника или -1), beaten - кого выбил ты.
## Возвращает строки для экрана: [[за что, очки], ...] и что нового.
func result(place: int, beaten: Array, killer: int, fought := true) -> Dictionary:
	newer()
	var old := points
	var old_rank := rank
	var rows := []
	fights += 1
	var prize: int = (EARLY if rank < 2 else PRIZE)[place - 1]
	if not fought and rank >= 2 and prize > 0: rows.append(["%d-е место, но ни одного удара" % place, 0])      # отсиделся
	else: rows.append(["Победа" if place == 1 else "%d-е место" % place, prize])
	if not beaten.is_empty(): rows.append(["Выбито: %d" % beaten.size(), KILL * beaten.size()])
	if foe >= 0 and beaten.has(foe): rows.append(["Реванш: %s" % RIVALS[foe].name, REVENGE])
	streak = streak + 1 if place == 1 else 0
	best_streak = maxi(best_streak, streak)
	if place == 1: wins += 1
	if streak > 1: rows.append(["Побед подряд: %d" % streak, mini(STREAK * (streak - 1), 15)])
	var sum := 0
	for r in rows: sum += r[1]
	points = maxi(floor_(), points + sum)
	while top() >= 0 and points >= top(): rank += 1
	var fresh := []                                  # шлемы, взятые этим боем
	for i: int in beaten:
		if i < 0: continue
		taken[i] += 1
		if taken[i] == TROPHY: fresh.append(i)
	var was_foe := foe
	if killer >= 0:
		foe = killer
		lost[killer] += 1
	elif foe >= 0 and beaten.has(foe): foe = -1
	draw_next()
	if rank > old_rank:                              # открылась арена: следующий бой сразу на ней
		for g: Array in RANKS[rank][3]:
			if g[0] == "arena": arena = g[1]
	save()
	return {"rows": rows, "from": old, "to": points, "rank_from": old_rank, "rank_to": rank, "helms": fresh, "foe": foe, "was": was_foe}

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

func jump(n: int) -> void:                       # сразу в эту лигу
	rank = clampi(n * 2, 0, RANKS.size() - 1)
	points = RANKS[rank][1]
	draw_next()

# ---------- сохранение ----------
const KEYS := ["points", "rank", "fights", "wins", "streak", "best_streak", "foe", "taken", "lost", "helm", "core", "metal", "drill", "dash", "edge", "eight", "count", "next", "arena", "shop"]

func pack() -> String:
	var d := {}
	for k in KEYS: d[k] = get(k)
	return JSON.stringify(d)

func unpack(t: String) -> bool:
	var d = JSON.parse_string(t) if t != "" else null
	if not d is Dictionary or not d.has("points"): return false
	for k: String in KEYS:
		if not d.has(k): continue
		var now = get(k)
		if now is Array:
			if d[k] is Array and d[k].size() == now.size(): set(k, d[k].map(func(v): return int(v)))
		elif now is bool: set(k, bool(d[k]))
		else: set(k, int(d[k]))
	points = maxi(0, points)                         # чужая или старая запись не должна уронить игру
	rank = clampi(rank, 0, RANKS.size() - 1)
	if not d.has("shop"): shop = rank >= 3           # запись версии 5
	foe = clampi(foe, -1, RIVALS.size() - 1)
	helm = clampi(helm, 0, RIVALS.size())
	core = clampi(core, 0, CORES.size() - 1)
	metal = clampi(metal, 0, METALS.size() - 1)
	arena = clampi(arena, 0, ARENAS.size() - 1)
	if not has_arena(arena): arena = 0
	for i in 3: next[i] = clampi(next[i], 0, RIVALS.size() - 1)
	return true

func save() -> void:
	if not keep: return
	count += 1
	if web:
		JavaScriptBridge.eval("window.keepLadder && window.keepLadder(%s)" % JSON.stringify(pack()), true)
		return
	var f := FileAccess.open("user://ladder.json", FileAccess.WRITE)
	if f: f.store_string(pack())

func restore() -> void:
	if web: unpack(str(JavaScriptBridge.eval("window.ladder || ''", true)))
	elif FileAccess.file_exists("user://ladder.json"): unpack(FileAccess.get_file_as_string("user://ladder.json"))

## Запись с другого устройства могла прийти позже запуска. Проверяется только в меню.
func newer() -> bool:
	if not web or not keep: return false
	var t := str(JavaScriptBridge.eval("window.ladderLate || ''", true))
	if t == "": return false
	JavaScriptBridge.eval("window.ladderLate = ''", true)
	var d = JSON.parse_string(t)
	return d is Dictionary and int(d.get("count", 0)) > count and unpack(t)
