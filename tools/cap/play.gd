extends SceneTree
## play.gd папка имя арена кто тики(через запятую) : настоящий бой ботов, кадры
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
	while not want.is_empty() and not g.sim.over:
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
