extends SceneTree
## blow.gd папка имя сила(1..3) арена : один удар покадрово (каждые 2 такта), масштаб 1
const U := 10000
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": u[3], "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g.start(1, false)
	g.wait = 0
	g.set_physics_process(false)
	var s := Weight.new({"desktop": true, "seed": 40, "arena": int(u[3]), "map": 1, "big": 2, "spawn_shift": Weight.spawn_shift(40)})
	g.sim = s
	var v: WeightView = g.view
	v.me = 0; v.start(s); g.hud.sim = s; g.hud.desk = true; g.hud.hint = ""
	g.set_process(false)
	var m := s.mid(s.HUB)
	for i in 8:
		s.players[i].x = (5 + i * 3) * U if i > 1 else m.x - U * 2 + i * U * 4; s.players[i].y = 2 * U if i > 1 else m.y
		s.cores[i].x = s.players[i].x; s.cores[i].y = s.players[i].y
		for c in 9: pass
	for x in range(-6, 7): for y in range(-3, 4):
		var c := s.HUB + y * s.W + x
		s.cells[c] = Weight.FREE; s.grates.erase(c)
	s.changed += 1
	var p := int(u[2])
	var want: int = [0, 0, 3100, 7400][p]
	var hit := -1
	var n := 0
	for t in 400:
		var inp := []
		for i in 8: inp.append([0, 0, 0, 0, 0, 0, 0, 0])
		var c := s.cores[0]
		if hit < 0 and s.players[0].throws == 0: inp[0] = [0, 0, int(t < 3 or c.state == Weight.HOLD and c.heat < want), 0, 0, 0, 0, 0]
		s.step(inp)
		v.sync()
		if hit < 0 and s.events.any(func(e: Dictionary) -> bool: return e.e == "hit"): hit = t
		await process_frame
		if hit >= 0:
			if (t - hit) in [0, 1, 2, 4, 7, 12, 20]:
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.save_png("%s/%s_%d_%02d.png" % [u[0], u[1], p, t - hit]); n += 1
			if t - hit > 22: break
	quit()
