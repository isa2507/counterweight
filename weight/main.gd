extends Node2D
## «Противовес»: один бой, четыре бойца, каждый за себя, у каждого своё ядро на цепи. Правила в weight/sim.gd.
## Кадр никогда не останавливается нарочно: на телефоне это выглядит как зависание.

const ME := 0
var view := WeightView.new()
var hud := WeightHud.new()
var sim: Weight
var bots: Array[WeightBot] = []
var mode := -1                   # -1 показ за меню, 0 разминка, 1 бой за очки, 2 вольный бой, 3 мастерская
var knock := false               # и это «Выбей с арены»: другие правила, второй режим без очков
var wait := 0
var after := 0
var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var opt := {}
var lesson := 0
var fresh := true            # первый бой: показать подсказку
var streak := 0
var felled := {}                 # кого выбил я, пока тело ещё летит: что крикнуть
var nap: JavaScriptObject
var duck := 0.0
var tune := -60.0
var streak_t := 0
var was := 0
var music: Array[AudioStreamPlayer] = []
var heat_mix := 0.0
var seen := 0                    # уже показанный шаг разминки
var turn := 0                    # вольный бой: какая арена следующая, если «по очереди»
var ladder := WeightLadder.new()
var own: WeightLadder             # настоящая лестница, пока открыта мастерская
var beats := []                   # счётчик кадров: длина последних кадров, мс
var slow := 0                     # кадров дольше 25 мс за бой
var worst := 0.0
var beat := 0
var rivals := [0, 1, 2]          # кто против тебя; -1 - подмастерье без имени в лестнице
var beaten := []                 # кого выбил ты
var killer := -1                 # кто выбил тебя
var paused := false
var told := 0                    # подсказки первых боёв
var frozen := 0                      # сколько боёв на льду уже начато: подсказка только в первом
var moored := false                   # своё ядро уже отскакивало от тумбы: подсказка больше не нужна
var learned := {}                 # новые приёмы: сколько раз уже подсказали за эту игру
var nudge := ""                  # подсказка по событию, держится недолго
var nudge_t := 0
var leap_hold := 0
var strong := false              # разминка: попал силой 2
var steamed := false             # подсказку про решётки уже видел

func _ready() -> void:
	get_window().title = "COUNTERWEIGHT"
	Engine.physics_ticks_per_second = Weight.TPS
	Engine.max_physics_steps_per_frame = 3       # после задержки не догоняем рывком
	add_child(view)
	add_child(hud)
	for n in ["grab", "throw", "hit", "heavy", "bounce", "clash", "perfect", "pick", "press", "out", "miss", "wood", "clank", "hook", "steam", "hiss", "snap", "wave", "blast", "shield", "yank", "white", "post", "smash", "ruin", "slam"]:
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
		if AudioServer.has_method("register_stream_as_sample"): AudioServer.register_stream_as_sample(v.stream)
		add_child(v)
		music.append(v)
	hud.atlas = view.atlas
	hud.view = view
	if not OS.has_feature("web"): get_tree().create_timer(1.0).timeout.connect(UPDATE.fine)
	var first: Array[Texture2D] = [view.atlas, view.seal, view.sides]
	first.append_array(view.floors)
	first.append_array(view.abysses)
	WeightWarm.over(self, first)
	hud.pause.connect(_pause)
	hud.menu.go.connect(_go)
	hud.menu.ladder = ladder
	hud.menu.faces = view.picture("faces")
	if FileAccess.file_exists("res://assets/weight/wordmark.webp"):
		hud.menu.wordmark = view.picture("wordmark")
	hud.menu.seal = view.seal
	hud.menu.cover = view.picture("cover")
	for n in 5: hud.menu.arenas.append(view.picture("arena_card_%d" % n))
	hud.menu.cups = view.picture("cups")
	hud.menu.bell = func(n): _sound(n, -8, 1.0, true)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() == 2 else "1"
	if opt.has("seed"): seed(int(opt.seed))
	if opt.has("say"): print("ИГРАЕТ ВЕРСИЯ ", WeightMenu.VERSION, " через ", Time.get_ticks_msec(), " мс")      # проверка обновлений
	if opt.has("fake"):                                # проверка: готовая запись вместо своей
		ladder.keep = false
		ladder.unpack(opt.fake.replace("'", "\""))
	else: ladder.restore()
	hud.clean = opt.has("clean")
	view.clean = hud.clean
	if opt.has("near"):
		var q: PackedStringArray = opt.near.split(",")
		view.lens = Rect2(float(q[0]), float(q[1]), float(q[2]), float(q[3]))
	get_window().size_changed.connect(_layout)
	if OS.has_feature("web"):                          # свернул браузер или ответил на звонок: бой ждёт на паузе
		nap = JavaScriptBridge.create_callback(func(_a): _pause())
		JavaScriptBridge.get_interface("window").nap = nap
	hud.menu.master = opt.has("master") or OS.has_feature("creator")      # creator - сборка для автора: своё приложение на телефоне
	if opt.has("master"): _go("lab")
	for k in opt:                                      # проверка: --lab_arena=4 --lab_forge=2 --lab_god=1
		if k.begins_with("lab_"): hud.menu.lab[k.trim_prefix("lab_")] = int(opt[k])
	start(int(opt.get("mode", "-1")))
	_layout()

func _wav(n: String) -> AudioStreamWAV:
	var path := "res://assets/weight/%s.wav" % n
	return load(path) if ResourceLoader.exists(path) else AudioStreamWAV.load_from_file(path)

func _layout() -> void:
	var w := get_window()
	hud.turn.visible = w.size.y > w.size.x and DisplayServer.is_touchscreen_available()      # на компьютере высокое окно не помеха
	if hud.turn.visible: hud.reset()
	await get_tree().process_frame
	var s := get_viewport_rect().size
	var top := 0.0
	if not hud.clean and s.x - s.y * 15.6 / 9.6 < 340: top = 56.0
	view.box = Rect2(0, top, s.x, s.y - top)
	hud.side = (s.x - view.box.size.y * 15.6 / 9.6) / 2
	hud.nook = 30.0 if opt.has("notch") or OS.has_feature("mobile") and not OS.has_feature("web") and DisplayServer.get_display_safe_area().position.x > 0 else 0.0

func _go(what: String) -> void:
	match what:
		"fight": start(1)
		"play_free": start(2)
		"play_edge": start(2, true)
		"drill": start(0)
		"drill_edge": start(0, true)
		"home": start(-1)
		"lab":
			if own == null:                                  # вход: дальше всё происходит с подменной лестницей
				own = ladder
				ladder = WeightLadder.lab(own)
				hud.menu.ladder = ladder
				hud.menu.lab.league = WeightLadder.league(own.rank)
				ladder.jump(hud.menu.lab.league)
			if mode >= 0: start(-1)
			hud.menu.open("lab")
		"lab_out":
			ladder = own
			own = null
			hud.menu.ladder = ladder
			start(-1)
		"play_lab": start(3)
		"resume": _resume()
		"quit":
			paused = false
			hud.menu.close()
			if mode == 1:                                   # сдался: место как у выбитого сейчас
				killer = -1
				_finish(maxi(2, sim.players.filter(func(q): return q.alive).size()))
			elif mode == 3: _go("lab")
			else: start(-1)

## Приложение на телефоне: звонок, шторка или другой экран - бой ждёт на паузе. В браузере то же делает страница.
const UPDATE := preload("res://weight/update.gd")
var asked := 0                   # когда последний раз спрашивали о новой версии
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and OS.has_feature("mobile") and not OS.has_feature("web") and is_node_ready(): _pause()
	if what == NOTIFICATION_APPLICATION_RESUMED and OS.has_feature("mobile") and not OS.has_feature("web") and is_node_ready() and Time.get_ticks_msec() - asked > 600000:
		asked = Time.get_ticks_msec()
		UPDATE.ask(self, int(WeightMenu.VERSION), func(n: int) -> void: hud.menu.newer = n)

func _pause() -> void:
	if paused or not hud.active: return
	paused = true
	hud.reset()
	hud.menu.mode = mode
	hud.menu.open("pause")

func _resume() -> void:
	paused = false
	hud.menu.close()
	hud.reset()
	wait = 20

func start(m: int, edge := false) -> void:
	mode = m
	knock = edge or opt.has("ring") or m == 3 and hud.menu.lab.ring == 1
	paused = false
	var menu := hud.menu
	var live := m >= 0 or hud.clean
	view.visible = live
	view.set_process(live)
	hud.pad.visible = live
	view.motion_scale = 0.32 if menu.calm else 1.0
	if not live:
		for track in music: track.stop()
	var eight: bool = not knock and (m == 1 or m == 2 or m == 3 and menu.lab.ring == 0 or opt.has("eight"))
	var rules := {"press": [900, 901, 902, 903], "limit": 900, "fill": 45, "walls": false, "iron": 30, "supply": [99999, 99999], "chest": 0, "duel": false} if m == 0 else {}
	if eight: rules["big"] = 1
	rules["seed"] = int(opt.seed) if opt.has("seed") else randi() % 1000000
	if opt.has("map"): rules["map"] = int(opt.map)
	if opt.has("arena"): rules["arena"] = int(opt.arena)
	elif m < 0: rules["arena"] = randi() % 2
	elif m == 1: rules["arena"] = ladder.arena
	elif m == 2:
		var open := range(WeightLadder.ARENAS.size()).filter(ladder.has_arena)
		rules["arena"] = menu.tour - 1 if menu.tour > 0 else open[turn % open.size()]
		if menu.tour == 0: turn += 1
	elif m == 3:
		rules["arena"] = menu.lab.arena
		if menu.lab.god: rules["god"] = ME
	if m == 0 and knock: rules = {"seed": rules.seed, "arena": 0, "crumble": [9000, 9001], "end": [9002, 9003], "melt": [9000, 10], "supply": [999999, 999999], "chest": 0, "duel": false, "limit": 9999, "items": false, "map": 0}
	sim = Ring.new(rules) if knock else Weight.new(rules)
	if m == 3: _outfit(sim.players[ME], menu.lab.forge)
	if m > 0 and int(rules.arena) == 4: frozen += 1
	felled.clear()
	rivals = ladder.next.duplicate() if m == 1 else [0, 1, 2]
	if m >= 2 or m < 0:
		rivals = range(WeightLadder.RIVALS.size())
		rivals.shuffle()
	bots.clear()
	while rivals.size() < sim.PLAYERS - 1: rivals.append(-1)      # в бою за очки трое из лестницы и четыре подмастерья
	rivals = rivals.slice(0, sim.PLAYERS - 1)
	view.helms = [ladder.helm] + rivals.map(func(i: int) -> int: return i + 1)
	view.balls = [ladder.core] + rivals.map(func(i: int) -> int: return maxi(0, i) % 5)
	view.metals = [ladder.metal] + rivals.map(func(i: int) -> int: return 0 if i >= 0 else WeightView.RUST)
	hud.names = ["Ты"]
	for n in rivals.size(): hud.names.append(WeightLadder.RIVALS[rivals[n]].name if rivals[n] >= 0 else WeightLadder.HANDS[n % 4])
	for i in sim.PLAYERS:
		var level: float = {-1: 0.6, 0: 0.3, 1: ladder.skill(), 2: [0.4, 0.7, 0.95][menu.power], 3: WeightLadder.RANKS[menu.lab.league * 2 + 1][2]}[m]
		if i > 0 and rivals[i - 1] < 0: level *= 0.7      # подмастерье слабее, правила те же
		var b: WeightBot = RingBot.new(i, randi(), float(opt.get("skill", level))) if knock else WeightBot.new(i, randi(), float(opt.get("skill", level)))
		if i > 0 and rivals[i - 1] >= 0:
			for k: String in WeightLadder.RIVALS[rivals[i - 1]].style: b.set(k, WeightLadder.RIVALS[rivals[i - 1]].style[k])
			b._mood()
		b.calm = m == 0
		bots.append(b)
	for t in int(opt.get("skip", "0")):
		sim.step(bots.map(func(b): return b.think(sim)))
	view.start(sim)
	view.clean = hud.clean or m < 0
	hud.sim = sim
	leap_hold = 0
	hud.reset()
	hud.sting = 0.0
	hud.hurt.fill(0.0)
	hud.urge = 0
	hud.hint = ""
	hud.tip = ""
	hud.active = m >= 0 and not opt.has("auto")
	after = 0
	seen = 0
	streak = 0
	beaten = []
	killer = -1
	strong = false
	told = 0
	beats.clear()
	slow = 0
	worst = 0.0
	nudge_t = 0
	heat_mix = 0.0
	for v in music:
		if m >= 0 and menu.music_on and not v.playing: v.play()
	lesson = int(opt.get("lesson", "0"))
	view.coach = false
	_watch(m if m > 0 and hud.active else 0)
	if not knock and lesson >= HUNT: sim.sweep()
	if m < 0:
		if opt.get("screen") == "result":                   # проверка: как выглядит итог
			menu.mode = 1
			menu.head = "Победа!"
			menu.won = ladder.result(1, [2, 1], -1)
		if not hud.clean: menu.open(opt.get("screen", "home"))
		wait = 0
	else:
		menu.close()
		wait = 0 if opt.has("auto") else 40
		if wait: hud.shout(WeightLadder.ARENAS[int(sim.rules.arena)] if m > 0 else "Разминка", 1.1)

## Измеритель кадров живёт на странице: игра только говорит ему, когда бой начался и кончился и что сейчас произошло.
func _watch(on: int) -> void:
	if hud.page != null and hud.page.cwFight != null: hud.page.cwFight(on, "%s, арена %d" % ["Выбей с арены" if knock else "главный бой", int(sim.rules.arena)])

## Мастерская: сразу собранный боец. Перековка на весь бой, чтобы успеть её рассмотреть.
func _outfit(p: Weight.Player, build: int) -> void:
	if build == 4: p.up = [3, 3, 3] if knock else [2, 2, 2]
	elif build > 0:
		p.forge = build - 1
		p.charge = 99
		if not knock: p.up[build - 1] = 3

## Счётчик кадров: считает всё, что дольше обычного кадра.
func _beat() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - beat) / 1000.0
	beat = now
	if ms > 500.0 or hud.menu.lab.meter == 0 or mode < 1 or hud.menu.visible or wait > 0:
		if hud.menu.lab.meter == 0: hud.meter = ""
		return
	beats.append(ms)
	if beats.size() > 60: beats.pop_front()
	if ms > 25.0: slow += 1
	worst = maxf(worst, ms)
	if Engine.get_process_frames() % 30 == 0:
		var sum := 0.0
		for v: float in beats: sum += v
		hud.meter = "Кадров в секунду %d, самый долгий %d мс, заминок %d" % [roundi(1000.0 * beats.size() / sum), int(worst), slow]

## Прицел чуть липнет к врагу: к нему самому или туда, где он будет, когда ядро долетит. Виден на полосе заранее.
func _magnet(p: Weight.Player, a: int) -> int:
	const SPAN := Weight.N * 7.0 / 360.0
	var v := float(Weight.per(sim.rules.fly[maxi(1, sim.level(sim.cores[p.core].heat)) - 1]))
	var best := SPAN
	for q in sim.players:
		if q.id == p.id or not q.alive or q.safe > 20: continue
		var d := Vector2(q.x - p.x, q.y - p.y)
		if d.length() > sim.reach(p) + 8000: continue
		for to: Vector2 in [d, d + Vector2(q.vx, q.vy) * d.length() / v]:
			var off := float(Weight.turn(Weight.angle(int(to.x), int(to.y)) - a))
			if absf(off) < absf(best): best = off
	if absf(best) >= SPAN: return a
	return posmod(a + roundi(best * 0.65 * (1.0 - pow(best / SPAN, 2))), Weight.N)

func _human() -> Array:
	var s := hud.stick
	var k := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO: s = k.normalized()
	var space := Input.is_physical_key_pressed(KEY_SPACE)
	var h := hud.hands()
	var pull: Vector2 = h[1]
	var a := -1
	if h[2]: a = Weight.CANCEL
	elif pull != Vector2.ZERO: a = Weight.angle(int(pull.x * 1000), int(pull.y * 1000))
	if h[0] and a == Weight.CANCEL: a = -1
	var p := sim.players[ME]
	if a >= 0 and p.core >= 0 and hud.menu.assist: a = _magnet(p, a)
	if space and a == -1 and p.core >= 0 and sim.cores[p.core].wound >= sim.rules.tap: a = p.face      # с клавиатуры ядро летит туда, куда смотришь
	if knock and h.size() > 5 and h[5] and p.fall > 0:             # повис: рывок идёт к плите, если стик не показывает на неё сам
		var way := (sim as Ring).shore(p)
		if s.normalized().dot(way) < 0.5: s = way
	leap_hold = 18 if h[4] else maxi(0, leap_hold - 1)      # нажал чуть раньше, чем вылетел за край: засчитать
	return [int(s.x * 100), int(s.y * 100), h[0], a, int(h[3] or Input.is_physical_key_pressed(KEY_E)), int(h[4] or knock and p.fall > 0 and leap_hold > 0 or Input.is_physical_key_pressed(KEY_Q)), int(h.size() > 5 and h[5] or Input.is_physical_key_pressed(KEY_SHIFT))]

func _process(_dt: float) -> void:
	_beat()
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
	if hud.turn.visible:                               # телефон держат вертикально: бой ждёт
		view.prev = view.cur
		return
	if paused:
		view.prev = view.cur
		return
	if mode < 0 and hud.menu.visible:
		# Лобби непрозрачно. Вместо фоновой партии проверяем позднюю синхронизацию раз в секунду.
		if Engine.get_physics_frames() % 60 == 0:
			if hud.menu.screen == "home" and ladder.newer(): hud.menu.queue_redraw()
			if not hud.menu.master and OS.has_feature("web") and JavaScriptBridge.eval("!!window.creator", true):
				hud.menu.master = true
				hud.menu.queue_redraw()
		return
	if wait > 0:
		wait -= 1
		view.prev = view.cur
		return
	streak_t = maxi(0, streak_t - 1)
	_mix()
	if after > 0:
		after -= 1
		if after == 0: _finish(sim.players[ME].place)
	if sim.over:
		view.prev = view.cur
		if sim.coast():                                # исход решён, но последний сбитый ещё летит
			view.sync()
			_react()
		return
	var inp := []
	for i in sim.PLAYERS:
		inp.append(_human() if i == ME and hud.active else bots[i].think(sim))
	sim.step(inp)
	if mode == 0 and sim is Ring:                      # в разминке жизни не кончаются
		for p in sim.players: p.hp = sim.rules.hp
	elif mode == 0:                                      # в разминке здоровье возвращается
		for p in sim.players:
			if p.hp < sim.rules.hp and p.safe == 1: p.hp = sim.rules.hp
			if p.id != ME and not p.alive and sim.tick - p.struck > 150: sim.rise(p.id)      # и выбитый соперник возвращается
	view.sync()
	_react()
	_teach()
	if mode == 3 and hud.menu.lab.god and sim.players[ME].safe == 1: sim.players[ME].hp = sim.rules.hp
	if sim.over and after == 0 and not hud.menu.visible: after = 70

## Итог показывается сразу, как выбыл: место уже известно, остальные доигрывают за экраном.
func _finish(place: int) -> void:
	if mode < 0 or hud.clean:
		start(mode, knock)
		return
	var p := sim.players[ME]
	if place < 1: place = 2                             # время вышло поровну
	var menu := hud.menu
	hud.active = false
	_watch(0)
	hud.hint = ""
	hud.tip = ""
	menu.mode = mode
	menu.edge = knock
	menu.won = {}
	menu.lines = [
		"Выбито %d, попаданий %d из %d бросков" % [p.kills, p.hits, p.throws],
		"Увернулся %d, спасся из провала %d, вылетел %d" % [p.dodges, p.saves, p.fell]] if sim is Ring else [
		"Выбито %d, попаданий %d из %d бросков" % [p.kills, p.hits, p.throws],
		"Увернулся %d, ящиков %d, отборов %d из %d попыток" % [p.dodges, p.crates, p.perfects, p.tries]]
	if mode == 3 and hud.meter != "": menu.lines.append(hud.meter)
	menu.head = "Победа!" if place == 1 else "%d-е место" % place
	if mode == 1: menu.won = ladder.result(place, beaten, killer, p.hits > 0)
	_sound("win" if place == 1 else "lose", -8, 1.0, true)
	menu.open("result")

## Перековка: первое усиление, дошедшее до 3. На три применения.
const FORGE := [
	["Перековка: Таран", "Таран на 3 рывка: ломаешь собой ящики и бьёшь встречного"],
	["Перековка: Взрыв", "Взрыв на 3 броска силой 2 и 3: ядро взрывается там, где остановилось. Круг виден в прицеле"],
	["Перековка: Рикошет", "Рикошет на 3 броска силой 2 и 3: ядро отскакивает от стен дважды. Бей из-за угла"]]

## Разминка: приёмы по порядку, следующий открывается, когда получился прошлый.
const HUNT := 3                  # ящики нужны только первым трём приёмам, дальше поле чистое
const DODGE := 6                 # с этого приёма соперник сам бросает в тебя
const LAST := 8                  # отбор
const LESSONS := [
	"1 из 9. Зажми БРОСОК, тяни палец в сторону и отпусти: ядро полетит по полосе",
	"2 из 9. Сломай 3 ящика. Из них падают усиления",
	"3 из 9. Держи до цифры 2 и сломай кованый ящик, он с латунным замком",
	"4 из 9. Брось ядро подальше и нажми «К ядру»: цепь пронесёт тебя к нему, в полёте тебя не задеть",
	"5 из 9. Попади в соперника. Коротко коснёшься: летит в ближайшего, но бегущий увернётся. Тянешь: целься чуть впереди",
	"6 из 9. Раскрути до 3: такой удар выбивает сразу. Но промах дорого стоит: ядро застрянет, и цепь удержит тебя",
	"7 из 9. РЫВОК: в тебя летит ядро, веди стик вбок и нажми. Пока летишь, ядра проходят сквозь тебя",
	"8 из 9. Загорелась кнопка — жми её. «Бросок» горит, когда ядро можно сбить, «Рывок» — когда оно слишком сильное",
	"9 из 9. ОТБОР: смотри на соперника, иди навстречу ядру и нажми, когда кольцо сожмётся. Это трудно!",
	"Готово! Теперь ты знаешь всё. Нажми паузу и выходи в бой"]

## Разминка для «Выбей с арены»: сначала удар, потом защита, потом край.
const DRILL := [
	"1 из 8. Зажми БРОСОК, тяни палец в сторону и отпусти: ядро полетит по полосе",
	"2 из 8. Попади в соперника. Держи прицел: стрелки покажут, куда он улетит",
	"3 из 8. Раскрути дольше, до цифры 2, и попади: такой удар несёт втрое дальше. Вплотную удар слабый, ядру нужен разгон",
	"4 из 8. РЫВОК: веди стик и нажми. Пока летишь, ядра проходят сквозь тебя",
	"5 из 8. Летит ядро? Коротко нажми БРОСОК: твоё собьёт его, и удара не будет",
	"6 из 8. Рванись за край. Если твоё ядро лежит на арене, жми «К ЯДРУ»: цепь вытащит. Сначала брось ядро, потом рванись",
	"7 из 8. Выбей соперника с арены: чем краснее его кольцо, тем дальше он летит",
	"8 из 8. ОТБОР: стой лицом к летящему ядру и нажми, когда кольцо сожмётся. Это трудно!",
	"Готово! Теперь ты знаешь всё. Нажми паузу и выходи в бой"]
const DRILL_LAST := 7

func _drill(p: Weight.Player) -> void:
	if sim.events.any(func(e): return e.e == "hit" and e.by == ME and e.p != ME and e.dmg >= 2): strong = true
	var done: bool = [p.throws >= 1, p.hits >= 1, strong, seen > 0 and p.dash > 0, p.rallies >= 1, p.saves >= 1, p.kills >= 1, p.perfects >= 1, false][lesson]
	seen = 1
	if done:
		lesson += 1
		seen = 0
		if lesson > DRILL_LAST and not ladder.edge:
			ladder.drill = true
			ladder.edge = true
			ladder.save()
		_sound("perfect", -6)
		hud.shout("Есть!", 0.8)
	view.coach = lesson == DRILL_LAST
	var near := _near() if lesson in [4, DRILL_LAST] else -1
	for i in range(1, 4): bots[i].tutor = i == near
	hud.hint = DRILL[lesson]

## Подсказки нового боя: первые бои и только по делу.
func _coach_ring(p: Weight.Player) -> void:
	var r := sim as Ring
	var due: int = sim.rules.chest - sim.tick
	hud.tip = "Сундук: %d" % (due / 60 + 1) if due > 0 and due < 600 and r.queue.size() > r.core_n else ""
	if p.fall > 0:
		hud.hint = ""
		return
	nudge_t = maxi(0, nudge_t - 1)
	if not hud.menu.tips: return
	if mode != 3 and not ladder.edge:                  # кто знал старые правила, тоже должен узнать новые
		if sim.tick == 20: _nudge("edge1", "Выбивай соперников за край. Чем меньше у бойца брони, тем дальше он летит. У каждого три жизни")
		elif sim.tick == 420: _nudge("edge2", "РЫВОК: пока летишь, ядра проходят сквозь тебя")
		elif sim.tick == 900: _nudge("edge3", "Вылетел за край, а ядро лежит на арене? Жми «К ЯДРУ», цепь вытащит")
	if nudge_t > 0: hud.hint = nudge
	elif mode == 3 or mode == 1 and ladder.fights > 2: return
	elif p.throws == 0 and sim.tick < 900: hud.hint = "Зажми БРОСОК, тяни палец туда, куда бить, и отпусти"
	elif sim.tick < 420: hud.hint = "Держись подальше от края: за ним теряешь жизнь"

## Кованая цель для третьего урока. Слабый удар мог снять последние оковы.
func _practice_iron(p: Weight.Player) -> void:
	if not sim.drops.is_empty(): return
	const U := Weight.U
	var spot := -1
	for d in Weight.DIRS:
		for k in range(1, 4):
			var x := p.x / U + d.x * k
			var y := p.y / U + d.y * k
			var what := sim.at(x, y)
			if what == Weight.IRON:
				var target := sim.mid(y * sim.W + x)
				if sim.cast(p.x, p.y, target.x - p.x, target.y - p.y).z == y * sim.W + x: return
				break
			if what != Weight.FREE: break
			if k < 2 or spot >= 0: continue
			var i := y * sim.W + x
			var m := sim.mid(i)
			if sim.grates.has(i) or sim.items.any(func(it): return sim.cell(it.x, it.y) == i): continue
			if sim.players.any(func(q): return q.alive and sim.near(q, m.x, m.y, U)): continue
			if sim.cast(p.x, p.y, m.x - p.x, m.y - p.y).x <= Weight.T1: continue
			spot = i
	if spot >= 0:
		sim.drops.append({"c": spot, "kind": Weight.IRON, "loot": -1, "t": Weight.TPS / 2})

func _teach() -> void:
	hud.hint = ""
	if not hud.active: return
	var p := sim.players[ME]
	if sim is Ring:
		if mode > 0: _coach_ring(p)
		else: _drill(p)
		return
	if mode > 0:                                       # в бою подсказки только в первые разы, по одной
		if p.throws > 0: fresh = false
		var gate := int(sim.rules.gate) - sim.tick
		hud.tip = "Стены %d" % ((gate + 59) / 60) if gate > 0 and not sim.duel else ("Осталось: %d" % sim.players.filter(func(q): return q.alive).size() if sim.PLAYERS > 4 else "")
		if sim.rules.chest > 0 and sim.duel == 0 and sim.tick > sim.rules.chest - 900 and sim.tick < sim.rules.chest: hud.tip = "Сундук: %d" % ((sim.rules.chest - sim.tick) / 60 + 1)
		if sim.phase < sim.PRESS.size() - 1:
			var left: int = int(sim.rules.press[sim.phase]) * Weight.TPS - sim.tick
			if left > 0 and left <= 600: hud.tip = "Обвал: %d" % ((left + 59) / 60)
		if not hud.menu.tips or sim.duel > 0 or sim.incoming(p, 40) >= 0:
			nudge_t = 0
			return
		if sim.rules.arena == 3 and not moored and ladder.rank < 4 and sim.tick > 720 and sim.tick < 2100: hud.hint = "Ядро от канатной тумбы летит быстрее и дальше: бей из-за угла"
		if sim.rules.arena == 4 and frozen < 2 and ladder.rank < 8 and sim.tick > 720 and sim.tick < 1900: hud.hint = "По льду скользишь, а сбитый улетает вдвое дальше"
		if sim.PLAYERS > 4 and mode != 3 and not ladder.eight:      # первый бой на восьмерых
			if sim.tick == 40: _nudge("eight1", "Теперь вас восемь, и стен нет. Камера едет за тобой, последний на ногах побеждает")
			elif sim.tick == 420: _nudge("eight2", "Загорелась кнопка? Жми её: «Бросок» собьёт летящее ядро, «Рывок» уведёт от сильного")
			elif sim.tick == 900:
				_nudge("eight3", "Стрелка у края экрана: красная — оттуда летит ядро, цветная — где ближайший враг")
				ladder.eight = mode == 1
		elif mode != 3 and not ladder.dash:              # кто играл раньше, тоже должен узнать, что нового
			if sim.tick == 300: _nudge("new1", "Новое: РЫВОК. Пока летишь, ядра проходят сквозь тебя")
			elif sim.tick == 900: _nudge("new2", "Ядро в ядро: равные отлетают, а раскрученное сильнее пробивает слабое")
			elif sim.tick == 1500:
				_nudge("new3", "Перековка теперь на три применения. Потом собери ещё одно усиление, и она вернётся")
				ladder.dash = mode == 1                      # запишется вместе с итогом боя
		nudge_t = maxi(0, nudge_t - 1)
		if nudge_t > 0:
			hud.hint = nudge
			return
		if mode == 3 or mode == 1 and ladder.fights > 2: return
		if fresh: hud.hint = "Зажми БРОСОК, тяни палец туда, куда бить, и отпусти"
		elif sim.rules.gate > 0 and sim.tick < 720: hud.hint = "Стены с красным глазком заперты до 0:40. Пока ломай ящики и собирай усиления"
		elif not steamed and not sim.grates.is_empty() and sim.tick < 1500: hud.hint = "Решётка покраснела? Сойди с неё: сейчас ударит паром"
		elif sim.tick > sim.rules.chest and sim.chest_hp > 0 and sim.tick < sim.rules.chest + 480: hud.hint = "Сундук держит силу 4. Внутри три усиления, хватает их любой"
		if sim.tick > 1500: steamed = true
		return
	if lesson == 2 and p.irons == 0:
		seen += 1
		if seen % (6 * Weight.TPS) == 0: _practice_iron(p)
	if lesson == DODGE and p.dash == int(sim.rules.dash) - 1: seen += 1      # с пятого рывка верим, что понял
	var done: bool = [p.throws >= 1, p.crates >= 3, p.top >= 2 and p.irons >= 1, p.pulls >= 1, p.hits >= 1, p.top >= 3, p.dodges >= 1 or seen >= 5, p.rallies >= 1, p.perfects >= 1, false][lesson]
	if done:
		lesson += 1
		seen = 0
		if lesson > LAST and not (ladder.drill and ladder.dash):
			ladder.drill = true
			ladder.dash = true
			ladder.save()
		_sound("perfect", -6)
		hud.shout("Есть!", 0.8)
		if lesson == HUNT: sim.sweep()                    # ядру нужен простор, а к сопернику не надо прокапываться
	view.coach = lesson == LAST
	var near := _near() if lesson >= DODGE and lesson <= LAST else -1
	for i in range(1, 4): bots[i].tutor = i == near
	hud.hint = LESSONS[lesson]

## Новый приём объясняется в тот миг, когда он случился, и только первые два раза.
func _nudge(key: String, text: String) -> void:
	if mode <= 0 or not hud.active or not hud.menu.tips or learned.get(key, 0) >= 2: return
	learned[key] = learned.get(key, 0) + 1
	nudge = text
	nudge_t = maxi(100, text.length() * 3)      # короткая строка на 1,7 с, длинная на 3,5

func _near() -> int:                                   # учит тот, кто ближе
	var me := sim.players[ME]
	var best := -1
	var gap := 1e18
	for i in range(1, 4):
		var a := sim.players[i]
		if not a.alive: continue
		var d := Vector2(a.x - me.x, a.y - me.y).length() - 20000.0 * float(bots[i].tutor)      # не меняется от каждого шага
		if d < gap:
			gap = d
			best = i
	return best

## Музыка: ход идёт всегда, второй слой нарастает, когда близко враг, накал или конец.
func _mix() -> void:
	var want := 0.0
	if mode > 0:
		var alive := sim.players.filter(func(q): return q.alive).size()
		want = 0.35 * float(sim.tick > 60 * (40 if sim.PLAYERS > 4 else 60)) + 0.35 * float(alive == 2)
		if sim.duel > 0: want += 0.6
		if sim.cores.any(func(c): return c.state == Weight.HOLD and sim.level(c.heat) == 3): want += 0.3
		var me := sim.players[ME]
		if sim.players.any(func(q): return q.id != ME and q.alive and me.alive and sim.near(me, q.x, q.y, 50000)): want += 0.35
	heat_mix = move_toward(heat_mix, clampf(want, 0, 1), 0.012)
	var on := hud.menu.music_on and mode >= 0 and (hud.active or opt.has("auto") or not sim.over)
	duck = maxf(0, duck - 0.022)
	tune = move_toward(tune, -13.0 if on else -60.0, 0.8)
	music[0].volume_db = tune - 16.0 * minf(1.0, duck * 1.4)
	music[1].volume_db = linear_to_db(maxf(0.001, heat_mix)) - 13.0 - 16.0 * minf(1.0, duck * 1.4) if on else -60.0

func _sound(n: String, vol := 0.0, pitch := 1.0, always := false) -> void:
	if not hud.menu.sfx_on: return
	if (mode < 0 or hud.menu.visible) and not always:
		return                                         # за меню бой идёт без звука
	var v := voices[voice]
	voice = (voice + 1) % voices.size()
	v.stream = sounds[n]
	v.volume_db = vol
	v.pitch_scale = pitch
	v.play()

## Второй режим: удержаться можно и рывком, и отбивом; горит то, что сработает.
func _urge_ring(p: Weight.Player) -> int:
	if not p.alive or p.fall > 0 or p.dash > 0 or p.core >= 0: return 0
	var say := sim.answer(p)
	return 1 if say > 0 else 2 if say < 0 and sim.can_dash(p) else 0

func _deathblow(i: int) -> String:
	for e: Dictionary in sim.events:
		if e.e == "hit" and e.p == i and e.kill: return "Расплата!" if e.pay else {"back": "Ядром в спину!", "burst": "Взрывом!", "ram": "Протаранил!", "fall": "В провал!"}.get(e.how, "Выбит!")
	return "Выбит!"

func _hit_ring(e: Dictionary) -> void:
	var mine: bool = e.p == ME or e.by == ME
	var v := 0.0 if mine else -16.0
	_sound("hit" if e.soft or e.dmg == 1 else ("smash" if e.dmg == 2 else "ruin"), v - (5.0 if e.soft else 0.0), randf_range(0.94, 1.05))
	if e.p == ME: hud.sting = minf(1.0, (0.2 if e.soft else 0.4) + 0.2 * e.dmg)
	if mine:
		_buzz(30 * e.dmg)
		duck = 0.25 * e.dmg
	if e.p == ME:
		if e.shattered:
			hud.shout("Броня разбита!", 1.0)
			_nudge("shattered", "Кольцо мигает: броня разбита, любой удар унесёт далеко. Держись середины или возьми починку")
	elif e.by == ME:
		if e.soft:
			hud.pop("Вплотную слабо")
			_nudge("soft", "Вплотную ядро не успевает разогнаться. Отойди на два шага и бей")
		else: hud.pop("Разбил броню!" if e.shattered else {"back": "Ядром в спину!", "blast": "Котлом!", "burst": "Взрывом!", "ram": "Протаранил!"}.get(e.how, "Рикошет!" if e.bank > 0 else ["Попал!", "Крепко!", "Со всей силы!"][e.dmg - 1]))

func _buzz(ms: int) -> void:
	if hud.active: Input.vibrate_handheld(ms)

func _react() -> void:
	var p := sim.players[ME]
	var lv := sim.level(sim.cores[p.core].heat) if p.core >= 0 else 0
	var now := sim.urge(p) if mode >= 0 and not (sim is Ring) and hud.active else 0      # какая кнопка загорелась
	if sim is Ring and hud.active: now = _urge_ring(p)
	if now != hud.urge and now > 0:
		_sound("grab", -5, 1.7 if now == 1 else 1.25)
		_buzz(14)
	hud.urge = now
	if lv > was and lv > 1:                            # новая ступень раскрутки слышна и чувствуется в руке
		_sound("white" if lv == 3 else "grab", -7, 1.0 if lv == 3 else 1.35)
		_buzz(8 * lv)
	was = lv
	var puff := 99.0                                   # до ближайшей ударившей решётки: звук один на всех
	if hud.page != null and hud.menu.master and not sim.events.is_empty(): hud.page.cwMark = str(sim.events[-1].e)      # что было перед заминкой
	for e: Dictionary in sim.events:
		var mine: bool = e.get("p", -1) == ME or e.get("by", -1) == ME
		var v := 0.0 if mine else -16.0                 # чужое звучит заметно тише
		match e.e:
			"spin": if mine: _sound("grab", -9, 0.95)
			"throw": _sound("throw", v - 4, 0.8 + 0.16 * e.power)
			"back": _sound("yank", v - 6)
			"bounce":
				if e.post >= 0 and e.c == ME: moored = true
				if e.post >= 0: _sound("post", -7 if e.c == ME else -15, randf_range(0.95, 1.08))
				elif e.c == ME: _sound("bounce", -13, randf_range(0.9, 1.1))
			"break":
				_sound("wood", v - 4, randf_range(0.88, 1.14))
				if e.p == ME: _buzz(8)
			"dent": _sound("clank", v - 1, randf_range(0.85, 1.0))
			"pull": _sound("hook", v - 3, 1.1)
			"gate":
				_sound("snap", -4, 0.8)
				_sound("clank", -5, 0.7)
				if mode > 0 and hud.active: hud.pop("Замки сняты")
			"chest_soon":
				_sound("press", -6, 1.2)
				if mode > 0 and hud.active: hud.pop("Сундук в центре")
			"chest": _sound("blast", -5, 0.75)
			"crack": _sound("clank", v - 1, 0.7)
			"open":
				_sound("wood", v - 2, 0.75)
				_sound("pick", v - 4, 0.8)
			"duel":
				_sound("white", -3, 0.8)
				if mode > 0 and hud.active: hud.shout("Дуэль!", 1.8)
			"bump":
				_sound("heavy", v - 7, 1.25)
				if e.q == ME: hud.pop("Сбили")
			"steam": puff = minf(puff, Vector2(e.x - p.x, e.y - p.y).length() / Weight.U)
			"lit": _sound("hiss", -10)
			"blast": _sound("blast", -4, randf_range(0.9, 1.08))
			"clash":                                   # каждая ступень перестрелки звучит выше
				var in_it: bool = e.p == ME or e.q == ME
				_sound("clash", 1.0 if in_it else -16.0, 0.82 + 0.17 * e.power)
				if in_it: _sound("clank", -1.0, 0.7 + 0.2 * e.power)
				if in_it:
					_buzz(20 * e.power)
					duck = 0.5
					if sim is Ring: hud.pop("Отбил!" if sim.cores[ME].born > sim.cores[e.q if e.p == ME else e.p].born else "Сшибка")
					elif e.win == ME:
						hud.pop("Пробил!")
						_nudge("pierce", "Твоё раскручено сильнее: оно сбило чужое и летит дальше, но на ступень слабее")
					elif e.win >= 0:
						hud.pop("Пробили!")
						_nudge("pierced", "Чужое раскручено сильнее, такое не сбить. Уходи рывком")
					elif sim.cores[ME].born > sim.cores[e.q if e.p == ME else e.p].born: hud.pop("Отбил!")
			"boom":
				_sound("blast", 0.0 if e.p == ME or e.q == ME else -5.0, 0.7)
				_sound("smash", -3.0, 0.8)
				duck = 0.8
				if e.p == ME or e.q == ME:
					_buzz(90)
					hud.shout("Взрыв!", 0.9)
					_nudge("boom", "Третья сила в третью: взрыв. Сносит ящики и раскидывает всех, но не ранит")
			"grab": if mine: _sound("grab", -6, 1.5)
			"dash":
				_sound("yank", v - 7, 1.35 if not e.ram else 0.9)
				if e.p == ME: _buzz(10)
			"dodge":
				if e.p == ME:
					_sound("grab", -5, 1.5)
					hud.pop("Увернулся!")
			"doom": if hud.active: _sound("press", -15, 1.3)
			"sink": _sound("slam", -13, 0.7)
			"melt":
				_sound("heavy", -6, 0.6)
				if mode > 0 and hud.active: hud.shout("Броня плавится!", 1.4)
			"edge":
				if e.p == ME:
					_sound("hook", -4, 0.7)
					_buzz(30)
			"save":
				_sound("perfect", v - 5, 1.15)
				if e.p == ME:
					hud.shout("Спасся!", 0.9)
					_buzz(25)
				elif sim.players[e.p].shover == ME: hud.pop("Выкарабкался")
			"sunk":
				_sound("out", -1 if mine else -9)
				_sound("hiss", -4 if mine else -12)
				hud.struck(e.p, 1)
				if e.p == ME:
					duck = 0.7
					_buzz(90)
					if e.left > 0: hud.shout("Осталась 1 жизнь" if e.left == 1 else "Осталось жизней: %d" % e.left, 1.3)
				elif e.by == ME:
					streak = streak + 1 if streak_t > 0 else 1
					streak_t = 60 * 12
					hud.shout(["Выбил!", "Двойной!", "Тройной!"][mini(streak, 3) - 1], 1.1)
					_buzz(60)
			"rise": if e.p == ME: _sound("hook", -5, 1.2)
			"spent":
				if e.p == ME:
					hud.pop("Оружие кончилось" if knock else "Перековка кончилась")
					if not knock: _nudge("spent", "Собери ещё одно такое усиление, и перековка вернётся на три применения")
			"whiff":                                   # расплата: ядро застряло, цепь держит
				_sound("snap", v - 2, 0.65)
				if e.p == ME:
					_sound("clank", -6, 0.55)
					hud.pop("Промах!")
					_nudge("whiff", "Промах. Сбрось цепь командой «К ядру»")
				elif sim.near(p, sim.players[e.p].x, sim.players[e.p].y, 60000) and hud.active:
					_nudge("prize", "Пока враг на цепи, твой удар сильнее на 1")
			"burst": _sound("blast", v - 3, 1.25)
			"forge":
				_sound("perfect", v - 2, 0.7)
				_sound("clash", v - 5, 0.6)
				if e.p == ME:
					_buzz(60)
					hud.pop(FORGE[e.kind][0])
					nudge = FORGE[e.kind][1]
					nudge_t = 130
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
				_sound("ruin" if e.kill else ("smash" if e.dmg >= 2 else "hit"), v, randf_range(0.94, 1.05))
				if sim is Ring:
					_hit_ring(e)
					continue
				hud.struck(e.p, e.dmg)
				if mine:
					_buzz(35 * mini(e.dmg, 3))
					duck = 0.9 if e.kill else (0.5 if e.dmg >= 2 else 0.2)      # музыка на миг приседает, удар слышно целиком
				if e.by == ME and e.p != ME and not e.kill:
					hud.pop({"back": "В спину!", "blast": "Котлом!", "steam": "Загнал в пар!", "fall": "Столкнул!", "burst": "Взрывом: -%d" % e.dmg, "ram": "Протаранил!"}.get(e.how, "Расплата: -%d" % e.dmg if e.pay else ("Рикошет!" if e.bank > 0 else "Попал: -%d" % e.dmg)))
				elif e.p == ME and not e.kill: hud.pop("Паром: -1" if e.how == "steam" else "Провалился: -1" if e.how == "fall" else ("Расплата: -%d" % e.dmg if e.pay else "-%d" % e.dmg))
			"slam": _sound("slam", (0.0 if e.p == ME else -8.0) - (0.0 if e.v > 1800 else 6.0), randf_range(0.9, 1.08))
			"wreck":
				_sound("out", -2 if e.p == ME or felled.has(e.p) else -8)
				if felled.has(e.p) and sim.players[ME].alive: hud.shout(felled[e.p], 1.3)
				felled.erase(e.p)
			"out" when sim is Ring:
				if e.by == ME and e.p != ME: beaten.append(rivals[e.p - 1])
				if e.p == ME and hud.active:
					hud.active = false
					killer = rivals[e.by - 1] if e.by > 0 else -1
					hud.shout("Ты выбит", 1.4)
					after = 80
				elif mode > 0 and hud.active and e.by != ME: hud.pop("%s выбит" % hud.names[e.p])
			"out":
				if e.by == ME and e.p != ME:
					streak = streak + 1 if streak_t > 0 else 1
					streak_t = 60 * 12
					felled[e.p] = [_deathblow(e.p), "Двойной!", "Тройной!", "Четверной!", "Мясорубка!"][mini(streak, 5) - 1]      # крикнем, когда тело долетит
					beaten.append(rivals[e.p - 1])
				if e.p == ME and hud.active:
					hud.active = false
					killer = rivals[e.by - 1] if e.by > 0 else -1
					hud.shout("Ты выбит", 1.4)
					after = 80
			"pick":
				if mine and e.kind >= Ring.TOOL:
					_sound("perfect", -5, 0.8)
					hud.shout(["Таран!", "Взрыв!", "Рикошет!"][e.kind - Ring.TOOL], 1.0)
					_buzz(40)
					_nudge("tool%d" % e.kind, ["Таран на 3 рывка: рывок сбивает врагов и ломает ящики", "Взрыв на 3 броска: ядро взрывается там, где остановилось, а попал — удар сильнее", "Рикошет на 3 броска: ядро отскакивает от краёв арены и с каждым отскоком бьёт сильнее"][e.kind - Ring.TOOL])
				elif mine:
					_sound("pick", -5, [1.12, 0.94, 0.84, 1.26, 1.0][e.kind])
					var up: int = p.up[e.kind] if e.kind < 3 else 0
					hud.pop(["Ход +%d%%" % (int(sim.rules.run_up[up]) - 100), "Раскрутка +%d%%" % (int(sim.rules.heat_up[up]) - 100), "Цепь: дальше и быстрее", "Щит", "Починка"][e.kind])
			"warn":
				_sound("press", -4)
				if mode > 0 and hud.active:
					hud.pop("Край рушится!")
					_nudge("ruin", "Красные плиты сейчас упадут. Останешься на них: минус здоровье")
			"ruin":
				_sound("slam", -4, 0.55)
				_sound("blast", -9, 0.6)
				_buzz(25)
			"press":
				if sim.final() and mode > 0 and hud.active: hud.shout("Последний рубеж", 1.8)
	if puff < 9.0: _sound("steam", -9 - 1.8 * puff)
