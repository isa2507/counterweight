extends SceneTree
## расход видеопамяти, вызовов рисования и времени скриптов на кадр в настоящем бою
func _initialize() -> void:
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "1", "seed": "40"}
	var t0 := Time.get_ticks_msec()
	root.add_child(g)
	for i in 5: await process_frame
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	var rest := 0; var big := 0; var l0 := Time.get_ticks_usec()
	while WeightView.brew.size() > 0 or rest < 30:
		await process_frame
		rest += 1; big = maxi(big, Time.get_ticks_usec() - l0); l0 = Time.get_ticks_usec()
		if rest > 900: break
	print("ЗАМЕР в меню всё прочитано за %d мс, худший кадр меню %d мс" % [Time.get_ticks_msec() - t0, big / 1000])
	var t1 := Time.get_ticks_msec()
	g.start(1, false)
	await process_frame
	var t2 := Time.get_ticks_msec()
	var calls := []; var pt := []; var worst := 0
	var last := Time.get_ticks_usec()
	for i in 420:
		g.hud.active = false
		await process_frame
		var now := Time.get_ticks_usec()
		if i > 200:
			calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			pt.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			worst = maxi(worst, now - last)
		last = now
	calls.sort(); pt.sort()
	print("ЗАМЕР старт меню %d мс, вход в бой %d мс, вызовов %d (макс %d), кадр %.1f мс (95%% %.1f), худший %d мс, текстуры %d МБ" % [t1 - t0, t2 - t1, calls[calls.size() / 2], calls[-1], pt[pt.size() / 2], pt[pt.size() * 95 / 100], worst / 1000, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576])
	quit()
