extends SceneTree
## Постановочная сцена для сравнения видов: stage2.gd папка имя высота_кадра
const U := 10000
var g: Node
var s: Weight
func at(i: int, x: float, y: float) -> void:
	var p := s.players[i]
	p.x = int(x * U); p.y = int(y * U)
	var c := s.cores[i]
	c.x = p.x; c.y = p.y + 4000
	c.state = Weight.HOME; c.by = i
func shot(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	Tall.on = false
	print("SHOT ", path)
	for i in 3: await process_frame
	print("END")
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	g = load("res://weight/main.tscn").instantiate()
	g.opt = {"arena": "1", "seed": "40"}
	root.add_child(g)
	Tall.on = false
	for i in 3: await process_frame
	RenderingServer.render_loop_enabled = false        # ждём без рисования: нужен --fixed-fps
	g.ladder.keep = false
	for k in ["drill", "dash", "edge", "eight"]: g.ladder.set(k, true)
	seed(40)
	g.start(1, false)
	g.wait = 0
	g.set_physics_process(false)
	s = Weight.new({"desktop": true, "seed": 40, "arena": 1, "map": 1, "big": 2, "spawn_shift": Weight.spawn_shift(40)})
	g.sim = s
	var v: WeightView = g.view
	if "ZOOM" in v: v.ZOOM = float(u[2])
	v.me = 0
	v.helms = [int(u[3]), 1, 2, 3, 5, 4, 6, 7]
	v.suits = [int(u[4]), 2, 1, 3, 2, 3, 1, 4]
	v.metals = [0, 0, 0, 0, 0, 8, 8, 8]
	v.balls = [int(u[5]), 0, 1, 2, 3, 0, 0, 0]
	v.cloths = [int(u[6]), 0, 1, 2, 3, 0, 0, 0]
	Tall.on = false
	for q in u[2 + 6].split(",") if u.size() > 8 else []: v.heroes[int(q.split(":")[0])] = q.split(":")[1]
	v.start(s)
	g.hud.sim = s
	g.hud.desk = true
	g.hud.hint = ""
	g.set_process(false)
	at(0, 24.35, 14.0); at(1, 28.35, 12.3); at(2, 19.4, 12.3); at(3, 31.2, 10.9); at(4, 17.7, 13.55); at(5, 3.0, 3.0); at(6, 36.0, 3.0); at(7, 3.0, 20.0)
	s.cells[13 * s.W + 27] = s.cells[13 * s.W + 27]
	s.cells[17 * s.W + 27] = Weight.BOILER
	s.cells[10 * s.W + 20] = Weight.BOILER
	s.players[1].wear = 1; s.players[1].wear_t = 200
	s.players[2].hp = 3; s.players[1].hp = 4; s.players[3].hp = 2; s.players[0].hp = 4
	var T := 176
	var ang := func(a: int, b: int) -> int: return Weight.angle(s.players[b].x - s.players[a].x, s.players[b].y - s.players[a].y)
	for t in T:
		var inp := []
		for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
		inp[0] = [18, 0, 1 if t > T - 74 else 0, ang.call(0, 1), 0, 0, 0, 0]
		if t <= T - 74: inp[0][0] = 0
		inp[1] = [0, 0, 0, ang.call(1, 0), 1 if t > T - 14 else 0, 0, 0, 0]
		inp[2] = [0, 0, 1 if t > T - 88 and t < T - 16 else 0, ang.call(2, 0), 0, 0, 0, 0]
		inp[3] = [0, 0, 1, ang.call(3, 0) + 60, 0, 0, 0, 0]
		inp[4] = [60 if t > T - 30 else 0, 0, 0, 0, 0, 0, 0, 0]
		for i in range(1, 5): s.players[i].safe = 0
		v.gaze = Vector2(s.players[1].x - s.players[0].x, s.players[1].y - s.players[0].y) / U
		s.step(inp)
		v.sync()
		await process_frame
	v.clock = 3.0
	await shot("%s/%s_now.png" % [u[0], u[1]])
	if u.size() > 7:
		for t in int(u[7]):
			var inp := []
			for i in 8: inp.append([0, 0, 0, -1, 0, 0, 0, 0])
			inp[0] = [0, 0, 0, ang.call(0, 1), 0, 0, 0, 0]
			inp[1] = [0, 0, 0, ang.call(1, 0), 1, 0, 0, 0]
			inp[3] = [0, 0, 1, ang.call(3, 0) + 60, 0, 0, 0, 0]
			for i in range(1, 5): s.players[i].safe = 0
			s.step(inp)
			v.sync()
			await process_frame
		v.clock = 3.0
		await shot("%s/%s_udar.png" % [u[0], u[1]])
		quit()
		return
	var o := {"focus": [v.focus.position.x, v.focus.position.y, v.focus.size.x, v.focus.size.y], "w": s.W, "h": s.H, "me": 0, "cells": Array(s.cells), "tick": s.tick, "men": [], "cores": [], "grates": [], "forges": s.forges.keys(), "items": []}
	for p in s.players: o.men.append({"id": p.id, "x": p.x, "y": p.y, "face": p.face, "hp": p.hp, "alive": p.alive, "wear": p.wear, "grab": p.grab, "core": p.core, "vx": p.vx, "vy": p.vy, "helm": v.helms[p.id], "suit": v.suits[p.id], "way": p.way()})
	for c in s.cores:
		var tr := []
		for q: Array in v.trails[c.id]: tr.append([q[0].x, q[0].y, q[1]])
		var b2 := v.ball(c.id)
		o.cores.append({"id": c.id, "by": c.by, "state": c.state, "x": b2.x, "y": b2.y, "power": c.power, "heat": c.heat, "level": s.level(c.heat), "vx": c.vx, "vy": c.vy, "rim": c.rim, "hits": c.hits(), "trail": tr})
	for i: int in s.grates: o.grates.append(i)
	var f := FileAccess.open("%s/%s.json" % [u[0], u[1]], FileAccess.WRITE)
	f.store_string(JSON.stringify(o)); f.close()
	# слои по отдельности на прозрачном
	root.transparent_bg = true
	g.view.visible = false
	for n in g.view.get_children(): if n is CanvasLayer: n.visible = false
	await shot("%s/%s_hud.png" % [u[0], u[1]])
	g.view.visible = true
	g.hud.visible = false
	for n in g.get_children(): if n is CanvasLayer: n.visible = false
	root.transparent_bg = true
	for set_ in [["floor", ["below", "deck", "frost", "litter", "ground"]], ["blocks", ["blocks"]], ["actors", ["actors"]], ["signs", ["signs", "signals"]], ["fire", ["fire", "light"]], ["marks", ["marks"]]]:
		for k: String in v.layers: v.layers[k].visible = k in set_[1]
		v.floor_.visible = set_[0] == "floor"
		if "abyss" in v and v.abyss != null and set_[0] != "floor": v.abyss.visible = false
		await shot("%s/%s_%s.png" % [u[0], u[1], set_[0]])
	quit()
