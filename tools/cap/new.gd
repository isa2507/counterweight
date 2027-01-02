extends SceneTree
## new.gd папка имя : главный экран новичка, потом после первого урока
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.ladder.keep = false
	var m: WeightMenu = g.hud.menu
	m.calm = true
	for n in 2:
		g.ladder.drill = n > 0
		m.open("home")
		for i in 7: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [u[0], u[1], n])
	quit()
