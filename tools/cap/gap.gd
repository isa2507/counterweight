extends SceneTree
## Постановочная сцена для сравнения видов: stage2.gd папка имя высота_кадра
const U := 10000
var g: Node
var s: Weight
func at(i: int, x: float, y: float) -> void:
	var p := s.players[i]
	p.x = int(x * U); p.y = int(y * U)
	var c := s.cores[i]
	c.x = p.x; c.y = p.y + 4000
	c.state = Weight.HOME; c.by = i
func shot(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	print("SHOT ", path)
	for i in 3: await process_frame
	print("END")
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	g = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": u[4], "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false        # ждём без рисования: нужен --fixed-fps
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g.start(1, false)
	g.wait = 0
	g.set_physics_process(false)
	s = Weight.new({"desktop": true, "seed": 40, "arena": int(u[4]), "map": 1, "big": 2, "spawn_shift": Weight.spawn_shift(40)})
	g.sim = s
	var v: WeightView = g.view
	if "ZOOM" in v: v.ZOOM = float(u[2])
	v.me = 0
	v.cast = [int(u[3]), 1, 2, 3, 4, 5, 6, 7]
	if int(u[3]) > 0: v.cast[int(u[3])] = 0
	v.balls = v.cast.duplicate()
	v.start(s)
	g.hud.sim = s
	g.hud.desk = true
	g.hud.hint = ""
	g.set_process(false)
	at(0, 24.35, 14.0); at(1, 28.35, 12.3); at(2, 19.4, 12.3); at(3, 31.2, 10.9); at(4, 17.7, 13.55); at(5, 3.0, 3.0); at(6, 36.0, 3.0); at(7, 3.0, 20.0)
	s.cells[13 * s.W + 27] = s.cells[13 * s.W + 27]
	s.cells[17 * s.W + 27] = Weight.BOILER
	s.cells[10 * s.W + 20] = Weight.BOILER
	s.players[1].wear = 1; s.players[1].wear_t = 200
	s.players[2].hp = 3; s.players[1].hp = 4; s.players[3].hp = 2; s.players[0].hp = 4
	var T := 176
	var ang := func(a: int, b: int) -> int: return Weight.angle(s.players[b].x - s.players[a].x, s.players[b].y - s.players[a].y)
	for t in T:
		var inp := []
		for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
		inp[0] = [18, 0, 1 if t > T - 74 else 0, ang.call(0, 1), 0, 0, 0, 0]
		if t <= T - 74: inp[0][0] = 0
		inp[1] = [0, 0, 0, ang.call(1, 0), 1 if t > T - 14 else 0, 0, 0, 0]
		inp[2] = [0, 0, 1 if t > T - 88 and t < T - 16 else 0, ang.call(2, 0), 0, 0, 0, 0]
		inp[3] = [0, 0, 1, ang.call(3, 0) + 60, 0, 0, 0, 0]
		inp[4] = [60 if t > T - 30 else 0, 0, 0, 0, 0, 0, 0, 0]
		for i in range(1, 5): s.players[i].safe = 0
		v.gaze = Vector2(s.players[1].x - s.players[0].x, s.players[1].y - s.players[0].y) / U
		s.step(inp)
		v.sync()
		await process_frame
	s.players[1].gap = 50; s.players[1].grab = 0; s.players[0].heated = 90; v.sync()
	v.clock = 3.0
	await shot("%s/%s_now.png" % [u[0], u[1]])
	quit()
