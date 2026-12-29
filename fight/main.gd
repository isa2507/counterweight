extends Node3D
## Тест новой боевой системы и образца v3: одна арена, четыре игрока.
## Сцены 1-4 показывают правила по одному, сцена 0 - бой с ботами.

const ME := 0
const EMPTY := ["S.....", "......", "......", "......", "......"]
var view := FightView.new()
var hud := FightHud.new()
var sim: Fight
var bots: Array[FightBot] = []
var which := 0
var hold := false
var script_: Array = []           # сценарий: [тик, игрок, стик, кнопка]
var wait := 0
var done := 0
var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var voice := 0
var opt := {}
var auto := false                 # за человека играет бот
var speed := 1.0

func _ready() -> void:
	add_child(view)
	add_child(hud)
	for n in ["place", "boom", "push", "slam", "fall", "crumble", "count", "go", "win", "lose"]:
		sounds[n] = Assets.sound(n)
	for i in 12:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	hud.scene.connect(start)
	hud.hold_mode.connect(func(on): hold = on; start(0))
	get_window().size_changed.connect(_layout)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() == 2 else "1"
	hold = opt.has("hold")
	hud.hold_text(hold)
	hud.clean = opt.has("clean")
	auto = opt.has("auto")
	if opt.has("seed"):
		seed(int(opt.seed))
	start(int(opt.get("scene", "0")))
	_layout()

func _layout() -> void:
	var w := get_window()
	hud.portrait = w.size.y > w.size.x
	w.content_scale_size = Vector2i(720, 1280) if hud.portrait else Vector2i(1280, 720)
	w.scaling_3d_scale = clampf(1080.0 / minf(w.size.x, w.size.y), 0.5, 1.0)
	await get_tree().process_frame
	hud.layout()
	var need := Vector2(Fight.W, Fight.H)
	view.anchor = Vector2.ZERO
	if opt.has("near"):                       # крупнее: --near=ширина,высота,x,y в клетках
		var q: PackedStringArray = opt.near.split(",")
		need = Vector2(float(q[0]), float(q[1]))
		view.anchor = Vector2(float(q[2]), -float(q[3]))
	view.fit(Rect2(0.0, 0.20, 1.0, 0.48) if hud.portrait else Rect2(0.0, 0.0 if hud.clean else 0.075, 1.0, 1.0 if hud.clean else 0.90), get_viewport().get_visible_rect().size, need)

func start(n: int) -> void:
	which = n
	done = 0
	script_.clear()
	bots.clear()
	hud.note = ""
	Engine.time_scale = 1.0
	if n == 0:
		sim = Fight.new(randi() % 1000, Fight.ARENA, {"hold": hold})
		for i in 4:
			bots.append(FightBot.new(i, randi(), float(opt.get("skill", 0.6))))
		for t in int(opt.get("skip", "0")):       # съёмка с середины боя
			sim.step(bots.map(func(b): return b.think(sim)))
		wait = 0 if opt.has("clean") else 45
		if wait > 0:
			hud.shout("Бой!", 1.4)
			_sound("go", -6)
	else:
		_stage(n)
		wait = 12
	view.start(sim, ME if n == 0 or n == 3 else -1)
	hud.sim = sim
	hud.team = view.team
	hud.play = n == 0 and not auto
	hud.stick_id = -1
	hud.fire_id = -1
	hud.stick = Vector2.ZERO
	hud.fired = false
	hud.choose(n)

# ---------- показательные сцены ----------
func _put(i: int, c: Vector2i, face := 0) -> void:
	var p := sim.players[i]
	p.x = c.x * Fight.U
	p.y = c.y * Fight.U
	p.face = face

func _coil(owner: int, c: Vector2i, fuse: int) -> void:
	var d := Fight.Device.new()
	d.id = sim.next_id
	sim.next_id += 1
	d.owner = owner
	d.c = c
	d.fuse = fuse
	sim.devices.append(d)
	sim.players[owner].devices += 1

func _fill(cells: Array, what: int) -> void:
	for c: Vector2i in cells:
		sim.grid[c.y * Fight.W + c.x] = what

func _go(from: int, till: int, p: int, x: int, y: int, fire := 0) -> void:
	for t in range(from, till):
		script_.append([t, p, Vector3i(x, y, fire if t == from else 0)])

func _stage(n: int) -> void:
	sim = Fight.new(0, EMPTY, {"fuse": 57, "hold": n == 5})
	match n:
		1:                                    # три одинаковые катушки, разное расстояние
			_fill([Vector2i(1, 2), Vector2i(1, 5), Vector2i(1, 3), Vector2i(1, 6)], Fight.WALL)
			_fill([Vector2i(0, 1), Vector2i(0, 4), Vector2i(0, 7), Vector2i(9, 2), Vector2i(10, 6)], Fight.CRATE)
			_put(0, Vector2i(9, 3), 2)
			_put(1, Vector2i(2, 1), 2)
			_put(2, Vector2i(3, 4), 2)
			_put(3, Vector2i(4, 7), 2)
			for i in 3:
				_coil(0, Vector2i(1, 1 + i * 3), 57)
			hud.note = "Одна сила, разное расстояние: с 1-й клетки бросает на 5, со 2-й на 3, с 3-й на 1"
		2:                                    # A бросает, D поджигает B, B выбивает летящего
			_fill([Vector2i(2, 2), Vector2i(8, 7), Vector2i(3, 6)], Fight.WALL)
			_fill([Vector2i(10, 1), Vector2i(1, 6), Vector2i(8, 2), Vector2i(4, 2)], Fight.CRATE)
			_put(0, Vector2i(2, 6), 3)
			_put(1, Vector2i(2, 4), 2)
			_put(2, Vector2i(10, 7), 2)
			_put(3, Vector2i(3, 1), 1)
			_coil(0, Vector2i(1, 4), 50)
			_coil(2, Vector2i(6, 5), 500)
			_coil(2, Vector2i(9, 5), 52)
			hud.note = "Первая волна бросает, вторая поджигает катушку, третья подхватывает в полёте"
		3:                                    # живой розыгрыш у края
			_fill([Vector2i(6, 1), Vector2i(4, 6)], Fight.WALL)
			_fill([Vector2i(5, 2), Vector2i(8, 1), Vector2i(3, 4), Vector2i(6, 7)], Fight.CRATE)
			_put(0, Vector2i(5, 4), 0)
			_put(1, Vector2i(9, 7), 3)
			_put(2, Vector2i(1, 1), 0)
			_put(3, Vector2i(1, 7), 0)
			_go(2, 16, 0, 100, 0)
			_go(16, 17, 0, 0, 0, 1)
			_go(17, 24, 0, 0, -100)
			_go(24, 38, 0, -100, 0)
			_go(54, 75, 1, 0, -100)
			hud.note = "Соперник прошёл слишком близко к краю"
		4:                                    # передача импульса спасает летящего
			_fill([Vector2i(3, 2), Vector2i(3, 6)], Fight.WALL)
			_fill([Vector2i(7, 1), Vector2i(1, 4), Vector2i(8, 7)], Fight.CRATE)
			_put(0, Vector2i(3, 1), 1)
			_put(1, Vector2i(6, 4), 2)
			_put(2, Vector2i(9, 4), 2)
			_put(3, Vector2i(2, 7), 0)
			_coil(0, Vector2i(5, 4), 50)
			hud.note = "Летящий врезался и устоял, а импульс унёс того, кто стоял на пути"

		5:                                    # удержание: разряд тогда, когда решил игрок
			_fill([Vector2i(5, 2), Vector2i(4, 6)], Fight.WALL)
			_fill([Vector2i(7, 1), Vector2i(4, 4), Vector2i(7, 7), Vector2i(1, 5)], Fight.CRATE)
			_put(0, Vector2i(7, 4), 2)
			_put(1, Vector2i(9, 7), 3)
			_put(2, Vector2i(1, 1), 0)
			_put(3, Vector2i(2, 7), 0)
			for t in range(3, 77):
				script_.append([t, 0, Vector3i(-100 if t > 13 and t < 21 else 0, -100 if t > 5 and t <= 13 else 0, 3 if t == 3 else 2)])
			_go(18, 25, 1, 0, -100)
			_go(78, 100, 1, 0, -100)
			hud.note = "Пока кнопка зажата, катушка ждёт. Отпустил: через 0,3 с разряд"
		6:                                    # образец вида: герой, катушка, ящики, кусок поля (в меню его нет)
			_fill([Vector2i(3, 2), Vector2i(8, 3), Vector2i(4, 6), Vector2i(8, 6)], Fight.WALL)
			_fill([Vector2i(2, 3), Vector2i(4, 2), Vector2i(7, 2), Vector2i(8, 4), Vector2i(3, 5), Vector2i(2, 5), Vector2i(7, 6), Vector2i(8, 2)], Fight.CRATE)
			sim.items[Vector2i(6, 6)] = Fight.FORCE
			for i in 4:
				_put(i, [Vector2i(4, 4), Vector2i(6, 3), Vector2i(5, 5), Vector2i(2, 4)][i], 1)
			_coil(0, Vector2i(7, 5) if not opt.has("calm") else Vector2i(0, 8), 62)

# ---------- ход ----------
func _human() -> Vector3i:
	var s := hud.stick
	var k := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO:
		s = k
	return Vector3i(int(s.x * 100), int(s.y * 100), hud.take_fire())

func _process(_dt: float) -> void:
	if opt.has("shot"):                      # кадры до снимка не рисуем; нужен --fixed-fps, частиц на видеокарте в игре нет
		RenderingServer.render_loop_enabled = Engine.get_process_frames() > int(float(opt.at) * 60) - 6
	if opt.has("shot") and Engine.get_process_frames() == int(float(opt.at) * 60):
		RenderingServer.frame_post_draw.connect(func():
			get_viewport().get_texture().get_image().save_png(opt.shot)
			print("ЧИСЛА вызовов %d, треугольников %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
			get_tree().quit(), CONNECT_ONE_SHOT)

func _physics_process(_dt: float) -> void:
	if wait > 0:
		wait -= 1
		hud.take_fire()
		return
	if done > 0:
		done -= 1
		if done == 0 and which > 0:
			start(which)                         # показ идёт по кругу
		if which == 0:
			for i in 4:
				view.prev[i] = view.cur[i]
			return
	var inp := []
	for i in 4:
		if which > 0:
			inp.append(Vector3i.ZERO)
		else:
			inp.append(_human() if i == ME and not auto else bots[i].think(sim))
	for s: Array in script_:
		if s[0] == sim.tick:
			inp[s[1]] = s[2]
	if sim.over:
		return
	sim.step(inp)
	view.sync()
	_react()
	if which > 0 and done == 0 and sim.devices.is_empty() and sim.waves.is_empty() and sim.tick > 40:
		done = 75
	elif sim.over and done == 0:
		done = 60
		_finish()

func _finish() -> void:
	if opt.has("clean"):
		return
	var won := sim.winner == ME
	_sound("win" if won else "lose", -6)
	hud.shout("Победа!" if won else ("Ничья" if sim.winner < 0 else "Побеждает %s" % hud.names[sim.winner]), 3.0)
	hud.again.visible = true

func _sound(n: String, vol := 0.0, pitch := 1.0) -> void:
	var v := voices[voice]
	voice = (voice + 1) % voices.size()
	v.stream = sounds[n]
	v.volume_db = vol
	v.pitch_scale = pitch
	v.play()

func _react() -> void:
	for e: Dictionary in sim.events:
		match e.e:
			"place": _sound("place", -6, randf_range(0.95, 1.05))
			"release": _sound("count", -10, 1.5)
			"boom":
				_sound("boom", -3, randf_range(0.82, 0.92))
				if e.chained: _sound("boom", -8, 1.25)
			"push", "relay":
				_sound("push", -2, 1.1 - 0.05 * e.dist)
				_sound("slam", -7, 0.7)               # низкий удар в момент попадания
			"slam": _sound("slam", -1, 0.9)
			"break": _sound("crumble", -7, 1.35)
			"land": _sound("place", -7, 0.6)
			"pick": _sound("go", -12, 1.5)
			"crumble": _sound("crumble", -14)
			"fall":
				_sound("fall", -3)
				if hud.play and e.p == ME:           # выбыл: можно не ждать конца
					hud.again.visible = true
