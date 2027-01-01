class_name WeightView
extends Node2D
## Картинка боя: вид строго сверху, тот же рисунок, что на схемах. На исход не влияет.
## Все спрайты в одном атласе (art/weight/bake.js), размеры в клетках поля.

## Жаркие цвета отданы удару, поэтому бойцы холодные: синий (ты), зелёный, лимонный, лиловый.
const CREW: Array[Color] = [Color("4aa3ff"), Color("55c48c"), Color("d6d257"), Color("b487f2"), Color("e4e0d8"), Color("e986c4"), Color("35c6cc"), Color("a98f6e")]
const FOE := Color("a33a3e")          # в кампании все враги одного цвета
static var TEAM: Array[Color] = CREW.duplicate()
const BONE := Color("efe6d8")
const EMBER := Color("ff7a45")
enum { SHADOW, BODY, FIST, HORN, GRILL, BELL, WEDGE, SLIT, ARMOR, GAP, CORE, CRACKS, RIM, GLOW, SPARK, RING, SMOKE, SHARD, SCAR, SPEED, HEAT, PLATE, SOCKET, WALL, FLAME, CHEVRON, SOLID, UNDER, PILLAR, CRATE_A, CRATE_B, IRON, BOILER, BOILING, LINKS, SHIELD, GRATE, CHIP, JET, DOME, PUMP, SLOTS, VALVE, SPIKE, GEAR, ANVIL, ANCHOR, RIBS, THORN, STONE, FACET, LOCKED, CHEST, MOOR, WATER,
	BODY_2, BODY_1, SHOULDER, CRATER, ICE, SNOW, CRYSTAL, BURST, DISC, HOOP, BAND, GAUGE, DIAL, SPLAT, SPLAT_2,
	TOOL_RAM, TOOL_BLAST, TOOL_BOUNCE, SPLASH, GHOST, RIFT, ARROW }
const INK_ := Color("161415")
const GAPE := Color("ffe14a")      # открыт: этим цветом в бою больше ничего не рисуется
const ICON := [SPEED, HEAT, LINKS, SHIELD, PLATE, TOOL_RAM, TOOL_BLAST, TOOL_BOUNCE]
const TINT: Array[Color] = [Color("8fe0d0"), Color("ff9a4d"), Color("e8c27a"), Color("cfd8ff"), Color("efe6d8"), Color("8fe0d0"), Color("ff9a4d"), Color("e8c27a")]
const MAN := 0.93                # бойцу нужно место между ящиками

class Layer:
	extends Node2D
	var paint: Callable
	var paint_enabled := false
	func _draw() -> void:
		if paint_enabled: paint.call(self)

var sim: Weight
var ring: Ring                   # тот же бой, если он идёт на открытой плите; иначе null
var abyss := Sprite2D.new()      # расплав или вода под плитой
const SEA := Vector2(24, 12)     # на сколько клеток провал тянется за поле: хватает и самому широкому экрану
const DEEP: Array[Color] = [Color("ff8a3c"), Color("d8a47c"), Color("d8b45c"), Color("7fd6d6"), Color("bfe4ff")]      # цвет всплеска под каждой ареной
var slabs := []                  # упавшие плиты
var lost := []                   # упавшие бойцы
var ghosts := []                 # тени рывка
var decked := -1
var aim_dir := Vector2.ZERO      # куда понесёт того, кто в прицеле
var aim_power := 1
var me := 0
var atlas: Texture2D
static var art := {}                     # большие рисунки одни на всю игру: повтор боя берёт те же
var world := Node2D.new()
var floor_ := Sprite2D.new()
var layers := {}
var prev := []                   # положения на прошлом тике: бойцы, затем ядра
var cur := []
var trails := []
var bits := []                   # летящие частицы
var cracks := []                 # трещины в полу от сильных ударов
var scars := []                  # следы на полу
var litter := []                 # щепки от разбитых ящиков: лежат до конца боя
var spills := []                 # брызги после тяжёлых ударов, почти чёрные
const SPILL := Color("161415")
var rings := []
var jets := []                   # взрывы котлов: крест из струй
var flash := [0.0, 0.0, 0.0, 0.0]
var shine_ := [0.0, 0.0, 0.0, 0.0]       # пластина ядра только что собралась
var burnt := []                  # пластина ядра только что сработала: горит над бойцом
var ebb := []                    # здоровье на полоске: сорванное деление белеет и тает
var parry := []                  # щит только что принял удар: вздрагивает
var jabs := {}                   # толчок щитом: сколько его ещё видно
var jolt := [{}, {}, {}, {}]     # удар: сбитого сминает и рвёт с места, кадр при этом идёт
var tumble := [0.0, 0.0, 0.0, 0.0]   # кувырок сбитого
var tumble_way := [1.0, 1.0, 1.0, 1.0]
var bursts := []                 # вспышки в точке удара
var cuts := []                    # росчерки сильных ударов
var junk := []                   # сорванная броня: летит и остаётся на полу
var scuffs := []                 # борозды от сбитых
var quakes := []                 # волна по ящикам от сильного удара
var kick := Vector2.ZERO         # рывок камеры по ходу удара
var kick_v := Vector2.ZERO
var punch := 0.0                 # и короткий наезд на место удара
var punch_at := Vector2.ZERO
var seal: Texture2D               # красный круг с заставки: печать под выбитым
var stamps := []
var dim := 0.0                   # смертельный удар: пол и ящики на миг темнеют, бойцы нет
var gone := {}
var boing := {}                  # тумба -> сколько ещё дрожит
var shake := 0.0
var whirl := [0.0, 0.0, 0.0, 0.0]   # угол раскрутки ядра вокруг бойца
var box := Rect2(0, 0, 1280, 720)
var zoom := 0.0
var focus := Rect2(0, 0, 15, 9)
var aim_look := Vector2.ZERO     # большое поле: камера чуть заглядывает туда, куда целишься
var gaze := Vector2.INF          # мышь и правый стик: куда от бойца смотрит курсор, в клетках. INF - играют пальцем
var leg := []                    # куда бежал на прошлом шаге
var turned := []                 # соперники поворачиваются плавно
var stand := Vector2.ZERO        # где боец на экране без учёта дрожи камеры: от этой точки считается прицел
var clock := 0.0
var step_ := [0.0, 0.0, 0.0, 0.0]
var coach := false               # разминка: кольцо сжимается к мигу отбора
var marks := []                  # ящики, которые пробьёт мой бросок
var aim_hit := -1                # кого накрывает мой прицел прямо сейчас
var clean := false
var body := false                # кнопок внизу нет: рывок и способность видно у бойца
var cast := [0, 1, 2, 3]         # кто из персонажей (Heroes.WHO) за кого вышел: на силу не влияет
var balls := [0, 1, 2, 3]        # и чьё у него ядро
var poses := []                  # поза бойца и сколько тиков в ней: [поза, тики, тиков с броска]
var lens := Rect2()              # показать только часть поля (для съёмки)
var drawn := -1

## Играют за компьютером: своё приложение или браузер, где есть мышь. На телефоне и планшете прежние правила и кнопки.
static var PC := _at_desk()
static func _at_desk() -> bool:
	if OS.has_feature("pc"): return true
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("matchMedia('(hover: hover) and (pointer: fine)').matches", true))

static func _decode(name: String, img: Image) -> void:
	img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/weight/%s.webp" % name))
	if name.begins_with("rich/tint_"): img.convert(Image.FORMAT_LA8)      # цвету игрока хватает яркости и прозрачности
	if not PC and (name.begins_with("rich/tint_") or name.begins_with("rich/hero_")): img.shrink_x2()      # на телефоне боец мельче, а памяти меньше
	img.generate_mipmaps()
static func picture(name: String) -> Texture2D:
	var img := Image.new()
	if brew.has(name):                               # уже читается в фоне: дождаться, а не читать второй раз
		WorkerThreadPool.wait_for_task_completion(brew[name][0])
		img = brew[name][1]
		brew.erase(name)
	else: _decode(name, img)
	return ImageTexture.create_from_image(img)
static var brew := {}                  # большие листы, которые сейчас читает фоновый поток: имя -> [задача, рисунок]

## Рисунок из общей кладовой: читается один раз.
static func sheet(name: String) -> Texture2D:
	if art.has(name): return art[name]
	if late(name): return BLANK                     # не запоминаем: приедет - возьмём настоящий
	art[name] = picture(name)
	return art[name]
static var BLANK := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
## В браузере листы бойцов докачиваются, пока открыто меню: до боя их ждёт main._late.
static func late(name: String) -> bool:
	return OS.has_feature("web") and (name.begins_with("rich/hero_") or name.begins_with("rich/tint_")) and not FileAccess.file_exists("res://assets/weight/%s.webp" % name)

## Остальные рисунки читаются, пока открыто меню: ни вкладка, ни другая арена, ни бойцы не ждут диска.
## Разбирают их фоновые потоки, по четыре сразу; меню за один вызов забирает один готовый и не замирает.
static func spare() -> bool:
	var names: Array[String] = []
	for i in Heroes.SOLD: names.append_array(Heroes.sheets(i))
	for w: Dictionary in Heroes.WHO: names.append("poster/hero_" + w.file)
	for n in 5 if PC else 0: names.append_array(["rich/pol_%d" % n, "rich/ab_%d" % n, "rich/kit_%d" % n])
	var threads := OS.has_feature("threads")
	var busy := 0
	var took := false
	for name in names:
		if art.has(name): continue
		if late(name):
			busy += 1
			continue
		if brew.has(name):
			if not took and WorkerThreadPool.is_task_completed(brew[name][0]):
				sheet(name)
				took = true
			else: busy += 1
		elif not threads:
			sheet(name)
			return true
		elif busy < 4:
			var img := Image.new()
			brew[name] = [WorkerThreadPool.add_task(_decode.bind(name, img)), img]
			busy += 1
		else: break
	return took or busy > 0

## Всё для арены заранее, под экраном загрузки: первый бой начинается без заминки.
static func prepare(arena: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = [sheet("rich/pol_%d" % arena), sheet("rich/ab_%d" % arena), sheet("rich/kit_%d" % arena)]
	if PC: for n: String in ["rich/trick", "rich/trick2", "poster/tricks", "rich/fire"]: out.append(sheet(n))      # способности: первая не должна ждать диска
	return out

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("120f11"))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas = sheet("atlas")
	seal = sheet("seal")
	add_child(world)
	floor_.centered = false
	floor_.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	abyss.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	abyss.region_enabled = true
	abyss.centered = false
	abyss.position = -SEA
	world.add_child(abyss)
	world.add_child(floor_)
	floor_.region_enabled = true
	for n: String in ["below", "deck", "frost", "litter", "ground", "light", "signals", "blocks", "actors", "epic", "magic", "signs", "fire", "walls", "gates", "marks"]:
		var l := Layer.new()
		l.paint = Callable(self, "_paint_" + n)
		if n == "below": l.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		world.add_child(l)
		layers[n] = l
	world.move_child(floor_, 2)                       # упавшие плиты уходят под пол
## На компьютере осколков, искр и дыма больше, и следы боя дольше лежат на полу.
func more(n: int) -> int: return ceili(n * 1.7) if PC else n

## Lobby no longer runs a hidden bout. Clear visual state, retain shared art.
func end_match() -> void:
	for l in layers.values():
		l.paint_enabled=false
		l.queue_redraw()
	sim=null
	ring=null
	prev.clear();cur.clear();trails.clear();bits.clear();rings.clear();jets.clear()
	ghosts.clear();slabs.clear();lost.clear();scuffs.clear();junk.clear();scars.clear();cracks.clear();spills.clear()
	stamps.clear();bursts.clear();cuts.clear();quakes.clear();gone.clear();boing.clear();litter.clear()
	floor_.visible=false
	abyss.visible=false

func start(s: Weight) -> void:
	sim = s
	for i in TEAM.size(): TEAM[i] = FOE if s.descent != null and i > 0 else CREW[i]
	if me == 1: TEAM.assign([CREW[1], CREW[0]] + CREW.slice(2))      # гость в дуэли по сети: свой всё равно синий
	if s.descent != null: for i in range(1, s.PLAYERS): _dress(i)
	for l in layers.values(): l.paint_enabled = true
	while cast.size() < s.PLAYERS: cast.append(cast.size() % Heroes.SOLD)
	while balls.size() < s.PLAYERS: balls.append(cast[balls.size()])
	poses.clear()
	jigs.clear()
	for i in s.PLAYERS: poses.append([Heroes.STAND, 99, 99])
	ring = s as Ring
	slabs.clear(); lost.clear(); ghosts.clear()
	decked = -1
	prepare(int(s.rules.arena))
	kit = sheet("rich/kit_%d" % int(s.rules.arena))
	abyss.texture = sheet("rich/ab_%d" % int(s.rules.arena))
	var deep := 768.0 / 6.5
	abyss.scale = Vector2.ONE / deep
	abyss.region_rect = Rect2(Vector2.ZERO, (Vector2(s.W, s.H) + SEA * 2.0) * deep)
	_shore()
	epic.start()
	magic.start()
	plant.start()
	litter.clear(); layers.litter.queue_redraw()
	bits.clear(); scars.clear(); cracks.clear(); spills.clear(); rings.clear(); gone.clear(); boing.clear(); jets.clear();
	ebb.clear(); parry.clear(); burnt.clear()
	flash.clear(); shine_.clear(); jolt.clear(); tumble.clear(); tumble_way.clear(); whirl.clear(); step_.clear(); turned.clear(); leg.clear()
	gaze = Vector2.INF
	for i in s.PLAYERS:
		for a: Array in [flash, shine_, tumble, whirl, step_, parry, burnt]: a.append(0.0)
		ebb.append(float(s.players[i].hp))
		tumble_way.append(1.0)
		jolt.append({})
		turned.append(s.players[i].face * TAU / Weight.N)
		leg.append(Vector2.ZERO)
	jabs.clear()
	stamps.clear(); bursts.clear(); cuts.clear(); junk.clear(); scuffs.clear(); quakes.clear()
	kick = Vector2.ZERO; kick_v = Vector2.ZERO; punch = 0.0; dim = 0.0
	trails.clear()
	for c in sim.cores: trails.append([])
	gait.clear()
	lean.clear()
	for i in sim.PLAYERS:
		gait.append(Vector2.ZERO)
		lean.append(Vector2.ZERO)
	cur = _where()
	prev = cur
	shake = 0.0
	drawn = -1
	aim_look = Vector2.ZERO
	focus = _window(Rect2(0, 0, sim.W, sim.H)) if roams() else Rect2(0, 0, sim.W, sim.H)
	if layers.has("frost"): layers.frost.queue_redraw()

## Пол виден только там, где он ещё цел. Провал рисуется, лишь когда он есть.
func _shore() -> void:
	floor_.visible = ring == null
	floor_.texture = sheet("rich/pol_%d" % int(sim.rules.arena))
	floor_.scale = Vector2(15, 9) / floor_.texture.get_size()
	var px := floor_.texture.get_size() / Vector2(15, 9)
	floor_.position = Vector2(sim.x0, sim.y0) / Weight.U
	floor_.region_rect = Rect2((floor_.position - _inlay()) * px, Vector2(sim.x1 - sim.x0, sim.y1 - sim.y0) / Weight.U * px)
	abyss.visible = true                             # арена всегда стоит над провалом

## Рисунок пола 15x9 лежит посередине большого поля, а дальше повторяется зеркально, без шва.
func _inlay() -> Vector2: return Vector2(sim.W - 15, sim.H - 9) / 2

## Плиты, которые вот-вот упадут, и насколько это близко: 0..1.
func _dying() -> float:
	if ring != null or sim.phase >= sim.PRESS.size() - 1: return 0.0
	var left: int = int(sim.rules.press[sim.phase]) * Weight.TPS - sim.tick
	return 1.0 - left / float(Weight.WARN) if left >= 0 and left < Weight.WARN else 0.0

func _where() -> Array:
	var a := []
	for p in sim.players: a.append(Vector2(p.x, p.y) / Weight.U)
	for c in sim.cores: a.append(Vector2(c.x, c.y) / Weight.U)
	return a

var jigs := {}                        # кто танцует: [какой танец, когда начал, здоровье тогда]
var gait := []                        # прошлый шаг каждого и наклон тела
var lean := []
var slip := []                        # бой по сети: поправка догадки сглаживается, а не прыгает

func sync() -> void:
	prev = cur
	cur = _where()
	for i in slip.size():
		if slip[i] == Vector2.ZERO: continue
		cur[i] += slip[i]
		slip[i] = slip[i] * 0.80 if slip[i].length() > 0.02 else Vector2.ZERO
	for i in sim.PLAYERS:
		var t: Array = trails[i]
		t.push_front([cur[sim.PLAYERS + i], sim.cores[i].power if sim.cores[i].hits() else -1])
		if t.size() > 13: t.pop_back()
		if sim.players[i].dash > 0 and sim.players[i].alive: ghosts.append({"p": cur[i], "r": sim.players[i].face * TAU / Weight.N, "t": 0.0, "id": i})
		step_[i] += cur[i].distance_to(prev[i])
		var p := sim.players[i]
		if p.tired > 0 and p.alive and sim.tick % 38 == 0:      # тяжёлое дыхание паром
			var out := Vector2.from_angle(p.face * TAU / Weight.N)
			for n in 3: bits.append({"k": SMOKE, "p": cur[i] + out * 0.42, "v": out.rotated(randf_range(-0.35, 0.35)) * randf_range(1.2, 2.4), "t": 0.0, "life": randf_range(0.45, 0.75), "c": Color(0.86, 0.90, 0.92, 0.5), "s": randf_range(0.4, 0.65), "drag": 2.4, "r": randf() * TAU, "w": randf_range(-1, 1)})
		if (p.alive or p.wreck > 0) and p.kx * p.kx + p.ky * p.ky > 700 * 700:      # сбитый пашет пол и пылит
			scuffs.append({"a": prev[i], "b": cur[i], "t": 0.0, "ice": sim.ice.has(sim.cell(p.x, p.y)), "w": 0.10 if p.alive else 0.16})
			if scuffs.size() > 60: scuffs.pop_front()
			if sim.tick % 3 == 0: _smoke(cur[i], 1, 0.75)
		elif PC and p.alive and p.dash == 0 and ring == null:      # тело клонится туда, куда его толкают ноги, а сапоги на торможении чертят пол
			var go: Vector2 = cur[i] - prev[i]
			var push: Vector2 = go - gait[i]
			gait[i] = go
			lean[i] = (lean[i] as Vector2).lerp((push * 20.0).limit_length(0.20), 0.30)
			if go.length() > 0.022 and push.dot(go) < -0.0045 * go.length():
				var side := go.normalized().orthogonal() * 0.15
				for k: float in [-1.0, 1.0]: scuffs.append({"a": prev[i] + side * k, "b": cur[i] + side * k, "t": 0.0, "ice": sim.ice.has(sim.cell(p.x, p.y)), "w": 0.075})
				while scuffs.size() > 60: scuffs.pop_front()
				if sim.tick % 4 == 0: _smoke(cur[i] + go * 2.0, 1, 0.40)
		elif PC and p.alive and p.dash == 0:      # крутой разворот на бегу: пыль из-под сапог
			var v: Vector2 = cur[i] - prev[i]
			if v.length() > 0.055 and leg[i].length() > 0.055 and v.dot(leg[i]) < 0.15 * v.length() * leg[i].length(): _smoke(cur[i] - v * 2.0, 1, 0.42)
			if v.length() > 0.055: leg[i] = v
	epic.tick()
	magic.tick()
	for p in sim.players: _pose(p)
	for i: int in jigs.keys(): if not _idle(i) or sim.players[i].hp < jigs[i][2]: jigs.erase(i)
	_react()

var blend := -1.0                 # доля шага, если показ идёт не со скоростью боя (туториал)
func pos(i: int) -> Vector2:
	return prev[i].lerp(cur[i], blend if blend >= 0.0 else Engine.get_physics_interpolation_fraction())

## Где рисовать ядро: раскрученное кружит вплотную к бойцу.
func ball(i: int) -> Vector2:
	var c := sim.cores[i]
	if c.state == Weight.HOLD: return pos(c.by) + Vector2.from_angle(whirl[i]) * (1.0 if c.by == i and sim.players[i].titan > 0 else 0.80)
	if sim.players[i].titan > 0 and c.by == i:        # ядро великана не помещается у ног: лежит рядом
		var d := pos(sim.PLAYERS + i) - pos(i)
		if d.length() < 0.85: return pos(i) + (d.normalized() if d.length() > 0.05 else Vector2.from_angle(turned[i])) * 0.85
	return pos(sim.PLAYERS + i)

func at_cell(i: int) -> Vector2: return Vector2(i % sim.W + 0.5, i / sim.W + 0.5)
## Где ядро видно: стоя оно летит над полом, в замахе кружит над головой. Для рисунков, которые подняты на высоту груди.
func aloft(i: int) -> Vector2: return ball(i)

## Цвет силы: 1 багровый, 2 оранжевый, 3 белый. Один и тот же везде: ядро, полоса прицела, кнопка.
const POWER: Array[Color] = [Color("e2502c"), Color("ff9a35"), Color("fff3dc")]
const FATAL := Color("ff2a18")       # смертельный удар: этот красный больше нигде не встречается
static func hot(power: int) -> Color: return POWER[clampi(power, 1, 3) - 1]
## Цвет дорожки и следа: смертельный удар красный, само ядро при этом белое от жара.
func trace(power: int) -> Color: return FATAL if power == 3 and sim.rules.block else hot(power)

# ---------- события ----------
## Удар чувствует вся картинка: рывок по ходу удара, наезд, волна по ящикам. Чужие удары втрое тише.
func _impact(at: Vector2, d: Vector2, force: int, mine: bool) -> void:
	var k := 0.76 if mine else 0.22
	kick_v += d * [2.0, 7.5, 15.0][force] * k              # камеру толкает туда, куда бьют: лёгкий едва, смертельный заметно
	if [0.010, 0.040, 0.085][force] * k > punch:
		punch = [0.010, 0.040, 0.085][force] * k
		punch_at = at
	shake = maxf(shake, [0.015, 0.07, 0.15][force] * (1.0 if mine else 0.35))
	bursts.append({"p": at, "a": d.angle(), "s": [1.0, 1.7, 2.7][force], "t": 0.0, "life": [0.10, 0.14, 0.20][force], "c": hot(force + 1)})
	if force > 0: quakes.append({"p": at, "t": 0.0, "k": [0.0, 0.6, 1.0][force] * (1.0 if mine else 0.7)})

func _tear(i: int, d: Vector2, n: int) -> void:       # от брони отлетает наплечник
	for k in n:
		var v := d.rotated(randf_range(-1.1, 1.1)) * randf_range(4.0, 8.0)
		junk.append({"k": SHOULDER, "p": cur[i], "v": v, "r": randf() * TAU, "w": randf_range(-16, 16), "t": 0.0, "c": Color("d8cbb4")})
	while junk.size() > (22 if PC else 10): junk.pop_front()

func _spray(at: Vector2, n: int, power: float, col: Color, dir := Vector2.ZERO) -> void:
	for i in more(n):
		var a := randf() * TAU if dir == Vector2.ZERO else dir.angle() + randfn(0, 0.55)
		bits.append({"k": SPARK, "p": at, "v": Vector2.from_angle(a) * randf_range(0.3, 1.0) * power, "t": 0.0, "life": randf_range(0.18, 0.5), "c": col if i % 3 else BONE, "s": randf_range(0.16, 0.34), "drag": 4.5})

func _shards(at: Vector2, n: int, col: Color, dir: Vector2) -> void:
	for i in more(n):
		bits.append({"k": SHARD, "p": at, "v": Vector2.from_angle(dir.angle() + randfn(0, 0.8)) * randf_range(2, 7), "t": 0.0, "life": randf_range(0.5, 1.0), "c": col, "s": randf_range(0.22, 0.5), "drag": 5.0, "r": randf() * TAU, "w": randf_range(-12, 12)})

## Брызги: пятно ложится на пол по ходу удара и остаётся, капли летят следом. Тёмные, чтобы не спорить с цветом опасности.
func _spill(at: Vector2, d: Vector2, size: float, n: int) -> void:
	spills.append({"p": at + d * 0.35 * size, "a": d.angle(), "s": size, "t": 0.0, "k": SPLAT if randf() < 0.5 else SPLAT_2, "f": 1.0 if randf() < 0.5 else -1.0})
	if spills.size() > (12 if sim.rules.block else 26 if PC else 12): spills.pop_front()
	for i in more(n): bits.append({"k": SHARD, "p": at, "v": Vector2.from_angle(d.angle() + randfn(0, 0.45)) * randf_range(3, 10), "t": 0.0, "life": randf_range(0.25, 0.55), "c": SPILL.lightened(randf() * 0.12), "s": randf_range(0.10, 0.24), "drag": 6.0, "r": randf() * TAU, "w": 0.0})

func _smoke(at: Vector2, n: int, size: float) -> void:
	for i in more(n):
		bits.append({"k": SMOKE, "p": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.4), "t": 0.0, "life": randf_range(0.5, 1.1), "c": Color(0.30, 0.26, 0.27, 0.5), "s": size * randf_range(0.6, 1.1), "drag": 2.0, "r": randf() * TAU, "w": randf_range(-1, 1)})

func _ring(at: Vector2, size: float, col: Color, life := 0.35) -> void:
	rings.append({"p": at, "s": size, "c": col, "t": 0.0, "life": life})

func _chips(at: Vector2, n: int, power: float, dir := Vector2.ZERO) -> void:
	for i in more(n):
		var a := randf() * TAU if dir == Vector2.ZERO else dir.angle() + randfn(0, 0.9)
		var v := CHIPS[int(sim.rules.arena)].darkened(randf_range(0.0, 0.45))
		bits.append({"k": CHIP if i % 4 and int(sim.rules.arena) != 4 else SHARD, "p": at + Vector2.from_angle(a) * randf() * 0.3, "v": Vector2.from_angle(a) * randf_range(0.35, 1.0) * power, "t": 0.0, "life": randf_range(0.4, 0.9), "c": v if i % 4 else Color(0.45, 0.42, 0.45), "s": randf_range(0.3, 0.75) if i % 4 else 0.3, "drag": 5.0, "r": randf() * TAU, "w": randf_range(-14, 14)})

## От разбитого ящика на полу остаются доски и щепки. Рисуются один раз, поэтому кадру ничего не стоят.
func _strew(at: Vector2, n: int, iron: bool) -> void:
	if not PC: return
	for i in n:
		var w := CHIPS[int(sim.rules.arena)].darkened(randf_range(0.34, 0.66))      # бледнее целых ящиков и огня: мусор не должен звать взгляд
		litter.append({"k": CHIP if i % 3 and int(sim.rules.arena) != 4 else SHARD, "p": at + Vector2.from_angle(randf() * TAU) * randf_range(0.08, 0.62), "r": randf() * TAU, "s": randf_range(0.45, 0.95) if i % 3 else randf_range(0.22, 0.36), "c": Color(0.36, 0.35, 0.39) if iron and i % 3 == 0 else w})
	while litter.size() > 170: litter.pop_front()
	layers.litter.queue_redraw()

func _paint_litter(l: Node2D) -> void:
	for q: Dictionary in litter:
		if not _dry(q.p): continue
		put(l, q.k, q.p + Vector2(0.03, 0.045), q.r, q.s, Color(0, 0, 0, 0.55))
		put(l, q.k, q.p, q.r, q.s, q.c)
	l.draw_set_transform(Vector2.ZERO)

func _react() -> void:                           # громко звучит только важное: удар, взрыв, отбор, выбывание
	for e: Dictionary in sim.events:
		var at := Vector2(e.get("x", 0), e.get("y", 0)) / Weight.U
		epic.react(e)
		match e.e:
			"throw":
				_spray(at, 3 + 2 * e.power, 5.0, hot(e.power), Vector2.from_angle(e.a * TAU / Weight.N))
				if e.power == 3: shake = maxf(shake, 0.05)
				if e.power >= 2 and sim.rules.block:            # сильный бросок: клин вперёд и отдача в пыль за спину
					var way := Vector2.from_angle(e.a * TAU / Weight.N)
					cuts.append({"p": at + way * 0.5, "a": way.angle(), "s": 1.3, "w": 0.30, "t": 0.0, "life": 0.13, "c": POWER[1]})
					if e.power == 3:                            # смертельный: земля вздрагивает у всех
						cuts.append({"p": at + way * 1.1, "a": way.angle(), "s": 2.4, "w": 0.46, "t": 0.0, "life": 0.20, "c": FATAL})
						_ring(cur[e.p], 2.6, FATAL, 0.34)
						quakes.append({"p": cur[e.p], "t": 0.0, "k": 0.7})
						shake = maxf(shake, 0.14 if e.p == me or cur[e.p].distance_to(cur[me]) < 9.0 else 0.05)
						for n in 5: bits.append({"k": SMOKE, "p": cur[e.p] - way * 0.5, "v": -way.rotated(randf_range(-0.9, 0.9)) * randf_range(2.5, 6.0), "t": 0.0, "life": randf_range(0.45, 0.8), "c": Color(0.30, 0.26, 0.27, 0.7), "s": randf_range(0.7, 1.1), "drag": 4.0, "r": randf() * TAU, "w": 0.0})
					_ring(cur[e.p], 1.5, BONE, 0.26)
					for n in 3: bits.append({"k": SMOKE, "p": cur[e.p] - way * 0.4, "v": -way.rotated(randf_range(-0.6, 0.6)) * randf_range(1.5, 3.5), "t": 0.0, "life": randf_range(0.35, 0.6), "c": Color(0.30, 0.26, 0.27, 0.6), "s": randf_range(0.5, 0.8), "drag": 4.0, "r": randf() * TAU, "w": 0.0})
					if e.p == me: kick_v += way * 1.8
			"ripe":                                    # замах дошёл до ступени: сильный - короткий круг, смертельный видно издалека
				if e.power == 2: _ring(cur[e.p], 1.25, POWER[1], 0.20)
				else:
					_ring(cur[e.p], 2.8, FATAL, 0.34)
					_ring(cur[e.p], 1.6, BONE, 0.24)
					_spray(cur[e.p], 16, 7.0, FATAL)
			"plate":                                   # зажглась ремонтная плита
				_ring(at, 2.6, TINT[0], 0.7)
				_ring(at, 1.4, BONE, 0.4)
				_spray(at, 14, 5.0, TINT[0])
			"duel" when not sim.rules.last.is_empty():      # остались двое: обоих очертило, броня срослась
				for p in sim.players:
					if not p.alive: continue
					_ring(cur[p.id], 3.4, TEAM[p.id], 0.8)
					_ring(cur[p.id], 1.8, BONE, 0.5)
					_spray(cur[p.id], 22, 8.0, BONE)
					flash[p.id] = 1.0
			"bounce":
				_spray(at, 5, 4.0, hot(e.power))
				if e.post >= 0:                            # тумба пружинит: вздрагивает и толкает кольцо
					boing[e.post] = 1.0
					_ring(at_cell(e.post), 1.5, Color("f0dcae"), 0.32)
					_spray(at, 7, 7.0, Color("f0dcae"))
			"break":
				_chips(at, 9, 5.0)
				_strew(at, 5, e.get("iron", false))
				if e.get("iron", false): _shards(at, 4, Color("8b939b"), Vector2.from_angle(randf() * TAU))
			"dent":                                    # оковы слетели, под ними обычные доски
				_shards(at, 7, Color("98a0a8"), Vector2.from_angle(randf() * TAU))
				_spray(at, 6, 4.5, BONE)
			"pull":
				_ring(at, 1.1, TEAM[e.p], 0.3)
				_smoke(at, 3, 0.7)
			"doom":
				shake = maxf(shake, 0.05)
			"sink":                                    # плита сорвалась
				slabs.append({"c": e.c, "t": 0.0, "w": randf_range(-0.8, 0.8)})
				layers.litter.queue_redraw()
				_shards(at, 5, Color("8b8590"), Vector2.from_angle(randf() * TAU))
				_smoke(at, 1, 1.0)
				shake = maxf(shake, 0.05)
			"dash":
				_smoke(at, 2, 0.6)
				_spray(at, 6, 6.0, TEAM[e.p] if not e.ram else TINT[Ring.TOOL], Vector2.from_angle(e.a * TAU / Weight.N + PI))
				if e.ram: _ring(at, 1.6, TINT[Ring.TOOL], 0.25)
			"dodge":                                   # ядро прошло сквозь рывок
				_ring(at, 1.6, BONE, 0.35)
				_spray(at, 8, 6.0, BONE)
			"save":                                    # выбрался из провала
				_ring(at, 2.4, TEAM[e.p], 0.45)
				_ring(at, 1.3, BONE, 0.30)
				_spray(at, 14, 7.0, BONE)
				_smoke(at, 3, 0.8)
				shake = maxf(shake, 0.06)
			"sunk":
				var mine: bool = e.p == me or e.by == me
				lost.append({"p": at, "id": e.p, "t": 0.0, "r": sim.players[e.p].face * TAU / Weight.N})
				var deep: Color = DEEP[int(sim.rules.arena)]
				_spray(at, 26 if mine else 14, 11.0, deep)
				_ring(at, 3.0, deep, 0.55)
				_ring(at, 1.8, BONE, 0.35)
				_smoke(at, 4, 1.3)
				shake = maxf(shake, 0.22 if mine else 0.10)
				if mine:
					punch = maxf(punch, 0.05)
					punch_at = at
				if e.left == 0: dim = maxf(dim, 1.0 if mine else 0.4)
			"spent": _shards(at if at != Vector2.ZERO else cur[e.p], 5, TINT[Ring.TOOL + e.kind], Vector2.from_angle(randf() * TAU))
			"rise" when sim.descent != null and e.p != me: _dress(e.p)
			"clank", "broke":
				_spray(Vector2(e.x, e.y) / Weight.U, 9 if e.e == "clank" else 24, 7.0, BONE)
				if e.e == "broke": _ring(Vector2(e.x, e.y) / Weight.U, 2.6, GAPE, 0.4)
			"rise":                                    # выбитый вернулся
				prev[e.p] = cur[e.p]
				prev[sim.PLAYERS + e.p] = cur[sim.PLAYERS + e.p]
				_ring(at, 2.0, TEAM[e.p], 0.5)
				_smoke(at, 4, 0.9)
			"bump":
				_ring(at, 1.2, BONE, 0.3)
				_spray(at, 9, 6.0, BONE)
			"unlock":                                  # замок слетел
				_shards(at, 3, Color("8b939b"), Vector2.from_angle(randf() * TAU))
				_ring(at, 0.8, BONE, 0.25)
			"chest":
				_smoke(at, 8, 1.5)
				_ring(at, 3.4, Color("f0d596"), 0.55)
				_spray(at, 18, 9.0, Color("f0d596"))
				_scar(at, 2.2)
				shake = maxf(shake, 0.20)
			"crack":
				_spray(at, 12, 6.0, Color("f0d596"))
				_shards(at, 4, Color("b18f4b"), Vector2.from_angle(randf() * TAU))
			"open":
				_ring(at, 2.6, Color("f0d596"), 0.5)
				_shards(at, 14, Color("b18f4b"), Vector2.from_angle(randf() * TAU))
				_chips(at, 10, 6.0)
				_strew(at, 8, false)
			"steam":
				for n in 2: bits.append({"k": SMOKE, "p": at, "v": Vector2.from_angle(randf() * TAU) * 1.1, "t": 0.0, "life": randf_range(0.6, 1.0), "c": Color(0.86, 0.90, 0.92, 0.55), "s": 1.1, "drag": 1.6, "r": randf() * TAU, "w": randf_range(-2, 2)})
			"crush":
				_chips(at, 4, 3.0)
				_strew(at, 2, false)
			"damp":                                    # рывок сбил раскалённое ядро на ступень: шипит и парит
				var on := aloft(e.p)
				for n in 4: bits.append({"k": SMOKE, "p": on, "v": Vector2.from_angle(randf() * TAU) * randf_range(0.6, 1.6), "t": 0.0, "life": randf_range(0.35, 0.6), "c": Color(0.86, 0.90, 0.92, 0.6), "s": randf_range(0.5, 0.8), "drag": 2.0, "r": randf() * TAU, "w": randf_range(-2, 2)})
			"lit": _ring(at, 0.9, EMBER, 0.3)
			"blast":
				var arms := [0.0, 0.0, 0.0, 0.0]                  # сколько клеток накрыло в каждую сторону
				for c: int in e.cells:
					var d := at_cell(c) - at
					if d.x > 0.1: arms[0] = maxf(arms[0], d.x)
					elif d.x < -0.1: arms[1] = maxf(arms[1], -d.x)
					elif d.y > 0.1: arms[2] = maxf(arms[2], d.y)
					elif d.y < -0.1: arms[3] = maxf(arms[3], -d.y)
					_smoke(at_cell(c), 1, 0.9)
				jets.append({"p": at, "arms": arms, "t": 0.0})
				_shards(at, 7, Color("c57a4c"), Vector2.from_angle(randf() * TAU))
				_scar(at, 1.7)
				shake = maxf(shake, 0.12)
			"clash":                                   # чем сильнее ядра, тем громче сшибка
				var n: int = e.power if e.p == me or e.q == me else 1      # чужая сшибка - короткий лязг
				if e.win >= 0: _ring(at, 2.3, TEAM[e.win], 0.42)      # чьё ядро пробило
				if int(sim.rules.rim) > 0:                 # пластины обоих сработали: горят над бойцами и гаснут
					_shards(at, 9, STEEL, Vector2.from_angle(randf() * TAU))
					for id: int in [e.p, e.q]: burnt[id] = 1.0
				_spray(at, 14 + 8 * n, 8.0 + 3.0 * n, BONE)
				_spray(at, 7 * n, 6.0 + 2.0 * n, hot(n))
				_ring(at, 1.8 + 0.8 * n, BONE, 0.28 + 0.08 * n)
				_ring(at, 1.0 + 0.5 * n, hot(n), 0.22 + 0.05 * n)
				bursts.append({"p": at, "a": clock * 7.0, "s": 1.7 + 0.8 * n, "t": 0.0, "life": 0.14 + 0.04 * n, "c": hot(n)})
				shake = maxf(shake, 0.05 + 0.05 * n)
				quakes.append({"p": at, "t": 0.0, "k": 0.35 * n})
				if e.p == me or e.q == me:                 # твоя сшибка: дёргает и тебя
					punch = maxf(punch, 0.025 + 0.012 * n)
					punch_at = at
			"rim": shine_[e.p] = 1.0
			"whiff":                                   # полный бросок в пустоту: ядро вбилось, цепь дёрнула хозяина
				_scar(at, 1.2, CRATER)
				_smoke(at, 3, 0.9)
				_shards(at, 5, Color("8b8590"), Vector2.from_angle(randf() * TAU))
				_ring(cur[e.p], 1.5, BONE, 0.35)
				if e.p == me: kick_v += (at - cur[e.p]).normalized() * 2.6
			"rested": _ring(at, 1.2, WEARY, 0.3)
			"burst":                                   # перекованное ядро взорвалось: круг ровно того размера, что в прицеле
				var r: float = e.r / float(Weight.U)
				_ring(at, r, BONE, 0.30)
				_ring(at, r * 0.7, EMBER, 0.24)
				_spray(at, 20, 11.0, EMBER)
				_smoke(at, 4, 1.2)
				_scar(at, 1.7)
				bursts.append({"p": at, "a": randf() * TAU, "s": r * 1.6, "t": 0.0, "life": 0.13, "c": hot(2)})
				quakes.append({"p": at, "t": 0.0, "k": 0.5})
				shake = maxf(shake, 0.10)
			"forge":                                   # боец собран: видно всем
				_ring(at, 3.0, TINT[e.kind], 0.6)
				_ring(at, 1.8, BONE, 0.4)
				_spray(at, 26, 9.0, TINT[e.kind])
				flash[e.p] = 1.0
				shake = maxf(shake, 0.08)
			"boom":                                    # перестрелка дошла до третьей силы: взрыв, без урона
				_ring(at, 4.6, BONE, 0.55)
				_ring(at, 3.0, EMBER, 0.42)
				_spray(at, 34, 15.0, EMBER)
				_smoke(at, 3 if sim.rules.block else 7, 1.2 if sim.rules.block else 1.7)      # дым не закрывает бойцов
				_scar(at, 2.4)
				bursts.append({"p": at, "a": 0.4, "s": 3.6, "t": 0.0, "life": 0.22, "c": hot(3)})
				quakes.append({"p": at, "t": 0.0, "k": 1.2})
				punch = maxf(punch, 0.05)
				punch_at = at
				shake = maxf(shake, 0.30)
			"perfect":
				var precise: bool = bool(e.get("precise", true))
				var col := Color("ceffff") if precise else Color("76a8bc")
				_ring(at, 1.65 if precise else 1.15, col, 0.32)
				_spray(at, 18 if precise else 8, 8.0 if precise else 4.5, col)
				if precise:
					bursts.append({"p":at, "a":0.0, "s":1.2, "t":0.0, "life":0.17, "c":col})
					if sim.rules.block:
						_ring(cur[e.p], 2.4, BONE, 0.40)
						parry[e.p] = 1.0
						if e.p == me:
							punch = maxf(punch, 0.03)
							punch_at = at
			"cancel":
				if e.get("reason", "") == "dash":
					_smoke(pos(e.p), 2, 0.54)
			"block":
				_ring(at, 1.5, Color("cfd8ff"), 0.4)
				_shards(at, 9, Color("aab8ff"), Vector2.from_angle(randf() * TAU))
			"hit" when e.how == "burn":                   # огонь: ни толчка, ни искр удара, только вспышка способности
				flash[e.p] = 1.0
				if e.kill: dim = 1.0 if e.p == me or e.by == me else 0.4
			"hit":
				var d := Vector2(e.dx, e.dy).normalized()
				var force: int = 2 if e.kill else mini(e.get("power", e.dmg) if sim.rules.block else e.dmg, 3) - 1
				if e.how == "guard":                         # сильный пробил блок: щит разлетается
					var turn := sim.players[e.p].face * TAU / Weight.N
					for n in 9: _shards(cur[e.p] + Vector2.from_angle(turn + (n - 4) * 0.22) * 0.72, 1, STEEL, d)
					_ring(at, 1.9, STEEL, 0.36)
					shake = maxf(shake, 0.17 if e.p == me else 0.08 if e.by == me else 0.0)
				if sim.rules.block and force > 0:               # сильный удар прошивает: росчерк насквозь и второй поперёк, если добил
					cuts.append({"p": cur[e.p] + d * 0.35, "a": d.angle(), "s": 2.6 if e.kill else 2.0, "w": 0.42 if e.kill else 0.32, "t": 0.0, "life": 0.24 if e.kill else 0.18, "c": POWER[1]})
					if e.kill: cuts.append({"p": cur[e.p], "a": d.angle() + PI / 2, "s": 1.7, "w": 0.26, "t": 0.0, "life": 0.20, "c": POWER[0]})
					if e.get("power", 0) == 3 and e.how == "fly":      # смертельный: крест во весь экран и волна по полу
						for n in 2: cuts.append({"p": cur[e.p], "a": d.angle() + PI / 4 + n * PI / 2, "s": 3.4, "w": 0.34, "t": 0.0, "life": 0.30, "c": FATAL})
						_ring(at, 4.2, FATAL, 0.5)
						quakes.append({"p": at, "t": 0.0, "k": 1.2})
						shake = maxf(shake, 0.26 if e.p == me or e.by == me else 0.10)
				_spray(at, 9 + 7 * force, 9.0 + 2.0 * force, hot(force + 1), d)
				_shards(cur[e.p], 4 + 3 * force, TEAM[e.p].lerp(Color.WHITE, 0.15), d)
				_ring(at, 1.0 + 0.7 * force, BONE, 0.26 + 0.06 * force)
				flash[e.p] = 1.0
				jolt[e.p] = {"at": prev[e.p], "t": 0.0, "d": d, "k": [0.30, 1.0, 1.55][force]}
				tumble_way[e.p] = 1.0 if randf() < 0.5 else -1.0
				if force > 0 and e.how != "steam": _crack(cur[e.p] + d * 0.25, d.angle(), [0.0, 1.0, 1.75][force], [0, 4, 8][force])
				if e.how != "steam":
					_impact(at, d, force, e.p == me or e.by == me)
					if force > 0 or (sim.players[e.p].hp * 3 <= int(sim.rules.hp) if ring == null else e.shattered): _tear(e.p, d, 2 if force == 2 else 1)
				if e.how != "steam" and force > 0: _spill(cur[e.p], d, 1.0 + 0.75 * force, 4 + 7 * force)
				if e.get("pay", false):                    # расплата: удар по пойманному
					_ring(at, 2.4, BONE, 0.4)
					_spray(at, 12, 11.0, BONE, d)
				if e.kill: dim = 1.0 if e.p == me or e.by == me or sim.players.filter(func(q): return q.alive).size() < 2 else 0.4
			"guard":                                   # блок держит: короткий белый лязг и искры в сторону удара
				var on: Vector2 = cur[e.p]
				var way := (at - on).normalized()
				parry[e.p] = 1.0
				_spray(on + way * 0.72, 12, 8.0, BONE, way)
				_ring(on + way * 0.72, 0.95, STEEL, 0.22)
				if e.p == me or e.q == me: kick_v -= way * 1.4
			"ram_stop":                                # таран упёрся в щит: лязг и искры, таранщика отдаёт назад
				var on: Vector2 = cur[e.p]
				var way: Vector2 = (cur[e.q] - on).normalized()
				parry[e.p] = 1.0
				_spray(on + way * 0.72, 22, 10.0, BONE, way)
				_shards(on + way * 0.72, 5, STEEL, way)
				_ring(on + way * 0.72, 1.5, STEEL, 0.26)
				jolt[e.q] = {"at": prev[e.q], "t": 0.0, "d": way, "k": 0.6}
				if e.p == me or e.q == me: shake = maxf(shake, 0.14)
			"ram_soft":
				_smoke(at, 4, 0.9)
				_ring(at, 1.5, BONE, 0.26)
				flash[e.p] = 0.7
			"bash":                                    # толчок щитом: щит вылетает вперёд и рубит воздух дугой
				var on: Vector2 = cur[e.p]
				var way := Vector2.from_angle(e.a * TAU / Weight.N)
				jabs[e.p] = 1.0
				_spray(on + way * 1.0, 10 if e.hit.is_empty() else 22, 9.0, BONE, way)
				if e.p == me: kick_v += way * (1.0 if e.hit.is_empty() else 2.4)
			"bashed":
				var on: Vector2 = cur[e.p]
				var way: Vector2 = (on - cur[e.by]).normalized()
				_ring(on - way * 0.35, 1.7, BONE, 0.24)
				_ring(on - way * 0.35, 1.0, STEEL, 0.18)
				_shards(on, 7 if e.broke else 4, STEEL, way)
				cuts.append({"p": on - way * 0.45, "a": way.angle() + PI / 2, "s": 1.7, "w": 0.28, "t": 0.0, "life": 0.17, "c": BONE})
				flash[e.p] = 0.7
				jolt[e.p] = {"at": prev[e.p], "t": 0.0, "d": way, "k": 0.6}
				shake = maxf(shake, 0.13 if e.p == me or e.by == me else 0.0)
			"feint":                                   # обман: ядро гаснет облачком, замаха не было
				_smoke(on_side(e.p), 2, 0.5)
			"unshield":                                # щит выбит: три пластины летят в стороны, боец открыт
				var on: Vector2 = cur[e.p]
				var turn := sim.players[e.p].face * TAU / Weight.N
				var own: bool = e.p == me or e.by == me
				for n in 13: _shards(on + Vector2.from_angle(turn + (n - 6) * 0.17) * 0.76, 1, STEEL if n % 3 else BONE, Vector2.from_angle(turn + (n - 6) * 0.30))
				_spray(on, 20, 11.0, BONE)
				_ring(on, 2.7, STEEL, 0.42)
				_ring(on, 1.5, BONE, 0.26)
				cuts.append({"p": on + Vector2.from_angle(turn) * 0.72, "a": turn + PI / 2, "s": 1.9, "w": 0.30, "t": 0.0, "life": 0.20, "c": BONE})
				quakes.append({"p": on, "t": 0.0, "k": 0.7 if own else 0.3})
				shake = maxf(shake, 0.20 if e.p == me else 0.12 if own else 0.03)
				flash[e.p] = 0.8
			"mending":
				_spray(at, 4, 3.0, BONE)
			"mended":                                  # броня срослась
				_ring(at, 2.0, BONE, 0.5)
				_ring(at, 1.2, TINT[0], 0.4)
				_spray(at, 18, 6.0, BONE)
				flash[e.p] = 0.8
			"slam":                                    # впечатался в колонну, кованый ящик или борт
				var d := Vector2(e.dx, e.dy)
				var hard := clampf(e.v / 3000.0, 0.25, 1.3)
				_scar(at + d * 0.45, 0.9 + 0.7 * hard, CRATER)
				_smoke(at + d * 0.3, 3, 0.9)
				_shards(at + d * 0.35, int(6 * hard) + 2, Color("8b8590"), -d)
				_spray(at + d * 0.35, int(8 * hard), 6.0, BONE, -d)
				kick_v += d * 3.0 * hard * (1.0 if e.p == me else 0.5)
				shake = maxf(shake, 0.10 * hard)
				if hard > 0.6: quakes.append({"p": at + d * 0.5, "t": 0.0, "k": 0.6 * hard})
			"ruin":                                    # край обвалился: плиты уходят вниз не разом, а волной
				for n: int in e.cells.size():
					var c: int = e.cells[n]
					slabs.append({"c": c, "t": -randf() * 0.40, "w": randf_range(-0.8, 0.8)})
					if n % 5 == 0: _shards(at_cell(c), 3, Color("8b8590"), Vector2.from_angle(randf() * TAU))
					if n % 4 == 0: _smoke(at_cell(c), 1, 1.3)
				shake = maxf(shake, 0.20)
				layers.litter.queue_redraw()
				_shore()
			"wreck" when e.get("deep", false):         # ушёл вниз вместе с плитой
				lost.append({"p": at, "id": e.p, "t": 0.0, "r": sim.players[e.p].face * TAU / Weight.N})
				_ring(at, 2.6, DEEP[int(sim.rules.arena)], 0.5)
			"wreck":                                   # тело остановилось: доспех разлетается
				_shards(at, 16, TEAM[e.p], Vector2.RIGHT.rotated(randf() * TAU))
				_shards(at, 9, Color(0.5, 0.47, 0.5), Vector2.LEFT.rotated(randf() * TAU))
				_smoke(at, 6, 1.4)
				_spray(at, 18, 10.0, EMBER)
				_ring(at, 2.8, BONE, 0.5)
				_scar(at, 2.1, CRATER)
				_tear(e.p, Vector2.RIGHT.rotated(randf() * TAU), 2)
				gone[e.p] = at
				quakes.append({"p": at, "t": 0.0, "k": 0.8})
				shake = maxf(shake, 0.20)
			"out":
				_ring(at, 3.4, BONE, 0.45)
				_spray(at, 14, 12.0, EMBER)
				if ring == null and _dry(at): stamps.append({"p": at, "t": 0.0, "r": randf() * TAU, "s": 2.3 if e.p == me or e.by == me else 1.6})
			"pick":                                    # усиление видно всем: вспышка его цвета и искры к бойцу
				_ring(at, 1.9, TINT[e.kind], 0.45)
				_ring(at, 1.0, BONE, 0.25)
				_spray(at, 14, 6.0, TINT[e.kind])
				flash[e.p] = maxf(flash[e.p], 0.5)
			"dropped": _smoke(at, 2, 0.7)

func _scar(at: Vector2, s: float, kind := SCAR) -> void:
	scars.append({"p": at, "s": s, "r": randf() * TAU, "t": 0.0, "k": kind})
	if scars.size() > (26 if PC else 9): scars.pop_front()

# ---------- кадр ----------
var motion_scale := 1.0
var reduce_flashes := false # Optional PC accessibility; original default remains intact.
func pulse(rate:float,offset:=0.0)->float:
	return 0.0 if tactical and reduce_flashes else sin(clock*rate+offset)
func safe_alpha(p:Weight.Player)->float:
	if p.safe==0 or p.safe>(p.safe_all if sim.rules.block else int(sim.rules.safe))-8:return 1.0
	if tactical and reduce_flashes:return 0.72
	return 0.55 if (p.safe/5)%2 else 1.0

## Режим компьютерной версии: вся тактическая площадка в кадре, независимо от положения мыши.
## Переключает HUD по фактическому способу управления; геометрия симуляции не меняется.
var tactical := PC and not OS.has_feature("editor")
var _last_tactical := false
var bare := false                # поверх поля ничего не лежит: повтор боя занимает всё своё окно
# ПК: исходный крупный план с возможностью мгновенно увидеть всю арену.
var close_camera := true
var tutorial_space := false

## Где на экране идёт бой. Большое поле - во весь экран; маленькое целиком помещается между лицами и кнопками.
func _combat_box() -> Rect2:
	if not tactical or clean or bare or lens.size.x > 0 or roams(): return box
	return Rect2(box.position.x + 10.0, box.position.y + 78.0, maxf(1.0, box.size.x - 20.0), maxf(1.0, box.size.y - 78.0 - 92.0))

func _process(dt: float) -> void:
	if sim == null:
		return
	clock += dt
	_jigging()
	epic.pass_time(dt)
	magic.age(dt)
	shake = maxf(0, shake - dt * (0.25 + shake * 3.0))
	for i in sim.PLAYERS:
		flash[i] = maxf(0, flash[i] - dt * 5.0)
		shine_[i] = maxf(0, shine_[i] - dt * 3.0)
		burnt[i] = maxf(0, burnt[i] - dt * 1.7)
		parry[i] = maxf(0, parry[i] - dt * 6.0)
		if jabs.has(i): jabs[i] = maxf(0.0, jabs[i] - dt * 5.0)
		ebb[i] = move_toward(ebb[i], sim.players[i].hp, dt * (3.2 if flash[i] <= 0.0 else 0.0)) if ebb[i] > sim.players[i].hp else float(sim.players[i].hp)
		if not jolt[i].is_empty():
			jolt[i].t += dt
			if jolt[i].t > 0.45: jolt[i] = {}
		var p := sim.players[i]
		var fast := sqrt(p.kx * p.kx + p.ky * p.ky)
		if (p.alive or p.wreck > 0) and fast > 700: tumble[i] += dt * tumble_way[i] * minf(22.0, fast / 110.0)
		else: tumble[i] = lerp_angle(tumble[i], 0.0, minf(1.0, dt * 12.0))
		turned[i] = lerp_angle(turned[i], p.way() * TAU / Weight.N, 1.0 - exp(-dt * 26.0))
	for q: Dictionary in quakes: q.t += dt
	if not quakes.is_empty():
		quakes = quakes.filter(func(q): return q.t < 0.55)
		layers.blocks.queue_redraw()
	for q: Dictionary in cuts: q.t += dt
	cuts = cuts.filter(func(q): return q.t < q.life)
	for q: Dictionary in bursts: q.t += dt
	bursts = bursts.filter(func(q): return q.t < q.life)
	for q: Dictionary in stamps: q.t += dt
	stamps = stamps.filter(func(q): return q.t < 1.5)
	for q: Dictionary in junk:
		q.t += dt
		if q.t < 0.55:
			q.p += q.v * dt
			q.v *= maxf(0.0, 1.0 - 4.0 * dt)
			q.r += q.w * dt * (1.0 - q.t / 0.55)
	junk = junk.filter(func(q): return q.t < 14.0)
	for q: Dictionary in slabs: q.t += dt
	slabs = slabs.filter(func(q): return q.t < 1.1)
	for q: Dictionary in lost: q.t += dt
	lost = lost.filter(func(q): return q.t < 0.8)
	for q: Dictionary in ghosts: q.t += dt
	ghosts = ghosts.filter(func(q): return q.t < 0.22)
	if abyss.visible:
		var drift := Vector2(clock * 5.0, clock * 3.0) / abyss.scale.x / 60.0
		abyss.region_rect.position = Vector2(fposmod(drift.x, abyss.texture.get_width()), fposmod(drift.y, abyss.texture.get_height()))
		if ring != null and decked != ring.tiled:
			decked = ring.tiled
			layers.deck.queue_redraw()
			layers.frost.queue_redraw()
	for q: Dictionary in scuffs: q.t += dt
	scuffs = scuffs.filter(func(q): return q.t < 8.0)
	kick_v += (-kick * 420.0 - kick_v * 24.0) * minf(dt, 0.03)
	kick += kick_v * minf(dt, 0.03)
	punch *= maxf(0.0, 1.0 - 7.0 * dt)
	if punch < 0.001: punch = 0.0
	dim = maxf(0.0, dim - dt * 1.9)
	var dark := Color.WHITE.lerp(Color(0.64, 0.62, 0.68), minf(1.0, dim * 1.1))
	floor_.modulate = dark
	layers.blocks.modulate = dark
	layers.deck.modulate = dark
	layers.frost.modulate = dark                       # полосы опасности не темнеют: по ним уворачиваются
	for b: Dictionary in bits:
		b.t += dt
		b.p += b.v * dt
		b.v *= maxf(0.0, 1.0 - b.drag * dt)
		if b.has("w"): b.r += b.w * dt * maxf(0.0, 1.0 - b.t / b.life)
	var most := 340 if PC else 140                          # потолок частиц: телефоны слабее
	if bits.size() > most: bits = bits.slice(bits.size() - most)
	bits = bits.filter(func(b): return b.t < b.life)
	for r: Dictionary in rings: r.t += dt
	rings = rings.filter(func(r): return r.t < r.life)
	for j: Dictionary in jets: j.t += dt
	jets = jets.filter(func(j): return j.t < 0.5)
	for s: Dictionary in scars: s.t += dt
	for q: Dictionary in cracks: q.t += dt
	if not cracks.is_empty() and cracks[0].t > 7.0: cracks.pop_front()
	for s: Dictionary in spills: s.t += dt
	for i: int in boing.keys():
		boing[i] -= dt * 3.2
		if boing[i] <= 0: boing.erase(i)
	for c in sim.cores:                            # чем сильнее раскручено, тем быстрее кружит
		if c.state == Weight.HOLD:
			whirl[c.id] += dt * [0, 7.0, 11.0, 17.0][sim.level(c.heat)]
			var hotter: int = sim.players[c.by].up[Weight.HEAT]      # жар: с ядра сыплются искры
			if hotter > 0 and randf() < dt * 14.0 * hotter: _spray(aloft(c.id), 1, 3.0, TINT[1], Vector2.from_angle(whirl[c.id] + PI / 2))
	# камера подбирается к полю, когда край рушится
	var want := Rect2(sim.x0, sim.y0, sim.x1 - sim.x0, sim.y1 - sim.y0)
	want = Rect2(want.position / Weight.U, want.size / Weight.U)
	if ring != null: want = Rect2(ring.island).grow(0.35 if tactical and not clean else 1.0)
	var follow := roams()
	if follow:
		var p := sim.players[me]
		var on := Vector2.from_angle(p.aim * TAU / Weight.N) if not tactical and p.alive and p.core >= 0 and p.aim >= 0 else Vector2.ZERO
		if tactical and gaze.is_finite() and p.alive: on = (gaze * 0.13).limit_length(0.85) * motion_scale      # курсор далеко - видно дальше в его сторону
		aim_look = aim_look.lerp(on * 1.3, 1.0 - exp(-dt * (4.5 if tactical else 3.0)))
		want = _window(want)
	# При переключении ввода сразу показываем весь действующий пол. После обвала
	# мягко приближаемся, но не качаем и не двигаем кадр за курсором.
	if tactical != _last_tactical:
		focus = want
		_last_tactical = tactical
	var quick := 1.0 - exp(-dt * (15.0 if sim.pc else 9.0)) if follow and sim.players[me].alive else minf(1, dt * (3.3 if tactical else 1.6))
	focus.position += (want.get_center() - focus.get_center()) * quick
	var mid_ := focus.get_center()
	focus.size = focus.size.lerp(want.size, minf(1, dt * (2.5 if tactical else 1.6)))
	focus.position = mid_ - focus.size / 2
	var area := _combat_box()
	var desktop := tactical and not clean and lens.size.x == 0
	var f := (lens if lens.size.x > 0 else focus).grow(0.0 if follow else (0.65 if desktop else (0.30 if ring != null or sim.x0 == 0 else 0.70)))
	var size := f.size
	var cap := 1.45 * minf(area.size.x / 15.6, area.size.y / 9.6)
	if desktop:
		# Предел 1.7× первоначального масштаба: даже финал островка не превращается в крупный план.
		cap = 1.7 * minf(area.size.x / (sim.W + 1.3), area.size.y / (sim.H + 1.3))
	zoom = minf(minf(area.size.x / size.x, area.size.y / size.y), cap if lens.size.x == 0 and not follow else 1e9)
	var feel := motion_scale * (0.65 if desktop else 1.0)      # на большом экране та же отдача заметнее
	var impulse := punch * feel
	world.scale = Vector2(zoom, zoom) * (1.0 + impulse)
	var off := (Vector2(sin(clock * 71.0), cos(clock * 83.0)) * shake + kick - punch_at * punch) * zoom
	world.position = area.get_center() - f.get_center() * zoom + off * feel
	stand = area.get_center() + (pos(me) - f.get_center()) * zoom
	if lens.size.x == 0 and not follow and not desktop: world.position.x -= minf(26.0 if ring == null else 34.0, (box.size.x - f.size.x * zoom) * 0.10)
	if lens.size.x == 0 and not follow and not desktop: world.position.y -= minf(56.0, maxf(0.0, box.size.y - f.size.y * zoom - 90.0) * 0.35)
	plant.tick()
	for n: String in layers:                       # ящики перерисовываются, только когда меняются
		if n != "blocks" and n != "frost" and n != "deck" and n != "litter": layers[n].queue_redraw()
	if drawn != sim.changed:
		drawn = sim.changed
		layers.blocks.queue_redraw()
		layers.frost.queue_redraw()

## На большом поле камера едет за бойцом. Для съёмки и заставки видно всё.
func roams() -> bool: return sim.W > 15 and ring == null and not clean and (not tactical or close_camera)

## Окно камеры в клетках. Площадь на всех экранах примерно одна, чтобы планшет не видел больше телефона.
func _window(floor__: Rect2) -> Rect2:
	var area := _combat_box() if tactical else box
	var wide := area.size.x / maxf(1.0, area.size.y)
	var high := clampf(sqrt(158.0 / wide), 7.8, 10.2) if tactical else clampf(sqrt(222.0 / wide), 10.2, 13.6)
	var size := Vector2(high * wide, high)
	var p := sim.players[me]
	if not p.alive: return _fit(floor__.grow_individual(0.5, 1.35, 0.5, 0.6) if tactical else floor__.grow(0.5), wide)                       # выбыл: видно, кто остался
	var room := floor__.grow_individual(0.9, 1.35, 0.9, 1.5) if tactical else Rect2(floor__.position - Vector2(2.9, 1.1), floor__.size + Vector2(7.2, 3.8)) # на компьютере: чтобы у края поля бойца не закрывали лица и кнопки
	var small := maxf(room.size.x / size.x, room.size.y / size.y)              # остался островок: подъехать ближе, но не слишком
	if small < 1.0: size *= maxf(small, 0.72)
	var at := pos(me) + aim_look
	if sim.duel > 0 and not sim.rules.last.is_empty():      # финал: в кадре оба
		for q in sim.players:
			if q.id == me or not q.alive: continue
			var gap: Vector2 = (pos(q.id) - pos(me)).abs() + Vector2(4.5, 4.2)
			var need := maxf(gap.x / size.x, gap.y / size.y)
			size *= clampf(need, 1.0, 1.35)
			at = pos(me).lerp(pos(q.id), 0.5 if need <= 1.35 else 0.35) + aim_look * 0.5
	for k in 2:
		var lo: float = room.position[k] + size[k] / 2
		var hi: float = room.end[k] - size[k] / 2
		at[k] = clampf(at[k], lo, hi) if lo <= hi else (lo + hi) / 2
	return Rect2(at - size / 2, size)

func _fit(r: Rect2, wide: float) -> Rect2:
	var size := Vector2(maxf(r.size.x, r.size.y * wide), maxf(r.size.y, r.size.x / wide))
	return Rect2(r.get_center() - size / 2, size)

## PC close-camera edge warning. Prefer an actual off-screen path rather
## than a core that will stop at a crate or a visible projectile masking another.
## The simulation and original mobile behavior retain their existing incoming().
func offscreen_threat(p:Weight.Player,visible:Rect2,soon:=110)->int:
	var ignored:=0
	for _n in sim.PLAYERS:
		var i:=sim.incoming(p,soon,ignored)
		if i<0:return -1
		ignored|=1<<i
		var c:=sim.cores[i]
		if visible.has_point(on_screen(ball(i))):continue
		if c.state==Weight.BACK:return i
		var way:=sim.path(c.x,c.y,c.ang,c.power,c.left,c.bounces,c.posts,c.trait_)
		var speed:=Weight.per(sim.speed_of(c))
		if c.posts>0:speed=speed*int(sim.rules.kick)/100
		if _contact(sim,c.by,way,maxi(1,speed),0,p.id,c.posts>0)==p.id:return i
		# A heat-forged core can hit with its final radius even against cover.
		if c.trait_==Weight.HEAT and way.pts[-1].distance_to(Vector2(p.x,p.y))<int(sim.rules.burst)+Weight.PR/2:return i
	return -1

## Где точка поля на экране.
func on_screen(at: Vector2) -> Vector2: return world.position + at * world.scale

var plant := WeightPlant.new(self)    # станки цеха и свет арены
var epic := Epic.new(self)            # великан и события арен
var magic := Show.new(self)           # способности
func _paint_epic(l: Node2D) -> void: epic.over(l)
func _paint_magic(l: Node2D) -> void: magic.over(l)
func _paint_gates(l: Node2D) -> void: epic.gates(l)
const BIG := 1.16
var kit: Texture2D                       # вещи этой арены
enum { BLOCK_, A_, B_, SAFE_, TANK_, TRAP_, HOT_, POST_, WALL_ }
## Вещь этой арены: у каждой лиги свой лист из девяти рисунков.
func thing(l: Node2D, k: int, at: Vector2, rot := 0.0, s := 1.0, col := Color.WHITE, flat := Vector2.ONE) -> void:
	l.draw_set_transform(at, rot, flat * s)
	l.draw_texture_rect_region(kit, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 3) * 320, (k / 3) * 320, 320, 320), col)
const CHIPS: Array[Color] = [Color("5a4844"), Color("c47a4c"), Color("a8835f"), Color("a5805c"), Color("bfe0f2")]      # щепки того, из чего ящики

func put(l: Node2D, k: int, at: Vector2, rot := 0.0, s := 1.0, col := Color.WHITE, flat := Vector2.ONE) -> void:
	l.draw_set_transform(at, rot, flat * s)
	l.draw_texture_rect_region(atlas, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 7) * 320 + 5, (k / 7) * 320 + 5, 310, 310), col)     # поля в 5 px: соседний рисунок не просвечивает

## Круги, дуги и рамки. Встроенные draw_circle, draw_arc и draw_polyline каждый кадр заводят на видеокарте новые буферы,
## и на телефоне это сыплется заминками, поэтому круг - готовый рисунок из атласа, а дуга - короткие отрезки.
static func stamp(l: CanvasItem, tex: Texture2D, k: int, at: Vector2, half: float, col: Color) -> void:
	l.draw_texture_rect_region(tex, Rect2(at.x - half, at.y - half, half * 2, half * 2), Rect2((k % 7) * 320 + 2, (k / 7) * 320 + 2, 316, 316), col)
static func disc(l: CanvasItem, tex: Texture2D, at: Vector2, r: float, col: Color) -> void: stamp(l, tex, DISC, at, r * 0.79 / 0.75, col)
static func hoop(l: CanvasItem, tex: Texture2D, at: Vector2, r: float, col: Color, fat := false) -> void: stamp(l, tex, BAND if fat else HOOP, at, r * 0.79 / (0.72 if fat else 0.735), col)
static func arc(l: CanvasItem, at: Vector2, r: float, a0: float, a1: float, col: Color, w: float, n := 12) -> void:
	var u := Vector2.from_angle(a0) * r
	var over := (a1 - a0) / n * w * 0.25                # отрезки чуть заходят друг на друга: снаружи нет щелей
	for k in n:
		var v := Vector2.from_angle(a0 + (a1 - a0) * (k + 1) / n) * r
		var d := (v - u).normalized() * absf(over)
		l.draw_line(at + u - d, at + v + d, col, w)
		u = v
static func frame(l: CanvasItem, r: Rect2, col: Color, w: float) -> void:
	l.draw_rect(Rect2(r.position.x - w / 2, r.position.y - w / 2, r.size.x + w, w), col)
	l.draw_rect(Rect2(r.position.x - w / 2, r.end.y - w / 2, r.size.x + w, w), col)
	l.draw_rect(Rect2(r.position.x - w / 2, r.position.y + w / 2, w, r.size.y - w), col)
	l.draw_rect(Rect2(r.end.x - w / 2, r.position.y + w / 2, w, r.size.y - w), col)

## Плита над провалом: чугунный борт, пол арены по клеткам, светлая кромка там, где дальше пусто.
func _paint_deck(l: Node2D) -> void:
	if ring == null: return
	l.draw_set_transform(Vector2.ZERO)
	var tex := floor_.texture
	var px := tex.get_size() / Vector2(15, 9)
	for part in 4:
		for i in ring.tiles.size():
			if ring.tiles[i] == 0: continue
			var c := Vector2(i % sim.W, i / sim.W)
			match part:
				0: l.draw_rect(Rect2(c + Vector2(0.17, 0.22), Vector2.ONE).grow(0.08), Color(0, 0, 0, 0.55))
				1:
					l.draw_rect(Rect2(c, Vector2.ONE).grow(0.13), Color("0c090b"))
					l.draw_rect(Rect2(c, Vector2.ONE).grow(0.09), Color("574c50"))
				2: l.draw_texture_rect_region(tex, Rect2(c, Vector2.ONE), Rect2(c * px + Vector2(0.5, 0.5), px - Vector2.ONE))
				3:
					for d in Weight.DIRS:
						if ring.deck(int(c.x) + d.x, int(c.y) + d.y): continue
						var m := c + Vector2(0.5, 0.5) + Vector2(d) * 0.44
						var n := Vector2(d).orthogonal() * 0.5
						l.draw_line(m - n, m + n, Color(0.03, 0.02, 0.03, 0.45), 0.12)
						m += Vector2(d) * 0.07
						l.draw_line(m - n, m + n, Color("c9b6a6"), 0.05)

## Под плитой: сорвавшиеся куски и бойцы уходят в глубину.
func _paint_below(l: Node2D) -> void:
	if slabs.is_empty() and lost.is_empty(): return
	var tex := floor_.texture
	var px := tex.get_size() / Vector2(15, 9)
	var deep: Color = DEEP[int(sim.rules.arena)]
	for q: Dictionary in slabs:
		var k: float = maxf(0.0, q.t / 1.1)
		var c := Vector2(q.c % sim.W, q.c / sim.W)
		l.draw_set_transform(c + Vector2(0.5, 0.5) + Vector2(0.1, 0.16) * k, q.w * k, Vector2.ONE * (1.0 - 0.55 * k))
		l.draw_texture_rect_region(tex, Rect2(-0.5, -0.5, 1, 1), Rect2((c - _inlay()) * px, px), Color(1.0 - 0.75 * k, 1.0 - 0.8 * k, 1.0 - 0.8 * k, minf(1.0, (1.0 - k) * 3.0)))
	for q: Dictionary in lost:
		var k: float = q.t / 0.8
		if k < 0.5:
			var small := 0.62 - 0.5 * k
			var col := Color(1.0 - k, 0.9 - k, 0.9 - k)
			Heroes.man(l, cast[q.id], Heroes.STAND, q.p, q.r + 5.0 * k, small * 1.1, col, TEAM[q.id])
		var out := clampf((q.t - 0.16) / 0.5, 0, 1)
		if out > 0: put(l, SPLASH, q.p, q.r, 0.35 + 1.15 * sqrt(out), Color(deep, 1.0 - out))
	l.draw_set_transform(Vector2.ZERO)

func _slick(l: Node2D, i: int) -> void:
	l.draw_set_transform(at_cell(i), PI / 2 * ((i * 7 + i / 15) % 4))
	l.draw_texture_rect_region(kit if int(sim.rules.arena) == 4 or int(sim.rules.arena) < 0 else sheet("rich/kit_4"), Rect2(-0.505, -0.505, 1.01, 1.01), Rect2(320 + 160 - 103, 640 + 160 - 103, 206, 206), Color(0.98, 1.0, 1.04))
func _paint_frost(l: Node2D) -> void:
	if int(sim.rules.arena) == 4 and sim.omens > 0: epic.holes(l)
	for i: int in sim.ice:                           # лёд: светлые плиты, по краю кромка
		if sim.cells[i] == Weight.FREE: _slick(l, i)      # под ящиком не видно
	l.draw_set_transform(Vector2.ZERO)
	for i: int in sim.ice:
		for n in 4:
			var d := Vector2(Weight.DIRS[n])
			var j := Vector2i(i % sim.W, i / sim.W) + Weight.DIRS[n]
			if j.x < 0 or j.x >= sim.W or j.y < 0 or j.y >= sim.H or sim.ice.has(j.y * sim.W + j.x): continue
			var c := at_cell(i) + d * 0.485
			var s := d.orthogonal() * 0.5
			l.draw_line(c - s, c + s, Color("161415"), 0.05)
	l.draw_set_transform(Vector2.ZERO)

## Есть ли тут пол: следы и брызги над провалом не держатся и падают вместе с плитой.
func _dry(at: Vector2) -> bool:
	return ring.deck(floori(at.x), floori(at.y)) if ring != null else sim.x0 == 0 or sim.inside(int(at.x * Weight.U), int(at.y * Weight.U))

func _paint_ground(l: Node2D) -> void:
	l.draw_set_transform(Vector2.ZERO)
	for q: Dictionary in scuffs:
		if not _dry(q.a) or not _dry(q.b): continue
		var a := clampf((8.0 - q.t) / 3.0, 0, 1)
		var s: Vector2 = (q.b - q.a).normalized().orthogonal() * 0.2
		for m: Vector2 in [s, -s]:
			l.draw_line(q.a + m, q.b + m, Color(0.92, 0.98, 1.0, 0.55 * a) if q.ice else Color(0.03, 0.02, 0.03, 0.55 * a), q.w)
	epic.ground(l)
	for i: int in sim.grates:
		if sim.cells[i] != Weight.FREE: continue
		thing(l, TRAP_, at_cell(i), 0, 1.0)
	for q: Dictionary in stamps:                     # выбит: на полу вспыхивает красный круг с заставки
		var k: float = minf(1.0, q.t / 0.09)
		var size: float = q.s * (0.35 + 0.65 * k + 0.10 * sin(k * PI)) * (1.0 + 0.05 * q.t)
		l.draw_set_transform(q.p, q.r, Vector2(size, size))
		l.draw_texture_rect(seal, Rect2(-1, -1, 2, 2), false, Color(1, 1, 1, clampf((1.5 - q.t) / 0.6, 0, 1)))
	for s: Dictionary in spills:                     # шлёпается за десятую секунды и остаётся до конца боя
		if not _dry(s.p) or not _dry(s.p + Vector2.from_angle(s.a) * 0.42 * s.s): continue
		var k: float = minf(1.0, 0.45 + s.t / 0.10)
		put(l, s.k, s.p, s.a, s.s * k, Color(SPILL, 0.88), Vector2(1, s.f))
	_paint_cracks(l)
	for s: Dictionary in scars:
		if _dry(s.p): put(l, s.k, s.p, s.r, s.s, Color(1, 1, 1, clampf(12.0 - s.t, 0, 0.9)))
	for q: Dictionary in junk:                      # сорванная броня лежит на полу
		if q.t >= 0.55 and not _dry(q.p): continue
		var up: float = maxf(0.0, 1.0 - q.t / 0.55)
		put(l, SHADOW, q.p + Vector2(0.05, 0.07) * (1.0 + 4.0 * up), q.r, 0.42, Color(1, 1, 1, 0.8))
		if q.t >= 0.55: put(l, q.k, q.p, q.r, 0.93, Color(q.c.darkened(0.25), minf(1.0, 14.0 - q.t)))
	for i in gone:
		if _dry(gone[i]): Heroes.ball(l, balls[i], gone[i] + Vector2(0.12, 0.1), 2.0 + i, 0.9, Color(0.50, 0.47, 0.47), TEAM[i])      # от выбитого остаётся остывшее ядро
	for e: Dictionary in sim.drops:                 # тень подвоза растёт до удара
		var k := clampf(1.0 - e.t / float(Weight.DROP), 0, 1)
		put(l, SHADOW, at_cell(e.c), 0, 0.5 + 0.9 * k, Color(1, 1, 1, 0.5 + 0.5 * k))
	l.draw_set_transform(Vector2.ZERO)

## Всё, что предупреждает: свет от ядер эти цвета не меняет.
func _paint_signals(l: Node2D) -> void:
	if sim.descent != null: _melt(l)
	for i: int in sim.grates:                        # решётка: краснеет от щелей к краям, за миг до пара горит целиком
		if sim.cells[i] != Weight.FREE: continue
		var v := sim.vent(i)
		if v.x == 1:
			put(l, SOLID, at_cell(i), 0, 0.575, Color(0.95, 0.24, 0.08, 0.08 + 0.34 * v.y))
			thing(l, HOT_ if int(sim.rules.arena) != 4 else TRAP_, at_cell(i), 0, 1.0, Color(1.0, 0.55 + 0.45 * v.y, 0.4 + 0.6 * v.y, 0.15 + 0.85 * v.y))
		elif v.x == 2: thing(l, HOT_, at_cell(i), 0, 1.0 if int(sim.rules.arena) != 4 else 0.9 + 0.22 * minf(1.0, v.y * 9.0), Color(1.25, 1.2, 1.15, minf(1.0, 3.0 - 3.0 * v.y)) if int(sim.rules.arena) != 0 else Color(1.35, 1.5, 1.3, minf(1.0, 3.0 - 3.0 * v.y)))
	if ring != null:
		for i: int in ring.doom:                       # плита краснеет, трескается и падает
			var k: float = 1.0 - ring.doom[i] / float(sim.rules.glow)
			var on: float = 0.16 + 0.42 * k + 0.12 * pulse(7.0 + 18.0 * k)
			put(l, SOLID, at_cell(i), 0, 0.625, Color(0.95, 0.22, 0.06, on))
			put(l, RIFT, at_cell(i), PI / 2 * (i % 4), 1.0, Color(1.0, 0.75, 0.45, k))
	var fear := _dying()
	if fear > 0:
		var on := 0.16 + 0.42 * fear + 0.12 * pulse(7.0 + 18.0 * fear)
		var next: Vector2i = sim.PRESS[sim.phase + 1]
		for y in range(sim.y0 / Weight.U, sim.y1 / Weight.U):
			for x in range(sim.x0 / Weight.U, sim.x1 / Weight.U):
				if x >= next.x and x < sim.W - next.x and y >= next.y and y < sim.H - next.y: continue
				var i := y * sim.W + x
				put(l, SOLID, at_cell(i), 0, 0.625, Color(0.95, 0.22, 0.06, on))
				put(l, RIFT, at_cell(i), PI / 2 * (i % 4), 1.0, Color(1.0, 0.75, 0.45, fear))
	for q: Dictionary in ghosts: Heroes.man(l, cast[q.id], Heroes.RUN_A, q.p, q.r, MAN_NOW, Color(TEAM[q.id].lightened(0.2), 0.42 * (1.0 - q.t / 0.22)), Color.WHITE)
	for i: int in sim.lit:                          # куда ударят струи: чем ближе взрыв, тем чаще мигает
		var t: int = sim.lit[i].t
		var k := 1.0 - clampf(t / float(sim.rules.fuse), 0, 1)
		var on := 0.22 + 0.34 * k + 0.10 * pulse(6.0 + 22.0 * k * k)      # чем ближе взрыв, тем ярче и чаще
		for c: int in sim.cross(i):
			if c != i: put(l, SOLID, at_cell(c), 0, 0.575, Color(0.95, 0.30, 0.10, on))
	for e: Dictionary in sim.drops:
		var k := clampf(1.0 - e.t / float(Weight.DROP), 0, 1)
		l.draw_set_transform(at_cell(e.c), 0, Vector2.ONE)
		frame(l, Rect2(-0.46, -0.46, 0.92, 0.92), Color(BONE, 0.25 + 0.3 * k), 0.03)
	var due: int = sim.rules.chest - sim.tick          # сюда упадёт сундук: рамка и растущая тень
	if sim.rules.chest > 0 and due > 0 and due <= Weight.FALL and sim.duel == 0:
		var k := 1.0 - due / float(Weight.FALL)
		put(l, SHADOW, at_cell(sim.HUB), 0, 0.6 + 1.5 * k * k, Color(1, 1, 1, 0.4 + 0.6 * k))
		l.draw_set_transform(at_cell(sim.HUB), 0, Vector2.ONE)
		frame(l, Rect2(-0.5, -0.5, 1, 1).grow(0.12 * (1.0 + sin(clock * 9.0)) * 0.5), Color("f0d596"), 0.07)
		arc(l, Vector2.ZERO, 1.05, -PI / 2, -PI / 2 + TAU * k, Color("f0d596"), 0.09, 36)
	for i: int in sim.forges: _shop(l, i)
	epic.signals(l)
	magic.floor_(l)
	_lanes(l)
	l.draw_set_transform(Vector2.ZERO)
	var p := sim.players[me]
	if p.alive and not clean: hoop(l, atlas, pos(me), 0.62 if tactical else 0.60, Color(1, 1, 1, 0.85), true)      # свой боец всегда стоит в белом круге
	for it: Dictionary in sim.items:
		var can: bool = clean or not p.alive or sim.wants(p, it.kind)
		var grow := 1.0 + 0.5 * maxf(0, 1.0 - it.t / 9.0)
		var a := 1.0 if can else 0.4
		put(l, ICON[it.kind], Vector2(it.x, it.y) / Weight.U, 0, (0.98 + 0.05 * sin(clock * 5.0 + it.x)) * grow, Color(1, 1, 1, a))
	l.draw_set_transform(Vector2.ZERO)

## Первый контакт на тиках полёта при текущей расстановке. Учитываем радиус,
## конец защиты и ускорение о тумбу. Для опасности проверяем игрока отдельно,
## ведь стоящий перед ним соперник может уйти с линии.
static func aim_target(s: Weight, owner: Weight.Player, way: Dictionary, power: int, only := -1) -> int:
	if owner.core < 0: return -1
	var wait := maxi(0, s.rules.wind - s.cores[owner.core].wound)
	return _contact(s, owner.id, way, Weight.per(s.rules.fly[power - 1]), wait, only)

static func _contact(s: Weight, by: int, way: Dictionary, speed: int, wait: int, only := -1, boosted := false) -> int:
	var pts: PackedVector2Array = way.pts
	var elapsed := 0.0
	const R := Weight.CR + Weight.PR
	for k in range(1, pts.size()):
		var edge := pts[k] - pts[k - 1]
		var length := edge.length()
		var dir := edge.normalized()
		var best := 2147483647
		var found := -1
		for q in s.players:
			if q.id == by or not q.alive or q.pull > 0 or (only >= 0 and q.id != only): continue
			var delta := Vector2(q.x, q.y) - pts[k - 1]
			var along := dir.dot(delta)
			var side := dir.cross(delta)
			if absf(side) >= R or along < -R or along > length + R: continue
			var half := sqrt(R * R - side * side)
			var entry := maxf(0.0, along - half)
			var first := maxi(floori(elapsed + entry / speed) + 1, q.safe - wait)
			var at := (first - elapsed) * speed
			# В последний тик ядро ложится на пол до проверки касания.
			if at > length or (k == pts.size() - 1 and at >= length) or at >= along + half: continue
			if first > best: continue
			if first == best:  # тот же порядок, что в _touch
				var order := range(s.PLAYERS).map(func(n: int) -> int: return s.nth_at(s.tick + first + wait, n))
				if order.find(q.id) > order.find(found): continue
			found = q.id
			best = first
		if found >= 0:
			if only < 0:   # Сокращаем только копию пути для отрисовки.
				pts.resize(k + 1)
				pts[k] = pts[k - 1] + dir * ((best - elapsed) * speed)
				way.pts = pts
			return found
		elapsed += length / speed
		if not boosted and not way.springs.is_empty() and k == way.springs[0]:
			var faster: int = speed * s.rules.kick / 100
			# Остаток тика после рикошета ядро долетает со старой скоростью.
			elapsed = ceilf(elapsed) - (ceilf(elapsed) - elapsed) * speed / faster
			speed = faster
	return -1

## Не отмечаем ящик за бойцом, который остановит ядро.
func _along(pts: PackedVector2Array, i: int) -> bool:
	const E := 4700 + Weight.CR + 1
	var center := Vector2(sim.mid(i))
	for k in range(1, pts.size()):
		var a := pts[k - 1] - center
		var b := pts[k] - center
		if minf(a.x, b.x) > E or maxf(a.x, b.x) < -E or minf(a.y, b.y) > E or maxf(a.y, b.y) < -E: continue
		if absf(a.cross(b)) <= E * (absf(a.x - b.x) + absf(a.y - b.y)): return true
	return false

func _lanes(l: Node2D) -> void:
	aim_hit = -1
	var player := sim.players[me]
	var here := Vector2(player.x, player.y)
	for c in sim.cores:
		if c.state == Weight.BACK and not clean and c.by != me and player.alive and me not in c.hurt:
			# Ручной возврат остаётся опасным даже за укрытием.
			var line := PackedVector2Array([ball(c.id) * Weight.U, pos(c.by) * Weight.U])
			if Geometry2D.get_closest_point_to_segment(here, line[0], line[1]).distance_to(here) < Weight.U:
				_lane(l, line, Color("ff3b20"), 0.31, false)
		if c.state != Weight.FLY: continue
		var way := sim.path(c.x, c.y, c.ang, c.power, c.left, c.bounces, c.posts, Weight.DRILLER if c.trick == Trick.DRILL else c.trait_)
		if c.trait_ == Weight.HEAT:
			var speed := Weight.per(sim.speed_of(c))
			if c.posts > 0: speed = speed * int(sim.rules.kick) / 100
			_contact(sim, c.by, way, speed, 0, -1, c.posts > 0)
		way.pts[0] = ball(c.id) * Weight.U
		var important := clean or c.by == me
		if not important:
			for k in range(1, way.pts.size()):
				var near := Geometry2D.get_closest_point_to_segment(here, way.pts[k - 1], way.pts[k])
				if near.distance_to(here) < 1.5 * Weight.U:
					important = true
					break
		if sim.rules.block and not important: continue      # чужие стычки полос на пол не кладут
		_blow(l, way.pts, c.trait_, trace(c.power), 0.20 if important else 0.10)
		_lane(l, way.pts, trace(c.power), 0.36 if important else 0.095, false)
		if way.has("then") and not c.hop: _lane(l, way.then, trace(c.power), 0.36, false)      # нырнёт в люк и выйдет из другого
	for p in sim.players:
		if clean or p.core < 0 or not p.alive or (p.core != p.id and not p.down): continue
		if p.id == me and p.aim < 0 and p.core == me: continue
		var power := sim.level(sim.cores[p.core].heat)
		var mine := p.id == me
		var to := Weight.angle(int(gaze.x * 1000), int(gaze.y * 1000)) if mine and sim.pc and gaze.is_finite() and p.down and not p.late else p.way()
		var way := sim.lane(p, to, power)
		var on := aim_target(sim, p, way, power, -1 if mine else me)
		way.pts[0] = pos(p.id) * Weight.U
		if mine:
			aim_hit = on
			if on >= 0 and way.pts.size() > 1:
				aim_dir = (way.pts[-1] - way.pts[-2]).normalized()
				aim_power = power
			if p.armed > 0:                            # особый бросок: полоса холодная, у веера их три
				for q: int in ([-1, 1] if p.trick == Trick.TRIPLE else []):
					var more_: PackedVector2Array = sim.lane(p, (to + q * Trick.FAN) & (Weight.N - 1), 1).pts
					more_[0] = pos(p.id) * Weight.U
					_lane(l, more_, Show.VOLT, 0.34, true)
				_lane(l, way.pts, Show.VOLT, 0.60 if on >= 0 else 0.45, true)
				if way.has("then"): _lane(l, way.then, Show.VOLT, 0.45, true)
				continue
			_blow(l, way.pts, sim.mark(p, power), trace(power), 0.24)
			_lane(l, way.pts, trace(power), 0.54 if on >= 0 else 0.40, true)
			if way.has("then"): _lane(l, way.then, trace(power), 0.40, true)
			for i: int in way.crates:
				if on < 0 or _along(way.pts, i): marks.append([i, trace(power), true])
			if way.dent >= 0 and on < 0: marks.append([way.dent, trace(power), false])
		else:
			if sim.rules.block:
				if p.core == p.id and sim.cores[p.core].heat > 500: _charge(l, p, to)
			elif on == me: _lane(l, way.pts, Color("ff3b20"), 0.23, false)
			# Бросок может пройти мимо, но задеть игрока краем взрыва.
			if sim.mark(p, power) == Weight.HEAT and player.alive:
				way.pts[0] = Vector2(p.x, p.y)
				aim_target(sim, p, way, power)
				var end: Vector2 = way.pts[-1]
				if end.distance_to(here) < sim.rules.burst + Weight.PR:
					_blow(l, way.pts, Weight.HEAT, Color("ff3b20"), 0.20)

## Чужой сильный удар виден заранее: дорожка до самого конца, красное ползёт по ней от бойца и доходит, когда замах готов.
## Показана, только если проходит рядом с игроком: остальное его не касается. Смертельный замах виден всегда и шире.
func _charge(l: Node2D, p: Weight.Player, to: int) -> void:
	var heat: float = sim.cores[p.core].heat
	var first: float = sim.rules.steps[1]
	var fatal := heat >= first + 600.0
	var way := sim.lane(p, to, 3 if fatal else 2)
	var pts: PackedVector2Array = way.pts
	var here := Vector2(sim.players[me].x, sim.players[me].y)
	if not sim.players[me].alive: return
	var gap := 1e9
	for k in range(1, pts.size()): gap = minf(gap, Geometry2D.get_closest_point_to_segment(here, pts[k - 1], pts[k]).distance_to(here))
	if gap > 1.7 * Weight.U and not fatal: return
	var part := clampf((heat - first) / (float(sim.rules.steps[2]) - first) if fatal else heat / first, 0.0, 1.0)
	var red := FATAL if fatal else Color("ff3b20")
	var half := 0.46 if fatal else 0.33
	var soft := 1.0 if gap <= 1.7 * Weight.U else 0.5
	pts[0] = pos(p.id) * Weight.U
	var all := 0.0
	for k in range(1, pts.size()): all += pts[k].distance_to(pts[k - 1])
	var left := all * part
	l.draw_set_transform(Vector2.ZERO)
	for k in range(1, pts.size()):
		var u := pts[k - 1] / Weight.U
		var v := pts[k] / Weight.U
		var long := u.distance_to(v)
		if long < 0.02: continue
		var n := (v - u).normalized().orthogonal() * half
		if fatal: l.draw_line(u, v, Color(red, 0.13 * soft), half * 2.0)
		l.draw_line(u + n, v + n, Color(red, (0.9 if fatal else 0.55) * soft), 0.07 if fatal else 0.04)
		l.draw_line(u - n, v - n, Color(red, (0.9 if fatal else 0.55) * soft), 0.07 if fatal else 0.04)
		var full := minf(long, left / Weight.U)
		left -= long * Weight.U
		if full <= 0.0: continue
		l.draw_line(u, u + (v - u) * (full / long), Color(red, (0.30 if part < 1.0 else 0.50 + 0.16 * pulse(26.0)) * soft), half * 2.0)

## Ремонтная плита: горячая ждёт побитого, холодная тёмная, по кругу видно, сколько ей греться.
func _shop(l: Node2D, i: int) -> void:
	var at := at_cell(i)
	var hot_ := sim.can_mend(i)
	var need := sim.players[me].alive and sim.players[me].hp < int(sim.rules.hp)      # целому бойцу плита не нужна и взгляд не зовёт
	var a := (1.0 if need else 0.6) if hot_ else 0.16
	if hot_ and not sim.rules.plates.is_empty():      # горячая одна на всю арену: стоит в мятном круге
		arc(l, at, 0.80 + 0.05 * pulse(4.0), 0, TAU, Color("161415", 0.8), 0.15, 36)
		arc(l, at, 0.80 + 0.05 * pulse(4.0), 0, TAU, Color(TINT[0], a), 0.08, 36)
	l.draw_set_transform(at)
	l.draw_rect(Rect2(-0.47, -0.47, 0.94, 0.94), Color("161415", 0.72))
	frame(l, Rect2(-0.42, -0.42, 0.84, 0.84), Color(BONE, a * 0.7), 0.035)
	for k in 4:                                      # уголки крепления
		var c := Vector2(0.44 if k % 2 else -0.44, 0.44 if k > 1 else -0.44)
		l.draw_rect(Rect2(c * 0.95 - Vector2(0.06, 0.06), Vector2(0.12, 0.12)), Color(BONE, a))
	put(l, PLATE, at, 0, 0.80 + (0.05 * pulse(4.0) if hot_ and need else 0.0), Color(1, 1, 1, a))
	l.draw_set_transform(Vector2.ZERO)
	if not hot_ and int(sim.forges[i]) < Weight.NEVER: arc(l, at, 0.30, -PI / 2, -PI / 2 + TAU * clampf(1.0 - (int(sim.forges[i]) - sim.tick) / float(sim.rules.mend[2]), 0.02, 1.0), Color(BONE, 0.5), 0.06, 20)

## Перекованный жар: где ядро остановится, там и взорвётся. Круг показан заранее и своим, и чужим.
func _blow(l: Node2D, pts: PackedVector2Array, trait_: int, col: Color, a: float) -> void:
	if trait_ != Weight.HEAT: return
	l.draw_set_transform(Vector2.ZERO)
	var r: float = sim.rules.burst / float(Weight.U)
	disc(l, atlas, pts[pts.size() - 1] / Weight.U, r, Color(col, a * 0.6))
	hoop(l, atlas, pts[pts.size() - 1] / Weight.U, r, Color(col, minf(1.0, a * 3.0)))

func _lane(l: Node2D, pts: PackedVector2Array, col: Color, a: float, full: bool) -> void:
	l.draw_set_transform(Vector2.ZERO)
	var line := PackedVector2Array()
	for q in pts: line.append(q / Weight.U)
	if line.size() < 2 or (line.size() == 2 and line[0].distance_to(line[1]) < 0.1): return
	for k in line.size() - 1:
		var u := line[k]
		var v := line[k + 1]
		if u.distance_to(v) < 0.02: continue
		var n := (v - u).normalized().orthogonal() * 0.30
		# Полоса остаётся той же ширины: тонкие края показывают опасный коридор,
		# центр не заливает бойцов и препятствия. Дальние броски тише.
		l.draw_line(u, v, Color(col, a * (0.42 if full else 0.34)), 0.60)
		l.draw_line(u, v, Color(col, a * 0.8), 0.045 if a < 0.15 else 0.07)
		if a >= 0.15 or tactical:
			l.draw_line(u + n, v + n, Color(col, minf(1, a * 1.9)), 0.045)
			l.draw_line(u - n, v - n, Color(col, minf(1, a * 1.9)), 0.045)
	if full:                                          # здесь ядро остановится
		disc(l, atlas, line[line.size() - 1], 0.33, Color(col, a * 0.9))
		hoop(l, atlas, line[line.size() - 1], 0.33, Color(col, 0.95), true)

func _paint_light(l: Node2D) -> void:
	if int(sim.rules.arena) == 0:
		for i in sim.cells.size():
			if sim.cells[i] == Weight.CRATE: put(l, GLOW, at_cell(i), 0, 1.75, Color(1.0, 0.20, 0.05, 0.13 + 0.05 * sin(clock * 1.7 + i * 2.1)))
	for i in sim.PLAYERS:
		var c := sim.cores[i]
		if c.live():                                  # раскалённое ядро освещает пол
			var k := sim.level(c.heat) if c.state == Weight.HOLD else c.power
			if sim.rules.block and (k < 2 or c.state == Weight.HOLD): continue      # светится только то, от чего пора уходить
			put(l, GLOW, ball(i), 0, 1.65 + 0.48 * k, Color(hot(k), 0.10 + 0.06 * k))
	for it: Dictionary in sim.items:
		put(l, GLOW, Vector2(it.x, it.y) / Weight.U, 0, 1.1, Color(TINT[it.kind].darkened(0.25), 0.28))
	for i: int in sim.grates:
		var v := sim.vent(i)
		if v.x == 1 and sim.cells[i] == Weight.FREE: put(l, GLOW, at_cell(i), 0, 2.1, Color(1.0, 0.30, 0.10, 0.30 + 0.45 * v.y))
	if sim.chest_hp > 0: put(l, GLOW, at_cell(sim.HUB), 0, 2.4, Color(1.0, 0.78, 0.36, 0.34 + 0.08 * sin(clock * 4.0)))
	for i: int in sim.lit:
		put(l, GLOW, at_cell(i), 0, 2.0, Color(1.0, 0.36, 0.12, 0.35 + 0.1 * pulse(12.0)))

## Волна от удара: ящики подпрыгивают и отшатываются по кругу.
func _sway(at: Vector2) -> Vector3:
	var out := Vector3.ZERO
	for q: Dictionary in quakes:
		var d: Vector2 = at - q.p
		var r := d.length()
		var w: float = exp(-pow((r - q.t * 15.0) / 0.9, 2)) * exp(-r * 0.22) * q.k
		if w < 0.02: continue
		var v := d / maxf(r, 0.1) * w * 0.17
		out += Vector3(v.x, v.y, w * 0.13)
	return out

func _paint_blocks(l: Node2D) -> void:
	for i in sim.cells.size():
		if sim.cells[i] != Weight.FREE and sim.cells[i] != Weight.HOLE: put(l, UNDER, at_cell(i))
	for i in sim.cells.size():
		var k := sim.cells[i]
		if k == Weight.FREE or k == Weight.HOLE: continue
		if k == Weight.PILLAR and not sim.plant.is_empty() and plant.covers(i): continue
		if k == Weight.PILLAR and not sim.boxes.is_empty() and epic.boxed(i): continue
		if k == Weight.PILLAR and not sim.tricks.is_empty() and magic.slab(l, i): continue
		var at := at_cell(i)
		var up := 1.0
		if not quakes.is_empty():
			var w := _sway(at)
			at += Vector2(w.x, w.y)
			up += w.z
		if k == Weight.POST: thing(l, POST_, at, 0, up)
		elif k == Weight.PILLAR: thing(l, BLOCK_, at, 0, up)
		elif k == Weight.IRON: thing(l, SAFE_, at, 0, up)
		elif k == Weight.GATE: put(l, LOCKED, at, 0, up)
		elif k == Weight.CHEST: continue
		elif k == Weight.BOILER or k == Weight.LIT: thing(l, TANK_, at, 0, up)
		else:
			var kind := B_ if (i * 7 + i / 15 * 3) % 5 < 2 else A_
			thing(l, kind, at, 0, up, Color.WHITE.darkened(((i * 13) % 7) * 0.022))
	if not sim.plant.is_empty(): plant.blocks(l)
	epic.blocks(l)
	if sim.chest_hp > 0:                             # чем меньше держит, тем больше трещин
		var hurt: float = 1.0 - sim.chest_hp / float(sim.rules.chest_hp)
		_box(l, at_cell(sim.HUB), 0, 1.30)
		if hurt > 0: put(l, SCAR, at_cell(sim.HUB), 0.4, 0.95, Color(1, 1, 1, 0.5 + 0.5 * hurt))
	l.draw_set_transform(Vector2.ZERO)

func _paint_actors(l: Node2D) -> void:
	if not sim.plant.is_empty(): plant.moving(l)
	for i in sim.PLAYERS:
		var c := sim.cores[i]
		if _shown(c):
			put(l, SHADOW, ball(i) + (Vector2(0.24, 0.3) if c.state == Weight.BACK or c.state == Weight.DRAG else Vector2(0.1, 0.13)), 0, 0.72, Color(1, 1, 1, 0.8))
	for p in sim.players:
		if (p.alive or p.wreck > 0) and p.fall == 0: put(l, SHADOW, pos(p.id) + Vector2(0.12, 0.16), 0, MAN * 1.42)
	for c in sim.cores:                              # цепь всегда идёт к тому, кто держит ядро
		var p := sim.players[c.by]
		if p.alive:
			_rope(l, fist(p.id), ball(c.id), TEAM[p.id], Weight.BACK if p.pull > 0 and c.id == p.id or p.tied > 0 or c.snap else c.state, p.up[Weight.CHAIN] if c.id == p.id else 0)      # подтягивается: цепь натянута
	for i in sim.PLAYERS: if not sim.cores[i].hits(): _core(l, i)
	magic.actors(l)
	for p in sim.players:
		if (p.alive or p.wreck > 0): _man(l, p)
	l.draw_set_transform(Vector2.ZERO)

## Знаки поверх бойцов и ядер: жар ядра, раскрутка, броня, оковы. Светятся сами.
func _paint_signs(l: Node2D) -> void:
	if ring != null and not clean:                   # броня: кольцо убывает и краснеет, у разбитого мигает целиком
		l.draw_set_transform(Vector2.ZERO)
		for p in sim.players:
			if not p.alive or p.fall > 0: continue
			var part := 1.0 - p.crack / 100.0
			var r := 0.72 if p.id == me else 0.62
			if part <= 0.0: hoop(l, atlas, pos(p.id), r + 0.03 * pulse(14.0), Color(1.0, 0.24, 0.10, 0.75 + 0.25 * pulse(14.0)), true)
			else: arc(l, pos(p.id), r, -PI / 2, -PI / 2 + TAU * part, plating(part), 0.075, maxi(3, int(16 * part)))
	for p in sim.players:
		if not p.alive: continue
		if p.forge >= 0: put(l, DIAL, pos(p.id), clock * 0.7, 1.02, Color(TINT[p.forge], 0.55))      # перекован: разорванное кольцо цвета приёма
		if sim.exposed(p) and p.safe == 0:
			l.draw_set_transform(Vector2.ZERO)         # открыт: промахнулся, поверил обману, потерял щит или застрял - сейчас по нему бьют больнее
			var k: float = clampf(maxf(maxf(p.tied / float(sim.rules.whiff), p.gap / maxf(1.0, float(sim.rules.gap))), maxi(p.open, p.snared) / 60.0), 0.05, 1.0)
			for n in 4:
				var a := n * PI / 2 + PI / 4
				var d := Vector2.from_angle(a)
				var at := pos(p.id) + d * (0.86 * bulk(p.id) + 0.12 * pulse(16.0))
				var e := d.orthogonal()
				l.draw_primitive(PackedVector2Array([at - d * 0.13, at + d * 0.45 + e * 0.30, at + d * 0.45 - e * 0.30]), PackedColorArray([INK_]), PackedVector2Array())
				l.draw_primitive(PackedVector2Array([at, at + d * 0.38 + e * 0.19, at + d * 0.38 - e * 0.19]), PackedColorArray([GAPE]), PackedVector2Array())
			arc(l, pos(p.id), 0.74 * bulk(p.id), 0, TAU, INK_, 0.15, 28)
			arc(l, pos(p.id), 0.74 * bulk(p.id), -PI / 2, -PI / 2 + TAU * k, GAPE, 0.08, 28)
	for p in sim.players:                            # на цепи ядро великана: светлая дуга тает двадцать секунд
		if not p.alive or p.titan <= 0: continue
		l.draw_set_transform(Vector2.ZERO)
		arc(l, pos(p.id), 1.14, 0, TAU, Color("161415", 0.75), 0.17, 40)
		arc(l, pos(p.id), 1.14, -PI / 2, -PI / 2 + TAU * maxf(0.02, p.titan / float(sim.rules.titan[0])), BONE if p.titan > 240 or p.titan % 20 > 8 else Color("8a8079"), 0.09, 40)
	for i in sim.PLAYERS: if _shown(sim.cores[i]): _heat(l, i)
	for p in sim.players:
		if sim.rules.block:
			if p.alive and p.tired > 0 and p.tied == 0: _winded(l, p)
			if p.alive and jabs.get(p.id, 0.0) > 0.0: _jab(l, p)
			elif p.alive and p.grab > 0: _aegis(l, p)
			elif p.alive and p.open > 0:                  # блок пробит: пошатывается
				for n in 3: put(l, SPARK, pos(p.id) + Vector2.from_angle(clock * 5.0 + n * TAU / 3) * 0.78, clock * 5.0 + n * TAU / 3 + PI / 2, 0.42, Color(BONE, 0.9))
			if p.alive and p.mend > 0:                     # чинится: зелёный круг замыкается
				arc(l, pos(p.id), 0.90, 0, TAU, Color("161415"), 0.18, 36)
				arc(l, pos(p.id), 0.90, -PI / 2, -PI / 2 + TAU * maxf(0.03, p.mend / float(sim.rules.mend[0])), TINT[0], 0.11, 36)
		elif p.alive and (p.grab > 0 or (p.grab_cd > 0 and p.open > 0)):   # отбор: руки вперёд, после промаха боец открыт
			put(l, RING, pos(p.id), 0, 1.0, Color(0.6, 0.95, 1.0, 0.95) if p.grab > 0 else Color(0.5, 0.45, 0.45, 0.5))
	l.draw_set_transform(Vector2.ZERO)

## Не отдышался после промаха смертельным: под ногами убывает серая дуга, а на плечах висят две складки, как на тяжёлом вдохе.
func _winded(l: Node2D, p: Weight.Player) -> void:
	var at := pos(p.id)
	var breath := sin(clock * 5.2) * 0.5 + 0.5
	arc(l, at, 0.98, PI * 0.2, PI * 0.8, Color("161415", 0.85), 0.15, 12)
	arc(l, at, 0.98, PI * 0.8 - PI * 0.6 * clampf(p.tired / float(int(sim.rules.tire) - int(sim.rules.whiff)), 0.03, 1.0), PI * 0.8, WEARY, 0.09, 12)
	for n: float in [-1.0, 1.0]:
		var a := PI / 2 + n * (1.95 + 0.12 * breath)
		arc(l, at, 0.86 + 0.07 * breath, a - 0.17, a + 0.17, Color("161415", 0.8), 0.13, 5)
		arc(l, at, 0.86 + 0.07 * breath, a - 0.14, a + 0.14, WEARY, 0.07, 5)
	l.draw_set_transform(Vector2.ZERO)
const WEARY := Color("9aa7b4")

const STEEL := Color("bcd6e2")
const SPLINTER := Color("7d8f99")
## Чуть впереди бойца, там, куда он смотрит.
func on_side(i: int) -> Vector2: return cur[i] + Vector2.from_angle(turned[i]) * 0.6

## Толчок: щит летит вперёд целиком и возвращается за пятую секунды.
func _jab(l: Node2D, p: Weight.Player) -> void:
	var k: float = jabs[p.id]
	var a := (gaze.angle() if p.id == me and gaze.is_finite() else turned[p.id]) as float
	var half := float(sim.rules.grab_cone) * TAU / Weight.N
	var r := 0.78 + 0.62 * sin(PI * clampf(1.0 - k, 0.0, 1.0))
	l.draw_set_transform(Vector2.ZERO)
	arc(l, pos(p.id), r, a - half * 0.92, a + half * 0.92, Color("161415"), 0.30, 12)
	arc(l, pos(p.id), r, a - half * 0.88, a + half * 0.88, Color.WHITE if k > 0.45 else STEEL, 0.22 * (0.4 + 0.6 * k), 12)

## Щит блока: дуга ровно той ширины, с которой он держит. Первый миг белая и шире: сейчас ядро останется в руках.
func _aegis(l: Node2D, p: Weight.Player) -> void:
	var at := pos(p.id)
	var a := (gaze.angle() if p.id == me and gaze.is_finite() else turned[p.id]) as float
	var half := float(sim.rules.grab_cone) * TAU / Weight.N
	var now := p.grab > int(sim.rules.grab) - int(sim.rules.catch_ticks[0])
	var r: float = 0.74 * bulk(p.id) + 0.05 * parry[p.id] - (0.14 if p.punch > 0 else 0.0)      # перед толчком щит отводят назад
	var most: int = maxi(1, sim.rules.guard_max)
	var left := most - p.wear
	l.draw_set_transform(Vector2.ZERO)
	if p.grab < 26 and p.grab % 8 > 3: return      # руки устают: щит мигает и сейчас опустится
	arc(l, at, r, a - half - 0.05, a + half + 0.05, Color("161415"), 0.26, 12)
	var each := half * 2.0 / most
	for n in most:                                   # три пластины: сбитая висит тонким обломком
		var from := a - half + n * each + 0.035
		var whole: bool = [1, 0, 2][n] < left if most == 3 else n < left      # последней держится средняя
		if whole: arc(l, at, r, from, from + each - 0.07, Color.WHITE if now or parry[p.id] > 0.3 else STEEL, 0.20 if now else 0.15, 5)
		else: arc(l, at, r - 0.03, from + each * 0.30, from + each * 0.70, SPLINTER, 0.06, 3)
		if whole: disc(l, atlas, at + Vector2.from_angle(from + each / 2 - 0.035) * r, 0.045, Color("161415"))      # заклёпка

## Полоска здоровья над бойцом: по делению на удар, цвет бойца.
func _bars(l: Node2D) -> void:
	l.draw_set_transform(Vector2.ZERO)
	var who := []
	for p in sim.players: if p.alive and p.fall == 0: who.append([p.id, pos(p.id)])
	for q: Array in who + magic.doubles():            # у двойника полоска как у хозяина
		var p := sim.players[q[0]]
		if p.id > 0 and sim.descent != null and p.id == sim.descent.boss: continue      # у босса полоса под часами
		var n: int = p.full if p.full > 0 else int(sim.rules.hp)
		var wide := 1.24 if p.id == me else 1.06
		var high := 0.15 if p.id == me else 0.13
		var at: Vector2 = q[1] + Vector2(-wide / 2, -1.08 - high)
		if at.y < sim.y0 / float(Weight.U) - 1.3: at.y = q[1].y + 0.95
		var col := TEAM[p.id].lightened(0.18)
		if p.id == me: l.draw_rect(Rect2(at, Vector2(wide, high)).grow(0.085), BONE)      # свою видно по светлой рамке
		l.draw_rect(Rect2(at, Vector2(wide, high)).grow(0.045), Color("161415"))
		var w := wide / n
		for k in n:
			var r := Rect2(at + Vector2(k * w + 0.012, 0), Vector2(w - 0.024, high))
			if n < 5: r.size.x = minf(r.size.x, 0.36)      # у слабого врага делений мало, но они не длиннее обычных
			if k < p.hp: l.draw_rect(r, col.lerp(Color.WHITE, flash[p.id]))
			elif k < ebb[p.id]: l.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ebb[p.id] - k, 0, 1), high)), Color("fff6e6"))
			else: l.draw_rect(r, Color("4a4143"))
		_plates(l, p, at + Vector2(0, high + 0.075), wide)

## Без кнопок внизу: под бойцом дуга рывка, пока он копится, слева от полоски здоровья способность и сколько раз осталось.
func _belt(l: Node2D) -> void:
	var p := sim.players[me]
	if not body or not p.alive or p.fall > 0: return
	l.draw_set_transform(Vector2.ZERO)
	var at := pos(me)
	if p.dash_cd > 0:
		var got := clampf(1.0 - p.dash_cd / float(sim.rules.dash_cd), 0.0, 1.0)
		arc(l, at, 1.13, PI * 0.25, PI * 0.75, Color(INK_, 0.8), 0.15, 16)
		if got > 0.03: arc(l, at, 1.13, PI * 0.75 - PI * 0.5 * got, PI * 0.75, BONE, 0.07, 16)
	if p.trick < 0: return
	for n in 2: if Trick.kind(p, n) >= 0: Trick.peek(p, n, _badge.bind(l, p, at, n, p.slot == n))

## Знак способности у бойца: F сверху с зарядами на обе, Q под ней.
func _badge(l: Node2D, p: Weight.Player, at: Vector2, n: int, on: bool) -> void:
	var c := at + Vector2(-0.98, -1.12 + 0.66 * n)
	if at.y - 1.23 < sim.y0 / float(Weight.U) - 1.3: c.y = at.y + 1.0 - 0.66 * n
	var mine := Trick.again(sim, p)
	var can := Trick.can(sim, p) or not mine.is_empty() or on and p.armed > 0
	disc(l, atlas, c, 0.29, INK_)
	hoop(l, atlas, c, 0.27, BONE if can else Color(BONE, 0.3))
	if p.uses > 0 and p.trick_cd > 0: arc(l, c, 0.27, -PI / 2, -PI / 2 + TAU * clampf(1.0 - p.trick_cd / float(sim.rules.trick_wait), 0.02, 1.0), BONE, 0.05, 20)
	magic.icon(l, p.trick, c, 0.22, Color.WHITE if can else Color(0.42, 0.40, 0.44))
	if not mine.is_empty():                          # лежит и ждёт второго F
		hoop(l, atlas, c, 0.34 + 0.03 * pulse(12.0), Show.VOLT, true)
	var most := int(sim.rules.trick_uses)
	if n == 0 and most <= 5: for k in most:
		var q := c + Vector2.from_angle(-PI * 0.75 + (k - (most - 1) / 2.0) * 0.55) * 0.38
		disc(l, atlas, q, 0.075, INK_)
		disc(l, atlas, q, 0.05, Show.VOLT if k < p.uses else Color("5a5256"))

## Насколько боец крупнее обычного на экране.
func bulk(i: int) -> float: return 1.0 + sim.players[i].wide / 4000.0
## Кампания: в место вошёл новый враг.
func _dress(i: int) -> void:
	var p := sim.players[i]
	if p.mob < 0: return
	while cast.size() <= i: cast.append(0)
	while balls.size() <= i: balls.append(0)
	cast[i] = Descent.KIND[p.mob].look
	balls[i] = cast[i]
	if i < ebb.size(): ebb[i] = float(p.hp)

## Расплав: сначала видно, куда выльется, потом лужа остывает от края.
func _melt(l: Node2D) -> void:
	for q: Dictionary in sim.descent.pools:
		var at := Vector2(q.x, q.y) / Weight.U
		var r: float = Descent.POOL_R / float(Weight.U)
		l.draw_set_transform(Vector2.ZERO)
		if q.t < 0:
			var k: float = 1.0 + q.t / float(Descent.POOL_WARN)
			disc(l, atlas, at, r, Color(0.95, 0.24, 0.08, 0.16 + 0.14 * k))
			disc(l, atlas, at, r * k, Color(1.0, 0.42, 0.10, 0.34))
			hoop(l, atlas, at, r, Color("ff5a2c"), true)
			continue
		var left: float = clampf((Descent.POOL_LIFE - q.t) / 60.0, 0.0, 1.0)
		var on: float = minf(1.0, q.t / 7.0) * minf(1.0, 0.25 + left * 1.6)      # остывая, стягивается
		var key: int = q.x * 7 + q.y * 13
		var blob := []                                 # край неровный: середина и восемь натёков
		for n in 8:
			var a: float = n * TAU / 8 + (key >> n & 3) * 0.16
			blob.append([at + Vector2.from_angle(a) * r * on * (0.56 + (key >> n + 3 & 3) * 0.05), r * on * (0.30 + (key >> n + 5 & 3) * 0.045)])
		blob.append([at, r * on * 0.68])
		# остывает цветом и размером, а не прозрачностью: иначе просвечивают круги, из которых сложена
		for b: Array in blob: disc(l, atlas, b[0], b[1] + 0.07, INK_)
		for b: Array in blob: disc(l, atlas, b[0], b[1], Color("3a2320").lerp(Color("d8481a"), left))
		var drift := Vector2(sin(clock * 0.9 + key), cos(clock * 0.7 + key)) * 0.05
		for b: Array in blob: disc(l, atlas, at + (b[0] - at) * 0.66 + drift, b[1] * 0.56, Color("3a2320").lerp(Color("f2832a"), left))
		for n in 3: disc(l, atlas, blob[(key + n * 3) % 8][0].lerp(at, 0.55) + drift * 2.0, (0.15 - n * 0.03) * on, Color("3a2320").lerp(Color("ffd070"), left))
		for n in 2:                                    # пузыри лопаются
			var k := fposmod(clock * 0.9 + n * 0.5 + key % 10 * 0.1, 1.0)
			disc(l, atlas, at + Vector2.from_angle(key % 5 + n * 2.6) * r * 0.5 * on, 0.15 * k * on, Color(Color("ffd070"), left * (1.0 - k * k)))

## Под здоровьем: три пластины щита и круглая пластина ядра. У себя видны всегда, у других - когда что-то сбито: целое кадр не занимает.
func _plates(l: Node2D, p: Weight.Player, at: Vector2, wide: float) -> void:
	var most := int(sim.rules.guard_max)
	var c := sim.cores[p.id]
	var rim := int(sim.rules.rim)
	if most == 0 and rim == 0: return
	if p.id != me and p.wear == 0 and p.bare == 0 and c.rim == 0 and shine_[p.id] <= 0.0: return
	var tall := 0.085
	var each := wide * 0.62 / maxi(1, most)
	l.draw_set_transform(Vector2.ZERO)
	l.draw_rect(Rect2(at, Vector2(each * most, tall)).grow(0.03), Color("161415"))
	for k in most:
		var r := Rect2(at + Vector2(k * each + 0.012, 0), Vector2(each - 0.024, tall))
		l.draw_rect(r, STEEL if p.bare == 0 and k < most - p.wear else Color("4a4143"))
		if p.bare > 0: l.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf((1.0 - p.bare / float(sim.rules.crack_cd)) * most - k, 0, 1), r.size.y)), SPLINTER)
	if rim == 0: return
	var on := at + Vector2(wide - 0.13, tall / 2 + 0.03)
	var hot_: float = burnt[p.id]                    # сработала: вспыхивает и тает, потом собирается по кругу
	var big: float = 0.125 + 0.16 * maxf(0.0, hot_ * 2.0 - 1.0) + 0.06 * shine_[p.id]
	disc(l, atlas, on, big + 0.035, Color("161415"))
	disc(l, atlas, on, big, STEEL.lerp(Color.WHITE, shine_[p.id]) if c.rim == 0 else Color("4a4143").lerp(EMBER.lerp(BONE, hot_), minf(1.0, hot_ * 1.6)))
	if c.rim > 0 and hot_ < 0.5: arc(l, on, big - 0.035, -PI / 2, -PI / 2 + TAU * (1.0 - c.rim / float(rim)), SPLINTER, 0.07, 18)
	disc(l, atlas, on, big * 0.34, Color("161415"))

## Сундук усилений посреди арены: тот же, что дают за победу.
func _box(l: Node2D, at: Vector2, rot: float, z: float, col := Color.WHITE) -> void:
	l.draw_set_transform(at, rot, Vector2(z, z))
	l.draw_texture_rect(sheet("rich/chest"), Rect2(-0.5, -0.5, 1, 1), false, col)

## Правый кулак бойца на экране: отсюда тянется цепь.
func fist(i: int) -> Vector2:
	var pose: int = poses[i][0]
	return stood(i) + (Heroes.FIST[pose] as Vector2).rotated(facing(i) + twist(i)) * MAN_NOW * bulk(i)

## Цепь: звенья через одно цвета хозяина. Натянутая прямая, свободная провисает волной. Усиленная толще.
func _rope(l: Node2D, a: Vector2, b: Vector2, col: Color, state: int, up := 0) -> void:
	l.draw_set_transform(Vector2.ZERO)
	var full := a.distance_to(b) - 0.36                 # до петли ядра
	if full < 0.10: return
	var d := (b - a).normalized()
	var slack := 0.0 if state == Weight.BACK else 0.05 if state == Weight.HOME or state == Weight.HOLD else 0.13
	var n := maxi(1, roundi(full / 0.125))
	var side := d.orthogonal()
	var fat := 1.0 + 0.28 * up
	var pts := PackedVector2Array()
	for i in n + 1:
		var k := float(i) / n
		pts.append(a + d * full * k + side * sin(k * PI) * (sin(k * 9.0 + clock * 7.0) if full > 1.0 else 1.0) * slack)
	for i in n:                                      # обводка и звено одним заходом: соседние не режут друг друга
		var e := (pts[i + 1] - pts[i]) * 0.08
		l.draw_line(pts[i] - e, pts[i + 1] + e, Color("161415"), (0.145 if i % 2 == 0 else 0.10) * fat)
	for i in n:
		var m := pts[i].lerp(pts[i + 1], 0.5)
		var e := (pts[i + 1] - pts[i]) * (0.46 if i % 2 == 0 else 0.52)
		l.draw_line(m - e, m + e, col if i % 2 == 0 else Color("a39d90"), (0.095 if i % 2 == 0 else 0.05) * fat)
		if i % 2 == 0: l.draw_line(m - e * 0.45, m + e * 0.45, Color("161415"), 0.032 * fat)      # просвет в звене

## Ядро выбитого бойца пропадает с поля, как только перестало быть опасным.
func _shown(c: Weight.Core) -> bool: return (sim.players[c.id].alive or c.live())

## Ядро. Тёмное безвредно, цветное бьёт.
func _core(l: Node2D, i: int) -> void:
	var c := sim.cores[i]
	var own := sim.players[i]
	if not _shown(c): return
	var at := ball(i)
	if c.big or (c.state == Weight.HOLD and own.titan > 0 and c.by == i):      # добыто у великана
		epic.shot(l, at, (pos(c.by) - at).angle(), 0.56 * _bulk(c), Color.WHITE)
		return
	var k := sim.level(c.heat) if c.state == Weight.HOLD else c.power
	var big := _bulk(c)
	var way := (fist(c.by) - at).angle()
	if int(sim.rules.rim) > 0 and own.alive: _hoop_of(l, c, at)
	if c.live(): put(l, RIM, at, 0, 1.03 * big, hot(k))
	var fire := Color.TRANSPARENT
	if c.live(): fire = hot(k)
	elif c.warm > 0: fire = Color(hot(c.warm_lv), 0.65 + 0.3 * pulse(20.0))      # раскалено полётом хозяина: светится, но не бьёт
	Heroes.ball(l, balls[i], at, way, big, Color.WHITE if own.alive else Color(0.6, 0.6, 0.6), TEAM[i], fire)
	if own.forge > 0 and own.alive and c.state != Weight.HOLD: put(l, DIAL, at, -clock * 1.3, 0.62, Color(TINT[own.forge], 0.8))

## Пластина на самом ядре: стальной пояс. Сработала - пояса нет, пока не соберётся.
func _hoop_of(l: Node2D, c: Weight.Core, at: Vector2) -> void:
	if c.rim > 0: return
	var r := 0.40 * _bulk(c)
	var k: float = shine_[c.id]
	l.draw_set_transform(Vector2.ZERO)
	arc(l, at, r, 0, TAU, Color("161415"), 0.05, 20)
	arc(l, at, r, 0, TAU, STEEL.lerp(Color.WHITE, k), 0.025 + 0.05 * k, 20)

func _bulk(c: Weight.Core) -> float: return (0.98 if c.state == Weight.HOLD else (1.1 if c.hits() else 0.9)) * (1.0 + 0.07 * sim.players[c.id].up[Weight.HEAT])      # жар: ядро крупнее

func _heat(l: Node2D, i: int) -> void:
	var c := sim.cores[i]
	if _shown(c) and c.state == Weight.HOLD: _dial(l, c, pos(c.by))

## Замах: три деления вокруг бойца, сколько уже накрутил.
func _dial(l: Node2D, c: Weight.Core, mid_: Vector2) -> void:
	var k := sim.level(c.heat)
	if c.state == Weight.HOLD:
		var p := sim.players[c.by]
		var up := Vector2.UP           # у верхнего края деления переезжают под бойца
		var low := not Rect2(0, 0, sim.W, sim.H).has_point(pos(p.id) + up * 0.95)
		l.draw_set_transform(pos(p.id), 0)
		var got: float = c.heat
		if sim.rules.block:                            # первый круг замкнулся - удар сильный, второй, зубчатый, - смертельный; потом тает, пока держишь
			l.draw_set_transform(mid_, 0, Vector2.ONE * bulk(c.by))
			mid_ = Vector2.ZERO
			var first: float = sim.rules.steps[1]
			var part := clampf(got / first, 0, 1)
			var more := clampf((got - first) / (float(sim.rules.steps[2]) - first), 0, 1)
			var rest := 1.0
			if c.id != c.by: rest = sim.players[c.by].keep / float(sim.rules.keep)
			elif more >= 1.0: rest = 1.0 - c.over / float(sim.rules.over)
			arc(l, mid_, 0.82, 0, TAU, Color("161415", 0.85), 0.17, 30)
			if part < 1.0:
				arc(l, mid_, 0.82, -PI / 2, -PI / 2 + TAU * maxf(part, 0.02), BONE, 0.09, maxi(3, int(30 * part)))
				return
			if more >= 1.0 or more < 0.02: arc(l, mid_, 0.82, -PI / 2, -PI / 2 + TAU * maxf(rest, 0.03), FATAL if more >= 1.0 else POWER[1], 0.13 + 0.05 * pulse(18.0), maxi(3, int(30 * rest)))
			else: arc(l, mid_, 0.82, 0, TAU, POWER[1], 0.11, 30)
			if p.tired > 0 and c.id == c.by:                # не отдышался: на месте красных зубьев серые обломки
				for n in 12:
					var d := Vector2.from_angle(-PI / 2 + n * TAU / 12.0)
					l.draw_line(mid_ + d * 0.92, mid_ + d * 1.05, Color("161415"), 0.16)
					l.draw_line(mid_ + d * 0.92, mid_ + d * 1.02, WEARY, 0.09)
				return
			if more < 0.02: return
			var teeth := ceili(12 * more)                  # зубья вырастают по одному и начинают вращаться
			var turn := clock * 2.6 if more >= 1.0 else 0.0
			var tip := 0.34 + (0.05 * pulse(22.0) if more >= 1.0 else 0.0)
			for n in teeth:
				var a := -PI / 2 + n * TAU / 12.0 + turn
				var d := Vector2.from_angle(a)
				var o := d.orthogonal()
				l.draw_colored_polygon(PackedVector2Array([mid_ + d * 0.90 + o * 0.19, mid_ + d * (1.02 + tip), mid_ + d * 0.90 - o * 0.19]), Color("161415"))
				l.draw_colored_polygon(PackedVector2Array([mid_ + d * 0.93 + o * 0.12, mid_ + d * (0.93 + tip), mid_ + d * 0.93 - o * 0.12]), FATAL if more >= 1.0 else FATAL.lerp(POWER[1], 0.45))
			return
		stamp(l, atlas, GAUGE, Vector2.ZERO, 0.9875 * (-1.0 if low else 1.0), Color("141012"))
		for n in 3:
			var a: float = sim.rules.steps[n]
			var b: float = sim.rules.steps[n + 1] if n < 2 else a + 1.0
			var from := (PI / 2 - (n - 1.5) * 0.62 - 0.57 if low else -PI / 2 + (n - 1.5) * 0.62 + 0.05)
			var part := clampf((got - a) / (b - a), 0, 1) if n < 2 else float(got >= a)
			var shine := Color.WHITE if k == 3 and (not (tactical and reduce_flashes) and fmod(clock,0.24)<0.12) else hot(k)
			if part > 0:
				var at0 := from + 0.52 * (1.0 - part) if low else from      # всегда растёт слева направо
				arc(l, Vector2.ZERO, 0.82, at0, at0 + 0.52 * part, shine, 0.11, 6)

## Цвет брони: целая - кость, треснула - янтарь, вот-вот разобьётся - красный.
static func plating(part: float) -> Color:
	return Color("ffb04a").lerp(BONE, clampf(part * 2.0 - 1.0, 0, 1)) if part > 0.5 else Color("ff4a26").lerp(Color("ffb04a"), clampf(part * 2.0, 0, 1))

## Во сколько раз боец крупнее своей клетки листа: размер выбран автором.
const MAN_NOW := 1.0

## Поза из того, что боец делает. Считается раз в тик, чтобы движения шли одинаково при любой частоте кадров.
func _pose(p: Weight.Player) -> void:
	var c := sim.cores[p.id]
	var q: Array = poses[p.id]
	q[2] = 0 if p.core >= 0 else mini(q[2] + 1, 99)
	var now: int = Heroes.STAND
	if p.core >= 0: now = Heroes.HOLD
	elif jabs.get(p.id, 0.0) > 0.0 or p.grab > 0 and p.alive: now = Heroes.GUARD
	elif q[2] <= 4: now = Heroes.THROW               # миг, когда рука разгоняет ядро
	elif q[2] <= 14 or c.state == Weight.FLY and c.by == p.id: now = Heroes.STRIKE
	elif cur[p.id].distance_to(prev[p.id]) > 0.008 or p.dash > 0:
		var foot := sin(step_[p.id] * 5.5)
		now = Heroes.RUN_A if foot > 0.35 else Heroes.RUN_B if foot < -0.35 else Heroes.STAND
	q[1] = q[1] + 1 if now == q[0] else 0
	q[0] = now

## Танцует тот, кто ничем не занят: шаг, замах, блок или удар обрывают танец сразу.
func _idle(i: int) -> bool:
	var p := sim.players[i]
	return p.alive and p.core < 0 and p.grab == 0 and p.dash == 0 and p.pull == 0 and p.fall == 0 and p.casting == 0 and (sim.over or cur[i].distance_to(prev[i]) < 0.012)

func dance(i: int, kind: int) -> bool:
	if jigs.has(i) and jigs[i][0] == kind and clock - jigs[i][1] < 0.5 or not _idle(i): return false
	jigs[i] = [kind, clock, sim.players[i].hp]
	return true

func _jigging() -> void:
	for i: int in jigs.keys():
		if clock - jigs[i][1] > Dance.LAST:
			jigs.erase(i)
			continue
		poses[i][0] = Dance.above(jigs[i][0], (clock - jigs[i][1]) * Dance.BEAT)[0]
		poses[i][1] = 99

## Над танцором круг его цвета, и в нём он же крупно, лицом к зрителю.
func _paint_jigs(l: Node2D) -> void:
	for i: int in jigs:
		var b: float = (clock - jigs[i][1]) * Dance.BEAT
		var k := minf(1.0, b * 3.0)
		k *= 1.0 + 0.35 * sin(PI * k)
		var r := 1.06 * k * (1.0 + 0.05 * exp(-fposmod(b, 1.0) * 5.0))      # круг толкается в такт
		var at := pos(i)
		var side := 1.0 if at.y - 3.5 < sim.y0 / float(Weight.U) - 0.9 else -1.0
		var c := at + Vector2(0, 2.45 * side)
		c.x = clampf(c.x, sim.x0 / float(Weight.U) + 0.9, sim.x1 / float(Weight.U) - 0.9)
		l.draw_set_transform(Vector2.ZERO)
		for n in 2: disc(l, atlas, at.lerp(c, 0.42 + 0.12 * n), (0.10 + 0.07 * n) * k, INK_)
		disc(l, atlas, c, r + 0.10, INK_)
		disc(l, atlas, c, r, TEAM[i])
		hoop(l, atlas, c, r * (0.45 + 0.5 * fposmod(b, 1.0)), Color(1, 1, 1, 0.45 * (1.0 - fposmod(b, 1.0))), true)
		hoop(l, atlas, c, r, BONE, true)
		var who: int = cast[i]
		if not Dance.front(l, who, jigs[i][0], b, c + Vector2(0, 0.86 * k), 3.35 * k):
			l.draw_texture_rect_region(sheet("poster/busts"), Rect2(c.x - 0.9 * k, c.y - 0.95 * k, 1.8 * k, 1.8 * k), Rect2(who % 4 * 400 + 1, who / 4 * 400 + 1, 398, 398))

## Куда повёрнут боец на экране.
func facing(i: int) -> float:
	var p := sim.players[i]
	var rot: float = p.face * TAU / Weight.N
	if sim.pc: rot = gaze.angle() if i == me and gaze.is_finite() and p.dash == 0 else turned[i]      # свой смотрит на курсор без задержки
	elif p.core >= 0 and p.aim >= 0: rot = p.aim * TAU / Weight.N       # тело смотрит туда, куда целится
	rot += tumble[i]
	if not jolt[i].is_empty(): rot += tumble_way[i] * 0.55 * jolt[i].k * sin(PI * minf(1.0, jolt[i].t / 0.22)) * exp(-jolt[i].t * 4.0)      # разворачивает ударом
	if sim.rules.block and p.alive and p.open > 0:    # удар прошёл через щит: шатает, к концу успокаивается
		rot += sin(clock * 21.0 + i) * 0.30 * minf(1.0, p.open / 24.0)
	return rot

## Корпус работает вместе с рукой: в замахе закручен назад, в броске раскручивается вперёд и плавно возвращается.
## Только рисунок. Куда полетит ядро, показывает полоса, а не плечи.
func twist(i: int) -> float:
	if jigs.has(i): return Dance.above(jigs[i][0], (clock - jigs[i][1]) * Dance.BEAT)[1]
	var q: Array = poses[i]
	var t: float = (q[1] + Engine.get_physics_interpolation_fraction()) / 60.0
	match q[0]:
		Heroes.HOLD: return 0.38 * smoothstep(0.0, 0.16, t)
		Heroes.THROW: return lerpf(0.38, -0.46, smoothstep(0.0, 0.06, t))
		Heroes.STRIKE: return -0.46 * exp(-t * 5.0)
	return 0.0

## Где он стоит с учётом движения тела: выпад в броске, шаг на бегу, дрожь от удара.
func stood(i: int) -> Vector2:
	var p := sim.players[i]
	var at := pos(i)
	if not jolt[i].is_empty():                        # рисунок срывается с места сразу и на миг обгоняет тело. Ни кадра не ждёт
		var j: Dictionary = jolt[i]
		at += j.d * 0.24 * j.k * minf(1.0, j.t / 0.03) * exp(-j.t * 11.0)
	if p.alive: at += lean[i]
	if sim.rules.block and p.alive and p.open > 0: at += Vector2(sin(clock * 47.0), cos(clock * 39.0)) * 0.045 * minf(1.0, p.open / 24.0)
	var q: Array = poses[i]
	var t: float = (q[1] + Engine.get_physics_interpolation_fraction()) / 60.0
	var lean := 0.0
	match q[0]:
		Heroes.HOLD: lean = -0.06 * minf(1.0, t / 0.12)      # корпус отклоняется назад и ждёт
		Heroes.THROW: lean = -0.06 + 2.4 * t
		Heroes.STRIKE: lean = 0.14 * exp(-t * 9.0)
		Heroes.GUARD: lean = 0.05 * minf(1.0, t / 0.08) + (0.20 * sin(PI * clampf(1.0 - jabs[i], 0.0, 1.0)) if jabs.get(i, 0.0) > 0.0 else 0.0)
	return at + Vector2.from_angle(facing(i)) * lean

## Удар сминает тело по своему ходу, дальше оно пружинит: сплющило, вытянуло, встало.
func _bend(i: int) -> Transform2D:
	if jolt[i].is_empty():
		var l: Vector2 = lean[i]
		if l.length() < 0.015 or not sim.players[i].alive: return Transform2D.IDENTITY
		var k := l.length() * 0.55
		return Transform2D(l.angle(), Vector2.ZERO) * Transform2D(0.0, Vector2(1.0 + k, 1.0 - k * 0.6), 0.0, Vector2.ZERO) * Transform2D(-l.angle(), Vector2.ZERO)
	var j: Dictionary = jolt[i]
	var s: float = 0.25 * j.k * exp(-j.t * 10.0) * cos(j.t * 30.0)
	var a: float = (j.d as Vector2).angle()
	return Transform2D(a, Vector2.ZERO) * Transform2D(0.0, Vector2(1.0 - s, 1.0 + 0.6 * s), 0.0, Vector2.ZERO) * Transform2D(-a, Vector2.ZERO)

## Трещины в полу веером по ходу удара. Точки считаем один раз, дальше только рисуем.
func _crack(at: Vector2, a: float, s: float, n: int) -> void:
	var rays := []
	for k in n:
		var w := a + (k - (n - 1) / 2.0) * (2.2 if n < 6 else 4.6) / n + randf_range(-0.16, 0.16)
		var far := s * randf_range(0.65, 1.1) * (1.0 - 0.35 * absf(k - (n - 1) / 2.0) / n)
		var pts := PackedVector2Array([Vector2.ZERO])
		for m in 4: pts.append(pts[m] + Vector2.from_angle(w + randf_range(-0.55, 0.55)) * far * 0.25)
		rays.append(pts)
	cracks.append({"p": at, "rays": rays, "s": s, "t": 0.0})
	if cracks.size() > 7: cracks.pop_front()

func _paint_cracks(l: Node2D) -> void:
	l.draw_set_transform(Vector2.ZERO)
	for q: Dictionary in cracks:
		if not _dry(q.p): continue
		var a := clampf((7.0 - q.t) / 2.5, 0.0, 1.0)
		var run := clampf(q.t / 0.07, 0.0, 1.0) * 4.0                # разбегаются за четыре кадра
		for pts: PackedVector2Array in q.rays:
			for m in 4:
				var part := clampf(run - m, 0.0, 1.0)
				if part <= 0.0: break
				var u: Vector2 = q.p + pts[m]
				var v: Vector2 = q.p + pts[m].lerp(pts[m + 1], part)
				var w: float = 0.075 * sqrt(q.s) * (1.0 - m * 0.22)
				l.draw_line(u + Vector2(0.025, 0.035), v + Vector2(0.025, 0.035), Color(1.0, 0.94, 0.86, 0.20 * a), w)
				l.draw_line(u, v, Color(0.05, 0.035, 0.04, 0.88 * a), w)

func _man(l: Node2D, p: Weight.Player) -> void:
	var at := stood(p.id)
	var man := MAN_NOW * bulk(p.id)
	var sunk := 0.0                                  # насколько ушёл вниз. На рухнувшей плите цепь тут же вытягивает обратно
	if p.fall > 0:
		var k := p.fall / float(sim.rules.fall)
		sunk = 1.0 - k if ring != null else sin(PI * k)
		man *= 0.97 - 0.31 * sunk
	var a := safe_alpha(p)
	var hit_flash:float=flash[p.id]*(0.42 if tactical and reduce_flashes else 1.0)
	var tint := Color(1, 1, 1, a).lerp(Color(3, 2.6, 2.2, a), hit_flash)
	if p.fall > 0: tint = Color(tint.darkened(0.35 * sunk), a)
	var rot := facing(p.id) + twist(p.id)
	if not sim.rules.block:                           # на телефоне пластины вокруг спины: сорванная оставляет место
		var n: int = 3 if ring != null else int(sim.rules.hp)
		var have: int = 3 - ceili(p.crack / 34.0) if ring != null else p.hp
		for k in n:
			var r := rot + PI + (k - (n - 1) / 2.0) * 1.05
			if k < have: put(l, ARMOR, at, r, man * 1.24, Color(TEAM[p.id], a).lerp(Color(3, 3, 3, a), hit_flash))
			else: put(l, GAP, at, r, man * 1.24, Color(1, 1, 1, a))
	var q: Array = poses[p.id]
	var t: float = (q[1] + Engine.get_physics_interpolation_fraction()) / 60.0
	man *= 1.0 + 0.055 * exp(-t * 16.0) * float(q[0] in [Heroes.HOLD, Heroes.STRIKE, Heroes.GUARD])      # смена позы: короткий толчок размера вместо рывка
	if jigs.has(p.id): man *= Dance.above(jigs[p.id][0], (clock - jigs[p.id][1]) * Dance.BEAT)[2]
	elif q[0] <= Heroes.RUN_B: rot += sin(step_[p.id] * 5.5) * 0.05
	if q[0] == Heroes.STAND: man *= 1.0 + 0.008 * sin(clock * 2.6 + p.id * 1.7)      # дышит
	Heroes.man(l, cast[p.id], q[0], at, rot, man, tint, TEAM[p.id], _bend(p.id))
	if p.shield:
		put(l, DOME, at, clock * 0.9, 1.12 + 0.03 * sin(clock * 4.0), Color(0.78, 0.84, 1.0, 0.85))

func _paint_fire(l: Node2D) -> void:
	for i: int in boing:
		if sim.cells[i] == Weight.POST: thing(l, POST_, at_cell(i), 0, 1.0 + 0.13 * boing[i] * sin(boing[i] * 19.0), Color.WHITE.lerp(Color(1.5, 1.4, 1.2), boing[i]))
	for i in sim.PLAYERS:                                    # короткий огненный след только за опасным ядром
		var c := sim.cores[i]
		if not c.hits(): continue
		var t: Array = trails[i]
		if sim.rules.block:
			_ribbon(l, t, ball(i))
			_core(l, i)
			continue
		for k in range(t.size() - 1, 0, -1):
			if t[k][1] < 0: continue
			var w := 1.0 - k / 13.0
			put(l, FLAME, t[k][0], 0, 0.72 * w * w + 0.06, Color(hot(t[k][1]), 0.23 * w))
		put(l, GLOW, pos(sim.PLAYERS + i), 0, 0.8 + 0.25 * c.power, Color(hot(c.power), 0.14 + 0.08 * c.power))
		_core(l, i)
	for i: int in (sim.lit):
		var k: float = 1.0 - clampf(sim.lit[i].t / float(sim.rules.fuse), 0, 1)
		put(l, BOILING, at_cell(i), 0, 1.0 + 0.05 * k * pulse(30.0), Color(1.0, 0.5 + 0.4 * k, 0.2 + 0.6 * k, 0.4 + 0.6 * k))
	for i: int in sim.grates:                       # отсвет под паром
		var v := sim.vent(i)
		if v.x < 2 or sim.cells[i] != Weight.FREE: continue
		put(l, GLOW, at_cell(i), 0, 2.4 if int(sim.rules.arena) == 0 else 1.2, Color(1.0, 0.36 if int(sim.rules.arena) == 0 else 0.80, 0.08 if int(sim.rules.arena) == 0 else 0.62, 0.35 * minf(1.0, v.y * 8.0) * (1.0 - v.y * v.y)))
	for j: Dictionary in jets:                      # струи пара и огня крестом
		var k: float = j.t / 0.5
		var out := minf(1.0, j.t / 0.07)
		var wide := pow(1.0 - k, 1.4)
		for d in 4:
			var n: float = (j.arms[d] + 0.5) * out
			if n <= 0.5: continue
			var way := Vector2(Weight.DIRS[d])
			for lay: Array in [[1.25, Color(1.0, 0.36, 0.10, 0.75)], [0.7, Color(1.0, 0.85, 0.6, 0.95)]]:
				put(l, JET, j.p + way * n * 0.5, way.angle(), 1.0, Color(lay[1], lay[1].a * minf(1, 2.2 - 2.2 * k)), Vector2(n / 1.6, wide * lay[0]))
			put(l, GLOW, j.p + way * n, 0, 1.3 * wide, Color(1.0, 0.6, 0.25, 0.9))
		put(l, GLOW, j.p, 0, 3.4 * wide, Color(1.0, 0.75, 0.45, 0.95))
	for p in sim.players:
		if p.alive:
			if p.pull > 0:                             # летит на цепи
				for s: float in [-0.26, 0.0, 0.26]:
					var back := Vector2(p.vx, p.vy).angle()
					put(l, SPARK, pos(p.id) + Vector2(-0.75, s).rotated(back), back, 0.75, Color(TEAM[p.id].lightened(0.4), 0.55))
			elif p.up[0] > 0 and p.core < 0 and p.vx * p.vx + p.vy * p.vy > 90000:                     # ход: полосы за спиной
				var way := Vector2(p.vx, p.vy).angle()
				for s: float in [[0.0], [-0.22, 0.22], [-0.27, 0.0, 0.27]][p.up[0] - 1]:      # сколько полос, столько и делений хода
					put(l, SPARK, pos(p.id) + Vector2(-0.66, s).rotated(way), way, 0.55 + 0.12 * p.up[0], Color(TINT[0], 0.30 + 0.13 * p.up[0]))
	for q: Dictionary in cuts:                      # росчерк удара: длинный клин по ходу ядра, тушь, цвет силы, белая сердцевина
		var k: float = q.t / q.life
		var way := Vector2.from_angle(q.a)
		var from: Vector2 = q.p - way * q.s * (0.55 - 0.75 * k)      # хвост догоняет остриё
		var to: Vector2 = q.p + way * q.s * (0.75 + 0.35 * k)
		var fat: float = q.w * (1.0 - k)
		_wedge(l, from - way * 0.09, to + way * 0.12, fat + 0.09, Color("161415", minf(1.0, 3.0 - 3.0 * k)))
		_wedge(l, from, to, fat, q.c)
		_wedge(l, from.lerp(to, 0.18), from.lerp(to, 0.86), fat * 0.45, Color.WHITE)
	for q: Dictionary in bursts:                    # вспышка в точке удара: белая, по краю цвет силы
		var k: float = q.t / q.life
		put(l, BURST, q.p + Vector2(0.07, 0.09), q.a, q.s * (0.78 + 0.5 * k), Color(0.086, 0.078, 0.082, 1.0 - k * k))
		put(l, BURST, q.p, q.a, q.s * (0.7 + 0.5 * k), Color(q.c, 1.0 - k * k))
		put(l, BURST, q.p, q.a, q.s * 0.62 * (0.8 + 0.4 * k), Color(1, 1, 1, (1.0-k)*(0.55 if tactical and reduce_flashes else 1.0)))
	for b: Dictionary in bits:
		if b.k == SPARK:
			var k: float = 1.0 - b.t / b.life
			put(l, SPARK, b.p, b.v.angle(), b.s * (0.6 + b.v.length() * 0.18), Color(b.c, k))
	_waves(l)                       # стоя волны бегут по полу, под ногами
	l.draw_set_transform(Vector2.ZERO)

func _waves(l: Node2D) -> void:
	for r: Dictionary in rings:
		var k: float = r.t / r.life
		if sim.rules.block:                             # кольцо чистой линией: разбегается и тончает, а не мутнеет
			l.draw_set_transform(Vector2.ZERO)
			var wide: float = r.s * 0.72 * (1.0 - pow(1.0 - k, 3))
			var n := clampi(int(wide * 40.0), 24, 64)
			if k < 0.55: arc(l, r.p, wide, 0, TAU, Color("161415", 0.8), 0.16 * (1.0 - k), n)
			arc(l, r.p, wide, 0, TAU, r.c, 0.085 * (1.0 - k), n)
			continue
		put(l, RING, r.p, 0, r.s * (1.0 - pow(1.0 - k, 3)) / 0.7, Color(r.c, (1.0 - k) * 0.55))

func _paint_walls(l: Node2D) -> void:
	for i: int in sim.grates:                       # столб пара бьёт вверх, прямо в зрителя: клубы растут и тают
		var v := sim.vent(i)
		if v.x < 2 or sim.cells[i] != Weight.FREE: continue
		var a := minf(1.0, v.y * 8.0) * (1.0 - v.y * v.y)
		var puffs := 7 if PC else 4
		for n in puffs:
			var grow := fposmod(clock * 2.4 + n / float(puffs), 1.0)
			if int(sim.rules.arena) == 4: break
			if int(sim.rules.arena) == 0:
				var way := Vector2.from_angle(n * 2.4 + i * 1.3)
				var fly := fposmod(v.y * 1.6 + n * 0.13, 1.0)
				put(l, SHARD, at_cell(i) + way * (0.2 + 0.75 * fly), n * 1.7 + fly * 4.0, 0.34 * (1.0 - 0.5 * fly), Color(2.4, 1.15, 0.35, a * (1.0 - fly * fly)))
				continue
			if PC: continue
			put(l, SMOKE, at_cell(i) + Vector2.from_angle(n * 2.4 + i) * (0.52 if PC else 0.16) * grow, n * 2.1 + clock * 1.5, 0.40 + (0.95 if PC else 0.62) * grow, Color(0.90, 0.93, 0.95, a * (0.72 * pow(1.0 - grow, 0.6) if PC else 1.0 - grow)))
		if PC and int(sim.rules.arena) in [1, 2, 3]:     # клубы печатные, с контуром: пар ни с чем не спутать
			for pass_ in 3: for n in 7:
				var grow := fposmod(clock * 1.9 + n / 7.0, 1.0)
				var on := minf(1.0, a * 1.6) * (1.0 - pow(grow, 3.0))
				var q := at_cell(i) + Vector2.from_angle(n * 2.4 + i) * 0.62 * sqrt(grow)
				var r := (0.13 + 0.20 * sin(PI * minf(1.0, grow + 0.15))) * (0.8 + 0.1 * (n % 4))
				disc(l, atlas, q if pass_ < 2 else q - Vector2(0.04, 0.05), (r + 0.045) * on if pass_ == 0 else r * on if pass_ == 1 else r * 0.80 * on, [INK_, Color("93a0ad"), Color("e9edf0")][pass_])
			l.draw_set_transform(Vector2.ZERO)
	for q: Dictionary in junk:                      # летящий кусок брони ближе к зрителю
		if q.t < 0.55: put(l, q.k, q.p, q.r, 0.93 + 0.5 * sin(PI * q.t / 0.55), q.c)
	for b: Dictionary in bits:
		var k: float = 1.0 - b.t / b.life
		if b.k == SHARD or b.k == CHIP: put(l, b.k, b.p, b.r, b.s, Color(b.c, minf(1, k * 2.5)))
		elif b.k == SMOKE: put(l, SMOKE, b.p, b.r, b.s * (1.6 - k * 0.8), Color(b.c, b.c.a * k))
	for e: Dictionary in sim.drops:                 # падает сверху: уменьшается к полу
		if e.t < 34:
			var k := maxf(0, e.t / 34.0)
			thing(l, TANK_ if e.kind == Weight.BOILER else A_, at_cell(e.c) - Vector2(0.5, 0.9) * k * k, 0, 1.0 + 1.1 * k * k)      # падает своя вещь
	var due: int = sim.rules.chest - sim.tick
	if sim.rules.chest > 0 and due > 0 and due < 40 and sim.duel == 0:
		var k := due / 40.0
		_box(l, at_cell(sim.HUB) - Vector2(0.4, 1.0) * k * k, 0.5 * k, 1.30 + 1.9 * k * k, Color(1, 1, 1, 1.0 - k * 0.5))
	l.draw_set_transform(Vector2.ZERO)
	if ring != null: return                          # бортов нет
	var a := Vector2.ZERO
	var b := Vector2(sim.W, sim.H)
	_edge(l, a, b)
	frame(l, Rect2(a, b - a).grow(0.07), Color("0c0a0c"), 0.16)
	frame(l, Rect2(a, b - a).grow(0.17), Color("ece2cb"), 0.045)
	if sim.x0 > 0:                                   # островок: низкий борт по кромке, дальше провал
		var left := Rect2(Vector2(sim.x0, sim.y0) / Weight.U, Vector2(sim.x1 - sim.x0, sim.y1 - sim.y0) / Weight.U)
		frame(l, left.grow(0.07), Color("0c0a0c"), 0.16)
		frame(l, left.grow(0.17), Color("ece2cb"), 0.045)

## Борт из отрезков в 1.55 клетки: по длине подгоняется целым числом, углы накрывают столбы.
func _edge(l: Node2D, a: Vector2, b: Vector2) -> void:
	const T := 0.62
	for side in 4:
		var flat_ := side < 2
		var long := (b.x - a.x if flat_ else b.y - a.y) + 0.36
		var n := roundi(long / 1.55)
		var w := long / n
		for i in n:
			var at := Vector2(a.x - 0.18 + (i + 0.5) * w, (a.y - 0.22 - T / 2) if side == 0 else (b.y + 0.22 + T / 2)) if flat_ else Vector2((a.x - 0.22 - T / 2) if side == 2 else (b.x + 0.22 + T / 2), a.y - 0.18 + (i + 0.5) * w)
			l.draw_set_transform(at, [0.0, PI, -PI / 2, PI / 2][side])
			l.draw_texture_rect_region(kit, Rect2(-w / 2 - 0.004, -0.33, w + 0.008, 0.66), Rect2(640, 640 + 160 - 68, 320, 136), Color(0.90, 0.90, 0.90))
	for c in 4: thing(l, BLOCK_, Vector2(a.x - 0.5 if c % 2 == 0 else b.x + 0.5, a.y - 0.5 if c < 2 else b.y + 0.5), 0, 1.05, Color(0.92, 0.92, 0.92))
	l.draw_set_transform(Vector2.ZERO)

## Куда улетит враг от моего броска: стрелки до места, где он остановится. Красные - вылетит с арены.
func _wedge(l: Node2D, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	if w <= 0.005: return
	var n := (b - a).normalized().orthogonal() * w
	var m := a.lerp(b, 0.62)
	l.draw_set_transform(Vector2.ZERO)
	l.draw_primitive(PackedVector2Array([a, m + n, b, m - n]), PackedColorArray([col]), PackedVector2Array())

## След ядра одной лентой: у сильного тёмный край и цвет силы, у лёгкого тонкая светлая черта.
func _ribbon(l: Node2D, t: Array, at: Vector2, high := Vector2.ZERO) -> void:
	var strong := false
	var pts: Array[Vector2] = [at - high]
	for k in t.size():
		if t[k][1] < 0: break
		if k > 0: pts.append(t[k][0] - high)
		strong = strong or t[k][1] > 1
	if not strong and pts.size() > 7: pts.resize(7)
	if pts.size() < 2: return
	var col := trace(int(t[0][1]))
	l.draw_set_transform(Vector2.ZERO)
	for lay: Array in ([[0.42, Color("161415", 0.55)], [0.33, Color(POWER[1], 0.95)], [0.17, col]] if strong else [[0.10, Color(BONE, 0.55)]]):
		for k in pts.size() - 1:
			var d := pts[k] - pts[k + 1]
			if d.length() < 0.01 or d.length() > 2.5: continue
			var n := d.normalized().orthogonal() * float(lay[0])
			var u := 1.0 - k / float(pts.size() - 1)
			var v := 1.0 - (k + 1) / float(pts.size() - 1)
			l.draw_primitive(PackedVector2Array([pts[k] + n * u, pts[k] - n * u, pts[k + 1] - n * v, pts[k + 1] + n * v]), PackedColorArray([lay[1]]), PackedVector2Array())

func _flight(l: Node2D) -> void:
	var q := sim.players[aim_hit]
	var from := pos(aim_hit)
	var end := ring.landing(q, aim_dir, aim_power)
	var out := not ring.under(end.x, end.y)
	var far := Vector2(end.x - q.x, end.y - q.y).length() / Weight.U
	var col := Color("ff4a26") if out else Color(BONE, 0.85)
	var n := clampi(int((far - 0.5) / 0.42), 1, 9)
	for k in n:
		var on := 0.55 + 0.45 * sin(clock * 12.0 - k * 0.9)
		put(l, ARROW, from + aim_dir * (0.95 + k * 0.42), aim_dir.angle(), 0.62 if out else 0.45, Color(col, on))
	if out:
		var at := from + aim_dir * (0.95 + n * 0.42)
		l.draw_set_transform(Vector2.ZERO)
		hoop(l, atlas, at, 0.34 + 0.04 * pulse(12.0), col, true)

## Practice only. Forecast the next unobstructed straight contact at a stationary
## player's CURRENT position, not just radial distance. No simulation mutation,
## no opponent inputs, and no competitive aim assistance. If path meets a wall,
## a crate or an exhausted throw, wait for the actual new direction.
func practice_contact(p: Weight.Player) -> Vector3i:
	if not coach or not sim.rules.get("desktop", false) or not p.alive or p.grab > 0 or p.grab_cd > 0 or p.open > 0 or p.core >= 0 or p.fall > 0 or p.dash > 0:
		return Vector3i(-1,0,0)
	var best := Vector3i(-1,29,0)
	var radius := Weight.CR + Weight.PR + int(sim.rules.grab_reach)
	for c in sim.cores:
		if not c.hits() or c.by == p.id or c.watched & (1 << p.id): continue
		if c.state != Weight.FLY: continue # returning cores curve towards their owner
		var v := Weight.root(c.vx*c.vx+c.vy*c.vy)
		if v == 0: continue
		var dx := p.x-c.x
		var dy := p.y-c.y
		if dx*c.vx+dy*c.vy <= 0: continue
		if absi(dx*c.vy-dy*c.vx)/v >= radius: continue
		for t in range(1,mini(29,best.y+1)):
			if v*t >= c.left: break
			var x := c.x+c.vx*t
			var y := c.y+c.vy*t
			if not sim.near(p,x,y,radius): continue
			if sim.cast(c.x,c.y,c.vx*t,c.vy*t).x <= Weight.T1: break
			var delta := absi(Weight.turn(Weight.angle(x-p.x,y-p.y)-p.face))
			var quality := 2 if delta <= int(sim.rules.precision_cone) else (1 if delta <= int(sim.rules.grab_cone) else 0)
			if t < best.y or t == best.y and quality > best.z:
				best=Vector3i(c.id,t,quality)
			break
	return best

func _paint_marks(l: Node2D) -> void:
	for m: Array in marks:                          # ящики, которые пробьёт мой бросок
		l.draw_set_transform(at_cell(m[0]), 0)
		if m[2]: frame(l, Rect2(-0.45, -0.45, 0.90, 0.90), Color(m[1], 0.95), 0.07)
		else:                                        # только сорвёт оковы: одни уголки рамки
			for k in 4:
				l.draw_set_transform(at_cell(m[0]), k * PI / 2)
				l.draw_rect(Rect2(-0.485, -0.485, 0.07, 0.305), Color(m[1], 0.95))
				l.draw_rect(Rect2(-0.415, -0.485, 0.235, 0.07), Color(m[1], 0.95))
	marks.clear()
	var p := sim.players[me]
	if sim.rules.block and not clean:
		_bars(l)
		_paint_jigs(l)
		_belt(l)
	if clean or not p.alive:
		l.draw_set_transform(Vector2.ZERO)
		return
	if aim_hit >= 0 and sim.players[aim_hit].alive:   # в прицеле: рамка вокруг врага
		l.draw_set_transform(pos(aim_hit), PI / 4)
		for k in 4: arc(l, Vector2.ZERO, 0.72, k * PI / 2 - 0.35, k * PI / 2 + 0.35, Color.WHITE, 0.08, 5)
		if ring != null: _flight(l)
	if coach and sim.rules.get("desktop", false):
		var cue := practice_contact(p)
		if cue.x >= 0:
			var now := cue.y <= int(sim.rules.catch_ticks[clampi(sim.cores[cue.x].power, 1, 3) - 1] if sim.rules.block else sim.rules.precision_ticks)
			var aligned := cue.z == 2
			var col := Color.WHITE if now and aligned else (Color("e8c27a") if not aligned else Color("7fd6ea"))
			l.draw_set_transform(Vector2.ZERO)
			hoop(l,atlas,pos(me),0.64+maxf(0,cue.y-3)*0.023,col,true)
			if now and aligned: hoop(l,atlas,pos(me),0.72,Color.WHITE,true)
	elif coach and p.grab == 0 and p.core < 0:
		for c in sim.cores:
			if not c.hits() or c.by == me: continue
			var d := Vector2(p.x - c.x, p.y - c.y)
			var v := maxf(1.0, Vector2(c.vx, c.vy).length())
			var t: float = (d.length() - Weight.CR - Weight.PR - sim.rules.grab_reach) / v
			if t > 60 or t < -3 or d.dot(Vector2(c.vx, c.vy)) < 0: continue
			var now: bool = t <= sim.rules.grab
			l.draw_set_transform(Vector2.ZERO)
			hoop(l, atlas, pos(me), 0.60 + maxf(0, t - 2) * 0.03, Color.WHITE if now else Color("7fd6ea"), true)
			if now: hoop(l, atlas, pos(me), 0.66, Color.WHITE, true)
	for q in sim.players:                            # кто сейчас целится: короткая стрелка от бойца
		if q.id == me or not q.alive or q.core < 0 or sim.rules.block: continue
		var way := Vector2.from_angle(q.way() * TAU / Weight.N)
		put(l, CHEVRON, pos(q.id) + way * 0.98, way.angle(), 0.34, Color(trace(sim.level(sim.cores[q.core].heat)), 0.9))
	l.draw_set_transform(Vector2.ZERO)
	# Две скобы на тех, кого достанет ручной возврат.
	var c := sim.cores[me]
	if c.state == Weight.LIE or c.state == Weight.FLY:
		var targets := sim.yank_targets(c)
		var d := (pos(me) - ball(me)).normalized()
		for id in targets:
			var at := pos(id)
			var angle := d.angle()
			var wide := 0.66
			for side in [-1, 1]:
				var a: float = angle + side * PI / 2
				arc(l, at, wide, a - 0.50, a + 0.50, Color("171114"), 0.13, 5)
				arc(l, at, wide, a - 0.50, a + 0.50, BONE, 0.07, 5)
		if not targets.is_empty():
			put(l, CHEVRON, aloft(me) + d * 0.60, d.angle(), 0.33, BONE)
	l.draw_set_transform(Vector2.ZERO)
	if sim.tick < 200 and not jigs.has(me):
		var way := Vector2.UP
		var low := not Rect2(0, 0, sim.W, sim.H).has_point(pos(me) + way * 1.2)      # у верхнего края стрелка снизу
		l.draw_set_transform(pos(me) + way * ((1.55 if sim.rules.block and not low else 1.0) + 0.1 * sin(clock * 6.0)) * (-1.0 if low else 1.0), PI if low else 0.0)
		l.draw_primitive(PackedVector2Array([Vector2(-0.24, -0.2), Vector2(0.24, -0.2), Vector2(0, 0.12)]), PackedColorArray([Color.WHITE]), PackedVector2Array())
		l.draw_set_transform(Vector2.ZERO)
