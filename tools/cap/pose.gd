extends SceneTree
## pose.gd папка имя облики(через запятую) арена : мой боец в каждой позе, вырезка вокруг него
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": u[3], "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false        # ждём без рисования: нужен --fixed-fps
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	for look: String in u[2].split(","):
		seed(40)
		g.start(1, false)
		g.wait = 0
		g.set_physics_process(false)
		var s := Weight.new({"desktop": true, "seed": 40, "arena": int(u[3]), "map": 1, "big": 2, "spawn_shift": Weight.spawn_shift(40)})
		g.sim = s
		var v: WeightView = g.view
		v.me = 0
		v.cast = [int(look), 1, 2, 3, 4, 5, 6, 7]
		if int(look) > 0: v.cast[int(look)] = 0
		v.balls = v.cast.duplicate()
		v.start(s)
		g.hud.sim = s; g.hud.visible = false
		for i in s.cells.size():
			if s.cells[i] == Weight.CRATE: s.cells[i] = Weight.FREE
		s.changed += 1
		for i in 8:
			var p := s.players[i]
			p.x = 195000 if i == 0 else 20000 + i * 12000; p.y = 120000 if i == 0 else 20000
			s.cores[i].x = p.x; s.cores[i].y = p.y + 4000
		g.set_process(false)
		var a := 300
		var plan := {}                      # тик -> имя кадра
		for t in range(0, 460):
			var inp := []
			for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
			var m: Array = inp[0]
			m[3] = a
			if t in range(130, 160): m[0] = 90; m[1] = 40
			if t in range(190, 262): m[2] = 1            # замах и бросок на 262
			if t in range(400, 440): m[4] = 1
			s.step(inp)
			v.gaze = Vector2.from_angle(a * TAU / 4096.0) * 3.0; v.sync(); g._react(); v.gaze = Vector2.from_angle(a * TAU / 4096.0) * 3.0
			await process_frame
			var tag: String = {125: "stoit", 194: "mah0", 146: "beg1", 156: "beg2", 236: "mah", 264: "udar1", 270: "udar2", 425: "blok"}.get(t, "")
			if tag != "":
				RenderingServer.render_loop_enabled = true
				for i in 2: await process_frame
				var img := root.get_texture().get_image()
				var c: Vector2 = root.get_final_transform() * v.on_screen(v.pos(0))
				img.get_region(Rect2i(Vector2i(c) - Vector2i(170, 170), Vector2i(340, 340))).save_png("%s/%s_%s_%s.png" % [u[0], u[1], look, tag])
				RenderingServer.render_loop_enabled = false
	quit()
