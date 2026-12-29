extends SceneTree
## «Обезьяна» вместо человека: случайно ходит, целится, бросает, отбирает и подтягивается против трёх ботов на всех аренах.
## Каждый тик проверяем, что управление слушается, а бойцы и ядра не попадают в невозможные места.
## godot --headless -s tests/weight_monkey.gd -- <с боя> <по бой>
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
	var z := Weight.new({"seed": m, "arena": m % 5})
	var bots := []
	for i in 4: bots.append(WeightBot.new(i, m * 31 + i, 0.75))
	var go := Vector2i.ZERO
	var go_t := 0
	var hold := 0                                      # сколько ещё держать кнопку
	var rest := 30
	var aim := -1
	var idle := 0                                      # держу, ядро у ног, а раскрутка не идёт
	var stuck := 0
	var in_wall := [0, 0, 0, 0]
	var fly := [0, 0, 0, 0]                            # сколько летит на чужой цепи
	var numb := [0, 0, 0, 0]                           # сколько оглушён подряд
	var tied := [0, 0, 0, 0]
	var lost := [0, 0, 0, 0]
	var loose := false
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
		var inp := [[go.x, go.y, int(hold > 0), aim, int(rng.randf() < 0.01), int(rng.randf() < 0.02)]]
		for i in range(1, 4): inp.append(bots[i].think(z))
		z.step(inp)
		for e in z.events: seen[e.e] = int(seen.get(e.e, 0)) + 1
		if me.alive:
			var c := z.cores[0]
			idle = idle + 1 if hold > 0 and me.core < 0 and c.state == Weight.HOME and me.open == 0 and me.pull == 0 and not me.hook and me.daze == 0 and me.sling == 0 else 0
			if idle == 6: fail("кнопка мертва: держу, ядро у ног, раскрутки нет", z, m, "после удара %d тиков" % (z.tick - me.struck))
			if hold > 0 and me.core >= 0 and had == me.core and aim >= 0 and not me.late and me.aim != aim: fail("прицел не слушается", z, m, "%d вместо %d" % [me.aim, aim])
			if loose and had == 0 and was >= 0 and z.cores[0].wound > int(z.rules.wind):
				var t: Array = z.events.filter(func(e): return e.e == "throw" and e.p == 0)
				var hurt: bool = z.events.any(func(e): return e.e == "hit" and e.p == 0)
				if t.is_empty() and not hurt: fail("отпустил, а броска нет", z, m, "open %d late %s core %d рана %d события %s" % [me.open, me.late, me.core, z.cores[0].wound, z.events.map(func(e): return e.e)])
				elif not t.is_empty() and t[0].a != aim: fail("бросок не туда", z, m, "%d вместо %d" % [t[0].a, aim])
			var x := me.x / Weight.U + signi(go.x)
			var y := me.y / Weight.U + signi(go.y)
			var free_: bool = go != Vector2i.ZERO and (go.x == 0 or go.y == 0) and z.empty(x, y) and Weight.mid(y * Weight.W + x).x > z.x0 and Weight.mid(y * Weight.W + x).x < z.x1 and Weight.mid(y * Weight.W + x).y > z.y0 and Weight.mid(y * Weight.W + x).y < z.y1 and me.kx == 0 and me.ky == 0 and me.open == 0 and me.pull == 0 and me.grip < 0 and me.sling == 0
			stuck = stuck + 1 if free_ and absi(me.vx) + absi(me.vy) < 20 else 0
			if stuck == 40: fail("дорога свободна, а боец стоит", z, m, "(%d %d) ход %s" % [me.x, me.y, go])
		for p in z.players:
			if not p.alive and p.wreck <= 0: continue
			in_wall[p.id] = in_wall[p.id] + 1 if z.solid(z.cells[Weight.cell(clampi(p.x, 0, 149999), clampi(p.y, 0, 89999))]) else 0
			if in_wall[p.id] == 15: fail("боец внутри колонны или стены", z, m, "п%d (%d %d) жив %s" % [p.id, p.x, p.y, p.alive])
			if p.x < z.x0 - 4000 or p.x > z.x1 + 4000 or p.y < z.y0 - 4000 or p.y > z.y1 + 4000: fail("боец за бортом", z, m, "п%d (%d %d)" % [p.id, p.x, p.y])
		for p in z.players:
			if p.prey >= 0 and (not p.alive or not z.players[p.prey].alive or z.players[p.prey].grip != p.id or z.cores[p.id].state != Weight.CLING): fail("держит того, кто не на цепи", z, m, "п%d жив %s, у врага держатель %d, ядро %d" % [p.id, p.alive, z.players[p.prey].grip, z.cores[p.id].state])
			if p.grip >= 0 and (not p.alive or z.players[p.grip].prey != p.id): fail("на цепи, а никто не держит", z, m, "п%d" % p.id)
			fly[p.id] = fly[p.id] + 1 if p.alive and p.sling > 0 else 0
			numb[p.id] = numb[p.id] + 1 if p.alive and p.daze > 0 else 0
			tied[p.id] = tied[p.id] + 1 if p.alive and p.grip >= 0 else 0
			if fly[p.id] == 60: fail("летит дольше секунды", z, m, "п%d" % p.id)
			if numb[p.id] == int(z.rules.daze) + 2: fail("оглушён дольше положенного", z, m, "п%d" % p.id)
			if tied[p.id] == int(z.rules.grip) + 3: fail("на цепи дольше положенного", z, m, "п%d" % p.id)
		for c in z.cores:
			lost[c.id] = lost[c.id] + 1 if c.state == Weight.CLING and (not z.players[c.by].alive or (z.players[c.on].grip != c.by and z.players[c.on].sling == 0)) else 0
			if lost[c.id] == 2: fail("ядро висит ни на ком", z, m, "%d на %d" % [c.id, c.on])
			if c.x < z.x0 - 9000 or c.x > z.x1 + 9000 or c.y < z.y0 - 9000 or c.y > z.y1 + 9000: fail("ядро за бортом", z, m, "%d (%d %d) состояние %d" % [c.id, c.x, c.y, c.state])
			if c.state == Weight.HOLD and z.players[c.by].core != c.id: fail("ядро в чужих руках", z, m)
