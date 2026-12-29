class_name WeightView
extends Node2D
## Картинка боя: вид строго сверху, тот же рисунок, что на схемах. На исход не влияет.
## Все спрайты в одном атласе (art/weight/bake.js), размеры в клетках поля.

const TEAM: Array[Color] = [Color("e2583d"), Color("6bbcad"), Color("d9ad55"), Color("b0a2dc")]
const BONE := Color("efe6d8")
const EMBER := Color("ff7a45")
const CELL := 1.6                # сторона спрайта атласа в клетках поля
enum { SHADOW, BODY, FIST, HORN, GRILL, BELL, WEDGE, SLIT, ARMOR, GAP, CORE, CRACKS, RIM, GLOW, SPARK, RING, SMOKE, SHARD, SCAR, RUN, HEAT, PLATE, SOCKET, WALL, FLAME, CHEVRON, SOLID }

class Layer:
	extends Node2D
	var paint: Callable
	func _draw() -> void: paint.call(self)

var sim: Weight
var me := 0
var atlas: Texture2D
var world := Node2D.new()
var layers := {}
var prev := []                   # положения на прошлом тике: бойцы, затем ядра
var cur := []
var trails := []
var bits := []                   # летящие частицы
var scars := []                  # следы на полу
var rings := []
var flash := [0.0, 0.0, 0.0, 0.0]
var gone := {}
var shake := 0.0
var box := Rect2(0, 0, 1280, 720)
var zoom := 0.0
var focus := Rect2(0, 0, 15, 9)
var portrait := false
var clock := 0.0
var step_ := [0.0, 0.0, 0.0, 0.0]
var aim_hit := -1                # кого накрывает моя линия прямо сейчас
var clean := false
var lens := Rect2()              # показать только часть поля (для съёмки)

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
	var floor_ := Sprite2D.new()
	floor_.texture = picture("floor")
	floor_.centered = false
	floor_.scale = Vector2(15, 9) / floor_.texture.get_size()
	world.add_child(floor_)
	for n: String in ["ground", "light", "actors", "fire", "walls", "marks"]:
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
	bits.clear(); scars.clear(); rings.clear(); gone.clear()
	flash = [0.0, 0.0, 0.0, 0.0]
	trails.clear()
	for c in sim.cores: trails.append([])
	cur = _where()
	prev = cur
	shake = 0.0
	focus = Rect2(0, 0, 15, 9)

func _where() -> Array:
	var a := []
	for p in sim.players: a.append(Vector2(p.x, p.y) / Weight.U)
	for c in sim.cores: a.append(Vector2(c.x, c.y) / Weight.U)
	return a

func sync() -> void:
	prev = cur
	cur = _where()
	for i in sim.cores.size():
		var t: Array = trails[i]
		t.push_front([cur[4 + i], sim.cores[i].heat if sim.cores[i].live else -1])
		if t.size() > 17: t.pop_back()
	for i in 4:
		step_[i] += cur[i].distance_to(prev[i])
	_react()

func pos(i: int) -> Vector2:
	return prev[i].lerp(cur[i], Engine.get_physics_interpolation_fraction())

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

func _react() -> void:
	for e: Dictionary in sim.events:
		var at := Vector2(e.get("x", 0), e.get("y", 0)) / Weight.U
		match e.e:
			"throw":
				_spray(at, 7, 5.0, hot(e.heat), Vector2.from_angle(e.a * TAU / Weight.N))
				_ring(at, 0.7, hot(e.heat), 0.22)
				shake = maxf(shake, 0.02 + 0.03 * e.heat / 3000.0)
			"bounce":
				if e.live:
					_spray(at, 8, 5.0, hot(e.heat))
					_ring(at, 0.55, hot(e.heat), 0.2)
			"clank": _spray(at, 4, 3.0, EMBER)
			"cool": _smoke(at, 2, 0.6)
			"clash":
				if e.heat > 0:
					_spray(at, 22 if e.both else 10, 8.0, hot(e.heat))
					_ring(at, 1.5 if e.both else 0.9, BONE, 0.32)
					shake = maxf(shake, 0.10 if e.both else 0.04)
			"steal":
				_ring(at, 1.2, TEAM[e.p], 0.35)
				_spray(at, 10, 5.0, TEAM[e.p])
			"perfect":
				_ring(at, 1.4, BONE, 0.4)
				_spray(at, 14, 6.0, BONE)
			"hit":
				var d := Vector2(e.dx, e.dy).normalized()
				_spray(at, 18 + 14 * e.dmg, 9.0, hot(e.heat))
				_spray(at, 10, 9.0, BONE, d)
				_shards(cur[e.p], 4 * e.dmg, TEAM[e.p].lerp(Color.WHITE, 0.15), d)
				_ring(at, 1.1 + 0.5 * e.dmg, hot(e.heat), 0.36)
				_scar(cur[e.p], 0.9 + 0.4 * e.dmg)
				flash[e.p] = 1.0
				shake = maxf(shake, 0.10 * e.dmg)
			"out":
				_shards(at, 18, TEAM[e.p], Vector2.RIGHT.rotated(randf() * TAU))
				_shards(at, 10, Color(0.5, 0.47, 0.5), Vector2.LEFT.rotated(randf() * TAU))
				_smoke(at, 9, 1.3)
				_spray(at, 36, 11.0, EMBER)
				_ring(at, 3.4, BONE, 0.55)
				_scar(at, 2.2)
				gone[e.p] = at
				shake = 0.32
			"hook": _spray(Vector2(sim.pillars[e.i]) / Weight.U, 6, 3.0, TEAM[e.p])
			"pick":
				_ring(at, 1.3, [Color("8fe0d0"), Color("ff9a4d"), BONE][e.kind], 0.45)
				_spray(at, 12, 4.0, [Color("8fe0d0"), Color("ff9a4d"), BONE][e.kind])
			"press": shake = maxf(shake, 0.16)

func _scar(at: Vector2, s: float) -> void:
	scars.append({"p": at, "s": s, "r": randf() * TAU, "t": 0.0})
	if scars.size() > 14: scars.pop_front()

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
	bits = bits.filter(func(b): return b.t < b.life)
	for r: Dictionary in rings: r.t += dt
	rings = rings.filter(func(r): return r.t < r.life)
	for s: Dictionary in scars: s.t += dt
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
	for l: Layer in layers.values():
		l.queue_redraw()

func put(l: Node2D, k: int, at: Vector2, rot := 0.0, s := 1.0, col := Color.WHITE, flat := Vector2.ONE) -> void:
	l.draw_set_transform(at, rot, flat * s)
	l.draw_texture_rect_region(atlas, Rect2(-CELL / 2, -CELL / 2, CELL, CELL), Rect2((k % 7) * 320, (k / 7) * 320, 320, 320), col)

func _paint_ground(l: Node2D) -> void:
	for s: Dictionary in scars:
		put(l, SCAR, s.p, s.r, s.s, Color(1, 1, 1, clampf(12.0 - s.t, 0, 0.9)))
	for i in gone:
		put(l, [HORN, GRILL, BELL, WEDGE][i], gone[i] + Vector2(0.12, 0.1), 2.0 + i, 0.95, Color(0.42, 0.38, 0.4))
	if not sim.rules.items:
		return
	var left: int = sim.next_wave() - sim.tick       # гнёзда и отсчёт до следующей волны
	for i in 4:
		var at := Vector2(sim._spot(i)) / Weight.U
		put(l, SOCKET, at)
		if left < 240 and left > 0:
			var k: int = Weight.WAVES[(sim.wave + 1) % 3][i / 2]
			l.draw_set_transform(at, 0, Vector2.ONE)
			l.draw_arc(at - at, 0.5, -PI / 2, -PI / 2 + TAU * (1.0 - left / 240.0), 40, Color(BONE, 0.75), 0.05, true)
			if not sim.items.any(func(it): return it.spot == i):
				put(l, RUN + k, at, -world.rotation, 0.75, Color(1, 1, 1, 0.22))
	for it: Dictionary in sim.items:
		var p := sim.players[me]
		var can: bool = clean or not p.alive or (p.wave < sim.wave and sim.wants(p, it.kind))
		put(l, RUN + it.kind, Vector2(sim._spot(it.spot)) / Weight.U, -world.rotation, 1.0 + 0.05 * sin(clock * 5.0), Color(1, 1, 1, 1.0 if can else 0.35))
	l.draw_set_transform(Vector2.ZERO)

func _paint_light(l: Node2D) -> void:
	for x: float in [2.5, 12.5]:                    # жар дышит в желобах
		for y: float in [3.0, 6.0]:
			put(l, GLOW, Vector2(x, y), 0, 0.95, Color(0.9, 0.34, 0.14, 0.16 + 0.07 * sin(clock * 2.1 + x + y)), Vector2(1, 0.55))
	for i in sim.cores.size():
		var c := sim.cores[i]
		if c.live:                                    # ядро освещает пол
			var k := 0.4 + 0.6 * c.heat / 3000.0
			put(l, GLOW, pos(4 + i), 0, 2.2 + 1.6 * k, Color(hot(c.heat), 0.30 * k + 0.08))
	for it: Dictionary in sim.items:
		put(l, GLOW, Vector2(sim._spot(it.spot)) / Weight.U, 0, 1.3, Color([Color("2f8f7e"), Color("c4501e"), Color("8a7d66")][it.kind], 0.35))
	var p := sim.players[me]
	if p.alive and not clean:
		put(l, GLOW, pos(me), 0, 1.25, Color(TEAM[me], 0.30))

func _paint_actors(l: Node2D) -> void:
	for i in sim.cores.size():
		put(l, SHADOW, pos(4 + i) + Vector2(0.14, 0.18), 0, 0.78, Color(1, 1, 1, 0.8))
	for p in sim.players:
		if p.alive: put(l, SHADOW, pos(p.id) + Vector2(0.12, 0.16))
	for p in sim.players:
		if p.pillar >= 0:
			_rope(l, pos(p.id), Vector2(sim.pillars[p.pillar]) / Weight.U, TEAM[p.id])
		if p.core >= 0:
			_rope(l, pos(p.id), pos(4 + p.core), TEAM[p.id], sim.cores[p.core].taut)
	for i in sim.cores.size():
		_core(l, i)
	for p in sim.players:
		if p.alive: _man(l, p)
	l.draw_set_transform(Vector2.ZERO)

func _rope(l: Node2D, a: Vector2, b: Vector2, col: Color, taut := true) -> void:
	l.draw_set_transform(Vector2.ZERO)
	var d := (b - a).normalized()
	a += d * 0.42
	l.draw_line(a, b, Color("0d0b0d"), 0.15, true)
	if taut:
		l.draw_line(a, b, col.darkened(0.25), 0.085, true)
		var n := int(a.distance_to(b) / 0.16)
		for i in n:                                   # звенья цепи
			var m := a + d * (i * 0.16 + 0.05)
			l.draw_line(m, m + d * 0.08, col.lightened(0.35), 0.07, true)
	else:
		l.draw_dashed_line(a, b, col, 0.05, 0.12, true, true)

func _core(l: Node2D, i: int) -> void:
	var c := sim.cores[i]
	var at := pos(4 + i)
	var roll := at.x * 2.0 + at.y * 1.3
	put(l, CORE, at, 0, 1.0)
	if c.live:
		var h := hot(c.heat)
		put(l, CRACKS, at, roll, 1.0, h)
		var puls := 1.0 + (0.07 * sin(clock * 24.0) if c.heat >= sim.rules.hot else 0.0)
		put(l, RIM, at, 0, 1.03 * puls, TEAM[c.owner].lightened(0.12))

func _man(l: Node2D, p: Weight.Player) -> void:
	var at := pos(p.id)
	var rot := p.face * TAU / Weight.N
	var col := TEAM[p.id]
	var a := 1.0 if p.safe == 0 or p.safe > sim.rules.safe - 8 else (0.55 if (p.safe / 5) % 2 else 1.0)
	var tint := Color(1.28, 1.22, 1.24, a).lerp(Color(3, 2.6, 2.2, a), flash[p.id])
	var n: int = sim.rules.hp - 1                 # пластины вокруг спины: горит цвет, сорванная оставляет место
	for k in n:
		var r := rot + PI + (k - (n - 1) / 2.0) * 0.98
		if k < p.hp - 1: put(l, ARMOR, at, r, 1.0, Color(col, a).lerp(Color(3, 3, 3, a), flash[p.id]))
		else: put(l, GAP, at, r, 1.0, Color(1, 1, 1, a))
	var walk := sin(step_[p.id] * 5.5) * 0.07 if p.core < 0 else 0.0
	var fists := [Vector2(0.23 + walk, 0.31), Vector2(0.23 - walk, -0.31)]
	if p.core >= 0 or p.pillar >= 0:
		fists = [Vector2(0.38, 0.10), Vector2(0.34, -0.11)]
	for f: Vector2 in fists:
		put(l, FIST, at + f.rotated(rot), rot, 1.05, tint)
	put(l, BODY, at, rot + walk * 1.6, 1.0, tint)
	put(l, [HORN, GRILL, BELL, WEDGE][p.id], at, rot, 0.98, tint)
	put(l, SLIT, at, rot, 1.05, Color(col.lightened(0.25), a))

func _paint_fire(l: Node2D) -> void:
	for i in sim.cores.size():                     # огненный след, по краю цвет хозяина
		var c := sim.cores[i]
		var t: Array = trails[i]
		for k in range(t.size() - 1, 1, -1):
			if t[k][1] < 0:
				continue
			var w := 1.0 - k / 17.0
			if c.live: put(l, FLAME, t[k][0], 0, 1.05 * w, Color(TEAM[c.owner], 0.16 * w))
			put(l, FLAME, t[k][0], 0, 0.86 * w * w + 0.06, Color(hot(t[k][1]), 0.34 * w))
		if c.live:
			put(l, GLOW, pos(4 + i), 0, 0.75 + 0.55 * c.heat / 3000.0, Color(hot(c.heat), 0.06 + 0.32 * c.heat / 3000.0))
	for p in sim.players:
		if p.alive:
			put(l, GLOW, pos(p.id) + Vector2(0.14, 0).rotated(p.face * TAU / Weight.N), 0, 0.42, Color(TEAM[p.id], 0.6))
			if p.up[1] > 0:                               # жар: тлеют перчатки
				for s: float in [-0.31, 0.31] if p.core < 0 else [-0.1, 0.1]:
					put(l, GLOW, pos(p.id) + Vector2(0.28, s).rotated(p.face * TAU / Weight.N), 0, 0.3 + 0.08 * p.up[1], Color(1.0, 0.45, 0.16, 0.35 * p.up[1]))
	for b: Dictionary in bits:
		if b.k == SPARK:
			var k: float = 1.0 - b.t / b.life
			put(l, SPARK, b.p, b.v.angle(), b.s * (0.6 + b.v.length() * 0.18), Color(b.c, k), Vector2(1, 1.0))
	for r: Dictionary in rings:
		var k: float = r.t / r.life
		put(l, RING, r.p, 0, r.s * (1.0 - pow(1.0 - k, 3)) / 0.7, Color(r.c, (1.0 - k) * 0.8))
	l.draw_set_transform(Vector2.ZERO)

func _paint_walls(l: Node2D) -> void:
	for b: Dictionary in bits:
		var k: float = 1.0 - b.t / b.life
		if b.k == SHARD: put(l, SHARD, b.p, b.r, b.s, Color(b.c, minf(1, k * 2.5)))
		elif b.k == SMOKE: put(l, SMOKE, b.p, b.r, b.s * (1.6 - k * 0.8), Color(b.c, b.c.a * k))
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
		if p.core < 0 or not sim.cores[p.core].taut:
			continue
		var c := sim.cores[p.core]
		var mine := p.id == me and not clean
		var from := pos(4 + p.core)
		var pts := sim.line(c.x, c.y, sim.tangent(c), 90000 if mine else 60000, 1 if mine else 0)
		pts[0] = from * Weight.U
		var col := TEAM[p.id].lightened(0.25)
		if mine:                                       # моя линия вспыхивает, когда накрывает соперника
			for q in sim.players:
				if q.alive and q.id != me:
					for k in pts.size() - 1:
						if Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), pts[k], pts[k + 1]).distance_to(Vector2(q.x, q.y)) < Weight.CR + Weight.PR:
							aim_hit = q.id
			col = Color.WHITE if aim_hit >= 0 else BONE
		for k in pts.size() - 1:
			var a := pts[k] / Weight.U
			var b := pts[k + 1] / Weight.U
			if a.distance_to(b) > 0.05:
				l.draw_dashed_line(a, b, Color(col, (0.95 if aim_hit >= 0 else 0.6) * (1.0 - 0.45 * k) if mine else 0.4), 0.075 if mine and aim_hit >= 0 else 0.05, 0.2, true, true)
	var p := sim.players[me]
	if clean or not p.alive:
		return
	if aim_hit >= 0:
		put(l, RING, pos(aim_hit), 0, 0.95, Color(1, 1, 1, 0.9))
	if p.core < 0 and p.pillar < 0:
		var t := sim.target(p)                        # что схватит кнопка
		if t >= 0:
			var at := pos(4 + t) if t < 100 else Vector2(sim.pillars[t - 100]) / Weight.U
			var r := 0.52 if t < 100 else 0.78
			l.draw_set_transform(at, clock * 1.5)
			for k in 4: l.draw_arc(Vector2.ZERO, r, k * PI / 2 + 0.25, k * PI / 2 + 1.3, 10, Color(BONE, 0.95 if t < 100 else 0.45), 0.055, true)
	l.draw_set_transform(Vector2.ZERO)
	if sim.tick < 200:
		var at := pos(me) + Vector2(0, -1.0 - 0.1 * sin(clock * 6.0)).rotated(-world.rotation)
		l.draw_set_transform(at, -world.rotation)
		l.draw_colored_polygon(PackedVector2Array([Vector2(-0.24, -0.2), Vector2(0.24, -0.2), Vector2(0, 0.12)]), TEAM[me].lightened(0.2))
		l.draw_set_transform(Vector2.ZERO)
