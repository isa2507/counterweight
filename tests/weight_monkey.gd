extends SceneTree
## «Обезьяна» вместо человека: случайно ходит, целится, бросает, отбирает и подтягивается против трёх ботов на всех аренах.
## Каждый тик проверяем, что управление слушается, а бойцы и ядра не попадают в невозможные места.
## godot --headless -s tests/weight_monkey.gd -- <с боя> <по бой>
## 0.. телефон, 500.. телефон на большом поле, 1000.. и 1500.. то же на компьютере, 2000.. дуэль на компьютере
## 3000.. и 3500.. компьютер, у каждого своя способность почти без перерыва
const N := Weight.NONE
var bad := {}
var seen := {}

func fail(what: String, z: Weight, m: int, info := "") -> void:
	bad[what] = int(bad.get(what, 0)) + 1
	if bad[what] <= 2: print("  НЕТ %s: бой %d арена %d тик %d %s" % [what, m, z.rules.arena, z.tick, info])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for m in range(int(a[0]) if a.size() > 0 else 0, int(a[1]) if a.size() > 1 else 10): _match(m)
	print("видел: ", seen)
	print("ИТОГ: всё прошло" if bad.is_empty() else "ИТОГ: ошибки %s" % bad)
	quit(int(not bad.is_empty()))

func _match(m: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = m * 7919 + 5
	var z := Weight.new({"seed": m, "arena": m % 5, "big": int(m % 1000 >= 500), "desktop": m >= 1000, "duel_mode": m >= 2000 and m < 3000, "tricks": range(8).map(func(i: int) -> int: return (m + i * 3) % 11 if m >= 3000 else -1), "trick_uses": 99, "trick_wait": 90})
	if m % 4 > 0 and m < 2000:                         # три боя из четырёх обезьяна сразу перекована: приёмы проверяются чаще
		z.players[0].forge = m % 4 - 1
		z.players[0].up[m % 4 - 1] = 3
		z.players[0].charge = 99
	var bots := []
	for i in z.PLAYERS: bots.append(WeightBot.new(i, m * 31 + i, 0.75))
	var go := Vector2i.ZERO
	var go_t := 0
	var hold := 0                                      # сколько ещё держать кнопку
	var rest := 30
	var aim := -1
	var idle := 0                                      # держу, ядро у ног, а раскрутка не идёт
	var stuck := 0
	var in_wall := [0, 0, 0, 0, 0, 0, 0, 0]
	var tied := [0, 0, 0, 0, 0, 0, 0, 0]
	var loose := false
	var owe := 0                                       # на компьютере: отпустил посреди рывка, бросок обязан быть к этому тику
	var owe_a := 0
	while not z.over:
		var me := z.players[0]
		if me.alive and me.hp < 2 and me.safe == 1 and rng.randf() < 0.8: me.hp = 3      # живёт подольше: больше случаев
		go_t -= 1
		if go_t <= 0:
			go_t = rng.randi_range(8, 70)
			go = [Vector2i.ZERO, Vector2i(100, 0), Vector2i(-100, 0), Vector2i(0, 100), Vector2i(0, -100), Vector2i(70, 70), Vector2i(-70, 70), Vector2i(70, -70)][rng.randi() % 8]
		loose = false
		if hold > 0:
			hold -= 1
			if hold == 0:
				loose = true
				rest = rng.randi_range(2, 50)
			elif rng.randf() < 0.08: aim = rng.randi() % Weight.N
		else:
			rest -= 1
			if rest <= 0:
				hold = rng.randi_range(2, 230)
				aim = -1 if rng.randf() < 0.3 else rng.randi() % Weight.N
		var had := me.core
		var was := me.aim
		var dashed := me.dash > 0
		var inp := [[go.x, go.y, int(hold > 0), aim, int(rng.randf() < 0.01), int(rng.randf() < 0.02), int(rng.randf() < 0.02), int(m >= 3000 and rng.randf() < 0.03)]]
		for i in range(1, z.PLAYERS): inp.append(bots[i].think(z))
		z.step(inp)
		for e in z.events: seen[e.e] = int(seen.get(e.e, 0)) + 1
		if me.alive:
			var c := z.cores[0]
			var busy := me.casting > 0 or me.mirror > 0 or z.events.any(func(e): return e.e == "trick" and e.p == 0)      # применяет способность: руки заняты
			var bound: bool = me.tug > 0 or me.snared > 0 or z.tricks.any(func(q): return q.has("to") and 0 in [int(q.by), int(q.to)])
			idle = idle + 1 if not busy and me.tug == 0 and me.rush == 0 and me.borne == 0 and hold > 0 and me.core < 0 and c.state == Weight.HOME and me.open == 0 and me.pull == 0 and not me.hook and me.fall == 0 and me.recover == 0 and me.dash == 0 and me.grab == 0 else 0
			if idle == 6: fail("кнопка мертва: держу, ядро у ног, раскрутки нет", z, m, "после удара %d тиков" % (z.tick - me.struck))
			if me.fall > 0 and me.core >= 0: fail("раскрутка в провале", z, m)
			if hold > 0 and me.core >= 0 and had == me.core and aim >= 0 and not me.late and me.aim != aim: fail("прицел не слушается", z, m, "%d вместо %d" % [me.aim, aim])
			if loose and not busy and had == 0 and not (z.rules.block and inp[0][4] > 0) and was >= 0 and z.cores[0].wound > int(z.rules.wind):
				var t: Array = z.events.filter(func(e): return e.e == "throw" and e.p == 0)
				var hurt: bool = z.events.any(func(e): return e.e in ["hit", "bashed"] and e.p == 0)      # толчок щитом тоже сбивает замах
				if t.is_empty() and not hurt and z.pc and (dashed or me.dash > 0 or me.open > 0) and me.late:
					owe = z.tick + maxi(me.dash, me.open) + 2
					owe_a = aim
				elif t.is_empty() and not hurt: fail("отпустил, а броска нет", z, m, "open %d late %s core %d рана %d события %s" % [me.open, me.late, me.core, z.cores[0].wound, z.events.map(func(e): return e.e)])
				elif not t.is_empty() and t[0].a != aim: fail("бросок не туда", z, m, "%d вместо %d" % [t[0].a, aim])
			if owe > 0:
				var gone: Array = z.events.filter(func(e): return e.e == "throw" and e.p == 0)
				if not gone.is_empty():
					if gone[0].a != owe_a: fail("бросок после рывка не туда", z, m, "%d вместо %d" % [gone[0].a, owe_a])
					owe = 0
				elif me.core < 0: owe = 0                    # выбили, отменил или поймал другое
				elif me.dash > 0 or me.open > 0: owe = maxi(owe, z.tick + 2)      # шатает или снова рывок: бросок ждёт и их
				elif z.tick > owe:
					fail("рывок кончился, а обещанного броска нет", z, m, "open %d dash %d late %s core %d wound %d state %d fall %d pull %d tug %d" % [me.open, me.dash, me.late, me.core, z.cores[0].wound, z.cores[0].state, me.fall, me.pull, me.tug])
					owe = 0
			var x := me.x / Weight.U + signi(go.x)
			var y := me.y / Weight.U + signi(go.y)
			var free_: bool = not bound and go != Vector2i.ZERO and (go.x == 0 or go.y == 0) and z.empty(x, y) and z.mid(y * z.W + x).x > z.x0 and z.mid(y * z.W + x).x < z.x1 and z.mid(y * z.W + x).y > z.y0 and z.mid(y * z.W + x).y < z.y1 and me.kx == 0 and me.ky == 0 and me.open == 0 and me.pull == 0 and me.tied == 0 and me.fall == 0
			stuck = stuck + 1 if free_ and absi(me.vx) + absi(me.vy) < 20 else 0
			if stuck == 40: fail("дорога свободна, а боец стоит", z, m, "(%d %d) ход %s" % [me.x, me.y, go])
		for p in z.players:
			if not p.alive and p.wreck <= 0: continue
			in_wall[p.id] = in_wall[p.id] + 1 if z.solid(z.cells[z.cell(clampi(p.x, 0, z.W * Weight.U - 1), clampi(p.y, 0, z.H * Weight.U - 1))]) else 0
			if in_wall[p.id] == 15: fail("боец внутри колонны или стены", z, m, "п%d (%d %d) жив %s" % [p.id, p.x, p.y, p.alive])
			if p.fall > 0: continue                          # цепь тащит из провала
			if p.x < z.x0 - 4000 or p.x > z.x1 + 4000 or p.y < z.y0 - 4000 or p.y > z.y1 + 4000: fail("боец за бортом", z, m, "п%d (%d %d)" % [p.id, p.x, p.y])
		for p in z.players:
			tied[p.id] = tied[p.id] + 1 if p.alive and p.tied > 0 else 0
			if tied[p.id] == int(z.rules.whiff) + 3: fail("цепь держит дольше положенного", z, m, "п%d" % p.id)
			if p.forge >= 0 and p.up[p.forge] != 3 or p.up.count(3) > 1: fail("перековано не то", z, m, "п%d %s" % [p.id, p.up])
		for c in z.cores:
			if c.state != Weight.DRAG and (c.x < z.x0 - 9000 or c.x > z.x1 + 9000 or c.y < z.y0 - 9000 or c.y > z.y1 + 9000): fail("ядро за бортом", z, m, "%d (%d %d) состояние %d" % [c.id, c.x, c.y, c.state])
			if c.state == Weight.HOLD and z.players[c.by].core != c.id: fail("ядро в чужих руках", z, m)
