extends SceneTree
## Повтор боя: тот же ввод даёт тот же бой до последней мелочи, перемотка точная, живой бой не тронут, пауза ничего не портит.
## godot --headless --fixed-fps 60 -s tests/pc_replay.gd -- --fake={} --feed=
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

## Отпечаток всего состояния боя: все поля боя, бойцов и ядер.
func mark(tape: WeightReplay, s: Weight) -> int:
	var data: Array = [tape._dump(s, tape.sim_fields).map(func(v: Variant) -> Variant: return tape._dump(v, tape._fields(v)) if v is Object else v)]
	for p in s.players: data.append(tape._dump(p, tape.player_fields))
	for c in s.cores: data.append(tape._dump(c, tape.core_fields))
	return hash(var_to_bytes(data))

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	for arena in [0, 3, 4]: exact(arena)
	for arena in [2, 3]: exact(arena, {"big": 2, "giant": [400, 14, 1, 420], "omens": [30, 60], "tricks": [0, 1, 2, 3, 4, 5, 6, 7]})
	ok("самый длинный бой помещается в запись", WeightReplay.LIMIT >= (int(Weight.HUGE.limit) + 60) * 60)
	packed()
	advice()
	await marks()
	await scene()
	await pause()
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

## Восемь ботов, 900 тиков: повтор совпадает на каждой секунде, перемотка в любое место даёт то же самое.
func exact(arena: int, more := {}) -> void:
	var s := Weight.new({"desktop": true, "big": 1, "arena": arena, "seed": 198 + arena, "spawn_shift": Weight.spawn_shift(198 + arena)}.merged(more, true))
	var tape := WeightReplay.new(s, ["Ты", "1", "2", "3", "4", "5", "6", "7"])
	var bots: Array[WeightBot] = []
	for p in s.players: bots.append(WeightBot.new(p.id, 200 + p.id, 0.75))
	var was := {}
	while not s.over and s.tick < 900:
		var inp := bots.map(func(b: WeightBot) -> Array: return b.think(s))
		s.step(inp)
		tape.capture(inp, s.events, s)
		if s.tick % 60 == 0: was[s.tick] = mark(tape, s)
	if s.over: while s.coast(): tape.coast()
	tape.finish(s.players[0].place)
	var copy := tape.new_sim()
	var same := true
	for i in tape.length():
		tape.advance(copy, i)
		if i < tape.count() and was.has(i + 1) and mark(tape, copy) != was[i + 1]: same = false
	ok("%s: повтор совпал на каждой секунде и в конце" % WeightLadder.ARENAS[arena], tape.valid() and tape.count() == s.tick and same and mark(tape, copy) == mark(tape, s), [tape.count(), s.tick])
	for to in [359, 360, 361, 660, 899]:
		if to > tape.count(): continue
		var base := tape.seek_base(to)
		var jump: Weight = base[0]
		var full := tape.new_sim()
		for i in to: tape.advance(full, i)
		for i in range(int(base[1]), to): tape.advance(jump, i)
		if mark(tape, full) != mark(tape, jump) or to - int(base[1]) >= WeightReplay.CHECKPOINT: ok("перемотка на тик %d" % to, false, base[1])

func packed() -> void:
	var s := Weight.new({"desktop": true, "duel_mode": true})
	var tape := WeightReplay.new(s)
	var inp := [[-100, 100, 1, 4095, 1, 1, 1, 1, 7], [100, -100, 0, -2, 0, 0, 1, 2, 0]]
	s.step(inp)
	tape.capture(inp, s.events)
	tape.finish(1)
	ok("ход, прицел и кнопки упакованы без потерь", tape.valid() and tape.commands(0) == inp, tape.commands(0))

## Совет после боя берётся из того, что случилось на самом деле.
func advice() -> void:
	var s := Weight.new({"desktop": true, "big": 1, "seed": 41})
	var tape := WeightReplay.new(s, ["Ты", "1", "2", "3", "4", "5", "6", "7"])
	var cases := [
		[[{"e": "miss", "p": 0, "why": "side"}, {"e": "miss", "p": 0, "why": "side"}], {"tries": 3}, "наведи курсор"],
		[[{"e": "whiff", "p": 0}, {"e": "whiff", "p": 0}], {}, "замах сбросится"],
		[[{"e": "hit", "p": 0, "by": 1, "how": "back", "dmg": 1}, {"e": "hit", "p": 0, "by": 1, "how": "back", "dmg": 1}], {}, "между врагом и его ядром"],
		[[{"e": "hit", "p": 0, "by": -1, "how": "fall", "dmg": 1}], {}, "край покраснел"],
		[[], {"hits": 0, "throws": 7}, "где враг будет"]]
	for c: Array in cases:
		tape.marks.clear()
		for i in c[0].size(): tape._mark(c[0][i], 10 + i * 10)
		ok("совет по делу: %s" % c[2], tape.coaching(c[1], 5).contains(c[2]), tape.coaching(c[1], 5))

## Перемотка по событиям и мышью.
func marks() -> void:
	var s := Weight.new({"desktop": true, "big": 1, "seed": 17})
	var tape := WeightReplay.new(s, ["Ты", "1", "2", "3", "4", "5", "6", "7"])
	var idle := range(s.PLAYERS).map(func(_i: int) -> Array: return Weight.NONE)
	for i in 240:
		s.step(idle)
		tape.capture(idle, s.events, s)
	tape.finish(4)
	tape.marks.clear()
	for n in [45, 49, 85, 170]: tape._mark({"e": "hit", "p": 0, "by": 1, "dmg": 1, "how": "fly"}, n)
	var v := WeightReplayViewer.new()
	v.tape = tape
	v.sfx_enabled = false
	root.add_child(v)
	await process_frame
	while v.seeking != null: v._process(0.016)
	v.cursor = 44
	v.selected_mark = -1
	var next: int = v._event_index(true)
	v.cursor = 50
	var prev: int = v._event_index(false)
	ok("соседние события не проскакивают", next == 0 and prev == 1, [next, prev])
	v.selected_mark = 3
	next = v._event_index(true)
	v.selected_mark = 0
	ok("за последним и до первого событий нет", next < 0 and v._event_index(false) < 0)
	v.timeline = Rect2(22, 500, 800, 13)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(400, 506)
	v.seek(200, true)
	v._input(e)
	ok("взялся за ползунок - прошлая перемотка брошена", v.dragging and v.seeking == null and not v.playing)
	e.pressed = false
	e.position = Vector2(422, 506)
	v._input(e)
	while v.seeking != null: v._process(0.016)
	ok("отпустил - встал ровно туда", not v.dragging and v.cursor == 120, v.cursor)
	v._close()
	await process_frame

func new_game() -> Node:
	var g: Node = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.ladder.keep = false
	g.set_physics_process(false)
	g.hud.menu.sfx_on = false
	g.hud.menu.music_on = false
	return g

## Настоящая сцена: бой записан, просмотр живёт отдельно и ничего не меняет.
func scene() -> void:
	var g := await new_game()
	g.opt["auto"] = "1"
	g.opt["seed"] = "101"
	g.start(2)
	for i in 700: g._physics_process(1.0 / 60)
	ok("бой записывается", g.recording != null and g.recording.count() > 0)
	var tape: WeightReplay = g.recording
	g._finish(3)
	var live: Weight = g.sim
	var was := mark(tape, live)
	var score: int = g.ladder.points
	g._go("replay")
	await process_frame
	var v: WeightReplayViewer = g.replay_viewer
	ok("после боя повтор открывается, сам бой стоит", v != null and not g.is_physics_processing() and not g.hud.visible)
	for to in [360, 120]:
		v.seek(to, false)
		for n in 500:
			if v.seeking == null: break
			await process_frame
		ok("перемотка в просмотре на %d" % to, v.cursor == to and v.sim.tick == to, [v.cursor, v.sim.tick])
	v._action("toggle")
	for n in 10: v._process(0.016)
	ok("просмотр идёт дальше", v.cursor > 120)
	ok("бой и очки не тронуты", v.sim != live and mark(tape, live) == was and score == g.ladder.points)
	v._action("close")
	await process_frame
	ok("закрыл - снова итог боя", g.replay_viewer == null and g.hud.visible and g.hud.menu.screen == "result")
	g.queue_free()
	await process_frame

## Окно потеряло фокус посреди раскрутки: пауза, без случайного броска потом, и запись остаётся верной.
func pause() -> void:
	var g := await new_game()
	g.opt["seed"] = "813"
	g.opt["arena"] = "1"
	g.start(2)
	g.wait = 0
	g.hud.active = true
	g.hud.desk = true
	await process_frame
	var s: Weight = g.sim
	var press := func(on: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = on
		e.position = g.hud.spot + Vector2(240, 0)
		g.hud._input(e)
	var run := func(n: int) -> void: for i in n: g._physics_process(1.0 / 60)
	press.call(true)
	run.call(18)
	var held := s.players[0].core == 0
	var at := s.tick
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok("окно потеряло фокус - пауза", held and g.paused and g.hud.menu.screen == "pause")
	press.call(false)
	run.call(120)
	var stood := s.tick == at
	g._resume()
	run.call(25)
	ok("на паузе бой стоит, после неё никто не бросает за игрока", stood and not g.paused and s.players[0].core < 0 and s.players[0].throws == 0, [s.tick, at, s.players[0].throws])
	press.call(true)
	run.call(18)
	press.call(false)
	run.call(5)
	ok("а своё нажатие бросает", s.players[0].throws == 1)
	var tape: WeightReplay = g.recording
	var copy := tape.new_sim()
	for i in tape.count(): tape.advance(copy, i)
	ok("запись с паузой повторяется точно", tape.count() == s.tick and mark(tape, copy) == mark(tape, s))
	g.queue_free()
	await process_frame
