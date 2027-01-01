extends SceneTree
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	var g = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.ladder.keep = false; g.ladder.rank = int(u[2]); g.ladder.points = WeightLadder.RANKS[g.ladder.rank][0] + 20; g.ladder.arena = WeightLadder.HOME[WeightLadder.league(g.ladder.rank)]
	g.ladder.skins = ["trick_2"]; g.ladder.trick = 2; g.ladder.foe = g.ladder.next[1]
	g._go("fight")
	for k in [5, 60, 52, 8]:
		for i in k: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [u[0], u[1], g.wait])
	quit()
