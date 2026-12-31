class_name WeightSchool
extends Node
## Живой показ приёмов для вкладки «Туториал»: настоящий бой двоих по настоящим правилам, только ввод записан заранее.
## Показ идёт по кругу. Числа берутся из правил, поэтому текст не расходится с игрой.

signal turned_page                    # сменилась подпись или нажатая кнопка: лист пора перерисовать

const U := Weight.U
const IDLE := [0, 0, 0, -1, 0, 0, 0, 0]
const REST := 70                      # столько тиков тишины перед повтором
const CHAPTERS := ["ОСНОВЫ", "ЗАЩИТА", "ФИНТЫ", "СВЯЗКИ", "СПОСОБНОСТИ", "АРЕНА"]
const HALF := Vector2(4.8, 2.16)      # сколько клеток видно от середины

var pane := SubViewport.new()
var glass := TextureRect.new()        # окно показа: лежит поверх листа, крап бумаги на него не попадает
var view := WeightView.new()
var sim: Weight
var lesson := {}
var tick := 0
var stage := 0                        # какая подпись сейчас на экране
var pressed: Array[bool] = []         # какие кнопки урока горят
var glow: Array[int] = []             # до какого тика горит: щелчок короткий, глаз должен успеть
var seen := {}                        # что уже случилось: событие -> тик
var arena := 2
var wear := {}

func _ready() -> void:
	pane.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pane.disable_3d = true
	add_child(pane)
	pane.add_child(view)
	glass.texture = pane.get_texture()
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.tactical = true
	set_physics_process(false)

## r - где окно лежит на листе; рисуем в точках экрана, поэтому на большом мониторе картинка не мылится.
func fit(at: Rect2, scale: float) -> void:
	var r := at.size
	glass.position = at.position
	glass.size = r
	var px := Vector2i((r * scale).round())
	if pane.size == px: return
	pane.size = px
	pane.size_2d_override = Vector2i(r)
	pane.size_2d_override_stretch = true
	view.box = Rect2(Vector2.ZERO, r)

func show_(what: Dictionary) -> void:
	lesson = what
	set_physics_process(true)
	again()

func stop() -> void:
	set_physics_process(false)
	view.end_match()
	lesson = {}

func again() -> void:
	sim = Weight.new({"desktop": true, "duel_mode": true, "arena": arena, "seed": 3, "press": [9000, 9001, 9002, 9003], "limit": 9999, "trick_uses": 3, "tricks": [lesson.trick] if lesson.has("trick") else []})
	sim.sweep()
	for i in sim.cells.size(): sim.cells[i] = Weight.FREE
	sim.grates.clear(); sim.ice.clear(); sim.items.clear()
	sim.changed += 1
	var m := sim.mid(sim.HUB)
	for i in 2:
		var p := sim.players[i]
		var at: Vector2 = lesson.at[i]
		p.x = m.x + int(at.x * U); p.y = m.y + int(at.y * U)
		p.face = Weight.N / 2 * i
		p.safe = 0
		p.trick = lesson.get("trick", -1) if i == 0 else -1
		p.uses = 3
		sim.cores[i].x = p.x; sim.cores[i].y = p.y; sim.cores[i].state = Weight.HOME
	tick = 0
	stage = 0
	seen.clear()
	view.helms = [int(wear.get("helm", 0)), int(lesson.get("helm", 4))]
	view.balls = [int(wear.get("core", 0)), 1]
	view.metals = [int(wear.get("metal", 0)), 0]
	view.suits = [int(wear.get("suit", 0)), WeightView.DRESS[view.helms[1]]]
	view.cloths = [int(wear.get("cloth", 0)), 3]
	var c := Vector2(m) / U
	view.lens = Rect2(c - HALF, HALF * 2.0)
	view.start(sim)
	pressed.clear(); glow.clear()
	for k: String in lesson.keys:
		pressed.append(false)
		glow.append(0)
	turned_page.emit()

func _physics_process(_dt: float) -> void:
	if sim == null or lesson.is_empty(): return
	tick += 1
	var inp: Array = lesson.play.call(tick)
	sim.step(inp)
	view.sync()
	var news := false
	for e: Dictionary in sim.events:
		var name_ := "%s:%d" % [e.e, int(e.get("p", -1))]
		if not seen.has(name_): seen[name_] = []
		seen[name_].append(tick)
	while stage + 1 < lesson.marks.size() and _due(lesson.marks[stage + 1]):
		stage += 1
		news = true
	for n in lesson.keys.size():
		if _down(lesson.keys[n], inp[0]): glow[n] = tick + 14
		var on := tick < glow[n]
		if on != pressed[n]:
			pressed[n] = on
			news = true
	if news: turned_page.emit()
	if tick >= int(lesson.span): again()

## Подпись ждёт событие «имя:боец», которое случилось нужное число раз.
func _due(m: Array) -> bool: return seen.get(m[0], []).size() >= (m[2] if m.size() > 2 else 1)

static func _down(key: String, i: Array) -> bool:
	match key:
		"ЛКМ": return i[2] > 0 or i[4] == 2
		"ПКМ": return i[4] > 0
		"ПРОБЕЛ": return i[6] > 0
		"E": return i[5] > 0
		"F": return i[7] > 0
	return i[0] != 0 or i[1] != 0

func caption() -> String: return lesson.marks[stage][1] if not lesson.is_empty() else ""

static func sec(t: int) -> String:
	var s := "%.1f" % (t / 60.0)
	return s.trim_suffix(".0").replace(".", ",") + " с"

# ---------- уроки ----------
## at - где стоят двое, keys - кнопки, marks - подписи [событие, слова, какой раз], facts - строки под окном.
func all() -> Array:
	var r := Weight.DESKTOP
	return [
		{"id": "guard", "part": 1, "name": "Щит", "keys": ["ПКМ"], "at": [Vector2(-1.7, 0), Vector2(1.7, 0)], "span": 470, "play": _guard,
			"say": "Держи ПКМ и смотри на врага. Щит крепкий, но не вечный: пластины под здоровьем показывают, сколько он ещё выдержит.",
			"marks": [["", "Враг замахнулся: держи ПКМ"], ["guard:0", "Отбил. Одной пластины нет"], ["guard:0", "Второй удар, осталась одна", 2], ["unshield:0", "Третий выбил щит: ты открыт"]],
			"facts": [["Лёгкий, сильный, смертельный удар", "сбивают %d, %d и %d пластины из %d" % (r.guard_cost + [r.guard_max])], ["Пластины кончились", "шатает %s, без щита %s" % [sec(r.crack), sec(r.crack_cd)]], ["Никто не бьёт", "новая пластина раз в %s" % sec(r.guard_mend)]]},
		{"id": "feint", "part": 2, "name": "Ложный замах", "keys": ["ЛКМ", "ПКМ"], "at": [Vector2(-1.7, 0), Vector2(1.7, 0)], "span": 330, "play": _feint,
			"say": "Начни удар и щёлкни ПКМ: замах сброшен, а враг уже поднял щит. Опустит его зря и останется без защиты.",
			"marks": [["", "Замахнись: ЛКМ"], ["feint:0", "Щёлкни ПКМ: это был обман"], ["idle:1", "Враг опустил щит. Бей!"], ["hit:1", "Попал: закрыться было нечем"]],
			"facts": [["Поднял щит зря", "без щита %s" % sec(r.guard_idle)], ["Сбросил замах", "можно сразу бить снова"], ["Против него", "не хватай щит на каждый замах, уходи рывком"]]},
		{"id": "zap", "part": 4, "name": "Разряд", "trick": Trick.ZAP, "keys": ["ЛКМ", "F"], "at": [Vector2(-2.4, 1.0), Vector2(-0.3, 0.05)], "span": 330, "play": _zap,
			"say": "Брось ядро рядом с врагом, нажми F и шагни вбок: по цепи бежит ток, и ты проводишь ею по врагу. Щит тут не спасает.",
			"marks": [["", "Брось ядро рядом с врагом"], ["throw:0", "Цепь легла возле него"], ["trick:0", "Нажми F и шагни к нему"], ["hit:1", "Минус 1, щит не помог"]],
			"facts": [["Ток бежит", "%s, каждого бьёт один раз" % sec(Trick.ZAP_T)], ["Никого не задел", "сам открыт %s" % sec(Trick.OPEN)], ["Против него", "рывок проходит сквозь ток"]]},
	]

func _at(i: int, name_: String) -> int:
	var a: Array = seen.get("%s:%d" % [name_, i], [])
	return a.size()

## Враг трижды бьёт легко, я каждый раз поднимаю щит заранее, чтобы это был блок, а не перехват.
func _guard(t: int) -> Array:
	var beat := (t - 30) % 118
	var foe := [0, 0, int(t >= 30 and beat < 9 and t < 30 + 118 * 3), 2048, 0, 0, 0, 0]
	var mine := [0, 0, 0, 90, int(t >= 30 and beat < 44 and t < 30 + 118 * 3), 0, 0, 0]
	return [mine, foe]

func _feint(t: int) -> Array:
	var strike := t >= 124 and t < 131
	return [[0, 0, int(t >= 40 and t < 62 or strike), 0, int(t in [62, 63]), 0, 0, 0], [0, 0, 0, 2048 + 160, int(t >= 54 and t < 88), 0, 0, 0]]

func _zap(t: int) -> Array:
	return [[0, -100 * int(t > 52 and t < 96), int(t >= 40 and t < 48), 0, 0, 0, 0, int(t in [66, 67, 68, 69])], [0, 0, 0, 1900, int(t > 58 and t < 96), 0, 0, 0]]
