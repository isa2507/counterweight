class_name Trick
extends RefCounted
## Способности: правила. Одна на бой, uses раз, между ними перерыв. Рисует их weight/show.gd.
## Каждая видна заранее, ни одна не сильнее сильного удара, а промах оставляет открытым.
## Всё, что живёт на поле, лежит простыми словарями в самом бою (tricks): так его копирует повтор.

enum { BANK, HOOK, TRIPLE, SWAP, MIRROR, WALL, PULSE, SNARE, DECOY, LINK, SMOKE }
const NAMES := ["Рикошет", "Гарпун", "Тройной бросок", "Рокировка", "Зеркало", "Железная стена", "Импульс", "Капкан", "Обманка", "Связка", "Дымовая завеса"]
const SAY := [
	"Следующий бросок отскакивает от стен до трёх раз. Прямо снимает 1, после отскока 2",
	"Крюк притягивает врага к тебе. Урона нет. Промах: секунду открыт",
	"Следующий бросок летит тремя лёгкими ядрами, веером",
	"Попал броском: снял 1 и поменялся с врагом местами. Промах: секунду открыт",
	"Четверть секунды любое ядро летит обратно во врага. Не вовремя: секунду открыт",
	"Три клетки железа перед тобой на 4 секунды. Ядра отскакивают, и твои тоже",
	"Кольцо тока отталкивает бойцов и летящие ядра. Урона нет",
	"Чуть заметен на полу. Кто наступит, застрянет на секунду",
	"Вперёд убегает твой двойник на 3 секунды. У него нет ядра: внимательный заметит",
	"Цепь 4 секунды держит врага не дальше четырёх клеток. Промах: секунду открыт",
	"Облако пара на 3 секунды: кто внутри, того снаружи не видно",
]
const OPEN := 60               # промах: столько открыт
const ARMED := 5 * 60          # заряженный бросок ждёт столько, потом пропадает
const CAST := {HOOK: 12, LINK: 12, PULSE: 9, SNARE: 14}      # замах, виден всем
const U := Weight.U
const REACH := {HOOK: 66000, LINK: 56000}
const DART := {HOOK: 1500, LINK: 1350}
const DART_R := 2300
const TUG := 40                # крюк тянет не дольше
const TUG_V := 1150
const FLY_ := {BANK: 2, TRIPLE: 0, SWAP: 2}      # с какой скоростью летит особый бросок: как удар этой силы
const FAN := 140               # угол между ядрами веера, 4096 на круг
const BANKS := 3
const MIRROR_T := 15            # четверть секунды: с третью зеркало выигрывало у равного 60 % дуэлей
const WALL_T := 4 * 60
const PULSE_R := 36000
const PULSE_V := 3300
const SNARE_ON := 60           # капкан взводится
const SNARE_T := 45 * 60
const SNARE_R := 5600
const STUCK := 60
const DECOY_T := 3 * 60
const LINK_T := 4 * 60
const LINK_R := 40000
const SMOKE_T := 3 * 60
const SMOKE_R := 17000
const PEEK := 17000            # из дыма и в дым видно только на столько

static func loads(kind: int) -> bool: return kind == BANK or kind == TRIPLE or kind == SWAP      # заряжает следующий бросок

static func can(s: Weight, p: Weight.Player) -> bool:
	if p.trick < 0 or p.uses <= 0 or p.trick_cd > 0 or p.casting > 0 or p.armed > 0: return false
	if not p.alive or p.open > 0 or p.dash > 0 or p.pull > 0 or p.fall > 0 or p.tug > 0 or p.mirror > 0: return false
	if p.core >= 0 and p.core != p.id: return false                    # в руках чужое ядро
	if s.duel > 0 and s.tick - s.duel < int(s.rules.last.get("truce", 0)): return false
	if p.trick == WALL and _slab(s, p, p.way()).is_empty(): return false
	return true

static func use(s: Weight, p: Weight.Player, a: int) -> void:
	p.uses -= 1
	p.trick_cd = s.rules.trick_wait
	p.cast_a = a
	s.events.append({"e": "trick", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y, "a": a})
	if loads(p.trick):
		p.armed = ARMED
		return
	if p.core == p.id: s._cancel(p, "trick")
	p.grab = 0
	p.want = 0
	p.late = false
	if CAST.has(p.trick): p.casting = CAST[p.trick]
	else: _go(s, p)

## Замах кончился: способность срабатывает.
static func _go(s: Weight, p: Weight.Player) -> void:
	var a := p.cast_a
	match p.trick:
		HOOK, LINK: s.tricks.append({"k": p.trick, "by": p.id, "x": p.x, "y": p.y, "a": a, "left": REACH[p.trick], "t": 0})
		MIRROR: p.mirror = MIRROR_T
		WALL:
			var cells := _slab(s, p, a)
			for i in cells: s.cells[i] = Weight.PILLAR
			s.changed += 1
			s.tricks.append({"k": WALL, "by": p.id, "cells": cells, "t": 0})
			s.events.append({"e": "slab", "p": p.id, "cells": cells})
		PULSE: s.tricks.append({"k": PULSE, "by": p.id, "x": p.x, "y": p.y, "r": Weight.PR, "seen": 0, "balls": 0, "t": 0})
		SNARE: s.tricks.append({"k": SNARE, "by": p.id, "x": p.x, "y": p.y, "t": 0})
		DECOY: s.tricks.append({"k": DECOY, "by": p.id, "x": p.x, "y": p.y, "a": a, "vx": 0, "vy": 0, "t": 0})
		SMOKE: s.tricks.append({"k": SMOKE, "by": p.id, "x": p.x, "y": p.y, "t": 0})
	if p.trick != WALL: s.events.append({"e": "trick_go", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y, "a": a})

static func miss(s: Weight, p: Weight.Player, kind := -1) -> void:
	if not p.alive: return
	p.open = maxi(p.open, OPEN)
	s.events.append({"e": "trick_miss", "p": p.id, "kind": p.trick if kind < 0 else kind, "x": p.x, "y": p.y})

## Клетки стены: три поперёк взгляда, на полторы клетки впереди. Пустой список - ставить некуда.
static func _slab(s: Weight, p: Weight.Player, a: int) -> Array[int]:
	var d: Vector2i = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)][((a + Weight.N / 8) & (Weight.N - 1)) / (Weight.N / 4)]
	var out: Array[int] = []
	for n in [-1, 0, 1]:
		var x: int = p.x + d.x * 15000 - d.y * n * U
		var y: int = p.y + d.y * 15000 + d.x * n * U
		if not s.inside(x, y): continue
		var i := s.cell(x, y)
		var m := s.mid(i)
		if s.cells[i] != Weight.FREE or not s.inside(m.x, m.y) or out.has(i): continue
		if s.players.any(func(q: Weight.Player) -> bool: return q.alive and absi(q.x - m.x) < 10000 and absi(q.y - m.y) < 10000): continue
		out.append(i)
	return out

# ---------- боец ----------
## Таймеры бойца. Вызывается в начале его хода.
static func tick(s: Weight, p: Weight.Player, inp: Array) -> void:
	if p.trick < 0 and p.snared == 0 and p.tug == 0: return
	p.snared = maxi(0, p.snared - 1)
	if p.trick < 0: return
	if p.trick_cd > 0:
		p.trick_cd -= 1
		if p.trick_cd == 0 and p.uses > 0: s.events.append({"e": "trick_ready", "p": p.id, "x": p.x, "y": p.y})
	if p.armed > 0:
		if p.core == p.id: s.cores[p.id].heat = mini(s.cores[p.id].heat, int(s.rules.steps[1]) - 300)      # особый бросок не раскручивается
		p.armed -= 1
		if p.armed == 0: s.events.append({"e": "trick_off", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y})
	if p.mirror > 0:
		p.mirror -= 1
		if p.mirror == 0: miss(s, p)
	p.trick_t = int(s.rules.buffer) if inp.size() > 7 and inp[7] > 0 else maxi(0, p.trick_t - 1)
	if p.casting > 0:
		if int(inp[3]) >= 0 and p.casting > 4: p.cast_a = inp[3]        # до последнего мига можно довести
		p.casting -= 1
		if p.casting == 0: _go(s, p)
	elif p.trick_t > 0 and can(s, p):
		p.trick_t = 0
		use(s, p, inp[3] if int(inp[3]) >= 0 else p.face)

## Крюк несёт: сам не идёшь, ящики и стены по дороге держат. true - ход занят.
static func tugged(s: Weight, p: Weight.Player) -> bool:
	if p.tug <= 0: return false
	var q := s.players[p.tugger]
	p.tug -= 1
	var dx := q.x - p.x
	var dy := q.y - p.y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	if d < 13500 or not q.alive: p.tug = 0
	var ox := p.x
	var oy := p.y
	if p.tug > 0: s._walk(p, dx * TUG_V / d, dy * TUG_V / d)
	p.vx = p.x - ox
	p.vy = p.y - oy
	if p.tug > 0 and absi(p.vx) + absi(p.vy) < 150: p.tug = 0         # упёрся
	return true

## Заряженный бросок вместо обычного. Сила замаха не важна.
static func load_(s: Weight, p: Weight.Player, c: Weight.Core) -> void:
	c.trick = p.trick
	p.armed = 0
	c.big = false
	c.power = 1
	c.cast = 1
	c.full = false
	c.heat = 0 if c.trick == TRIPLE else int(s.rules.steps[1])
	c.left = reach(s, p, c.trick)
	if c.trick != TRIPLE: return
	for q: int in [-1, 1]:
		s.tricks.append({"k": TRIPLE, "by": p.id, "x": p.x, "y": p.y, "a": (c.ang + q * FAN) & (Weight.N - 1), "left": c.left, "seen": 0, "t": 0})

static func reach(s: Weight, p: Weight.Player, kind: int) -> int:
	var far: Array = s.rules.far
	return int(s.rules.range[p.up[Weight.CHAIN]]) * (int(far[2]) * 165 if kind == BANK else int(far[0]) * 100 if kind == TRIPLE else int(far[1]) * 100) / 10000

# ---------- поле ----------
static func step(s: Weight) -> void:
	if s.tricks.is_empty(): return
	for q: Dictionary in s.tricks.duplicate():
		q.t += 1
		var gone := false
		match int(q.k):
			HOOK, LINK: gone = _tied(s, q) if q.has("to") else _dart(s, q)
			TRIPLE: gone = _chip(s, q)
			WALL: gone = q.t >= WALL_T
			PULSE: gone = _ring(s, q)
			SNARE: gone = _jaw(s, q)
			DECOY: gone = _double(s, q)
			SMOKE: gone = q.t >= SMOKE_T
		if not gone: continue
		s.tricks.erase(q)
		if int(q.k) == WALL: _fold(s, q)
		elif int(q.k) == SMOKE: s.events.append({"e": "smoke_off", "x": q.x, "y": q.y})

static func _fold(s: Weight, q: Dictionary) -> void:
	for i: int in q.cells:
		if s.cells[i] == Weight.PILLAR and not s.boxes.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(i % s.W, i / s.W))): s.cells[i] = Weight.FREE
	s.changed += 1
	s.events.append({"e": "slab_off", "cells": q.cells})

## Стоит ли в клетке железная стена.
static func slab_at(s: Weight, i: int) -> bool:
	for q: Dictionary in s.tricks: if int(q.k) == WALL and q.cells.has(i): return true
	return false

## Крюк и связка в полёте.
static func _dart(s: Weight, q: Dictionary) -> bool:
	var own := s.players[q.by]
	if not own.alive: return true
	var v := mini(Weight.per(DART[int(q.k)]), int(q.left))
	var dx := Weight.co(q.a) * v / Weight.ONE
	var dy := Weight.si(q.a) * v / Weight.ONE
	var h := s.cast(q.x, q.y, dx, dy)
	var wall := h.x <= Weight.T1
	if wall:
		dx = dx * h.x / Weight.T1
		dy = dy * h.x / Weight.T1
	for n in 3:                                    # летит быстро: проверяется трижды за тик
		q.x += dx / 3
		q.y += dy / 3
		for m in s.PLAYERS:
			var p := s.players[s._nth(m)]
			if not p.alive or p.id == q.by or p.dash > 0 or p.safe > 0 or p.fall > 0 or not s.near(p, q.x, q.y, Weight.PR + DART_R): continue
			if p.mirror > 0 or p.grab > 0 and absi(Weight.turn(Weight.angle(own.x - p.x, own.y - p.y) - p.face)) <= int(s.rules.grab_cone):
				s.events.append({"e": "guard", "p": p.id, "q": q.by, "x": q.x, "y": q.y})
				if p.mirror == 0: s._strain(p, 1, q.by)
				miss(s, own)
				return true
			_caught(s, q, own, p)
			return int(q.k) == HOOK
	q.left -= v
	if wall or q.left <= 0:
		s.events.append({"e": "dart_off", "p": q.by, "kind": q.k, "x": q.x, "y": q.y})
		miss(s, own)
		return true
	return false

static func _caught(s: Weight, q: Dictionary, own: Weight.Player, p: Weight.Player) -> void:
	s.events.append({"e": "caught", "p": p.id, "by": own.id, "kind": q.k, "x": p.x, "y": p.y})
	if p.core == p.id: s._cancel(p, "trick")
	p.casting = 0
	if int(q.k) == LINK:
		q["to"] = p.id
		q.t = 0
		return
	p.tug = TUG
	p.tugger = own.id
	p.grab = 0
	p.hook = false
	p.pull = 0
	p.shover = own.id
	p.shoved = s.tick

## Связка держит: разошлись дальше предела - цепь подтягивает обоих.
static func _tied(s: Weight, q: Dictionary) -> bool:
	var a := s.players[q.by]
	var b := s.players[q.to]
	if q.t >= LINK_T or not a.alive or not b.alive or a.fall > 0 or b.fall > 0:
		s.events.append({"e": "link_off", "p": q.by, "q": q.to, "x": (a.x + b.x) / 2, "y": (a.y + b.y) / 2})
		return true
	var dx := b.x - a.x
	var dy := b.y - a.y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	if d <= LINK_R: return false
	var k := mini((d - LINK_R) / 2 + 1, 1600)
	s._walk(a, dx * k / d, dy * k / d)
	s._walk(b, -dx * k / d, -dy * k / d)
	return false

## Лёгкое ядро веера: без цепи и отскока.
static func _chip(s: Weight, q: Dictionary) -> bool:
	var v := mini(Weight.per(s.rules.fly[0]), int(q.left))
	var dx := Weight.co(q.a) * v / Weight.ONE
	var dy := Weight.si(q.a) * v / Weight.ONE
	var h := s.cast(q.x, q.y, dx, dy)
	if h.x <= Weight.T1:
		q.x += dx * h.x / Weight.T1
		q.y += dy * h.x / Weight.T1
		if h.z >= 0 and s.cells[h.z] == Weight.CRATE: s._break(h.z, q.by)
		elif h.z >= 0 and s.cells[h.z] == Weight.CHEST: s._crack(1, q.by)
		elif h.z >= 0 and s.cells[h.z] == Weight.BOILER: s._light(h.z, s.rules.fuse, q.by)
		s.events.append({"e": "chip_off", "x": q.x, "y": q.y})
		return true
	q.x += dx
	q.y += dy
	q.left -= v
	for n in s.PLAYERS:
		var p := s.players[s._nth(n)]
		if not p.alive or p.id == q.by or int(q.seen) & (1 << p.id): continue
		if p.dash > 0 and s.near(p, q.x, q.y, Weight.CR + Weight.PR):
			q.seen = int(q.seen) | 1 << p.id
			p.dodges += 1
			s.events.append({"e": "dodge", "p": p.id, "q": q.by, "x": p.x, "y": p.y})
			continue
		if p.mirror > 0 and s.near(p, q.x, q.y, Weight.CR + Weight.PR + 2500):
			_flash(s, p, q.by, 1)
			q.a = Weight.angle(s.players[q.by].x - p.x, s.players[q.by].y - p.y)
			q.by = p.id
			q.seen = 0
			q.left = 90000
			return false
		if p.grab > 0 and s.near(p, q.x, q.y, Weight.CR + Weight.PR + int(s.rules.grab_reach)) and absi(Weight.turn(Weight.angle(q.x - p.x, q.y - p.y) - p.face)) <= int(s.rules.grab_cone):
			p.guards += 1
			s._lower(p)
			p.grab_cd = 10
			s.events.append({"e": "guard", "p": p.id, "q": q.by, "x": q.x, "y": q.y})
			s._strain(p, 1, q.by)
			return true
		if p.safe > 0 or not s.near(p, q.x, q.y, Weight.CR + Weight.PR): continue
		s._hit(p, q.by, 1, "fly", Weight.co(q.a) * 1000 / Weight.ONE, Weight.si(q.a) * 1000 / Weight.ONE, q.x, q.y, 0, 0, 1)
		return true
	if s.giant != null and s.giant.alive():
		var gx: int = q.x - s.giant.x
		var gy: int = q.y - s.giant.y
		var gap := Weight.CR + Giant.BODY
		if gx * gx + gy * gy < gap * gap:
			s.giant.hurt(s, q.by, 1, q.x, q.y)
			return true
	if q.left <= 0: s.events.append({"e": "chip_off", "x": q.x, "y": q.y})
	return q.left <= 0

## Кольцо тока: каждого толкает один раз, летящие ядра разворачивает от середины.
static func _ring(s: Weight, q: Dictionary) -> bool:
	q.r = mini(PULSE_R, int(q.r) + PULSE_V)
	for p in s.players:
		if not p.alive or p.id == q.by or int(q.seen) & (1 << p.id) or not s.near(p, q.x, q.y, int(q.r) + Weight.PR): continue
		q.seen = int(q.seen) | 1 << p.id
		if p.dash > 0 or p.fall > 0: continue
		var dx: int = p.x - q.x
		var dy: int = p.y - q.y
		var d := maxi(1, Weight.root(dx * dx + dy * dy))
		var k := 4300 - 2300 * mini(d, PULSE_R) / PULSE_R
		if p.grab > 0: k = k / 2
		p.kx = dx * k / d
		p.ky = dy * k / d
		p.pull = 0
		p.hook = false
		p.shover = q.by
		p.shoved = s.tick
		s.events.append({"e": "shoved", "p": p.id, "by": q.by, "x": p.x, "y": p.y})
	for c in s.cores:
		var dx: int = c.x - q.x
		var dy: int = c.y - q.y
		if c.state != Weight.FLY or c.by == q.by or int(q.balls) & (1 << c.id) or dx * dx + dy * dy >= (int(q.r) + Weight.CR) * (int(q.r) + Weight.CR): continue
		q.balls = int(q.balls) | 1 << c.id
		c.ang = Weight.angle(dx, dy)
		c.watched = 0
		c.scored = true
		s._speed(c, int(s.rules.fly[c.power - 1]))
		s.events.append({"e": "bounce", "c": c.id, "x": c.x, "y": c.y, "power": c.power, "post": -1})
	for o: Dictionary in s.tricks:
		if int(o.k) != TRIPLE or o.by == q.by: continue
		var dx: int = o.x - q.x
		var dy: int = o.y - q.y
		if dx * dx + dy * dy < int(q.r) * int(q.r): o.a = Weight.angle(dx, dy)
	return q.r >= PULSE_R

static func _jaw(s: Weight, q: Dictionary) -> bool:
	if q.t >= SNARE_T or not s.inside(q.x, q.y) or s.cells[s.cell(q.x, q.y)] == Weight.HOLE: return true
	if q.t < SNARE_ON: return false
	for p in s.players:
		if not p.alive or p.id == q.by or p.dash > 0 or p.fall > 0 or not s.near(p, q.x, q.y, SNARE_R): continue
		p.snared = STUCK
		p.pull = 0
		p.hook = false
		p.kx = 0
		p.ky = 0
		s.events.append({"e": "snared", "p": p.id, "by": q.by, "x": q.x, "y": q.y})
		return true
	return false

## Двойник бежит, пока не упрётся, потом сворачивает туда, где свободно.
static func _double(s: Weight, q: Dictionary) -> bool:
	var v := Weight.per(s.rules.walk)
	var ok := false
	for turn_: int in [0, 1024, -1024, 512, -512, 2048]:
		var a: int = (int(q.a) + turn_) & (Weight.N - 1)
		var dx := Weight.co(a) * v / Weight.ONE
		var dy := Weight.si(a) * v / Weight.ONE
		var x: int = q.x + dx
		var y: int = q.y + dy
		if s._blocked(x, y) or x < s.x0 + Weight.BR or x > s.x1 - Weight.BR or y < s.y0 + Weight.BR or y > s.y1 - Weight.BR: continue
		q.a = a
		q.vx = dx
		q.vy = dy
		q.x = x
		q.y = y
		ok = true
		break
	if not ok:
		q.vx = 0
		q.vy = 0
	var hit := -1
	for c in s.cores:
		if c.hits() and c.by != q.by and (c.x - q.x) * (c.x - q.x) + (c.y - q.y) * (c.y - q.y) < (Weight.CR + Weight.PR) * (Weight.CR + Weight.PR): hit = c.by
	if s.giant != null and s.giant.alive() and (s.giant.x - q.x) * (s.giant.x - q.x) + (s.giant.y - q.y) * (s.giant.y - q.y) < Giant.BODY * Giant.BODY: hit = q.by
	if hit < 0 and q.t < DECOY_T and s.players[q.by].alive: return false
	s.events.append({"e": "decoy_off", "p": q.by, "by": hit, "x": q.x, "y": q.y})
	return true

# ---------- ядра ----------
static func _flash(s: Weight, p: Weight.Player, from: int, power: int) -> void:
	p.mirror = 0
	p.safe = maxi(p.safe, 10)
	s.events.append({"e": "mirror", "p": p.id, "q": from, "x": p.x, "y": p.y, "power": power})

## Зеркало: ядро летит обратно в того, кто бросил, с той же силой.
static func reflect(s: Weight, p: Weight.Player, c: Weight.Core) -> void:
	var to := s.players[c.by]
	_flash(s, p, c.by, c.power)
	c.by = p.id
	c.state = Weight.FLY
	c.power = maxi(1, c.power)
	c.heat = s.rules.steps[c.power - 1]
	c.ang = Weight.angle(to.x - c.x, to.y - c.y)
	c.left = maxi(80000, Weight.root((to.x - c.x) * (to.x - c.x) + (to.y - c.y) * (to.y - c.y)) + 20000)
	c.bounces = 0
	c.posts = 0
	c.watched = 0
	c.scored = true
	c.trick = -1
	c.trait_ = -1
	c.born = s.tick
	s._speed(c, int(s.rules.fly[c.power - 1]) * s.heft(c) / 125)      # назад на пятую часть медленнее: у бросившего есть время уйти рывком

## Рокировка: попал - поменялись местами.
static func swap(s: Weight, c: Weight.Core, p: Weight.Player) -> void:
	var a := s.players[c.by]
	c.trick = -1
	if not a.alive or not p.alive or p.fall > 0 or a.fall > 0: return
	s.events.append({"e": "swap", "p": a.id, "q": p.id, "x": a.x, "y": a.y, "x2": p.x, "y2": p.y})
	var x := a.x
	var y := a.y
	a.x = p.x
	a.y = p.y
	p.x = x
	p.y = y
	a.kx = 0
	a.ky = 0
	p.kx = 0
	p.ky = 0
	p.shover = a.id
	p.shoved = s.tick
	for q: Weight.Player in [a, p]:
		q.ix = 0
		q.iy = 0
		if q.core >= 0:
			s.cores[q.core].x = q.x
			s.cores[q.core].y = q.y

## Видит ли боец me того, кто в дыму: изнутри и снаружи только вблизи.
static func hidden(s: Weight, me: Weight.Player, x: int, y: int) -> bool:
	if me.alive and s.near(me, x, y, PEEK): return false
	for q: Dictionary in s.tricks:
		if int(q.k) != SMOKE or int(q.t) < 10: continue
		var r := SMOKE_R * SMOKE_R
		if (x - q.x) * (x - q.x) + (y - q.y) * (y - q.y) < r: return true
		if me.alive and s.near(me, q.x, q.y, SMOKE_R): return true
	return false
