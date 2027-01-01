extends SceneTree
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.ladder.keep = false
	var m: WeightMenu = g.hud.menu
	m.calm = true
	for tab in ["controls", "display"]:
		m.settings_tab = tab; m.open("settings")
		for i in 20: await process_frame
		root.get_texture().get_image().save_png(u[0] + "/set_" + tab + ".png")
	for id in ["trick_16", "trip"]:
		var all := WeightLessons.all()
		m.open("home")
		for i in 3: await process_frame
		for n in all.size():
			if all[n].id == id: m.topic = n
		if m.school != null: m.school.show_(all[m.topic])
		m.open("school")
		for i in 130: await process_frame
		root.get_texture().get_image().save_png(u[0] + "/les_" + id + ".png")
	quit()
