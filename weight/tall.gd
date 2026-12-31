class_name Tall
extends RefCounted
## Бойцы и вещи арены в полный рост. Пол, правила и прицел те же, что при взгляде сверху: меняется только то, что стоит на полу.
## Боец собирается из частей, снятых с шестнадцати сторон, поэтому любой шлем сидит на любом доспехе.
## Съёмка и печать: art/weight/tall/tall.py, tprint.py, tkit.py; места рисунков в листах - weight/tall_map.gd.

static var on := true            # настройка «Бойцы в полный рост»
const READY := [1]               # арены, вещи которых уже сняты стоя

const SIZE := 0.94               # рост бойца на поле. Фигура коренастая: крупный шлем, широкие плечи, короткие ноги (FIG в tall.py)
const CELL := 64.0 / 0.385 / SIZE      # точек листа бойцов в клетке поля
const KIT := 176.0               # точек листа вещей в клетке поля
const UNIT := 0.385 * SIZE              # единица модели в клетках: вдоль пола
const TALL := 0.2223 * SIZE             # и по высоте: столько клеток вверх по экрану
const MID := 0.60 * SIZE                # середина тела над подошвами
const HEAD := 1.50 * SIZE + 0.08               # над головой: здесь начинаются полоски
const STEP := 1.30 * SIZE               # клеток на полный шаг двумя ногами
## Части в листе, каждая шестнадцатью сторонами. Порядок - договор с tpack.py.
const LEGS := 0                  # стоит, упёрся, рывок и восемь кадров бега
const ARML := 11
const ARMR := 18
const BODY := 25
const PADL := 29
const PADR := 34
const PADUP := 39                # правый наплечник, когда рука поднята
const HELM := 44
const CAPE := 53
const FLAP := 56
const PLATE := 57
const SHADE := 60
const CORPUS := [0, 1, 2, 3, 0]  # какое туловище под каким доспехом
enum { IDLE, FORE, AFT, WIND, CAST, GUARD, OPEN }      # руки
## Кулак правой руки в клетках: вбок, вперёд, вверх.
const FIST := [Vector3(0.40, 0.38, 0.42), Vector3(0.38, 0.55, 0.52), Vector3(0.54, -0.17, 0.37), Vector3(0.85, 0.17, 1.11), Vector3(0.30, 0.75, 0.67), Vector3(0.13, 0.50, 0.72), Vector3(0.96, 0.12, 0.58)]
## Вещи арены.
enum { BLOCK, OVEN, TRAY, TORN, COIL, HIGH, KEG, COAL, SAFE, BOILER, VENT, HOT, WALL, SIDE, CHEST, CORNER }
const THINGS := 16               # дальше в листе идут тени в том же порядке

var v: WeightView
var men: Texture2D
var kit: Texture2D
var map: PackedInt32Array
var spot: PackedInt32Array
var side := []                   # куда повёрнут рисунок: сторона держится, пока поворот не станет явным
var feet := []                   # куда смотрят ноги
var gait := []                   # доля шага
var pace := []                   # скорость, клеток за тик
var way := []                    # куда идёт
var blow := []                   # как сильно раздуло накидку
var cast := []                   # бросок: сколько тиков рука ещё впереди
var rise := []                   # ядро над полом
var big: Big                     # великан
static var table := {}

func _init(view: WeightView) -> void:
	v = view
	men = WeightView.sheet("rich/tall")
	kit = WeightView.sheet("rich/tall_%d" % int(v.sim.rules.arena))
	map = _read("men", TallMap.MEN)
	if not v.sim.rules.giant.is_empty(): big = Big.new(self)
	spot = _read("kit%d" % int(v.sim.rules.arena), TallMap.KITS[int(v.sim.rules.arena)])
	for i in v.sim.PLAYERS:
		var rot: float = v.sim.players[i].face * TAU / Weight.N
		side.append(posmod(roundi(rot / TAU * 16.0), 16))
		feet.append(rot)
		way.append(rot)
		for a: Array in [gait, pace, blow, cast]: a.append(0.0)
		rise.append(0.17)

static func _read(key: String, text: String) -> PackedInt32Array:
	if not table.has(key):
		var raw := Marshalls.base64_to_raw(text)
		var out := PackedInt32Array()
		out.resize(raw.size() / 2)
		for i in out.size(): out[i] = raw.decode_s16(i * 2)
		table[key] = out
	return table[key]

## Стоя рисуется только главный бой на компьютере и только там, где для арены готовы вещи.
static func fits(s: Weight) -> bool: return on and WeightView.PC and not (s is Ring) and s.rules.block and READY.has(int(s.rules.arena))

## Какие листы нужны этой арене и какие стоит прочитать заранее, пока открыто меню.
static func sheets(arena: int) -> Array[String]:
	var out: Array[String] = []
	if on and WeightView.PC and READY.has(arena): out = ["rich/tall", "rich/tall_%d" % arena, "rich/tall_big"]
	return out
static func stock() -> Array[String]:
	var out: Array[String] = []
	for n: int in READY: for name in sheets(n): if not out.has(name): out.append(name)
	return out

# ---------- время ----------
func tick() -> void:
	for e: Dictionary in v.sim.events:
		if e.e == "throw": cast[e.p] = 15.0
	for i in v.sim.PLAYERS:
		var p := v.sim.players[i]
		var d: Vector2 = v.cur[i] - v.prev[i]
		var far := d.length()
		if far > 1.5: far = 0.0                        # перенесло рокировкой: это не шаги
		pace[i] = lerpf(pace[i], far, 0.35)
		if far > 0.010: way[i] = d.angle()
		var flip := absf(angle_difference(way[i], facing(p))) > 1.9
		gait[i] = fposmod(gait[i] + far / STEP * (-1.0 if flip else 1.0), 1.0)
		cast[i] = maxf(0.0, cast[i] - 1.0)

func age(dt: float) -> void:
	for i in v.sim.PLAYERS:
		var p := v.sim.players[i]
		var rot := facing(p)
		var run: float = clampf(pace[i] * 22.0, 0.0, 1.0)
		blow[i] = lerpf(blow[i], run, 1.0 - exp(-dt * 9.0))
		var turn := rot
		if run > 0.22:                                 # ноги идут туда, куда бежит, но дальше бедра не выворачиваются; спиной вперёд - шаг назад
			var off := angle_difference(rot, way[i])
			if absf(off) > 1.9: off = angle_difference(rot, way[i] + PI)
			turn = rot + clampf(off, -1.2, 1.2)
		feet[i] = lerp_angle(feet[i], turn, 1.0 - exp(-dt * (16.0 if run > 0.22 else 9.0)))
		var c := v.sim.cores[i]
		var goal := 0.17
		if c.state == Weight.HOLD: goal = 1.11 * SIZE
		elif c.state == Weight.FLY: goal = 0.48
		elif c.state == Weight.BACK: goal = 0.40
		rise[i] = lerpf(rise[i], goal, 1.0 - exp(-dt * (15.0 if goal > 0.2 else 24.0)))

## Куда смотрит боец: свой - на курсор без задержки, в рывке - куда летит.
func facing(p: Weight.Player) -> float:
	if p.dash > 0 and (p.dx != 0 or p.dy != 0): return Vector2(p.dx, p.dy).angle()
	return v.gaze.angle() if p.id == v.me and v.gaze.is_finite() else v.turned[p.id] as float

func _side(i: int, rot: float) -> int:
	var x := fposmod(rot, TAU) / TAU * 16.0
	if absf(wrapf(x - side[i], -8.0, 8.0)) > 0.62: side[i] = posmod(roundi(x), 16)
	return side[i]

# ---------- части ----------
func part(l: Node2D, k: int, d: int, at: Vector2, s: float, col: Color) -> void:
	var i := (k * 16 + d) * 6
	var w := map[i + 2]
	if w == 0: return
	var h := map[i + 3]
	var f := s / CELL
	l.draw_texture_rect_region(men, Rect2(at.x + map[i + 4] * f, at.y + map[i + 5] * f, w * f, h * f), Rect2(map[i], map[i + 1], w, h), col)

func thing(l: Node2D, k: int, at: Vector2, s := 1.0, col := Color.WHITE) -> void:
	var i := k * 6
	var f := s / KIT
	l.draw_texture_rect_region(kit, Rect2(at.x + spot[i + 4] * f, at.y + spot[i + 5] * f, spot[i + 2] * f, spot[i + 3] * f), Rect2(spot[i], spot[i + 1], spot[i + 2], spot[i + 3]), col)

## Вещь сама по себе, вне очереди: решётка на полу, падающий ящик.
func lay(l: Node2D, k: int, at: Vector2, s := 1.0, col := Color.WHITE) -> void:
	l.draw_set_transform(Vector2.ZERO)
	thing(l, k, at, s, col)

## Рамка на ящике, который пробьёт мой бросок: по всей вещи, от верхнего края до пола. Не пробьёт, а только сорвёт оковы - одни уголки.
func aim(l: Node2D, m: Array) -> void:
	var i: int = m[0]
	var k := (CHEST if v.sim.cells[i] == Weight.CHEST else what(i)) * 6
	var at := v.at_cell(i) + Vector2(spot[k + 4], spot[k + 5]) / KIT
	var r := Rect2(at, Vector2(spot[k + 2], spot[k + 3]) / KIT)
	var col := Color(m[1], 0.95)
	l.draw_set_transform(Vector2.ZERO)
	if m[2]: return WeightView.frame(l, r, col, 0.07)
	for c in 4:
		var on := Vector2(r.position.x if c % 2 == 0 else r.end.x, r.position.y if c < 2 else r.end.y)
		var way := Vector2(1.0 if c % 2 == 0 else -1.0, 1.0 if c < 2 else -1.0)
		l.draw_line(on - Vector2(way.x * 0.035, 0), on + Vector2(way.x * 0.27, 0), col, 0.07)
		l.draw_line(on, on + Vector2(0, way.y * 0.27), col, 0.07)

## Где рука с цепью: пол под кулаком и высота.
func hand(p: Weight.Player, arms: int) -> Vector3:
	var a: float = side[p.id] * TAU / 16.0
	var f: Vector3 = FIST[arms] * SIZE
	var at := v.pos(p.id) + Vector2.from_angle(a) * f.y + Vector2.from_angle(a - PI / 2) * f.x
	return Vector3(at.x, at.y, f.z)

## Ядро над полом. В руке оно кружит вокруг поднятого кулака.
func under(i: int) -> Vector2:
	var c := v.sim.cores[i]
	if c.state != Weight.HOLD: return v.ball(i)
	var h := hand(v.sim.players[c.by], WIND)
	return Vector2(h.x, h.y) + Vector2.from_angle(v.whirl[i]) * (0.66 if v.sim.players[i].titan > 0 else 0.40)
func air(i: int) -> Vector2: return under(i) - Vector2(0, rise[i])

## Позы рук: левая и правая.
func arms(p: Weight.Player) -> Vector2i:
	if p.open > 0 or p.wreck > 0 or p.kx * p.kx + p.ky * p.ky > 700 * 700: return Vector2i(OPEN, OPEN)
	if v.jabs.get(p.id, 0.0) > 0.0: return Vector2i(FORE, FORE)
	if p.grab > 0: return Vector2i(GUARD, GUARD)
	if p.core >= 0: return Vector2i(WIND, WIND)
	if cast[p.id] > 0.0: return Vector2i(CAST, CAST)
	if p.dash > 0: return Vector2i(AFT, AFT)
	if p.pull > 0 or p.tied > 0 or p.tug > 0: return Vector2i(IDLE, FORE)
	if pace[p.id] > 0.012:
		var w := sin(gait[p.id] * TAU)
		return Vector2i(FORE if w > 0.35 else AFT if w < -0.35 else IDLE, AFT if w > 0.35 else FORE if w < -0.35 else IDLE)
	return Vector2i(IDLE, IDLE)

func legs(p: Weight.Player) -> int:
	if p.dash > 0 or p.pull > 0: return 2
	if pace[p.id] > 0.010: return 3 + int(gait[p.id] * 8.0) % 8
	return 1 if p.core >= 0 or p.grab > 0 or p.open > 0 or p.tied > 0 or cast[p.id] > 0.0 else 0

# ---------- боец ----------
func man(l: Node2D, p: Weight.Player) -> void:
	var at := v.pos(p.id)
	var size := 1.0
	var sunk := 0.0
	if p.fall > 0:                                   # плита ушла из-под ног, цепь вытягивает обратно
		sunk = sin(PI * p.fall / float(v.sim.rules.fall))
		size = 0.97 - 0.31 * sunk
		at.y += 0.5 * sunk
	if not v.jolt[p.id].is_empty():                   # короткая дрожь на месте удара, потом его срывает
		var j: Dictionary = v.jolt[p.id]
		var stay: Vector2 = j.at + j.d * 0.05 * j.k * sin(j.t * 110.0)
		at = stay if j.t < j.hold else stay.lerp(at, minf(1.0, (j.t - j.hold) / 0.10))
	var rot := facing(p) + v.tumble[p.id] as float
	if p.alive and p.open > 0:                        # шатает
		var weak := minf(1.0, p.open / 24.0)
		rot += sin(v.clock * 21.0 + p.id) * 0.42 * weak
		at += Vector2(sin(v.clock * 47.0), cos(v.clock * 39.0)) * 0.045 * weak
	var a := v.safe_alpha(p)
	var glare: float = v.flash[p.id] * (0.42 if v.tactical and v.reduce_flashes else 1.0)
	var tint := Color(WeightView.INKS[v.metals[p.id]], a).lerp(Color(3, 2.6, 2.2, a), glare)
	var cloth := Color(1, 1, 1, a).lerp(Color(3, 3, 3, a), glare) * WeightView.TEAM[p.id]
	if sunk > 0.0: tint = Color(tint.darkened(0.35 * sunk), a)
	var hold := arms(p)
	var plates := 0
	var push := 0.0
	var shine := Color.WHITE
	var jab: float = v.jabs.get(p.id, 0.0)
	if p.alive and (p.grab > 0 or jab > 0.0) and not (jab <= 0.0 and p.grab < 26 and p.grab % 8 > 3):
		var left: int = int(v.sim.rules.guard_max) - p.wear      # последней держится средняя
		plates = [0, 2, 3, 7][clampi(left, 0, 3)]
		push = 0.62 * sin(PI * clampf(1.0 - jab, 0.0, 1.0)) if jab > 0.0 else (-0.10 if p.punch > 0 else 0.0)
		if p.grab > int(v.sim.rules.grab) - int(v.sim.rules.catch_ticks[0]) or v.parry[p.id] > 0.3: shine = Color(1.6, 1.6, 1.6)
	var step := legs(p)
	var d := _side(p.id, rot)
	figure(l, at, d, compass(feet[p.id]) if step > 1 and step < 11 else d, step, hold, p.id, size, tint, cloth, blow[p.id], gait[p.id], plates, push, shine)

## Собрать бойца: слои идут от дальних к ближним, порядок зависит от того, куда он повёрнут.
func figure(l: Node2D, at: Vector2, d: int, ld: int, step: int, hold: Vector2i, id: int, size: float, tint: Color, cloth: Color, wind: float, beat: float, plates := 0, push := 0.0, shine := Color.WHITE) -> void:
	var a := d * TAU / 16.0
	var toward := sin(a)                              # больше нуля - лицом к зрителю
	var across := cos(a)
	var walk := step >= 3 and step < 11
	var top := at - Vector2(0, (0.022 * absf(sin(beat * TAU)) if walk else 0.010 * sin(v.clock * 2.4 + id * 1.9)) * size)      # на бегу корпус чуть подпрыгивает, стоя - дышит
	var suit: int = v.suits[id]
	var flutter := wind * 2.0 + 0.42 * sin(v.clock * 8.5 + id * 1.7) * minf(1.0, wind * 2.0)
	var cape := CAPE + clampi(roundi(flutter), 0, 2)
	var near := 1 if across <= 0.0 else -1            # какое плечо ближе: +1 - то, где рука с ядром
	var up := hold.y == WIND
	var arm_near := (ARMR + hold.y) if near > 0 else (ARML + hold.x)
	var arm_far := (ARML + hold.x) if near > 0 else (ARMR + hold.y)
	var pad_r := (PADUP if up else PADR) + suit
	var pad_near := pad_r if near > 0 else PADL + suit
	var pad_far := PADL + suit if near > 0 else pad_r
	var slide := Vector2.from_angle(a) * push
	l.draw_set_transform(Vector2.ZERO)
	for k in 3: if plates & (1 << k) and sin(a + (k - 1) * 0.68) < -0.05: part(l, PLATE + k, d, at + slide, size, shine)
	part(l, cape if toward > 0.2 else FLAP, d, top, size, cloth)
	part(l, LEGS + step, ld, at, size, tint)
	var flat := absf(across) < 0.01                   # строго лицом или спиной: обе руки поверх корпуса
	if not flat: part(l, arm_far, d, top, size, tint)
	part(l, BODY + CORPUS[suit], d, top, size, tint)
	if flat: part(l, arm_far, d, top, size, tint)
	part(l, FLAP if toward > 0.2 else cape, d, top, size, cloth)
	part(l, arm_near, d, top, size, tint)
	part(l, pad_far, d, top, size, tint)
	if absf(across) > 0.3:
		part(l, HELM + v.helms[id], d, top, size, tint)
		part(l, pad_near, d, top, size, tint)
	else:
		part(l, pad_near, d, top, size, tint)
		part(l, HELM + v.helms[id], d, top, size, tint)
	for k in 3: if plates & (1 << k) and sin(a + (k - 1) * 0.68) >= -0.05: part(l, PLATE + k, d, at + slide, size, shine)

static func compass(rot: float) -> int: return posmod(roundi(fposmod(rot, TAU) / TAU * 16.0), 16)

## Без рук и цепи: тень рывка и тот, кто падает в провал.
func plain(l: Node2D, id: int, at: Vector2, rot: float, size: float, col: Color) -> void:
	var d := compass(rot)
	l.draw_set_transform(Vector2.ZERO)
	part(l, LEGS + 2, d, at, size, col)
	part(l, BODY + CORPUS[v.suits[id]], d, at, size, col)
	part(l, HELM + v.helms[id], d, at, size, col)
func ghost(l: Node2D, q: Dictionary) -> void: if q.t >= 0.0: plain(l, q.id, q.p, q.r, 1.0, Color(WeightView.TEAM[q.id].lightened(0.35), 0.30 * (1.0 - q.t / 0.22)))

## Шлем выбитого остаётся на полу.
func lid(l: Node2D, id: int, at: Vector2) -> void:
	var d := (id * 5 + 3) % 16
	var i: int = ((HELM + v.helms[id]) * 16 + d) * 6
	l.draw_set_transform(Vector2.ZERO)
	WeightView.disc(l, v.atlas, at + Vector2(0.12, 0.05), 0.34, Color(0.086, 0.078, 0.082, 0.6))
	part(l, HELM + v.helms[id], d, at - Vector2(map[i + 4] + map[i + 2] * 0.5, map[i + 5] + map[i + 3] * 0.5) / CELL, 1.0, Color(0.62, 0.58, 0.58))

## Двойник: тот же боец, только руки пустые и цепи нет.
func double(l: Node2D, m: Array) -> void:
	var q: Dictionary = m[0]
	var i: int = q.by
	var way := Vector2(q.vx, q.vy)
	var run := way != Vector2.ZERO
	var d := compass(way.angle() if run else q.a * TAU / Weight.N)
	var beat := fposmod((q.t + Engine.get_physics_interpolation_fraction()) * way.length() / Weight.U / STEP, 1.0) if run else 0.0
	var w := sin(beat * TAU)
	var hold := Vector2i(FORE if w > 0.35 else AFT if w < -0.35 else IDLE, AFT if w > 0.35 else FORE if w < -0.35 else IDLE) if run else Vector2i(IDLE, IDLE)
	var a := 0.72 if i == v.me else 1.0               # своего видно насквозь: не перепутаешь
	figure(l, v.magic._lerp(m), d, d, 3 + int(beat * 8.0) % 8 if run else 0, hold, i, minf(1.0, 0.6 + q.t / 14.0), Color(WeightView.INKS[v.metals[i]], a), Color(WeightView.TEAM[i], a), 1.0 if run else 0.0, beat)

## Горит: языки тянутся вверх, за спиной высокие, у ног короткие, чтобы самого бойца и его замах было видно.
func fire(l: Node2D, p: Weight.Player, front: bool) -> void:
	var at := v.pos(p.id)
	var f := int(v.clock * 12.0)
	var grow := clampf((v.clock - float(v.magic.burnt.get(p.id, -9.0))) / 0.18, 0.2, 1.0) * lerpf(1.25, 0.85, clampf(p.burn / float(Trick.BURN_T), 0.0, 1.0))
	var wind := Vector2(-p.vx, -p.vy) / 900.0
	var most := 3 if front else 7
	for n in most:
		v.magic.rng.seed = (f + n * 3) * 104729 + n * 31 + (500 if front else 0)
		var x := lerpf(-0.44, 0.44, n / float(most - 1))
		var root := at + (Vector2(x * 0.9, 0.20) if front else Vector2(x, -0.62 - 0.62 * (1.0 - absf(x) / 0.44))) * SIZE
		var up := (Vector2(x * 0.8 + v.magic.rng.randf_range(-0.14, 0.14), -1.0) + wind).normalized()
		v.magic._flame(l, (f + n * 3) % 4, root, up.angle(), v.magic.rng.randf_range(0.34, 0.48) if front else v.magic.rng.randf_range(0.62, 0.95) * grow, Color.WHITE, 1.0 if n % 2 == 0 else -1.0)

# ---------- ядро и цепь ----------
func core(l: Node2D, i: int) -> void:
	var c := v.sim.cores[i]
	if not v._shown(c): return
	var at := air(i)
	var own := v.sim.players[i]
	var big := v._bulk(c)
	if c.big or (c.state == Weight.HOLD and own.titan > 0 and c.by == i): v.epic.shot(l, at, (v.pos(c.by) - at).angle(), 0.56 * big, Color.WHITE)
	else: v.piece(l, WeightView.M_BALL + v.balls[i], at, (v.pos(c.by) - at).angle(), 0.86 * big, Color.WHITE if own.alive else Color(0.6, 0.6, 0.6))
	v._glow(l, i, at)
	l.draw_set_transform(Vector2.ZERO)

## Цепь от кулака к ядру: провисает и ложится на пол, натянутая идёт прямо.
func rope(l: Node2D, a: Vector3, b: Vector3, col: Color, tight: bool, up: int) -> void:
	var p0 := Vector2(a.x, a.y)
	var p1 := Vector2(b.x, b.y)
	var full := p0.distance_to(p1)
	var n := clampi(int((full + absf(a.z - b.z)) / 0.15), 3, 90)
	var side_ := (p1 - p0).normalized().orthogonal()
	var sag := 0.03 if tight else minf(0.75, 0.30 + 0.12 * full)
	var fat := 1.0 + 0.28 * up
	var pts := PackedVector2Array()
	for i in n + 1:
		var k := i / float(n)
		var h := maxf(0.05, lerpf(a.z, b.z, k) - sag * 4.0 * k * (1.0 - k))
		var q := p0.lerp(p1, k) + side_ * (0.0 if tight else sin(k * PI) * sin(k * 9.0 + v.clock * 5.0) * 0.12)
		pts.append(Vector2(q.x, q.y - h))
	l.draw_set_transform(Vector2.ZERO)
	for i in n: l.draw_line(pts[i], pts[i + 1], Color("161415"), 0.14 * fat)
	for i in n:
		var m := pts[i].lerp(pts[i + 1], 0.5)
		var e := (pts[i + 1] - pts[i]) * 0.36
		l.draw_line(m - e, m + e, col.lightened(0.28) if i % 2 else col.darkened(0.15), (0.078 if i % 2 else 0.052) * fat)

## След летящего ядра. Лёгкое тянет тонкую черту, сильное и смертельное - рваное пламя: корни за ядром, само ядро открыто.
func wake(l: Node2D, i: int) -> void:
	var c := v.sim.cores[i]
	if c.trick == Trick.FIRE: return                  # у огненного шара свой хвост
	var high := Vector2(0, rise[i])
	if c.power < 2: return v._ribbon(l, v.trails[i], v.ball(i), high)
	var a := Vector2(c.vx, c.vy).angle() + PI
	var at := v.ball(i) - high
	var f := int(v.clock * 14.0)
	var fatal := c.power == 3
	var far := 1.75 if fatal else 1.20
	var ran := 0.0                                    # только что брошенному хвост ещё негде тянуть
	for n in mini(8, v.trails[i].size()): if v.trails[i][n][1] >= 0: ran = at.distance_to(v.trails[i][n][0] - high)
	far = minf(far, ran + 0.35)
	for n: int in ([0, 4, 1, 3, 2] if fatal else [0, 2, 1]):
		v.magic.rng.seed = (f + n * 5) * 7919 + n + i * 101
		var side := (n - (2.0 if fatal else 1.0)) / (2.0 if fatal else 1.0)
		var root := at + Vector2.from_angle(a - side * 1.15) * 0.30
		v.magic._flame(l, (f + n) % 4, root, a - side * 0.30 + v.magic.rng.randf_range(-0.08, 0.08), far * (1.0 - 0.40 * absf(side)) * v.magic.rng.randf_range(0.88, 1.10), Color(1.0, 0.62, 0.52) if fatal else Color.WHITE, 1.0 if (f + n) % 2 == 0 else -1.0)

func _chain(l: Node2D, i: int) -> void:
	var c := v.sim.cores[i]
	var p := v.sim.players[c.by]
	var pull := p.pull > 0 and c.id == p.id
	var tight := pull or p.tied > 0 or c.snap or c.state == Weight.BACK or c.state == Weight.HOLD
	var b := under(i)
	var on := hand(p, arms(p).y)
	rope(l, on, Vector3(b.x, b.y, rise[i]), WeightView.TEAM[p.id], tight, p.up[Weight.CHAIN] if c.id == p.id else 0)

# ---------- арена ----------
## Что стоит в клетке. Одинаковых ящиков подряд почти не бывает, но в одной и той же клетке вещь всегда одна.
func what(i: int) -> int:
	var k := v.sim.cells[i]
	var n := (i * 7 + i / v.sim.W * 13 + 5) % 23
	if k == Weight.PILLAR: return OVEN if n % 5 == 0 else BLOCK
	if k == Weight.IRON: return SAFE
	if k == Weight.BOILER or k == Weight.LIT: return BOILER
	if k == Weight.POST: return CORNER
	return [TRAY, HIGH, COIL, KEG, TRAY, TORN, COIL, HIGH, TRAY, KEG, COIL, COAL][n % 12]

func solid(i: int) -> bool:
	if i < 0 or i >= v.sim.cells.size(): return false
	var k := v.sim.cells[i]
	return k != Weight.FREE and k != Weight.HOLE

func block(l: Node2D, i: int, dark := Color.WHITE) -> void:
	var k := v.sim.cells[i]
	if k == Weight.PILLAR and not v.sim.boxes.is_empty() and v.epic.boxed(i): return
	var at := v.at_cell(i)
	var up := 1.0
	if not v.quakes.is_empty():
		var w := v._sway(at)
		at += Vector2(w.x, w.y)
		up += w.z
	l.draw_set_transform(Vector2.ZERO)
	if k == Weight.PILLAR and not v.sim.tricks.is_empty() and _slab(l, i, at, dark): return
	if k == Weight.CHEST:
		thing(l, CHEST, at, 1.18 * up, dark)
		var hurt: float = 1.0 - v.sim.chest_hp / float(v.sim.rules.chest_hp)      # чем меньше держит, тем больше трещин
		if hurt > 0.0: v.put(l, WeightView.SCAR, at - Vector2(0, 0.32), 0.4, 0.72, Color(1, 1, 1, 0.5 + 0.5 * hurt))
	elif k == Weight.GATE: v.put(l, WeightView.LOCKED, at, 0, up, dark)
	else: thing(l, what(i), at, up, dark * Color.WHITE.darkened(((i * 13) % 7) * 0.018))
	if v.sim.lit.has(i):                             # котёл сейчас рванёт: накаляется и дрожит
		var hot: float = 1.0 - clampf(v.sim.lit[i].t / float(v.sim.rules.fuse), 0, 1)
		thing(l, BOILER, at + Vector2(sin(v.clock * 61.0), cos(v.clock * 47.0)) * 0.03 * hot, 1.0 + 0.05 * hot * absf(v.pulse(30.0)), Color(1.9, 0.75 + 0.35 * hot, 0.40 + 0.35 * hot, 0.35 + 0.45 * hot + 0.15 * v.pulse(8.0 + 20.0 * hot)))

## Железная стена: плита встаёт из пола и под конец дрожит.
func _slab(l: Node2D, i: int, at: Vector2, dark: Color) -> bool:
	for q: Dictionary in v.sim.tricks:
		if int(q.k) != Trick.WALL or not q.cells.has(i): continue
		var t: float = q.t + Engine.get_physics_interpolation_fraction()
		var k := clampf((t - q.cells.find(i) * 3.0) / 8.0, 0.0, 1.0)
		if Trick.WALL_T - t < 45.0: at += Vector2(sin(t * 2.1 + i), cos(t * 2.7 + i)) * 0.035
		thing(l, BLOCK, at - Vector2(0, 0.9 * (1.0 - k)), lerpf(1.35, 1.04, k * k), Color(0.62, 0.86, 0.92, minf(1.0, k * 4.0)) * dark)
		return true
	return false

## Всё, что стоит: сначала тени на полу, потом вещи от дальнего ряда к ближнему.
func blocks(l: Node2D) -> void:
	_border(l, false)
	l.draw_set_transform(Vector2.ZERO)
	for i in v.sim.cells.size():
		if solid(i) and not (v.sim.cells[i] == Weight.PILLAR and not v.sim.boxes.is_empty() and v.epic.boxed(i)): thing(l, THINGS + (CHEST if v.sim.cells[i] == Weight.CHEST else what(i)), v.at_cell(i), 1.0, Color(1, 1, 1, 0.62))
	for i in v.sim.cells.size(): if solid(i): block(l, i)
	v.epic.blocks(l)
	l.draw_set_transform(Vector2.ZERO)

## Борт. Дальний и боковые стоят за бойцами, ближний - перед ними.
func _border(l: Node2D, front: bool) -> void:
	var b := Vector2(v.sim.W, v.sim.H)
	l.draw_set_transform(Vector2.ZERO)
	if not front:
		WeightView.frame(l, Rect2(Vector2.ZERO, b).grow(0.05), Color("0c0a0c"), 0.12)
		for x: float in [-0.40, b.x + 0.40]: _run(l, SIDE, Vector2(x, -0.55), b.y + 1.15)
		_run(l, WALL, Vector2(-0.70, -0.40), b.x + 1.40)
		for x: float in [-0.52, b.x + 0.52]: thing(l, CORNER, Vector2(x, -0.42), 1.08)
	else:
		_run(l, WALL, Vector2(-0.70, b.y + 0.46), b.x + 1.40)
		for x: float in [-0.52, b.x + 0.52]: thing(l, CORNER, Vector2(x, b.y + 0.48), 1.08)

## Ряд одинаковых отрезков: длина подгоняется, чтобы уложилось целое число.
func _run(l: Node2D, k: int, from: Vector2, long: float) -> void:
	var i := k * 6
	var flat := k == WALL
	var one: float = (spot[i + 2] if flat else spot[i + 3]) / KIT
	var n := maxi(1, roundi(long / one))
	var w := long / n
	for q in n:
		var at := from + (Vector2(w * q, spot[i + 5] / KIT) if flat else Vector2(spot[i + 4] / KIT, w * q))
		l.draw_texture_rect_region(kit, Rect2(at, Vector2(w + 0.004, spot[i + 3] / KIT) if flat else Vector2(spot[i + 2] / KIT, w + 0.004)), Rect2(spot[i], spot[i + 1], spot[i + 2], spot[i + 3]))

func walls(l: Node2D) -> void: _border(l, true)

# ---------- бойцы, ядра и то, что ближе них ----------
var line := PackedInt64Array()
var again := {}

func _mark(at: Vector2, wide: float) -> void:        # вещи прямо перед ним придётся нарисовать ещё раз, поверх
	for cx in range(floori(at.x - wide), floori(at.x + wide) + 1):
		if cx < 0 or cx >= v.sim.W: continue
		for cy in range(maxi(0, floori(at.y - 0.5) + 1), v.sim.H):
			if cy + 0.5 - at.y > 1.32: break
			_again(cy * v.sim.W + cx)

func _again(i: int) -> void:                         # вместе со всем, что стоит вплотную перед ней: иначе она закроет соседей
	while i < v.sim.cells.size() and solid(i) and not again.has(i):
		again[i] = true
		line.append(int((i / v.sim.W + 0.5) * 1000.0) * 4096 + 1024 + i)
		i += v.sim.W

func actors(l: Node2D) -> void:
	var s := v.sim
	line.clear()
	again.clear()
	l.draw_set_transform(Vector2.ZERO)
	for i in s.PLAYERS:                              # тени
		var c := s.cores[i]
		if v._shown(c): v.put(l, WeightView.SHADOW, under(i) + Vector2(0.10 + 0.30 * rise[i], 0.05 - 0.05 * rise[i]), 0, 0.66, Color(1, 1, 1, 0.85 - 0.25 * minf(1.0, rise[i])), Vector2(1.0 + 0.2 * rise[i], 0.86))
	l.draw_set_transform(Vector2.ZERO)
	for p in s.players:
		if (p.alive or p.wreck > 0) and p.fall == 0: part(l, SHADE, side[p.id], v.pos(p.id), 1.0, Color(1, 1, 1, 0.66 * v.safe_alpha(p)))
	for p in s.players:
		if not (p.alive or p.wreck > 0): continue
		var at := v.pos(p.id)
		line.append(int(at.y * 1000.0) * 4096 + p.id)
		_mark(at, 0.62)
	for i in s.PLAYERS:
		var c := s.cores[i]
		if not v._shown(c): continue
		var at := under(i)
		var y := at.y
		if c.state == Weight.HOLD: y = v.pos(c.by).y + (0.02 if at.y > v.pos(c.by).y else -0.02)
		else: _mark(at, 0.42)
		line.append(int(y * 1000.0) * 4096 + 16 + i)
		if s.players[c.by].alive:                      # цепь: к ядру за спиной идёт под бойцом, к ядру перед ним - поверх
			if at.y > v.pos(c.by).y + 0.05: line.append(int((v.pos(c.by).y + 0.01) * 1000.0) * 4096 + 32 + i)
			else: _chain(l, i)
	for i: int in s.lit: _again(i)
	if big != null and s.giant != null:
		big.shadow(l, s.giant)
		line.append(int((v.epic._g().y + 0.15) * 1000.0) * 4096 + 1000)
		_mark(v.epic._g() + Vector2(0, 0.2), 1.5)
	for n in v.magic.live.size():
		var m: Array = v.magic.live[n]
		if int(m[0].k) != Trick.DECOY: continue
		var at := v.magic._lerp(m)
		part(l, SHADE, compass(Vector2(m[0].vx, m[0].vy).angle() if m[0].vx != 0 or m[0].vy != 0 else m[0].a * TAU / Weight.N), at, 1.0, Color(1, 1, 1, 0.62))
		line.append(int(at.y * 1000.0) * 4096 + 48 + n)
		_mark(at, 0.62)
	line.sort()
	var dark: Color = v.layers.blocks.modulate
	for q in line:
		var k := int(q & 4095)
		if k >= 1024: block(l, k - 1024, dark)
		elif k == 1000: big.paint(l, s.giant)
		elif k >= 48: double(l, v.magic.live[k - 48])
		elif k >= 32: _chain(l, k - 32)
		elif k >= 16: core(l, k - 16)
		else:
			var p := s.players[k]
			if p.alive and p.burn > 0: fire(l, p, false)
			man(l, p)
			if p.alive and p.burn > 0: fire(l, p, true)
	l.draw_set_transform(Vector2.ZERO)

## Знаки на полу: под ногами, поэтому рисунок бойца не закрывают.
func floor_(l: Node2D) -> void:
	var s := v.sim
	v._waves(l)
	if big != null and s.giant != null: big.floor_(l, s.giant)
	for q: Dictionary in v.ghosts: ghost(l, q)
	for i in s.PLAYERS:
		var c := s.cores[i]
		if c.state == Weight.HOLD and v._shown(c): v._dial(l, c, v.pos(c.by))
	l.draw_set_transform(Vector2.ZERO)
	for p in s.players:
		if not p.alive: continue
		var at := v.pos(p.id)
		if p.id != v.me and p.fall == 0:               # цвет бойца у ног: в толпе видно, кто где. Свой стоит в белом круге
			l.draw_set_transform(Vector2.ZERO)
			WeightView.arc(l, at, 0.52, 0, TAU, Color("161415", 0.55), 0.13, 28)
			WeightView.arc(l, at, 0.52, 0, TAU, Color(WeightView.TEAM[p.id], 0.9), 0.055, 28)
		if p.tied > 0:                                 # промахнулся: цепь держит
			for n in 4:
				var a := n * PI / 2 + PI / 4
				v.put(l, WeightView.CHEVRON, at + Vector2.from_angle(a) * (0.86 + 0.10 * v.pulse(16.0)), a + PI, 0.42, Color(WeightView.BONE, 0.95))
			l.draw_set_transform(Vector2.ZERO)
			WeightView.arc(l, at, 0.74, -PI / 2, -PI / 2 + TAU * p.tied / float(s.rules.whiff), WeightView.BONE, 0.07, 20)
		if p.titan > 0:                                # на цепи ядро великана: дуга тает двадцать секунд
			l.draw_set_transform(Vector2.ZERO)
			WeightView.arc(l, at, 1.14, 0, TAU, Color("161415", 0.75), 0.17, 40)
			WeightView.arc(l, at, 1.14, -PI / 2, -PI / 2 + TAU * maxf(0.02, p.titan / float(s.rules.titan[0])), WeightView.BONE if p.titan > 240 or p.titan % 20 > 8 else Color("8a8079"), 0.09, 40)
		if p.tired > 0 and p.tied == 0: v._winded(l, p)
		if p.grab > 0:                                 # точный сектор щита: пластины стоят по шестнадцати сторонам, а держит он ровно тут
			var a := facing(p)
			var half := float(s.rules.grab_cone) * TAU / Weight.N
			l.draw_set_transform(Vector2.ZERO)
			WeightView.arc(l, at, 0.90, a - half, a + half, Color("161415", 0.8), 0.13, 12)
			WeightView.arc(l, at, 0.90, a - half, a + half, WeightView.STEEL, 0.06, 12)
		if p.mend > 0:                                 # чинится: зелёный круг замыкается
			l.draw_set_transform(Vector2.ZERO)
			WeightView.arc(l, at, 0.90, 0, TAU, Color("161415"), 0.18, 36)
			WeightView.arc(l, at, 0.90, -PI / 2, -PI / 2 + TAU * maxf(0.03, p.mend / float(s.rules.mend[0])), WeightView.TINT[0], 0.11, 36)
	l.draw_set_transform(Vector2.ZERO)

## Над бойцами: искры у оглушённого.
func signs(l: Node2D) -> void:
	for p in v.sim.players:
		if not p.alive or p.open <= 0: continue
		var at := v.pos(p.id) - Vector2(0, 1.30 * SIZE)
		for n in 3:
			var a := v.clock * 5.0 + n * TAU / 3
			v.put(l, WeightView.SPARK, at + Vector2(cos(a) * 0.50, sin(a) * 0.20), a + PI / 2, 0.40, Color(WeightView.BONE, 0.95))
	l.draw_set_transform(Vector2.ZERO)
