class_name Descent
extends RefCounted
## Кампания, спуск в Котельную: зал за залом, в последнем босс. Каждый зал - отдельный бой (Weight), здоровье несёшь с собой.
## Враги дерутся по тем же правилам, что и игрок: то же ядро, тот же щит, так же открываются. Поэтому каждый учит одному приёму,
## а Литейщик спрашивает всё сразу: броня держит, пока он не открыт (поверил обману, промахнулся, сбит в замахе, потерял щит).
## Только целые числа, случай берётся у боя.

enum { STOKER, GATE, SMITH, FOUNDER }
const U := Weight.U
const N := Weight.N
## look - строка Heroes.WHO, pace - скорость в сотых от моей, near - на каком расстоянии держится, blows - чем бьёт (сила: вес).
const KIND := [
	{"name": "Кочегар", "look": 9, "hp": 1, "wide": 0, "pace": 52, "near": 33000, "blows": [5, 4, 0], "cool": [80, 150], "guard": 0},
	{"name": "Заслонка", "look": 10, "hp": 2, "wide": 300, "pace": 46, "near": 25000, "blows": [3, 2, 0], "cool": [110, 180], "guard": 92},
	{"name": "Молотобоец", "look": 11, "hp": 2, "wide": 300, "pace": 42, "near": 28000, "blows": [0, 1, 4], "cool": [100, 160], "guard": 0},
	{"name": "Литейщик", "look": 8, "hp": 10, "wide": 2200, "pace": 50, "near": 30000, "blows": [1, 5, 0], "cool": [90, 145], "guard": 70},
]
## foes - кто стоит сразу, late - кто выйдет следом, map - площадка арены.
const ROOMS := [
	{"name": "Угольный двор", "say": "Кочегары слабы, но их много. Не давай окружить", "map": 0, "foes": [STOKER, STOKER, STOKER], "late": [STOKER, STOKER]},
	{"name": "Печные заслонки", "say": "Закрываются на каждый замах. Обмани: ЛКМ, потом ПКМ", "map": 1, "foes": [GATE, GATE], "late": [STOKER, GATE]},
	{"name": "Кузнечный ряд", "say": "Молотобоец копит смертельный. Сбей лёгким или уйди рывком", "map": 2, "foes": [SMITH, STOKER, SMITH], "late": [STOKER]},
	{"name": "Литейщик", "say": "Броня держит всё. Бей, когда вокруг него жёлтые клинья", "map": 1, "foes": [FOUNDER], "late": []},
]
const PLANT := [[0, 9, 0], [1, 8, 11]]      # печь у верхнего борта, паровая машина у нижнего; то же в art/weight/look/bake.py (CAMP)
const SHARE := 1               # и столько отдаёт Литейщик на каждом переломе
const HEAL := 2                # столько делений возвращается перед следующим залом
const POOL_R := 11500          # лужа расплава
const POOL_WARN := 90          # сколько видно, куда выльется
const POOL_LIFE := 260
const SPOTS := [Vector2i(15, 6), Vector2i(17, 2), Vector2i(17, 10), Vector2i(18, 6), Vector2i(13, 2), Vector2i(13, 10), Vector2i(19, 8)]

var room := 0
var late := []
var wait := 0                  # до выхода следующего
var done := false
var boss := -1                 # место босса, -1 - в зале его нет
var phase := 1
var rang := -99                # когда броня в последний раз звякнула от пара
var calm := 0                  # смена фазы: столько тиков он неуязвим и не бьёт
var pools := []                # расплав: {x, y, t}, t меньше нуля - ещё только метится
var pour := 420
var minds := {}
var field := PackedInt32Array()

static func rules(n: int, seed_: int) -> Dictionary:
	return {"desktop": true, "big": 1, "descent": n + 1, "seed": seed_, "arena": 1, "map": ROOMS[n].map, "duel": false, "items": false, "forge": false, "fill": 38,      # просторно: бой, а не разбор ящиков
	
		"chest": 0, "supply": [999999, 999999], "press": [99999, 99999, 99999, 99999], "limit": 99999, "giant": [], "omens": [], "plates": [], "trick_uses": 2, "last": {}}

## Все, кто появится в зале за бой: к хозяину позже выходят кочегары.
static func cast_(n: int) -> Array:
	var out := []
	for k: int in ROOMS[n].foes + ROOMS[n].late + ([STOKER] if n == ROOMS.size() - 1 else []): if not out.has(k): out.append(k)
	return out

func _init(s: Weight = null) -> void:
	if s == null: return
	room = int(s.rules.descent) - 1
	late = ROOMS[room].late.duplicate()
	for p in s.players:
		p.alive = p.id == 0
		if p.id > 0: p.hp = 0
	if room == ROOMS.size() - 1:                    # перед боссом пол чистый: прятаться не за чем, и ему тоже
		for i in s.cells.size(): if s.cells[i] in [Weight.CRATE, Weight.IRON]: _free(s, i)
	for q: Array in PLANT: s.stand(q.duplicate())
	var me := s.players[0]
	me.hp = clampi(int(s.rules.get("carry", s.rules.hp)), 1, s.rules.hp)
	_stand(s, me, Vector2i(3, 6))
	me.face = 0
	for n in ROOMS[room].foes.size(): _enter(s, n + 1, ROOMS[room].foes[n], SPOTS[n])

func _free(s: Weight, i: int) -> void:
	s.cells[i] = Weight.FREE
	s.loot.erase(i)

## Ставит на клетку: ящики под ногами и вокруг убраны, занятую колонной обходит.
func _stand(s: Weight, p: Weight.Player, v: Vector2i) -> void:
	for dx: int in [0, -1, 1, -2, 2]:
		var q := v + Vector2i(dx, 0)
		var at := s.cells[q.y * s.W + q.x]
		if at != Weight.FREE and at != Weight.CRATE and at != Weight.IRON or s.grates.has(q.y * s.W + q.x): continue
		v = q
		break
	for y in range(v.y - 1, v.y + 2): for x in range(v.x - 1, v.x + 2):
		var i := y * s.W + x
		if x >= 0 and y >= 0 and x < s.W and y < s.H and s.cells[i] in [Weight.CRATE, Weight.IRON]: _free(s, i)
	p.x = v.x * U + U / 2
	p.y = v.y * U + U / 2
	var c := s.cores[p.id]
	c.x = p.x
	c.y = p.y

func _enter(s: Weight, i: int, kind: int, at: Vector2i) -> void:
	var p := Weight.Player.new()
	p.id = i
	p.mob = kind
	p.hp = KIND[kind].hp
	p.full = p.hp
	p.wide = KIND[kind].wide
	p.armor = kind == FOUNDER
	p.face = N / 2
	s.players[i] = p
	var c := Weight.Core.new()
	c.id = i
	c.by = i
	s.cores[i] = c
	_stand(s, p, at)
	minds[i] = {"act": "", "t": 0, "cool": 70 + 45 * i, "need": 0, "aim": p.face, "seen": -1, "lift": false, "still": 0, "side": 1 if i % 2 else -1}
	if kind == FOUNDER: boss = i

func alive(s: Weight) -> int: return s.players.filter(func(p: Weight.Player) -> bool: return p.id > 0 and p.alive).size()
func left(s: Weight) -> int: return alive(s) + late.size()
func final_() -> bool: return room == ROOMS.size() - 1

func step(s: Weight) -> void:
	calm = maxi(0, calm - 1)
	wait = maxi(0, wait - 1)
	if s.tick % 12 == 1: _map(s)
	if boss > 0 and not s.players[boss].alive: late.clear()
	if not late.is_empty() and wait == 0 and s.tick > 120 and alive(s) < (2 if final_() else ROOMS[room].foes.size()):      # хозяину помогает один за раз
		for i in range(1, s.PLAYERS):
			var p := s.players[i]
			if i == boss or p.alive or p.wreck > 0 or s.cores[i].hits(): continue
			var spot: Vector2i = SPOTS[0]                 # выходит там, где до тебя дальше
			for v: Vector2i in SPOTS: if absi(v.x * U - s.players[0].x) + absi(v.y * U - s.players[0].y) > absi(spot.x * U - s.players[0].x) + absi(spot.y * U - s.players[0].y): spot = v
			_enter(s, i, late.pop_front(), spot)
			s.events.append({"e": "rise", "p": i, "x": s.players[i].x, "y": s.players[i].y})
			wait = 90
			break
	if boss > 0: _founder(s)
	_pools(s)
	if s.players[0].alive and left(s) == 0: done = true

## Босс меняется дважды: на двух третях здоровья льёт расплав, на последней трети копит смертельный, зовёт кочегаров и рушит край.
func _founder(s: Weight) -> void:
	var p := s.players[boss]
	if not p.alive:
		pools.clear()
		late.clear()
		for q in s.players: if q.id > 0 and q.alive:        # с хозяином гаснут и подручные
			q.hp = 0
			s._fell(q, 0)
		return
	var now := 3 if p.hp * 3 <= p.full else 2 if p.hp * 3 <= p.full * 2 else 1
	if now > phase:
		phase = now
		calm = 110
		minds[boss].act = ""
		minds[boss].cool = 130
		var q := s.players[0]
		var dx := q.x - p.x
		var dy := q.y - p.y
		var d := maxi(1, Weight.root(dx * dx + dy * dy))
		if d < 45000:                                       # отбрасывает, но не ранит
			q.kx = dx * Weight.per(1500) / d
			q.ky = dy * Weight.per(1500) / d
		s.events.append({"e": "boss_phase", "n": phase, "x": p.x, "y": p.y})
		if q.alive and q.hp < s.rules.hp:                   # треснула броня - часть его веса твоя, как за выбитого
			q.hp = mini(s.rules.hp, q.hp + SHARE)
			s.events.append({"e": "mended", "p": 0, "n": SHARE, "x": q.x, "y": q.y})
		if phase == 3:
			late = [STOKER, STOKER]
			wait = 120
			s.rules.press = [s.tick / Weight.TPS + 5, 99999, 99999, 99999]
	if phase < 2 or calm > 0: return
	pour -= 1
	if pour > 0: return
	pour = 480 if phase == 2 else 380
	var me := s.players[0]
	for n in 3:
		var a := s.roll(N)
		var far := 0 if n == 0 else 19000 + s.roll(9000)
		pools.append({"x": clampi(me.x + Weight.co(a) * far / Weight.ONE, s.x0 + U, s.x1 - U), "y": clampi(me.y + Weight.si(a) * far / Weight.ONE, s.y0 + U, s.y1 - U), "t": -POOL_WARN})
	s.events.append({"e": "pour", "x": p.x, "y": p.y})

func _pools(s: Weight) -> void:
	var p := s.players[0]
	for q: Dictionary in pools:
		q.t += 1
		if q.t == 0: s.events.append({"e": "poured", "x": q.x, "y": q.y})
		if q.t >= 0 and p.alive and p.safe == 0 and p.dash == 0 and p.fall == 0 and s.near(p, q.x, q.y, POOL_R - 1500): s._hit(p, boss, 1, "burn", 0, 0, p.x, p.y)
	pools = pools.filter(func(q: Dictionary) -> bool: return q.t < POOL_LIFE)

## Удар не прошёл: свой своего не бьёт, броню берёт только открытую. Попал в замах - сбил и открыл, броня тут ни при чём.
func soak(s: Weight, p: Weight.Player, by: int, how: String) -> bool:
	if p.id == 0: return false
	if by > 0: return true
	var c := s.cores[p.id]
	var winding := p.core == p.id and c.state == Weight.HOLD and c.wound >= 8 and how in ["fly", "back"]
	if p.id == boss and calm > 0 or p.armor and not s.exposed(p):
		if how in ["steam", "burn"]:                    # пар бьёт каждый тик: звякнет раз и не закроет его от твоего ядра
			if s.tick - rang > 40: s.events.append({"e": "clank", "p": p.id, "by": by, "how": how, "x": p.x, "y": p.y})
			rang = s.tick
			return true
		p.safe = 14
		if winding and calm == 0:
			p.core = -1
			p.aim = -1
			c.state = Weight.HOME
			c.heat = 0
			p.gap = 80
			minds[p.id].act = ""
			s.events.append({"e": "broke", "p": p.id, "x": p.x, "y": p.y})
		else: s.events.append({"e": "clank", "p": p.id, "by": by, "how": how, "x": p.x, "y": p.y})
		return true
	return false

## Подручного сбили в замахе: он на миг открыт. Босс после попадания тоже собирается с мыслями.
func struck(p: Weight.Player, was: bool) -> void:
	if p.id == 0 or not p.alive or not minds.has(p.id): return
	minds[p.id].act = ""
	minds[p.id].cool = maxi(minds[p.id].cool, 50)
	if was: p.gap = 60

## Сколько клеток до игрока из каждой: по этой карте и идут, в стены не упираются.
func _map(s: Weight) -> void:
	field.resize(s.cells.size())
	field.fill(9999)
	var at := s.cell(s.players[0].x, s.players[0].y)
	field[at] = 0
	var line := [at]
	while not line.is_empty():
		var i: int = line.pop_front()
		for d: Vector2i in Weight.DIRS:
			var v := Vector2i(i % s.W + d.x, i / s.W + d.y)
			if v.x < 0 or v.y < 0 or v.x >= s.W or v.y >= s.H: continue
			var k := v.y * s.W + v.x
			var step_ := 1 if s.cells[k] == Weight.FREE else 7 if s.cells[k] == Weight.CRATE or s.cells[k] == Weight.IRON else 999      # сквозь ящик тоже можно: проломит
			if step_ > 9 or field[k] <= field[i] + step_ or not s.inside(v.x * U + U / 2, v.y * U + U / 2): continue
			field[k] = field[i] + step_
			line.append(k)

func _sees(s: Weight, p: Weight.Player, q: Weight.Player) -> bool:
	var n := maxi(1, maxi(absi(q.x - p.x), absi(q.y - p.y)) / 2500)
	for k in range(1, n):
		if s.cells[s.cell(p.x + (q.x - p.x) * k / n, p.y + (q.y - p.y) * k / n)] != Weight.FREE: return false
	return true

func _winding(s: Weight) -> int:
	var n := 0
	for i: int in minds: if s.players[i].alive and minds[i].act == "wind": n += 1
	return n

## Что нажимает враг в этот тик.
func foe(s: Weight, i: int) -> Array:
	var out := Weight.NONE.duplicate()
	var p := s.players[i]
	var q := s.players[0]
	if not p.alive or not minds.has(i) or not q.alive: return out
	var m: Dictionary = minds[i]
	var how: Dictionary = KIND[p.mob]
	var c := s.cores[i]
	var dx := q.x - p.x
	var dy := q.y - p.y
	var d := maxi(1, Weight.root(dx * dx + dy * dy))
	var to := Weight.angle(dx, dy)
	m.cool = maxi(0, m.cool - 1)
	m.t += 1
	if calm > 0 and i == boss: return out
	var sees := _sees(s, p, q)
	# закрывается на мой замах: один раз на каждый
	var mine := s.cores[0]
	var threat := q.core >= 0 and s.cores[q.core].state == Weight.HOLD
	if threat and int(how.guard) > 0 and m.act != "guard" and p.open == 0 and p.gap == 0 and p.bare == 0 and sees and d < 62000:
		var since := s.tick - s.cores[q.core].wound
		if s.cores[q.core].wound >= 13 and absi(since - m.seen) > 2:
			m.seen = since
			if s.roll(100) < int(how.guard) and (m.act == "" or c.heat < 1400):
				m.act = "guard"
				m.t = 0
				m.still = 0
	if m.act == "guard":
		m.still = 0 if threat or mine.hits() else m.still + 1
		if m.still > 16 or m.t > 105 or p.open > 0:
			m.act = ""
			m.cool = maxi(m.cool, 40)
		else:
			out[3] = to
			out[4] = 1
			return out
	if m.act == "wind":
		if p.core != i:
			if m.t > 6: m.act = ""
		var v := 900
		var lead := d / v * 6 / 10
		m.aim = Weight.angle(dx + q.vx * lead, dy + q.vy * lead)
		out[3] = m.aim
		out[2] = 1
		if c.state == Weight.HOLD and c.heat >= m.need and m.t > m.hold:
			out[2] = 0
			m.act = ""
			m.cool = int(how.cool[0]) + s.roll(int(how.cool[1]) - int(how.cool[0]))
			if phase == 3 and i == boss: m.cool = m.cool * 7 / 10
		_go(s, p, m, out, dx, dy, d, sees, int(how.pace) / 2, how.near)
		return out
	if c.state == Weight.LIE and p.core < 0 and m.t > 50:        # ядро лежит: дёргает назад
		out[2] = s.tick / 3 % 2
		out[3] = to
	var most := 1 if room == 0 or boss > 0 else 2                  # разом замахиваются не все: за остальными успеваешь следить
	if m.cool == 0 and sees and d < 56000 and c.state == Weight.HOME and p.recover == 0 and p.gap == 0 and p.open == 0 and p.tied == 0 and (_winding(s) < most or i == boss):
		var w: Array = how.blows.duplicate()
		if i == boss and phase == 3: w = [1, 4, 4]
		var k := s.roll(w[0] + w[1] + w[2])
		var lv := 0 if k < w[0] else 1 if k < w[0] + w[1] else 2
		m.act = "wind"
		m.t = 0
		m.need = int(s.rules.steps[lv])
		m.hold = [34, 62, 150][lv] + s.roll(14)                     # замах виден дольше, чем нужно: успеешь ответить
		return out
	_go(s, p, m, out, dx, dy, d, sees, how.pace, how.near)
	return out

func _go(s: Weight, p: Weight.Player, m: Dictionary, out: Array, dx: int, dy: int, d: int, sees: bool, pace: int, near_: int) -> void:
	var vx := 0
	var vy := 0
	if not sees or d > near_ + 4000:
		var at := s.cell(p.x, p.y)
		var best: int = field[at] if field.size() > at else 9999
		var goal := Vector2i(s.players[0].x, s.players[0].y)
		var next := -1
		if not sees:
			for v: Vector2i in Weight.DIRS:
				var k := at + v.y * s.W + v.x
				if k < 0 or k >= field.size() or absi(k % s.W - at % s.W) > 1 or field[k] >= best: continue
				best = field[k]
				goal = s.mid(k)
				next = k
			if next >= 0 and s.cells[next] != Weight.FREE:
				m.dig = m.get("dig", 0) + 1
				if m.dig > 50:
					m.dig = 0
					s._break(next, -1)
		vx = goal.x - p.x
		vy = goal.y - p.y
	elif d < near_ - 6000:
		vx = -dx
		vy = -dy
	else:
		if s.tick % 140 == 20 * p.id: m.side = -m.side
		vx = -dy * m.side
		vy = dx * m.side
		pace = pace * 6 / 10
	var z := maxi(1, Weight.root(vx * vx + vy * vy))
	out[0] = vx * pace / z
	out[1] = vy * pace / z
	if out[3] < 0: out[3] = Weight.angle(dx, dy)
