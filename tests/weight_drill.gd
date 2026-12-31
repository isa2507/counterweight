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
		g.start(0)
		g.wait = 0
		var b := WeightBot.new(0, 100 + n, 1.0)
		var log := []
		var was := 0
		var see := 0
		var t := 0
		var t0 := Time.get_ticks_msec()
		var last: int = g.PC_LAST if g.sim.rules.block else g.LAST
		while g.lesson <= last and t < 60 * 240 and Time.get_ticks_msec() - t0 < 25000:
			t += 1
			var z: Weight = g.sim
			var me := z.players[0]
			var inp := []
			b.brave_ = 5.0 if g.lesson == last else 0.0
			b.grabs = g.lesson == last
			for i in 4: inp.append((b if i == 0 else g.bots[i]).think(z))
			b.dashes = false                           # рывок, блок и сбивание делает сам урок
			b.honest = true
			if z.rules.block: _pupil(g.lesson, z, me, inp, n % 3 == 1)
			elif g.lesson == g.LAST: inp[0][2] = 0      # ждёт урока: сам не нападает
			elif g.lesson == g.DODGE:                    # стоит; увидел бросок и, когда ядро рядом, рванулся вбок
				inp[0] = [0, 100 if me.y < 45000 else -100, 0, -1, 0, 0, 1] if z.incoming(me, 12) >= 0 else Weight.NONE
			elif g.lesson == g.DODGE + 1:                # увидел бросок и через 0,25 с коротко тапнул
				see = see + 1 if z.incoming(me, 60) >= 0 else 0
				inp[0] = [0, 0, int(see >= 15 and see < 19), -1, 0, 0, 0]
			if g.lesson == (4 if z.rules.block else 3): inp[0][5] = int(z.can_pull(me))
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
		var ok: bool = g.lesson > last
		print("OK   " if ok else "НЕТ  ", "разминка ", n, " ", log, "" if ok else " застрял на шаге %d" % (g.lesson + 1))
		bad += int(not ok)
		g.queue_free()
		await process_frame
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(int(bad > 0))

## Ученик за мышью: держит блок навстречу ядру, уходит рывком от сильного, на последнем шаге жмёт блок в последний миг.
func _pupil(step: int, z: Weight, me: Weight.Player, inp: Array, slow: bool) -> void:
	if step == 3:                                      # смертельный: держит, пока не вырастут все зубцы
		inp[0] = [0, 0, int(me.core < 0 or z.level(z.cores[me.core].heat) < 3), me.face, 0, 0, 0]
		return
	if step < 6: return
	var i := z.incoming(me, [40, 12, 25 if slow else 4][step - 6])      # поймать можно только в последние четыре тика; медленный не поймает никогда и должен пройти на пяти блоках
	inp[0] = [0, 0, 0, -1, 0, 0, 0]
	if i < 0: return
	var c := z.cores[i]
	var to := Weight.angle(c.x - me.x, c.y - me.y)
	if step == 7: inp[0] = [0, 100 if me.y < z.H * Weight.U / 2 else -100, 0, -1, 0, 0, 1]
	else: inp[0] = [0, 0, 0, to, 1, 0, 0]
