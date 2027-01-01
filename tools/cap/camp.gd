extends SceneTree
## camp.gd папка имя зал тики : бот идёт по залу кампании, кадры
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"room": u[2], "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g._descend()
	if u.size() > 4:
		g.sim.players[1].hp = int(u[4])
		g.sim.rules.hurt = [0, 0, 0]
	var want := Array(u[3].split(",")).map(func(s): return int(s))
	RenderingServer.render_loop_enabled = false      # нужен --fixed-fps
	while not want.is_empty() and g.mode == 5:
		if g.sim.tick > 130: g.hud.active = false
		await physics_frame
		if g.sim.tick >= want[0] and g.sim.players[0].alive:
			var t: int = want.pop_front()
			g.hud.active = true
			RenderingServer.render_loop_enabled = true
			for i in 4: await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [u[0], u[1], t])
			RenderingServer.render_loop_enabled = false
	quit()
