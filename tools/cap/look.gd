extends SceneTree
## look.gd папка имя цех.png : проба вида на компьютере, постановка поверх настоящих бойцов. Цех рисует art/weight/look. В игру не входит
const U := 10000
var s: Weight
var v: WeightView
var hall: Texture2D
func at(i: int, x: float, y: float) -> void:
	var p := s.players[i]
	p.x = int(x * U); p.y = int(y * U)
	var c := s.cores[i]
	c.x = p.x; c.y = p.y + 4000
	c.state = Weight.HOME; c.by = i
func _hall(l: Node2D) -> void:
	l.draw_set_transform(Vector2.ZERO)
	l.draw_texture_rect(hall, Rect2(16, 9, 18, 11), false)
func _under(l: Node2D) -> void:                     # под бойцом: рывок дугой, клапан перед выбросом
	l.draw_set_transform(Vector2.ZERO)
	var p := s.players[0]
	var me := v.pos(0)
	WeightView.arc(l, me, 1.13, PI * 0.25, PI * 0.75, Color(0.05, 0.04, 0.05, 0.8), 0.15, 20)
	WeightView.arc(l, me, 1.13, PI * 0.75 - PI * 0.5 * 0.7, PI * 0.75, WeightView.BONE, 0.07, 20)
	var w := Vector2(22.5, 13.5)
	v.put(l, WeightView.GLOW, w, 0, 2.3, Color(1.0, 0.34, 0.08, 0.60))
	l.draw_set_transform(Vector2.ZERO)
	WeightView.hoop(l, v.atlas, w, 1.02, Color("ff7a45"), true)
	WeightView.hoop(l, v.atlas, w, 0.62, Color("ff7a45", 0.8))
	v.put(l, WeightView.GLOW, Vector2(25.5, 16.5), 0, 3.0, Color(1.0, 0.34, 0.08, 0.55))
	l.draw_set_transform(Vector2.ZERO)
func _over(l: Node2D) -> void:                      # столб пара и способность у бойца
	var c := Vector2(25.5, 16.5)
	l.draw_set_transform(Vector2.ZERO)
	for pass_ in 3:                                 # контур, тень, свет: клубы печатные, как весь рисунок
		for n in 15:
			var k := (14 - n) / 14.0
			var q := c + Vector2.from_angle(n * 2.4) * 0.92 * sqrt(k)
			var r := 0.20 + 0.13 * ((n * 7) % 5) / 4.0
			if pass_ == 0: WeightView.disc(l, v.atlas, q, r + 0.05, Color("161415"))
			elif pass_ == 1: WeightView.disc(l, v.atlas, q, r, Color("93a0ad"))
			else: WeightView.disc(l, v.atlas, q + Vector2(-0.05, -0.06), r * 0.80, Color("e9edf0"))
	for n in 4:
		var q := c + Vector2.from_angle(n * 1.6 + 0.3) * (1.28 + 0.12 * (n % 3))
		WeightView.disc(l, v.atlas, q, 0.12 + 0.02 * (n % 2), Color("161415"))
		WeightView.disc(l, v.atlas, q, 0.08 + 0.02 * (n % 2), Color("e9edf0"))
	l.draw_set_transform(Vector2.ZERO)
	var me := v.pos(0) + Vector2(-0.98, -1.12)
	WeightView.disc(l, v.atlas, me, 0.29, Color("161415"))
	WeightView.hoop(l, v.atlas, me, 0.27, WeightView.BONE)
	v.magic.icon(l, s.players[0].trick, me, 0.24, Color.WHITE)
	for n in 3:
		var q := me + Vector2.from_angle(-PI * 0.75 + (n - 1) * 0.55) * 0.38
		WeightView.disc(l, v.atlas, q, 0.075, Color("161415"))
		WeightView.disc(l, v.atlas, q, 0.05, Show.VOLT if n < 2 else Color("5a5256"))
	l.draw_set_transform(Vector2.ZERO)
func layer(f: Callable, after: String) -> void:
	var l := WeightView.Layer.new()
	l.paint = f
	l.paint_enabled = true
	v.world.add_child(l)
	v.world.move_child(l, v.layers[after].get_index() + 1)
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	WeightView.PC = true
	hall = ImageTexture.create_from_image(Image.load_from_file(u[2]))
	var g: Node = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "2", "seed": "40"}
	root.add_child(g)
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g.start(1, false)
	g.wait = 0
	g.set_physics_process(false)
	s = Weight.new({"desktop": true, "seed": 40, "arena": 2, "map": 1, "big": 2, "omens": [], "spawn_shift": Weight.spawn_shift(40)})
	g.sim = s
	for y in range(8, 21): for x in range(15, 35): s.cells[y * s.W + x] = Weight.FREE
	for r: Rect2i in [Rect2i(17, 10, 4, 2), Rect2i(29, 10, 3, 3), Rect2i(17, 16, 4, 3)]:
		for y in range(r.position.y, r.end.y): for x in range(r.position.x, r.end.x): s.cells[y * s.W + x] = Weight.PILLAR
	for q: Vector2i in [Vector2i(28, 15), Vector2i(28, 16), Vector2i(29, 16), Vector2i(24, 12)]: s.cells[q.y * s.W + q.x] = Weight.CRATE
	s.grates.clear(); s.forges.clear(); s.ice.clear()
	v = g.view
	v.tactical = true
	v.me = 0
	v.cast = [0, 1, 2, 3, 4, 5, 6, 7]
	v.balls = v.cast.duplicate()
	v.start(s)
	v.lens = Rect2(16.7, 9.75, 16.6, 9.34)
	v.layers.blocks.paint = _hall
	v.world.move_child(v.layers.blocks, v.layers.litter.get_index())
	layer(_under, "ground")
	layer(_over, "walls")
	g.hud.sim = s
	g.hud.desk = true
	g.hud.hint = ""
	g.hud.tip = ""
	g.hud.easel.low.scale = Vector2(0.001, 0.001)
	g.set_process(false)
	s.tick = 1700
	at(0, 24.1, 14.7); at(1, 27.5, 13.6); at(2, 21.3, 15.3); at(3, 31.0, 14.4); at(4, 26.6, 17.9); at(5, 3.0, 3.0); at(6, 36.0, 3.0); at(7, 3.0, 20.0)
	s.players[2].hp = 3; s.players[1].hp = 4; s.players[3].hp = 2; s.players[0].hp = 4; s.players[4].hp = 1
	s.players[0].trick = 18; s.players[0].uses = 2
	var ang := func(a: int, b: int) -> int: return Weight.angle(s.players[b].x - s.players[a].x, s.players[b].y - s.players[a].y)
	for t in 120:
		var inp := []
		for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
		inp[0] = [0, 0, 1 if t > 30 else 0, ang.call(0, 1), 0, 0, 0, 0]
		inp[1] = [0, 0, 0, ang.call(1, 0), 1 if t > 104 else 0, 0, 0, 0]
		inp[2] = [0, 0, 1 if t > 60 and t < 108 else 0, ang.call(2, 0), 0, 0, 0, 0]
		inp[3] = [0, 0, 1 if t > 90 else 0, ang.call(3, 1), 0, 0, 0, 0]
		inp[4] = [0, 0, 0, ang.call(4, 0), 0, 0, 0, 0]
		for i in range(1, 5): s.players[i].safe = 0
		s.step(inp)
		v.sync()
		await process_frame
	RenderingServer.render_loop_enabled = true
	g.hud.big_t = 0.0
	for l: Node in v.world.get_children(): if l is WeightView.Layer: l.queue_redraw()
	g.hud.tip = ""
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [u[0], u[1]])
	quit()
