extends SceneTree
## sch.gd папка урок,урок : экран туториала
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.ladder.keep = false
	var m: WeightMenu = g.hud.menu
	m.calm = true
	var all := WeightLessons.all()
	for id in u[1].split(","):
		for n in all.size():
			if all[n].id == id: m.topic = n
		m.open("school")
		for i in 90: await process_frame
		root.get_texture().get_image().save_png(u[0] + "/" + id + ".png")
	quit()
