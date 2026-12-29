extends Node2D
## «Противовес»: один бой, четыре бойца, каждый за себя, у каждого своё ядро на цепи. Правила в weight/sim.gd.

const ME := 0
var view := WeightView.new()
var hud := WeightHud.new()
var sim: Weight
var bots: Array[WeightBot] = []
var mode := -1                   # -1 показ за меню, 0 разминка, 1 бой, 2 сильные боты
var last := 1
var wait := 0
var freeze := 0
var after := 0
var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var opt := {}
var lesson := 0
var slow := 0                    # замедление после убийства
var streak := 0
var streak_t := 0
var was_white := false
var music: Array[AudioStreamPlayer] = []
var heat_mix := 0.0

func _ready() -> void:
	Engine.physics_ticks_per_second = Weight.TPS
	Engine.max_physics_steps_per_frame = 6
	add_child(view)
	add_child(hud)
	for n in ["grab", "throw", "hit", "heavy", "bounce", "clash", "perfect", "pick", "wave", "press", "out", "miss", "wood", "crack", "scrape", "hiss", "blast", "snap", "shield", "curse", "yank", "land", "white"]:
		sounds[n] = _wav(n)
	for n in ["win", "lose"]:
		sounds[n] = Assets.sound(n)
	for i in 14:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	for i in 2:                                        # два слоя музыки идут в такт, второй подмешивается в накале
		var v := AudioStreamPlayer.new()
		v.stream = _wav("music_%d" % (i + 1))
		v.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		v.stream.loop_end = v.stream.data.size() / 2
		v.volume_db = -60
		add_child(v)
		music.append(v)
	hud.atlas = view.atlas
	hud.play.connect(func(m): start(last if m < 0 else m))
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() == 2 else "1"
	if opt.has("seed"): seed(int(opt.seed))
	hud.clean = opt.has("clean")
	view.clean = hud.clean
	if opt.has("near"):
		var q: PackedStringArray = opt.near.split(",")
		view.lens = Rect2(float(q[0]), float(q[1]), float(q[2]), float(q[3]))
	get_window().size_changed.connect(_layout)
	start(int(opt.get("mode", "-1")))
	_layout()

func _wav(n: String) -> AudioStreamWAV:
	var path := "res://assets/weight/%s.wav" % n
	return load(path) if ResourceLoader.exists(path) else AudioStreamWAV.load_from_file(path)

func _layout() -> void:
	var w := get_window()
	var tall := w.size.y > w.size.x
	hud.portrait = tall
	view.portrait = tall
	w.content_scale_size = Vector2i(720, 1280) if tall else Vector2i(1280, 720)
	await get_tree().process_frame
	var s := get_viewport_rect().size
	var top := 0.0 if hud.clean else (152.0 if tall else 0.0)
	if not tall and not hud.clean and s.x - s.y * 15.6 / 9.6 < 340: top = 56.0
	view.box = Rect2(0, top, s.x, s.y - top - (0.0 if hud.clean or not tall else 250.0))
	hud.side = 0.0 if tall else (s.x - view.box.size.y * 15.6 / 9.6) / 2
	hud.layout()

func start(m: int) -> void:
	mode = m
	if m >= 0: last = m
	var rules := {"press": [900, 901, 902, 903], "limit": 600} if m == 0 else {}
	rules["seed"] = int(opt.seed) if opt.has("seed") else randi() % 1000000
	if opt.has("map"): rules["map"] = int(opt.map)
	sim = Weight.new(rules)
	bots.clear()
	for i in 4:
		var b := WeightBot.new(i, randi(), float(opt.get("skill", [0.6, 0.3, 0.45, 0.85][m + 1])))
		b.calm = m == 0
		bots.append(b)
	for t in int(opt.get("skip", "0")):
		sim.step(bots.map(func(b): return b.think(sim)))
	view.start(sim)
	view.clean = hud.clean or m < 0
	hud.sim = sim
	hud.reset()
	hud.active = m >= 0 and not opt.has("auto")
	after = 0
	freeze = 0
	slow = 0
	streak = 0
	heat_mix = 0.0
	for v in music:
		if m >= 0 and not v.playing: v.play()
	lesson = 0 if m == 0 or not opt.has("auto") else 9
	if m < 0:
		if not hud.clean:
			hud.show_menu("Противовес", "Держи кнопку: ядро крутится, раскаляется и крушит ящики.\nОтпусти: полетит. Нажми снова: цепь рванёт его назад.\nРаскалил добела? Такой удар убивает сразу.")
		wait = 0
	else:
		hud.hide_menu()
		wait = 0 if opt.has("auto") else 40
		if wait: hud.shout("Бой!" if m > 0 else "Разминка", 1.1)

func _human() -> Vector3i:
	var s := hud.stick
	var k := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO: s = k.normalized()
	if view.portrait: s = s.rotated(-PI / 2)       # поле повёрнуто, стик остаётся по экрану
	return Vector3i(int(s.x * 100), int(s.y * 100), hud.held())

func _process(_dt: float) -> void:
	hud.spot = view.world.to_global(view.pos(ME))
	hud.view_mid = view.box.get_center().y
	if opt.has("shot"):                              # снимок: --shot=файл --at=секунда, нужен --fixed-fps
		var f := int(float(opt.at) * 60)
		RenderingServer.render_loop_enabled = Engine.get_process_frames() > f - 6
		if Engine.get_process_frames() == f:
			RenderingServer.frame_post_draw.connect(func():
				get_viewport().get_texture().get_image().save_png(opt.shot)
				print("ЧИСЛА вызовов %d, тик %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), sim.tick])
				get_tree().quit(), CONNECT_ONE_SHOT)

func _physics_process(_dt: float) -> void:
	if wait > 0 or freeze > 0:
		wait = maxi(0, wait - 1)
		freeze = maxi(0, freeze - 1)
		view.prev = view.cur
		return
	if slow > 0:
		slow -= 1
		if slow % 2: 
			view.prev = view.cur
			return
	streak_t = maxi(0, streak_t - 1)
	_mix()
	if after > 0:
		after -= 1
		if after == 0: _finish()
	if sim.over:
		view.prev = view.cur
		return
	var inp := []
	for i in 4:
		inp.append(_human() if i == ME and hud.active else bots[i].think(sim))
	sim.step(inp)
	view.sync()
	_react()
	_teach()
	if sim.over: after = 70

func _finish() -> void:
	if mode < 0 or hud.clean:
		start(mode)
		return
	var p := sim.players[ME]
	var head := "Победа!" if sim.winner == ME else ("Ничья" if sim.winner < 0 else "Ты %s из 4" % ["", "1-й", "2-й", "3-й", "4-й"][p.place])
	_sound("win" if sim.winner == ME else "lose", -8)
	hud.active = false
	hud.show_menu(head, _score(p))

func _score(p: Weight.Player) -> String:
	return "Бросков %d, попаданий %d (%d%%)\nЯщиков %d, выбито %d, сорвано цепей %d, перехватов %d" % [p.throws, p.hits, 100 * p.hits / maxi(1, p.throws), p.crates, p.kills, p.snaps, p.perfects]

## Подсказки идут за действиями игрока, а не по времени.
func _teach() -> void:
	if not hud.active:
		hud.hint = ""
		return
	var p := sim.players[ME]
	match lesson:
		0:
			hud.hint = "Зажми кнопку: ядро раскалится и разобьёт ящики вокруг"
			if p.crates >= 2: lesson = 1
		1:
			hud.hint = "Отпусти кнопку, и ядро полетит по пунктиру"
			if p.throws >= 1: lesson = 2
		2:
			hud.hint = "Нажми снова: цепь рванёт ядро назад и ударит всех на пути"
			if p.throws >= 3: lesson = 3
		3:
			hud.hint = "Раскалил добела, значит удар убивает сразу"
			if p.throws >= 6: lesson = 4
		_: hud.hint = ""
	if not p.alive: hud.hint = ""

## Музыка: ход идёт всегда, второй слой нарастает, когда близко враг, накал или конец.
func _mix() -> void:
	var want := 0.0
	if mode > 0:
		var alive := sim.players.filter(func(q): return q.alive).size()
		want = 0.35 * float(sim.tick > 60 * 60) + 0.35 * float(alive == 2)
		if sim.cores.any(func(c): return c.live() and c.heat >= sim.rules.white): want += 0.4
		var me := sim.players[ME]
		if sim.players.any(func(q): return q.id != ME and q.alive and me.alive and sim.near(me, q.x, q.y, 50000)): want += 0.35
	heat_mix = move_toward(heat_mix, clampf(want, 0, 1), 0.012)
	var on := mode >= 0 and hud.active or mode >= 0 and opt.has("auto") or mode >= 0 and not sim.over
	music[0].volume_db = move_toward(music[0].volume_db, -13.0 if on else -60.0, 0.8)
	music[1].volume_db = linear_to_db(maxf(0.001, heat_mix)) - 13.0 if on else -60.0

func _sound(n: String, vol := 0.0, pitch := 1.0) -> void:
	if mode < 0:
		return                                         # за меню бой идёт без звука
	var v := voices[voice]
	voice = (voice + 1) % voices.size()
	v.stream = sounds[n]
	v.volume_db = vol
	v.pitch_scale = pitch
	v.play()

func _buzz(ms: int) -> void:
	if hud.active: Input.vibrate_handheld(ms)

func _react() -> void:
	var white: bool = sim.players[ME].core >= 0 and sim.cores[sim.players[ME].core].heat >= sim.rules.white
	if white and not was_white:
		_sound("white", -8)
		_buzz(12)
	was_white = white
	var woods := 0
	for e: Dictionary in sim.events:
		var mine: bool = e.get("p", -1) == ME or e.get("by", -1) == ME
		var v := 0.0 if mine else -8.0                  # чужое звучит тише
		match e.e:
			"spin": _sound("grab", v - 9, 1.0)
			"throw": _sound("throw", v - 4, 0.85 + 0.4 * e.heat / 3000.0)
			"back": _sound("yank", v - 6)
			"home": _sound("grab", v - 12, 0.8)
			"land": _sound("land", -14)
			"bounce": _sound("bounce", -13, randf_range(0.9, 1.1))
			"scrape": if mine or e.get("c", -1) == ME: _sound("scrape", -16, randf_range(0.9, 1.15))
			"crack": _sound("crack", -9, randf_range(0.9, 1.1))
			"break":
				woods += 1
				if woods < 3: _sound("wood", v - 4, randf_range(0.88, 1.14))
				if e.p == ME: _buzz(8)
			"lit": _sound("hiss", -8)
			"blast":
				_sound("blast", -1, randf_range(0.9, 1.08))
				if not hud.clean and mode >= 0: freeze = maxi(freeze, 2)
			"clash": _sound("clash", v - 3, randf_range(0.92, 1.08))
			"snap":
				_sound("snap", v - 1)
				if e.p == ME: hud.pop("Цепь сорвана!")
				elif e.q == ME: hud.pop("Твою цепь сорвали")
				if e.p == ME or e.q == ME:
					_buzz(30)
					if not hud.clean: freeze = 3
			"forge": if e.p == ME: _sound("grab", -4, 1.2)
			"perfect":
				_sound("perfect", v - 2)
				if mine:
					hud.pop("Перехват!")
					if not hud.clean: freeze = 4
			"block":
				_sound("shield", v - 2)
				if e.p == ME: hud.pop("Щит спас")
			"hit":
				_sound("heavy" if e.dmg >= 2 else "hit", v)
				if mine: _buzz(35 * mini(e.dmg, 3))
				if mine and not hud.clean: freeze = 2 + mini(e.dmg, 3)
				if e.by == ME and e.p != ME and not e.kill:
					hud.pop({"back": "В спину!", "blast": "Котлом!"}.get(e.how, "Рикошет!" if e.bank > 0 else "Сквозь ящик!" if e.broke > 0 else "-%d" % e.dmg))
			"out":
				_sound("out", v)
				if not hud.clean and mode >= 0:
					freeze = 7
					slow = 44
				if e.by == ME and e.p != ME:
					streak = streak + 1 if streak_t > 0 else 1
					streak_t = 60 * 8
					hud.shout(["Выбит!", "Двойной!", "Тройной!"][mini(streak, 3) - 1], 1.3)
				if e.p == ME and hud.active:
					hud.active = false
					hud.again.visible = true
					hud.shout("Ты выбит", 1.6)
			"miss": if mine: _sound("miss", -10)
			"pick":
				_sound("pick", v - 5, [1.12, 0.94, 0.84, 1.26, 1.0, 0.7][e.kind])
				if mine: hud.pop(["Ход", "Жар", "Цепь", "Щит", "Починка", ""][e.kind])
			"burst": _sound("crack", v, 0.7)
			"curse":
				_sound("curse", v - 2)
				if e.p == ME: hud.pop(["Всё наоборот!", "Тяжёлые ноги"][e.kind])
				elif e.q == ME: hud.pop("Проклятие врагу")
			"supply": _sound("wave", -10)
			"dropped": _sound("land", -9, 0.8)
			"warn":
				_sound("press", -4)
				if mode > 0 and hud.active: hud.shout("Борта сходятся", 1.4)
			"press":
				_sound("heavy", -9, 0.7)
				if sim.final() and mode > 0 and hud.active: hud.shout("Последний рубеж", 1.8)
