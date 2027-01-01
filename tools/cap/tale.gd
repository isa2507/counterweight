extends SceneTree
## tale.gd папка : листы Литейщика перед залами кампании
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for n in 5:
		var g: Node = load("res://weight/main.tscn").instantiate()
		root.add_child(g)
		for i in 4: await process_frame
		g.ladder.keep = false
		g.ladder.taught = [] if n < 4 else ["tale0"]
		g.ladder.sunk = 0
		g.ladder.drill = true
		g.opt = {"room": str(n % 4 + 1), "intro": "1"}
		g._descend()
		for i in 40: await process_frame
		root.get_texture().get_image().save_png("%s/tale_%d.png" % [dir, n])
		g.queue_free()
		await process_frame
	quit()
