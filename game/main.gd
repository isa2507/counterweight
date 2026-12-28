extends Node3D
## Ход матча: ввод -> правила -> картинка и звук.

const NAMES := ["Ты", "Вольт", "Ампер", "Искра"]
const ME := 0
var view := View.new()
var hud := Hud.new()
var sim: Sim
var bots: Array[Bot] = []
var state := "menu"
var t := 0.0
var beat := 0
var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var shot := {}                 # отладочные снимки: --shot=путь --at=тик
var auto := false

func _ready() -> void:
	add_child(view)
	add_child(hud)
	for n in ["place", "boom", "push", "slam", "fall", "crumble", "count", "go", "win", "lose"]:
		sounds[n] = Shapes.sound("res://assets/sfx/%s.wav" % n)
	for i in 10:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	hud.play.connect(_new_match)
	get_window().size_changed.connect(_layout)
	_layout()
	_attract()
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			shot[kv[0]] = kv[1]
	if shot.has("at"):
		auto = true
		# Снимки запускать с --fixed-fps 60: пока ждём нужный тик, кадры не рисуем.
		RenderingServer.render_loop_enabled = false
		_new_match(0.55)
	elif shot.has("shot"):
		_snap()

func _layout() -> void:
	var w := get_window()
	hud.portrait = w.size.y > w.size.x
	w.content_scale_size = Vector2i(720, 1280) if hud.portrait else Vector2i(1280, 720)
	# На плотных экранах 3D рисуем мельче, интерфейс остаётся чётким.
	w.scaling_3d_scale = clampf(1000.0 / minf(w.size.x, w.size.y), 0.5, 1.0)
	await get_tree().process_frame
	view.fit(Rect2(0.015, 0.13, 0.97, 0.56) if hud.portrait else Rect2(0.17, 0.12, 0.66, 0.85), get_viewport().get_visible_rect().size)

## За меню играют боты.
func _attract() -> void:
	sim = Sim.new()
	bots.clear()
	for i in 4:
		bots.append(Bot.new(i, randi(), 0.7))
	view.start(sim, -1)
	hud.sim = sim
	hud.titles = ["", "", "", ""]
	state = "menu"

func _new_match(skill: float) -> void:
	sim = Sim.new()
	bots.clear()
	for i in 4:
		bots.append(Bot.new(i, randi(), clampf(skill + [0.0, -0.1, 0.0, 0.1][i], 0, 1)))
	view.start(sim, ME)
	hud.begin(sim, ME, NAMES)
	state = "count"
	t = 0.0
	beat = 0

func _sound(n: String, vol := 0.0, pitch := 1.0) -> void:
	if state == "menu":
		return
	var v := voices[voice]
	voice = (voice + 1) % voices.size()
	v.stream = sounds[n]
	v.volume_db = vol
	v.pitch_scale = pitch
	v.play()

func _human() -> Vector3i:
	var s := hud.stick
	var k := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO:
		s = k
	return Vector3i(int(s.x * 100), int(s.y * 100), int(hud.take_fire()))

func _physics_process(dt: float) -> void:
	match state:
		"count":
			t += dt
			if int(t / 0.7) >= beat:
				if beat < 3:
					hud.shout(str(3 - beat), 0.65)
					_sound("count", -4)
				else:
					hud.shout("Бой!", 0.7)
					_sound("go", -4)
					state = "play"
				beat += 1
			hud.take_fire()
		"play", "menu":
			var inp := []
			for i in 4:
				inp.append(_human() if state == "play" and i == ME and not auto else bots[i].think(sim))
			sim.step(inp)
			view.sync()
			_react()
			if sim.over:
				if state == "menu":
					_attract()
				else:
					state = "end"
					t = 0.0
					if sim.winner >= 0:
						view.heroes[sim.winner].set_mode("win")
		"end":
			t += dt
			for i in 4:
				view.prev[i] = view.cur[i]
			if t > 1.3:
				state = "done"
				_results()
	if shot.has("at") and sim.tick == int(shot.at) and state != "count":
		shot.erase("at")
		_snap()

func _react() -> void:
	for e: Dictionary in sim.events:
		match e.e:
			"place": _sound("place", -8 if e.p != ME else -3, randf_range(0.95, 1.05))
			"boom": _sound("boom", -7, randf_range(0.9, 1.1))
			"push": _sound("push", -4 if e.p == ME else -10)
			"slam": _sound("slam", -2 if e.p == ME else -7)
			"crumble": _sound("crumble", -14)
			"fall":
				_sound("fall", -3)
				if state == "play":
					_say_fall(e.p, e.by)

func _say_fall(p: int, by: int) -> void:
	if p == ME:
		hud.say("Тебя выбил %s" % NAMES[by] if by > 0 else ("Ты выбил сам себя" if by == ME else "Пол ушёл из-под ног"))
	elif by == ME:
		hud.say("Ты выбил: %s!" % NAMES[p])
	elif by >= 0 and by != p:
		hud.say("%s выбывает, работа: %s" % [NAMES[p], NAMES[by]])
	else:
		hud.say("%s падает" % NAMES[p])

func _results() -> void:
	var me := sim.players[ME]
	var won := sim.winner == ME
	_sound("win" if won else "lose", -4)
	hud.finish("Победа!" if won else ("Ничья" if me.place == 1 else "%d-е место" % me.place), "" if won or sim.winner < 0 else "Побеждает %s" % NAMES[sim.winner])

func _snap() -> void:
	RenderingServer.render_loop_enabled = true
	get_tree().paused = shot.has("freeze")
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot.shot)
	get_tree().quit()
