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
	# четверо в ряд лицом вниз, ядра на цепях рядом; два заряжены
	var free: int = s.cells[14 * s.W + 26]
	for y in range(10, 20): for x in range(8, 34): s.cells[y * s.W + x] = free
	for i: int in s.grates.keys() if s.grates is Dictionary else []: if i / s.W > 9 and i / s.W < 20: s.grates.erase(i)
	var N := v.heroes.size()
	var X := []
	for i in N: X.append(21.0 + (((i - 1) if i <= N / 2 else i) - N / 2 if i > 0 else 0) * 2.05)
	for i in 8: at(i, 9.0 + i, 12.0)
	for i in N: at(i, X[i], 14.2)
	for t in 130:
		var inp := []
		for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
		for i in 8: s.players[i].safe = 0
		s.step(inp)
		v.gaze = Vector2.DOWN
		v.sync()
		await process_frame
	for i in N: at(i, X[i], 14.2)
	for i in range(N, 8): at(i, 3.0, 3.0 + i)
	for i in N: s.cores[i].state = Weight.LIE; s.cores[i].x = int((X[i] + 0.62) * U); s.cores[i].y = int(15.62 * U)
	for t in 3:
		for i in N: s.players[i].face = Weight.N / 4; s.players[i].hp = s.players[i].hp
		v.gaze = Vector2.DOWN
		v.sync()
		await process_frame
	for i in 8: v.turned[i] = PI / 2
	v.clock = 3.0
	await shot("%s/%s_now.png" % [u[0], u[1]])
	print("POS ", v.focus.position.x, " ", v.focus.position.y, " ", v.focus.size.x)
	for i in N: print("AT ", v.heroes[i], " ", X[i])
	for i in N: s.cores[i].warm = 60; s.cores[i].warm_lv = 2
	await shot("%s/%s_hot.png" % [u[0], u[1]])
	quit()
