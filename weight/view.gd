class_name WeightView
extends Node2D
## Картинка боя: вид строго сверху, тот же рисунок, что на схемах. На исход не влияет.
## Все спрайты в одном атласе (art/weight/bake.js), размеры в клетках поля.

const TEAM: Array[Color] = [Color("e2583d"), Color("6bbcad"), Color("d9ad55"), Color("b0a2dc")]
const BONE := Color("efe6d8")
const EMBER := Color("ff7a45")
enum { SHADOW, BODY, FIST, HORN, GRILL, BELL, WEDGE, SLIT, ARMOR, GAP, CORE, CRACKS, RIM, GLOW, SPARK, RING, SMOKE, SHARD, SCAR, SPEED, HEAT, PLATE, SOCKET, WALL, FLAME, CHEVRON, SOLID, UNDER, PILLAR, CRATE_A, CRATE_B, SPLIT, BOILER, BOILING, LINKS, SHIELD, SKULL, CHIP, JET, DOME }
const ICON := [SPEED, HEAT, LINKS, SHIELD, PLATE, SKULL]
const TINT: Array[Color] = [Color("8fe0d0"), Color("ff9a4d"), Color("e8c27a"), Color("cfd8ff"), Color("efe6d8"), Color("c9f07c")]
const WOOD := Color("d9a273")
const MAN := 0.93                # бойцу нужно место между ящиками

class Layer:
	extends Node2D
	var paint: Callable
	func _draw() -> void: paint.call(self)

var sim: Weight
var me := 0
var atlas: Texture2D
var world := Node2D.new()
var floor_ := Sprite2D.new()
var layers := {}
var prev := []                   # положения на прошлом тике: бойцы, затем ядра
var cur := []
var trails := []
var bits := []                   # летящие частицы
var scars := []                  # следы на полу
var rings := []
var jets := []                   # взрывы котлов: крест из струй
var knock := {}                  # ящики, которые дрожат от удара
var flash := [0.0, 0.0, 0.0, 0.0]
var gone := {}
var shake := 0.0
var night := 0.0                 # раскалённое добела ядро гасит всё вокруг
var box := Rect2(0, 0, 1280, 720)
var zoom := 0.0
var focus := Rect2(0, 0, 15, 9)
var portrait := false
var clock := 0.0
var step_ := [0.0, 0.0, 0.0, 0.0]
var aim_hit := -1                # кого накрывает мой прицел прямо сейчас
var clean := false
var lens := Rect2()              # показать только часть поля (для съёмки)
var drawn := -1

static func picture(name: String) -> Texture2D:
	var img := Image.new()
	img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/weight/%s.webp" % name))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("120f11"))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas = picture("atlas")
	add_child(world)
	floor_.texture = picture("floor")
	floor_.centered = false
	floor_.scale = Vector2(15, 9) / floor_.texture.get_size()
	world.add_child(floor_)
	for n: String in ["ground", "light", "blocks", "actors", "fire", "walls", "marks"]:
		var l := Layer.new()
		l.paint = Callable(self, "_paint_" + n)
		if n == "light" or n == "fire":
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			l.material = m
		world.add_child(l)
		layers[n] = l

func start(s: Weight) -> void:
	sim = s
	bits.clear(); scars.clear(); rings.clear(); gone.clear(); jets.clear(); knock.clear()
	flash = [0.0, 0.0, 0.0, 0.0]
	trails.clear()
	for c in sim.cores: trails.append([])
	cur = _where()
	prev = cur
	shake = 0.0
	night = 0.0
	drawn = -1
	focus = Rect2(0, 0, 15, 9)

func _where() -> Array:
	var a := []
	for p in sim.players: a.append(Vector2(p.x, p.y) / Weight.U)
	for c in sim.cores: a.append(Vector2(c.x, c.y) / Weight.U)
	return a

func sync() -> void:
	prev = cur
	cur = _where()
	for i in 4:
		var t: Array = trails[i]
		t.push_front([cur[4 + i], sim.cores[i].heat if sim.cores[i].live() else -1])
		if t.size() > 17: t.pop_back()
		step_[i] += cur[i].distance_to(prev[i])
	_react()

func pos(i: int) -> Vector2:
	return prev[i].lerp(cur[i], Engine.get_physics_interpolation_fraction())

static func at_cell(i: int) -> Vector2: return Vector2(i % Weight.W + 0.5, i / Weight.W + 0.5)

static func hot(h: float) -> Color:              # накал: багровый, оранжевый, жёлтый, белый
	var k := clampf(h / 3000.0, 0, 1)
	if k < 0.33: return Color(0.95, 0.32, 0.14).lerp(Color(1.0, 0.5, 0.2), k / 0.33)
	if k < 0.66: return Color(1.0, 0.5, 0.2).lerp(Color(1.0, 0.78, 0.42), (k - 0.33) / 0.33)
	return Color(1.0, 0.78, 0.42).lerp(Color(1.0, 0.96, 0.88), (k - 0.66) / 0.34)

# ---------- события ----------
func _spray(at: Vector2, n: int, power: float, col: Color, dir := Vector2.ZERO) -> void:
	for i in n:
		var a := randf() * TAU if dir == Vector2.ZERO else dir.angle() + randfn(0, 0.55)
		bits.append({"k": SPARK, "p": at, "v": Vector2.from_angle(a) * randf_range(0.3, 1.0) * power, "t": 0.0, "life": randf_range(0.18, 0.5), "c": col if i % 3 else BONE, "s": randf_range(0.16, 0.34), "drag": 4.5})

func _shards(at: Vector2, n: int, col: Color, dir: Vector2) -> void:
	for i in n:
		bits.append({"k": SHARD, "p": at, "v": Vector2.from_angle(dir.angle() + randfn(0, 0.8)) * randf_range(2, 7), "t": 0.0, "life": randf_range(0.5, 1.0), "c": col, "s": randf_range(0.22, 0.5), "drag": 5.0, "r": randf() * TAU, "w": randf_range(-12, 12)})

func _smoke(at: Vector2, n: int, size: float) -> void:
	for i in n:
		bits.append({"k": SMOKE, "p": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.4), "t": 0.0, "life": randf_range(0.5, 1.1), "c": Color(0.30, 0.26, 0.27, 0.5), "s": size * randf_range(0.6, 1.1), "drag": 2.0, "r": randf() * TAU, "w": randf_range(-1, 1)})

func _ring(at: Vector2, size: float, col: Color, life := 0.35) -> void:
	rings.append({"p": at, "s": size, "c": col, "t": 0.0, "life": life})

func _chips(at: Vector2, n: int, power: float, dir := Vector2.ZERO) -> void:
	for i in n:
		var a := randf() * TAU if dir == Vector2.ZERO else dir.angle() + randfn(0, 0.9)
		var v := WOOD.darkened(randf_range(0.0, 0.45))
		bits.append({"k": CHIP if i % 4 else SHARD, "p": at + Vector2.from_angle(a) * randf() * 0.3, "v": Vector2.from_angle(a) * randf_range(0.35, 1.0) * power, "t": 0.0, "life": randf_range(0.4, 0.9), "c": v if i % 4 else Color(0.45, 0.42, 0.45), "s": randf_range(0.3, 0.75) if i % 4 else 0.3, "drag": 5.0, "r": randf() * TAU, "w": randf_range(-14, 14)})

func _react() -> void:
	for e: Dictionary in sim.events:
		var at := Vector2(e.get("x", 0), e.get("y", 0)) / Weight.U
		match e.e:
			"spin": _ring(at, 0.6, TEAM[e.p], 0.2)
			"throw":
				_spray(at, 9, 6.0, hot(e.heat), Vector2.from_angle(e.a * TAU / Weight.N))
				_ring(at, 0.6 + 0.7 * e.heat / 3000.0, hot(e.heat), 0.24)
				shake = maxf(shake, 0.02 + 0.09 * e.heat / 3000.0)
			"back":
				_ring(at, 0.6, BONE, 0.2)
				_spray(at, 6, 4.0, TEAM[e.p])
			"home": _ring(at, 0.5, TEAM[e.p], 0.18)
			"bounce":
				_spray(at, 9, 5.5, hot(e.heat))
				_ring(at, 0.55, hot(e.heat), 0.2)
			"scrape":
				_spray(at, 3, 3.0, EMBER)
				knock[Weight.cell(e.x, e.y)] = 1.0
			"crack":
				_chips(at, 5, 3.0)
				knock[Weight.cell(e.x, e.y)] = 1.0
			"break":
				_chips(at, 13, 6.5)
				_smoke(at, 2, 0.8)
				shake = maxf(shake, 0.045)
			"crush": _chips(at, 6, 3.0)
			"land": _smoke(at, 2, 0.6)
			"lit":
				_ring(at, 0.9, EMBER, 0.3)
				_spray(at, 8, 4.0, EMBER)
			"blast":
				var arms := [0.0, 0.0, 0.0, 0.0]                  # сколько клеток накрыло в каждую сторону
				for c: int in e.cells:
					var d := at_cell(c) - at
					if d.x > 0.1: arms[0] = maxf(arms[0], d.x)
					elif d.x < -0.1: arms[1] = maxf(arms[1], -d.x)
					elif d.y > 0.1: arms[2] = maxf(arms[2], d.y)
					elif d.y < -0.1: arms[3] = maxf(arms[3], -d.y)
					_smoke(at_cell(c), 2, 0.9)
					_spray(at_cell(c), 3, 5.0, EMBER)
				jets.append({"p": at, "arms": arms, "t": 0.0})
				_shards(at, 9, Color("c57a4c"), Vector2.from_angle(randf() * TAU))
				_shards(at, 7, Color("8b5a3a"), Vector2.from_angle(randf() * TAU))
				_ring(at, 2.4, Color("ffd9a0"), 0.4)
				_scar(at, 1.9)
				shake = maxf(shake, 0.2)
			"clash":
				_spray(at, 24, 8.5, hot(e.heat))
				_ring(at, 1.6, BONE, 0.32)
				shake = maxf(shake, 0.10)
			"snap":
				_spray(at, 26, 10.0, hot(e.heat))
				_shards(at, 9, TEAM[e.q].lightened(0.2), Vector2.from_angle(randf() * TAU))      # звенья разлетаются
				_ring(at, 1.7, TEAM[e.p], 0.36)
				shake = maxf(shake, 0.12)
			"forge": _ring(at, 0.8, TEAM[e.p], 0.4)
			"perfect":
				_ring(at, 1.7, BONE, 0.42)
				_ring(at, 1.1, TEAM[e.p], 0.3)
				_spray(at, 18, 7.0, BONE)
			"block":
				_ring(at, 1.6, Color("cfd8ff"), 0.45)
				_shards(at, 12, Color("aab8ff"), Vector2.from_angle(randf() * TAU))
				_spray(at, 14, 8.0, Color("cfd8ff"))
				shake = maxf(shake, 0.12)
			"hit":
				var d := Vector2(e.dx, e.dy).normalized()
				_spray(at, 18 + 10 * e.dmg, 9.0, hot(e.heat))
				_spray(at, 10, 9.0, BONE, d)
				_shards(cur[e.p], 4 * e.dmg, TEAM[e.p].lerp(Color.WHITE, 0.15), d)
				_ring(at, 1.1 + 0.4 * e.dmg, hot(e.heat), 0.36)
				_scar(cur[e.p], 0.9 + 0.3 * e.dmg)
				flash[e.p] = 1.0
				shake = maxf(shake, 0.09 * e.dmg)
			"out":
				_shards(at, 22, TEAM[e.p], Vector2.RIGHT.rotated(randf() * TAU))
				_shards(at, 12, Color(0.5, 0.47, 0.5), Vector2.LEFT.rotated(randf() * TAU))
				_smoke(at, 10, 1.4)
				_spray(at, 44, 13.0, EMBER)
				_ring(at, 3.8, BONE, 0.6)
				_ring(at, 2.4, TEAM[e.p], 0.45)
				_scar(at, 2.4)
				gone[e.p] = at
				shake = 0.38
			"pick":
				_ring(at, 1.3, TINT[e.kind], 0.45)
				_spray(at, 12, 4.0, TINT[e.kind])
			"burst":
				_ring(at, 1.6, TINT[5], 0.6)
				_ring(at, 0.9, TINT[5], 0.35)
				_spray(at, 26, 7.0, TINT[5])
				_shards(at, 7, Color("d9e6b0"), Vector2.from_angle(randf() * TAU))
				for i in 12: bits.append({"k": SMOKE, "p": at + Vector2.from_angle(i * TAU / 12) * randf_range(0.3, 1.2), "v": Vector2.from_angle(i * TAU / 12) * 0.5, "t": 0.0, "life": randf_range(0.7, 1.3), "c": Color(0.42, 0.62, 0.16, 0.55), "s": randf_range(0.8, 1.3), "drag": 2.0, "r": randf() * TAU, "w": randf_range(-1, 1)})
			"curse":
				_ring(at, 1.4, TINT[5], 0.5)
				_smoke(at, 4, 0.9)
			"dropped":
				_ring(at, 1.1, Color(0.6, 0.55, 0.55), 0.3)
				_smoke(at, 4, 0.8)
				shake = maxf(shake, 0.05)
			"press": shake = maxf(shake, 0.16)

func _scar(at: Vector2, s: float) -> void:
	scars.append({"p": at, "s": s, "r": randf() * TAU, "t": 0.0})
	if scars.size() > 16: scars.pop_front()

# ---------- кадр ----------
func _process(dt: float) -> void:
	if sim == null:
		return
	clock += dt
	shake = maxf(0, shake - dt * (0.25 + shake * 3.0))
	for i in 4: flash[i] = maxf(0, flash[i] - dt * 5.0)
	for b: Dictionary in bits:
		b.t += dt
		b.p += b.v * dt
		b.v *= maxf(0.0, 1.0 - b.drag * dt)
		if b.has("w"): b.r += b.w * dt * maxf(0.0, 1.0 - b.t / b.life)
	if bits.size() > 260: bits = bits.slice(bits.size() - 260)       # потолок частиц для слабых телефонов
	bits = bits.filter(func(b): return b.t < b.life)
	for r: Dictionary in rings: r.t += dt
	rings = rings.filter(func(r): return r.t < r.life)
	for j: Dictionary in jets: j.t += dt
	jets = jets.filter(func(j): return j.t < 0.5)
	for s: Dictionary in scars: s.t += dt
	var white: bool = sim.cores.any(func(c): return c.live() and c.heat >= sim.rules.white)
	night = move_toward(night, 1.0 if white else 0.0, dt * 4.0)
	floor_.modulate = Color.WHITE.lerp(Color(0.56, 0.5, 0.56), night)
	layers.blocks.modulate = Color.WHITE.lerp(Color(0.66, 0.6, 0.64), night)
	# камера подбирается к полю, когда борта сходятся
	var want := Rect2(sim.x0, sim.y0, sim.x1 - sim.x0, sim.y1 - sim.y0)
	want = Rect2(want.position / Weight.U, want.size / Weight.U)
	focus.position = focus.position.lerp(want.position, minf(1, dt * 1.6))
	focus.size = focus.size.lerp(want.size, minf(1, dt * 1.6))
	var f := (lens if lens.size.x > 0 else focus).grow(0.30)
	var size := Vector2(f.size.y, f.size.x) if portrait else f.size
	zoom = minf(minf(box.size.x / size.x, box.size.y / size.y), 1.45 * minf(box.size.x / (9.6 if portrait else 15.6), box.size.y / (15.6 if portrait else 9.6)) if lens.size.x == 0 else 1e9)
	world.rotation = PI / 2 if portrait else 0.0
	world.scale = Vector2(zoom, zoom)
	var off := Vector2(sin(clock * 71.0), cos(clock * 83.0)) * shake * zoom
	world.position = box.get_center() - (f.get_center() * zoom).rotated(world.rotation) + off
	for n: String in layers:                       # ящики перерисовываются, только когда меняются
		if n != "blocks": layers[n].queue_redraw()
	if drawn != sim.changed or not knock.is_empty():
		drawn = sim.changed
		layers.blocks.queue_redraw()
	for i: int in knock.keys():
		knock[i] -= dt * 6.0
		if knock[i] <= 0: knock.erase(i)

func put(l: Node2D, k: int, at: Vector2, rot := 0.0, s := 1.0, col := Color.WHITE, flat := Vector2.ONE) -> void:
	l.draw_set_transform(at, rot, flat * s)
	l.draw_texture_rect_region(atlas, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 7) * 320 + 5, (k / 7) * 320 + 5, 310, 310), col)     # поля в 5 px: соседний рисунок не просвечивает

func _paint_ground(l: Node2D) -> void:
	for s: Dictionary in scars:
		put(l, SCAR, s.p, s.r, s.s, Color(1, 1, 1, clampf(12.0 - s.t, 0, 0.9)))
	for i in gone:
		put(l, [HORN, GRILL, BELL, WEDGE][i], gone[i] + Vector2(0.12, 0.1), 2.0 + i, 0.95, Color(0.42, 0.38, 0.4))
	for i: int in sim.lit:                          # куда ударят струи: чем ближе взрыв, тем чаще мигает
		var t: int = sim.lit[i].t
		var on := 0.30 + 0.28 * sin(clock * (14.0 + 26.0 * (1.0 - t / 48.0)))
		for c: int in sim.cross(i):
			if c != i: put(l, SOLID, at_cell(c), 0, 0.575, Color(0.95, 0.30, 0.10, on))
	for e: Dictionary in sim.drops:                 # тень подвоза растёт до удара
		var k := clampf(1.0 - e.t / float(Weight.DROP), 0, 1)
		put(l, SHADOW, at_cell(e.c), 0, 0.5 + 0.9 * k, Color(1, 1, 1, 0.5 + 0.5 * k))
		l.draw_set_transform(at_cell(e.c), 0, Vector2.ONE)
		l.draw_rect(Rect2(-0.46, -0.46, 0.92, 0.92), Color(BONE, 0.25 + 0.3 * k), false, 0.03)
	var p := sim.players[me]
	for it: Dictionary in sim.items:
		var can: bool = clean or not p.alive or sim.wants(p, it.kind)
		var grow := 1.0 + 0.5 * maxf(0, 1.0 - it.t / 9.0)
		var a := (1.0 if can else 0.4) if it.kind != Weight.SKULL or it.t < 720 or (it.t / 8) % 2 else 0.3
		put(l, ICON[it.kind], Vector2(it.x, it.y) / Weight.U, -world.rotation, (0.98 + 0.05 * sin(clock * 5.0 + it.x)) * grow, Color(1, 1, 1, a))
	l.draw_set_transform(Vector2.ZERO)

func _paint_light(l: Node2D) -> void:
	for i in 4:
		var c := sim.cores[i]
		if c.live():                                  # ядро освещает пол
			var k := 0.4 + 0.6 * c.heat / 3000.0
			put(l, GLOW, pos(4 + i), 0, 2.2 + 2.6 * k * k, Color(hot(c.heat), 0.32 * k + 0.08 + 0.12 * night))
		elif c.state == Weight.LIE and c.heat > 0:
			put(l, GLOW, pos(4 + i), 0, 1.2, Color(hot(c.heat), 0.25 * c.heat / 3000.0))
	for it: Dictionary in sim.items:
		put(l, GLOW, Vector2(it.x, it.y) / Weight.U, 0, 1.1, Color(TINT[it.kind].darkened(0.25), 0.30 + 0.08 * sin(clock * 5.0 + it.x)))
	for i: int in sim.lit:
		put(l, GLOW, at_cell(i), 0, 2.4, Color(1.0, 0.36, 0.12, 0.45 + 0.2 * sin(clock * 30.0)))
	var p := sim.players[me]
	if p.alive and not clean:
		put(l, GLOW, pos(me), 0, 1.25, Color(TEAM[me], 0.30))

func _paint_blocks(l: Node2D) -> void:
	for i in sim.cells.size():
		if sim.cells[i] != Weight.FREE: put(l, UNDER, at_cell(i))
	for i in sim.cells.size():
		var k := sim.cells[i]
		if k == Weight.FREE: continue
		var at := at_cell(i)
		if knock.has(i): at += Vector2(randf() - 0.5, randf() - 0.5) * 0.09 * knock[i]
		if k == Weight.PILLAR: put(l, PILLAR, at)
		elif k == Weight.BOILER or k == Weight.LIT: put(l, BOILER, at)
		else:
			var kind := CRATE_B if (i * 7 + i / 15 * 3) % 5 < 2 else CRATE_A      # рисунок досок чередуется, на игру не влияет
			put(l, kind, at, PI / 2 * ((i * 5 + i / 15) % 4) if kind == CRATE_A else 0.0, 1.02, Color.WHITE.darkened(((i * 13) % 7) * 0.028))
			if k == Weight.CRACK: put(l, SPLIT, at)
	l.draw_set_transform(Vector2.ZERO)

func _paint_actors(l: Node2D) -> void:
	for i in 4:
		var c := sim.cores[i]
		if sim.players[i].alive or c.state != Weight.HOME:
			put(l, SHADOW, pos(4 + i) + (Vector2(0.24, 0.3) if c.state == Weight.BACK else Vector2(0.1, 0.13)), 0, 0.72, Color(1, 1, 1, 0.8))
	for p in sim.players:
		if p.alive: put(l, SHADOW, pos(p.id) + Vector2(0.10, 0.13), 0, MAN)
	for c in sim.cores:                              # цепь всегда идёт к тому, кто держит ядро
		var p := sim.players[c.by]
		if p.alive and c.state != Weight.LOOSE:
			_rope(l, pos(p.id), pos(4 + c.id), TEAM[p.id], c.state)
	for i in 4: _core(l, i)
	for p in sim.players:
		if p.alive: _man(l, p)
	l.draw_set_transform(Vector2.ZERO)

func _rope(l: Node2D, a: Vector2, b: Vector2, col: Color, state: int) -> void:
	l.draw_set_transform(Vector2.ZERO)
	var d := (b - a).normalized()
	var full := a.distance_to(b)
	if full < 0.45: return
	var slack := 0.0 if state == Weight.SPIN or state == Weight.BACK else (0.05 if state == Weight.HOME else 0.16)
	var n := maxi(2, int((full - 0.34) / 0.15))
	var side := d.orthogonal()
	var pts := PackedVector2Array()
	for i in n + 1:                                 # провисает волной, натянутая - прямая
		var k := float(i) / n
		pts.append(a + d * lerpf(0.34, full, k) + side * sin(k * PI) * sin(k * 9.0 + clock * 7.0) * slack)
	l.draw_polyline(pts, Color("0d0b0d"), 0.14)
	for i in n:                                      # звенья цепи
		var m := pts[i].lerp(pts[i + 1], 0.5)
		var e := (pts[i + 1] - pts[i]) * 0.36
		l.draw_line(m - e, m + e, col.lightened(0.28) if i % 2 else col.darkened(0.15), 0.082 if i % 2 else 0.055)

func _core(l: Node2D, i: int) -> void:
	var c := sim.cores[i]
	var p := sim.players[c.by]
	if not sim.players[i].alive and c.state == Weight.HOME:
		return
	var at := pos(4 + i)
	var roll := at.x * 2.0 + at.y * 1.3
	var big := 1.12 if c.state == Weight.BACK else 1.0
	put(l, CORE, at, 0, big, Color.WHITE if sim.players[i].alive else Color(0.6, 0.6, 0.6))
	if c.heat > 0:
		put(l, CRACKS, at, roll, big, Color(hot(c.heat), 1.0 if c.live() else c.heat / 3000.0))
	var puls := 1.0 + (0.09 * sin(clock * 26.0) if c.heat >= sim.rules.white and c.live() else 0.0)
	var col: Color = TEAM[c.by].lightened(0.12)
	put(l, RIM, at, 0, 1.03 * puls * big, col if c.live() else Color(col.darkened(0.35), 0.9 if p.alive else 0.3))
	if c.state == Weight.LOOSE and sim.players[i].alive:     # цепь куётся заново
		l.draw_set_transform(at, 0)
		l.draw_arc(Vector2.ZERO, 0.5, -PI / 2, -PI / 2 + TAU * (1.0 - clampf(c.forge / float(sim.rules.forge), 0, 1)), 28, Color(TEAM[i].lightened(0.2), 0.95), 0.06)

func _man(l: Node2D, p: Weight.Player) -> void:
	var at := pos(p.id)
	var rot := p.face * TAU / Weight.N
	var col := TEAM[p.id]
	var a := 1.0 if p.safe == 0 or p.safe > sim.rules.safe - 8 else (0.55 if (p.safe / 5) % 2 else 1.0)
	var tint := Color(1.28, 1.22, 1.24, a).lerp(Color(3, 2.6, 2.2, a), flash[p.id])
	if p.curse >= 0: tint = tint.lerp(Color(0.9, 1.35, 0.6, a), 0.55)
	var spin := p.core >= 0
	if spin:                                        # тело доворачивает за ядром
		rot = (pos(4 + p.core) - at).angle()
	var n: int = sim.rules.hp                      # пластины вокруг спины: сорванная оставляет место
	for k in n:
		var r := rot + PI + (k - (n - 1) / 2.0) * 0.98
		if k < p.hp: put(l, ARMOR, at, r, MAN, Color(col, a).lerp(Color(3, 3, 3, a), flash[p.id]))
		else: put(l, GAP, at, r, MAN, Color(1, 1, 1, a))
	var walk := sin(step_[p.id] * 5.5) * 0.07 if not spin else 0.0
	var fists := [Vector2(0.23 + walk, 0.31), Vector2(0.23 - walk, -0.31)]
	if spin: fists = [Vector2(0.38, 0.10), Vector2(0.34, -0.11)]
	for f: Vector2 in fists:
		put(l, FIST, at + (f * MAN).rotated(rot), rot, 1.05 * MAN, tint)
	put(l, BODY, at, rot + walk * 1.6, MAN, tint)
	put(l, [HORN, GRILL, BELL, WEDGE][p.id], at, rot, 0.98 * MAN, tint)
	put(l, SLIT, at, rot, 1.05 * MAN, Color(col.lightened(0.25), a))
	if p.shield:
		put(l, DOME, at, clock * 0.9, 1.12 + 0.03 * sin(clock * 4.0), Color(0.78, 0.84, 1.0, 0.85))
	if p.curse >= 0:
		put(l, SKULL, at + Vector2(0, -0.72 - 0.05 * sin(clock * 5.0)).rotated(-world.rotation), -world.rotation, 0.62)

func _paint_fire(l: Node2D) -> void:
	for i in 4:                                    # огненный след, по краю цвет хозяина
		var c := sim.cores[i]
		var t: Array = trails[i]
		for k in range(t.size() - 1, 1, -1):
			if t[k][1] < 0:
				continue
			var w := 1.0 - k / 17.0
			if c.live(): put(l, FLAME, t[k][0], 0, 1.05 * w, Color(TEAM[c.by], 0.16 * w))
			put(l, FLAME, t[k][0], 0, (0.86 + 0.35 * t[k][1] / 3000.0) * w * w + 0.06, Color(hot(t[k][1]), 0.34 * w))
		if c.live():
			put(l, GLOW, pos(4 + i), 0, 0.75 + 0.9 * c.heat / 3000.0, Color(hot(c.heat), 0.06 + 0.36 * c.heat / 3000.0))
	for i: int in sim.lit:
		var k: float = 1.0 - clampf(sim.lit[i].t / 48.0, 0, 1)
		put(l, BOILING, at_cell(i), 0, 1.0 + 0.05 * sin(clock * 40.0), Color(1.0, 0.5 + 0.4 * k, 0.2 + 0.6 * k, 0.6 + 0.4 * k))
		if randf() < 0.5: bits.append({"k": SMOKE, "p": at_cell(i), "v": Vector2.from_angle(randf() * TAU) * 2.4, "t": 0.0, "life": 0.4, "c": Color(0.75, 0.68, 0.66, 0.4), "s": 0.4, "drag": 3.0, "r": randf() * TAU, "w": 1.0})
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
			put(l, GLOW, pos(p.id) + Vector2(0.14, 0).rotated(p.face * TAU / Weight.N), 0, 0.42, Color(TEAM[p.id], 0.6))
			if p.up[1] > 0:                               # жар: тлеют перчатки
				put(l, GLOW, pos(p.id) + Vector2(0.28, 0).rotated(p.face * TAU / Weight.N), 0, 0.5 + 0.1 * p.up[1], Color(1.0, 0.45, 0.16, 0.2 * p.up[1]))
			if p.up[0] > 0 and p.core < 0 and p.vx * p.vx + p.vy * p.vy > 90000:                     # ход: полосы за спиной
				var way := Vector2(p.vx, p.vy).angle()
				for s: float in [-0.22, 0.22]:
					put(l, SPARK, pos(p.id) + Vector2(-0.62, s).rotated(way), way, 0.36 + 0.1 * p.up[0], Color(TINT[0], 0.16 * p.up[0]))
	for b: Dictionary in bits:
		if b.k == SPARK:
			var k: float = 1.0 - b.t / b.life
			put(l, SPARK, b.p, b.v.angle(), b.s * (0.6 + b.v.length() * 0.18), Color(b.c, k))
	for r: Dictionary in rings:
		var k: float = r.t / r.life
		put(l, RING, r.p, 0, r.s * (1.0 - pow(1.0 - k, 3)) / 0.7, Color(r.c, (1.0 - k) * 0.8))
	l.draw_set_transform(Vector2.ZERO)

func _paint_walls(l: Node2D) -> void:
	for b: Dictionary in bits:
		var k: float = 1.0 - b.t / b.life
		if b.k == SHARD or b.k == CHIP: put(l, b.k, b.p, b.r, b.s, Color(b.c, minf(1, k * 2.5)))
		elif b.k == SMOKE: put(l, SMOKE, b.p, b.r, b.s * (1.6 - k * 0.8), Color(b.c, b.c.a * k))
	for e: Dictionary in sim.drops:                 # падает сверху: уменьшается к полу
		if e.t < 34:
			var k := maxf(0, e.t / 34.0)
			put(l, BOILER if e.kind == Weight.BOILER else CRATE_A, at_cell(e.c) - Vector2(0.5, 0.9).rotated(-world.rotation) * k * k, 0, 1.0 + 1.1 * k * k, Color(1, 1, 1, 1.0 - k * 0.6))
	l.draw_set_transform(Vector2.ZERO)
	var a := Vector2(sim.x0, sim.y0) / Weight.U
	var b := Vector2(sim.x1, sim.y1) / Weight.U
	var src := Rect2(2 * 320 + 8, 3 * 320 + 8, 304, 304)
	const M := 7.0                                   # борта уходят за край экрана
	for r: Rect2 in [Rect2(-M, -M, 15 + 2 * M, a.y + M), Rect2(-M, b.y, 15 + 2 * M, 9 + M - b.y)]:
		var x := r.position.x
		while x < r.end.x:
			l.draw_texture_rect_region(atlas, Rect2(x, r.position.y, 1.6, r.size.y), Rect2(src.position, Vector2(304, 304)))
			x += 1.6
	for r: Rect2 in [Rect2(-M, a.y, a.x + M, b.y - a.y), Rect2(b.x, a.y, 15 + M - b.x, b.y - a.y)]:
		l.draw_texture_rect_region(atlas, r, src)
	l.draw_rect(Rect2(a, b - a).grow(0.07), Color("0c0a0c"), false, 0.16)
	l.draw_rect(Rect2(a, b - a).grow(0.17), Color("6d6163"), false, 0.07)
	l.draw_rect(Rect2(a, b - a).grow(0.215), Color("a3958f"), false, 0.02)
	if sim.phase < Weight.PRESS.size() - 1:        # куда сойдутся борта
		var at: int = int(sim.rules.press[sim.phase]) * Weight.TPS
		if sim.tick > at - Weight.WARN:
			var q := Vector2(Weight.PRESS[sim.phase + 1])
			var on := 0.35 + 0.35 * sin(clock * 12.0)
			var inner := Rect2(q, Vector2(15, 9) - 2 * q)
			for r: Rect2 in [Rect2(a, Vector2(b.x - a.x, q.y - a.y)), Rect2(a.x, inner.end.y, b.x - a.x, b.y - inner.end.y), Rect2(a.x, q.y, q.x - a.x, inner.size.y), Rect2(inner.end.x, q.y, b.x - inner.end.x, inner.size.y)]:
				if r.size.x > 0.02 and r.size.y > 0.02: l.draw_rect(r, Color(0.88, 0.27, 0.12, on * 0.32))
			l.draw_rect(inner, Color(EMBER, on + 0.2), false, 0.06)

func _paint_marks(l: Node2D) -> void:
	aim_hit = -1
	for p in sim.players:
		if p.core < 0:
			continue
		var c := sim.cores[p.core]
		var mine := p.id == me and not clean
		var a := sim.aim(p, c)
		if not mine and c.heat < 500: continue
		var way := sim.path(c.x, c.y, a.x, c.heat, sim.reach(p))
		var pts: PackedVector2Array = way.pts
		pts[0] = pos(4 + p.core) * Weight.U
		var col := TEAM[p.id].lightened(0.25)
		var lock := a.y >= 0
		if mine:                                       # моя линия вспыхивает, когда ложится на соперника
			if lock: aim_hit = a.y
			col = Color.WHITE if lock else BONE
			for i: int in way.crates:                     # какие ящики пробьёт
				l.draw_set_transform(at_cell(i), 0)
				l.draw_rect(Rect2(-0.44, -0.44, 0.88, 0.88), Color(hot(c.heat), 0.75), false, 0.05)
			l.draw_set_transform(Vector2.ZERO)
		elif a.y == me and not clean: col = Color("ff5236") if fmod(clock, 0.16) < 0.09 else Color.WHITE
		for k in pts.size() - 1:
			var u := pts[k] / Weight.U
			var v := pts[k + 1] / Weight.U
			if u.distance_to(v) > 0.05:
				var strong := lock and (mine or a.y == me)
				l.draw_dashed_line(u, v, Color(col, (0.95 if strong else 0.6) * (1.0 - 0.3 * k) if mine or strong else 0.32), 0.085 if strong else 0.05, 0.2)
		if mine:
			l.draw_set_transform(pts[pts.size() - 1] / Weight.U, clock * 2.0)
			for k in 4: l.draw_arc(Vector2.ZERO, 0.24, k * PI / 2 + 0.3, k * PI / 2 + 1.2, 8, Color(col, 0.8), 0.05)
			l.draw_set_transform(Vector2.ZERO)
	var p := sim.players[me]
	if clean or not p.alive:
		return
	if aim_hit >= 0:
		put(l, RING, pos(aim_hit), 0, 0.95 + 0.08 * sin(clock * 30.0), Color(1, 1, 1, 0.95))
	var c := sim.cores[me]
	if (c.state == Weight.LIE or c.state == Weight.FLY) and c.by == me:     # путь рывка: кого заденет по дороге назад
		l.draw_set_transform(Vector2.ZERO)
		var u := pos(4 + me)
		var v := pos(me)
		var d := (v - u).normalized()
		var n := int(u.distance_to(v) / 0.55)
		for i in n:
			var m := u + d * (0.45 + i * 0.55 + fmod(clock * 1.6, 0.55))
			if m.distance_to(v) > 0.5: put(l, CHEVRON, m, d.angle(), 0.26, Color(BONE, 0.55))
	if sim.incoming(p, 24) >= 0:                    # чужое на подлёте: сжимается кольцо перехвата
		put(l, RING, pos(me), 0, 1.05, Color(0.6, 0.95, 1.0, 0.9))
	l.draw_set_transform(Vector2.ZERO)
	if sim.tick < 200:
		var at := pos(me) + Vector2(0, -1.0 - 0.1 * sin(clock * 6.0)).rotated(-world.rotation)
		l.draw_set_transform(at, -world.rotation)
		l.draw_colored_polygon(PackedVector2Array([Vector2(-0.24, -0.2), Vector2(0.24, -0.2), Vector2(0, 0.12)]), TEAM[me].lightened(0.2))
		l.draw_set_transform(Vector2.ZERO)
