extends SceneTree
## run.gd папка имя : бег вправо, разворот, остановка; кадры вокруг бойца в один ряд
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	WeightView.PC = true
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "0", "seed": "4", "map": "0"}
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder.keep = false
	g.start(2, true)
	g.start(4)
	g.wait = 0
	var s: Weight = g.sim
	for i in s.cells.size(): s.cells[i] = 0
	s.players[0].x = 40000; s.players[0].y = 50000
	s.players[1].x = 130000; s.players[1].y = 20000
	s.players[1].snared = 9999
	var shots := [3, 8, 24, 28, 32, 36, 42, 60, 64]
	var strip := Image.create(shots.size() * 260, 260, false, Image.FORMAT_RGB8)
	for t in 66:
		g.hud.stick = Vector2(1, 0) if t < 25 else Vector2(-1, 0) if t < 58 else Vector2.ZERO
		await physics_frame
		if t in shots:
			await process_frame
			await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var c: Vector2 = g.view.stand * (im.get_width() / root.get_visible_rect().size.x)
			strip.blit_rect(im, Rect2i(int(c.x) - 130, int(c.y) - 130, 258, 260), Vector2i(shots.find(t) * 260, 0))
	strip.save_png("%s/%s.png" % [u[0], u[1]])
	quit()
