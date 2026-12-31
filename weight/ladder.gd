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
	["Гроссмейстер", 880, 0.87, [["arena", 0], ["core", 4]]],
	["Чемпион", 1080, 0.94, [["metal", 4]]],
]
## Лиги: по два ранга, у каждой свой кубок. Кубок, как и ранг, не отнимают.
const LEAGUES := ["Медная лига", "Портовая лига", "Механическая лига", "Полярная лига", "Обсидиановая лига"]
static func league(r: int) -> int: return r / 2
const CORES := ["Гладкое", "Ребристое", "Шипастое", "Жернов", "Гранёное"]
const METALS := ["Чугун", "Медь", "Латунь", "Белая сталь", "Золото", "Патина", "Воронёная сталь", "Побежалость"]      # с шестого - из сундука
const ARENAS := ["Сердце горна", "Котельная", "Цех", "Цепной док", "Ледяная кузня"]
const HOME := [1, 3, 2, 4, 0]                     # своя арена каждой лиги: бой за очки идёт только на ней
const PRIZE := [30, 15, 10, 5, 2, -1, -4, -6]     # очки за место из восьми
const EARLY := [30, 16, 11, 8, 5, 3, 1, 0]        # на первых двух рангах не отнимаем
const HANDS := ["Болт", "Гайка", "Скоба", "Заклёпка"]      # подмастерья: дерутся слабее, в лестнице их нет
const KILL := 7                       # за каждого выбитого: четвёртое место с двумя выбитыми дороже второго без них
const HELP := 3                       # ранил врага, а добил другой: очки за помощь
const FOUGHT := 3                     # столько попаданий, чтобы очки за место засчитали: отсиживаться невыгодно
const REVENGE := 8
const LUCK := 12                      # способность лежит в одном сундуке из стольких, чистая удача
const FEATS := [0, 1, 2, 3, 3]        # сколько из трёх соперников лестницы выходят со способностью, по лигам
const STREAK := 5                     # за каждую победу подряд, начиная со второй, до 15
const TROPHY := 5                     # столько раз выбить соперника самому, чтобы получить его шлем

## Соперники. Шлем 0 - твой. feats - две его способности, в бой берёт одну. style - прибавки к характеру бота, сила у всех по рангу.
const RIVALS := [
	{"name": "Решётка", "feats": [Trick.WALL, Trick.SNARE], "from": 0, "say": "Сначала запасётся, потом ударит", "style": {"greed": 2.5, "rush": -2.0}},
	{"name": "Колокол", "feats": [Trick.FIRE, Trick.PULSE], "from": 0, "say": "Копит смертельный удар", "style": {"load_": [0.0, 0.2, 6.0]}},
	{"name": "Клин", "feats": [Trick.HOOK, Trick.LINK], "from": 0, "say": "Лезет вплотную", "style": {"rush": 9.0, "gap": -2.0, "load_": [0.6, 1.7, 1.0]}},
	{"name": "Вентиль", "feats": [Trick.BANK, Trick.DECOY], "from": 1, "say": "Держится далеко", "style": {"rush": 5.0, "gap": 1.5}},
	{"name": "Шип", "feats": [Trick.TRIPLE, Trick.ZAP], "from": 2, "say": "Бьёт часто и слабо", "style": {"load_": [1.0, 0.4, 0.0], "pause": 0.3}},
	{"name": "Шестерня", "feats": [Trick.SWAP, Trick.DECOY], "from": 3, "say": "Летает по цепи", "style": {"leaps": 8.0, "rush": 3.0}},
	{"name": "Наковальня", "feats": [Trick.SNARE, Trick.HOOK], "from": 4, "say": "Рвёт ядро тебе в спину", "style": {"yanks": 12.0}},
	{"name": "Якорь", "feats": [Trick.MIRROR, Trick.WALL], "from": 5, "say": "Отбирает ядра на лету", "style": {"brave_": 0.6}},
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
var arena := 1                        # всегда арена своей лиги
var suit := 0
var trick := -1                       # выбранная способность, -1 нет
var cloth := 0
var skins := []                       # что выпало из сундуков, строками: WeightSkins
var chests := 0                       # ещё не открытые сундуки
var sure := 0                         # из них те, где точно способность: вещи кончились раньше
var taught := []                     # какие уроки туториала отработаны
var full := false                     # всё из доспехов открыто переключателем мастерской; заработанное в skins и taken при этом не меняется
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
func skill() -> float: return RANKS[rank][2]

func floor_() -> int: return RANKS[rank][1]

func top() -> int: return RANKS[rank + 1][1] if rank + 1 < RANKS.size() else -1

func has_core(i: int) -> bool: return i == 0 or _opened("core", i)
func has_metal(i: int) -> bool: return i == 0 or (_opened("metal", i) if i < WeightSkins.FIRST_INK else has_skin("metal", i))
func has_suit(i: int) -> bool: return i == 0 or has_skin("suit", i)
func has_cloth(i: int) -> bool: return i == 0 or has_skin("cloth", i)
func has_trick(i: int) -> bool: return i >= 0 and has_skin("trick", i)
func has_skin(kind: String, i: int) -> bool: return all or full or skins.has(WeightSkins.id(kind, i))
func has_helm(i: int) -> bool: return i == 0 or all or full or taken[i - 1] >= TROPHY
func has_arena(i: int) -> bool: return i == HOME[0] or _opened("arena", i) or i == 2 and shop or i == 0 and hearth

func _opened(kind: String, i: int) -> bool: return all or full and kind != "arena" or rank >= rank_of(kind, i)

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
	arena = HOME[league(rank)]

## Кто в каком шлеме выйдет: ты, соперники и подмастерья (-1). Подмастерья донашивают шлемы тех, кого в этом бою нет: все головы разные.
static func heads(mine: int, who: Array) -> Array:
	var out := [mine] + who.map(func(i: int) -> int: return i + 1)
	var spare := range(RIVALS.size() + 1).filter(func(i: int) -> bool: return not out.has(i) or i == 0 and mine != 0)
	for n in who.size(): if who[n] < 0 and not spare.is_empty(): out[n + 1] = spare.pop_front()
	return out

## Итог боя. killer - кто выбил тебя (номер соперника или -1), beaten - кого выбил ты.
## Возвращает строки для экрана: [[за что, очки], ...] и что нового.
func result(place: int, beaten: Array, killer: int, fought := true, helps := 0) -> Dictionary:
	newer()
	var old := points
	var old_rank := rank
	var rows := []
	fights += 1
	var prize: int = (EARLY if rank < 2 else PRIZE)[place - 1]
	if not fought and rank >= 2 and prize > 0: rows.append(["%d-е место, но почти без боя" % place, 0])      # отсиделся
	else: rows.append(["Победа" if place == 1 else "%d-е место" % place, prize])
	if not beaten.is_empty(): rows.append(["Выбито: %d" % beaten.size(), KILL * beaten.size()])
	if helps > 0: rows.append(["Помощь: %d" % helps, HELP * helps])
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
	var won := place == 1 and grant()
	save()
	return {"chest": won, "rows": rows, "from": old, "to": points, "rank_from": old_rank, "rank_to": rank, "helms": fresh, "foe": foe, "was": was_foe}

# ---------- сундуки ----------
## Чего ещё нет у игрока: вещи и отдельно способности.
func lots() -> Array[String]: return WeightSkins.pool().filter(func(w: String) -> bool: return not skins.has(w))
func crafts() -> Array[String]: return WeightSkins.crafts().filter(func(w: String) -> bool: return not skins.has(w))

## Сундук за победу. Пустых не бывает: когда вещи собраны, приходит только тот сундук, где лежит способность.
func grant() -> bool:
	if chests - sure < lots().size():
		chests += 1
		return true
	if crafts().size() <= sure or randi() % LUCK > 0: return false
	chests += 1
	sure += 1
	return true

## Урок туториала отработан: рядом с ним встанет галочка.
func learn(id: String) -> void:
	if taught.has(id): return
	taught.append(id)
	save()

## Первая способность достаётся каждому, но какая - решает лотерея: у всех двенадцати шанс равный. Остальные из сундуков.
func owed() -> bool: return not full and not all and not WeightSkins.crafts().is_empty() and crafts().size() == WeightSkins.crafts().size()

func draw_lot() -> String:
	if not owed(): return ""
	var what: String = crafts().pick_random()
	skins.append(what)
	sure = mini(sure, crafts().size())
	chests = mini(chests, lots().size() + sure)
	wear(what)
	save()
	return what

## Что лежало в сундуке. Повторов не бывает.
func open_chest() -> String:
	var things := lots()
	var arts := crafts()
	var what := ""
	if chests > sure and not things.is_empty(): what = arts.pick_random() if arts.size() > sure and randi() % LUCK == 0 else things.pick_random()
	elif sure > 0 and not arts.is_empty():
		what = arts.pick_random()
		sure -= 1
	if what == "": return ""
	chests -= 1
	skins.append(what)
	save()
	return what

func wear(what: String) -> void: set(WeightSkins.kind(what), WeightSkins.number(what))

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
	if not has_helm(helm): helm = 0
	if not has_core(core): core = 0
	if not has_metal(metal): metal = 0
	if not has_suit(suit): suit = 0
	if not has_cloth(cloth): cloth = 0
	if not has_trick(trick): trick = -1
	save()

func jump(n: int) -> void:                       # сразу в эту лигу
	rank = clampi(n * 2, 0, RANKS.size() - 1)
	points = RANKS[rank][1]
	draw_next()

# ---------- сохранение ----------
const KEYS := ["points", "rank", "fights", "wins", "streak", "best_streak", "foe", "taken", "lost", "helm", "core", "metal", "drill", "dash", "edge", "eight", "count", "next", "arena", "shop", "duel_book", "suit", "cloth", "skins", "chests", "hearth", "trick", "sure", "full", "taught"]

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
	rank = clampi(rank, 0, RANKS.size() - 1)
	if not d.has("shop"): shop = rank >= 3           # запись версии 5
	if not d.has("hearth"): hearth = true            # запись до версии 20
	foe = clampi(foe, -1, RIVALS.size() - 1)
	helm = clampi(helm, 0, RIVALS.size())
	core = clampi(core, 0, CORES.size() - 1)
	metal = clampi(metal, 0, METALS.size() - 1)
	arena = HOME[league(rank)]
	suit = clampi(suit, 0, WeightSkins.SUITS.size() - 1)
	cloth = clampi(cloth, 0, WeightSkins.CLOTHS.size() - 1)
	if not has_suit(suit): suit = 0
	if not has_cloth(cloth): cloth = 0
	if metal >= WeightSkins.FIRST_INK and not has_metal(metal): metal = 0
	if not has_trick(trick): trick = -1
	sure = clampi(sure, 0, crafts().size())
	chests = clampi(chests, 0, lots().size() + sure)
	sure = mini(sure, chests)
	for i in 3: next[i] = clampi(next[i], 0, RIVALS.size() - 1)
	for i in taken.size():
		taken[i]=maxi(0,taken[i])
		lost[i]=maxi(0,lost[i])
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
