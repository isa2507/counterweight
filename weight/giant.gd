class_name Giant
extends RefCounted
## Железный великан: посреди длинного матча выходит в центр и дерётся со всеми сразу.
## Три удара, каждый виден заранее: кулак в круг, ядро по полосе, топот кольцом. Между ударами он стоит открытый.
## На спине топка: удар в неё снимает вдвое. Кто добьёт, забирает его ядро (Weight.Player.titan).
## Как и всё в бою: только целые числа, случай берётся у боя.

enum { COME, WALK, FIST, BALL, STOMP, REST, DOWN, LEAVE }
const U := Weight.U
const N := Weight.N
const BODY := 10500           # радиус туловища
const BACK := 720             # топка: в пределах 63 градусов от спины
const PACE := 95              # скорость шага, в сотых клетки в секунду
const TURN := 34              # делений за тик
const FIST_R := 19000         # круг под кулаком
const FIST_FAR := 40000       # дальше от себя кулаком не достаёт
const LANE := 9000            # половина ширины полосы вместе с телом бойца
const LANE_FAR := 105000
const LANE_V := 1500          # ядро за тик
const WAVE_FAR := 56000       # докуда идёт топот
const WAVE_V := 1350
const TIME := {FIST: 68, BALL: 80, STOMP: 62}       # сколько замах виден до удара
const SECOND := 50             # замах второго удара подряд
const IDLE := {FIST: 78, BALL: 88, STOMP: 64}       # и сколько после него стоит

var x := 0
var y := 0
var face := N / 4
var hp := 0
var most := 0                 # сколько было здоровья
var state := COME
var t := 0                    # тиков до конца состояния
var all := 1                  # и сколько их было
var age := 0
var foe := -1
var last := -1                # в кого бил прошлым ударом: два раза подряд в одного не бьёт, если есть другой
var tx := 0                   # куда бьёт кулак
var ty := 0
var ang := 0                  # куда летит ядро
var far := 0                  # и докуда долетит
var fly := -1                 # сколько уже пролетело; -1 - ядро в руке
var wave := 0                 # радиус кольца топота; 0 - нет
var waved := 0                # кого кольцо уже прошло, по биту на бойца
var rest := 60                # до следующего удара
var stomp := 240              # и до следующего топота
var rage := false             # половина брони сбита: бьёт чаще, а кулаком - дважды подряд
var again := false            # это уже второй удар кулаком
var sums := PackedInt32Array()   # кто сколько снял

func _init(s: Weight = null) -> void:
	if s == null: return                           # пустой: повтор боя заполнит его снимком
	var m := s.mid(s.HUB)
	x = m.x
	y = m.y
	var how: Array = s.rules.giant
	most = int(how[1]) + int(how[2]) * s.players.filter(func(p: Weight.Player) -> bool: return p.alive).size()
	hp = most
	sums.resize(s.PLAYERS)
	_go(COME, 70)

func _go(to: int, time: int) -> void:
	state = to
	t = time
	all = maxi(1, time)

func alive() -> bool: return state != DOWN and state != LEAVE

## Замах, которого пора бояться.
func winding() -> bool: return state == FIST or state == BALL or state == STOMP

## Падает сверху: ящики в щепки, кто рядом - отлетает. Не ранит, место было видно пять секунд.
func land(s: Weight) -> void:
	_crush(s, BODY + 6000)
	for p in s.players:
		if not p.alive or not s.near(p, x, y, 32000): continue
		_shove(p, 1300)
	s.events.append({"e": "giant", "x": x, "y": y})

func _shove(p: Weight.Player, v: int) -> void:
	var dx := p.x - x
	var dy := p.y - y
	var d := Weight.root(dx * dx + dy * dy)
	if d < 100:
		dx = 100
		dy = 0
		d = 100
	p.kx = dx * Weight.per(v) / d
	p.ky = dy * Weight.per(v) / d

## Всё, что под ним, ломается: ящики, колонны, котлы.
func _crush(s: Weight, r: int, cx := -1, cy := -1) -> void:
	if cx < 0:
		cx = x
		cy = y
	for gy in range(maxi(0, (cy - r) / U), mini(s.H - 1, (cy + r) / U) + 1):
		for gx in range(maxi(0, (cx - r) / U), mini(s.W - 1, (cx + r) / U) + 1):
			var i := gy * s.W + gx
			if s.cells[i] == Weight.FREE: continue
			var m := s.mid(i)
			var nx := clampi(cx, m.x - 4700, m.x + 4700) - cx
			var ny := clampi(cy, m.y - 4700, m.y + 4700) - cy
			if nx * nx + ny * ny >= r * r: continue
			match s.cells[i]:
				Weight.CRATE, Weight.IRON: s._break(i, -1)
				Weight.CHEST: s._crack(99, -1)
				Weight.BOILER: s._light(i, s.rules.fuse, -1)
				Weight.LIT: pass
				_:
					s.events.append({"e": "crush", "x": m.x, "y": m.y})
					s._clear(i)

func step(s: Weight) -> void:
	age += 1
	stomp = maxi(0, stomp - 1)
	if alive() and (s.duel > 0 or age > int(s.rules.giant[3])):      # остыл сам: дальше бой без него
		_go(LEAVE, 100)
		fly = -1
		wave = 0
		s.events.append({"e": "giant_gone", "x": x, "y": y})
	if wave > 0: _ring(s)
	if fly >= 0: _roll(s)
	if alive(): _bulk(s)
	if state == WALK:
		_walk(s)
		return
	t -= 1
	if t > 0: return
	match state:
		COME, REST:
			_go(WALK, 0)
			rest = 26 if rage else 48
		FIST: _slam(s)
		BALL:
			fly = 0
			s.events.append({"e": "giant_throw", "x": x, "y": y, "a": ang})
			_go(REST, IDLE[BALL] + far / LANE_V)
		STOMP:
			wave = BODY
			waved = 0
			s.events.append({"e": "giant_stomp", "x": x, "y": y})
			_go(REST, IDLE[STOMP])
		DOWN, LEAVE: s.giant = null

func _seek(s: Weight) -> Weight.Player:
	var out: Weight.Player = null
	var best := 1 << 60
	for n in s.PLAYERS:
		var p := s.players[s._nth(n)]
		if not p.alive: continue
		var d := Weight.root((p.x - x) * (p.x - x) + (p.y - y) * (p.y - y))
		if p.id == last: d += 45000
		if d < best:
			best = d
			out = p
	return out

func _walk(s: Weight) -> void:
	rest = maxi(0, rest - 1)
	var p := _seek(s) if foe < 0 or not s.players[foe].alive or s.tick % 30 == 0 else s.players[foe]
	if p == null: return
	foe = p.id
	var dx := p.x - x
	var dy := p.y - y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	var off := Weight.turn(Weight.angle(dx, dy) - face)
	face = (face + clampi(off, -TURN, TURN)) & (N - 1)
	if d > 30000 and absi(off) < 700:
		var v := Weight.per(PACE)
		var room := 3 * U                          # от края пола держится подальше
		var hub := s.mid(s.HUB)
		var nx := clampi(clampi(x + dx * v / d, hub.x - 9 * U, hub.x + 9 * U), s.x0 + room, s.x1 - room)
		var ny := clampi(clampi(y + dy * v / d, hub.y - 5 * U, hub.y + 5 * U), s.y0 + room, s.y1 - room)
		if nx != x or ny != y:
			x = nx
			y = ny
			_crush(s, BODY - 1500)
			if s.tick % 34 == 0: s.events.append({"e": "giant_step", "x": x, "y": y})
	if rest > 0: return
	var close := s.players.filter(func(q: Weight.Player) -> bool: return q.alive and s.near(q, x, y, 33000)).size()
	if stomp == 0 and close >= 2:
		stomp = 540
		_wind(s, STOMP)
	elif absi(off) > 520: return
	elif d < FIST_FAR:
		var to := _ahead(s, p, TIME[FIST], 24000)
		tx = to.x
		ty = to.y
		_wind(s, FIST)
	elif d < LANE_FAR - 15000:
		var to := _ahead(s, p, TIME[BALL] + d / LANE_V, 30000)
		ang = Weight.angle(to.x - x, to.y - y)
		far = _lane(s)
		if far < 25000: return
		_wind(s, BALL)
	last = foe
	foe = -1

## Бьёт на упреждение: туда, куда боец добежит, если не свернёт. Стоящему - под ноги.
func _ahead(s: Weight, p: Weight.Player, ticks: int, most_: int) -> Vector2i:
	var k := ticks * (78 if rage else 100) / 100 * 7 / 10
	return Vector2i(clampi(p.x + clampi(p.vx * k, -most_, most_), s.x0 + 5000, s.x1 - 5000), clampi(p.y + clampi(p.vy * k, -most_, most_), s.y0 + 5000, s.y1 - 5000))

func _wind(s: Weight, what: int) -> void:
	_go(what, TIME[what] * (78 if rage else 100) / 100)
	s.events.append({"e": "giant_wind", "what": what, "x": x, "y": y})

## Докуда долетит его ядро: ящики проламывает, колонна или борт останавливают.
func _lane(s: Weight) -> int:
	for d in range(BODY, LANE_FAR, 2500):
		var px := x + Weight.co(ang) * d / Weight.ONE
		var py := y + Weight.si(ang) * d / Weight.ONE
		if not s.inside(px, py) or Weight.solid(s.cells[s.cell(px, py)]): return d - 2500
	return LANE_FAR

func _spare(p: Weight.Player) -> bool: return not p.alive or p.safe > 0 or p.dash > 0 or p.pull > 0 or p.fall > 0

func _by(s: Weight, p: Weight.Player) -> int: return p.shover if s.tick - p.shoved < 90 else -1

func _slam(s: Weight) -> void:
	_crush(s, FIST_R - 4000, tx, ty)
	s.events.append({"e": "giant_slam", "x": tx, "y": ty, "r": FIST_R})
	for n in s.PLAYERS:
		var p := s.players[s._nth(n)]
		if _spare(p) or not s.near(p, tx, ty, FIST_R): continue
		var dx := p.x - tx
		var dy := p.y - ty
		var d := maxi(1, Weight.root(dx * dx + dy * dy))
		s._hit(p, _by(s, p), 2, "giant", dx * 1000 / d, dy * 1000 / d, p.x, p.y)
	if rage and not again:                          # второй удар: замах короче, цель - кто теперь ближе
		var q := _seek(s)
		if q != null and s.near(q, x, y, FIST_FAR + 9000):
			again = true
			last = q.id
			var to := _ahead(s, q, SECOND, 20000)
			tx = to.x
			ty = to.y
			_go(FIST, SECOND)
			s.events.append({"e": "giant_wind", "what": FIST, "x": x, "y": y})
			return
	again = false
	_go(REST, IDLE[FIST])

func _roll(s: Weight) -> void:
	fly += LANE_V
	var bx := x + Weight.co(ang) * mini(fly, far) / Weight.ONE
	var by := y + Weight.si(ang) * mini(fly, far) / Weight.ONE
	_crush(s, 4500, bx, by)
	for n in s.PLAYERS:
		var p := s.players[s._nth(n)]
		if _spare(p) or not s.near(p, bx, by, LANE): continue
		s._hit(p, _by(s, p), 2, "giant", Weight.co(ang) * 1000 / Weight.ONE, Weight.si(ang) * 1000 / Weight.ONE, p.x, p.y)
	if fly < far: return
	s.events.append({"e": "giant_ball", "x": bx, "y": by})
	fly = -1

## Кольцо топота: снимает одно деление и толкает. Рывок проносит сквозь, блок лицом к великану держит.
func _ring(s: Weight) -> void:
	wave += WAVE_V
	for n in s.PLAYERS:
		var p := s.players[s._nth(n)]
		if waved & (1 << p.id) or not p.alive: continue
		var dx := p.x - x
		var dy := p.y - y
		var d := maxi(1, Weight.root(dx * dx + dy * dy))
		if d > wave + Weight.PR: continue
		waved |= 1 << p.id
		if d < wave - WAVE_V * 2 - Weight.PR or _spare(p): continue
		if p.grab > 0 and absi(Weight.turn(Weight.angle(-dx, -dy) - p.face)) <= int(s.rules.grab_cone):
			s._lower(p)
			p.guards += 1
			s.events.append({"e": "guard", "p": p.id, "q": -1, "x": p.x, "y": p.y})
			s._strain(p, 1, -1)
		else: s._hit(p, _by(s, p), 1, "giant", dx * 1000 / d, dy * 1000 / d, p.x, p.y, 0, 0, 2)
	if wave > WAVE_FAR: wave = 0

## Сквозь него не пройти.
func _bulk(s: Weight) -> void:
	for p in s.players:
		if not p.alive or p.dash > 0 or p.pull > 0 or p.fall > 0 or not s.near(p, x, y, BODY + Weight.PR): continue
		var dx := p.x - x
		var dy := p.y - y
		var d := Weight.root(dx * dx + dy * dy)
		if d < 100:
			dx = 100
			d = 100
		var k := mini(1400, BODY + Weight.PR - d + 1)
		s._walk(p, dx * k / d, dy * k / d)

## Удар пришёл в спину, в топку?
func behind(px: int, py: int) -> bool: return absi(Weight.turn(Weight.angle(px - x, py - y) - face - N / 2)) <= BACK

func hurt(s: Weight, by: int, dmg: int, px: int, py: int) -> void:
	if not alive(): return
	var weak := behind(px, py)
	if weak: dmg *= 2
	dmg = mini(dmg, hp)
	hp -= dmg
	if by >= 0: sums[by] += dmg
	s.events.append({"e": "giant_hit", "p": by, "dmg": dmg, "weak": weak, "x": px, "y": py})
	if hp <= 0:
		_die(s, by)
		return
	if not rage and hp * 2 <= most:
		rage = true
		s.events.append({"e": "giant_rage", "x": x, "y": y})

func _die(s: Weight, by: int) -> void:
	if by < 0 or not s.players[by].alive:          # добил котёл или тот, кого уже нет: ядро тому, кто снял больше всех
		by = -1
		for p in s.players:
			if p.alive and sums[p.id] > 0 and (by < 0 or sums[p.id] > sums[by]): by = p.id
	_go(DOWN, 100)
	fly = -1
	wave = 0
	s.events.append({"e": "giant_down", "p": by, "x": x, "y": y})
	if by >= 0: s.players[by].titan = int(s.rules.titan[0])
	var kinds := [Weight.SPEED, Weight.HEAT, Weight.CHAIN]      # железо разлетается: три усиления тому, кто успеет
	for k in 3:
		var a := face + k * N / 3
		var px := x + Weight.co(a) * 17000 / Weight.ONE
		var py := y + Weight.si(a) * 17000 / Weight.ONE
		var c := s.cell(px, py)
		if s.inside(px, py) and s.cells[c] == Weight.FREE:
			var m := s.mid(c)
			s.items.append({"x": m.x, "y": m.y, "kind": kinds[k], "t": 0})
