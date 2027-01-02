extends SceneTree
## rep.gd папка имя : просмотр повтора
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false      # рисуем только перед снимком, нужен --fixed-fps
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.ladder.keep = false
	g.set_physics_process(false)
	g.opt["auto"] = "1"
	g.opt["seed"] = "101"
	g.start(2)
	for i in 700: g._physics_process(1.0 / 60)
	g._finish(3)
	g._go("replay")
	await process_frame
	g.replay_viewer.seek(360, false)
	for n in 300: await process_frame
	RenderingServer.render_loop_enabled = true
	for n in 6: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [u[0], u[1]])
	quit()
