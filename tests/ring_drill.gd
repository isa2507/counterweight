extends SceneTree
## Новая разминка проходима: «ученик» выполняет восемь её шагов в настоящей сцене. godot --headless -s tests/ring_drill.gd -- [с какого] [по какое]
func _initialize() -> void:
	var bad := 0
	var a := OS.get_cmdline_user_args()
	for n in range(int(a[0]) if a.size() > 0 else 0, int(a[1]) if a.size() > 1 else 3):
		seed(n)
		var g: Node = load("res://weight/main.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g.ladder.keep = false
		g.hud.menu.sfx_on=false;g.hud.menu.music_on=false
		g.set_physics_process(false)
		g.start(0, true)
		g.wait = 0
		var b := RingBot.new(0, 100 + n, 1.0)
		b.sleep = 0
		var log := []
		var was := 0
		var t := 0
		var t0 := Time.get_ticks_msec()
		while g.lesson <= g.DRILL_LAST and t < 60 * 300 and Time.get_ticks_msec() - t0 < 25000:
			t += 1
			var z: Ring = g.sim
			var me := z.players[0]
			b.dashes = g.lesson != 4
			b.grabs = g.lesson == 7
			b.brave_ = 9.0 if g.lesson == 7 else 0.0
			b.parry_ = 9.0 if g.lesson == 4 else 0.0
			var inp := []
			for i in 4: inp.append((b if i == 0 else g.bots[i]).think(z))
			match g.lesson:
				3: if t % 60 == 0 and me.fall == 0: inp[0] = [int(signf(7 * Weight.U - me.x)) * 100, 0, 0, -1, 0, 0, 1]
				5:                                         # бросил, дошёл до края, рванулся наружу, вытянулся цепью
					var c := z.cores[0]
					if me.fall == 0 and c.state == Weight.LIE and z.can_dash(me):
						var out := Vector2(-1 if me.x < 7.5 * Weight.U else 1, 0)
						var step: bool = z.under(me.x + int(out.x * 9000), me.y)
						inp[0] = [int(out.x * 100), 0, 0, -1, 0, 0, int(not step)]
				7: inp[0][2] = 0
			z.step(inp)
			for p in z.players: p.hp = z.rules.hp
			g._react()
			g._teach()
			if g.lesson != was:
				log.append("%d: %d с" % [was + 1, t / 60])
				was = g.lesson
		var ok: bool = g.lesson > g.DRILL_LAST
		print("OK   " if ok else "НЕТ  ", "разминка ", n, " ", log, "" if ok else " застрял на шаге %d" % (g.lesson + 1))
		bad += int(not ok)
		g.queue_free()
		await process_frame
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(int(bad > 0))
