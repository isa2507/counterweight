class_name Dance
extends RefCounted
## Танцы: только вид, на бой не влияют. Надет один, пляшет по клавише H. Покупаются за гири, первый есть у всех.
## Спереди готовые кадры (front), боец на арене пляшет готовыми позами сверху (above). Любой танец годится любому персонажу.

const NAMES := ["Маятник", "Поклон", "Вприсядку", "Волчок", "Волна", "Механизм", "Кувалда", "Чемпион"]
const PRICE := [0, 100, 100, 150, 150, 200, 250, 300]
const SAY := ["Качается, как груз на цепи. Есть у каждого", "Низкий поклон. Вежливый, но обидный", "Вниз, вверх и ногами врозь", "Крутится, пока не надоест",
	"Всё тело идёт волной, будто костей нет", "Руки и голова ходят рывками, как рычаги", "Бьёт головой в такт, пол гудит", "Прыжки с руками вверх. Для тех, кто выиграл"]
const COUNT := 2                      # сколько уже снято и есть в игре; остальные ждут съёмки (art/weight/heroes/make/dances.sh)
const BEAT := 2.1                     # ударов в секунду
const LAST := 9.0                     # дольше не пляшет

const SPAN := [2.0, 4.0, 2.0, 2.0, 3.0, 3.0, 4.0, 2.0]         # за сколько ударов круг движений
const LEAD := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.44, 0.66]      # сдвиг, чтобы удар и приземление пришлись в такт
const LOOK := [3, 18, 4, 1, 3, 1, 10, 4]                      # кадр для карточки
const CELL := 420.0                   # кадр съёмки; стопы стоят на FLOOR, середина по ширине
const FLOOR := 0.815

static func id(i: int) -> String: return WeightSkins.id("dance", i)

# ---------- кадры: сняты с той же модели и напечатаны так же, как бойцы (art/weight/heroes/make/dances.sh) ----------
static var _at := PackedByteArray()
static var _sheets := {}              # "кто_танец" -> лист; держим последние
static var _brew := {}                # читаются в фоне: имя -> [задача, рисунок]
const KEEP := 18
static func _sheet(who: int, kind: int) -> Texture2D:
	var name := "%s_%d" % [Heroes.WHO[who].file, kind]
	if _sheets.has(name):
		var hit: Texture2D = _sheets[name]
		_sheets.erase(name)                          # свежий в конец очереди
		_sheets[name] = hit
		return hit
	if not _brew.has(name):                          # бой не ждёт диска: лист появится через пару кадров
		var img := Image.new()
		_brew[name] = [WorkerThreadPool.add_task(WeightView._decode.bind("poster/dance_" + name, img)), img]
		return null
	if not WorkerThreadPool.is_task_completed(_brew[name][0]): return null
	WorkerThreadPool.wait_for_task_completion(_brew[name][0])
	var got: Image = _brew[name][1]
	_brew.erase(name)
	if got.is_empty(): return null
	_sheets[name] = ImageTexture.create_from_image(got)
	if _sheets.size() > KEEP: _sheets.erase(_sheets.keys()[0])
	return _sheets[name]

static func has(who: int) -> bool: return who >= 0 and who < Heroes.SOLD
static func frame(kind: int, b: float) -> int: return int(fposmod((b + LEAD[kind]) / SPAN[kind], 1.0) * DanceMap.FRAMES[kind])

## Боец who в миг b (в ударах): foot - точка между стопами, z - сторона кадра. n - один кадр вместо движения.
static func front(l: CanvasItem, who: int, kind: int, b: float, foot: Vector2, z: float, col := Color.WHITE, n := -1) -> bool:
	if not has(who): return false
	var tex := _sheet(who, kind)
	if tex == null: return false
	if _at.is_empty(): _at = Marshalls.base64_to_raw(DanceMap.AT)
	var k := 0
	for q: int in DanceMap.FRAMES: k += q * who
	for q in kind: k += int(DanceMap.FRAMES[q])
	k = (k + (n if n >= 0 else frame(kind, b))) * 12
	var s := z / CELL
	l.draw_texture_rect_region(tex, Rect2(foot + Vector2(_at.decode_s16(k + 8), _at.decode_s16(k + 10) + CELL * (0.5 - FLOOR)) * s, Vector2(_at.decode_s16(k + 4), _at.decode_s16(k + 6)) * s),
		Rect2(_at.decode_s16(k), _at.decode_s16(k + 2), _at.decode_s16(k + 4), _at.decode_s16(k + 6)), col)
	return true

## Сверху: [поза, доворот, размер].
static func above(kind: int, b: float) -> Array:
	var s := sin(PI * b)
	var odd := posmod(int(floorf(b)), 2)
	match kind:
		0: return [Heroes.RUN_A if s > 0.0 else Heroes.RUN_B, 0.45 * s, 1.06]
		1: return [Heroes.GUARD if fposmod(b, 4.0) < 2.0 else Heroes.STRIKE, 0.0, 1.0 if fposmod(b, 4.0) < 2.0 else 1.12 + 0.05 * absf(sin(TAU * b))]
		2: return [Heroes.RUN_A if odd == 0 else Heroes.RUN_B, 0.30 * s, 0.96 + 0.18 * absf(s)]
		3: return [Heroes.HOLD, PI * b, 1.10]
		4: return [Heroes.STAND, 0.60 * sin(PI * b * 1.5), 1.05 + 0.05 * s]
		5: return [[Heroes.GUARD, Heroes.STAND, Heroes.HOLD, Heroes.STRIKE][posmod(int(floorf(b * 2.0)), 4)], [0.0, 0.7, 0.0, -0.7][posmod(int(floorf(b * 2.0)), 4)], 1.06]
		6: return [Heroes.STRIKE if odd == 0 else Heroes.THROW, 0.25 * s, 1.0 + 0.12 * absf(s)]
	return [Heroes.STRIKE if absf(s) > 0.4 else Heroes.HOLD, TAU * smoothstep(3.0, 4.0, fposmod(b, 4.0)), 1.0 + 0.26 * absf(s)]
