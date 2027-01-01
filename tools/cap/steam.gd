extends SceneTree
## steam.gd папка имя арена кто тик за_сколько_до : как play.gd, но ловушки рядом с бойцом сработали за столько тиков до кадра
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	WeightView.PC = true
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": u[2], "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	g.ladder.hero = int(u[3]); g.ladder.ball = int(u[3]); g.ladder.full = true; g.ladder.rank = 6; g.ladder.points = 560; g.ladder.arena = int(u[2])
	seed(40)
	g.start(1, false)
	var want := Array(u[4].split(",")).map(func(s): return int(s))
	RenderingServer.render_loop_enabled = false
	var done_ := false
	while not want.is_empty() and not g.sim.over:
		if not done_ and g.sim.tick >= want[0] - int(u[5]):
			done_ = true
			for i in g.sim.grates: if g.view.at_cell(i).distance_to(g.view.pos(0)) < 9.0: g.sim.woken[i] = g.sim.tick
		g.hud.active = false
		await physics_frame
		if g.sim.tick >= want[0] and g.sim.players[0].alive:
			var t: int = want.pop_front()
			RenderingServer.render_loop_enabled = true
			for i in 2: await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [u[0], u[1], t])
			RenderingServer.render_loop_enabled = false
		elif not g.sim.players[0].alive: break
	quit()
