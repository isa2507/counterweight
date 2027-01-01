extends SceneTree
## dance.gd папка имя : все танцы на арене лентой кадров и лист магазина
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	WeightView.PC = true
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "1", "seed": "40"}
	root.add_child(g)
	for i in 5: await process_frame
	var l: WeightLadder = g.ladder
	l.keep = false; l.coins = 235; l.skins = ["dance_2", "dance_6"]
	var m: WeightMenu = g.hud.menu
	for q: Array in [[7, 0], [4, 5]]:
		m.shelf = 3; m.open("shop"); m.trial = q[0]; l.hero = q[1]; l.ball = q[1]
		for i in 30: await process_frame
		root.get_texture().get_image().save_png("%s/%s_shop%d.png" % [u[0], u[1], q[0]])
	l.full = true
	m.close()
	g.start(4)
	g.view.cast = [0, 6]; g.view.balls = [0, 6]
	g.set_physics_process(false)
	for i in 3: await process_frame
	g.view.prev = g.view.cur
	for k in 8:
		g.view.jigs.clear()
		g.view.dance(0, k); g.view.dance(1, (k + 3) % 8)
		for n in 4:
			g.view.jigs[0][1] = g.view.clock - [0.45, 0.62, 0.95, 1.3][n]; g.view.jigs[1][1] = g.view.clock - [0.45, 0.62, 0.95, 1.3][n]
			for i in 2: await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d%d.png" % [u[0], u[1], k, n])
	quit()
