class_name Heroes
extends RefCounted
## Персонажи и их скины: кто это, сколько стоит и как рисуется. Меняют только вид, силы не дают.
## Рисунки снимает art/weight/heroes/make: семь поз и ядро с 24 сторон, цвет игрока отдельным листом, чтобы его менять.
## Размеры те же, что у прежних бойцов: в сантиметр попадания рисунок не вмешивается.

## of - чей это скин, -1 у самого персонажа. Ядро у каждого своё, и носить его можно с любым.
const WHO := [
	{"name": "Звонарь", "file": "ringer", "ball": "Колокол", "price": 0, "of": -1, "say": "Звонил, когда завод опускался. Потом звонить запретили"},
	{"name": "Водолаз", "file": "diver", "ball": "Морская мина", "price": 150, "of": -1, "say": "Один спускался в Провал и вернулся. Что видел, забыл в горне"},
	{"name": "Часовщик", "file": "clock", "ball": "Часы", "price": 150, "of": -1, "say": "Считал, сколько заводу осталось. Стрелки остановил сам"},
	{"name": "Пильщик", "file": "saw", "ball": "Пила", "price": 200, "of": -1, "say": "Хотел перепилить балку. Теперь пилы растут из него"},
	{"name": "Каторжник", "file": "convict", "ball": "Кандальный шар", "price": 200, "of": -1, "say": "Сюда пришёл уже в цепях. Остальным их надели здесь"},
	{"name": "Фарфор", "file": "porc", "ball": "Белый колокол", "price": 400, "of": 0, "say": "Звонарь после сотой отливки. Треснул, и его склеили золотом"},
	{"name": "Шут", "file": "jester", "ball": "Бубенец", "price": 400, "of": 0, "say": "Смеялся, что завод падает. Смеяться оказалось некому"},
	{"name": "Буй", "file": "buoy", "ball": "Поплавок", "price": 400, "of": 0, "say": "Светил кораблям в доке, пока корабли приходили"},
	# дальше не продаются: хозяин Котельной и его подручные, выходят в кампании. Ядро хозяина - награда за победу над ним
	{"name": "Литейщик", "file": "founder", "ball": "Ковш", "price": 0, "of": -1, "say": "Первый противовес. Держит завод дольше, чем помнит себя"},
	{"name": "Кочегар", "file": "stoker", "ball": "Уголь", "price": 0, "of": -1, "say": "Отлит наспех из угля. Имени не дали"},
	{"name": "Заслонка", "file": "gate", "ball": "Дверца", "price": 0, "of": -1, "say": "Стережёт печь. Кого туда ведут, не смотрит"},
	{"name": "Молотобоец", "file": "smith", "ball": "Боёк", "price": 0, "of": -1, "say": "Куёт цепи для всех. Первую выковал себе"},
]
const SOLD := 8                       # столько персонажей у игрока, остальные строки - враги
const LADLE := 8                      # ядро Литейщика: единственное, которое не купить
enum { STAND, RUN_A, RUN_B, HOLD, THROW, STRIKE, GUARD, BALL }
const SIDES := 24
const TURN := TAU / SIDES
const UNIT := 2.02 / 288.0            # клеток в одной точке листа: боец и ядро сняты в разном размере
const UNIT_BALL := 1.30 / 222.0
const TINTS := (BALL + 1) * SIDES     # с этого места таблицы лежит цвет игрока, дальше жар ядра
const HEAT := TINTS * 2
## Где правый кулак в каждой позе: оттуда идёт цепь.
const FIST := [Vector2(0.60, -0.25), Vector2(0.32, -0.40), Vector2(0.64, -0.17), Vector2(0.62, -0.15), Vector2(0.48, -0.36), Vector2(0.72, -0.19), Vector2(0.55, -0.22)]

static var maps := {}

static func title(i: int) -> String: return WHO[i].name
static func price(i: int) -> int: return WHO[i].price
static func sheets(i: int) -> Array[String]: return ["rich/hero_" + WHO[i].file, "rich/tint_" + WHO[i].file]

static func _map(i: int) -> PackedInt32Array:
	if not maps.has(i):
		var raw := Marshalls.base64_to_raw(HeroMap.AT[i])
		var out := PackedInt32Array()
		out.resize(raw.size() / 2)
		for n in out.size(): out[n] = raw.decode_s16(n * 2)
		maps[i] = out
	return maps[i]

static func _put(l: CanvasItem, tex: Texture2D, map: PackedInt32Array, n: int, col: Color) -> void:
	n *= 6
	if map[n + 2] > 0: l.draw_texture_rect_region(tex, Rect2(map[n + 4], map[n + 5], map[n + 2], map[n + 3]), Rect2(map[n], map[n + 1], map[n + 2], map[n + 3]), col)

## Боец: rot - куда смотрит. Снят через каждые 15 градусов, остаток доворачивается.
static func man(l: CanvasItem, i: int, pose: int, at: Vector2, rot: float, size: float, tint: Color, team: Color, bend := Transform2D.IDENTITY) -> void:
	var k := roundi(rot / TURN)
	var map := _map(i)
	var n := pose * SIDES + posmod(k, SIDES)
	l.draw_set_transform_matrix(Transform2D(0.0, at) * bend * Transform2D(rot - k * TURN, Vector2.ONE * size * UNIT, 0.0, Vector2.ZERO))
	_put(l, WeightView.sheet("rich/hero_" + WHO[i].file), map, n, tint)
	_put(l, WeightView.sheet("rich/tint_" + WHO[i].file), map, TINTS + n, tint * team)

## Ядро: way - откуда тянется цепь. hot непрозрачный - внутри горит заряд этого цвета.
static func ball(l: CanvasItem, i: int, at: Vector2, way: float, size: float, tint: Color, team: Color, hot := Color.TRANSPARENT) -> void:
	var k := roundi(way / TURN)
	var map := _map(i)
	var n := posmod(k, SIDES)
	l.draw_set_transform(at, way - k * TURN, Vector2.ONE * size * UNIT_BALL)
	var light := WeightView.sheet("rich/tint_" + WHO[i].file)
	_put(l, WeightView.sheet("rich/hero_" + WHO[i].file), map, BALL * SIDES + n, tint)
	_put(l, light, map, TINTS + BALL * SIDES + n, tint * team)
	if hot.a > 0.0: _put(l, light, map, HEAT + n, hot)

## Лицо для значков: клетка листа лиц.
const FACE := 256.0
static func face(l: CanvasItem, i: int, at: Vector2, r: float, tint := Color.WHITE) -> void:
	l.draw_texture_rect_region(WeightView.sheet("rich/heads"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(i % 4 * FACE + 1, i / 4 * FACE + 1, FACE - 2, FACE - 2), tint)
## Весь боец небольшим, для карточек.
static func bust(l: CanvasItem, i: int, at: Vector2, r: float, tint := Color.WHITE) -> void:
	l.draw_texture_rect_region(WeightView.sheet("poster/busts"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(i % 4 * 400 + 1, i / 4 * 400 + 1, 398, 398), tint)
## Ядро отдельно, для значков и магазина.
static func shot(l: CanvasItem, i: int, at: Vector2, r: float, tint := Color.WHITE) -> void:
	l.draw_texture_rect_region(WeightView.sheet("poster/shots"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(i % 4 * 400 + 1, i / 4 * 400 + 1, 398, 398), tint)

## Кто в чём выйдет: ты в своём, остальные семеро в разном. mine - твой, who - облики соперников, -1 - любой свободный.
static func cast(mine: int, who: Array) -> Array:
	var out: Array = [mine]
	for i: int in who: out.append(i if i >= 0 and not out.has(i) else -1)
	var spare := range(SOLD).filter(func(i: int) -> bool: return not out.has(i))
	for n in out.size():
		if out[n] < 0: out[n] = spare.pop_front() if not spare.is_empty() else n % SOLD
	return out
