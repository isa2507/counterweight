extends SceneTree
## newtr.gd папка имя арена кто : новые способности, по кадру-двум на каждую
const U := 10000
var g: Node
var s: Weight
func at(i: int, x: float, y: float) -> void:
	var p := s.players[i]
	p.x = int(x * U); p.y = int(y * U)
	var c := s.cores[i]
	c.x = p.x; c.y = p.y + 4000; c.state = Weight.HOME; c.by = i
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	g = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": u[2], "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g.start(1, false); g.wait = 0
	g.set_physics_process(false); g.set_process(false)
	# имя, способность, цель (клетки), расстояние курсора, второе F, тики кадров, прицел
	var L := [["magnet", 12, 0, 4.0, -1, [60]], ["veil", 13, 0, 4.0, -1, [44]], ["mark", 14, 0, 4.0, 60, [50, 66]], ["carry", 15, 0, 4.0, -1, [22, 58]], ["kick", 16, 0, 4.0, -1, [22]], ["tar", 17, 0, 4.0, -1, [60]], ["ice", 18, 0, 4.0, -1, [30]], ["charge", 19, 0, 4.0, 50, [44, 56]], ["hatch", 20, -300, 3.0, 40, [75]], ["drill", 21, 0, 4.0, -1, [17]], ["aim_tar", 17, 0, 4.0, -2, [60]], ["aim_veil", 13, 0, 4.0, -2, [60]], ["tarfire", 17, 0, 4.0, -3, [44]], ["grapple", 1, 1024, 4.0, -1, [22]], ["sled", -1, 0, 4.0, -4, [14]]]
	if u.size() > 4: L = L.filter(func(w): return w[0] in u[4].split(","))
	for w: Array in L:
		s = Weight.new({"desktop": true, "seed": 40, "arena": int(u[2]), "map": 1, "big": 2, "spawn_shift": Weight.spawn_shift(40)})
		g.sim = s
		var v: WeightView = g.view
		v.me = 0
		v.cast = [int(u[3]), 1, 2, 3, 4, 5, 6, 7]
		if int(u[3]) > 0: v.cast[int(u[3])] = 0
		v.balls = v.cast.duplicate()
		v.start(s); g.hud.sim = s; g.hud.desk = true; g.hud.hint = ""
		at(0, 24.5, 14.5); at(1, 28.2, 14.3); at(2, 20.5, 12.5); at(3, 31.5, 11.5); at(4, 17.7, 16.5); at(5, 3.0, 3.0); at(6, 36.0, 3.0); at(7, 3.0, 20.0)
		for y in range(11, 18): for x in range(18, 32): if s.cells[y * s.W + x] != Weight.PILLAR: s.cells[y * s.W + x] = Weight.FREE
		if w[1] in [15, 19]: s.cells[14 * s.W + 30] = Weight.PILLAR
		if w[1] == 21: s.cells[14 * s.W + 26] = Weight.PILLAR
		if w[0] == "sled": s.cells[14 * s.W + 25] = Weight.CRATE
		if w[1] == 15: at(1, 26.4, 14.5)
		s.changed += 1
		var p := s.players[0]
		p.trick = int(w[1]); p.uses = 3; p.trick_cd = 0
		if w[1] == 16:
			s.cores[1].state = Weight.LIE; s.cores[1].t = 400; s.cores[1].x = p.x + 9000; s.cores[1].y = p.y
		var far := int(float(w[3]) * 5)
		for t in 90:
			var inp := []
			for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0, 0]); s.players[i].safe = 0
			var a: int = w[2] & 4095
			if w[4] > 0 and t >= w[4]: a = 400 if w[1] == 20 else a
			inp[0] = [90 if w[0] == "mark" and t > 10 and t < 50 else 0, 0, 0, a, 0, 0, 0, int(t == 1 and w[4] != -2 and w[1] >= 0 or t == w[4]), far]
			if w[4] == -4: inp[0][4] = 2 if t == 8 else int(t > 2 and t < 20)
			if w[1] == 13: inp[1] = [0, 0, int(t > 12 and t < 18), 2048, 0, 0, 0, 0, 0]
			if w[4] == -3 and t == 36: s.tricks.append({"k": Trick.FLAME, "by": 0, "x": s.players[1].x + 9000, "y": s.players[1].y, "seen": 0, "t": 0})
			v.gaze = Vector2.from_angle(a * TAU / 4096) * float(w[3])
			s.step(inp); v.sync()
			v.magic.plan = Trick.plan(s, p, a, far * 2000) if w[4] == -2 else {}
			await process_frame
			if t in w[5]:
				RenderingServer.render_loop_enabled = true
				for i in 2: await process_frame
				var im := root.get_texture().get_image()
				var mid: Vector2 = v.world.to_global(Vector2(26.0, 14.3)) * Vector2(im.get_size()) / root.get_visible_rect().size
				im.get_region(Rect2i(int(mid.x) - 400, int(mid.y) - 230, 800, 460)).save_png("%s/%s_%s_%d.png" % [u[0], u[1], w[0], t])
				RenderingServer.render_loop_enabled = false
	quit()
