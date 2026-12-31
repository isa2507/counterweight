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
	Tall.on = false
	print("SHOT ", path)
	for i in 3: await process_frame
	print("END")
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	g = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "1", "seed": "40"}
	root.add_child(g)
	Tall.on = false
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false        # ждём без рисования: нужен --fixed-fps
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g.start(1, false)
	g.wait = 0
	g.set_physics_process(false)
	s = Weight.new({"desktop": true, "seed": 40, "arena": 1, "map": 1, "big": 2, "spawn_shift": Weight.spawn_shift(40)})
	g.sim = s
	var v: WeightView = g.view
	if "ZOOM" in v: v.ZOOM = float(u[2])
	v.me = 0
	v.helms = [int(u[3]), 1, 2, 3, 5, 4, 6, 7]
	v.suits = [int(u[4]), 2, 1, 3, 2, 3, 1, 4]
	v.metals = [0, 0, 0, 0, 0, 8, 8, 8]
	v.balls = [int(u[5]), 0, 1, 2, 3, 0, 0, 0]
	v.cloths = [int(u[6]), 0, 1, 2, 3, 0, 0, 0]
	Tall.on = false
	for q in u[2 + 6].split(",") if u.size() > 8 else []: v.heroes[int(q.split(":")[0])] = q.split(":")[1]
	v.start(s)
	g.hud.sim = s
	g.hud.desk = true
	g.hud.hint = ""
	g.set_process(false)
	at(0, 26.0, 14.8); at(1, 3.0, 12.3); at(2, 36.0, 12.3); at(3, 3.0, 8.0); at(4, 36.0, 17.0); at(5, 3.0, 3.0); at(6, 36.0, 3.0); at(7, 3.0, 20.0)
	s.cells[13 * s.W + 27] = s.cells[13 * s.W + 27]
	s.cells[17 * s.W + 27] = Weight.BOILER
	s.cells[10 * s.W + 20] = Weight.BOILER
	s.players[1].wear = 1; s.players[1].wear_t = 200
	s.players[2].hp = 3; s.players[1].hp = 4; s.players[3].hp = 2; s.players[0].hp = 4
	# [имя, сколько тиков, что жмёт игрок (по номеру тика внутри отрезка)]
	var A := func(d: float) -> int: return int(round(d / 360.0 * Weight.N)) % Weight.N
	var run := [["stoit", 40, func(t: int) -> Array: return [0, 0, 0, A.call(60), 0, 0, 0, 0], 60.0],
		["bezhit", 34, func(t: int) -> Array: return [70, 70, 0, A.call(45), 0, 0, 0, 0], 45.0],
		["zamah", 46, func(t: int) -> Array: return [0, 0, 1, A.call(20), 0, 0, 0, 0], 20.0],
		["smert", 60, func(t: int) -> Array: return [0, 0, 1, A.call(20), 0, 0, 0, 0], 20.0],
		["udar", 5, func(t: int) -> Array: return [0, 0, 0, A.call(20), 0, 0, 0, 0], 20.0],
		["otdyh", 150, func(t: int) -> Array: return [0, 0, 0, A.call(120), 0, 0, 0, 0], 120.0],
		["blok", 14, func(t: int) -> Array: return [0, 0, 0, A.call(120), 1, 0, 0, 0], 120.0],
		["spinoy", 40, func(t: int) -> Array: return [0, -70, 0, A.call(270), 0, 0, 0, 0], 270.0]]
	for r: Array in run:
		for t in int(r[1]):
			var inp := []
			for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
			inp[0] = r[2].call(t)
			for i in range(1, 8): s.players[i].safe = 0
			v.gaze = Vector2.from_angle(deg_to_rad(r[3]))
			s.step(inp)
			v.sync()
			await process_frame
		v.clock = 3.0
		await shot("%s/%s_%s.png" % [u[0], u[1], r[0]])
		var fo: Rect2 = v.focus
		print("POS ", r[0], " ", (s.players[0].x / float(U) - fo.position.x) / fo.size.x, " ", (s.players[0].y / float(U) - fo.position.y) / fo.size.y, " ", fo)
	quit()
