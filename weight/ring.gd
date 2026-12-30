class_name Ring
extends Weight
## «Выбей с арены»: плита висит над расплавом, края открыты. Удар ломает броню: чем она хуже, тем дальше летишь.
## Улетел за край - потерял жизнь, если не спасся рывком или цепью. Плиты по одной краснеют и падают.
## Всё, что не названо здесь, работает по правилам weight/sim.gd.

const X := 13                 # плита в клетках, вокруг неё клетка провала
const Y := 7
const TOOL := 5               # предметы с этого номера - оружие: 5 Таран, 6 Взрыв, 7 Рикошет
const HUGE_ := 400000         # бортов нет

const RING := {
	"hp": 3,                   # жизней
	"walk": 330,
	"carry": 78,               # % скорости, пока раскручиваешь
	"heat": 28,                # сила 2 через 0,5 с, сила 3 через 1,6
	"wind": 14,
	"over": 100,
	"fly": [580, 660, 740],
	"range": [44000, 46500, 49000, 51500],
	"lie": 34,
	"stuck": 14,
	"clash": 7500,
	"back": 1000,
	"drag": 700,
	"snap": 1300,
	"safe": 40,                # неуязвимость после удара: только чтобы одно ядро не ударило дважды
	"whiff": 0,
	"knock": [7000, 20000, 32000],   # на столько отлетаешь с целой бронёй
	"brittle": 200,            # и на столько % дальше с разбитой
	"crush": [18, 44, 70],     # столько брони снимает удар
	"stun": [9, 15, 21],
	"slam": 8,                 # впечатался в колонну
	"slip": 90,                # % скорости, что остаётся у сбитого за тик
	"slip_ice": 93,
	"ram_drag": 55,            # проломил ящик - столько % скорости осталось
	"rush_in": 12,             # ядру нужен разгон: столько тиков после броска удар слабый
	"soft": 55,                # и вот во сколько % силы он бьёт
	"fall": 42,                # столько тиков висишь над провалом
	"rise_in": 110,
	"rise_safe": 90,
	"dash": 11,                # рывок: тиков
	"dash_v": 1250,            # и с какой скоростью
	"dash_cd": 130,
	"ram_power": 1,            # Таран: сила удара рывком
	"charge": 3,               # на сколько раз хватает оружия
	"pull_cd": 600,
	"pull_min": 16000,
	"burst": 16000,
	"grab": 8,                 # отбор: окно шире, чем было
	"grab_cone": 640,
	"grab_cd": 130,
	"open": 30,
	"run_up": [100, 104, 108, 112],      # усиления чувствуются, но боя не решают
	"heat_up": [100, 110, 120, 130],
	"back_up": [100, 106, 112, 118],
	"forge": false,
	"gate": 0,
	"chest": 20 * 60,
	"chest_again": 34 * 60,
	"chest_hp": 3,
	"supply": [16 * 60, 15 * 60],
	"end": [112, 146],         # и последний островок тоже рушится до одной плиты в середине
	"crumble": [25, 95],      # секунды: первая и последняя плита
	"last_x": 2,               # последний островок: на столько клеток от середины вбок и на одну вверх и вниз
	"melt": [85, 10],          # с этой секунды броня у всех плавится сама: одно деление из ста за столько тиков
	"glow": 150,               # плита краснеет столько тиков, потом падает
	"press": [900, 901, 902, 903],
	"limit": 170,
}
## Четверть плиты 7x4: клетки 1..7 по горизонтали и 1..4 по вертикали, остальное - отражения.
## . пусто, O провал, P колонна, C ящик с усилением, B котёл, G решётка, g решётка второй половины, M тумба, ~ лёд
const MAPS := [
	[
		[". . . C . . .",
		 ". . . . P . O",
		 ". P . . . . .",
		 "C C . B O . ."],
		[". . . . C . .",
		 ". . . P . . C",
		 ". C . . . O .",
		 "C P . O . . ."],
	],
	[
		[". . . . C . .",
		 ". . . O . . P",
		 ". P . . G . .",
		 "C C . g . . ."],
		[". . . . C . g",
		 ". . . P . O .",
		 ". C . . . . .",
		 "C P . G . . ."],
	],
	[
		[". . . . C . .",
		 ". . . P . . O",
		 ". P . . G . .",
		 "C C . B . . ."],
		[". . . . . C P",
		 ". . . . O . .",
		 ". C . g . . .",
		 "C P . . O . ."],
	],
	[
		[". . . . C . .",
		 ". . . . M . O",
		 ". P . . . . .",
		 "C C . O . . ."],
		[". . . C . . M",
		 ". . . . . O .",
		 ". C . M . . .",
		 "C P . . . . ."],
	],
	[
		[". . . ~ C . .",
		 ". . ~ ~ O ~ ~",
		 ". P ~ ~ ~ ~ ~",
		 "C C ~ P ~ . ."],
		[". . . ~ ~ C O",
		 ". . ~ P ~ ~ ~",
		 ". C ~ ~ ~ ~ ~",
		 "C P ~ O ~ ~ ."],
	],
]
const SPAWN: Array[Vector2i] = [Vector2i(2, 1), Vector2i(12, 7), Vector2i(12, 1), Vector2i(2, 7)]

var tiles := PackedByteArray()  # 1 - плита, 0 - провал
var tiled := 0                 # растёт, когда меняются плиты: сигнал картинке
var doom := {}                 # клетка -> сколько тиков до падения
var queue: Array = []          # какие плиты упадут дальше
var when: Array = []           # и на каком тике
var core_n := 0                # сколько групп в последнем островке
var island := Rect2i(1, 1, X, Y)   # прямоугольник вокруг того, что осталось
var rim := false               # рикошет: ядро отскакивает от краёв плиты
var tools := [0, 1, 2]
var opened := 0
var extra := 0                 # Взрыв: прямое попадание сильнее на ступень
var soft := false              # этот удар нанесён в упор, без разгона

func _init(change := {}) -> void:
	var all := RING.duplicate(true)
	all.merge(change, true)
	super(all)
	x0 = -HUGE_
	y0 = -HUGE_
	x1 = W * U + HUGE_
	y1 = H * U + HUGE_
	for i in PLAYERS:
		var m := mid(SPAWN[i].y * W + SPAWN[i].x)
		_stand(i, m.x, m.y)

func _stand(i: int, x: int, y: int) -> void:
	var p := players[i]
	p.x = x
	p.y = y
	p.face = angle(W * U / 2 - x, H * U / 2 - y)
	var c := cores[i]
	c.id = i
	c.by = i
	c.x = x + (4000 if x < W * U / 2 else -4000)
	c.y = y
	c.state = HOME
	c.heat = 0
	c.warm = 0

func _build() -> void:
	cells.resize(W * H)
	tiles.resize(W * H)
	for y in range(1, Y + 1):
		for x in range(1, X + 1): tiles[y * W + x] = 1
	var maps: Array = MAPS[int(rules.arena)]
	map = int(rules.map) if int(rules.map) >= 0 else roll(maps.size())
	map = mini(map, maps.size() - 1)
	var boxes := []
	if rules.blocks:
		for y in 4:
			var row: PackedStringArray = maps[map][y].split(" ")
			for x in 7:
				for q: Vector2i in mirrors(Vector2i(x + 1, y + 1)):
					var i := q.y * W + q.x
					match row[x]:
						"O": tiles[i] = 0
						"P": cells[i] = PILLAR
						"C": cells[i] = CRATE
						"B": cells[i] = BOILER
						"M": cells[i] = POST
						"G": grates[i] = 0
						"g": grates[i] = 1
						"~": ice[i] = true
				if row[x] == "C": boxes.append(Vector2i(x + 1, y + 1))
	_shuffle(tools)
	var kinds := [SPEED, HEAT, CHAIN]
	_shuffle(kinds)
	if rules.items:                                # у всех четверых в ящиках одно и то же
		for n in boxes.size():
			for q: Vector2i in mirrors(boxes[n]): loot[q.y * W + q.x] = kinds[n % 3]
	_plan()

## Порядок, в котором падают плиты: от края к середине, по две-четыре сразу, с каждой стороны одинаково.
## Группа не берётся, если от её падения плита распалась бы на части.
func _plan() -> void:
	var rest := tiles.duplicate()
	var pool := []
	for y in range(1, 5):
		for x in range(1, 8):
			if tiles[y * W + x] == 0 or (x >= 7 - int(rules.last_x) and y >= 3): continue
			var far := maxf((7 - x) / 6.5, (4 - y) / 3.5)
			pool.append([far + roll(100) / 550.0, Vector2i(x, y)])
	pool.sort_custom(func(a, b): return a[0] > b[0])
	while not pool.is_empty():
		var took := false
		for e in pool:
			var group := mirrors(e[1])
			var try_ := rest.duplicate()
			for q: Vector2i in group: try_[q.y * W + q.x] = 0
			if not _whole(try_): continue
			rest = try_
			queue.append(group.map(func(q): return q.y * W + q.x))
			pool.erase(e)
			took = true
			break
		if not took: break
	var last := []
	for y in range(1, 5):
		for x in range(1, 8):
			if rest[y * W + x] == 1 and y * W + x != HUB: last.append([maxi(7 - x, (4 - y) * 2 - 1) * 1000 + roll(900), Vector2i(x, y)])
	last.sort_custom(func(a, b): return a[0] > b[0])
	core_n = last.size()
	for e in last: queue.append(mirrors(e[1]).map(func(q): return q.y * W + q.x))
	when = _dates(rules.crumble, queue.size() - core_n) + _dates(rules.end, core_n)

func _dates(span: Array, n: int) -> Array:
	return range(n).map(func(k): return (int(span[0]) + (int(span[1]) - int(span[0])) * k / maxi(1, n - 1)) * TPS)

static func _whole(t: PackedByteArray) -> bool:
	var line := [HUB]
	var seen := {HUB: true}
	var n := 0
	while n < line.size():
		var i: int = line[n]
		n += 1
		for d in DIRS:
			var j := i + d.y * W + d.x
			if t[j] == 1 and not seen.has(j):
				seen[j] = true
				line.append(j)
	return seen.size() == t.count(1)

# ---------- плиты ----------
func deck(cx: int, cy: int) -> bool: return cx >= 0 and cy >= 0 and cx < W and cy < H and tiles[cy * W + cx] == 1

func under(x: int, y: int) -> bool: return x >= 0 and y >= 0 and deck(x / U, y / U)

func empty(cx: int, cy: int) -> bool: return deck(cx, cy) and cells[cy * W + cx] == FREE

func final() -> bool: return queue.size() <= core_n and (queue.size() < core_n or doom.is_empty())      # остался последний островок

func heat_rate() -> int: return 125 if final() or duel > 0 else 100

func _crumble() -> void:
	for i: int in doom.keys():
		doom[i] -= 1
		if doom[i] <= 0: _sink(i)
	if queue.is_empty() or tick < when[0]: return
	when.pop_front()
	var group: Array = queue.pop_front()
	for i: int in group: doom[i] = rules.glow
	events.append({"e": "doom", "cells": group, "last": queue.size() == core_n})

## Чтобы бой не затянулся: под конец жар съедает броню у всех, и любой удар несёт далеко.
func _melt() -> void:
	var t: int = tick - int(rules.melt[0]) * TPS
	if t < 0: return
	if t == 0: events.append({"e": "melt"})
	if t % int(rules.melt[1]) != 0: return
	for p in players:
		if p.alive and p.safe == 0: p.crack = mini(100, p.crack + 1)

func _sink(i: int) -> void:
	var m := mid(i)
	doom.erase(i)
	tiles[i] = 0
	tiled += 1
	grates.erase(i)
	ice.erase(i)
	if cells[i] != FREE:
		if cells[i] == CHEST: chest_hp = 0
		_clear(i)
	loot.erase(i)
	items = items.filter(func(it): return cell(it.x, it.y) != i)
	drops = drops.filter(func(e): return e.c != i)
	var a := Vector2i(W, H)
	var b := Vector2i.ZERO
	for y in H:
		for x in W:
			if tiles[y * W + x] == 0: continue
			a = Vector2i(mini(a.x, x), mini(a.y, y))
			b = Vector2i(maxi(b.x, x + 1), maxi(b.y, y + 1))
	island = Rect2i(a, b - a)
	events.append({"e": "sink", "c": i, "x": m.x, "y": m.y})

# ---------- ход матча ----------
func step(inp: Array) -> void:
	events.clear()
	tick += 1
	_crumble()
	_melt()
	for n in PLAYERS:
		var p := players[ORDER[tick % 24][n]]
		if p.alive: _player(p, inp[p.id])
		elif p.hp > 0: _return_in(p)
	_apart()
	for c in cores: _core(c)
	_clash()
	for c in cores:
		if c.hits(): _touch(c)
	_window()
	_boil()
	_steam()
	_items()
	_supply()
	_chest()
	_duel()
	_end()

## Ввод: [ход x, ход y, держит бросок, угол прицела, отбор, к ядру, рывок]
func _player(p: Player, inp: Array) -> void:
	p.safe = maxi(0, p.safe - 1)
	p.grab_cd = maxi(0, p.grab_cd - 1)
	p.open = maxi(0, p.open - 1)
	p.pull_cd = maxi(0, p.pull_cd - 1)
	p.dash_cd = maxi(0, p.dash_cd - 1)
	p.stun = maxi(0, p.stun - 1)
	var held: bool = inp[2] > 0
	var sx := clampi(inp[0], -100, 100)
	var sy := clampi(inp[1], -100, 100)
	var l := root(sx * sx + sy * sy)
	if l > 100:
		sx = sx * 100 / l
		sy = sy * 100 / l
	if inp[5] > 0 and can_pull(p): p.hook = true
	if p.hook: _hook(p)
	if p.pull > 0:
		_reel(p, held)
		p.down = held
		return
	if inp.size() > 6 and inp[6] > 0 and can_dash(p): _dash(p, angle(sx, sy) if l > 20 else p.face)
	var ox := p.x
	var oy := p.y
	if p.dash > 0: _rush(p)
	if p.stun == 0 and p.open == 0 and p.fall == 0: _hands(p, held, inp)
	p.down = held
	if p.dash == 0:
		if p.kx != 0 or p.ky != 0: _flung(p)
		if p.fall == 0 and p.stun == 0:
			if inp[4] > 0: _grab(p)
			var v: int = per(rules.walk) * rules.run_up[p.up[SPEED]] / 100
			if p.core >= 0: v = v * int(rules.carry) / 100
			if p.open > 0: v = v * 25 / 100
			_glide(p, sx * v / 100, sy * v / 100, l > 20)
	if l > 20 and p.stun == 0: p.face = angle(sx, sy)
	p.vx = p.x - ox
	p.vy = p.y - oy
	_footing(p)

## Руки: раскрутка, бросок, рывок ядра назад. Так же, как в обычном бою.
func _hands(p: Player, held: bool, inp: Array) -> void:
	if held and not p.down and not p.hook: _button(p)
	elif held and p.core < 0 and not p.hook and cores[p.id].state == HOME: _hold(p, cores[p.id])
	if p.core < 0: return
	var loose := p.down and not held
	if held and not p.late: p.aim = inp[3]
	elif loose and inp[3] == CANCEL: _cancel(p)
	elif loose and p.aim < 0 and p.core == p.id and not (p.quick and cores[p.core].wound < rules.tap): _cancel(p)
	elif p.down or p.late:
		if loose and p.aim < 0 and p.core == p.id: p.aim = _auto(p)
		p.late = cores[p.core].wound < rules.wind
		if not p.late: _throw(p, false)

# ---------- рывок ----------
func can_dash(p: Player) -> bool: return p.alive and p.dash_cd == 0 and p.dash == 0 and p.stun == 0 and p.open == 0 and p.pull == 0

## Короткий бросок телом: пока летишь, ядра проходят сквозь, и гасит то, что несёт после удара.
func _dash(p: Player, a: int) -> void:
	p.dash = rules.dash
	p.dash_cd = rules.dash_cd
	p.dx = co(a) * per(rules.dash_v) / ONE
	p.dy = si(a) * per(rules.dash_v) / ONE
	p.kx = 0
	p.ky = 0
	p.ix = 0
	p.iy = 0
	p.face = a
	p.rammed = []
	p.safe = maxi(p.safe, p.dash + 2)
	p.hook = false
	p.leapt = p.fall > 0
	events.append({"e": "dash", "p": p.id, "x": p.x, "y": p.y, "a": a, "ram": p.forge == SPEED, "air": p.fall > 0})
	if p.forge == SPEED: _spend(p)

func _rush(p: Player) -> void:
	p.dash -= 1
	var ram := p.ramming
	for s in 2:
		for axis in 2:
			var x := p.x + (p.dx / 2 if axis == 0 else 0)
			var y := p.y + (p.dy / 2 if axis == 1 else 0)
			if _blocked(x, y) and not _blocked(p.x, p.y):
				if ram: _smash(p, x, y)
				if _blocked(x, y): continue
			p.x = x
			p.y = y
	if ram:
		for q in players:
			if q.id == p.id or not q.alive or q.safe > 0 or p.rammed.has(q.id) or not near(q, p.x, p.y, 2 * PR + 1200): continue
			p.rammed.append(q.id)
			var v := maxi(1, root(p.dx * p.dx + p.dy * p.dy))
			_hit(q, p.id, rules.ram_power, "ram", p.dx * 1000 / v, p.dy * 1000 / v, (p.x + q.x) / 2, (p.y + q.y) / 2)
	if p.dash == 0: p.ramming = false

func _smash(p: Player, x: int, y: int) -> void:
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if at(cx, cy) == CRATE: _break(cy * W + cx, p.id)

func _spend(p: Player) -> void:
	if p.forge == SPEED: p.ramming = true
	p.charge -= 1
	if p.charge > 0: return
	events.append({"e": "spent", "p": p.id, "kind": p.forge})
	p.forge = -1

# ---------- край ----------
## Под бойцом нет плиты: повис. Над узким провалом можно пролететь, если несёт быстро.
func _footing(p: Player) -> void:
	if p.dash > 0 or p.pull > 0 or not p.alive: return
	if under(p.x, p.y):
		if p.fall > 0:
			p.fall = 0
			if p.leapt:                                # дотянулся рывком
				p.saves += 1
				events.append({"e": "save", "p": p.id, "x": p.x, "y": p.y, "how": "dash"})
		p.leapt = false
		return
	if p.fall == 0:
		p.fall = rules.fall
		if p.core >= 0:
			_land(cores[p.core])
			p.core = -1
			p.aim = -1
		events.append({"e": "edge", "p": p.id, "x": p.x, "y": p.y})
		return
	p.fall -= 1
	if p.fall == 0: _drown(p)

func _drown(p: Player) -> void:
	var by := p.shover if tick - p.shoved < 240 else -1
	p.alive = false
	p.fell += 1
	p.pull = 0
	p.hook = false
	p.kx = 0
	p.ky = 0
	if p.id != rules.god: p.hp -= 1
	if by >= 0 and by != p.id: players[by].kills += 1
	var c := cores[p.id]
	if c.by == p.id and not c.hits(): c.state = LIE
	p.back = rules.rise_in
	events.append({"e": "sunk", "p": p.id, "by": by, "x": p.x, "y": p.y, "left": p.hp})
	if p.hp > 0: return
	p.place = 1 + players.filter(func(q): return q.hp > 0).size()
	events.append({"e": "out", "p": p.id, "by": by, "x": p.x, "y": p.y})

## Возвращается туда, где до врагов дальше всего.
func _return_in(p: Player) -> void:
	p.back -= 1
	if p.back > 0: return
	var c := cores[p.id]
	if c.hits() or (c.state == HOLD and c.by != p.id):      # своё ядро сейчас в чужих руках
		p.back = 1
		return
	var best := -(1 << 40)
	var to := HUB
	for i in tiles.size():
		if tiles[i] == 0 or cells[i] != FREE or doom.has(i) or grates.has(i): continue
		var m := mid(i)
		var far := 70000
		for q in players:
			if q.alive: far = mini(far, root((q.x - m.x) * (q.x - m.x) + (q.y - m.y) * (q.y - m.y)))
		var v := far + roll(6000)
		for d in DIRS:
			if not deck(i % W + d.x, i / W + d.y): v -= 9000
		if v > best:
			best = v
			to = i
	var spot := mid(to)
	p.alive = true
	p.crack = 0
	p.fall = 0
	p.stun = 0
	p.dash = 0
	p.dash_cd = 0
	p.pull_cd = 0
	p.shield = false
	p.forge = -1
	p.charge = 0
	p.core = -1
	p.aim = -1
	p.late = false
	p.ix = 0
	p.iy = 0
	p.shoved = -999
	p.safe = rules.rise_safe
	_stand(p.id, spot.x, spot.y)
	events.append({"e": "rise", "p": p.id, "x": p.x, "y": p.y})

## Своим ходом за край не шагнуть: только удар, рывок или упавшая плита.
func _walk(p: Player, dx: int, dy: int) -> void:
	var ox := p.x
	var oy := p.y
	super._walk(p, dx, dy)
	if not under(ox, oy): return
	if not under(p.x, oy): p.x = ox
	if not under(p.x, p.y): p.y = oy
	const M := 1500
	var cx := p.x / U
	var cy := p.y / U
	if not deck(cx - 1, cy): p.x = maxi(p.x, mini(ox, cx * U + M))
	if not deck(cx + 1, cy): p.x = mini(p.x, maxi(ox, cx * U + U - M))
	if not deck(cx, cy - 1): p.y = maxi(p.y, mini(oy, cy * U + M))
	if not deck(cx, cy + 1): p.y = mini(p.y, maxi(oy, cy * U + U - M))

func _blocked(x: int, y: int) -> bool:
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if cx >= 0 and cy >= 0 and cx < W and cy < H and cells[cy * W + cx] != FREE: return true
	return false

func _free(p: Player) -> void:
	var in_ := cell(p.x, p.y)
	if cells[in_] == CRATE: _break(in_, -1)
	var best := 1 << 40
	var to := Vector2i(p.x, p.y)
	for i in cells.size():
		if tiles[i] == 0 or cells[i] != FREE: continue
		var m := mid(i)
		var d := (m.x - p.x) * (m.x - p.x) + (m.y - p.y) * (m.y - p.y)
		if d < best:
			best = d
			to = m
	p.x += clampi(to.x - p.x, -700, 700)
	p.y += clampi(to.y - p.y, -700, 700)

func _apart() -> void:
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := players[i]
			var b := players[j]
			if not a.alive or not b.alive or a.dash > 0 or b.dash > 0 or a.fall > 0 or b.fall > 0 or a.pull > 0 or b.pull > 0 or not near(a, b.x, b.y, 2 * PR): continue
			var dx := b.x - a.x
			var dy := b.y - a.y
			var d := maxi(1, root(dx * dx + dy * dy))
			var k := (2 * PR - d) / 2 + 1
			_walk(a, -dx * k / d, -dy * k / d)
			_walk(b, dx * k / d, dy * k / d)

# ---------- удар ----------
## Сбитый летит: ящик проламывает и теряет скорость, о колонну бьётся, от тумбы отскакивает.
func _flung(p: Player) -> void:
	var v := root(p.kx * p.kx + p.ky * p.ky)
	var n := v / 1500 + 1
	for s in n:
		for axis in 2:
			var d := (p.kx if axis == 0 else p.ky) / n
			var x := p.x + (d if axis == 0 else 0)
			var y := p.y + (d if axis == 1 else 0)
			if d == 0: continue
			if not _blocked(x, y) or _blocked(p.x, p.y):
				p.x = x
				p.y = y
				continue
			var i := _wall(x, y, axis)
			var by := p.shover if tick - p.shoved < 90 else -1
			if cells[i] == CRATE and absi(d * n) > 500:
				_break(i, by)
				p.kx = p.kx * int(rules.ram_drag) / 100
				p.ky = p.ky * int(rules.ram_drag) / 100
				continue
			var post := cells[i] == POST
			if absi(d * n) > 700:
				if not post: p.crack = mini(100, p.crack + int(rules.slam))
				events.append({"e": "slam", "p": p.id, "x": p.x, "y": p.y, "dx": signi(p.kx) if axis == 0 else 0, "dy": signi(p.ky) if axis == 1 else 0, "v": v, "post": i if post else -1})
			if axis == 0: p.kx = -p.kx * (90 if post else 25) / 100
			else: p.ky = -p.ky * (90 if post else 25) / 100
	var k: int = rules.slip_ice if ice.has(cell(p.x, p.y)) and under(p.x, p.y) else rules.slip
	p.kx = p.kx * k / 100
	p.ky = p.ky * k / 100
	if absi(p.kx) + absi(p.ky) < 40:
		p.kx = 0
		p.ky = 0

func _wall(x: int, y: int, axis: int) -> int:
	var best := -1
	var near_ := 1 << 30
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if cx < 0 or cy < 0 or cx >= W or cy >= H or cells[cy * W + cx] == FREE: continue
			var off := absi(cy * U + U / 2 - y) if axis == 0 else absi(cx * U + U / 2 - x)
			if off < near_:
				near_ = off
				best = cy * W + cx
	return best

## Насколько унесёт этого бойца удар такой силы, в единицах поля.
## Направление на ближайшую плиту: повисшему видно, куда рваться.
func shore(p: Player) -> Vector2:
	var best := 1e18
	var way := Vector2.ZERO
	for i in tiles.size():
		if tiles[i] == 0 or cells[i] != FREE: continue
		var m := mid(i)
		var d := Vector2(m.x - p.x, m.y - p.y)
		if d.length_squared() < best:
			best = d.length_squared()
			way = d.normalized()
	return way

## Где остановится p, если ударить с такой силой в эту сторону: колонна держит, ящик ломается и гасит полёт.
func landing(p: Player, dir: Vector2, power: int) -> Vector2i:
	var left := float(throw_of(p, power))
	var at := Vector2(p.x, p.y)
	var last := -1
	while left > 0:
		var to := at + dir * minf(left, 2000.0)
		if _blocked(int(to.x), int(to.y)) and not _blocked(int(at.x), int(at.y)):
			var i := cell(int((to + dir * BR).x), int((to + dir * BR).y))
			if i < 0 or i >= cells.size() or cells[i] != CRATE: break
			if i != last: left *= int(rules.ram_drag) / 100.0
			last = i
		at = to
		left -= 2000.0
	return Vector2i(int(at.x), int(at.y))

func throw_of(p: Player, power: int) -> int:
	return int(rules.knock[clampi(power, 1, 3) - 1]) * (100 + p.crack * int(rules.brittle) / 100) / 100

func _hit(p: Player, by: int, dmg: int, how: String, dx: int, dy: int, x: int, y: int, bank := 0, broke := 0) -> void:
	var power := clampi(dmg + extra, 1, 3)
	p.struck = tick
	p.hook = false
	p.shover = by
	p.shoved = tick
	if by >= 0 and by != p.id:
		if how == "blast": players[by].blasts += 1
		else: players[by].hits += 1
	p.safe = rules.safe
	if p.shield:
		p.shield = false
		events.append({"e": "block", "p": p.id, "by": by, "x": p.x, "y": p.y})
		return
	var part: int = rules.soft if soft else 100
	if soft: power = 1
	var k := throw_of(p, power) * (100 - int(rules.slip)) / 100 * part / 100
	var was := p.crack
	p.crack = mini(100, p.crack + int(rules.crush[power - 1]) * part / 100)
	p.kx = dx * k / 1000
	p.ky = dy * k / 1000
	p.ix = 0
	p.iy = 0
	p.stun = rules.stun[power - 1]
	p.dash = 0
	p.pull = 0
	p.saving = false
	p.grab = 0
	var own := cores[p.id]
	if p.core >= 0:
		var c := cores[p.core]
		p.core = -1
		p.aim = -1
		p.late = false
		if c.id != p.id: _land(c)
	if own.by == p.id and (own.state == HOME or own.state == HOLD):      # ядро остаётся там, где тебя ударили: за него и вытащит цепь
		own.x = p.x
		own.y = p.y
		_land(own)
		own.t = 90
	events.append({"e": "hit", "p": p.id, "by": by, "dmg": power, "how": how, "x": x, "y": y, "dx": dx, "dy": dy, "bank": bank, "broke": broke, "pay": false, "kill": false, "soft": soft, "crack": p.crack, "shattered": was < 100 and p.crack >= 100})

# ---------- к ядру ----------
## Держит ли цепь: своё ядро лежит или летит над плитой.
func anchor(c: Core) -> bool: return c.by == c.id and c.state in [FLY, LIE, BACK, DRAG] and under(c.x, c.y)

func can_pull(p: Player) -> bool:
	var c := cores[p.id]
	if not p.alive or p.pull_cd > 0 or p.pull > 0 or p.hook or p.core >= 0 or p.open > 0 or p.dash > 0: return false
	if p.fall > 0: return anchor(c)
	if p.stun > 0 or c.by != p.id or (c.state != FLY and c.state != LIE): return false
	var x := c.x
	var y := c.y
	if c.state == FLY:
		var way: PackedVector2Array = path(c.x, c.y, c.ang, c.power, c.left, c.bounces, c.posts, c.trait_).pts
		x = int(way[way.size() - 1].x)
		y = int(way[way.size() - 1].y)
	if not under(x, y) or near(p, x, y, rules.pull_min): return false
	return cast(p.x, p.y, (x - p.x) * 85 / 100, (y - p.y) * 85 / 100).x > T1

func _hook(p: Player) -> void:
	var c := cores[p.id]
	if p.fall == 0 and c.state == FLY and c.by == p.id: return
	p.hook = false
	if not anchor(c) or p.fall == 0 and c.state != LIE: return
	p.saving = p.fall > 0
	c.state = LIE
	c.snap = false
	c.t = 90
	c.vx = 0
	c.vy = 0
	p.pull = 60
	p.pull_cd = rules.pull_cd
	p.pulls += 1
	p.bumped = false
	p.kx = 0
	p.ky = 0
	p.stun = 0
	events.append({"e": "pull", "p": p.id, "x": p.x, "y": p.y, "a": angle(c.x - p.x, c.y - p.y), "save": p.saving})

## Цепь несёт к ядру. Рывка здесь нет: на лету тебя могут сбить.
func _reel(p: Player, held: bool) -> void:
	var c := cores[p.id]
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := maxi(1, root(dx * dx + dy * dy))
	var v := per(rules.pull)
	p.pull -= 1
	if p.pull <= 0 or c.state != LIE or not under(c.x, c.y):      # плита под ядром упала
		p.pull = 0
		p.saving = false
		_footing(p)
		return
	for q in players:
		if q.id == p.id or not q.alive or p.bumped or q.safe > 0 or not near(q, p.x + dx * v / d, p.y + dy * v / d, 2 * PR + 600): continue
		p.bumped = true
		q.kx = dx * per(700) / d
		q.ky = dy * per(700) / d
		q.shover = p.id
		q.shoved = tick
		events.append({"e": "bump", "p": p.id, "q": q.id, "x": q.x, "y": q.y})
	var k := mini(v, d)
	var x := p.x + dx * k / d
	var y := p.y + dy * k / d
	var ox := p.x
	var oy := p.y
	if p.saving or not _blocked(x, y):             # спасаясь, перелетает и через колонны
		p.x = x
		p.y = y
	elif not _blocked(x, p.y) and absi(dx) > 3000: p.x = x
	elif not _blocked(p.x, y) and absi(dy) > 3000: p.y = y
	p.vx = p.x - ox
	p.vy = p.y - oy
	p.ix = 0
	p.iy = 0
	p.face = angle(dx, dy)
	var there := d < 6500 + v and under(p.x, p.y) and not _blocked(p.x, p.y) or d <= v
	if not there and absi(p.vx) + absi(p.vy) >= 300: return
	p.pull = 0
	if p.saving:
		p.saves += 1
		events.append({"e": "save", "p": p.id, "x": p.x, "y": p.y, "how": "chain"})
	elif near(p, c.x, c.y, 9000):
		c.warm = rules.warm
		c.warm_total = c.warm
		c.warm_lv = 2
	p.saving = false
	p.fall = 0
	if near(p, c.x, c.y, 9000):
		if held: _hold(p, c)
		else: c.state = HOME
		events.append({"e": "home", "p": p.id, "x": c.x, "y": c.y, "hot": c.warm > 0})
	else: c.t = 1

# ---------- ядро ----------
func cast(x: int, y: int, dx: int, dy: int, skip := {}) -> Vector3i:
	if not rim: return super.cast(x, y, dx, dy, skip)
	x0 = island.position.x * U
	y0 = island.position.y * U
	x1 = island.end.x * U
	y1 = island.end.y * U
	var out := super.cast(x, y, dx, dy, skip)
	x0 = -HUGE_
	y0 = -HUGE_
	x1 = W * U + HUGE_
	y1 = H * U + HUGE_
	return out

func path(x: int, y: int, a: int, power: int, length: int, bounced := 0, posts := 0, trait_ := -1) -> Dictionary:
	rim = trait_ == CHAIN
	var out := super.path(x, y, a, power, length, bounced, posts, trait_)
	rim = false
	return out

func _fly(c: Core) -> void:
	rim = c.trait_ == CHAIN
	var n := c.bounces
	super._fly(c)
	rim = false
	if c.trait_ == CHAIN and c.bounces > n: c.power = mini(3, c.power + c.bounces - n)      # Рикошет: каждый отскок добавляет силу

func mark(p: Player, _power: int) -> int: return p.forge if p.forge == HEAT or p.forge == CHAIN else -1

func _throw(p: Player, slip: bool) -> void:
	var own := p.core == p.id
	super._throw(p, slip)
	p.safe = mini(p.safe, rules.safe)                # вернулся на арену и уже бьёт - защита кончилась
	if own and (p.forge == HEAT or p.forge == CHAIN): _spend(p)

func _rest(c: Core, stuck := 0) -> void:
	if c.trait_ == HEAT and under(c.x, c.y): _burst(c)
	_land(c, stuck)

func _land(c: Core, stuck := 0) -> void:
	super._land(c, stuck)
	if not under(c.x, c.y): c.state = DRAG             # упало за край: цепь сразу тянет обратно

func _core(c: Core) -> void:
	if c.state == LIE and not under(c.x, c.y) and players[c.id].alive: c.state = DRAG
	super._core(c)

## Ядро в ядро: оба летят назад к хозяевам. Удара нет, и усиления за это тоже.
func _clash() -> void:
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := cores[i]
			var b := cores[j]
			if not a.hits() or not b.hits() or a.by == b.by: continue
			var dx := b.x - a.x
			var dy := b.y - a.y
			if dx * dx + dy * dy >= int(rules.clash) * int(rules.clash): continue
			events.append({"e": "clash", "x": (a.x + b.x) / 2, "y": (a.y + b.y) / 2, "p": a.by, "q": b.by, "power": maxi(a.power, b.power), "hot": -1})
			for c: Core in [a, b]:
				players[c.by].rallies += 1
				_snap(c)

func _touch(c: Core) -> void:
	for p in players:                              # прошло сквозь рывок
		if p.alive and p.dash > 0 and p.id != c.by and near(p, c.x, c.y, CR + PR) and (c.watched & (1 << p.id)) == 0:
			c.watched |= 1 << p.id
			p.dodges += 1
			events.append({"e": "dodge", "p": p.id, "q": c.by, "x": p.x, "y": p.y})
	soft = c.state == FLY and tick - c.born < rules.rush_in
	extra = int(c.state == FLY and c.trait_ == HEAT)
	super._touch(c)
	soft = false
	extra = 0

func _burst(c: Core) -> void:
	c.trait_ = -1
	var r: int = rules.burst
	events.append({"e": "burst", "p": c.by, "x": c.x, "y": c.y, "r": r})
	for i in cells.size():
		var m := mid(i)
		if cells[i] == FREE or absi(m.x - c.x) >= r or absi(m.y - c.y) >= r: continue
		if cells[i] == CRATE: _break(i, c.by)
		elif cells[i] == BOILER: _light(i, rules.fuse, c.by)
	for p in players:
		if not p.alive or p.id == c.by or p.safe > 0 or not near(p, c.x, c.y, r + PR / 2): continue
		var d := maxi(1, root((p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y)))
		_hit(p, c.by, 2, "burst", (p.x - c.x) * 1000 / d, (p.y - c.y) * 1000 / d, c.x, c.y)

func _steam() -> void:
	for i: int in grates:
		var v := vent(i)
		if v.x < 2 or cells[i] != FREE: continue
		var m := mid(i)
		if v.y == 0.0: events.append({"e": "steam", "x": m.x, "y": m.y})
		for n in PLAYERS:
			var p := players[ORDER[tick % 24][n]]
			if not p.alive or p.safe > 0 or p.pull > 0 or absi(p.x - m.x) > 5500 or absi(p.y - m.y) > 5500: continue
			var d := root((p.x - m.x) * (p.x - m.x) + (p.y - m.y) * (p.y - m.y))
			var a := angle(p.x - m.x, p.y - m.y) if d > 600 else p.face
			_hit(p, p.shover if tick - p.shoved < 90 else -1, 1, "steam", co(a) * 1000 / ONE, si(a) * 1000 / ONE, p.x, p.y)

# ---------- усиления, оружие, сундук ----------
func wants(p: Player, kind: int) -> bool:
	if kind >= TOOL: return true
	if kind == SHIELD: return not p.shield
	if kind == PLATE: return p.crack > 0
	return p.up[kind] < 3

func _items() -> void:
	for it: Dictionary in items.duplicate():
		it.t += 1
		for n in PLAYERS:
			var p := players[ORDER[tick % 24][n]]
			if not p.alive or p.fall > 0 or not near(p, it.x, it.y, 6200) or not wants(p, it.kind): continue
			items.erase(it)
			if it.kind >= TOOL:
				p.forge = it.kind - TOOL
				p.charge = rules.charge
			elif it.kind == SHIELD: p.shield = true
			elif it.kind == PLATE: p.crack = maxi(0, p.crack - 50)
			else: p.up[it.kind] += 1
			events.append({"e": "pick", "p": p.id, "kind": it.kind, "x": it.x, "y": it.y})
			break

## Подвоз: две пары ящиков напротив друг друга, внутри у пары одно и то же.
func _supply() -> void:
	if rules.blocks and tick >= rules.supply[0] and (tick - int(rules.supply[0])) % int(rules.supply[1]) == 0 and queue.size() > core_n + 3:
		var what: int = [PLATE, HEAT, SHIELD, SPEED, PLATE, CHAIN][supplies % 6]
		for n in 60:
			var v := Vector2i(1 + roll(7), 1 + roll(4))
			var i := v.y * W + v.x
			var j := W * H - 1 - i
			if i == j or absi(v.x - 7) + absi(v.y - 4) < 2 or not [i, j].all(func(q): return empty(q % W, q / W) and not doom.has(q) and not grates.has(q) and not drops.any(func(e): return e.c == q)): continue
			for q: int in [i, j]: drops.append({"c": q, "kind": CRATE, "loot": what if rules.items else -1, "t": DROP})
			break
		supplies += 1
		events.append({"e": "supply"})
	for e: Dictionary in drops.duplicate():
		e.t -= 1
		if e.t > 0: continue
		var m := mid(e.c)
		var taken := players.any(func(p): return p.alive and absi(p.x - m.x) < U / 2 + BR and absi(p.y - m.y) < U / 2 + BR)
		if taken and e.t > -120: continue
		drops.erase(e)
		if taken or cells[e.c] != FREE or tiles[e.c] == 0: continue
		cells[e.c] = e.kind
		if e.loot >= 0: loot[e.c] = e.loot
		changed += 1
		items = items.filter(func(it): return cell(it.x, it.y) != e.c)
		events.append({"e": "dropped", "x": m.x, "y": m.y, "kind": e.kind})

## Сундук с оружием падает в середину. Видно всем за три секунды, забирает тот, кто устоял рядом.
func _chest() -> void:
	if rules.chest == 0 or queue.size() <= core_n: return
	var m := mid(HUB)
	if tick == rules.chest - FALL: events.append({"e": "chest_soon", "x": m.x, "y": m.y})
	if tick != rules.chest: return
	if cells[HUB] == CHEST:
		rules.chest = tick + int(rules.chest_again)
		return
	if cells[HUB] != FREE: _break(HUB, -1)
	items = items.filter(func(it): return cell(it.x, it.y) != HUB)
	cells[HUB] = CHEST
	chest_hp = rules.chest_hp
	changed += 1
	for p in players:
		if not p.alive or not near(p, m.x, m.y, 15000): continue
		var d := maxi(1, root((p.x - m.x) * (p.x - m.x) + (p.y - m.y) * (p.y - m.y)))
		p.kx = (p.x - m.x) * per(700) / d
		p.ky = (p.y - m.y) * per(700) / d
	events.append({"e": "chest", "x": m.x, "y": m.y})

func _crack(power: int, by: int) -> void:
	var m := mid(HUB)
	chest_hp -= power
	changed += 1
	events.append({"e": "crack", "p": by, "x": m.x, "y": m.y, "left": maxi(0, chest_hp)})
	if chest_hp > 0: return
	chest_hp = 0
	_clear(HUB)
	items.append({"x": m.x, "y": m.y, "kind": TOOL + int(tools[opened % 3]), "t": 0})
	opened += 1
	rules.chest = tick + int(rules.chest_again)
	events.append({"e": "open", "p": by, "x": m.x, "y": m.y})

# ---------- конец ----------
func _duel() -> void:
	if duel > 0 or not rules.duel or players.filter(func(p): return p.hp > 0).size() != 2: return
	duel = tick
	when = when.map(func(t): return tick + (t - tick) * 7 / 10)      # остались двое: плиты падают быстрее
	events.append({"e": "duel"})

func _end() -> void:
	for p in players:
		var c := cores[p.id]
		if not p.alive and c.by == p.id and c.state != LIE and not c.hits():
			c.state = LIE
			c.heat = 0
	var left := players.filter(func(p): return p.hp > 0)
	if left.size() > 1 and tick < rules.limit * TPS: return
	over = true
	if left.size() > 1:                           # время вышло: у кого больше жизней, потом целее броня, потом выбитых
		var worth := func(p: Player) -> int: return p.hp * 100000 + (100 - p.crack) * 100 + p.kills
		left.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
		for n in left.size(): left[n].place = n + 1
	if left.is_empty(): left = players.filter(func(p): return p.place == 1)      # упали в один миг: выиграл упавший вторым
	if not left.is_empty():
		winner = left[0].id
		left[0].place = 1
	events.append({"e": "end", "winner": winner})
