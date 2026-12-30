extends SceneTree
## Разминка проходима: «ученик» с руками бота выполняет её шаги в настоящей сцене. godot --headless -s tests/weight_drill.gd
func _initialize() -> void:
	var bad := 0
	var a := OS.get_cmdline_user_args()
	for n in range(int(a[0]) if a.size() > 0 else 0, int(a[1]) if a.size() > 1 else 3):
		seed(n)
		var g: Node = load("res://weight/main.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g.ladder.keep = false
		g.set_physics_process(false)
		g.opt["classic"] = "1"                         # старые правила: их разминка тоже должна работать
		g.start(0)
		g.wait = 0
		var b := WeightBot.new(0, 100 + n, 1.0)
		var log := []
		var was := 0
		var see := 0
		var t := 0
		var t0 := Time.get_ticks_msec()
		while g.lesson <= g.LAST and t < 60 * 240 and Time.get_ticks_msec() - t0 < 25000:
			t += 1
			var z: Weight = g.sim
			var me := z.players[0]
			var inp := []
			b.brave_ = 5.0 if g.lesson == g.LAST else 0.0
			b.grabs = g.lesson == g.LAST
			for i in 4: inp.append((b if i == 0 else g.bots[i]).think(z))
			if g.lesson == g.LAST: inp[0][2] = 0        # ждёт урока: сам не нападает
			if g.lesson == g.DODGE:                    # стоит; увидел бросок и через 0,25 с коротко тапнул
				see = see + 1 if z.incoming(me, 60) >= 0 else 0
				inp[0] = [0, 0, int(see >= 15 and see < 19), -1, 0, 0]
			if g.lesson == g.DODGE + 1:                # ждёт яркого круга, через 0,1 с тапает, а вернувшееся раскалённым сразу бросает
				if see > 0 or z.parry(me) == 2: see = see + 1 if see < 19 else 0
				else: see = 0
				inp[0] = [0, 0, int(see >= 6 and see < 10), -1, 0, 0]
				if z.cores[0].warm > 0 and z.cores[0].state == Weight.HOME or me.core == 0 and z.cores[0].wound < 15 and see == 0: inp[0] = [0, 0, 1, 0, 0, 0]
				elif me.core == 0 and see == 0: inp[0] = [0, 0, 0, 0, 0, 0]
			if g.lesson == 3: inp[0][5] = int(z.can_pull(me))
			z.step(inp)
			for p in z.players:
				if p.hp < z.rules.hp and p.safe == 1: p.hp = z.rules.hp
				if p.id != 0 and not p.alive and z.tick - p.struck > 150: z.rise(p.id)
			g._react()
			g._teach()
			if not me.alive:
				log.append("выбит на %d с" % (t / 60)); break
			if g.lesson != was:
				log.append("%d: %d с" % [was + 1, t / 60])
				was = g.lesson
		var ok: bool = g.lesson > g.LAST
		print("OK   " if ok else "НЕТ  ", "разминка ", n, " ", log, "" if ok else " застрял на шаге %d" % (g.lesson + 1))
		bad += int(not ok)
		g.queue_free()
		await process_frame
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(int(bad > 0))
