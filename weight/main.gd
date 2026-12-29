extends Node2D
## «Противовес»: один бой, четыре бойца, каждый за себя, у каждого своё ядро на цепи. Правила в weight/sim.gd.
## Кадр никогда не останавливается нарочно: на телефоне это выглядит как зависание.

const ME := 0
var view := WeightView.new()
var hud := WeightHud.new()
var sim: Weight
var bots: Array[WeightBot] = []
var mode := -1                   # -1 показ за меню, 0 разминка, 1 бой, 2 сильные боты
var last := 1
var wait := 0
var after := 0
var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var opt := {}
var lesson := 0
var fresh := true            # первый бой: показать подсказку
var streak := 0
var streak_t := 0
var was := 0
var music: Array[AudioStreamPlayer] = []
var heat_mix := 0.0
var seen := 0                    # уже показанный шаг разминки
var turn := 1                    # какая арена следующая, если «по очереди»: начинаем с новой
var steamed := false             # подсказку про решётки уже видел

func _ready() -> void:
	Engine.physics_ticks_per_second = Weight.TPS
	Engine.max_physics_steps_per_frame = 3       # после задержки не догоняем рывком
	add_child(view)
	add_child(hud)
	for n in ["grab", "throw", "hit", "heavy", "bounce", "clash", "perfect", "pick", "wave", "press", "out", "miss", "wood", "clank", "hook", "steam", "hiss", "blast", "shield", "yank", "white"]:
		sounds[n] = _wav(n)
	for n in ["win", "lose"]:
		sounds[n] = Assets.sound(n)
	for n in sounds:                                   # звуки готовим заранее, иначе первый показ каждого даёт заминку
		if AudioServer.has_method("register_stream_as_sample"): AudioServer.register_stream_as_sample(sounds[n])
	for i in 10:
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
	var rules := {"press": [900, 901, 902, 903], "limit": 900, "fill": 45, "walls": false, "iron": 30, "supply": [99999, 99999]} if m == 0 else {}
	rules["seed"] = int(opt.seed) if opt.has("seed") else randi() % 1000000
	if opt.has("map"): rules["map"] = int(opt.map)
	if opt.has("arena"): rules["arena"] = int(opt.arena)
	elif m < 0: rules["arena"] = randi() % 2
	elif m > 0:
		rules["arena"] = hud.arena - 1 if hud.arena > 0 else turn
		if hud.arena == 0: turn = 1 - turn
	sim = Weight.new(rules)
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
	seen = 0
	streak = 0
	heat_mix = 0.0
	for v in music:
		if m >= 0 and not v.playing: v.play()
	lesson = int(opt.get("lesson", "0"))
	view.coach = false
	if lesson == LAST: sim.sweep()
	if m < 0:
		if not hud.clean:
			hud.show_menu("Противовес", "Тяни кнопку туда, куда бить.\nДержи до силы 3: выбьет с одного удара.\nКоротко нажал: ядро само летит в ближайшего.")
		wait = 0
	else:
		hud.hide_menu()
		wait = 0 if opt.has("auto") else 40
		if wait: hud.shout(["Литейная", "Котельная"][int(sim.rules.arena)] if m > 0 else "Разминка", 1.1)

func _human() -> Array:
	var s := hud.stick
	var k := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO: s = k.normalized()
	var h := hud.hands()
	var pull: Vector2 = h[1]
	if view.portrait:                              # поле повёрнуто, стик и прицел остаются по экрану
		s = s.rotated(-PI / 2)
		pull = pull.rotated(-PI / 2)
	var a := -1
	if h[2]: a = Weight.CANCEL
	elif pull != Vector2.ZERO: a = Weight.angle(int(pull.x * 1000), int(pull.y * 1000))
	if h[0] and a == Weight.CANCEL: a = -1
	return [int(s.x * 100), int(s.y * 100), h[0], a, int(h[3] or Input.is_physical_key_pressed(KEY_E))]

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
	if wait > 0:
		wait -= 1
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
	if mode == 0:                                      # в разминке здоровье возвращается
		for p in sim.players:
			if p.hp < sim.rules.hp and p.safe == 1: p.hp = sim.rules.hp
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
	return "Выбито %d, попаданий %d, из них рывком %d\nЯщиков %d, отборов %d из %d попыток" % [p.kills, p.hits, p.backs, p.crates, p.perfects, p.tries]

## Разминка: приёмы по порядку, следующий открывается, когда получился прошлый.
const LAST := 6                  # отбор
const LESSONS := [
	"1 из 7. Зажми БРОСОК, тяни палец в сторону и отпусти: ядро полетит по полосе",
	"2 из 7. Сломай 3 ящика. Из них падают усиления",
	"3 из 7. Держи до цифры 2 и сломай кованый ящик, он с латунным замком",
	"4 из 7. Брось ядро подальше и, пока оно лежит, ЗАЖМИ кнопку: цепь притянет тебя к нему",
	"5 из 7. Попади в соперника. Коротко нажмёшь: бьёт в ближайшего сам, но бегущий увернётся. Тянешь: целься чуть впереди",
	"6 из 7. Раскрути до 3: такой удар выбивает сразу",
	"7 из 7. ОТБОР: смотри на соперника, иди навстречу ядру и нажми, когда кольцо сожмётся. Это трудно!",
	"Готово! Теперь ты знаешь всё. Можно в бой"]

func _teach() -> void:
	hud.hint = ""
	if not hud.active: return
	var p := sim.players[ME]
	if mode > 0:                                       # в бою подсказка одна и только в самом начале
		if p.throws > 0: fresh = false
		if fresh: hud.hint = "Зажми БРОСОК, тяни палец туда, куда бить, и отпусти"
		elif not steamed and sim.rules.arena == 1:
			if sim.tick < 600: hud.hint = "Решётка покраснела? Сойди с неё: сейчас ударит паром"
			else: steamed = true
		return
	var done: bool = [p.throws >= 1, p.crates >= 3, p.top >= 2 and p.irons >= 1, p.pulls >= 1, p.hits >= 1, p.top >= 3, p.perfects >= 1, false][lesson]
	if done:
		lesson += 1
		_sound("perfect", -6)
		hud.shout("Есть!", 0.8)
		if lesson == LAST: sim.sweep()                    # для отбора нужно чистое поле
	view.coach = lesson == LAST
	for i in range(1, 4): bots[i].tutor = lesson == LAST and i == _near()
	hud.hint = LESSONS[lesson]

func _near() -> int:                                   # учит тот, кто ближе
	var best := 1
	for i in range(2, 4):
		var a := sim.players[i]
		var b := sim.players[best]
		var me := sim.players[ME]
		if Vector2(a.x - me.x, a.y - me.y).length() < Vector2(b.x - me.x, b.y - me.y).length() - 20000: best = i
	return best

## Музыка: ход идёт всегда, второй слой нарастает, когда близко враг, накал или конец.
func _mix() -> void:
	var want := 0.0
	if mode > 0:
		var alive := sim.players.filter(func(q): return q.alive).size()
		want = 0.35 * float(sim.tick > 60 * 60) + 0.35 * float(alive == 2)
		if sim.cores.any(func(c): return c.state == Weight.HOLD and sim.level(c.heat) == 3): want += 0.3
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
	var p := sim.players[ME]
	var lv := sim.level(sim.cores[p.core].heat) if p.core >= 0 else 0
	if lv > was and lv > 1:                            # новая ступень раскрутки слышна и чувствуется в руке
		_sound("white" if lv == 3 else "grab", -7, 1.0 if lv == 3 else 1.35)
		_buzz(8 * lv)
	was = lv
	var puff := 99.0                                   # до ближайшей ударившей решётки: звук один на всех
	for e: Dictionary in sim.events:
		var mine: bool = e.get("p", -1) == ME or e.get("by", -1) == ME
		var v := 0.0 if mine else -11.0                 # чужое звучит заметно тише
		match e.e:
			"spin": if mine: _sound("grab", -9, 0.95)
			"throw": _sound("throw", v - 4, 0.8 + 0.16 * e.power)
			"back": _sound("yank", v - 6)
			"bounce": if e.c == ME: _sound("bounce", -13, randf_range(0.9, 1.1))
			"break":
				_sound("wood", v - 4, randf_range(0.88, 1.14))
				if e.p == ME: _buzz(8)
			"dent": _sound("clank", v - 1, randf_range(0.85, 1.0))
			"pull": _sound("hook", v - 3, 1.1)
			"bump":
				_sound("heavy", v - 7, 1.25)
				if e.q == ME: hud.pop("Сбили")
			"steam": puff = minf(puff, Vector2(e.x - p.x, e.y - p.y).length() / Weight.U)
			"lit": _sound("hiss", -10)
			"blast": _sound("blast", -4, randf_range(0.9, 1.08))
			"clash": _sound("clash", v - 5, randf_range(0.92, 1.08))
			"grab": if mine: _sound("grab", -6, 1.5)
			"perfect":
				_sound("perfect", v)
				if e.p == ME: hud.shout("Отбор!", 1.0)
				elif e.q == ME: hud.pop("Твоё ядро отобрали")
				if e.p == ME or e.q == ME: _buzz(40)
			"miss":
				if e.p == ME:                                # чему учиться: рано, поздно или боком
					_sound("miss", -8)
					hud.pop({"early": "Рано", "late": "Поздно", "side": "Боком: лицом к ядру", "none": "Мимо"}[e.why])
			"block":
				_sound("shield", v - 2)
				if e.p == ME: hud.pop("Щит спас")
			"hit":
				_sound("heavy" if e.dmg >= 2 else "hit", v)
				if mine: _buzz(35 * mini(e.dmg, 3))
				if e.by == ME and e.p != ME and not e.kill:
					hud.pop({"back": "Рывком!", "blast": "Котлом!", "steam": "Загнал в пар!"}.get(e.how, "Рикошет!" if e.bank > 0 else "Попал: -%d" % e.dmg))
				elif e.p == ME and not e.kill: hud.pop("Паром: -1" if e.how == "steam" else "-%d" % e.dmg)
			"out":
				_sound("out", v)
				if e.by == ME and e.p != ME:
					streak = streak + 1 if streak_t > 0 else 1
					streak_t = 60 * 12
					hud.shout(["Выбит!", "Двойной!", "Тройной!"][mini(streak, 3) - 1], 1.3)
				if e.p == ME and hud.active:
					hud.active = false
					hud.again.visible = true
					hud.shout("Ты выбит", 1.6)
			"pick":
				if mine:
					_sound("pick", -5, [1.12, 0.94, 0.84, 1.26, 1.0][e.kind])
					hud.pop(["Быстрее ход", "Быстрее раскрутка", "Дальше бросок", "Щит", "Починка"][e.kind])
			"warn":
				_sound("press", -4)
				if mode > 0 and hud.active: hud.shout("Борта сходятся", 1.4)
			"press":
				_sound("heavy", -9, 0.7)
				if sim.final() and mode > 0 and hud.active: hud.shout("Последний рубеж", 1.8)
	if puff < 9.0: _sound("steam", -9 - 1.8 * puff)
