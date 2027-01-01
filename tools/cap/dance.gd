extends SceneTree
## dance.gd папка имя : вкладка ТАНЦЫ у бойца, магазин и все танцы на арене
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	WeightView.PC = true
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "1", "seed": "40"}
	root.add_child(g)
	for i in 5: await process_frame
	var l: WeightLadder = g.ladder
	l.keep = false; l.coins = 235; l.skins = []; l.hero = 0; l.ball = 0
	var m: WeightMenu = g.hud.menu
	var snap := func(name: String) -> void: root.get_texture().get_image().save_png("%s/%s_%s.png" % [u[0], u[1], name])
	m.part = 3; m.open("looks")
	for i in 60: await process_frame
	snap.call("looks")
	l.hero = 1; l.ball = 1
	m.shelf = 3; m.open("shop"); m.trial = 1
	for i in 60: await process_frame
	snap.call("shop")
	l.full = true
	m.close()
	g.start(4)
	g.view.cast = [0, 3]; g.view.balls = [0, 3]
	g.set_physics_process(false)
	for i in 3: await process_frame
	g.view.prev = g.view.cur
	for k in Dance.COUNT:
		g.view.jigs.clear()
		g.view.dance(0, k); g.view.dance(1, (k + 1) % Dance.COUNT)
		for i in 20: await process_frame
		for n in 2:
			for i: int in g.view.jigs: g.view.jigs[i][1] = g.view.clock - [0.62, 1.1][n]
			for i in 2: await process_frame
			snap.call("%d%d" % [k, n])
	quit()
