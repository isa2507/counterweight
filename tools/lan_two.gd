extends SceneTree
## Настоящая игра против настоящей игры на одном компьютере, за бойцов боты: tools/lan_two.sh папка
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var as_host := u[0] == "host"
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"auto": "", "lan": u[0]}
	root.add_child(g)
	for i in 5: await process_frame
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	g.ladder.hero = 1 if as_host else 2
	g.hud.menu.ladder = g.ladder
	g.hud.menu.open("modes")
	await _shot(g, u, "1_modes")
	g.hud.menu._tap("lan")
	await _shot(g, u, "2_lan")
	g._go("lan_host" if as_host else "lan_join")
	if as_host: await _shot(g, u, "3_wait")
	var t := Time.get_ticks_msec()
	while g.link.state != WeightLink.READY and Time.get_ticks_msec() - t < 15000: await process_frame
	await _shot(g, u, "4_ready")
	t = Time.get_ticks_msec()
	while as_host and Time.get_ticks_msec() - t < 1500: await process_frame
	if as_host: g._go("lan_go")
	while g.link.playing == 0 and Time.get_ticks_msec() - t < 15000: await process_frame
	while g.sim.tick < 200 and g.link.playing > 0: await process_frame
	await _shot(g, u, "5_fight")
	Engine.physics_ticks_per_second = 300
	Engine.max_physics_steps_per_frame = 40
	t = Time.get_ticks_msec()
	while g.link.playing > 0 and Time.get_ticks_msec() - t < 70000: await process_frame
	await _shot(g, u, "6_end")
	print("LAN конец: %s, шагов %d, раунд %d, %s" % [g.hud.menu.lan_last, g.link.step, g.duel_round, g.link.why])
	quit()

func _shot(g: Node, u: PackedStringArray, n: String) -> void:
	if u.size() < 2: return
	for i in 30: await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [u[1], u[0], n])
