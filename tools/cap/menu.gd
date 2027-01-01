extends SceneTree
## menu.gd папка имя экраны(через запятую) ранг : экраны меню
var g: Node
func snap(path: String) -> void:
	for i in 4: await process_frame
	g.hud.menu.queue_redraw()
	for i in 3: await process_frame
	root.get_texture().get_image().save_png(path)
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	g = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	var l: WeightLadder = g.ladder
	l.keep = false
	for k in ["drill", "dash", "edge", "eight"]: l.set(k, true)
	l.rank = int(u[3]); l.points = WeightLadder.RANKS[l.rank][0] + 25; l.peak = l.points; l.arena = WeightLadder.HOME[WeightLadder.league(l.rank)]
	l.coins = 235; l.chests = 7; l.fights = 41; l.wins = 9; l.taken = [5, 2, 1, 0, 3, 0, 0, 0]
	l.skins = ["hero_3", "trick_2", "trick_9"]; l.trick = 2; l.hero = 0; l.ball = 0
	var m: WeightMenu = g.hud.menu
	m.calm = true
	for s in u[2].split(","):
		var a := s.split(":")
		match a[0]:
			"looks":
				m.open("looks"); m.part = int(a[1])
			"shop":
				m.shelf = 0; m.open("shop"); m.trial = int(a[1])
				if a.size() > 2: l.coins = int(a[2])
			"chest0":
				m.calm = false; m.loot = "coins_30"; m.haul = []; m.open("chest"); m.loot_t = 0.05; m.set_process(false)
			"chest": 
				m.set_process(true); m.calm = true; m.loot = a[1]; m.haul = [7, 185, [4]]; m.open("chest"); m.loot_t = 3.0
			"result":
				m.mode = 1; m.head = "Победа"; m.match_stats = {"kills": 2, "hits": 17, "throws": 44, "dodges": 6, "catches": 1, "tries": 3}
				m.won = l.result(1, [0, 3], -1); m.open("result")
			"delve":
				m.mode = 5; m.match_stats = {"kills": 7, "hits": 31, "throws": 70, "time": 260}; m.delve = {"rooms": int(a[1]), "won": a[1] == "4", "first": a[1] == "4", "coins": 150, "best": true}; l.sunk = int(a[1]) / 4; m.open("result")
			"league":
				m.open("league"); m.page_ = int(a[1])
			"feats":
				m.shelf = 1; m.open("shop"); m.trial = int(a[1])
			"stash":
				m.shelf = 2; m.open("shop")
			"mode":
				m.pick = int(a[1]); m.open("home")
			"rise":
				m.won = {"rank_from": int(a[1]) - 1, "rank_to": int(a[1])}; m.open("rise")
			"duel":
				m.pick = 1; m.open("home")
			_:
				m.pick = 0; m.open(a[0])
		await snap("%s/%s_%s.png" % [u[0], u[1], s.replace(":", "")])
	quit()
