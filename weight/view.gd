class_name WeightView
extends Node2D
## Картинка боя: вид строго сверху, тот же рисунок, что на схемах. На исход не влияет.
## Все спрайты в одном атласе (art/weight/bake.js), размеры в клетках поля.

## Жаркие цвета отданы удару, поэтому бойцы холодные: синий (ты), зелёный, лимонный, лиловый.
const TEAM: Array[Color] = [Color("4aa3ff"), Color("55c48c"), Color("d6d257"), Color("b487f2"), Color("e4e0d8"), Color("e986c4"), Color("35c6cc"), Color("a98f6e")]
const BONE := Color("efe6d8")
const EMBER := Color("ff7a45")
enum { SHADOW, BODY, FIST, HORN, GRILL, BELL, WEDGE, SLIT, ARMOR, GAP, CORE, CRACKS, RIM, GLOW, SPARK, RING, SMOKE, SHARD, SCAR, SPEED, HEAT, PLATE, SOCKET, WALL, FLAME, CHEVRON, SOLID, UNDER, PILLAR, CRATE_A, CRATE_B, IRON, BOILER, BOILING, LINKS, SHIELD, GRATE, CHIP, JET, DOME, PUMP, SLOTS, VALVE, SPIKE, GEAR, ANVIL, ANCHOR, RIBS, THORN, STONE, FACET, LOCKED, CHEST, MOOR, WATER,
	BODY_2, BODY_1, SHOULDER, CRATER, ICE, SNOW, CRYSTAL, BURST, DISC, HOOP, BAND, GAUGE, DIAL, SPLAT, SPLAT_2,
	TOOL_RAM, TOOL_BLAST, TOOL_BOUNCE, SPLASH, GHOST, RIFT, ARROW }
const ICON := [SPEED, HEAT, LINKS, SHIELD, PLATE, TOOL_RAM, TOOL_BLAST, TOOL_BOUNCE]
const TINT: Array[Color] = [Color("8fe0d0"), Color("ff9a4d"), Color("e8c27a"), Color("cfd8ff"), Color("efe6d8"), Color("8fe0d0"), Color("ff9a4d"), Color("e8c27a")]
const HELMS := [HORN, GRILL, BELL, WEDGE, VALVE, SPIKE, GEAR, ANVIL, ANCHOR]      # как в WeightLadder: 0 свой, дальше соперники
const CORES := [CORE, RIBS, THORN, STONE, FACET]
const METAL: Array[Color] = [Color(1.28, 1.22, 1.24), Color(1.62, 1.02, 0.76), Color(1.55, 1.30, 0.76), Color(1.75, 1.80, 1.88), Color(2.05, 1.52, 0.55), Color(0.98, 0.72, 0.60)]
const RUST := 5                  # ржавая броня подмастерьев: сразу видно, что это не соперник из лестницы
const WOOD := Color("d9a273")
const SHADE := Color(0.72, 0.70, 0.72)      # край арены темнее поля: взгляд остаётся в бою
const FLOOR_TONES: Array[Color] = [Color(0.70, 0.72, 0.78), Color(0.69, 0.74, 0.78), Color(0.76, 0.72, 0.70), Color(0.70, 0.80, 0.83), Color(0.68, 0.76, 0.88)]
const BLOCK_TONES: Array[Color] = [Color(0.82, 0.83, 0.88), Color(0.80, 0.85, 0.88), Color(0.88, 0.83, 0.80), Color(0.78, 0.86, 0.85), Color(0.77, 0.83, 0.91)]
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
var abysses: Array[Texture2D] = []
const ABYSS := [0, 0, 0, 1, 2]
const DEEP: Array[Color] = [Color("ff8a3c"), Color("7fd6d6"), Color("bfe4ff")]      # цвет всплеска
var slabs := []                  # упавшие плиты
var lost := []                   # упавшие бойцы
var ghosts := []                 # тени рывка
var decked := -1
var aim_dir := Vector2.ZERO      # куда понесёт того, кто в прицеле
var aim_power := 1
var me := 0
var atlas: Texture2D
# Review reuses immutable textures from the live game; never load a second atlas.
var shared_art: WeightView
var world := Node2D.new()
var floor_ := Sprite2D.new()
var floors: Array[Texture2D] = []     # как в WeightLadder.ARENAS
var sides: Texture2D                  # края арен, по 128 px на арену
var layers := {}
var prev := []                   # положения на прошлом тике: бойцы, затем ядра
var cur := []
var trails := []
var bits := []                   # летящие частицы
var scars := []                  # следы на полу
var litter := []                 # щепки от разбитых ящиков: лежат до конца боя
var spills := []                 # брызги после тяжёлых ударов, почти чёрные
const SPILL := Color("2a0d0f")
var rings := []
var jets := []                   # взрывы котлов: крест из струй
var flash := [0.0, 0.0, 0.0, 0.0]
var jolt := [{}, {}, {}, {}]     # удар: сбитый на миг вязнет в точке удара, кадр при этом идёт
var tumble := [0.0, 0.0, 0.0, 0.0]   # кувырок сбитого
var tumble_way := [1.0, 1.0, 1.0, 1.0]
var bursts := []                 # вспышки в точке удара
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
var helms := [0, 1, 2, 3]        # во что одеты бойцы: на силу не влияет
var balls := [0, 0, 0, 0]
var metals := [0, 0, 0, 0]
var lens := Rect2()              # показать только часть поля (для съёмки)
var light: WeightLight          # живой свет, только на компьютере; null - обычная картинка
var rich := true                 # выключатель в настройках
var drawn := -1

## Играют за компьютером: своё приложение или браузер, где есть мышь. На телефоне и планшете прежние правила и кнопки.
static var PC := _at_desk()
static func _at_desk() -> bool:
	if OS.has_feature("pc"): return true
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("matchMedia('(hover: hover) and (pointer: fine)').matches", true))

static func picture(name: String) -> Texture2D:
	var img := Image.new()
	img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/weight/%s.webp" % name))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("120f11"))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if shared_art != null and shared_art.atlas != null:
		atlas=shared_art.atlas
		floors.assign(shared_art.floors)
		sides=shared_art.sides
		seal=shared_art.seal
		abysses.assign(shared_art.abysses)
		shared_art=null
	else:
		atlas = picture("atlas")
		floors = [picture("floor"), picture("floor2"), picture("floor3"), picture("floor4"), picture("floor5")]
		sides = picture("sides")
		seal = picture("seal")
		for n in 3: abysses.append(picture("abyss_%d" % n))
	add_child(world)
	floor_.texture = floors[0]
	floor_.centered = false
	floor_.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	floor_.scale = Vector2(15, 9) / floor_.texture.get_size()
	abyss.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	abyss.region_enabled = true
	abyss.centered = false
	abyss.position = -SEA
	world.add_child(abyss)
	world.add_child(floor_)
	floor_.region_enabled = true
	for n: String in ["below", "deck", "frost", "litter", "ambience", "ground", "light", "signals", "blocks", "actors", "signs", "fire", "walls", "marks"]:
		var l := Layer.new()
		l.paint = Callable(self, "_paint_" + n)
		if n == "light" or n == "fire":
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			l.material = m
		if n == "below": l.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		world.add_child(l)
		layers[n] = l
	world.move_child(floor_, 2)                       # упавшие плиты уходят под пол
	for l: CanvasItem in [abyss, layers.below, layers.ambience, layers.light, layers.signals, layers.signs, layers.fire, layers.marks]: l.light_mask = 0      # сигналы свет не трогает: цвет ядра - это его сила
	if WeightLight.ready_for(self) and not has_meta("plain"): _enrich()

## Свет и рельеф: те же рисунки, но с картой выпуклостей (art/weight/relief.py).
func _enrich() -> void:
	light = WeightLight.new(self)
	world.add_child(light)
	if not atlas is CanvasTexture: atlas = _relief(atlas, "atlas_n")
	for n in floors.size(): if not floors[n] is CanvasTexture: floors[n] = _relief(floors[n], "floor_n%d" % n)
static func _relief(t: Texture2D, map: String) -> CanvasTexture:
	var c := CanvasTexture.new()
	c.diffuse_texture = t
	c.normal_texture = picture("rich/" + map)
	return c
func lively() -> bool: return light != null and rich
## На компьютере осколков, искр и дыма больше, и следы боя дольше лежат на полу.
func more(n: int) -> int: return ceili(n * 1.7) if light != null else n

## Lobby no longer runs a hidden bout. Clear visual state, retain shared art.
func end_match() -> void:
	for l in layers.values():
		l.paint_enabled=false
		l.queue_redraw()
	if light != null: light.clear()
	sim=null
	ring=null
	prev.clear();cur.clear();trails.clear();bits.clear();rings.clear();jets.clear()
	ghosts.clear();slabs.clear();lost.clear();scuffs.clear();junk.clear();scars.clear();spills.clear()
	stamps.clear();bursts.clear();quakes.clear();gone.clear();boing.clear();litter.clear()
	floor_.visible=false
	abyss.visible=false

func start(s: Weight) -> void:
	sim = s
	if light != null: light.clear()
	for l in layers.values(): l.paint_enabled = true
	while helms.size() < s.PLAYERS: helms.append(helms.size() % HELMS.size())
	while balls.size() < s.PLAYERS: balls.append(0)
	while metals.size() < s.PLAYERS: metals.append(0)
	ring = s as Ring
	slabs.clear(); lost.clear(); ghosts.clear()
	decked = -1
	var n: int = ABYSS[int(s.rules.arena)]
	abyss.texture = abysses[n]
	var deep := 304.0 / 1.52 if n == 1 else 768.0 / 6.5
	abyss.scale = Vector2.ONE / deep
	abyss.region_rect = Rect2(Vector2.ZERO, (Vector2(s.W, s.H) + SEA * 2.0) * deep)
	_shore()
	litter.clear(); layers.litter.queue_redraw()
	bits.clear(); scars.clear(); spills.clear(); rings.clear(); gone.clear(); boing.clear(); jets.clear();
	flash.clear(); jolt.clear(); tumble.clear(); tumble_way.clear(); whirl.clear(); step_.clear(); turned.clear(); leg.clear()
	gaze = Vector2.INF
	for i in s.PLAYERS:
		for a: Array in [flash, tumble, whirl, step_]: a.append(0.0)
		tumble_way.append(1.0)
		jolt.append({})
		turned.append(s.players[i].face * TAU / Weight.N)
		leg.append(Vector2.ZERO)
	stamps.clear(); bursts.clear(); junk.clear(); scuffs.clear(); quakes.clear()
	kick = Vector2.ZERO; kick_v = Vector2.ZERO; punch = 0.0; dim = 0.0
	trails.clear()
	for c in sim.cores: trails.append([])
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
	floor_.texture = floors[int(sim.rules.arena)]
	var px := floor_.texture.get_size() / Vector2(15, 9)
	floor_.position = Vector2(sim.x0, sim.y0) / Weight.U
	floor_.region_rect = Rect2((floor_.position - _inlay()) * px, Vector2(sim.x1 - sim.x0, sim.y1 - sim.y0) / Weight.U * px)
	abyss.visible = tactical or ring != null or sim.x0 > 0 or sim.W != 15      # большая арена стоит над провалом с самого начала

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

func sync() -> void:
	prev = cur
	cur = _where()
	for i in sim.PLAYERS:
		var t: Array = trails[i]
		t.push_front([cur[sim.PLAYERS + i], sim.cores[i].power if sim.cores[i].hits() else -1])
		if t.size() > 13: t.pop_back()
		if sim.players[i].dash > 0 and sim.players[i].alive: ghosts.append({"p": cur[i], "r": sim.players[i].face * TAU / Weight.N, "t": 0.0, "id": i})
		step_[i] += cur[i].distance_to(prev[i])
		var p := sim.players[i]
		if (p.alive or p.wreck > 0) and p.kx * p.kx + p.ky * p.ky > 700 * 700:      # сбитый пашет пол и пылит
			scuffs.append({"a": prev[i], "b": cur[i], "t": 0.0, "ice": sim.ice.has(sim.cell(p.x, p.y)), "w": 0.10 if p.alive else 0.16})
			if scuffs.size() > 60: scuffs.pop_front()
			if sim.tick % 3 == 0: _smoke(cur[i], 1, 0.75)
		elif light != null and p.alive and p.dash == 0:      # крутой разворот на бегу: пыль из-под сапог
			var v: Vector2 = cur[i] - prev[i]
			if v.length() > 0.055 and leg[i].length() > 0.055 and v.dot(leg[i]) < 0.15 * v.length() * leg[i].length(): _smoke(cur[i] - v * 2.0, 1, 0.42)
			if v.length() > 0.055: leg[i] = v
	_react()

func pos(i: int) -> Vector2:
	return prev[i].lerp(cur[i], Engine.get_physics_interpolation_fraction())

## Где рисовать ядро: раскрученное кружит вплотную к бойцу.
func ball(i: int) -> Vector2:
	var c := sim.cores[i]
	if c.state == Weight.HOLD: return pos(c.by) + Vector2.from_angle(whirl[i]) * 0.52
	return pos(sim.PLAYERS + i)

func at_cell(i: int) -> Vector2: return Vector2(i % sim.W + 0.5, i / sim.W + 0.5)

## Цвет силы: 1 багровый, 2 оранжевый, 3 белый. Один и тот же везде: ядро, полоса прицела, кнопка.
const POWER: Array[Color] = [Color("e2502c"), Color("ff9a35"), Color("fff3dc")]
static func hot(power: int) -> Color: return POWER[clampi(power, 1, 3) - 1]

# ---------- события ----------
## Удар чувствует вся картинка: рывок по ходу удара, наезд, волна по ящикам. Чужие удары втрое тише.
func _impact(at: Vector2, d: Vector2, force: int, mine: bool) -> void:
	var k := 0.76 if mine else 0.22
	kick_v += d * [2.4, 5.0, 8.5][force] * k
	if [0.014, 0.040, 0.085][force] * k > punch:
		punch = [0.014, 0.040, 0.085][force] * k
		punch_at = at
	shake = maxf(shake, [0.035, 0.09, 0.16][force] * (1.0 if mine else 0.35))
	bursts.append({"p": at, "a": d.angle(), "s": [1.0, 1.7, 2.7][force], "t": 0.0, "life": [0.10, 0.14, 0.20][force], "c": hot(force + 1)})
	if force > 0: quakes.append({"p": at, "t": 0.0, "k": [0.0, 0.6, 1.0][force] * (1.0 if mine else 0.7)})

func _tear(i: int, d: Vector2, n: int) -> void:       # от брони отлетает наплечник
	for k in n:
		var v := d.rotated(randf_range(-1.1, 1.1)) * randf_range(4.0, 8.0)
		junk.append({"k": SHOULDER, "p": cur[i], "v": v, "r": randf() * TAU, "w": randf_range(-16, 16), "t": 0.0, "c": METAL[metals[i]]})
	while junk.size() > (22 if light != null else 10): junk.pop_front()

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
	if spills.size() > (26 if light != null else 12): spills.pop_front()
	for i in more(n): bits.append({"k": SHARD, "p": at, "v": Vector2.from_angle(d.angle() + randfn(0, 0.45)) * randf_range(3, 10), "t": 0.0, "life": randf_range(0.25, 0.55), "c": SPILL.lightened(randf() * 0.12), "s": randf_range(0.10, 0.24), "drag": 6.0, "r": randf() * TAU, "w": 0.0})

func _smoke(at: Vector2, n: int, size: float) -> void:
	for i in more(n):
		bits.append({"k": SMOKE, "p": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.4), "t": 0.0, "life": randf_range(0.5, 1.1), "c": Color(0.30, 0.26, 0.27, 0.5), "s": size * randf_range(0.6, 1.1), "drag": 2.0, "r": randf() * TAU, "w": randf_range(-1, 1)})

func _ring(at: Vector2, size: float, col: Color, life := 0.35) -> void:
	rings.append({"p": at, "s": size, "c": col, "t": 0.0, "life": life})

func _chips(at: Vector2, n: int, power: float, dir := Vector2.ZERO) -> void:
	for i in more(n):
		var a := randf() * TAU if dir == Vector2.ZERO else dir.angle() + randfn(0, 0.9)
		var v := WOOD.darkened(randf_range(0.0, 0.45))
		bits.append({"k": CHIP if i % 4 else SHARD, "p": at + Vector2.from_angle(a) * randf() * 0.3, "v": Vector2.from_angle(a) * randf_range(0.35, 1.0) * power, "t": 0.0, "life": randf_range(0.4, 0.9), "c": v if i % 4 else Color(0.45, 0.42, 0.45), "s": randf_range(0.3, 0.75) if i % 4 else 0.3, "drag": 5.0, "r": randf() * TAU, "w": randf_range(-14, 14)})

## От разбитого ящика на полу остаются доски и щепки. Рисуются один раз, поэтому кадру ничего не стоят.
func _strew(at: Vector2, n: int, iron: bool) -> void:
	if light == null: return
	for i in n:
		var w := Color(0.62, 0.50, 0.42).darkened(randf_range(0.28, 0.62))      # бледнее целых ящиков и огня: мусор не должен звать взгляд
		litter.append({"k": CHIP if i % 3 else SHARD, "p": at + Vector2.from_angle(randf() * TAU) * randf_range(0.08, 0.62), "r": randf() * TAU, "s": randf_range(0.45, 0.95) if i % 3 else randf_range(0.22, 0.36), "c": Color(0.36, 0.35, 0.39) if iron and i % 3 == 0 else w})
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
		match e.e:
			"throw":
				_spray(at, 3 + 2 * e.power, 5.0, hot(e.power), Vector2.from_angle(e.a * TAU / Weight.N))
				if e.power == 3: shake = maxf(shake, 0.05)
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
				var deep: Color = DEEP[ABYSS[int(sim.rules.arena)]]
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
				var on := ball(e.p)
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
			"whiff":                                   # полный бросок в пустоту: ядро вбилось, цепь дёрнула хозяина
				_scar(at, 1.2, CRATER)
				_smoke(at, 3, 0.9)
				_shards(at, 5, Color("8b8590"), Vector2.from_angle(randf() * TAU))
				_ring(cur[e.p], 1.5, BONE, 0.35)
				if e.p == me: kick_v += (at - cur[e.p]).normalized() * 2.6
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
				_smoke(at, 7, 1.7)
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
			"cancel":
				if e.get("reason", "") == "dash":
					_smoke(pos(e.p), 2, 0.54)
			"block":
				_ring(at, 1.5, Color("cfd8ff"), 0.4)
				_shards(at, 9, Color("aab8ff"), Vector2.from_angle(randf() * TAU))
			"hit":
				var d := Vector2(e.dx, e.dy).normalized()
				var force := 2 if e.kill else mini(e.dmg, 3) - 1
				_spray(at, 9 + 7 * force, 9.0 + 2.0 * force, hot(force + 1), d)
				_shards(cur[e.p], 4 + 3 * force, TEAM[e.p].lerp(Color.WHITE, 0.15), d)
				_ring(at, 1.0 + 0.7 * force, BONE, 0.26 + 0.06 * force)
				flash[e.p] = 1.0
				jolt[e.p] = {"at": prev[e.p], "t": 0.0, "d": d, "k": float(force + 1), "hold": [0.06, 0.09, 0.12][force]}
				tumble_way[e.p] = 1.0 if randf() < 0.5 else -1.0
				if e.how != "steam":
					_impact(at, d, force, e.p == me or e.by == me)
					if force > 0 or (sim.players[e.p].hp == 1 if ring == null else e.shattered): _tear(e.p, d, 2 if force == 2 else 1)
				if e.how != "steam" and force > 0: _spill(cur[e.p], d, 1.0 + 0.75 * force, 4 + 7 * force)
				if e.get("pay", false):                    # расплата: удар по пойманному
					_ring(at, 2.4, BONE, 0.4)
					_spray(at, 12, 11.0, BONE, d)
				if e.kill: dim = 1.0 if e.p == me or e.by == me or sim.players.filter(func(q): return q.alive).size() < 2 else 0.4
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
				_ring(at, 2.6, DEEP[ABYSS[int(sim.rules.arena)]], 0.5)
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
	if scars.size() > (26 if light != null else 9): scars.pop_front()

# ---------- кадр ----------
var motion_scale := 1.0
var reduce_flashes := false # Optional PC accessibility; original default remains intact.
func pulse(rate:float,offset:=0.0)->float:
	return 0.0 if tactical and reduce_flashes else sin(clock*rate+offset)
func safe_alpha(p:Weight.Player)->float:
	if p.safe==0 or p.safe>sim.rules.safe-8:return 1.0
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
	shake = maxf(0, shake - dt * (0.25 + shake * 3.0))
	for i in sim.PLAYERS:
		flash[i] = maxf(0, flash[i] - dt * 5.0)
		if not jolt[i].is_empty():
			jolt[i].t += dt
			if jolt[i].t > jolt[i].hold + 0.12: jolt[i] = {}
		var p := sim.players[i]
		var fast := sqrt(p.kx * p.kx + p.ky * p.ky)
		if (p.alive or p.wreck > 0) and fast > 700: tumble[i] += dt * tumble_way[i] * minf(22.0, fast / 110.0)
		else: tumble[i] = lerp_angle(tumble[i], 0.0, minf(1.0, dt * 12.0))
		turned[i] = lerp_angle(turned[i], p.way() * TAU / Weight.N, 1.0 - exp(-dt * 26.0))
	for q: Dictionary in quakes: q.t += dt
	if not quakes.is_empty():
		quakes = quakes.filter(func(q): return q.t < 0.55)
		layers.blocks.queue_redraw()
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
		var lit := (0.52 if ABYSS[int(sim.rules.arena)] == 0 else 0.72) + 0.025 * sin(clock * 1.3) if tactical else (0.37 if ABYSS[int(sim.rules.arena)] == 0 else 0.60) + 0.025 * sin(clock * 1.3)
		abyss.modulate = Color(lit, lit, lit)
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
	var arena := int(sim.rules.arena)
	var base := dark * Color(0.80, 0.81, 0.86) if lively() else dark      # где живой свет, там сам пол темнее
	floor_.modulate = FLOOR_TONES[arena] * base
	layers.blocks.modulate = BLOCK_TONES[arena] * dark * (Color(0.90, 0.90, 0.94) if lively() else Color.WHITE)
	layers.deck.modulate = FLOOR_TONES[arena] * base
	layers.actors.modulate = Color(0.87, 0.87, 0.91) if lively() else Color.WHITE
	layers.frost.modulate = Color(0.72, 0.80, 0.91) * dark                       # полосы опасности не темнеют: по ним уворачиваются
	for b: Dictionary in bits:
		b.t += dt
		b.p += b.v * dt
		b.v *= maxf(0.0, 1.0 - b.drag * dt)
		if b.has("w"): b.r += b.w * dt * maxf(0.0, 1.0 - b.t / b.life)
	var most := 340 if light != null else 140                          # потолок частиц: телефоны слабее
	if bits.size() > most: bits = bits.slice(bits.size() - most)
	bits = bits.filter(func(b): return b.t < b.life)
	for r: Dictionary in rings: r.t += dt
	rings = rings.filter(func(r): return r.t < r.life)
	for j: Dictionary in jets: j.t += dt
	jets = jets.filter(func(j): return j.t < 0.5)
	for s: Dictionary in scars: s.t += dt
	for s: Dictionary in spills: s.t += dt
	for i: int in boing.keys():
		boing[i] -= dt * 3.2
		if boing[i] <= 0: boing.erase(i)
	for c in sim.cores:                            # чем сильнее раскручено, тем быстрее кружит
		if c.state == Weight.HOLD:
			whirl[c.id] += dt * [0, 7.0, 11.0, 17.0][sim.level(c.heat)]
			var hotter: int = sim.players[c.by].up[Weight.HEAT]      # жар: с ядра сыплются искры
			if hotter > 0 and randf() < dt * 14.0 * hotter: _spray(ball(c.id), 1, 3.0, TINT[1], Vector2.from_angle(whirl[c.id] + PI / 2))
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
	if light != null:
		light.visible = rich
		if rich: light.frame(dt)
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
		var speed:=Weight.per(sim.rules.fly[sim.level(c.heat)-1])
		if c.posts>0:speed=speed*int(sim.rules.kick)/100
		if _contact(sim,c.by,way,maxi(1,speed),0,p.id,c.posts>0)==p.id:return i
		# A heat-forged core can hit with its final radius even against cover.
		if c.trait_==Weight.HEAT and way.pts[-1].distance_to(Vector2(p.x,p.y))<int(sim.rules.burst)+Weight.PR/2:return i
	return -1

## Где точка поля на экране.
func on_screen(at: Vector2) -> Vector2: return world.position + at * world.scale

func put(l: Node2D, k: int, at: Vector2, rot := 0.0, s := 1.0, col := Color.WHITE, flat := Vector2.ONE) -> void:
	l.draw_set_transform(at, rot, flat * s)
	l.draw_texture_rect_region(atlas, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 7) * 320 + 5, (k / 7) * 320 + 5, 310, 310), col)     # поля в 5 px: соседний рисунок не просвечивает

## То же без пустых полей рисунка: для того, что лежит на поле десятками. half - половина стороны в клетках.
func _trim(l: Node2D, k: int, at: Vector2, rot: float, s: float, half: float) -> void:
	l.draw_set_transform(at, rot, Vector2(s, s))
	l.draw_texture_rect_region(atlas, Rect2(-half, -half, half * 2, half * 2), Rect2((k % 7) * 320 + 160 - half * 200, (k / 7) * 320 + 160 - half * 200, half * 400, half * 400))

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
	var deep: Color = DEEP[ABYSS[int(sim.rules.arena)]]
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
			put(l, BODY_1, q.p, q.r + 5.0 * k, small, col)
			put(l, HELMS[helms[q.id]], q.p, q.r + 5.0 * k, small, col)
		var out := clampf((q.t - 0.16) / 0.5, 0, 1)
		if out > 0: put(l, SPLASH, q.p, q.r, 0.35 + 1.15 * sqrt(out), Color(deep, 1.0 - out))
	l.draw_set_transform(Vector2.ZERO)

func _paint_frost(l: Node2D) -> void:
	for i: int in sim.ice:                           # лёд: светлые плиты, по краю кромка
		if sim.cells[i] == Weight.FREE: _trim(l, ICE, at_cell(i), PI * ((i * 7 + i / 15) % 2), 1.0, 0.51)      # под ящиком не видно
	l.draw_set_transform(Vector2.ZERO)
	for i: int in sim.ice:
		for n in 4:
			var d := Vector2(Weight.DIRS[n])
			var j := Vector2i(i % sim.W, i / sim.W) + Weight.DIRS[n]
			if j.x < 0 or j.x >= sim.W or j.y < 0 or j.y >= sim.H or sim.ice.has(j.y * sim.W + j.x): continue
			var c := at_cell(i) + d * 0.485
			var s := d.orthogonal() * 0.5
			l.draw_line(c - s, c + s, Color("0b1320"), 0.09)
			l.draw_line(c - s - d * 0.05, c + s - d * 0.05, Color(0.62, 0.78, 0.90, 0.48), 0.035)
	l.draw_set_transform(Vector2.ZERO)

## Есть ли тут пол: следы и брызги над провалом не держатся и падают вместе с плитой.
func _dry(at: Vector2) -> bool:
	return ring.deck(floori(at.x), floori(at.y)) if ring != null else sim.x0 == 0 or sim.inside(int(at.x * Weight.U), int(at.y * Weight.U))

## Нейтральный свет и глубина у кромки пола. Никаких игровых сигналов.
func _paint_ambience(l: Node2D) -> void:
	if ring != null: return
	l.draw_set_transform(Vector2.ZERO)
	var bounds := Rect2(Vector2(sim.x0, sim.y0) / Weight.U, Vector2(sim.x1 - sim.x0, sim.y1 - sim.y0) / Weight.U)
	for k in 7:
		var depth := float(k) * 0.065
		var edge := bounds.grow(-depth)
		if edge.size.x < 0.2 or edge.size.y < 0.2: break
		frame(l, edge, Color(0.04, 0.05, 0.075, 0.18 * (1.0 - float(k) / 7.0)), 0.13)
	# На доке и в кузне холодный рассеянный свет, в цехах приглушённый стальной.
	# Мягкая и медленная смена света не похожа на мигающие ловушки.
	var ambient := Color("738e9d") if int(sim.rules.arena) < 3 else Color("5794a5")
	var glow := 0.13 + 0.018 * sin(clock * 0.64)
	for k in 3:
		var at := bounds.position + Vector2(bounds.size.x * (0.23 + float(k) * 0.27), bounds.size.y * (0.27 if k % 2 == 0 else 0.73))
		put(l, GLOW, at, 0, minf(5.8, bounds.size.y * 0.65), Color(ambient, glow))
	l.draw_set_transform(Vector2.ZERO)

func _paint_ground(l: Node2D) -> void:
	l.draw_set_transform(Vector2.ZERO)
	for q: Dictionary in scuffs:
		if not _dry(q.a) or not _dry(q.b): continue
		var a := clampf((8.0 - q.t) / 3.0, 0, 1)
		var s: Vector2 = (q.b - q.a).normalized().orthogonal() * 0.2
		for m: Vector2 in [s, -s]:
			l.draw_line(q.a + m, q.b + m, Color(0.92, 0.98, 1.0, 0.55 * a) if q.ice else Color(0.03, 0.02, 0.03, 0.55 * a), q.w)
	for i: int in sim.grates:
		if sim.cells[i] == Weight.FREE: put(l, GRATE, at_cell(i), 0, 1.02)
	for q: Dictionary in stamps:                     # выбит: на полу вспыхивает красный круг с заставки
		var k: float = minf(1.0, q.t / 0.09)
		var size: float = q.s * (0.35 + 0.65 * k + 0.10 * sin(k * PI)) * (1.0 + 0.05 * q.t)
		l.draw_set_transform(q.p, q.r, Vector2(size, size))
		l.draw_texture_rect(seal, Rect2(-1, -1, 2, 2), false, Color(1, 1, 1, clampf((1.5 - q.t) / 0.6, 0, 1)))
	for s: Dictionary in spills:                     # шлёпается за десятую секунды и остаётся до конца боя
		if not _dry(s.p) or not _dry(s.p + Vector2.from_angle(s.a) * 0.42 * s.s): continue
		var k: float = minf(1.0, 0.45 + s.t / 0.10)
		put(l, s.k, s.p, s.a, s.s * k, Color(SPILL, 0.88), Vector2(1, s.f))
	for s: Dictionary in scars:
		if _dry(s.p): put(l, s.k, s.p, s.r, s.s, Color(1, 1, 1, clampf(12.0 - s.t, 0, 0.9)))
	for q: Dictionary in junk:                      # сорванная броня лежит на полу
		if q.t >= 0.55 and not _dry(q.p): continue
		var up: float = maxf(0.0, 1.0 - q.t / 0.55)
		put(l, SHADOW, q.p + Vector2(0.05, 0.07) * (1.0 + 4.0 * up), q.r, 0.42, Color(1, 1, 1, 0.8))
		if q.t >= 0.55: put(l, q.k, q.p, q.r, 0.93, Color(q.c.darkened(0.25), minf(1.0, 14.0 - q.t)))
	for i in gone:
		if _dry(gone[i]): put(l, HELMS[helms[i]], gone[i] + Vector2(0.12, 0.1), 2.0 + i, 0.95, Color(0.42, 0.38, 0.4))
	for e: Dictionary in sim.drops:                 # тень подвоза растёт до удара
		var k := clampf(1.0 - e.t / float(Weight.DROP), 0, 1)
		put(l, SHADOW, at_cell(e.c), 0, 0.5 + 0.9 * k, Color(1, 1, 1, 0.5 + 0.5 * k))
	l.draw_set_transform(Vector2.ZERO)

## Всё, что предупреждает: свет от ядер эти цвета не меняет.
func _paint_signals(l: Node2D) -> void:
	for i: int in sim.grates:                        # решётка: краснеет от щелей к краям, за миг до пара горит целиком
		if sim.cells[i] != Weight.FREE: continue
		var v := sim.vent(i)
		if v.x == 1:
			put(l, SOLID, at_cell(i), 0, 0.575, Color(0.95, 0.24, 0.08, 0.08 + 0.34 * v.y))
			put(l, SLOTS, at_cell(i), 0, 1.02, Color(1.0, 0.30 + 0.35 * v.y, 0.12 + 0.2 * v.y, 0.35 + 0.65 * v.y))
		elif v.x == 2: put(l, SLOTS, at_cell(i), 0, 1.02, Color(1.0, 0.93, 0.85, (0.55 if light != null else 0.9) * (1.0 - v.y)))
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
	for q: Dictionary in ghosts: put(l, GHOST, q.p, q.r, MAN, Color(TEAM[q.id].lightened(0.2), 0.5 * (1.0 - q.t / 0.22)))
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
		var way := sim.path(c.x, c.y, c.ang, c.power, c.left, c.bounces, c.posts, c.trait_)
		if c.trait_ == Weight.HEAT:
			var speed := Weight.per(sim.rules.fly[sim.level(c.heat) - 1])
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
		_blow(l, way.pts, c.trait_, hot(c.power), 0.20 if important else 0.10)
		_lane(l, way.pts, hot(c.power), 0.36 if important else 0.095, false)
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
			_blow(l, way.pts, sim.mark(p, power), hot(power), 0.24)
			_lane(l, way.pts, hot(power), 0.54 if on >= 0 else 0.40, true)
			for i: int in way.crates:
				if on < 0 or _along(way.pts, i): marks.append([i, hot(power), true])
			if way.dent >= 0 and on < 0: marks.append([way.dent, hot(power), false])
		else:
			if on == me: _lane(l, way.pts, Color("ff3b20"), 0.23, false)
			# Бросок может пройти мимо, но задеть игрока краем взрыва.
			if sim.mark(p, power) == Weight.HEAT and player.alive:
				way.pts[0] = Vector2(p.x, p.y)
				aim_target(sim, p, way, power)
				var end: Vector2 = way.pts[-1]
				if end.distance_to(here) < sim.rules.burst + Weight.PR:
					_blow(l, way.pts, Weight.HEAT, Color("ff3b20"), 0.20)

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
	for i in sim.PLAYERS:
		var c := sim.cores[i]
		if c.live():                                  # раскалённое ядро освещает пол
			var k := sim.level(c.heat) if c.state == Weight.HOLD else c.power
			put(l, GLOW, ball(i), 0, 1.65 + 0.48 * k, Color(hot(k), 0.10 + 0.06 * k))
	for it: Dictionary in sim.items:
		put(l, GLOW, Vector2(it.x, it.y) / Weight.U, 0, 1.1, Color(TINT[it.kind].darkened(0.25), 0.28))
	for i: int in sim.grates:
		var v := sim.vent(i)
		if v.x == 1 and sim.cells[i] == Weight.FREE: put(l, GLOW, at_cell(i), 0, 1.5, Color(1.0, 0.30, 0.10, 0.30 * v.y))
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
		if sim.cells[i] != Weight.FREE: put(l, UNDER, at_cell(i))
	var cold: bool = sim.rules.arena == 4
	for i in sim.cells.size():
		var k := sim.cells[i]
		if k == Weight.FREE: continue
		var at := at_cell(i)
		var up := 1.0
		if not quakes.is_empty():
			var w := _sway(at)
			at += Vector2(w.x, w.y)
			up += w.z
		if k == Weight.POST: put(l, MOOR, at, 0, up, Color(0.92, 0.92, 0.92))
		elif k == Weight.PILLAR: put(l, PUMP if sim.rules.arena == 1 else (CRYSTAL if cold else PILLAR), at, 0, up, Color.WHITE.darkened(0.14 if sim.rules.arena == 1 else 0.0))
		elif k == Weight.IRON: put(l, IRON, at, 0, 1.02 * up)
		elif k == Weight.GATE: put(l, LOCKED, at, 0, up)
		elif k == Weight.CHEST: continue
		elif k == Weight.BOILER or k == Weight.LIT: put(l, BOILER, at, 0, up)
		else:
			var kind := CRATE_B if (i * 7 + i / 15 * 3) % 5 < 2 else CRATE_A      # рисунок досок чередуется, на игру не влияет
			put(l, kind, at, PI / 2 * ((i * 5 + i / 15) % 4) if kind == CRATE_A else 0.0, 1.02 * up, Color.WHITE.darkened(((i * 13) % 7) * 0.028))
		if cold and k != Weight.GATE and (i * 11 + i / 15) % 5 < 3: _trim(l, SNOW, at, PI / 2 * ((i * 3) % 4), up, 0.57)      # снег на трёх из пяти
	if sim.chest_hp > 0:                             # чем меньше держит, тем больше трещин
		var hurt: float = 1.0 - sim.chest_hp / float(sim.rules.chest_hp)
		put(l, CHEST, at_cell(sim.HUB), 0, 1.14)
		if hurt > 0: put(l, SCAR, at_cell(sim.HUB), 0.4, 0.95, Color(1, 1, 1, 0.5 + 0.5 * hurt))
	l.draw_set_transform(Vector2.ZERO)

func _paint_actors(l: Node2D) -> void:
	for i in sim.PLAYERS:
		var c := sim.cores[i]
		if _shown(c):
			put(l, SHADOW, ball(i) + (Vector2(0.24, 0.3) if c.state == Weight.BACK or c.state == Weight.DRAG else Vector2(0.1, 0.13)), 0, 0.72, Color(1, 1, 1, 0.8))
	for p in sim.players:
		if (p.alive or p.wreck > 0) and p.fall == 0: put(l, SHADOW, pos(p.id) + Vector2(0.10, 0.13), 0, MAN)
	for c in sim.cores:                              # цепь всегда идёт к тому, кто держит ядро
		var p := sim.players[c.by]
		if p.alive and c.state != Weight.HOLD:
			_rope(l, pos(p.id), ball(c.id), TEAM[p.id], Weight.BACK if p.pull > 0 and c.id == p.id or p.tied > 0 or c.snap else c.state, p.up[Weight.CHAIN] if c.id == p.id else 0)      # подтягивается: цепь натянута
	for i in sim.PLAYERS: if sim.cores[i].state != Weight.HOLD: _core(l, i)
	for p in sim.players:
		if p.alive or p.wreck > 0: _man(l, p)
	for i in sim.PLAYERS: if sim.cores[i].state == Weight.HOLD: _core(l, i)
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
		if p.tied > 0:                                 # промахнулся: цепь держит, сейчас по нему бьют больнее
			var k: float = p.tied / float(sim.rules.whiff)
			for n in 4:
				var a := n * PI / 2 + PI / 4
				put(l, CHEVRON, pos(p.id) + Vector2.from_angle(a) * (0.80 + 0.10 * pulse(16.0)), a + PI, 0.42, Color(BONE, 0.95))
			l.draw_set_transform(Vector2.ZERO)
			arc(l, pos(p.id), 0.70, -PI / 2, -PI / 2 + TAU * k, BONE, 0.07, 20)
	for i in sim.PLAYERS: _heat(l, i)
	for p in sim.players:
		if p.alive and (p.grab > 0 or (p.grab_cd > 0 and p.open > 0)):   # отбор: руки вперёд, после промаха боец открыт
			put(l, RING, pos(p.id), 0, 1.0, Color(0.6, 0.95, 1.0, 0.95) if p.grab > 0 else Color(0.5, 0.45, 0.45, 0.5))
	l.draw_set_transform(Vector2.ZERO)

func _rope(l: Node2D, a: Vector2, b: Vector2, col: Color, state: int, up := 0) -> void:      # усиленная цепь толще
	l.draw_set_transform(Vector2.ZERO)
	var d := (b - a).normalized()
	var full := a.distance_to(b)
	if full < 0.45: return
	var slack := 0.0 if state == Weight.BACK else (0.05 if state == Weight.HOME else 0.16)
	var n := maxi(2, int((full - 0.34) / 0.15))
	var side := d.orthogonal()
	var pts := PackedVector2Array()
	for i in n + 1:                                 # провисает волной, натянутая - прямая
		var k := float(i) / n
		pts.append(a + d * lerpf(0.34, full, k) + side * sin(k * PI) * sin(k * 9.0 + clock * 7.0) * slack)
	var fat := 1.0 + 0.28 * up
	for i in n: l.draw_line(pts[i], pts[i + 1], Color("0d0b0d"), 0.14 * fat)
	for i in n:                                      # звенья цепи
		var m := pts[i].lerp(pts[i + 1], 0.5)
		var e := (pts[i + 1] - pts[i]) * 0.36
		l.draw_line(m - e, m + e, col.lightened(0.28) if i % 2 else col.darkened(0.15), (0.082 if i % 2 else 0.055) * fat)

## Ядро выбитого бойца пропадает с поля, как только перестало быть опасным.
func _shown(c: Weight.Core) -> bool: return sim.players[c.id].alive or c.live()

## Ядро. Тёмное безвредно, цветное бьёт.
func _core(l: Node2D, i: int) -> void:
	var c := sim.cores[i]
	var own := sim.players[i]
	if not _shown(c): return
	var at := ball(i)
	put(l, CORES[balls[i]], at, at.x * 1.4 + at.y if balls[i] > 0 else 0.0, _bulk(c), Color.WHITE if own.alive else Color(0.55, 0.55, 0.55))

func _bulk(c: Weight.Core) -> float: return (0.98 if c.state == Weight.HOLD else (1.1 if c.hits() else 0.9)) * (1.0 + 0.07 * sim.players[c.id].up[Weight.HEAT])      # жар: ядро крупнее

func _heat(l: Node2D, i: int) -> void:
	var c := sim.cores[i]
	var own := sim.players[i]
	if not _shown(c): return
	var at := ball(i)
	var k := sim.level(c.heat) if c.state == Weight.HOLD else c.power
	var big := _bulk(c)
	if c.live():
		put(l, CRACKS, at, at.x * 2.0 + at.y * 1.3, big, hot(k))
		put(l, RIM, at, 0, 1.03 * big, hot(k))
	elif c.warm > 0:                                 # раскалено полётом хозяина: светится, но не бьёт
		put(l, CRACKS, at, 0, big, Color(hot(c.warm_lv), 0.65 + 0.3 * pulse(20.0)))
		put(l, RIM, at, 0, 1.03 * big, hot(c.warm_lv))
	else: put(l, RIM, at, 0, 1.03 * big, Color(TEAM[i].darkened(0.3), 0.8 if own.alive else 0.25))
	if own.forge > 0 and own.alive and c.state != Weight.HOLD: put(l, DIAL, at, -clock * 1.3, 0.62, Color(TINT[own.forge], 0.8))
	if c.state == Weight.HOLD:                       # три деления вокруг бойца: сколько уже накрутил
		var p := sim.players[c.by]
		var up := Vector2.UP           # у верхнего края деления переезжают под бойца
		var low := not Rect2(0, 0, sim.W, sim.H).has_point(pos(p.id) + up * 0.95)
		l.draw_set_transform(pos(p.id), 0)
		var got: float = c.heat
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

func _man(l: Node2D, p: Weight.Player) -> void:
	var at := pos(p.id)
	var man := MAN
	var sunk := 0.0                                  # насколько ушёл вниз. На рухнувшей плите цепь тут же вытягивает обратно
	if p.fall > 0:
		var k := p.fall / float(sim.rules.fall)
		sunk = 1.0 - k if ring != null else sin(PI * k)
		man *= 0.97 - 0.31 * sunk
	if not jolt[p.id].is_empty():                     # 0,06-0,12 с дрожит на месте удара, потом его срывает
		var j: Dictionary = jolt[p.id]
		var stay: Vector2 = j.at + j.d * 0.05 * j.k * sin(j.t * 110.0)
		at = stay if j.t < j.hold else stay.lerp(at, minf(1.0, (j.t - j.hold) / 0.10))
	var rot: float = p.face * TAU / Weight.N
	if sim.pc: rot = gaze.angle() if p.id == me and gaze.is_finite() and p.dash == 0 else turned[p.id]      # свой смотрит на курсор без задержки
	var col := TEAM[p.id]
	var a := safe_alpha(p)
	var hit_flash:float=flash[p.id]*(0.42 if tactical and reduce_flashes else 1.0)
	var tint := Color(METAL[metals[p.id]], a).lerp(Color(3, 2.6, 2.2, a), hit_flash)
	var spin := p.core >= 0
	if spin and p.aim >= 0 and not sim.pc: rot = p.aim * TAU / Weight.N       # тело смотрит туда, куда целится
	rot += tumble[p.id]
	if p.fall > 0: tint = Color(tint.darkened(0.35 * sunk), a)
	var n: int = sim.rules.hp                      # пластины вокруг спины: сорванная оставляет место
	var have := p.hp
	if ring != null:
		n = 3
		have = 3 - ceili(p.crack / 34.0)
	for k in n:
		var r := rot + PI + (k - (n - 1) / 2.0) * 1.05
		if k < have: put(l, ARMOR, at, r, man, Color(col, a).lerp(Color(3, 3, 3, a), hit_flash))
		else: put(l, GAP, at, r, man, Color(1, 1, 1, a))
	var walk := sin(step_[p.id] * 5.5) * 0.07 if not spin else 0.0
	var fists := [Vector2(0.23 + walk, 0.31), Vector2(0.23 - walk, -0.31)]
	if spin: fists = [Vector2(0.38, 0.10), Vector2(0.34, -0.11)]
	elif p.grab > 0: fists = [Vector2(0.42, 0.18), Vector2(0.42, -0.18)]
	for f: Vector2 in fists:
		put(l, FIST, at + (f * man).rotated(rot), rot, 1.05 * man, tint)
	put(l, BODY if have >= n else (BODY_2 if have == n - 1 else BODY_1), at, rot + walk * 1.6, man, tint)      # броня ломается на глазах: треснула, потом наплечник сорван
	put(l, HELMS[helms[p.id]], at, rot, 0.98 * man, tint)
	put(l, SLIT, at, rot, 1.05 * man, Color(col.lightened(0.25), a))
	if p.shield:
		put(l, DOME, at, clock * 0.9, 1.12 + 0.03 * sin(clock * 4.0), Color(0.78, 0.84, 1.0, 0.85))

func _paint_fire(l: Node2D) -> void:
	for i: int in boing:
		if sim.cells[i] == Weight.POST: put(l, MOOR, at_cell(i), 0, 1.0 + 0.13 * boing[i] * sin(boing[i] * 19.0), Color.WHITE.lerp(Color(1.5, 1.4, 1.2), boing[i]))
	for i in sim.PLAYERS:                                    # короткий огненный след только за опасным ядром
		var c := sim.cores[i]
		if not c.hits(): continue
		var t: Array = trails[i]
		for k in range(t.size() - 1, 0, -1):
			if t[k][1] < 0: continue
			var w := 1.0 - k / 13.0
			put(l, FLAME, t[k][0], 0, 0.72 * w * w + 0.06, Color(hot(t[k][1]), 0.23 * w))
		put(l, GLOW, pos(sim.PLAYERS + i), 0, 0.8 + 0.25 * c.power, Color(hot(c.power), 0.14 + 0.08 * c.power))
	for i: int in sim.lit:
		var k: float = 1.0 - clampf(sim.lit[i].t / float(sim.rules.fuse), 0, 1)
		put(l, BOILING, at_cell(i), 0, 1.0 + 0.05 * k * pulse(30.0), Color(1.0, 0.5 + 0.4 * k, 0.2 + 0.6 * k, 0.4 + 0.6 * k))
	for i: int in sim.grates:                       # отсвет под паром
		var v := sim.vent(i)
		if v.x < 2 or sim.cells[i] != Weight.FREE: continue
		put(l, GLOW, at_cell(i), 0, 1.2, Color(1.0, 0.80, 0.62, 0.35 * minf(1.0, v.y * 8.0) * (1.0 - v.y * v.y)))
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
			put(l, GLOW, pos(p.id) + Vector2(0.14, 0).rotated(p.face * TAU / Weight.N), 0, 0.42, Color(TEAM[p.id], 0.24))
			if p.pull > 0:                             # летит на цепи
				for s: float in [-0.26, 0.0, 0.26]:
					var back := Vector2(p.vx, p.vy).angle()
					put(l, SPARK, pos(p.id) + Vector2(-0.75, s).rotated(back), back, 0.75, Color(TEAM[p.id].lightened(0.4), 0.55))
			elif p.up[0] > 0 and p.core < 0 and p.vx * p.vx + p.vy * p.vy > 90000:                     # ход: полосы за спиной
				var way := Vector2(p.vx, p.vy).angle()
				for s: float in [[0.0], [-0.22, 0.22], [-0.27, 0.0, 0.27]][p.up[0] - 1]:      # сколько полос, столько и делений хода
					put(l, SPARK, pos(p.id) + Vector2(-0.66, s).rotated(way), way, 0.55 + 0.12 * p.up[0], Color(TINT[0], 0.30 + 0.13 * p.up[0]))
	for q: Dictionary in bursts:                    # вспышка в точке удара: белая, по краю цвет силы
		var k: float = q.t / q.life
		put(l, BURST, q.p, q.a, q.s * (0.7 + 0.5 * k), Color(q.c, 1.0 - k * k))
		put(l, BURST, q.p, q.a, q.s * 0.62 * (0.8 + 0.4 * k), Color(1, 1, 1, (1.0-k)*(0.55 if tactical and reduce_flashes else 1.0)))
	for b: Dictionary in bits:
		if b.k == SPARK:
			var k: float = 1.0 - b.t / b.life
			put(l, SPARK, b.p, b.v.angle(), b.s * (0.6 + b.v.length() * 0.18), Color(b.c, k))
	for r: Dictionary in rings:
		var k: float = r.t / r.life
		put(l, RING, r.p, 0, r.s * (1.0 - pow(1.0 - k, 3)) / 0.7, Color(r.c, (1.0 - k) * 0.55))
	l.draw_set_transform(Vector2.ZERO)

func _paint_walls(l: Node2D) -> void:
	for i: int in sim.grates:                       # столб пара бьёт вверх, прямо в зрителя: клубы растут и тают
		var v := sim.vent(i)
		if v.x < 2 or sim.cells[i] != Weight.FREE: continue
		var a := minf(1.0, v.y * 8.0) * (1.0 - v.y * v.y)
		var puffs := 7 if light != null else 4
		for n in puffs:
			var grow := fposmod(clock * 2.4 + n / float(puffs), 1.0)
			put(l, SMOKE, at_cell(i) + Vector2.from_angle(n * 2.4 + i) * (0.52 if light != null else 0.16) * grow, n * 2.1 + clock * 1.5, 0.40 + (0.95 if light != null else 0.62) * grow, Color(0.90, 0.93, 0.95, a * (0.72 * pow(1.0 - grow, 0.6) if light != null else 1.0 - grow)))
	for q: Dictionary in junk:                      # летящий кусок брони ближе к зрителю
		if q.t < 0.55: put(l, q.k, q.p, q.r, 0.93 + 0.5 * sin(PI * q.t / 0.55), q.c)
	for b: Dictionary in bits:
		var k: float = 1.0 - b.t / b.life
		if b.k == SHARD or b.k == CHIP: put(l, b.k, b.p, b.r, b.s, Color(b.c, minf(1, k * 2.5)))
		elif b.k == SMOKE: put(l, SMOKE, b.p, b.r, b.s * (1.6 - k * 0.8), Color(b.c, b.c.a * k))
	for e: Dictionary in sim.drops:                 # падает сверху: уменьшается к полу
		if e.t < 34:
			var k := maxf(0, e.t / 34.0)
			put(l, BOILER if e.kind == Weight.BOILER else CRATE_A, at_cell(e.c) - Vector2(0.5, 0.9) * k * k, 0, 1.0 + 1.1 * k * k, Color(1, 1, 1, 1.0 - k * 0.6))
	var due: int = sim.rules.chest - sim.tick
	if sim.rules.chest > 0 and due > 0 and due < 40 and sim.duel == 0:
		var k := due / 40.0
		put(l, CHEST, at_cell(sim.HUB) - Vector2(0.4, 1.0) * k * k, 0.5 * k, 1.14 + 1.9 * k * k, Color(1, 1, 1, 1.0 - k * 0.5))
	l.draw_set_transform(Vector2.ZERO)
	if ring != null: return                          # бортов нет
	var a := Vector2.ZERO
	var b := Vector2(sim.W, sim.H)
	var src := Rect2(2 * 320 + 8, 3 * 320 + 8, 304, 304)
	const M := 7.0                                   # борта уходят за край экрана
	var n_ := int(sim.rules.arena)
	var over := sim.W != 15 or tactical              # плита висит над провалом: узкий борт, дальше глубина
	if over: _rim(l, a, b, src)
	elif n_ == 3:                                    # док стоит в воде
		for k in 5:                                     # плитки идут от борта наружу, поэтому на настил не заходят
			for y in (7 if sim.H < 10 else 10):
				for q: Rect2 in [Rect2(a.x - 1.52 * (k + 1), 1.52 * y - 0.8, 1.53, 1.53), Rect2(b.x + 1.52 * k, 1.52 * y - 0.8, 1.53, 1.53)]:
					l.draw_texture_rect_region(atlas, q, Rect2((WATER % 7) * 320 + 8, (WATER / 7) * 320 + 8, 304, 304))
	for r: Rect2 in [Rect2(-M, -M, b.x + 2 * M, a.y + M), Rect2(-M, b.y, b.x + 2 * M, M)] if not over else []:
		var x := r.position.x
		while x < r.end.x:
			l.draw_texture_rect_region(atlas, Rect2(x, r.position.y, 1.6, r.size.y), Rect2(src.position, Vector2(304, 304)))
			x += 1.6
	if n_ != 3 and not over:
		for r: Rect2 in [Rect2(-M, a.y, a.x + M, b.y - a.y), Rect2(b.x, a.y, M, b.y - a.y)]:
			l.draw_texture_rect_region(atlas, r, src)
	var SIDE := 1.2 * (sim.H + 0.6) / 9.6             # край арены с карты: 1024 px на всю высоту
	var from := Rect2(n_ * 128 + 1, 1024 * (a.y + 0.3) / (sim.H + 0.6), 126, 1024 * (b.y - a.y) / (sim.H + 0.6))
	var shade := Color(0.36, 0.43, 0.46) if n_ == 1 else SHADE      # огонь на краю котельной не спорит с огнём удара
	l.draw_texture_rect_region(sides, Rect2(a.x - SIDE - 0.18, a.y, SIDE, b.y - a.y), from, shade)
	l.draw_set_transform(Vector2(b.x + 0.18, 0), 0, Vector2(-1, 1))
	l.draw_texture_rect_region(sides, Rect2(-SIDE, a.y, SIDE, b.y - a.y), from, shade)
	l.draw_set_transform(Vector2.ZERO)
	frame(l, Rect2(a, b - a).grow(0.07), Color("0c0a0c"), 0.16)
	frame(l, Rect2(a, b - a).grow(0.17), Color("6d6163"), 0.07)
	frame(l, Rect2(a, b - a).grow(0.215), Color("a3958f"), 0.02)
	if sim.x0 > 0:                                   # островок: низкий борт по кромке, дальше провал
		var left := Rect2(Vector2(sim.x0, sim.y0) / Weight.U, Vector2(sim.x1 - sim.x0, sim.y1 - sim.y0) / Weight.U)
		frame(l, left.grow(0.07), Color("0c0a0c"), 0.16)
		frame(l, left.grow(0.17), Color("6d6163"), 0.07)
		frame(l, left.grow(0.215), Color("c9b6a6"), 0.03)

## Большая арена: снаружи не стена до края экрана, а узкий борт, за ним провал.
func _rim(l: Node2D, a: Vector2, b: Vector2, src: Rect2) -> void:
	const T := 0.62
	var over := 1.2 * (sim.H + 0.6) / 9.6 + 0.18      # до края бокового рисунка, чтобы углы сошлись
	for y in [a.y - T, b.y]:
		var x := a.x - over
		while x < b.x + over - 0.01:
			var w := minf(1.6, b.x + over - x)
			l.draw_texture_rect_region(atlas, Rect2(x, y, w, T), Rect2(src.position, Vector2(304 * w / 1.6, 118)))
			x += 1.6
		l.draw_rect(Rect2(a.x - over, y - 0.05 if y < 0 else y + T, b.x + 2 * over, 0.05), Color("0c0a0c"))

## Куда улетит враг от моего броска: стрелки до места, где он остановится. Красные - вылетит с арены.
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
			var now := cue.y <= int(sim.rules.precision_ticks)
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
		if q.id == me or not q.alive or q.core < 0: continue
		var way := Vector2.from_angle(q.way() * TAU / Weight.N)
		put(l, CHEVRON, pos(q.id) + way * 0.98, way.angle(), 0.34, Color(hot(sim.level(sim.cores[q.core].heat)), 0.9))
	l.draw_set_transform(Vector2.ZERO)
	# Две скобы на тех, кого достанет ручной возврат.
	var c := sim.cores[me]
	if c.state == Weight.LIE or c.state == Weight.FLY:
		var targets := sim.yank_targets(c)
		var d := (pos(me) - ball(me)).normalized()
		for id in targets:
			var at := pos(id)
			var angle := d.angle()
			for side in [-1, 1]:
				var a: float = angle + side * PI / 2
				arc(l, at, 0.66, a - 0.50, a + 0.50, Color("171114"), 0.13, 5)
				arc(l, at, 0.66, a - 0.50, a + 0.50, BONE, 0.07, 5)
		if not targets.is_empty():
			put(l, CHEVRON, ball(me) + d * 0.60, d.angle(), 0.33, BONE)
	l.draw_set_transform(Vector2.ZERO)
	if sim.tick < 200:
		var way := Vector2.UP
		var low := not Rect2(0, 0, sim.W, sim.H).has_point(pos(me) + way * 1.2)      # у верхнего края стрелка снизу
		l.draw_set_transform(pos(me) + way * (1.0 + 0.1 * sin(clock * 6.0)) * (-1.0 if low else 1.0), PI if low else 0.0)
		l.draw_primitive(PackedVector2Array([Vector2(-0.24, -0.2), Vector2(0.24, -0.2), Vector2(0, 0.12)]), PackedColorArray([Color.WHITE]), PackedVector2Array())
		l.draw_set_transform(Vector2.ZERO)
