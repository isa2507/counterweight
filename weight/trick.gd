class_name Trick
extends RefCounted
## Способности: правила. Две на бой, F и Q, uses раз на обе, между ними перерыв. Рисует их weight/show.gd.
## Каждая видна заранее, ни одна не сильнее сильного удара, а промах оставляет открытым.
## Всё, что живёт на поле, лежит простыми словарями в самом бою (tricks): так его копирует повтор.

enum { BANK, HOOK, TRIPLE, SWAP, MIRROR, WALL, PULSE, SNARE, DECOY, LINK, FIRE, ZAP, MAGNET, VEIL, MARK, CARRY, KICK, TAR, ICE, CHARGE, HATCH, DRILL,
	SLED, FLAME }      # последние два - не способности, а то, что живёт на поле: ящик-снаряд и огонь на полу
const NAMES := ["Рикошет", "Гарпун", "Тройной бросок", "Рокировка", "Зеркало", "Железная стена", "Импульс", "Капкан", "Обманка", "Связка", "Огненный шар", "Разряд",
	"Магнит", "Завеса", "Метка", "Захват", "Пинок ядра", "Смола", "Лёд", "Заряд", "Люки", "Пробойник"]
const SAY := [
	"Бросок отскакивает от стен до трёх раз. Прямо снимает 1, после отскока 2",
	"Крюк притягивает врага и шатает его, ящики ломает. Попал в стену: цепь несёт тебя к ней",
	"Бросок летит тремя лёгкими ядрами, веером",
	"Попал броском: снял 1 и поменялся с врагом местами. Промах: полсекунды открыт",
	"Ядро летит обратно во врага. В последний миг: сильным, раньше: лёгким. Промах: секунду открыт",
	"Три клетки железа перед тобой на 4 секунды. Ядра отскакивают, и твои тоже",
	"Кольцо тока отталкивает бойцов и летящие ядра, сбивает замах. У стены враг впечатается",
	"Чуть заметен на полу. Кто наступит, застрянет на секунду",
	"Вперёд убегает твой двойник на 3 секунды. Кто ударит его, на полторы секунды без ядра",
	"Цепь 4 секунды держит врага не дальше четырёх клеток, ящики ломает. Промах: полсекунды открыт",
	"Попал: снял 1 и поджёг, через полторы секунды ещё 1. Мимо: на полу 2 секунды горит огонь",
	"Ядро в поле: по цепи бежит ток, веди ею по врагу. Кто на ней, теряет 1, щит не спасёт",
	"Летит под курсор и 3 секунды тянет врагов к себе. Чужие лёгкие ядра сворачивают к нему",
	"Полоса перед тобой на 3 секунды. Чужое ядро в ней зависает почти на секунду, твоё проходит",
	"Оставляешь метку на 3 секунды. Нажми F ещё раз: вернёшься к ней",
	"Бежишь вперёд и несёшь врага до четырёх клеток. Донёс до стены: впечатал. Щит тебя остановит",
	"Бьёшь по ядру, что лежит рядом, своему или чужому. Летит как лёгкий удар",
	"Лужа под курсором на 4 секунды. Враг в ней ходит медленно, рывок вдвое короче. От огня горит",
	"Ледяная дорожка на 4 секунды. По льду от удара летят вдвое дальше",
	"Ложится под курсор. Нажми F ещё раз: хлопнет и расшвыряет врагов. Урона нет",
	"Первое F ставит люк, второе F ставит другой. 6 секунд сквозь них ходят и бойцы, и ядра",
	"Бросок летит сквозь ящики и колонны. Снимает 1, щит держит",
]
const OPEN := 60               # промах: столько открыт
const LATE := 30               # и столько, если целился: гарпун, связка, рокировка, разряд
const ARMED := 5 * 60          # заряженный бросок ждёт столько, потом пропадает
const CAST := {HOOK: 10, LINK: 10, PULSE: 9, SNARE: 14, ZAP: 11, BANK: 10, TRIPLE: 10, SWAP: 10, FIRE: 12,
	MAGNET: 10, VEIL: 8, CARRY: 12, KICK: 7, TAR: 10, ICE: 10, CHARGE: 8, HATCH: 8, DRILL: 12}      # замах, виден всем
const U := Weight.U
const REACH := {HOOK: 66000, LINK: 56000}
const DART := {HOOK: 1750, LINK: 1600}
const DART_R := 2900
const TUG := 40                # крюк тянет не дольше
const TUG_V := 1150
const FLY_ := {BANK: 700, TRIPLE: 600, SWAP: 780, FIRE: 780, DRILL: 640, KICK: 620}      # скорость особого броска; смертельный летит 640
const FAN := 140               # угол между ядрами веера, 4096 на круг
const BANKS := 3
const MIRROR_LAST := 5           # а столько - тот самый последний миг
const MIRROR_T := 12            #  пятой доли секунды: с четвертью выигрывало у равного 65 % дуэлей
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
const YANKED := 24              # притянутого крюком шатает
const JOLT := 18               # и того, кого тряхнул импульс или разряд
const SWAPPED := 20            # и того, кого поменяли местами
const BURN_T := 90             # горит полторы секунды, потом минус один
const ZAP_R := 6400            # ток достаёт на столько от цепи
const ZAP_T := 42              # и держится 0,7 с, ядро всё это время лежит: цепью можно провести по врагу
const ZAP_MIN := 14000         # ядро ближе - цепи считай нет
const FLAME_T := 2 * 60        # огонь на полу
const FLAME_R := 6500
const FOOLED := 90             # ударил двойника: ядро лежит столько

const TOSS := {MAGNET: 45000, TAR: 45000, CHARGE: 45000, HATCH: 60000}      # бросает под курсор, но не дальше
const TOSS_T := 12             # столько летит и ещё не действует
const MAGNET_T := 3 * 60
const MAGNET_R := 30000
const MAGNET_V := 215          # две пятых обычного шага
const MAGNET_A := 14           # и настолько за тик сворачивает лёгкое ядро
const VEIL_T := 3 * 60
const VEIL_AT := 18000
const VEIL_W := 16000          # половина ширины
const HANG := 50               # ядро висит в завесе
const MARK_T := 3 * 60
const RUSH_T := 18             # бежит, пока никого не схватил
const RUSH_V := 1100
const CARRY_T := 36            # и столько несёт
const KICK_R := 17000
const KICK_FAR := 80000
const TAR_T := 4 * 60
const TAR_R := 13000
const TAR_WALK := 55           # % шага
const ICE_T := 4 * 60
const ICE_L := 55000
const ICE_W := 8500
const CHARGE_T := 3 * 60
const CHARGE_R := 22000
const HATCH_WAIT := 5 * 60     # первый люк ждёт второго
const HATCH_T := 6 * 60
const HATCH_R := 5500
const SHAM := 3 * 60           # после ложного замаха способность ждёт столько

static func loads(kind: int) -> bool: return kind in [BANK, TRIPLE, SWAP, FIRE, DRILL]      # особый бросок

## Что лежит на клавише: 0 - F, 1 - Q.
static func kind(p: Weight.Player, n: int) -> int: return p.trick if p.slot == n else p.spare

static func _flip(p: Weight.Player) -> void:
	var t := p.trick
	p.trick = p.spare
	p.spare = t
	p.slot = 1 - p.slot

## Взять в дело способность с этой клавиши. Пока первая заряжена или идёт, вторая ждёт.
static func turn(p: Weight.Player, n: int) -> bool:
	if p.slot == n: return true
	if p.spare < 0 or p.armed > 0 or p.casting > 0 or p.mirror > 0 or p.rush > 0: return false
	_flip(p)
	return true

## Спросить про клавишу n, ничего в бою не меняя.
static func peek(p: Weight.Player, n: int, ask: Callable) -> Variant:
	var other := p.slot != n
	if other: _flip(p)
	var out: Variant = ask.call()
	if other: _flip(p)
	return out

static func can(s: Weight, p: Weight.Player) -> bool:
	if p.trick < 0 or p.uses <= 0 or p.trick_cd > 0 or p.casting > 0 or p.armed > 0: return false
	if not p.alive or p.open > 0 or p.dash > 0 or p.pull > 0 or p.fall > 0 or p.tug > 0 or p.mirror > 0 or p.rush > 0 or p.borne > 0: return false
	if p.core >= 0 and p.core != p.id: return false                    # в руках чужое ядро
	if s.duel > 0 and s.tick - s.duel < int(s.rules.last.get("truce", 0)): return false
	if p.trick == WALL and _slab(s, p, p.way()).is_empty(): return false
	if p.trick == ZAP and not wired(s, p): return false
	if p.trick == KICK and lying(s, p) == null: return false
	return true

## Своя метка, заряд или первый люк, который ждёт второго нажатия.
static func again(s: Weight, p: Weight.Player) -> Dictionary:
	if not p.trick in [MARK, CHARGE, HATCH]: return {}
	for q: Dictionary in s.tricks:
		if int(q.k) == p.trick and int(q.by) == p.id and q.t > TOSS_T and not q.has("x2"): return q
	return {}

## Второе нажатие. Заряда не тратит, перерыва не ждёт.
static func _second(s: Weight, p: Weight.Player, q: Dictionary, a: int) -> bool:
	if p.trick == CHARGE:
		q["go"] = true
		return true
	if p.open > 0 or p.dash > 0 or p.pull > 0 or p.fall > 0 or p.tug > 0 or p.snared > 0 or p.borne > 0 or p.rush > 0 or p.casting > 0: return false
	if p.trick == HATCH:
		p.cast_a = a
		p.casting = CAST[HATCH]
		if p.core == p.id: s._cancel(p, "trick")
		return true
	s.events.append({"e": "recall", "p": p.id, "x": p.x, "y": p.y, "x2": q.x, "y2": q.y})
	_move(s, p, q.x, q.y)
	p.recover = maxi(p.recover, 12)
	s.tricks.erase(q)
	return true

static func _move(s: Weight, p: Weight.Player, x: int, y: int) -> void:
	p.x = x
	p.y = y
	if p.core >= 0:
		s.cores[p.core].x = x
		s.cores[p.core].y = y
	elif s.cores[p.id].state == Weight.HOME:
		s.cores[p.id].x = x
		s.cores[p.id].y = y

## Куда упадёт брошенное под курсор: не дальше своего предела и не сквозь стену.
static func spot(s: Weight, p: Weight.Player, a: int, d: int) -> Vector2i:
	d = clampi(d, 9000, TOSS[p.trick])
	var x := Weight.co(a) * d / Weight.ONE
	var y := Weight.si(a) * d / Weight.ONE
	var k := mini(Weight.T1, s.cast(p.x, p.y, x, y).x)
	var at := Vector2i(p.x + x * k / Weight.T1, p.y + y * k / Weight.T1)
	if p.trick != HATCH: return at
	var best := Vector2i(p.x, p.y)                 # люк встаёт ровно в клетку, где точно можно стоять
	var near_ := 1 << 60
	for i in s.cells.size():
		var m := s.mid(i)
		var e := (m.x - at.x) * (m.x - at.x) + (m.y - at.y) * (m.y - at.y)
		if e < near_ and s.cells[i] == Weight.FREE and s.inside(m.x, m.y) and not s._blocked(m.x, m.y):
			near_ = e
			best = m
	return best

## Ядро на полу рядом, по которому можно ударить: лежит или само катится назад к хозяину.
static func lying(s: Weight, p: Weight.Player) -> Weight.Core:
	var out: Weight.Core = null
	var best := KICK_R * KICK_R
	for c in s.cores:
		if c.state != Weight.LIE and (c.state != Weight.DRAG or c.snap) or not s.players[c.id].alive: continue
		var d := (c.x - p.x) * (c.x - p.x) + (c.y - p.y) * (c.y - p.y)
		if d < best:
			best = d
			out = c
	return out

## Ложная способность: знак и замах как у настоящей, а потом ничего. Заряд цел, но ждать три секунды.
static func sham(s: Weight, p: Weight.Player, a: int) -> void:
	p.trick_cd = SHAM
	p.cast_a = a
	p.sham = true
	p.casting = CAST.get(p.trick, 8)
	p.grab = 0
	p.want = 0
	p.late = false
	if p.core == p.id: s._cancel(p, "trick")
	s.events.append({"e": "trick", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y, "a": a, "sham": true})

static func use(s: Weight, p: Weight.Player, a: int) -> void:
	p.uses -= 1
	p.trick_cd = s.rules.trick_wait
	p.sham = false
	p.cast_a = a
	s.events.append({"e": "trick", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y, "a": a})
	if loads(p.trick) and s.cores[p.id].state != Weight.HOME:      # ядро в замахе или в поле: особым станет ближайший бросок
		p.armed = ARMED
		return
	if p.core == p.id: s._cancel(p, "trick")
	p.grab = 0
	p.want = 0
	p.late = false
	if CAST.has(p.trick): p.casting = CAST[p.trick]
	else: _go(s, p)

## Есть ли по чему бежать току: своё ядро в поле и не под ногами.
static func wired(s: Weight, p: Weight.Player) -> bool:
	var c := s.cores[p.id]
	return c.by == p.id and c.state != Weight.HOME and c.state != Weight.HOLD and not s.near(p, c.x, c.y, ZAP_MIN)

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
		ZAP: _zap(s, p)
		MAGNET, TAR, CHARGE:
			var at := spot(s, p, a, p.cast_d)
			s.tricks.append({"k": p.trick, "by": p.id, "x": at.x, "y": at.y, "x0": p.x, "y0": p.y, "t": 0})
		HATCH:
			var at := spot(s, p, a, p.cast_d)
			var old := again(s, p)
			if old.is_empty(): s.tricks.append({"k": HATCH, "by": p.id, "x": at.x, "y": at.y, "x0": p.x, "y0": p.y, "cool": {}, "t": 0})
			elif at != Vector2i(old.x, old.y):
				old["x2"] = at.x
				old["y2"] = at.y
				old.t = 0
		VEIL:
			var x := p.x + Weight.co(a) * VEIL_AT / Weight.ONE
			var y := p.y + Weight.si(a) * VEIL_AT / Weight.ONE
			s.tricks.append({"k": VEIL, "by": p.id, "x": x, "y": y, "a": a, "seen": {}, "t": 0})
		MARK: s.tricks.append({"k": MARK, "by": p.id, "x": p.x, "y": p.y, "t": TOSS_T})
		CARRY:
			p.rush = RUSH_T
			p.load_ = -1
		KICK: _boot(s, p, a)
		ICE:
			var cells := _sheet(s, p, a)
			for i in cells: s.ice[i] = true
			s.changed += 1
			s.tricks.append({"k": ICE, "by": p.id, "cells": cells, "t": 0})
		BANK, TRIPLE, SWAP, FIRE, DRILL:                    # бросает сама, туда, куда смотрел курсор
			p.armed = ARMED
			if s.cores[p.id].state == Weight.HOME and p.core < 0:
				p.face = a
				s._hold(p, s.cores[p.id])
				p.aim = a
				s._throw(p, false)
	if p.trick != WALL and p.trick != ZAP and not loads(p.trick): s.events.append({"e": "trick_go", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y, "a": a})

static func miss(s: Weight, p: Weight.Player, kind := -1) -> void:
	if not p.alive: return
	if kind < 0: kind = p.trick
	p.open = maxi(p.open, LATE if kind in [HOOK, LINK, SWAP, ZAP, CARRY, KICK] else OPEN)
	s.events.append({"e": "trick_miss", "p": p.id, "kind": kind, "x": p.x, "y": p.y})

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
	if p.trick < 0 and p.snared == 0 and p.tug == 0 and p.burn == 0: return
	p.snared = maxi(0, p.snared - 1)
	if p.burn > 0:
		p.burn -= 1
		if p.burn == 0:
			s._sear(p, p.burner)
			if not p.alive: return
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
	if inp.size() > 7 and inp[7] > 0 and turn(p, int(inp[7]) >> 2 & 1):      # 1 - нажал, 2 - понарошку, и ещё 4, если это Q
		p.trick_t = int(s.rules.buffer)
		p.lie = int(inp[7]) & 3 == 2
	else: p.trick_t = maxi(0, p.trick_t - 1)
	var far: int = int(inp[8]) * 2000 if inp.size() > 8 and int(inp[8]) > 0 else 100000      # насколько далеко курсор
	if p.casting > 0:
		if int(inp[3]) >= 0 and p.casting > 4:        # до последнего мига можно довести
			p.cast_a = inp[3]
			p.cast_d = far
		p.casting -= 1
		if p.casting == 0:
			if p.sham: s.events.append({"e": "sham", "p": p.id, "kind": p.trick, "x": p.x, "y": p.y})
			else: _go(s, p)
			p.sham = false
	elif p.trick_t > 0:
		var to: int = inp[3] if int(inp[3]) >= 0 else p.face
		p.cast_d = far
		var old := again(s, p)
		if not old.is_empty():
			if p.trick_t == int(s.rules.buffer) and _second(s, p, old, to): p.trick_t = 0
		elif can(s, p):
			if p.lie and s.incoming(p, 40) < 0: sham(s, p, to)      # в тебя уже летит ядро - тут не до обмана, правая кнопка просто блок
			elif not p.lie: use(s, p, to)
			p.trick_t = 0

## Крюк несёт: сам не идёшь, ящики и стены по дороге держат. true - ход занят.
static func tugged(s: Weight, p: Weight.Player) -> bool:
	if p.borne > 0:                                # несут: сам не идёшь
		p.borne -= 1
		return true
	if p.rush > 0: return _charge(s, p)
	if p.tug <= 0: return false
	p.tug -= 1
	if p.tugger == p.id: return _climb(s, p)
	var q := s.players[p.tugger]
	var dx := q.x - p.x
	var dy := q.y - p.y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	if d < 13500 or not q.alive: p.tug = 0
	if d < 13500 and q.alive: p.open = maxi(p.open, YANKED)      # притащило: миг стоит как вкопанный
	var ox := p.x
	var oy := p.y
	if p.tug > 0: s._walk(p, dx * TUG_V / d, dy * TUG_V / d)
	p.vx = p.x - ox
	p.vy = p.y - oy
	if p.tug > 0 and absi(p.vx) + absi(p.vy) < 150: p.tug = 0         # упёрся
	return true

## Гарпун зацепился за стену: цепь несёт хозяина к ней. Ранить в пути можно.
static func _climb(s: Weight, p: Weight.Player) -> bool:
	var dx := p.tug_x - p.x
	var dy := p.tug_y - p.y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	var v := mini(TUG_V, d)
	var ox := p.x
	var oy := p.y
	s._walk(p, dx * v / d, dy * v / d)
	p.vx = p.x - ox
	p.vy = p.y - oy
	if d < 7500 or absi(p.vx) + absi(p.vy) < 150: p.tug = 0
	return true

## Захват: бежит вперёд, подхватывает первого и несёт перед собой, пока есть куда.
static func _charge(s: Weight, p: Weight.Player) -> bool:
	p.rush -= 1
	var dx := Weight.co(p.cast_a) * RUSH_V / Weight.ONE
	var dy := Weight.si(p.cast_a) * RUSH_V / Weight.ONE
	p.face = p.cast_a
	var nose := p if p.load_ < 0 else s.players[p.load_]
	if p.load_ >= 0 and (not nose.alive or nose.fall > 0 or nose.borne == 0):      # ушёл из рук
		p.rush = 0
		p.load_ = -1
		return true
	for n: int in [-1, 0, 1]:                      # простые ящики сносит
		var x := nose.x + dx * 5 - dy * 3 * n
		var y := nose.y + dy * 5 + dx * 3 * n
		if s.inside(x, y) and s.cells[s.cell(x, y)] == Weight.CRATE: s._break(s.cell(x, y), p.id)
	var ox := nose.x
	var oy := nose.y
	s._walk(nose, dx, dy)
	nose.vx = nose.x - ox
	nose.vy = nose.y - oy
	var gone := (nose.vx * dx + nose.vy * dy) / RUSH_V      # сколько прошёл туда, куда бежал
	if p.load_ >= 0:
		nose.borne = 3
		var hx := nose.x - Weight.co(p.cast_a) * 2 * Weight.PR / Weight.ONE - p.x
		var hy := nose.y - Weight.si(p.cast_a) * 2 * Weight.PR / Weight.ONE - p.y
		s._walk(p, clampi(hx, -RUSH_V * 2, RUSH_V * 2), clampi(hy, -RUSH_V * 2, RUSH_V * 2))
		p.vx = nose.vx
		p.vy = nose.vy
		if gone < RUSH_V / 2:                       # донёс до стены
			nose.borne = 0
			nose.shover = p.id
			nose.shoved = s.tick
			s.events.append({"e": "slam", "p": nose.id, "x": nose.x, "y": nose.y, "dx": signi(dx) if absi(dx) > absi(dy) else 0, "dy": signi(dy) if absi(dy) >= absi(dx) else 0, "v": 2400})
			if not s.rules.pin.is_empty(): s._pin(nose)
			p.recover = maxi(p.recover, 10)
			p.rush = 0
			p.load_ = -1
		elif p.rush == 0:
			nose.borne = 0
			nose.open = maxi(nose.open, JOLT)
			p.load_ = -1
		return true
	for n in s.PLAYERS:
		var q := s.players[s._nth(n)]
		if q.id == p.id or not q.alive or q.dash > 0 or q.safe > 0 or q.fall > 0 or not s.near(p, q.x, q.y, 2 * Weight.PR + 1800): continue
		if (q.x - p.x) * dx + (q.y - p.y) * dy < 0: continue
		p.rush = 0
		if q.mirror > 0 or q.grab > 0 and absi(Weight.turn(Weight.angle(p.x - q.x, p.y - q.y) - q.face)) <= int(s.rules.grab_cone):
			s.events.append({"e": "guard", "p": q.id, "q": p.id, "x": (p.x + q.x) / 2, "y": (p.y + q.y) / 2})
			if q.mirror == 0: s._strain(q, 1, p.id)
			miss(s, p)
			return true
		p.rush = CARRY_T
		p.load_ = q.id
		q.borne = 3
		q.grab = 0
		q.casting = 0
		q.hook = false
		q.pull = 0
		q.rush = 0
		q.kx = 0
		q.ky = 0
		q.shover = p.id
		q.shoved = s.tick
		if q.core == q.id: s._cancel(q, "trick")
		s.events.append({"e": "seized", "p": q.id, "by": p.id, "x": q.x, "y": q.y})
		return true
	if p.rush == 0 or gone < RUSH_V / 3:
		p.rush = 0
		miss(s, p)
	return true

## Пинок: ядро на полу летит, как лёгкий удар, хозяин до конца полёта над ним не властен.
static func _boot(s: Weight, p: Weight.Player, a: int) -> void:
	var c := lying(s, p)
	if c == null:
		miss(s, p)
		return
	c.by = p.id
	c.state = Weight.FLY
	c.trick = KICK
	c.power = 1
	c.cast = 1
	c.heat = 0
	c.ang = a
	c.left = KICK_FAR
	c.bounces = 0
	c.posts = 0
	c.broke = 0
	c.trait_ = -1
	c.watched = 0
	c.full = false
	c.scored = true
	c.counter = false
	c.hop = false
	c.big = false
	c.born = s.tick
	c.pace = FLY_[KICK]
	s._speed(c, c.pace)
	s.events.append({"e": "kicked", "p": p.id, "c": c.id, "x": c.x, "y": c.y, "a": a})

## Клетки ледяной дорожки.
static func _sheet(s: Weight, p: Weight.Player, a: int) -> Array[int]:
	var out: Array[int] = []
	for i in s.cells.size():
		var m := s.mid(i)
		if s.cells[i] != Weight.FREE or s.ice.has(i) or not s.inside(m.x, m.y): continue
		var along_ := ((m.x - p.x) * Weight.co(a) + (m.y - p.y) * Weight.si(a)) / Weight.ONE
		var side := ((m.y - p.y) * Weight.co(a) - (m.x - p.x) * Weight.si(a)) / Weight.ONE
		if along_ > 4000 and along_ < ICE_L and absi(side) < ICE_W: out.append(i)
	return out

## Вязнет ли боец в чужой смоле.
static func sticky(s: Weight, p: Weight.Player) -> bool:
	for q: Dictionary in s.tricks: if int(q.k) == TAR and int(q.by) != p.id and q.t > TOSS_T and s.near(p, q.x, q.y, TAR_R): return true
	return false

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
			ZAP: gone = _live(s, q)
			SLED: gone = _slide(s, q)
			FLAME: gone = _flame(s, q)
			MAGNET: gone = _pull(s, q)
			VEIL: gone = _hang(s, q)
			MARK: gone = q.t >= MARK_T + TOSS_T or not s.players[q.by].alive or s._blocked(q.x, q.y) or not s.inside(q.x, q.y)
			TAR: gone = _puddle(s, q)
			ICE: gone = q.t >= ICE_T
			CHARGE: gone = _clap(s, q)
			HATCH: gone = _hatch(s, q)
		if not gone: continue
		s.tricks.erase(q)
		if int(q.k) == WALL: _fold(s, q)
		elif int(q.k) == ICE:
			for i: int in q.cells: s.ice.erase(i)
			s.changed += 1
		elif int(q.k) in [MARK, MAGNET, VEIL, TAR, HATCH]: s.events.append({"e": "faded", "kind": q.k, "p": q.by, "x": q.x, "y": q.y})

static func _fold(s: Weight, q: Dictionary) -> void:
	for i: int in q.cells:
		if s.cells[i] == Weight.PILLAR and not s.boxes.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(i % s.W, i / s.W))): s.cells[i] = Weight.FREE
	s.changed += 1
	s.events.append({"e": "slab_off", "cells": q.cells})

## Стоит ли в клетке железная стена.
static func slab_at(s: Weight, i: int) -> bool:
	for q: Dictionary in s.tricks: if int(q.k) == WALL and q.cells.has(i): return true
	return false

## Магнит: понемногу тянет чужих и сворачивает к себе их лёгкие ядра.
static func _pull(s: Weight, q: Dictionary) -> bool:
	if q.t <= TOSS_T: return false
	for p in s.players:
		if not p.alive or p.id == q.by or p.dash > 0 or p.fall > 0 or p.borne > 0 or p.rush > 0 or not s.near(p, q.x, q.y, MAGNET_R): continue
		var dx: int = q.x - p.x
		var dy: int = q.y - p.y
		var d := Weight.root(dx * dx + dy * dy)
		if d > 7000: s._walk(p, dx * MAGNET_V / d, dy * MAGNET_V / d)
	for c in s.cores:
		if c.state != Weight.FLY or c.by == q.by or c.power > 1 or c.hang > 0: continue
		c.ang = _bend(q, c.x, c.y, c.ang)
	for o: Dictionary in s.tricks: if int(o.k) == TRIPLE and int(o.by) != int(q.by): o.a = _bend(q, o.x, o.y, o.a)
	return q.t >= MAGNET_T + TOSS_T

static func _bend(q: Dictionary, x: int, y: int, a: int) -> int:
	var dx: int = q.x - x
	var dy: int = q.y - y
	var d := dx * dx + dy * dy
	if d > MAGNET_R * MAGNET_R or d < 4000 * 4000: return a
	return (a + clampi(Weight.turn(Weight.angle(dx, dy) - a), -MAGNET_A, MAGNET_A)) & (Weight.N - 1)

## Завеса: чужое ядро зависает в ней один раз за бросок. Висящее не бьёт, хозяин может его отозвать.
static func _hang(s: Weight, q: Dictionary) -> bool:
	var wx: int = -Weight.si(q.a) * VEIL_W / Weight.ONE
	var wy: int = Weight.co(q.a) * VEIL_W / Weight.ONE
	for c in s.cores:
		if c.state != Weight.FLY or c.by == q.by or int(q.seen.get(c.id, -1)) == c.born or _gap(q.x - wx, q.y - wy, q.x + wx, q.y + wy, c.x, c.y) > 3600: continue
		q.seen[c.id] = c.born
		c.hang = HANG
		s.events.append({"e": "hung", "p": q.by, "q": c.by, "c": c.id, "x": c.x, "y": c.y})
	for o: Dictionary in s.tricks:
		if int(o.k) != TRIPLE or o.by == q.by or o.has("veiled") or _gap(q.x - wx, q.y - wy, q.x + wx, q.y + wy, o.x, o.y) > 3600: continue
		o["veiled"] = HANG
	return q.t >= VEIL_T

## Смола: сама не ранит, но от любого огня вспыхивает вся.
static func _puddle(s: Weight, q: Dictionary) -> bool:
	if q.t <= TOSS_T: return false
	var by := -1
	for o: Dictionary in s.tricks:
		if int(o.k) == FLAME and (o.x - q.x) * (o.x - q.x) + (o.y - q.y) * (o.y - q.y) < (TAR_R + FLAME_R) * (TAR_R + FLAME_R): by = o.by
	for c in s.cores:
		if c.state == Weight.FLY and c.trick == FIRE and (c.x - q.x) * (c.x - q.x) + (c.y - q.y) * (c.y - q.y) < TAR_R * TAR_R: by = c.by
	for p in s.players: if p.alive and p.burn > 0 and s.near(p, q.x, q.y, TAR_R): by = p.burner
	if by < 0: return q.t >= TAR_T + TOSS_T
	s.tricks.append({"k": FLAME, "by": by, "x": q.x, "y": q.y, "r": TAR_R, "seen": 0, "t": 0})
	s.events.append({"e": "flame", "p": by, "x": q.x, "y": q.y, "big": true})
	return true

## Заряд ждёт второго нажатия, а под конец хлопает сам. Кого донесло до стены, тот впечатался.
static func _clap(s: Weight, q: Dictionary) -> bool:
	if not s.players[q.by].alive: return true
	if not q.has("go") and q.t < CHARGE_T: return false
	var n := 0
	for p in s.players:
		if not p.alive or p.id == q.by or p.dash > 0 or p.fall > 0 or p.safe > 0 or not s.near(p, q.x, q.y, CHARGE_R): continue
		var dx: int = p.x - q.x
		var dy: int = p.y - q.y
		var d := maxi(1, Weight.root(dx * dx + dy * dy))
		var held := p.grab > 0
		var k := 3900 if not held else 1900
		p.kx = dx * k / d
		p.ky = dy * k / d
		p.pull = 0
		p.hook = false
		p.casting = 0
		p.shover = q.by
		p.shoved = s.tick
		var broke := p.core == p.id
		if broke: s._cancel(p, "shock")
		if not held and not s.rules.pin.is_empty(): p.hurled = 24
		p.open = maxi(p.open, JOLT)
		n += 1
		s.events.append({"e": "shoved", "p": p.id, "by": q.by, "x": p.x, "y": p.y, "broke": broke})
	s.events.append({"e": "clap", "p": q.by, "x": q.x, "y": q.y, "n": n})
	return true

## Люки: вошёл в один, вышел из другого. Бойцу между проходами надо отойти, ядро проходит один раз за бросок.
static func _hatch(s: Weight, q: Dictionary) -> bool:
	if s._blocked(q.x, q.y) or not s.inside(q.x, q.y): return true
	if not q.has("x2"): return q.t >= HATCH_WAIT or not s.players[q.by].alive
	if s._blocked(q.x2, q.y2) or not s.inside(q.x2, q.y2): return true
	if q.t <= TOSS_T: return false
	for p in s.players:
		if not p.alive or p.fall > 0 or p.tug > 0 or p.pull > 0 or p.borne > 0 or p.rush > 0 or int(q.cool.get(p.id, 0)) > s.tick: continue
		var to := _door(q, p.x, p.y, 4200)
		if to.x < 0: continue
		q.cool[p.id] = s.tick + 50
		s.events.append({"e": "hop", "p": p.id, "x": p.x, "y": p.y, "x2": to.x, "y2": to.y})
		_move(s, p, to.x, to.y)
	for c in s.cores:
		if c.state != Weight.FLY or c.hop or c.hang > 0: continue
		var to := _door(q, c.x, c.y, HATCH_R)
		if to.x < 0: continue
		s.events.append({"e": "hop", "p": -1, "c": c.id, "x": c.x, "y": c.y, "x2": to.x, "y2": to.y})
		c.hop = true
		c.watched = 0
		c.x = to.x
		c.y = to.y
	for o: Dictionary in s.tricks:
		if int(o.k) != TRIPLE or o.has("hop"): continue
		var to := _door(q, o.x, o.y, HATCH_R)
		if to.x < 0: continue
		o["hop"] = true
		o.x = to.x
		o.y = to.y
	return q.t >= HATCH_T

static func _door(q: Dictionary, x: int, y: int, r_: int) -> Vector2i:
	if (q.x - x) * (q.x - x) + (q.y - y) * (q.y - y) < r_ * r_: return Vector2i(q.x2, q.y2)
	if (q.x2 - x) * (q.x2 - x) + (q.y2 - y) * (q.y2 - y) < r_ * r_: return Vector2i(q.x, q.y)
	return Vector2i(-1, -1)

## Дорожка броска доходит до люка: где войдёт, откуда выйдет, под каким углом и сколько ещё лететь. Пустой словарь - люка на пути нет.
static func through(s: Weight, pts: PackedVector2Array, length: int) -> Dictionary:
	var gone := 0.0
	for n in pts.size() - 1:
		var u := pts[n]
		var v := pts[n + 1]
		var near_ := INF
		var out := {}
		for q: Dictionary in s.tricks:
			if int(q.k) != HATCH or not q.has("x2"): continue
			for side: Array in [[Vector2(q.x, q.y), Vector2i(q.x2, q.y2)], [Vector2(q.x2, q.y2), Vector2i(q.x, q.y)]]:
				var m := Geometry2D.get_closest_point_to_segment(side[0], u, v)
				if m.distance_to(side[0]) > HATCH_R - 300: continue
				var at := u.distance_to(m)
				if at >= near_: continue
				near_ = at
				out = {"at": m, "to": side[1], "a": Weight.angle(int(v.x - u.x), int(v.y - u.y)), "left": length - int(gone + at), "gone": int(gone + at)}
		if not out.is_empty(): return out
		gone += u.distance_to(v)
	return {}

## Крюк и связка в полёте.
static func _dart(s: Weight, q: Dictionary) -> bool:
	var own := s.players[q.by]
	if not own.alive: return true
	var v := mini(Weight.per(DART[int(q.k)]), int(q.left))
	var dx := Weight.co(q.a) * v / Weight.ONE
	var dy := Weight.si(q.a) * v / Weight.ONE
	var h := s.cast(q.x, q.y, dx, dy)
	if h.x <= Weight.T1 and h.z >= 0 and s.cells[h.z] == Weight.CRATE:      # простой ящик крюку не помеха
		s._break(h.z, q.by)
		h = s.cast(q.x, q.y, dx, dy)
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
	if wall and int(q.k) == HOOK:                  # зацепился: несёт к стене хозяина
		own.tug = TUG
		own.tugger = own.id
		own.tug_x = q.x
		own.tug_y = q.y
		if own.core == own.id: s._cancel(own, "trick")
		s.events.append({"e": "grapple", "p": own.id, "x": q.x, "y": q.y, "x0": own.x, "y0": own.y})
		return true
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
	if int(q.get("veiled", 0)) > 0:                # висит в завесе
		q.veiled -= 1
		return false
	var v := mini(Weight.per(FLY_[TRIPLE]), int(q.left))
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
		elif not s.rules.pin.is_empty() and p.safe == 0: p.hurled = 24      # у стены впечатается
		p.kx = dx * k / d
		p.ky = dy * k / d
		p.pull = 0
		p.hook = false
		p.casting = 0
		p.shover = q.by
		p.shoved = s.tick
		var broke := p.core == p.id
		if broke: s._cancel(p, "shock")
		if p.grab > 0: s._lower(p)
		if p.bare == 0: s._strain(p, 1, q.by)
		p.open = maxi(p.open, JOLT)
		s.events.append({"e": "shoved", "p": p.id, "by": q.by, "x": p.x, "y": p.y, "broke": broke})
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
		if c.hits() and c.by != q.by and (c.x - q.x) * (c.x - q.x) + (c.y - q.y) * (c.y - q.y) < (Weight.CR + Weight.PR) * (Weight.CR + Weight.PR):
			hit = c.by
			if c.state == Weight.FLY:                  # купился: ядро застряло в жести
				c.scored = true
				s._land(c, FOOLED)
			break
	if s.giant != null and s.giant.alive() and (s.giant.x - q.x) * (s.giant.x - q.x) + (s.giant.y - q.y) * (s.giant.y - q.y) < Giant.BODY * Giant.BODY: hit = q.by
	if hit < 0 and q.t < DECOY_T and s.players[q.by].alive: return false
	s.events.append({"e": "decoy_off", "p": q.by, "by": hit, "x": q.x, "y": q.y})
	return true

# ---------- ядра ----------
static func _flash(s: Weight, p: Weight.Player, from: int, power: int) -> void:
	p.mirror = 0
	p.safe = maxi(p.safe, 10)
	s.events.append({"e": "mirror", "p": p.id, "q": from, "x": p.x, "y": p.y, "power": power})

## Зеркало: ядро летит обратно в того, кто бросил. Нажал в последний миг - сильное возвращается сильным (и смертельное тоже), раньше - лёгким.
static func reflect(s: Weight, p: Weight.Player, c: Weight.Core) -> void:
	var to := s.players[c.by]
	var last := p.mirror > MIRROR_T - MIRROR_LAST
	_flash(s, p, c.by, c.power)
	c.by = p.id
	c.state = Weight.FLY
	c.power = clampi(c.power, 1, 2 if last else 1)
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
	c.pace = int(s.rules.fly[c.power - 1]) * 3 / 5
	s._speed(c, c.pace * s.heft(c) / 100)      # назад заметно медленнее: у бросившего есть время закрыться или уйти рывком. На четырёх пятых попадало всегда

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
	p.open = maxi(p.open, SWAPPED)
	for q: Weight.Player in [a, p]:
		q.ix = 0
		q.iy = 0
		if q.core >= 0:
			s.cores[q.core].x = q.x
			s.cores[q.core].y = q.y

## Поджёг: кто уже горит, загорается заново, а не вдвое.
static func ignite(s: Weight, from: int, p: Weight.Player) -> void:
	if not p.alive or p.fall > 0: return
	p.burn = BURN_T
	p.burner = from
	s.events.append({"e": "ignite", "p": p.id, "by": from, "x": p.x, "y": p.y})

## Огненный шар никого не нашёл: пол горит там, где он упал.
static func scorch(s: Weight, c: Weight.Core) -> void:
	s.tricks.append({"k": FLAME, "by": c.by, "x": c.x, "y": c.y, "seen": 0, "t": 0})
	s.events.append({"e": "flame", "p": c.by, "x": c.x, "y": c.y})

static func _flame(s: Weight, q: Dictionary) -> bool:
	if q.t >= FLAME_T or not s.inside(q.x, q.y): return true
	for p in s.players:
		if not p.alive or p.id == q.by or p.dash > 0 or p.safe > 0 or p.fall > 0 or int(q.seen) & (1 << p.id) or not s.near(p, q.x, q.y, int(q.get("r", FLAME_R))): continue
		q.seen = int(q.seen) | 1 << p.id
		ignite(s, q.by, p)
	return false

# ---------- ящик-снаряд ----------
const SLED_R := 4600

## Какой ящик стоит вплотную перед бойцом и куда поедет: [клетка, направление] или [].
static func sled(s: Weight, p: Weight.Player, a: int) -> Array:
	if s.rules.sled.is_empty(): return []
	var n := ((a + Weight.N / 8) & (Weight.N - 1)) / (Weight.N / 4)
	var d: Vector2i = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)][n]
	var x := p.x + d.x * 10500
	var y := p.y + d.y * 10500
	if not s.inside(x, y): return []
	var i := s.cell(x, y)
	return [i, n] if s.cells[i] == Weight.CRATE else []

static func shove(s: Weight, p: Weight.Player) -> bool:
	var what := sled(s, p, p.face)
	if what.is_empty(): return false
	var i: int = what[0]
	var m := s.mid(i)
	var q := {"k": SLED, "by": p.id, "x": m.x, "y": m.y, "a": int(what[1]) * Weight.N / 4, "left": int(s.rules.sled[1]), "loot": s.loot.get(i, -1), "look": i, "t": 0}
	s.loot.erase(i)
	s._clear(i)
	s.tricks.append(q)
	s.events.append({"e": "sled", "p": p.id, "x": m.x, "y": m.y, "a": q.a})
	return true

static func _splinter(s: Weight, q: Dictionary) -> bool:
	s.events.append({"e": "break", "p": q.by, "x": q.x, "y": q.y, "loot": q.loot, "iron": false})
	if int(q.loot) >= 0: s.items.append({"x": q.x, "y": q.y, "kind": q.loot, "t": 0})
	return true

## Скользит по полу до первой преграды. Бойца сбивает с места и сбивает ему замах, урона нет. Поднятый щит держит, рывок проходит насквозь.
static func _slide(s: Weight, q: Dictionary) -> bool:
	var v := mini(int(s.rules.sled[0]), int(q.left))
	var dx := signi(Weight.co(q.a)) * v
	var dy := signi(Weight.si(q.a)) * v
	var x: int = q.x + dx
	var y: int = q.y + dy
	var nose := s.cell(x + signi(dx) * SLED_R, y + signi(dy) * SLED_R)
	if not s.inside(x + signi(dx) * SLED_R, y + signi(dy) * SLED_R) or s.cells[nose] != Weight.FREE and s.cells[nose] != Weight.HOLE:
		if s.cells[nose] == Weight.BOILER: s._light(nose, s.rules.fuse, q.by)
		return _splinter(s, q)
	q.x = x
	q.y = y
	q.left -= v
	if not q.has("hot"):                           # проехал через огонь: горит и подожжёт того, в кого въедет
		for o: Dictionary in s.tricks:
			if int(o.k) == FLAME and (o.x - x) * (o.x - x) + (o.y - y) * (o.y - y) < int(o.get("r", FLAME_R)) * int(o.get("r", FLAME_R)): q["hot"] = true
	for c in s.cores:                              # ядро разбивает его на ходу
		if not c.hits() or c.by == q.by or (c.x - x) * (c.x - x) + (c.y - y) * (c.y - y) > (SLED_R + Weight.CR) * (SLED_R + Weight.CR): continue
		if c.state == Weight.FLY:
			c.scored = true
			c.power -= 1
			if c.power <= 0: s._rest(c)
		return _splinter(s, q)
	for n in s.PLAYERS:
		var p := s.players[s._nth(n)]
		if not p.alive or p.id == q.by or p.dash > 0 or p.safe > 0 or p.fall > 0 or not s.near(p, x, y, SLED_R + Weight.PR): continue
		if p.grab > 0 and absi(Weight.turn(Weight.angle(x - p.x, y - p.y) - p.face)) <= int(s.rules.grab_cone):
			s.events.append({"e": "guard", "p": p.id, "q": q.by, "x": x, "y": y})
			s._strain(p, 1, q.by)
			return _splinter(s, q)
		p.kx = signi(dx) * 2100
		p.ky = signi(dy) * 2100
		p.pull = 0
		p.hook = false
		p.casting = 0
		p.shover = q.by
		p.shoved = s.tick
		var broke := p.core == p.id
		if broke: s._cancel(p, "bash")
		p.open = maxi(p.open, int(s.rules.sled[2]))
		s.players[q.by].sleds += 1
		s.events.append({"e": "bashed", "p": p.id, "by": q.by, "x": p.x, "y": p.y, "broke": broke, "sled": true})
		if q.has("hot"): ignite(s, q.by, p)
		return _splinter(s, q)
	if s.giant != null and s.giant.alive() and (s.giant.x - x) * (s.giant.x - x) + (s.giant.y - y) * (s.giant.y - y) < Giant.BODY * Giant.BODY: return _splinter(s, q)
	return _splinter(s, q) if q.left <= 0 else false

## Разряд: по цепи от хозяина к ядру побежал ток.
static func _zap(s: Weight, p: Weight.Player) -> void:
	var on := wired(s, p)
	var c := s.cores[p.id]
	s.events.append({"e": "zap", "p": p.id, "x": p.x, "y": p.y, "x2": c.x, "y2": c.y, "on": on})
	if on: s.tricks.append({"k": ZAP, "by": p.id, "seen": 0, "n": 0, "t": 0})
	else: miss(s, p)

## Ток на цепи. Каждого бьёт один раз, щит не помогает, рывок проходит насквозь, котлы на пути загораются.
static func _live(s: Weight, q: Dictionary) -> bool:
	var p := s.players[q.by]
	var c := s.cores[p.id]
	if not p.alive: return true
	if c.state == Weight.LIE: c.t = maxi(c.t, 2)      # под током цепь ядро не тянет
	var out: bool = q.t > ZAP_T or c.by != p.id or c.state == Weight.HOME or c.state == Weight.HOLD
	if out:
		if q.n == 0: miss(s, p)
		return true
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	for i: int in along(s, p):
		if int(q.seen) & (1 << i): continue
		q.seen = int(q.seen) | 1 << i
		q.n += 1
		var o := s.players[i]
		var side := 1 if dx * (o.y - p.y) - dy * (o.x - p.x) >= 0 else -1
		o.open = maxi(o.open, JOLT)
		s.events.append({"e": "jolt", "p": i, "by": p.id, "x": o.x, "y": o.y, "n": q.n})
		s._hit(o, p.id, 1, "zap", -dy * 1000 / d * side, dx * 1000 / d * side, o.x, o.y, 0, 0, 1)
	for n in range(1, d / 5000):
		var i := s.cell(p.x + dx * n / (d / 5000), p.y + dy * n / (d / 5000))
		if s.cells[i] == Weight.BOILER and not s.lit.has(i):
			s._light(i, s.rules.fuse, p.id)
			q.n += 1
	var g := s.giant
	if g != null and g.alive() and not int(q.seen) & Weight.GIANT and _gap(p.x, p.y, c.x, c.y, g.x, g.y) < ZAP_R + Giant.BODY - Weight.PR:
		q.seen = int(q.seen) | Weight.GIANT
		q.n += 1
		g.hurt(s, p.id, 1, g.x, g.y)
	return false

## Кто стоит на цепи прямо сейчас.
static func along(s: Weight, p: Weight.Player) -> Array:
	var c := s.cores[p.id]
	var out := []
	for q in s.players:
		if q.id != p.id and q.alive and q.fall == 0 and q.dash == 0 and q.safe == 0 and _gap(p.x, p.y, c.x, c.y, q.x, q.y) < ZAP_R: out.append(q.id)
	return out

## Расстояние от точки до отрезка.
static func _gap(ax: int, ay: int, bx: int, by_: int, x: int, y: int) -> int:
	var dx := bx - ax
	var dy := by_ - ay
	var l := maxi(1, dx * dx + dy * dy)
	var k := clampi((x - ax) * dx + (y - ay) * dy, 0, l)
	var ex := x - ax - dx * k / l
	var ey := y - ay - dy * k / l
	return Weight.root(ex * ex + ey * ey)

## Что случится, если нажать сейчас: полосы, круг, клетки и кого заденет. Для прицела на клавише F.
static func plan(s: Weight, p: Weight.Player, a: int, dist := 100000) -> Dictionary:
	var out := {"lanes": [], "ring": 0, "cells": [], "hit": [], "wide": Weight.CR + Weight.PR, "ok": can(s, p) or not again(s, p).is_empty()}
	match p.trick:
		BANK, SWAP, FIRE, TRIPLE, DRILL:
			for q: int in [0, -1, 1] if p.trick == TRIPLE else [0]:
				out.lanes.append(s.path(p.x, p.y, (a + q * FAN) & (Weight.N - 1), 1, reach(s, p, p.trick), 0, 0, Weight.BANKER if p.trick == BANK else Weight.DRILLER if p.trick == DRILL else -1).pts)
		HOOK, LINK:
			var x: int = Weight.co(a) * REACH[p.trick] / Weight.ONE
			var y: int = Weight.si(a) * REACH[p.trick] / Weight.ONE
			var skip := {}
			var h := s.cast(p.x, p.y, x, y)
			while h.x <= Weight.T1 and h.z >= 0 and s.cells[h.z] == Weight.CRATE and skip.size() < 12:
				skip[h.z] = true
				h = s.cast(p.x, p.y, x, y, skip)
			var k := mini(Weight.T1, h.x)
			out["wall"] = h.x <= Weight.T1
			out.lanes.append(PackedVector2Array([Vector2(p.x, p.y), Vector2(p.x + x * k / Weight.T1, p.y + y * k / Weight.T1)]))
			out.wide = Weight.PR + DART_R
		WALL: out.cells = _slab(s, p, a)
		PULSE: out.ring = PULSE_R
		SNARE: out.ring = SNARE_R
		MAGNET, TAR, CHARGE, HATCH:
			var at := spot(s, p, a, dist)
			out["at"] = at
			out.ring = {MAGNET: MAGNET_R, TAR: TAR_R, CHARGE: CHARGE_R, HATCH: HATCH_R}[p.trick]
			if p.trick != HATCH: for q in s.players: if q.id != p.id and q.alive and s.near(q, at.x, at.y, out.ring): out.hit.append(q.id)
		VEIL:
			var x := p.x + Weight.co(a) * VEIL_AT / Weight.ONE
			var y := p.y + Weight.si(a) * VEIL_AT / Weight.ONE
			var w := Vector2(-Weight.si(a), Weight.co(a)) * VEIL_W / Weight.ONE
			out["bar"] = PackedVector2Array([Vector2(x, y) - w, Vector2(x, y) + w])
		ICE: out.cells = _sheet(s, p, a)
		CARRY:
			out.lanes.append(PackedVector2Array([Vector2(p.x, p.y), Vector2(p.x, p.y) + Vector2(Weight.co(a), Weight.si(a)) * RUSH_T * RUSH_V / Weight.ONE]))
			out.wide = 2 * Weight.PR + 1800
		KICK:
			var c := lying(s, p)
			if c != null: out.lanes.append(s.path(c.x, c.y, a, 1, KICK_FAR).pts)
		DECOY: out.lanes.append(PackedVector2Array([Vector2(p.x, p.y), Vector2(p.x + Weight.co(a) * 4 * U / Weight.ONE, p.y + Weight.si(a) * 4 * U / Weight.ONE)]))
		ZAP:
			var c := s.cores[p.id]
			if wired(s, p):
				out.lanes.append(PackedVector2Array([Vector2(p.x, p.y), Vector2(c.x, c.y)]))
				out.hit = along(s, p)
	if p.trick == PULSE:
		for q in s.players: if q.id != p.id and q.alive and s.near(p, q.x, q.y, PULSE_R + Weight.PR): out.hit.append(q.id)
	elif p.trick != DECOY and p.trick != ZAP and out.hit.is_empty():
		for pts: PackedVector2Array in out.lanes:
			var end := false
			for n in pts.size() - 1:
				var first := -1
				var far := 1 << 60
				for q in s.players:                       # первый на пути: дальше ядро не полетит
					if q.id == p.id or not q.alive or q.fall > 0 or _gap(int(pts[n].x), int(pts[n].y), int(pts[n + 1].x), int(pts[n + 1].y), q.x, q.y) >= int(out.wide): continue
					var d := int(pts[n].distance_to(Vector2(q.x, q.y)))
					if d < far:
						far = d
						first = q.id
				if first >= 0:
					if not out.hit.has(first): out.hit.append(first)
					end = true
				if end: break
	return out
