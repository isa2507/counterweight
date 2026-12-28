extends SceneTree
## Лист персонажа: godot -s tests/look.gd -- <файл.png> <образы|анимации|поворот>
func _init() -> void:
	_go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	Studio.light(world, Color("8fd3ea"), false)
	var cam := Camera3D.new()
	cam.fov = 24
	world.add_child(cam)
	var kind := a[1] if a.size() > 1 else "образы"
	var hs: Array[Hero] = []
	var poses := ["idle", "run", "fly", "stun", "fall", "win", "lose", "wave"]
	var n := 8 if kind == "анимации" else 4
	var cols := 4
	for i in n:
		var h := Hero.new()
		world.add_child(h)
		h.stand.rotation_degrees.x = 0.0          # здесь камера смотрит прямо, а не сверху
		h.dress(Wardrobe.TEAM[0 if kind == "поворот" else i % 4])
		h.position = Vector3((i % cols - 1.5) * 1.35, 0, 0) + Vector3(0, -1.75 * (i / cols), 0)
		h.spin.rotation.y = [0.0, 0.7, PI / 2, PI][i] if kind == "поворот" else 0.35 - 0.2 * (i % cols)
		h.yaw = h.spin.rotation.y
		hs.append(h)
	cam.position = Vector3(0, 1.9, 7.6) if n == 4 else Vector3(0, 0.6, 11.5)
	cam.look_at(Vector3(0, 0.78, 0) if n == 4 else Vector3(0, -0.15, 0))
	for f in 14:
		for i in n:
			if kind == "анимации":
				hs[i].mode = poses[i]
				hs[i].mode_t = 0.0
				hs[i].moving = poses[i] == "run"
				if poses[i] == "run": hs[i].mode = "walk"
				if poses[i] == "fall": hs[i].mode = "fall"; hs[i].play("fall")
				if poses[i] == "idle": hs[i].mode = "walk"
			hs[i].blink = 2.0
			hs[i].animate(0.043)
	for f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
