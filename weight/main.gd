extends Node2D
## «Противовес»: один бой, четыре бойца, каждый за себя, у каждого своё ядро на цепи. Правила в weight/sim.gd.
## Кадр никогда не останавливается нарочно: на телефоне это выглядит как зависание.

var ME := 0                           # мой номер в бою: 0 везде, кроме гостя в дуэли по сети
var link: WeightLink                  # дуэль с другом по одной сети
var view := WeightView.new()
var hud := WeightHud.new()
var sim: Weight
var bots: Array[WeightBot] = []
var mode := -1                   # -1 меню; 0 разминка; 1 бой за очки; 2 свободный; 3 мастерская; 4 дуэль
var knock := false               # и это «Выбей с арены»: другие правила, второй режим без очков
var duel_score := Vector2i.ZERO
var duel_round := 0
var duel_stats := {}
var duel_last := ""
var duel_rival := 0
var lied := -999                       # когда показал ложный замах: купится ли кто
var recording: WeightReplay
var last_replay: WeightReplay
var replay_viewer: WeightReplayViewer
var wait := 0
var after := 0
var brief := false                # первый урок: только то, без чего в бою не понять ничего
const BRIEF := [0, 2, 5, 6, 7]
var sounds := {}
const FX_TRICKS := ["skill_bank", "skill_hook", "skill_triple", "skill_swap", "skill_mirror", "skill_wall", "skill_pulse", "skill_snare", "skill_decoy", "skill_link", "skill_fire", "skill_zap"]
const FX_VARIANTS := {"hit": 3, "throw": 3, "wood": 2, "bounce": 2, "clank": 2}
var fx_rotation := {}
const QUIET := -3.0                                  # общая громкость: автор попросил чуть тише
var fx_last := {}                                    # звук: [кадр, громкость]; одинаковые в один миг складывались и хрипели
const FX_GAIN := 5.0                                 # новый набор записан тише прежнего, press остался старый
var voices: Array[AudioStreamPlayer] = []
var score := AudioStreamPlayer.new()                 # темы целиком: меню, дуэль, кампания, финал; в общем бою молчит
static var BASE := -11.0 if WeightView.PC else -13.0      # слои Iron Pendulum записаны тише прежних
var air := ""                                        # какая тема сейчас звучит
var voice := 0
var opt := {}
var lesson := 0
var thump := 0                         # до следующего удара сердца в финале
var precision_drill := false
var practice: WeightPractice         # «Попробовать» из туториала: разминка на одном приёме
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
var kept := 0                    # сколько ударов уже держал щитом, когда начался шаг разминки
var turn := 0                    # вольный бой: какая арена следующая, если «по очереди»
var ladder := WeightLadder.new()
var own: WeightLadder             # настоящая лестница, пока открыта мастерская
var beats := []                   # счётчик кадров: длина последних кадров, мс
var slow := 0                     # кадров дольше 25 мс за бой
var worst := 0.0
var beat := 0
var rivals := [0, 1, 2]          # кто против тебя; -1 - подмастерье без имени в лестнице
var beaten := []                 # кого выбил ты
var paused := false
var quitting := false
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
	var start_ms := Time.get_ticks_msec()
	get_window().title = "COUNTERWEIGHT"
	if OS.has_feature("pc"):get_tree().auto_accept_quit=false
	Engine.physics_ticks_per_second = Weight.TPS
	Engine.max_physics_steps_per_frame = 3       # после задержки не догоняем рывком
	add_child(view)
	add_child(hud)
	var art_ms := Time.get_ticks_msec()
	for n in ["grab", "throw", "hit", "heavy", "bounce", "clash", "perfect", "pick", "press", "out", "miss", "wood", "clank", "hook", "steam", "hiss", "snap", "wave", "blast", "shield", "yank", "white", "post", "smash", "ruin", "slam", "precise", "round", "ready", "gong", "heart", "pant", "zap", "charge", "jaw", "glass", "swap", "rattle", "quake", "creak", "ruins", "horn", "train", "split", "lava", "alarm", "flame", "arc", "blow2", "blow3"]:
		sounds[n] = _wav(n)
	for n in ["ui_hover", "ui_click", "ui_back", "ui_open", "ui_tab", "ui_mode", "ui_toggle", "ui_volume", "ui_preview", "ui_equip", "ui_start", "ui_pause", "ui_resume", "ui_chest", "ui_reward", "ui_rank", "windup", "throw2", "throw3", "feint", "hit2", "hit3", "bounce2", "clank2", "unshield", "dash", "ram", "dodge", "mend", "skill_bank", "skill_hook", "skill_triple", "skill_swap", "skill_mirror", "skill_wall", "skill_pulse", "skill_snare", "skill_decoy", "skill_link", "skill_fire", "skill_zap", "wood2", "stir", "win", "lose", "bash", "field_chest", "forge", "edge", "save", "melt", "wall_up"]:
		sounds[n] = _wav(n)
	for n in sounds:                                   # звуки готовим заранее, иначе первый показ каждого даёт заминку
		if AudioServer.has_method("register_stream_as_sample"): AudioServer.register_stream_as_sample(sounds[n])
	for i in 10:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	for i in 2:                                        # два слоя музыки идут в такт, второй подмешивается в накале
		var v := AudioStreamPlayer.new()
		if WeightView.PC:                                 # на компьютере бой играет Iron Pendulum: гитара и слой барабанов
			v.stream = _tune("iron_%d" % (i + 1))
			v.volume_db = -60
			add_child(v)
			music.append(v)
			continue
		v.stream = _wav("music_%d" % (i + 1))
		v.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		v.stream.loop_end = v.stream.data.size() / 2
		v.volume_db = -60
		if AudioServer.has_method("register_stream_as_sample"): AudioServer.register_stream_as_sample(v.stream)
		add_child(v)
		music.append(v)
	if WeightView.PC:
		score.volume_db = -60
		add_child(score)
	var audio_ms := Time.get_ticks_msec()
	hud.desk = WeightView.PC # мышь по умолчанию даже на ПК с сенсорным экраном
	hud.atlas = view.atlas
	hud.view = view
	if WeightView.PC: hud.easel = WeightDesk.new(hud)
	if not OS.has_feature("web"):
		get_tree().create_timer(1.0).timeout.connect(UPDATE.fine)
		var miss: Dictionary = RENEW.missed()
		if not miss.is_empty():                          # при запуске не дождались: спросим ещё раз, уже не задерживая
			if int(miss.build) > int(WeightMenu.VERSION):
				hud.menu.newer = miss.build
				hud.menu.newer_why = miss.why
			UPDATE.ask(self, int(WeightMenu.VERSION), _fresh)
	hud.pause.connect(_pause)
	hud.other.connect(_swap_trick)
	hud.jig.connect(_jig)
	hud.menu.go.connect(_go)
	hud.menu.preferences_changed.connect(_preferences_changed)
	_preferences_changed("startup")
	hud.menu.ladder = ladder
	hud.menu.bell = func(n: String, loud := -8.0, pitch := 1.0) -> void: _sound(n, loud, pitch, true)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() == 2 else "1"
	if opt.has("once"):
		opt["auto"]="1"
		opt["fake"]="{}"
		hud.menu.sfx_on=false
		hud.menu.music_on=false
	if opt.has("seed"): seed(int(opt.seed))
	if opt.has("say"): print("ИГРАЕТ ВЕРСИЯ ", WeightMenu.VERSION, " через ", Time.get_ticks_msec(), " мс, ", "экран компьютера" if hud.easel != null else "экран телефона")      # проверка сборок и обновлений
	if opt.has("fake"):                                # проверка: готовая запись вместо своей
		ladder.keep = false
		ladder.unpack(opt.fake.replace("'", "\""))
	else:
		ladder.restore()
	hud.clean = opt.has("clean")
	view.clean = hud.clean
	if opt.has("near"):
		var q: PackedStringArray = opt.near.split(",")
		view.lens = Rect2(float(q[0]), float(q[1]), float(q[2]), float(q[3]))
	get_window().size_changed.connect(_layout)
	if WeightView.PC and not OS.has_feature("web") and AudioServer.get_bus_effect_count(0) == 0:      # несколько сильных ударов разом не хрипят
		var guard := AudioEffectHardLimiter.new()
		guard.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, guard)
	if OS.has_feature("web"):                          # свернул браузер или ответил на звонок: бой ждёт на паузе
		nap = JavaScriptBridge.create_callback(func(_a): _pause())
		JavaScriptBridge.get_interface("window").nap = nap
	hud.menu.master = opt.has("master") or OS.has_feature("creator")      # creator - сборка для автора: своё приложение на телефоне
	if opt.has("master"): _go("lab")
	for k in opt:                                      # проверка: --lab_arena=4 --lab_forge=2 --lab_god=1
		if k.begins_with("lab_"): hud.menu.lab[k.trim_prefix("lab_")] = int(opt[k])
	start(int(opt.get("mode", "-1")))
	WeightWarm.over(self, ([view.atlas, view.seal] as Array[Texture2D]) + WeightView.prepare(ladder.arena) + WeightPoster.stock(ladder.hero, ladder.ball))
	_layout()
	if opt.has("profile_start"): print("STARTUP_MS ",JSON.stringify({"art":art_ms-start_ms,"audio":audio_ms-art_ms,"rest":Time.get_ticks_msec()-audio_ms,"ready":Time.get_ticks_msec(),"lobby_without_sim":sim==null}))

## Apply only this game's preferences; never alter system volume or display.
func _preferences_changed(key:String) -> void:
	var menu:=hud.menu
	if key in ["startup","camera_close"]:view.close_camera=menu.camera_close
	if key in ["startup","calm"]:
		view.motion_scale=0.32 if menu.calm else 1.0
		view.reduce_flashes=menu.calm and WeightView.PC
	if WeightView.PC and key in ["music_on","music_level"] and mode >= 0 and sim != null and music.size() == 2:
		# Pause freezes simulation/mix. A setting must still take effect now.
		if not menu.music_on:
			for track in music:
				track.volume_db = -80.0
				track.stop()
			tune = -60.0
		else:
			if not music[0].playing or not music[1].playing:
				for track in music: track.stop()
				for track in music: track.play()
			tune = BASE + linear_to_db(maxf(0.001,float(menu.music_level)/100.0))
			_music_gain(true,tune-BASE)
	if not OS.has_feature("pc") or DisplayServer.get_name()=="headless":return
	if key in ["startup","fps_limit"]:Engine.max_fps=menu.fps_limit
	if key=="fullscreen" or key=="startup" and menu.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if menu.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func _tune(n: String) -> AudioStream:
	var path := "res://assets/weight/tune/%s.ogg" % n
	var t: AudioStreamOggVorbis = load(path) if ResourceLoader.exists(path) else AudioStreamOggVorbis.load_from_file(path)      # в браузере файлы лежат как есть
	t.loop = true
	return t

## Какая тема нужна сейчас. Пусто - общий бой, его ведут два слоя.
func _air() -> String:
	if mode < 0 or sim == null or sim.over and hud.menu.visible: return "menu"
	if sim.descent != null: return "final" if sim.descent.boss >= 0 else "forge"
	if mode == 4: return "arena"
	return "" if hud.duo.is_empty() else "final"

## Одна тема гаснет, и только потом вступает другая. Под паузой тише, под сильным ударом проседает, как и слои.
func _score(dt: float) -> void:
	if not WeightView.PC or quitting: return
	var menu := hud.menu
	var want := _air() if menu.music_on and menu.music_level > 0 else ""
	if want != air:
		score.volume_db = move_toward(score.volume_db, -60.0, 70.0 * dt)
		if air != "" and score.volume_db > -45.0: return
		air = want
		score.stop()
		if air == "": return
		score.stream = _tune(air)
		score.volume_db = -45.0
		score.play()
	if air == "": return
	var loud: float = (-18.0 if air == "menu" else -12.0) - (7.0 if paused else 0.0) - 12.0 * minf(1.0, duck * 1.4) + linear_to_db(maxf(0.001, float(menu.music_level) / 100.0))
	score.volume_db = move_toward(score.volume_db, loud, 60.0 * dt)

func _wav(n: String) -> AudioStreamWAV:
	var path := "res://assets/weight/%s.wav" % n
	return load(path) if ResourceLoader.exists(path) else AudioStreamWAV.load_from_file(path)

func _layout() -> void:
	var w := get_window()
	hud.turn.visible = w.size.y > w.size.x and not hud.desk and DisplayServer.is_touchscreen_available()      # на компьютере высокое окно не помеха
	if hud.turn.visible: hud.reset()
	await get_tree().process_frame
	var s := get_viewport_rect().size
	var top := 0.0
	if not hud.clean and hud.easel == null and s.x - s.y * 15.6 / 9.6 < 340: top = 56.0
	view.box = Rect2(0, top, s.x, s.y - top)
	hud.side = (s.x - view.box.size.y * 15.6 / 9.6) / 2
	hud.nook = 30.0 if opt.has("notch") or OS.has_feature("mobile") and not OS.has_feature("web") and DisplayServer.get_display_safe_area().position.x > 0 else 0.0

const FIGHTS := ["fight", "play_free", "play_edge", "duel", "descent", "drill", "first_drill", "precision_drill", "drill_edge", "play_lab"]
var held := false                     # бой ждёт, пока браузер докачает бойцов
func _late(what: String) -> void:
	if held: return
	held = true
	JavaScriptBridge.eval("window.cwWait && window.cwWait()", true)
	while int(JavaScriptBridge.eval("window.cwLeft|0", true)) > 0: await get_tree().create_timer(0.2).timeout
	held = false
	_go(what)

func _go(what: String) -> void:
	if OS.has_feature("web") and (what in FIGHTS or what.begins_with("try_")) and int(JavaScriptBridge.eval("window.cwLeft|0", true)) > 0:
		_late(what)
		return
	if what.begins_with("try_"):
		for l: Dictionary in WeightLessons.all():
			if l.id == what.trim_prefix("try_"): practice = WeightPractice.new(l, ladder.arena)
		precision_drill = false
		start(0)
		return
	match what:
		"replay": _open_replay()
		"fight": start(1)
		"play_free": start(2)
		"play_edge": start(2, true)
		"duel": _new_duel()
		"lan_host", "lan_join": _lan(what == "lan_host")
		"lan_go": if link != null and link.state == WeightLink.READY and link.host: link.call_out(randi() % WeightLadder.ARENAS.size(), randi() % 50)
		"lan_off": _lan_off()
		"descent": _descend()
		"drill":
			practice = null
			precision_drill = false
			start(0)
		"first_drill":
			practice = null
			precision_drill = false
			start(0)
			brief = true
		"precision_drill":
			practice = null
			precision_drill = true
			start(0)
		"drill_edge":
			practice = null
			precision_drill = false
			start(0, true)
		"home": start(-1)
		"lab":
			if own == null:                                  # вход: дальше всё происходит с подменной лестницей
				own = ladder
				ladder = WeightLadder.lab(own)
				hud.menu.ladder = ladder
				hud.menu.lab.league = WeightLadder.league(own.rank)
				hud.menu.lab.full = int(own.full)
				ladder.jump(hud.menu.lab.league)
			if mode >= 0: start(-1)
			hud.menu.open("lab")
		"lab_full":                                          # единственное, что мастерская меняет в настоящей записи
			if own != null:
				own.unlock(hud.menu.lab.full == 1)
				hud.menu.lab.full = int(own.full)
		"lab_out":
			ladder = own
			own = null
			hud.menu.ladder = ladder
			start(-1)
		"play_lab": start(3)
		"resume": _resume()
		"exit_confirm": _quit_cleanly()
		"renew":                                             # закрыться и открыться: новую версию ставит первый экран
			RENEW.again()
			OS.set_restart_on_exit(true, OS.get_cmdline_args())
			_quit_cleanly()
		"retry_practice":
			if mode==0 and paused:
				if practice != null: practice.got = 0
				start(0,knock)
		"to_school", "next_school":                          # из пробы назад к урокам, на тот же или на следующий
			var all := WeightLessons.all()
			for n in all.size():
				if practice != null and all[n].id == practice.lesson.id: hud.menu.topic = mini(n + int(what == "next_school"), all.size() - 1)
			start(-1)
			hud.menu.open("school")
		"quit":
			paused = false
			hud.menu.close()
			if mode == 1:                                   # сдался: место как у выбитого сейчас
				_finish(maxi(2, sim.players.filter(func(q): return q.alive).size()))
			elif mode == 3: _go("lab")
			elif mode == 4 and link != null:
				_lan_off()
				_lan_back()
			elif mode == 4:                                 # сдался в дуэли: раунд и вся дуэль за соперником
				duel_score.y = 2
				_duel_over()
				duel_round = 0
			elif mode == 5: _room_end(false)
			else: start(-1)

## Приложение на телефоне: звонок, шторка или другой экран - бой ждёт на паузе. В браузере то же делает страница.
func _fresh(n: int) -> void:
	hud.menu.newer = n
	hud.menu.queue_redraw()

const UPDATE := preload("res://weight/update.gd")
const RENEW := preload("res://weight/renew.gd")
var asked := 0                   # когда последний раз спрашивали о новой версии
func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and OS.has_feature("pc") and is_node_ready():
		_quit_cleanly()
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and not OS.has_feature("web") and is_node_ready(): _pause()
	if what == (NOTIFICATION_APPLICATION_RESUMED if OS.has_feature("mobile") else NOTIFICATION_APPLICATION_FOCUS_IN) and not OS.has_feature("web") and is_node_ready() and Time.get_ticks_msec() - asked > 600000:
		asked = Time.get_ticks_msec()
		UPDATE.ask(self, int(WeightMenu.VERSION), _fresh)

func _pause() -> void:
	if paused or not hud.active: return
	paused = true
	_sound("ui_pause", -8, 1.0, true)
	# hud.reset() sends CANCEL on the next tick; preserving this in the command
	# stream keeps the deterministic match tape exact, even across pause/resume.
	hud.reset()
	hud.menu.mode = mode
	hud.menu.practice = practice
	hud.menu.open("pause")

func _resume() -> void:
	paused = false
	_sound("ui_resume", -8, 1.0, true)
	hud.menu.close()
	hud.reset()
	wait = 20

## Дуэль: чистый бой без улучшений до двух побед. Кто, где и насколько силён, решает лига дуэлей.
## Кампания: спуск начинается с первого зала, здоровье несёшь с собой, погиб - сначала.
var delve_room := 0
var delve_hp := 5
var delve_sum := {}
func _descend() -> void:
	delve_room = clampi(int(opt.get("room", "1")) - 1, 0, Descent.ROOMS.size() - 1)
	delve_hp = 5
	delve_sum = {"throws": 0, "hits": 0, "kills": 0, "dodges": 0, "time": 0}
	start(5)

func _room_end(passed: bool) -> void:
	var p := sim.players[ME]
	delve_sum.throws += p.throws
	delve_sum.hits += p.hits
	delve_sum.kills += p.kills
	delve_sum.dodges += p.dodges
	delve_sum.time += sim.tick / Weight.TPS
	if passed and delve_room + 1 < Descent.ROOMS.size():
		delve_room += 1
		delve_hp = mini(5, p.hp + Descent.HEAL) if delve_room < Descent.ROOMS.size() - 1 else 5      # к хозяину все выходят целыми
		start(5)
		return
	var menu := hud.menu
	hud.active = false
	hud.tip = ""
	hud.hint = ""
	_watch(0)
	menu.mode = 5
	menu.match_stats = delve_sum.duplicate()
	menu.delve = ladder.delve(delve_room + int(passed))
	menu.head = "Победа!" if passed else Descent.ROOMS[delve_room].name
	_sound("win" if passed else "lose", -8, 1.0, true)
	menu.open("result")
	if opt.has("once"): _quit_cleanly()

## Дуэль с другом: встреча по сети, сам бой тот же, что в лиге, но в записи лиг не идёт.
func _lan(as_host: bool) -> void:
	_lan_off()
	link = WeightLink.new()
	lan_done = 0
	link.version = int(WeightMenu.VERSION)
	link.address = hud.menu.lan_address
	link.mine = {"hero": ladder.hero, "ball": ladder.ball, "trick": ladder.trick if ladder.has_trick(ladder.trick) else -1, "spare": ladder.second()}
	link.open(as_host)
	hud.menu.link = link

func _lan_off() -> void:
	if link != null: link.close()
	link = null
	hud.menu.link = null

## Дуэль кончилась или сорвалась: назад на лист встречи, связь, если жива, остаётся.
func _lan_back() -> void:
	paused = false
	duel_round = 0
	if link != null: link.end()
	start(-1)
	hud.menu.open("lan")

## Связь проверяется каждый тик, на любом экране. Истина: этот тик занят, дальше не идти.
func _lan_tick() -> bool:
	link.halted = paused
	link.poll()
	if link.playing > 0:
		if link.state == WeightLink.READY: return false
		_lan_back()
		return true
	if hud.menu.screen != "lan":                       # ушёл с листа встречи: друг сразу это видит
		_lan_off()
		return false
	if Engine.get_physics_frames() % 10 == 0: hud.menu.queue_redraw()
	if link.state != WeightLink.READY or link.bout == lan_done: return false
	lan_done = link.bout
	link.begin()
	hud.menu.lan_last = ""
	duel_score = Vector2i.ZERO
	duel_round = 1
	duel_stats = {"throws":0,"hits":0,"catches":0,"precise":0,"dodges":0,"kills":0,"tries":0}
	duel_last = ""
	hud.menu.close()
	start(4)
	return true

var lan_done := 0                     # последняя начатая дуэль этой встречи
var lan_still := 0                    # тиков стоим без ходов друга

var ahead: WeightAhead                # бой по сети: догадки и поправки

func _lan_hand() -> Array: return bots[ME].think(sim) if opt.has("auto") else _human() if hud.active else [0, 0, 0, -1, 0, 0, 0, 0, 0]

func _lan_step() -> bool:
	if ahead == null or ahead.sim != sim:
		ahead = WeightAhead.new(link, sim, ME)
		view.slip = ahead.slip
	var went := ahead.tick(_lan_hand)
	Engine.time_scale = ahead.pace()
	if went:
		if lan_still > 20: hud.hint = ""
		lan_still = 0
		return true
	lan_still += 1
	if lan_still > 20: hud.hint = "Друг поставил паузу" if link.their_halt else "Ждём друга: связь прерывается"
	view.prev = view.cur
	return false

## Бой кончился на самом деле, а не по догадке.
func _done() -> bool: return sim.over and (mode != 4 or link == null or ahead == null or ahead.sure())

func _new_duel() -> void:
	duel_score = Vector2i.ZERO
	duel_round = 1
	duel_stats = {"throws":0,"hits":0,"catches":0,"precise":0,"dodges":0,"kills":0,"tries":0}
	duel_last = ""
	duel_rival = ladder.duels.rival
	start(4)

func _duel_end() -> void:
	# Счёт раунда определяется симуляцией, не анимацией смерти.
	var p := sim.players[ME]
	duel_stats.throws += p.throws
	duel_stats.hits += p.hits
	duel_stats.catches += p.perfects
	duel_stats.precise += p.precisions
	duel_stats.dodges += p.dodges
	duel_stats.kills += p.kills
	duel_stats.tries += p.tries
	if sim.winner == ME: duel_score.x += 1
	elif sim.winner == 1 - ME: duel_score.y += 1
	duel_last = "ВЫИГРАН РАУНД" if sim.winner == ME else ("РАУНД ЗА СОПЕРНИКОМ" if sim.winner == 1 - ME else "РАУНД ВНИЧЬЮ")
	if maxi(duel_score.x, duel_score.y) < 2 and duel_round < 3:
		duel_round += 1
		start(4)
		return
	_duel_over()

## Дуэль сыграна или сдана: лига дуэлей получает счёт.
func _duel_over() -> void:
	if link != null:
		hud.menu.lan_last = "%s %d:%d" % ["Победа" if duel_score.x > duel_score.y else "Поражение" if duel_score.x < duel_score.y else "Ничья", duel_score.x, duel_score.y]
		_sound("win" if duel_score.x > duel_score.y else "lose", -6, 1.0, true)
		if opt.has("lan"): print("LAN %s шагов %d след %s" % [hud.menu.lan_last, link.step, link._marks])
		_lan_back()
		return
	var menu := hud.menu
	hud.active = false
	hud.tip = ""
	hud.hint = ""
	_watch(0)
	menu.mode = 4
	menu.edge = false
	menu.won = {}
	menu.replay_ready = false
	var won := duel_score.x > duel_score.y
	menu.duel_won = ladder.duels.result(duel_score.x, duel_score.y)
	menu.duel_won["chest"] = menu.duel_won.fresh
	if menu.duel_won.fresh: ladder.grant()      # сундук и за взятый щит
	ladder.save()
	menu.head = "Победа" if won else "Поражение" if duel_score.x < duel_score.y else "Ничья"
	menu.match_stats = duel_stats.duplicate(true)
	menu.match_stats["round_wins"] = duel_score.x
	menu.match_stats["round_losses"] = duel_score.y
	menu.lines = ["Совет: после тяжёлого броска враг открыт. Бей в этот миг." if duel_stats.precise == 0 else "Совет: поймал чужое ядро, сразу бросай его обратно."]
	_sound("win" if won else "lose", -6, 1.0, true)
	menu.open("result")
	if opt.has("once"):
		_quit_cleanly()
	duel_round = 0

func start(m: int, edge := false) -> void:
	lied = -999
	brief = false
	recording = null
	last_replay = null
	hud.menu.replay_ready = false
	hud.menu.match_stats = {}
	if m == 4 and duel_round == 0:
		_new_duel()
		return
	mode = m
	ahead = null
	view.slip = []
	Engine.time_scale = 1.0
	ME = 1 if m == 4 and link != null and not link.host else 0
	hud.me = ME
	view.me = ME
	if m != 0:
		precision_drill = false
		practice = null
	knock = m != 4 and (edge or opt.has("ring") or m == 3 and hud.menu.lab.ring == 1)
	paused = false
	var menu := hud.menu
	var live := m >= 0 or hud.clean
	view.visible = live
	view.tactical = hud.desk
	view.set_process(live)
	hud.pad.visible = live
	view.motion_scale = 0.32 if menu.calm else 1.0
	view.reduce_flashes=menu.calm and WeightView.PC
	if live and m>=0 and hud.desk: view.close_camera=menu.camera_close
	if not live:
		for track in music: track.stop()
		hud.active=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		hud.hint="";hud.tip=""
		hud.sim=null
		hud.reset()
		bots.clear()
		view.end_match()
		sim=null
		wait=0
		after=0
		_watch(0)
		if opt.get("screen") == "result":
			menu.mode=1
			menu.head="Победа!"
			menu.won=ladder.result(1,[2,1])
		menu.open(opt.get("screen","home"))
		return
	var eight: bool = not knock and (m == 1 or m == 2 or m == 3 and menu.lab.ring == 0 or opt.has("eight"))
	var rules := {"press": [900, 901, 902, 903], "limit": 900, "fill": 45, "walls": false, "iron": 30, "supply": [99999, 99999], "chest": 0, "duel": false} if m == 0 else {}
	if eight: rules["big"] = 2 if WeightView.PC and not opt.has("classic") else 1
	rules["seed"] = int(opt.seed) if opt.has("seed") else randi() % 1000000
	if opt.has("map"): rules["map"] = int(opt.map)
	if opt.has("arena"): rules["arena"] = int(opt.arena)
	elif m < 0: rules["arena"] = randi() % 2
	elif m == 0 and not knock and WeightView.PC: rules["arena"] = 1      # учиться на спокойном полу, а не среди лавы
	elif m == 1: rules["arena"] = ladder.arena
	elif m == 2:
		var open := range(WeightLadder.ARENAS.size()).filter(ladder.has_arena)
		rules["arena"] = menu.tour - 1 if menu.tour > 0 else open[turn % open.size()]
		if menu.tour == 0: turn += 1
	elif m == 3:
		rules["arena"] = menu.lab.arena
		if menu.lab.god: rules["god"] = ME
	if m == 4:
		rules["duel_mode"] = true
		if not opt.has("arena"): rules["arena"] = ladder.duels.arena
		if not opt.has("map"): rules["map"] = ladder.duels.fights      # все раунды одной дуэли на одной площадке
	if m == 0 and knock: rules = {"seed": rules.seed, "arena": 0, "crumble": [9000, 9001], "end": [9002, 9003], "melt": [9000, 10], "supply": [999999, 999999], "chest": 0, "duel": false, "limit": 9999, "items": false, "map": 0}
	if not knock and WeightView.PC and not opt.has("classic"):
		rules["desktop"] = true
		if m == 0: rules["god"] = ME # nonlethal practice: mistakes can be retried.
		elif eight and m in [1,2]: rules["spawn_shift"] = Weight.spawn_shift(int(rules.seed))
	if m == 4 and link != null: rules.merge({"seed": (link.deal.seed + duel_round * 7919) % 1000000, "arena": link.deal.arena, "map": link.deal.map}, true)
	if m == 5: rules = Descent.rules(delve_room, int(rules.seed)).merged({"carry": delve_hp})
	sim = practice.field() if practice != null else Ring.new(rules) if knock else Weight.new(rules)
	if m == 3: _outfit(sim.players[ME], menu.lab.forge)
	if m > 0 and int(rules.arena) == 4: frozen += 1
	felled.clear()
	rivals = ladder.next.duplicate() if m == 1 else [0, 1, 2]
	if m >= 2 or m < 0:
		rivals = range(WeightLadder.RIVALS.size())
		rivals.shuffle()
	if m == 4: rivals = [duel_rival]
	if m == 4 and link != null: rivals = [0]
	if m == 5: rivals = []
	bots.clear()
	while rivals.size() < sim.PLAYERS - 1: rivals.append(-1)      # в бою за очки трое из лестницы и четыре подмастерья
	rivals = rivals.slice(0, sim.PLAYERS - 1)
	view.cast = WeightLadder.cast(ladder.hero, rivals)
	view.balls = [ladder.ball] + view.cast.slice(1)
	hud.names = ["Ты"]
	if m == 4 and link != null:
		view.cast = [link.mine.hero, link.theirs.hero] if link.host else [link.theirs.hero, link.mine.hero]
		view.balls = [link.mine.ball, link.theirs.ball] if link.host else [link.theirs.ball, link.mine.ball]
		hud.names = ["Ты", "Друг"] if link.host else ["Друг", "Ты"]
	else: for n in rivals.size(): hud.names.append(WeightLadder.RIVALS[rivals[n]].name if rivals[n] >= 0 else WeightLadder.HANDS[n % 4])
	if m == 5:                                         # рисунки всех врагов зала сразу, и тех, кто выйдет позже: иначе бой дёргался на их выходе
		var pics: Array[Texture2D] = []
		for k: int in Descent.cast_(delve_room): for f in Heroes.sheets(Descent.KIND[k].look): pics.append(WeightView.sheet(f))
		WeightWarm.over(self, pics)
	if m == 5: for i in range(1, sim.PLAYERS): if sim.players[i].mob >= 0: hud.names[i] = Descent.KIND[sim.players[i].mob].name
	for i in sim.PLAYERS:
		var level: float = {-1: 0.6, 0: 0.3, 1: ladder.skill(), 2: [0.4, 0.7, 0.95][menu.power], 3: WeightLadder.RANKS[menu.lab.league * 3 + 1][1], 4: ladder.duels.skill(), 5: 0.9}[m]
		if i > 0 and rivals[i - 1] < 0: level *= 0.7      # подмастерье слабее, правила те же
		var b: WeightBot = RingBot.new(i, randi(), float(opt.get("skill", level))) if knock else WeightBot.new(i, randi(), float(opt.get("skill", level)))
		if i > 0 and rivals[i - 1] >= 0:
			for k: String in WeightLadder.RIVALS[rivals[i - 1]].style: b.set(k, WeightLadder.RIVALS[rivals[i - 1]].style[k])
			b._mood()
		b.calm = m == 0
		b.honest = m == 0
		bots.append(b)
	for t in int(opt.get("skip", "0")):
		sim.step(bots.map(func(b): return b.think(sim)))
	_arm(m)
	view.tactical = hud.desk
	view.clean = hud.clean or m < 0
	view.start(sim)
	if m in [1, 2] and not knock and sim.pc and not hud.clean and sim.tick == 0 and int(opt.get("lesson","0")) == 0:
		recording = WeightReplay.new(sim,hud.names,{"cast":view.cast,"balls":view.balls})
	view.clean = hud.clean or m < 0
	hud.sim = sim
	hud.novice = m == 0 or hud.menu.tips and ladder.fights < 4
	hud.keys = m == 0 or hud.menu.panel or ladder.fights < 3 or not sim.rules.block
	view.body = not hud.keys and hud.desk and not hud.clean and m > 0
	hud.duel_round = duel_round if m == 4 else 0
	hud.duel_score = duel_score if m == 4 else Vector2i.ZERO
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
	kept = 0
	streak = 0
	beaten = []
	strong = false
	told = 0
	beats.clear()
	slow = 0
	worst = 0.0
	nudge_t = 0
	heat_mix = 0.0
	for v in music:
		if m >= 0 and menu.music_on and not v.playing: v.play()
	lesson = (PC_LAST if sim.rules.block else LAST) if precision_drill else int(opt.get("lesson", "0"))
	view.coach = false
	_watch(m if m > 0 and hud.active else 0)
	if not knock and lesson >= HUNT and practice == null: sim.sweep()
	if m < 0:
		if opt.get("screen") == "result":                   # проверка: как выглядит итог
			menu.mode = 1
			menu.head = "Победа!"
			menu.won = ladder.result(1, [2, 1])
		if not hud.clean: menu.open(opt.get("screen", "home"))
		wait = 0
	else:
		menu.close()
		wait = 0 if opt.has("auto") else 40
		if practice != null:
			if practice.got == 0 and wait: hud.shout(practice.lesson.name, 1.1)
		elif wait and precision_drill:
			hud.shout("ТРЕНАЖЁР ПЕРЕХВАТА",1.1)
		elif wait and m == 4:
			_sound("round",-9,1.0,true)
			wait = 100
			hud.round_intro = "%s   %d:%d" % [duel_last,duel_score.x,duel_score.y] if duel_last != "" else "ПРОТИВ ДРУГА · ДО ДВУХ ПОБЕД" if link != null else ("БОЙ ЗА %s · ДО ДВУХ ПОБЕД" % WeightDuels.FOR[ladder.duels.shield()].to_upper() if ladder.duels.keeper() else "ПРОТИВ ТЕБЯ %s · ДО ДВУХ ПОБЕД" % WeightLadder.RIVALS[duel_rival].name.to_upper())
			hud.shout("РАУНД %d" % duel_round, 1.65)
		elif wait and m == 5:
			wait = 70
			if DisplayServer.get_name() != "headless" or opt.has("intro"):
				var tale := WeightTale.new()
				tale.game = self
				tale.room = delve_room
				tale.voice = WeightLore.voice(ladder, delve_room)
				tale.fresh = delve_room == 0 and ladder.sunk == 0 and not ladder.taught.has("tale0")
				hud.add_child(tale)
				wait = WeightTale.FIRST if tale.fresh else WeightTale.NEXT
				if not ladder.taught.has("tale%d" % delve_room):
					ladder.taught.append("tale%d" % delve_room)
					ladder.save()
			else: hud.shout(Descent.ROOMS[delve_room].name, 2.4, Descent.ROOMS[delve_room].say)
			_sound("round", -9, 1.0 if delve_room < 3 else 0.7, true)
		elif wait and m == 1 and sim.pc and (DisplayServer.get_name() != "headless" or opt.has("intro")):
			var poster := WeightIntro.new()
			poster.game = self
			poster.ladder = ladder
			poster.arena = int(sim.rules.arena)
			poster.cast = view.cast.slice(1)
			poster.names = hud.names.slice(1)
			hud.add_child(poster)
			wait = WeightIntro.LONG
			_sound("round", -9, 1.0, true)
		elif wait: hud.shout(WeightLadder.ARENAS[int(sim.rules.arena)] if m > 0 else "Разминка", 1.1)

## Измеритель кадров живёт на странице: игра только говорит ему, когда бой начался и кончился и что сейчас произошло.
func _watch(on: int) -> void:
	if hud.page != null and hud.page.cwFight != null: hud.page.cwFight(on, "%s, арена %d" % ["Выбей с арены" if knock else "главный бой", int(sim.rules.arena)] if sim!=null else "меню")

## Кто с какой способностью. Мой выбор - из профиля, у соперников по лиге: чем выше, тем чаще.
func _arm(m: int) -> void:
	if not sim.pc or m < 1: return
	var lab: Dictionary = hud.menu.lab
	var got := []
	got.resize(sim.PLAYERS)
	got.fill(-1)
	var more := got.duplicate()                        # вторая, на Q
	more[ME] = lab.spare - 1 if m == 3 else ladder.second()
	got[ME] = lab.trick - 1 if m == 3 else ladder.trick if ladder.has_trick(ladder.trick) else -1
	var many: int = {1: WeightLadder.FEATS[WeightLadder.league(ladder.rank)], 2: [0, 2, 4][hud.menu.power], 3: [0, WeightLadder.FEATS[lab.league], 99][lab.foes], 4: int(got[ME] >= 0), 5: 0}[m]      # дуэль честная: способность либо у обоих, либо ни у кого
	var who := range(1, sim.PLAYERS).filter(func(i: int) -> bool: return rivals[i - 1] >= 0 or m == 3 and lab.foes == 2)
	who.shuffle()
	for i: int in who.slice(0, many): got[i] = WeightLadder.RIVALS[rivals[i - 1]].feats.pick_random() if rivals[i - 1] >= 0 else randi() % Trick.NAMES.size()
	for i: int in who.slice(0, many):                  # у соперника вторая есть, только если она есть у тебя
		var kit: Array = WeightLadder.RIVALS[rivals[i - 1]].feats if rivals[i - 1] >= 0 else range(Trick.NAMES.size())
		kit = kit.filter(func(k: int) -> bool: return k != got[i])
		if kit.is_empty(): kit = range(Trick.NAMES.size()).filter(func(k: int) -> bool: return k != got[i])
		if more[ME] >= 0: more[i] = kit.pick_random()
	if m == 4 and link != null:
		got[ME] = link.mine.trick
		got[1 - ME] = link.theirs.trick
		more[ME] = link.mine.spare
		more[1 - ME] = link.theirs.spare
	elif opt.has("trick"): got[ME] = int(opt.trick)
	if opt.has("spare"): more[ME] = int(opt.spare)
	for i in sim.PLAYERS:
		if more[i] == got[i]: more[i] = -1
		if got[i] < 0:
			got[i] = more[i]
			more[i] = -1
	sim.rules.tricks = got
	sim.rules.spares = more
	if m == 3 and lab.rest == 0:                       # без перерыва: пробуй сколько хочешь
		sim.rules.trick_uses = 999
		sim.rules.trick_wait = 20
	for p in sim.players:
		p.trick = got[p.id]
		p.spare = more[p.id]
		p.uses = sim.rules.trick_uses if p.trick >= 0 else 0

## Танец: только вид. Друг по сети видит его, соперник-бот радуется своей победе.
func _jig(n: int) -> void:
	if mode < 0 or sim == null or paused or hud.menu.visible or n >= Dance.NAMES.size(): return
	if n < 0: n = ladder.jig
	if not ladder.has_dance(n):
		hud.pop("Танец «%s» в магазине" % Dance.NAMES[n])
		return
	if not view.dance(ME, n): return
	ladder.jig = n
	if link != null: link.jig(n)

## Такт под ногами у своего танца: тихие удары по дереву и железу.
var jig_beat := -1
func _jig_sound() -> void:
	if link != null and link.their_jig >= 0:
		view.dance(1 - ME, link.their_jig)
		link.their_jig = -1
	var now := -1
	for i: int in view.jigs: if now < 0 or i == ME: now = int((view.clock - view.jigs[i][1]) * Dance.BEAT * 2.0)
	if now != jig_beat and now >= 0: _sound("clank" if now % 4 == 2 else "wood", -17.0 if now % 2 == 0 else -25.0, 0.8 if now % 4 == 0 else 1.5)
	jig_beat = now

## Мастерская: сменить свою способность прямо в бою.
func _swap_trick(step: int) -> void:
	if mode != 3 or not sim.pc or paused: return
	var p := sim.players[ME]
	if p.armed > 0 or p.casting > 0 or p.mirror > 0: return
	p.trick = posmod(p.trick + 1 + step, Trick.NAMES.size() + 1) - 1
	while p.spare >= 0 and (p.trick < 0 or p.trick == p.spare): p.trick = posmod(p.trick + 1 + step, Trick.NAMES.size() + 1) - 1
	p.uses = sim.rules.trick_uses if p.trick >= 0 else 0
	p.trick_cd = 0
	hud.menu.lab["trick" if p.slot == 0 else "spare"] = p.trick + 1
	hud.pop(Trick.NAMES[p.trick] if p.trick >= 0 else "Без способности")
	_sound("press", -6, 1.2)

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
	var s := hud.joy_move() if hud.gamepad_mode else hud.stick
	var k := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO: s = k.normalized()
	var h := hud.hands()
	var pull: Vector2 = h[1]
	var a := -1
	if h[2]: a = Weight.CANCEL
	elif pull != Vector2.ZERO: a = Weight.angle(int(pull.x * 1000), int(pull.y * 1000))
	if h[0] and a == Weight.CANCEL: a = -1
	var p := sim.players[ME]
	if hud.easel != null and sim.pc and hud.easel.tried(h, p): _sound("press", -10, 0.5)
	if a >= 0 and p.core >= 0 and hud.menu.assist and not hud.desk: a = _magnet(p, a)
	if hud.desk and a == -1 and (sim.pc or h[3] or p.grab > 0):      # мышью боец всегда смотрит на курсор
		var to := hud.desktop_aim()
		if to.length() > 6.0: a = Weight.angle(int(to.x * 100), int(to.y * 100))
	if knock and h.size() > 5 and h[5] and p.fall > 0:             # повис: рывок идёт к плите, если стик не показывает на неё сам
		var way := (sim as Ring).shore(p)
		if s.normalized().dot(way) < 0.5: s = way
	leap_hold = 18 if h[4] else maxi(0, leap_hold - 1)      # нажал чуть раньше, чем вылетел за край: засчитать
	return [int(s.x * 100), int(s.y * 100), h[0], a, int(h[3]), int(h[4] or knock and p.fall > 0 and leap_hold > 0), int(h[5]), int(h[6]) if h.size() > 6 else 0, _reach()]

## Как далеко курсор от бойца, по 2000 на единицу: способности под курсор падают туда. 0 - до упора (геймпад).
func _reach() -> int:
	return clampi(int(view.gaze.length() * Weight.U / 2000.0), 1, 255) if view.gaze.is_finite() and not hud.gamepad_mode else 0

func _process(dt: float) -> void:
	_beat()
	_score(dt)
	if opt.has("shot"):                              # снимок: --shot=файл --at=секунда, нужен --fixed-fps
		var f := int(float(opt.at) * 60)
		RenderingServer.render_loop_enabled = Engine.get_process_frames() > f - 6
		if Engine.get_process_frames() == f:
			RenderingServer.frame_post_draw.connect(func():
				get_viewport().get_texture().get_image().save_png(opt.shot)
				print("ЧИСЛА вызовов %d, тик %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), sim.tick if sim != null else 0])
				get_tree().quit(), CONNECT_ONE_SHOT)
	if sim==null or view.cur.is_empty():return
	hud.spot = view.stand if view.stand != Vector2.ZERO else view.world.to_global(view.pos(ME))
	var to := hud.desktop_aim()
	view.gaze = to / maxf(1.0, view.zoom) if hud.desk and hud.active and sim.pc and to.length() > 6.0 else Vector2.INF
	hud.view_mid = view.box.get_center().y
	var own := sim.players[ME]
	view.magic.plan = Trick.peek(own, hud.slot, func() -> Dictionary: return Trick.plan(sim, own, own.way() if not view.gaze.is_finite() else Weight.angle(int(view.gaze.x * 1000), int(view.gaze.y * 1000)), _reach() * 2000 if _reach() > 0 else 100000)) if hud.eyeing and hud.active and own.alive and own.trick >= 0 and not sim.over else {}

func _physics_process(_dt: float) -> void:
	if link != null and _lan_tick(): return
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
	_jig_sound()
	if practice != null and _rehearse(): return
	if after > 0 and practice == null:
		after -= 1
		if after == 0: _finish(sim.players[ME].place)
		if sim == null: return
	if _done():
		view.prev = view.cur
		if sim.coast():                                # исход решён, но последний сбитый ещё летит
			if recording != null: recording.coast()
			view.sync()
			_react()
		return
	var inp := []
	if mode == 4 and link != null:
		if not _lan_step(): return
	else: for i in sim.PLAYERS:
		inp.append(_human() if i == ME and hud.active else sim.descent.foe(sim, i) if sim.descent != null and i != ME else practice.foe(sim) if practice != null else bots[i].think(sim))
	if mode != 4 or link == null: sim.step(inp)
	if recording != null: recording.capture(inp,sim.events,sim)
	if mode == 0 and sim is Ring:                      # в разминке жизни не кончаются
		for p in sim.players: p.hp = sim.rules.hp
	elif practice != null: practice.watch(sim)
	elif mode == 0:                                      # в разминке здоровье возвращается
		for p in sim.players:
			if p.hp < sim.rules.hp and p.safe == 1: p.hp = sim.rules.hp
			if p.id != ME and not p.alive and sim.tick - p.struck > 150: sim.rise(p.id)      # и выбитый соперник возвращается
	view.sync()
	_react()
	_teach()
	if mode == 3 and hud.menu.lab.god and sim.players[ME].safe == 1: sim.players[ME].hp = sim.rules.hp
	if _done() and after == 0 and not hud.menu.visible and practice == null:
		after = 70
		if sim.pc and sim.winner >= 0 and sim.descent == null and _cheer(sim.winner): after = 125      # победитель пляшет

func _cheer(who: int) -> bool:
	if who == ME:
		_jig(-1)
		return view.jigs.has(ME)
	if link != null: return true                      # его танец придёт сам
	return view.dance(who, randi() % Dance.NAMES.size())

## Проба: площадку собирают заново, когда на ней больше нечего делать, а отработанный приём ведёт к выбору, что дальше.
func _rehearse() -> bool:
	if after > 0:
		after -= 1
		if after == 0 and hud.active:
			paused = true
			hud.reset()
			hud.menu.mode = mode
			hud.menu.practice = practice
			hud.menu.open("pause")
			return true
	if sim.over and sim.coast():
		view.sync()
		_react()
		return true
	if not practice.stale: return false
	sim = practice.field()
	hud.sim = sim
	view.start(sim)
	return false

## Итог показывается сразу, как выбыл: место уже известно, остальные доигрывают за экраном.
func _finish(place: int) -> void:
	if brief:                                          # первый урок кончился: сразу к первому залу
		var learnt := ladder.drill
		start(-1)
		hud.menu.open("campaign" if learnt else "home")
		return
	if mode == 4 and not hud.clean:
		_duel_end()
		return
	if mode == 5 and not hud.clean:
		_room_end(sim.over and sim.winner == ME)
		return
	if mode < 0 or hud.clean:
		start(mode, knock)
		return
	var p := sim.players[ME]
	if place < 1: place = 2                             # время вышло поровну
	if recording != null:
		recording.finish(place)
		last_replay = recording if recording.valid() else null
		recording = null
	var menu := hud.menu
	menu.replay_ready = last_replay != null and last_replay.valid()
	hud.active = false
	_watch(0)
	hud.hint = ""
	hud.tip = ""
	menu.mode = mode
	menu.edge = knock
	menu.won = {}
	menu.match_stats = {"kills":p.kills,"hits":p.hits,"throws":p.throws,"dodges":p.dodges,"catches":p.perfects,"tries":p.tries,"precise":p.precisions,"crates":p.crates,"saves":p.saves,"fell":p.fell}
	menu.lines = [
		"Выбито: %d · Попадания: %d · Броски: %d" % [p.kills, p.hits, p.throws],
		"Уклонения: %d · Спасения: %d · Падения: %d" % [p.dodges, p.saves, p.fell]] if sim is Ring else [
		"Выбито: %d · Попадания: %d · Броски: %d" % [p.kills, p.hits, p.throws],
		"Уклонения: %d · Ящики: %d · Перехваты: %d / %d" % [p.dodges, p.crates, p.perfects, p.tries]]
	if hud.desk:
		var tip := "Совет: попал, сразу меняй место. Пока ядро возвращается, ты открыт."
		if p.tries >= 3 and p.perfects == 0:
			tip = "Совет: у щита три пластины, сильный удар сбивает сразу две. От него лучше рывок."
		elif p.throws >= 4 and p.hits == 0:
			tip = "Совет: целься туда, где враг будет, а не туда, где он стоит."
		elif p.dodges == 0 and place > 1:
			tip = "Совет: береги рывок для сильного удара."
		if sim.pc:
			menu.lines.append("Точных перехватов: %d" % p.precisions)
			if last_replay!=null and last_replay.valid():tip=last_replay.coaching(menu.match_stats,place)
		menu.lines.append(tip)
	if mode == 3 and hud.meter != "": menu.lines.append(hud.meter)
	menu.head = "Победа!" if place == 1 else "%d-е место" % place
	if mode == 1: menu.won = ladder.result(place, beaten, p.hits >= WeightLadder.FOUGHT or p.kills > 0, p.helps)
	_sound("win" if place == 1 else "lose", -8, 1.0, true)
	menu.open("result")
	if opt.has("once"):
		_quit_cleanly()

## A review has its own simulation and visual tree. Ranking and live physics
## remain exactly where they were before the player opened it.
func _open_replay() -> void:
	if last_replay == null or not last_replay.valid() or replay_viewer != null or hud.menu.screen != "result": return
	set_physics_process(false)
	set_process(false)
	view.hide()
	view.set_process(false)
	hud.hide()
	hud.set_process(false)
	hud.set_process_input(false)
	hud.menu.set_process_unhandled_key_input(false)
	hud.menu.set_process_unhandled_input(false)
	score.stream_paused = true
	for track in music: track.stream_paused = true
	replay_viewer = WeightReplayViewer.new()
	replay_viewer.tape = last_replay
	replay_viewer.sfx_enabled = hud.menu.sfx_on
	replay_viewer.sfx_level = hud.menu.sfx_level
	replay_viewer.reduce_flashes = hud.menu.calm
	replay_viewer.gamepad_help = hud.gamepad_mode
	replay_viewer.closed.connect(_close_replay)
	add_child(replay_viewer)

func _close_replay() -> void:
	replay_viewer = null
	score.stream_paused = false
	for track in music: track.stream_paused = false
	view.show()
	view.set_process(true)
	hud.show()
	hud.set_process(true)
	hud.set_process_input(true)
	hud.menu.set_process_unhandled_key_input(true)
	hud.menu.set_process_unhandled_input(true)
	hud.menu.queue_redraw()
	set_process(true)
	set_physics_process(true)

## Перековка: первое усиление, дошедшее до 3. На три применения.
const FORGE := [
	["Перековка: Таран", "Таран на 3 рывка: ломаешь собой ящики и бьёшь встречного. Поднятый щит его останавливает"],
	["Перековка: Взрыв", "Взрыв на 3 броска силой 2 и 3: ядро взрывается там, где остановилось. Круг виден в прицеле"],
	["Перековка: Рикошет", "Рикошет на 3 броска силой 2 и 3: ядро отскакивает от стен дважды. Бей из-за угла"]]

## Разминка: приёмы по порядку, следующий открывается, когда получился прошлый.
const HUNT := 3                  # ящики нужны только первым трём приёмам, дальше поле чистое
const DODGE := 6                 # с этого приёма соперник сам бросает в тебя
const LAST := 8                  # отбор
const PC_LAST := 8               # на компьютере шагов девять, последний - перехват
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

# PC prompts teach actual commands and deliberate risks, never mobile auto-aim.
const PC_LESSONS := [
	["Лёгкий удар","Щёлкни ЛКМ: ядро летит туда, где курсор."],
	["Разбей ящики","Сломай три деревянных ящика. Внутри усиления."],
	["Сильный удар","Зажми ЛКМ. Кольцо вокруг бойца замкнулось: отпускай. Разбей так кованый ящик."],
	["Смертельный удар","Держи ЛКМ ещё дольше: выросли все зубцы, отпускай. Убивает сразу, но промах держит тебя на цепи."],
	["К ядру","Брось ядро подальше и нажми E: цепь подтянет тебя к нему."],
	["Попади в соперника","Целься чуть впереди бегущего. Лёгкий удар снимает 1 деление из 5, сильный 2."],
	["Блок","Держи ПКМ и веди курсором на ядро: лёгкий удар отскочит. У щита три пластины: лёгкий удар сбивает одну, сильный две, смертельный все."],
	["Рывок","Сильный удар проходит сквозь блок, и тебя шатает. Красная дорожка показывает, куда он придёт: уходи вбок и жми Пробел."],
	["Перехват","Это трудно: курсор точно на ядро, ПКМ в самый последний миг. Чужое ядро останется у тебя."],
	["Главное ты умеешь","Нажми Esc и выходи в бой. Ещё приём на потом: брось ядро за спину врагу и снова нажми ЛКМ, оно ударит его на обратном пути."]
]
const PC_RING_LESSONS := [
	["Бросок","ЛКМ: зажми, наведи курсор, отпусти."],
	["Попадание","Брось ядро в противника. Стрелки показывают отбрасывание."],
	["Сильный удар","Заряди силу 2 и попади издалека."],
	["Рывок","Пробел: летящие ядра пройдут насквозь."],
	["Отбив","Брось ядро навстречу летящему в тебя."],
	["Возвращение","Брось ядро на плиту, рванись за край; нажми E."],
	["Выбей за край","Повреждённая броня не удерживает сильный удар."],
	["Перехват","Курсор на ядро, ПКМ прямо перед соприкосновением."],
	["Теперь ты знаешь всё","Нажми Esc и выходи на арену."]
]
func _pc_lesson(p:Weight.Player,edge:bool=false) -> void:
	if not hud.desk:return
	var rows:=PC_RING_LESSONS if edge else PC_LESSONS
	var total:=rows.size()-1
	var row:Array=rows[mini(lesson,total)]
	var progress:=""
	if lesson<total:
		var counts:=[p.throws,p.hits,int(strong),int(p.dash>0),p.rallies,p.saves,p.kills,p.perfects] if edge else [p.throws,p.crates,p.irons,int(p.top>=3),p.pulls,p.hits,p.guards,p.dodges,p.perfects]
		var goals:=[1,1,1,1,1,1,1,1] if edge else [1,3,1,1,1,1,1,1,1]
		progress="%d / %d"%[mini(int(counts[lesson]),int(goals[lesson])),int(goals[lesson])]
	if brief and not edge:
		var at := BRIEF.find(lesson)
		if at < 0: hud.set_lesson(BRIEF.size(), BRIEF.size(), "Главное ты умеешь", "Дальше кампания: первый зал откроет бои за очки.")
		else: hud.set_lesson(at, BRIEF.size(), row[0], row[1], progress)
		return
	hud.set_lesson(mini(lesson,total),total,row[0],row[1],progress)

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
	_pc_lesson(p,true)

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
	if practice != null:
		hud.set_lesson(practice.got, practice.need(), "%s   %d / %d" % [practice.lesson.name, practice.got, practice.need()], practice.say())
		if practice.word == "": return
		hud.shout(practice.word, 1.4 if practice.done() else 0.8)
		if practice.good: _sound("perfect", -6)
		practice.word = ""
		if not practice.done(): return
		ladder.learn(practice.lesson.id)
		after = 100
		return
	if precision_drill and mode == 0:
		# Пять точных перехватов с подсказкой, без изменения рейтинговых достижений.
		var count := p.precisions
		if not sim.pc: count = p.perfects
		hud.tip = "%d / 5" % mini(5,count)
		view.coach = count < 5
		var near := _near() if count < 5 else -1
		for i in range(1, sim.PLAYERS): bots[i].tutor = i == near
		hud.hint = "5 / 5 · Готово! Нажми Esc и переходи к бою." if count >= 5 else "Перехват %d/5. Наведи курсор на летящее ядро, нажми ПКМ прямо перед контактом." % count
		if count>=5 and seen==0:
			seen=1
			hud.shout("Пять точных!" if sim.pc else "Тренажёр пройден",1.4)
			_sound("perfect",-6)
		if hud.desk: hud.set_lesson(mini(5,count),5,"Точный перехват" if count<5 else "Тренажёр пройден","Курсор на ядро. Кольцо сжалось до двойного белого: жми ПКМ." if count<5 else "5 точных из %d попыток. Esc → заново или в меню."%maxi(5,p.tries),"%d / 5"%mini(5,count))
		return
	if mode == 3 and sim.pc and sim.tick == 40:        # мастерская: всё пробуется в одном бою
		nudge = "Клавиши F и Q: способности. Tab: следующая, Shift+Tab: предыдущая" if not hud.gamepad_mode else "X: способность. Крестовина вправо и влево: другая"
		nudge_t = 420
	elif p.trick >= 0 and sim.tick == 130 and mode in [1, 2, 4, 5]:      # своя способность: раз-другой напомнить, что она делает
		_nudge("mine%d" % p.trick, "Клавиша %s: %s. %s" % ["FQ"[p.slot], Trick.NAMES[p.trick].to_lower(), Trick.SAY[p.trick]])
	elif p.spare >= 0 and sim.tick == 560 and mode in [1, 2, 4, 5]:
		_nudge("mine%d" % p.spare, "Клавиша %s: %s. %s" % ["QF"[p.slot], Trick.NAMES[p.spare].to_lower(), Trick.SAY[p.spare]])
	if mode == 4 and nudge_t > 0:                      # в дуэли подсказка нужна только про способности
		nudge_t -= 1
		hud.hint = nudge
		return
	if mode == 5:
		hud.tip = "Зал %d из %d. %s" % [delve_room + 1, Descent.ROOMS.size(), "Бей открытого" if sim.descent.final_() else "Врагов: %d" % sim.descent.left(sim)]
		nudge_t = maxi(0, nudge_t - 1)
		if nudge_t > 0: hud.hint = nudge
		return
	if mode == 4:
		# Не закрываем сцену подсказками во время поединка.
		hud.tip = ""
		if sim.phase < sim.PRESS.size() - 1:
			var left: int = int(sim.rules.press[sim.phase]) * Weight.TPS - sim.tick
			if left > 0 and left <= 360: hud.tip = "Обвал: %d" % ((left+59)/60)
		if hud.menu.tips and sim.tick < 180 and duel_round == 1:
			hud.hint = "Тяжёлый бросок опаснее, но после него дольше приходишь в себя"
		return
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
		if sim.rules.arena == 3 and not moored and ladder.rank < 6 and sim.tick > 720 and sim.tick < 2100: hud.hint = "Ядро от канатной тумбы летит быстрее и дальше: бей из-за угла"
		if sim.rules.arena == 4 and frozen < 2 and ladder.rank < 12 and sim.tick > 720 and sim.tick < 1900: hud.hint = "По льду скользишь, а сбитый улетает вдвое дальше"
		if sim.PLAYERS > 4 and mode != 3 and not ladder.eight:      # первый бой на восьмерых
			if sim.tick == 40: _nudge("eight1", "Вас восемь, победит последний на ногах. Клик ЛКМ — лёгкий удар, зажал — сильный" if hud.desk else "Теперь вас восемь, и стен нет. Камера едет за тобой, последний на ногах побеждает")
			elif sim.tick == 420: _nudge("eight2", "Красная дорожка на полу: сейчас ударят сильно. Уйди вбок или рывком, Пробел" if hud.desk else "Загорелась кнопка? Жми её: «Бросок» собьёт летящее ядро, «Рывок» уведёт от сильного")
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
		if fresh: hud.hint = "Клик ЛКМ — лёгкий удар туда, где курсор. Зажми — сильный" if hud.desk else "Зажми БРОСОК, тяни палец туда, куда бить, и отпусти"
		elif sim.rules.gate > 0 and sim.tick < 720: hud.hint = "Стены с красным глазком заперты до 0:40. Пока ломай ящики и собирай усиления"
		elif not steamed and not sim.grates.is_empty() and sim.tick < 1500: hud.hint = ["Жерло покраснело? Сойди с него: сейчас ударит лава", "Решётка покраснела? Сойди с неё: сейчас ударит паром", "Решётка покраснела? Сойди с неё: сейчас ударит паром", "", "Решётка покраснела? Сойди с неё: сейчас выскочат ледяные иглы"][int(sim.rules.arena)]
		elif sim.tick > sim.rules.chest and sim.chest_hp > 0 and sim.tick < sim.rules.chest + 480: hud.hint = "Сундук в центре держит два сильных удара. Внутри три усиления, хватает их любой" if sim.rules.block else "Сундук держит силу 4. Внутри три усиления, хватает их любой"
		if sim.tick > 1500: steamed = true
		return
	if lesson == 2 and p.irons == 0:
		seen += 1
		if seen % (6 * Weight.TPS) == 0: _practice_iron(p)
	if sim.rules.block:
		_teach_pc(p)
		return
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
	if sim.pc and lesson == LAST:
		hud.hint = "ПКМ: направь курсор на летящее ядро и жми прямо перед контактом. Точный момент усиливает ответ."
	var near := _near() if lesson >= DODGE and lesson <= LAST else -1
	for i in range(1, 4): bots[i].tutor = i == near
	if not (sim.pc and lesson == LAST): hud.hint = LESSONS[lesson]
	_pc_lesson(p)

## Разминка на компьютере: девять приёмов. С седьмого соперник сам бросает в тебя, на восьмом сильно.
func _teach_pc(p: Weight.Player) -> void:
	if lesson == 7 and p.dash == int(sim.rules.dash) - 1: seen += 1
	var tough := lesson == PC_LAST and p.perfects == 0 and p.guards - kept >= 5      # поймать трудно: удержал щитом пять раз - разминка на этом не держит
	var done: bool = [p.throws >= 1, p.crates >= 3, p.top >= 2 and p.irons >= 1, p.top >= 3, p.pulls >= 1, p.hits >= 1, p.guards >= 1, p.dodges >= 1 or seen >= 5, p.perfects >= 1 or tough, false][mini(lesson, PC_LAST + 1)]
	if done:
		var was := lesson
		lesson += 1
		while brief and lesson <= PC_LAST and not lesson in BRIEF: lesson += 1
		seen = 0
		kept = p.guards
		if brief and lesson > PC_LAST: after = 110
		if lesson > PC_LAST and not (ladder.drill and ladder.dash):
			ladder.drill = true
			ladder.dash = true
			ladder.save()
		_sound("perfect", -6)
		hud.shout("Ловить трудно, это для мастеров. Блок держит и так" if tough else "Готово! Теперь кампания" if brief and lesson > PC_LAST else "Есть!", 2.0 if tough or brief and lesson > PC_LAST else 0.8)
		if was < HUNT and lesson >= HUNT: sim.sweep()
	view.coach = lesson == PC_LAST
	var near := _near() if lesson >= 6 and lesson <= PC_LAST else -1
	for i in range(1, 4):
		bots[i].tutor = i == near
		bots[i].heavy = lesson == 7
	_pc_lesson(p)

## Новый приём объясняется в тот миг, когда он случился, и только первые два раза.
const OMENS := {Happening.LAVA: ["Выплеск лавы", "Красные клетки сейчас зальёт на 10 секунд"], Happening.PIPE: ["Рвёт трубы", "Из красных клеток 8 секунд будет бить пар"], Happening.TRAIN: ["Поезд", "Уйди с путей: снимает 3 и ломает всё"],
	Happening.CRANE: ["Кран бросает груз", "На красные клетки упадут контейнеры"], Happening.ICE: ["Лёд трещит", "Красные клетки провалятся. Ядра над дырами летают"]}

## Большое слышно всем, но издалека тише.
const FOE := [
	"Рикошет: ядро отскочит от стен до трёх раз. Смотри на дорожку, а не на врага",
	"Гарпун летит прямо. Спасает рывок или блок лицом к врагу",
	"Тройной бросок: три лёгких ядра веером. Их держит блок",
	"Рокировка: попадёт, и вы поменяетесь местами. Не стой у края и ловушек",
	"Зеркало: сейчас не бросай, ядро вернётся в тебя. Погаснет, и враг секунду открыт",
	"Железная стена стоит 4 секунды, ядра от неё отскакивают. Обойди",
	"Импульс: кольцо оттолкнёт тебя и твоё ядро. Рывок проходит сквозь него",
	"Враг ставит капкан. Запомни место: там застрянешь на секунду",
	"Обманка: один из двух ненастоящий, у него нет ядра",
	"Связка: 4 секунды не разойтись. Дерись или тяни врага в ловушку",
	"Огненный шар: попадёт - загоришься и потеряешь ещё 1. Блок держит, огня не будет",
	"Разряд: сейчас по его цепи побежит ток. Отойди от цепи или пройди рывком, щит не спасёт",
	"Магнит три секунды тянет к себе. Уйди рывком и не бросай мимо него слабо",
	"Завеса: твоё ядро в ней повиснет. Обойди или дождись, пока погаснет",
	"Метка: враг может в любой миг вернуться туда, где она лежит",
	"Захват: сейчас побежит на тебя и понесёт к стене. Подними щит или уйди рывком",
	"Пинок: бьёт по любому ядру на полу, и по твоему тоже. Не оставляй его рядом с врагом",
	"Смола: в ней ходят медленно, а от огня она горит",
	"Лёд под ногами: от удара улетишь вдвое дальше",
	"Заряд на полу: хлопнет, когда враг захочет. Отойди или уйди рывком",
	"Два люка: ядро войдёт в один и вылетит из другого. Смотри на оба",
	"Пробойник летит сквозь ящики и колонны. Не прячься, подними щит"]

func _far(e: Dictionary, vol: float) -> float:
	var p := sim.players[ME]
	return vol - (clampf((Vector2(e.x - p.x, e.y - p.y).length() / Weight.U - 5.0) * 1.1, 0.0, 14.0) if p.alive else 7.0)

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
	var on := hud.menu.music_on and mode >= 0 and not (WeightView.PC and _air() != "") and (hud.active or opt.has("auto") or not sim.over)
	duck = maxf(0, duck - 0.022)
	var level_db:=linear_to_db(maxf(0.001,float(hud.menu.music_level)/100.0)) if WeightView.PC else 0.0
	tune = move_toward(tune, BASE + level_db if on else -60.0, 0.8)
	var pace := 1.0 if hud.duo.is_empty() or sim.over else 1.07      # финал: та же музыка, но торопится
	for track in music: track.pitch_scale = move_toward(track.pitch_scale, pace, 0.0006)
	if not hud.duo.is_empty() and hud.active and not sim.over:      # и пульс: чаще с каждой минутой и когда броня на исходе
		thump -= 1
		if thump <= 0:
			var low := sim.players[ME].hp <= 2 or sim.players[hud.duo[1]].hp <= 2
			thump = int(lerpf(64.0, 40.0, clampf((sim.tick - sim.duel) / 3600.0, 0.0, 1.0))) - (10 if low else 0)
			_sound("heart", -5 if low else -9)
	_music_gain(on,level_db)

func _music_gain(on:bool,level_db:float) -> void:
	music[0].volume_db = tune - 16.0 * minf(1.0, duck * 1.4)
	music[1].volume_db = linear_to_db(maxf(0.001, heat_mix)) + BASE + level_db - 16.0 * minf(1.0, duck * 1.4) if on else -60.0

## Let the audio mixer release playback before closing the OS process.
## This never awards an unfinished match or mutates the player's save.
func _quit_cleanly() -> void:
	if quitting:return
	quitting=true
	paused=true
	set_physics_process(false)
	set_process(false)
	hud.set_process_input(false)
	hud.menu.set_process_unhandled_input(false)
	hud.menu.set_process_unhandled_key_input(false)
	for track in music: track.stop()
	score.stop()
	for player in voices: player.stop()
	if replay_viewer!=null:
		replay_viewer.set_process(false)
		if replay_viewer.sound!=null:replay_viewer.sound.stop()
	await get_tree().create_timer(0.12,true,false,true).timeout
	get_tree().quit()

func _exit_tree() -> void:
	# Release active playback before the game scene is disposed.
	for track in music:
		if is_instance_valid(track): track.stop()
	if is_instance_valid(score): score.stop()
	if is_instance_valid(score) and not score.is_inside_tree(): score.free()
	for player in voices:
		if is_instance_valid(player): player.stop()

func _sound(n: String, vol := 0.0, pitch := 1.0, always := false) -> void:
	if quitting or not hud.menu.sfx_on: return
	if (mode < 0 or hud.menu.visible) and not always:
		return                                         # за меню бой идёт без звука
	var now := Engine.get_physics_frames()
	var was: Array = fx_last.get(n, [-99, -99.0])
	if now - int(was[0]) < 3 and vol <= float(was[1]) + 0.1: return
	fx_last[n] = [now, vol]
	var v := voices[voice]
	voice = (voice + 1) % voices.size()
	if FX_VARIANTS.has(n):
		var slot := int(fx_rotation.get(n, 0))
		fx_rotation[n] = (slot + 1) % int(FX_VARIANTS[n])
		if slot > 0: n += str(slot + 1)
	v.stream = sounds[n]
	v.volume_db = vol + QUIET + (0.0 if n == "press" else FX_GAIN) + (linear_to_db(maxf(0.001,float(hud.menu.sfx_level)/100.0)) if WeightView.PC else 0.0)
	v.pitch_scale = pitch
	v.play()

## Второй режим: удержаться можно и рывком, и отбивом; горит то, что сработает.
func _urge_ring(p: Weight.Player) -> int:
	if not p.alive or p.fall > 0 or p.dash > 0 or p.core >= 0: return 0
	var say := sim.answer(p)
	return 1 if say > 0 else 2 if say < 0 and sim.can_dash(p) else 0

func _deathblow(i: int) -> String:
	for e: Dictionary in sim.events:
		if e.e == "hit" and e.p == i and e.kill and e.get("power", 0) == 3 and e.how == "fly" and sim.rules.block: return "Наповал!"
		if e.e == "hit" and e.p == i and e.kill: return "Расплата!" if e.pay else {"back": "Ядром в спину!", "burst": "Взрывом!", "ram": "Протаранил!", "zap": "Разрядом!", "burn": "Сгорел!", "fall": "В провал!", "giant": "Под великана!", "event": ["В лаву!", "В пар!", "Под поезд!", "Под груз!", "Под лёд!"][int(sim.rules.arena)]}.get(e.how, "Выбит!")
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
	if mode == 4 and ladder.duels.taken >= 3: now = 0      # за стальной и золотой щит дерутся без подсветки ответа
	if now != hud.urge and now > 0:
		_sound("grab", -5, 1.7 if now == 1 else 1.25)
		_buzz(14)
	hud.urge = now
	if lv > was and lv > 1:                            # новая ступень раскрутки слышна и чувствуется в руке
		_sound("white" if lv == 3 else "windup", -7)
		_buzz(8 * lv)
	was = lv
	var puff := 99.0                                   # до ближайшей ударившей решётки: звук один на всех
	if hud.page != null and hud.menu.master and not sim.events.is_empty(): hud.page.cwMark = str(sim.events[-1].e)      # что было перед заминкой
	for e: Dictionary in sim.events:
		var mine: bool = e.get("p", -1) == ME or e.get("by", -1) == ME
		var v := 0.0 if mine else -16.0                 # чужое звучит заметно тише
		match e.e:
			"spin": if mine: _sound("grab", -9, 0.95)
			"throw":
				_sound("throw", v - 4, 0.8 + 0.16 * e.power)
				if e.get("counter",false) and e.p == ME: hud.pop("Контрудар!", Color("ffd9a0"))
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
			"chest": _sound("field_chest", -5)
			"crack": _sound("clank", v - 1, 0.7)
			"open":
				_sound("wood", v - 2, 0.75)
				_sound("pick", v - 4, 0.8)
			"duel" when not sim.rules.last.is_empty() and mode > 0:      # остались двое: своя часть боя
				hud.duo = sim.players.filter(func(q: Weight.Player) -> bool: return q.alive).map(func(q: Weight.Player) -> int: return q.id)
				hud.duo_t = 0.0
				thump = 90
				_sound("gong", -1)
				_buzz(60)
				if hud.active: hud.shout("Один на один", 2.6, "Против тебя %s" % hud.names[hud.duo[1]])
			"duel":
				_sound("white", -3, 0.8)
				if mode > 0 and hud.active: hud.shout("Дуэль!", 1.8)
			"ripe":
				if e.power == 3 and e.p != ME:              # чужой смертельный замах слышно издалека
					var near_ := sim.near(p, e.x, e.y, 90000)
					_sound("white", -6 if near_ else -16, 0.86)
					if near_: _nudge("fatal", "Зубчатое кольцо: этот удар снимет до четырёх делений. Попади первым, чтобы сбить замах, или уходи рывком")
			"plate":
				_sound("perfect", -9, 0.7)
				if hud.active and p.alive and p.hp < int(sim.rules.hp): _nudge("plate", "Загорелась ремонтная плита, одна на всю арену. Встань и постой: починит 2 деления")
			"bump":
				_sound("heavy", v - 7, 1.25)
				if e.q == ME: hud.pop("Сбили")
			"steam": puff = minf(puff, Vector2(e.x - p.x, e.y - p.y).length() / Weight.U)
			"lit": _sound("hiss", -10)
			"giant_soon":
				_sound("alarm", -4)
				if mode > 0 and hud.active: hud.shout("Железный великан", 2.6, "Падает в центр арены. Отойди от красного круга")
			"giant":
				_sound("quake", 1.0)
				_sound("creak", -9, 0.8)
				duck = 0.9
				_buzz(120)
			"giant_step": _sound("quake", _far(e, -13), 1.35)
			"giant_wind":
				_sound("creak", _far(e, -4), {Giant.FIST: 1.15, Giant.BALL: 0.95, Giant.STOMP: 0.78}[e.what])
				if p.alive and sim.near(p, e.x, e.y, 70000):
					if e.what == Giant.STOMP: _nudge("stomp", "Сейчас топнет: пойдёт кольцо. Прыгни сквозь него рывком или держи блок лицом к великану")
					elif e.what == Giant.FIST: _nudge("fist", "Красный круг: сюда ударит кулак. Уйди из круга, блок не спасёт")
			"giant_slam", "giant_stomp":
				_sound("quake", _far(e, 0), 1.0 if e.e == "giant_slam" else 0.86)
				if p.alive and sim.near(p, e.x, e.y, 90000): _nudge("open", "После удара он стоит открытый. Бей в топку на спине: урон вдвое")
			"giant_throw":
				_sound("throw", _far(e, 0), 0.6)
				_sound("clank", _far(e, -5), 0.5)
			"giant_ball": _sound("quake", _far(e, -3), 1.15)
			"giant_hit":
				_sound("clank", v - 1, 0.62 if e.weak else 0.8)
				if e.weak: _sound("blast", v - 7, 1.35)
				if e.p == ME:
					_buzz(25)
					hud.pop("В топку: -%d" % e.dmg if e.weak else "По броне: -%d" % e.dmg)
			"giant_rage":
				_sound("ruins", _far(e, -9), 1.5)
				_sound("creak", _far(e, -3), 0.7)
				if mode > 0 and hud.active: hud.pop("Великан в ярости")
			"giant_down":
				_sound("ruins", 1.0)
				_sound("blast", -5, 0.6)
				duck = 1.0
				_buzz(140)
				if mode > 0 and hud.active:
					hud.shout("Великан повержен", 2.2, "Его ядро твоё на 20 секунд" if e.p == ME else "Его ядро забирает %s" % hud.names[e.p] if e.p >= 0 else "")
					if e.p == ME: _nudge("titan", "Ядро великана больше и бьёт на 1 сильнее, но летит медленнее, и ты с ним ходишь медленнее")
			"giant_gone": if mode > 0 and hud.active: hud.pop("Великан остыл и ушёл")
			"titan_off":
				_sound("snap", v - 3, 0.6)
				if e.p == ME: hud.pop("Своё ядро снова на цепи")
			"omen":
				_sound("horn" if e.kind == Happening.TRAIN else "alarm", -3)
				if mode > 0 and hud.active: hud.shout(OMENS[e.kind][0], 2.4, OMENS[e.kind][1])
			"strike":
				var loud := _far(e, 0)
				match int(e.kind):
					Happening.LAVA: _sound("lava", loud)
					Happening.PIPE:
						_sound("blast", loud - 4.0, 1.2)
						_sound("steam", loud - 2.0, 0.8)
					Happening.TRAIN: _sound("train", loud + 1.0)
					Happening.CRANE:
						_sound("quake", loud)
						_sound("clank", loud - 4.0, 0.55)
					Happening.ICE: _sound("split", loud)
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
						_nudge("pierce", "Твой удар сильнее: он сбил чужое ядро и летит дальше" + (". Пластина ядра соберётся через %d секунды" % (int(sim.rules.rim) / 60) if sim.pc else ", но ослаб"))
					elif e.win >= 0:
						hud.pop("Пробили!")
						_nudge("pierced", "Чужой удар сильнее, такой не сбить. Уходи рывком")
					else:
						if e.get("soft", false): hud.pop("Ослабил!", WeightDesk.COLD)
						elif sim.pc or sim.cores[ME].born > sim.cores[e.q if e.p == ME else e.p].born: hud.pop("Отбил!")
						if sim.pc: _nudge("rim", "Сильное в сильное: оба ядра ослабли и летят дальше, закройся. Пластина над тобой погасла: %d секунды ядром не закрыться" % (int(sim.rules.rim) / 60))
			"ram_stop":                                # таран упёрся в щит
				_sound("shield", v, 0.8)
				_sound("smash", v - 2, 0.9)
				if e.p == ME:
					_buzz(40)
					hud.pop("Остановил таран!", WeightDesk.COLD)
				elif e.q == ME:
					_buzz(60)
					hud.pop("Упёрся в щит")
					_nudge("ram_stop", "Таран не проходит сквозь поднятый щит, и ты на миг открыт. Влетай сбоку или когда щит опущен")
			"ram_soft":                                # на последнем делении таран не добивает
				_sound("smash", v - 3, 1.1)
				if e.by == ME:
					hud.pop("Снёс с места!")
					_nudge("ram_soft", "Последнее деление таран не снимает, только сносит с места. Добей ядром")
				elif e.p == ME: hud.pop("Снесли с места")
			"help":                                    # ранил ты, добил другой
				if e.p == ME:
					hud.pop("Помог выбить")
					_sound("pick", -9, 1.3)
			"rim":                                     # пластина ядра собралась: снова можно ослабить встречный удар
				if e.p == ME: _sound("ready", -13, 1.25)
			"boom":
				_sound("blast", 0.0 if e.p == ME or e.q == ME else -5.0, 0.7)
				_sound("smash", -3.0, 0.8)
				duck = 0.8
				if e.p == ME or e.q == ME:
					_buzz(90)
					hud.shout("Взрыв!", 0.9)
					_nudge("boom", "Сильный удар встретил сильный: взрыв. Сносит ящики и раскидывает всех, но не ранит" if sim.rules.block else "Третья сила в третью: взрыв. Сносит ящики и раскидывает всех, но не ранит")
			"trick":                                   # применил способность: замах или заряд
				var own_: bool = int(e.kind) < FX_TRICKS.size()      # у первых двенадцати свой звук, остальные берут похожий
				_sound(FX_TRICKS[int(e.kind)] if own_ else {Trick.CARRY: "creak", Trick.KICK: "bash", Trick.MARK: "ready", Trick.CHARGE: "skill_snare", Trick.HATCH: "skill_snare", Trick.TAR: "yank"}.get(int(e.kind), "charge"), v - 5 if mine else _far(e, -9))
				if e.p == ME and e.get("sham", false): hud.pop("Обманываешь", Show.VOLT)
				elif e.p == ME and p.armed > 0: hud.pop("Бросай!", Show.VOLT)
				elif e.p != ME and p.alive and sim.near(p, e.x, e.y, 90000) : _nudge("foe%d" % e.kind, FOE[e.kind])
			"trick_go":
				match int(e.kind):
					Trick.PULSE: _sound("zap", v if mine else _far(e, -5))
					Trick.HOOK, Trick.LINK: _sound("throw", v - 3 if mine else _far(e, -9), 1.3)
					Trick.SNARE: _sound("clank", v - 8 if mine else _far(e, -16), 1.3)
					Trick.MAGNET, Trick.CHARGE: _sound("throw", v - 6 if mine else _far(e, -12), 0.9)
					Trick.TAR: _sound("lava", v - 3 if mine else _far(e, -10), 1.2)
					Trick.ICE: _sound("split", v - 3 if mine else _far(e, -9), 1.3)
					Trick.VEIL: _sound("wave", v - 2 if mine else _far(e, -9), 1.2)
					Trick.HATCH: _sound("clank", v - 3 if mine else _far(e, -10), 0.8)
			"sham":
				_sound("hiss", v - 9 if mine else _far(e, -16), 1.5)
			"recall":
				_sound("swap", v if mine else _far(e, -6), 1.15)
			"seized":
				_sound("heavy", v - 2 if mine else _far(e, -8), 0.85)
				if e.p == ME:
					_buzz(50)
					hud.pop("Схватили!")
					_nudge("seized", "Захват держит поднятый щит. И не стой спиной к стене")
				elif e.by == ME: hud.pop("Несёшь!", Show.VOLT)
			"kicked": _sound("throw", v if mine else _far(e, -5), 0.75)
			"hung":
				_sound("wave", v - 3 if mine or e.q == ME else _far(e, -10), 1.5)
				if e.q == ME: hud.pop("Ядро повисло")
				elif e.p == ME: hud.pop("Завеса держит!", Show.VOLT)
			"clap":
				_sound("blast", v - 2 if mine else _far(e, -5), 1.15)
				if e.p == ME and e.n > 1: hud.shout("Двоих!" if e.n == 2 else "Всех!", 0.9)
			"hop": _sound("swap", -4 if e.p == ME else _far(e, -11), 1.35 if e.p < 0 else 1.0)
			"faded": _sound("hiss", v - 12 if mine else _far(e, -18), 1.3)
			"flame":
				_sound("flame", v - 3 if mine else _far(e, -7), 0.75 if e.has("big") else 1.15)
				if e.p == ME and e.has("big"): hud.shout("Смола горит!", 0.9)
			"grapple":
				_sound("hook", v - 2 if mine else _far(e, -9), 1.1)
				if e.p == ME: hud.pop("Зацепился!", Show.VOLT)
			"pin":
				_sound("slam", v if mine or e.by == ME else _far(e, -6), 0.72)
				if e.by == ME and e.p != ME:
					hud.pop("Об стену! Добавь", Show.VOLT)
					_nudge("pin", "Впечатал врага в стену: почти секунду по нему проходит ещё один лёгкий удар")
				elif e.p == ME:
					_buzz(60)
					hud.pop("Об стену!")
			"trip":
				_sound("rattle", v if mine or e.by == ME else _far(e, -9), 1.2)
				if e.p == ME:
					hud.pop("Споткнулся о цепь")
					_nudge("trip", "Чужая натянутая цепь - подножка: рывком через неё не пройти")
				elif e.by == ME: hud.pop("Подножка!", Show.VOLT)
			"sled": _sound("yank", v - 2 if mine else _far(e, -9), 0.6)
			"trick_miss":
				_sound("snap", v - 3 if mine else _far(e, -12), 0.8)
				if e.p == ME: hud.pop("Мимо! Открыт")
			"trick_ready": if e.p == ME: _sound("ready", -5, 1.25)
			"trick_off":
				if e.p == ME:
					_sound("hiss", -8, 1.3)
					hud.pop("Заряд пропал")
			"slab":
				_sound("wall_up", v - 4)
			"slab_off": _sound("clank", -14, 0.75)
			"dart_off": _sound("clank", v - 5, 1.35)
			"caught":
				_sound("hook", v, 0.85)
				_sound("rattle", v - 2, 0.9)
				if mine: _buzz(45)
				if e.p == ME: hud.pop("На связке!" if e.kind == Trick.LINK else "Зацепили!")
				elif e.by == ME: hud.pop("Связал!" if e.kind == Trick.LINK else "Поймал!", Show.VOLT)
			"link_off": _sound("snap", -10, 0.9)
			"chip_off": _sound("bounce", -16, 1.2)
			"shoved":
				if e.p == ME:
					hud.pop("Отбросило")
					_buzz(40)
				elif e.by == ME and e.broke: hud.pop("Сбил замах!", Show.VOLT)
			"zap":
				if e.on: _sound("arc", v + 1 if mine else _far(e, -4))
			"jolt":
				_sound("zap", v - 1 if mine else _far(e, -7), 1.25)
				if e.by == ME and e.n > 1: hud.shout("Цепная!", 0.9)
			"ignite":
				_sound("flame", v + 1 if mine else _far(e, -5), 0.8)
				if e.p == ME: hud.pop("Горишь!")
				elif e.by == ME: hud.pop("Поджёг!", WeightView.hot(2))
			"snared":
				_sound("jaw", v)
				if mine: _buzz(50)
				if e.p == ME: hud.pop("Капкан!")
				elif e.by == ME: hud.pop("Попался!", Show.VOLT)
			"decoy_off":
				_sound("hiss", v - 7, 1.2)
				if e.by == ME and e.p != ME: hud.pop("Это обманка!")
				elif e.p == ME and e.by > 0: hud.pop("Купился! Он без ядра", Show.VOLT)
			"mirror":
				_sound("glass", v + 1)
				if mine: duck = 0.6
				if e.p == ME:
					hud.pop("Отразил!", Show.VOLT)
					_buzz(50)
				elif e.q == ME: hud.pop("Зеркало! Летит назад")
			"swap":
				_sound("swap", v)
				if e.p == ME: hud.pop("Рокировка!", Show.VOLT)
				elif e.q == ME: hud.pop("Поменяли местами")
			"grab": if mine: _sound("grab", -6, 1.5)
			"guard":                                   # блок удержал лёгкий удар
				_sound("shield", v - 1, randf_range(1.05, 1.2))
				_sound("clank", v - 6, 1.3)
				if e.p == ME:
					hud.pop("Блок!" if p.wear < 2 else "Защита трещит!", WeightDesk.COLD)
					_buzz(20)
				elif e.q == ME:
					hud.pop("Заблокировал")
					_nudge("blocked", "Лёгкий удар сбивает у щита одну пластину из трёх. Зажми ЛКМ: сильный пробьёт блок и собьёт две")
			"bash":
				_sound("bash", v - 1)
				if e.p == ME:
					_buzz(30)
					if e.hit.is_empty(): hud.pop("Мимо")
			"bashed":
				_sound("smash", v - 3, 1.35)
				if e.by == ME:
					hud.pop("Сбил замах!" if e.broke else "Толчок!")
					_nudge("bash", "Толчок сбивает чужой замах и пластину защиты. Врага шатает: сразу бей")
				elif e.p == ME:
					_buzz(50)
					hud.pop("Толкнули щитом")
					_nudge("bashed", "Щит поднят, а рядом враг? Нажми ЛКМ, не отпуская ПКМ: толкнёшь его первым")
			"feint":
				if e.p == ME:
					lied = sim.tick
					_sound("feint", -9)
					hud.pop("Обман")
			"idle":                                    # щит поднимали зря
				if e.p == ME: _nudge("idle", "Поднял щит, а удара не было: секунду ты открыт. Поднимай, когда ядро уже летит")
				elif sim.tick - lied < 80 and sim.near(p, sim.players[e.p].x, sim.players[e.p].y, 60000):
					lied = -999
					_sound("perfect", -8, 1.2)
					hud.pop("Купился! Бей")
					_nudge("lie", "Ложный замах сработал: соперник открыт на секунду. Сильный снимет 3, а твой замах сейчас быстрее")
			"unshield":
				_sound("unshield", v - 2)
				if e.p == ME:
					_buzz(80)
					hud.pop("Защита выбита!", WeightDesk.COLD)
					_nudge("unshield", "Щит выбит: у него три пластины, сильный удар сбивает сразу две. Четыре секунды без щита: уходи рывком")
				elif e.by == ME:
					hud.pop("Защита выбита! Бей")
					_nudge("unshield_foe", "Соперник открыт: его шатает, и четыре секунды он ничего не отобьёт. Самое время для сильного удара")
			"stir": _sound("stir", v - 5 if sim.near(p, e.x, e.y, 70000) else -30.0)      # под ногами щёлкнуло: сейчас ударит
			"mending": if e.p == ME: _sound("clank", -12, 1.5 + 0.1 * (p.mend / 30))
			"mended":
				_sound("mend", v - 3)
				if e.p == ME: hud.pop("Его вес твой: +%d" % int(e.n) if e.has("n") else "Починка: +%d" % int(sim.rules.mend[1]), WeightDesk.COLD)
			"dash":
				_sound("ram" if e.ram else "dash", v - 7)
				if e.p == ME: _buzz(10)
			"damp": _sound("wave", v - 8)
			"rested": if e.p == ME: _sound("ready", -6)
			"dodge":
				if e.p == ME:
					_sound("dodge", -5)
					hud.pop("Увернулся!")
			"doom": if hud.active: _sound("press", -15, 1.3)
			"sink": _sound("slam", -13, 0.7)
			"melt":
				_sound("melt", -6)
				if mode > 0 and hud.active: hud.shout("Броня плавится!", 1.4)
			"edge":
				if e.p == ME:
					_sound("edge", -4)
					_buzz(30)
			"save":
				_sound("save", v - 5)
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
			"clank":                                   # броня выдержала
				_sound("clank", _far(e, -3), 0.8)
				if e.by == ME and hud.active:
					hud.pop("Броня")
					_nudge("armor", "Пока он закрыт, броня держит всё. Обмани замахом, сбей его удар или дай промахнуться")
			"broke":
				_sound("smash", _far(e, 0), 0.9)
				if hud.active: hud.pop("Сбил замах! Бей")
			"boss_phase":
				_sound("quake", -1, 0.8)
				_buzz(60)
				if hud.active: hud.shout(["", "", "Расплав!", "Котельная рушится!"][e.n], 2.0, ["", "", "Красный круг на полу: сейчас туда выльется", "Копит смертельный. Сбей лёгким или уйди рывком"][e.n])
			"pour": _sound("creak", _far(e, -8), 1.2)
			"poured": _sound("hiss", _far(e, -7), 0.8)
			"rise" when mode == 5 and e.p != ME:
				_sound("slam", _far(e, -6), 1.2)
				hud.names[e.p] = Descent.KIND[sim.players[e.p].mob].name
			"rise": if e.p == ME: _sound("hook", -5, 1.2)
			"spent":
				if e.p == ME:
					hud.pop("Оружие кончилось" if knock else "Перековка кончилась")
					if not knock: _nudge("spent", "Собери ещё одно такое усиление, и перековка вернётся на три применения")
			"whiff":                                   # расплата: ядро застряло, цепь держит
				_sound("snap", v - 2, 0.65)
				if e.p == ME:
					_sound("clank", -6, 0.55)
					hud.pop("Промах! Не отдышался" if e.get("tired", false) else "Промах!")
					if e.get("tired", false):
						_sound("pant", -4)
						_nudge("tired", "Промах смертельным: несколько секунд копится только сильный удар")
					else: _nudge("whiff", "Промах. Сбрось цепь командой «К ядру»")
				elif sim.near(p, sim.players[e.p].x, sim.players[e.p].y, 60000) and hud.active:
					_nudge("prize", "Пока враг на цепи, твой удар сильнее на 1")
			"tire":                                    # отозвал смертельный: удара не вышло, усталость осталась
				if e.p == ME:
					_sound("pant", -4)
					hud.pop("Не отдышался")
					_nudge("recall", "Отозвал смертельный удар: ядро вернулось, но сил на новый пока нет")
			"burst": _sound("blast", v - 3, 1.25)
			"forge":
				_sound("forge", v - 2)
				if e.p == ME:
					_buzz(60)
					hud.pop(FORGE[e.kind][0])
					nudge = FORGE[e.kind][1]
					if sim.rules.block: nudge = nudge.replace("броска силой 2 и 3", "сильных удара")
					nudge_t = 130
			"perfect":
				_sound("precise" if e.get("precise",false) else "perfect", v)
				if e.p == ME:
					if sim.rules.block: hud.pop("Перехват! Бросай", WeightDesk.COLD)
					elif e.get("precise",false):
						hud.pop("Точный перехват!", Color("9be7ef"))
					else: hud.pop("Обычный перехват" if precision_drill and sim.pc else "Перехват!")
				elif e.q == ME: hud.pop("Твоё ядро отобрали")
				if e.p == ME or e.q == ME: _buzz(40)
			"cancel":
				if e.p == ME and e.get("reason","") == "dash": hud.pop("Разгон сброшен")
			"miss":
				if e.p == ME:                                # чему учиться: рано, поздно или боком
					_sound("miss", -8)
					hud.pop({"early": "Рано", "late": "Поздно", "side": "Боком: лицом к ядру", "none": "Мимо"}[e.why])
			"block":
				_sound("shield", v - 2)
				if e.p == ME: hud.pop("Щит спас")
			"hit":
				_sound("ruin" if e.kill else ("smash" if e.dmg >= 2 else "hit"), v, randf_range(0.94, 1.05))
				if sim.pc and not e.how in ["burn", "steam", "zap"]:      # под ударом низ: у сильного короткий, у смертельного долгий. У лёгкого его нет
					if e.kill or int(e.get("power", 1)) >= 3: _sound("blow3", v + 1.0, randf_range(0.95, 1.03))
					elif int(e.get("power", 1)) == 2 or e.dmg >= 2: _sound("blow2", v, randf_range(0.95, 1.05))
				if sim is Ring:
					_hit_ring(e)
					continue
				hud.struck(e.p, e.dmg)
				if e.p == ME and not e.kill and not sim.forges.is_empty() and p.hp * 2 <= int(sim.rules.hp): _nudge("mend", "Броня на исходе. Изредка загорается плита с крестом, одна на всю арену: успей на неё первым")
				if e.p == ME and e.how == "guard" and not e.kill:
					if e.power == 3: _nudge("saved", "Сквозь блок смертельный снял 2 и разбил щит. От следующего уходи рывком")
					else: _nudge("broken", "Сильный удар проходит сквозь блок и снимает 1. Увидел красную дорожку: уходи")
				if e.kill and hud.easel != null: hud.easel.fell(e.by, e.p, e.how)
				if mine:
					_buzz(35 * mini(e.dmg, 3))
					duck = 0.9 if e.kill else (0.5 if e.dmg >= 2 else 0.2)      # музыка на миг приседает, удар слышно целиком
				if e.by == ME and e.p != ME and not e.kill:
					hud.pop({"back": "В спину!", "blast": "Котлом!", "steam": "Загнал в пар!", "fall": "Столкнул!", "burst": "Взрывом: -%d" % e.dmg, "ram": "Протаранил!", "zap": "Разряд: -%d" % e.dmg, "burn": "Огонь: -%d" % e.dmg, "guard": "Щит разбит: -%d" % e.dmg if e.power == 3 else "Пробил блок: -%d" % e.dmg}.get(e.how, "По открытому: -%d" % e.dmg if e.pay or int(e.get("power", 0)) == 3 and e.dmg > 3 else ("Рикошет!" if e.bank > 0 else "Попал: -%d" % e.dmg)))
				elif e.p == ME and not e.kill: hud.pop("Огонь: -%d" % e.dmg if e.how == "burn" else "Разряд: -%d" % e.dmg if e.how == "zap" else ("Ловушка: -%d" % e.dmg if sim.rules.block else "Паром: -1") if e.how == "steam" else "Провалился: -%d" % e.dmg if e.how == "fall" else "Великан: -%d" % e.dmg if e.how == "giant" else "%s: -%d" % [["Лава", "Пар", "Поезд", "Груз", "Лёд"][int(sim.rules.arena)], e.dmg] if e.how == "event" else ("Блок пробит: -%d" % e.dmg) if e.how == "guard" else ("Расплата: -%d" % e.dmg if e.pay else "-%d" % e.dmg))
				if e.p == ME and e.how == "steam": _nudge("trap", "Это ударила ловушка. Полосатая рамка на полу: наступил, покраснела - сразу сходи")
			"slam": _sound("slam", (0.0 if e.p == ME else -8.0) - (0.0 if e.v > 1800 else 6.0), randf_range(0.9, 1.08))
			"wreck":
				_sound("out", -2 if e.p == ME or felled.has(e.p) else -8)
				if felled.has(e.p) and sim.players[ME].alive: hud.shout(felled[e.p], 1.3)
				felled.erase(e.p)
			"out" when sim is Ring:
				if hud.easel != null: hud.easel.fell(e.by, e.p, "fall" if e.by < 0 else "")
				if e.by == ME and e.p != ME: beaten.append(rivals[e.p - 1])
				if e.p == ME and hud.active:
					hud.active = false
					hud.shout("Ты выбит", 1.4)
					after = 80
				elif mode > 0 and mode != 5 and hud.active and e.by != ME: hud.pop("%s выбит" % hud.names[e.p])
			"out":
				if e.by == ME and e.p != ME:
					streak = streak + 1 if streak_t > 0 else 1
					streak_t = 60 * 12
					felled[e.p] = [_deathblow(e.p), "Двойной!", "Тройной!", "Четверной!", "Мясорубка!"][mini(streak, 5) - 1]      # крикнем, когда тело долетит
					beaten.append(rivals[e.p - 1])
				if e.p == ME and hud.active:
					hud.active = false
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
					hud.pop(["Ход +%d%%" % (int(sim.rules.run_up[up]) - 100), ("Замах быстрее на %d%%" if sim.rules.block else "Раскрутка +%d%%") % (int(sim.rules.heat_up[up]) - 100), "Цепь: дальше и быстрее", "Щит", "Починка"][e.kind])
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
