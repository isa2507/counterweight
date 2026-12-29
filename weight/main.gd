extends Node2D
## Прототип «Противовес»: один бой, четыре бойца, каждый за себя. Правила в weight/sim.gd.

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

func _ready() -> void:
	Engine.physics_ticks_per_second = Weight.TPS
	Engine.max_physics_steps_per_frame = 6
	add_child(view)
	add_child(hud)
	for n in ["grab", "throw", "hit", "heavy", "bounce", "clank", "clash", "steal", "perfect", "hook", "pick", "wave", "press", "out", "miss"]:
		var path := "res://assets/weight/%s.wav" % n
		sounds[n] = load(path) if ResourceLoader.exists(path) else AudioStreamWAV.load_from_file(path)
	for n in ["win", "lose"]:
		sounds[n] = Assets.sound(n)
	for i in 14:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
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
	sim = Weight.new({"press": [900, 901, 902, 903], "limit": 600} if m == 0 else {})
	bots.clear()
	for i in 4:
		var b := WeightBot.new(i, randi(), float(opt.get("skill", [0.6, 0.3, 0.35, 0.8][m + 1])))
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
	lesson = 0 if m == 0 or not opt.has("auto") else 9
	if m < 0:
		if not hud.clean:
			hud.show_menu("Противовес", "Держишь кнопку: ядро идёт по дуге вокруг тебя и раскаляется.\nОтпустил: летит по прямой.\nЧужое ядро летит мимо? Шаг в сторону и хватай.")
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
	var acc := 100 * p.hits / maxi(1, p.throws)
	return "Бросков %d, попаданий %d (%d%%)\nКраж %d, точных захватов %d, выбито %d" % [p.throws, p.hits, acc, p.steals, p.perfects, p.kills]

## Подсказки идут за действиями игрока, а не по времени.
func _teach() -> void:
	if not hud.active:
		hud.hint = ""
		return
	var p := sim.players[ME]
	match lesson:
		0:
			hud.hint = "Подойди к ядру и зажми кнопку"
			if p.core >= 0: lesson = 1
		1:
			hud.hint = "Держи: ядро раскаляется. Отпусти, когда линия ляжет на врага"
			if p.throws >= 3: lesson = 2
		2:
			hud.hint = "Чужое летит мимо? Зажми кнопку и верни его" if mode > 0 else "Рядом с колонной кнопка раскрутит тебя самого"
			if p.throws >= 6 or p.steals + p.perfects > 0: lesson = 3
		_: hud.hint = ""
	if not p.alive: hud.hint = ""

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
	for e: Dictionary in sim.events:
		var mine: bool = e.get("p", -1) == ME or e.get("by", -1) == ME
		var v := 0.0 if mine else -7.0                  # чужое звучит тише
		match e.e:
			"grab": _sound("grab", v - 6, 1.0)
			"throw": _sound("throw", v - 4, 0.9 + 0.3 * e.heat / 3000.0)
			"bounce": if e.live: _sound("bounce", -13, randf_range(0.9, 1.1))
			"clank": _sound("clank", -17, randf_range(0.9, 1.1))
			"clash": if e.heat > 0: _sound("clash", -3 if e.both else -10, randf_range(0.92, 1.08))
			"steal":
				_sound("steal", v - 3)
				if mine: _buzz(15)
				if e.p == ME: hud.pop("Кража")
				elif e.q == ME: hud.pop("Украли")
			"perfect":
				_sound("perfect", v - 4)
				if mine: hud.pop("Точно")
			"hit":
				_sound("heavy" if e.dmg == 2 else "hit", v)
				if mine: _buzz(40 * e.dmg)
				if mine and e.dmg == 2 and not hud.clean: freeze = 3
			"out":
				_sound("out", v)
				if not hud.clean and mode >= 0: freeze = 6
				if e.p == ME and hud.active:
					hud.active = false
					hud.again.visible = true
					hud.shout("Ты выбит", 1.6)
			"hook": _sound("hook", v - 6)
			"miss": if mine: _sound("miss", -10)
			"pick":
				_sound("pick", v - 5, [1.12, 0.94, 0.8][e.kind])
				if mine: hud.pop(["Ход", "Жар", "Броня"][e.kind])
			"wave": _sound("wave", -9)
			"warn":
				_sound("press", -4)
				if mode > 0 and hud.active: hud.shout("Борта сходятся", 1.4)
			"press":
				_sound("heavy", -9, 0.7)
				if sim.final() and mode > 0 and hud.active: hud.shout("Теперь каждый удар двойной", 1.8)
