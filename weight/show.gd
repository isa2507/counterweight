class_name Show
extends RefCounted
## Способности на поле: только рисунок, правила лежат в weight/trick.gd.
## Всё холодное и костяное: жаркие цвета остаются за ударом.

const ICON := 384                      # клетка листа со знаками
const U := float(Weight.U)
const VOLT := Color("8ff2ee")
const TIDE := Color("2f8f96")
const INK := Color("161415")
const BONE := Color("efe6d8")
const FOG := [Color("8d959a"), Color("a9b0b2"), Color("c9cdcb")]
enum { DART, OPEN, SHUT, SLAB, CLASP, GLASS }
const HALF := [0.768, 0.768, 0.768, 0.614, 1.024, 1.126]      # половина клетки листа в клетках поля

var v: WeightView
var things: Texture2D
var icons: Texture2D
var fire: Texture2D
var live := []                 # [запись боя, где была, где теперь]
var plan := {}                 # держит F: что случится, если отпустить сейчас
var burnt := {}                # с какого мига горит боец: пламя разгорается, а не появляется
var fx := []                   # короткие вспышки: {k, t, life, ...}
var shock := {}                # по кому ещё бежит ток
var beat := 0                  # меняется тридцать раз в секунду: молния каждый раз новая
var rng := RandomNumberGenerator.new()

func _init(view: WeightView) -> void: v = view

func start() -> void:
	live.clear(); fx.clear(); shock.clear(); burnt.clear()
	plan = {}
	fire = WeightView.sheet("rich/fire")
	if v.sim.rules.tricks.is_empty(): return
	things = WeightView.sheet("rich/trick")
	icons = WeightView.sheet("poster/tricks")

# ---------- время ----------
func tick() -> void:
	var s := v.sim
	var next := []
	for q: Dictionary in s.tricks:
		if not q.has("x"): continue
		var at := Vector2(q.x, q.y) / U
		var old := at
		for m: Array in live:
			if is_same(m[0], q): old = m[2]
		next.append([q, old, at])
	live = next
	for e: Dictionary in s.events: _react(e)

func age(dt: float) -> void:
	beat = int(v.clock * 30.0)
	for i in range(fx.size() - 1, -1, -1):
		fx[i].t += dt
		if fx[i].t >= fx[i].life: fx.remove_at(i)
	for k: int in shock.keys():
		shock[k] -= dt
		if shock[k] <= 0.0: shock.erase(k)

## Пыль и пар светлые: на полу это дым, а не пятно.
func _puff(at: Vector2, n: int, size: float) -> void:
	for i in v.more(n): v.bits.append({"k": WeightView.SMOKE, "p": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(0.6, 2.6), "t": 0.0, "life": randf_range(0.35, 0.75), "c": Color(FOG[i % 3], 0.42), "s": size * randf_range(0.5, 1.0), "drag": 2.6, "r": randf() * TAU, "w": 0.0})

func _at(e: Dictionary) -> Vector2: return Vector2(e.x, e.y) / U

func _react(e: Dictionary) -> void:
	var s := v.sim
	match e.e:
		"trick":
			fx.append({"k": "badge", "i": e.p, "n": e.kind, "t": 0.0, "life": 0.95})
			if Trick.loads(e.kind): v._ring(_at(e), 1.5, VOLT, 0.30)
		"trick_go":
			match int(e.kind):
				Trick.PULSE:
					v.shake = maxf(v.shake, 0.10 if e.p == v.me else 0.05)
					v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.8})
					v._spray(_at(e), 26, 13.0, VOLT)
					fx.append({"k": "storm", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 0.55})
				Trick.DECOY: _puff(_at(e), 5, 0.7)
				Trick.SNARE: v._spray(_at(e), 5, 3.0, BONE)
				Trick.MIRROR: v._ring(_at(e), 1.3, BONE, 0.22)
				Trick.HOOK, Trick.LINK: v._spray(_at(e), 6, 7.0, BONE, Vector2.from_angle(e.a * TAU / Weight.N))
		"slab":
			for i: int in e.cells:
				_puff(v.at_cell(i), 5, 0.7)
				v._spray(v.at_cell(i), 5, 6.0, BONE)
			v.quakes.append({"p": v.at_cell(e.cells[0]), "t": 0.0, "k": 0.7})
			v.shake = maxf(v.shake, 0.07 if e.p == v.me else 0.03)
		"slab_off":
			for i: int in e.cells:
				v._shards(v.at_cell(i), 4, Color("4b4a4d"), Vector2.from_angle(randf() * TAU))
				_puff(v.at_cell(i), 4, 0.8)
		"caught":
			v._ring(_at(e), 1.6, VOLT, 0.28)
			v._spray(_at(e), 14, 8.0, BONE)
			v._impact(_at(e), Vector2.ZERO, 0, e.p == v.me or e.by == v.me)
		"swap":
			var a := _at(e)
			var b := Vector2(e.x2, e.y2) / U
			fx.append({"k": "swap", "p": a, "q": b, "t": 0.0, "life": 0.50})
			for n: Array in [[a, e.p], [b, e.q]]:
				v.ghosts.append({"p": n[0], "r": s.players[n[1]].face * TAU / Weight.N, "t": -0.12, "id": n[1]})
				v._ring(n[0], 2.0, VOLT, 0.36)
				v._spray(n[0], 14, 9.0, VOLT)
			v.shake = maxf(v.shake, 0.09 if e.p == v.me or e.q == v.me else 0.03)
		"mirror":
			var from := s.players[e.q]
			fx.append({"k": "glare", "p": _at(e), "a": (Vector2(from.x, from.y) / U - _at(e)).angle(), "t": 0.0, "life": 0.42})
			v._ring(_at(e), 2.3, Color.WHITE, 0.30)
			v._shards(_at(e), 9, Color("dcf3f2"), Vector2(from.x, from.y) / U - _at(e))
			v.shake = maxf(v.shake, 0.12 if e.p == v.me or e.q == v.me else 0.05)
		"shoved":
			shock[e.p] = 0.50
			v._spray(_at(e), 8, 7.0, VOLT)
		"snared":
			fx.append({"k": "shut", "p": _at(e), "a": randf_range(-0.5, 0.5), "t": 0.0, "life": Trick.STUCK / 60.0 + 0.15})
			v._spray(_at(e), 14, 6.0, BONE)
			v._ring(_at(e), 1.3, BONE, 0.24)
			v.shake = maxf(v.shake, 0.08 if e.p == v.me else 0.02)
		"decoy_off":                                  # лопнул: жесть и пар, крови нет
			_puff(_at(e), 10, 0.9)
			v._ring(_at(e), 1.4, VOLT, 0.30)
			for n in 9: v.junk.append({"k": WeightView.SHOULDER if n < 2 else WeightView.PLATE, "p": _at(e), "v": Vector2.from_angle(randf() * TAU) * randf_range(3.0, 7.0), "r": randf() * TAU, "w": randf_range(-14, 14), "t": 0.0, "c": Color("b8c4c6")})
		"link_off": v._shards(_at(e), 12, VOLT.darkened(0.25), Vector2.from_angle(randf() * TAU)); v._ring(_at(e), 1.1, VOLT, 0.25)
		"dart_off": v._spray(_at(e), 10, 6.0, BONE)
		"chip_off": v._spray(_at(e), 5, 4.0, VOLT)
		"ignite":
			burnt[e.p] = v.clock
			fx.append({"k": "blaze", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 0.34})
			fx.append({"k": "scorch", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 9.0})
			v._spray(_at(e), 18, 11.0, WeightView.hot(1))
			v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.7})
			v.shake = maxf(v.shake, 0.13 if e.p == v.me or e.by == v.me else 0.04)
		"hit":
			if e.how == "burn":                           # догорело: последняя вспышка
				fx.append({"k": "blaze", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 0.28})
				v._spray(_at(e), 12, 8.0, WeightView.hot(1))
				_puff(_at(e), 5, 0.8)
		"jolt":
			shock[e.p] = 0.55
			fx.append({"k": "star6", "p": _at(e), "t": 0.0, "life": 0.42})
			v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.8})
			v._spray(_at(e), 22, 12.0, VOLT)
			v.shake = maxf(v.shake, 0.13 if e.p == v.me or e.by == v.me else 0.04)
		"zap":
			if e.on:
				var b := Vector2(e.x2, e.y2) / U
				var d := b - _at(e)
				for n in 7: v._spray(_at(e) + d * n / 6.0, 4, 7.0, VOLT)
				v.quakes.append({"p": b, "t": 0.0, "k": 0.6})
				v.shake = maxf(v.shake, 0.10 if e.p == v.me else 0.04)
				fx.append({"k": "star6", "p": b, "t": 0.0, "life": 0.22})
		"trick_miss":
			if int(e.kind) == Trick.MIRROR:
				for n in 4: v._shards(_at(e) + Vector2.from_angle(n * PI / 2) * 0.7, 4, Color("dcf3f2"), Vector2.from_angle(n * PI / 2))
		"bounce":
			if e.get("c", -1) >= 0 and s.cores[e.c].trick == Trick.BANK:
				fx.append({"k": "star", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 0.26})
				v._ring(_at(e), 1.5, VOLT, 0.28)
				v._spray(_at(e), 12, 9.0, VOLT)
				v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.5})

# ---------- кисти ----------
func thing(l: Node2D, k: int, at: Vector2, rot := 0.0, s := 1.0, col := Color.WHITE) -> void:
	l.draw_set_transform(at, rot, Vector2.ONE * s)
	var h: float = HALF[k]
	l.draw_texture_rect_region(things, Rect2(-h, -h, h * 2, h * 2), Rect2(k % 3 * 512 + 1, k / 3 * 512 + 1, 510, 510), col)
	l.draw_set_transform(Vector2.ZERO)

func icon(l: CanvasItem, kind: int, at: Vector2, half: float, col: Color) -> void:
	l.draw_texture_rect_region(icons, Rect2(at.x - half, at.y - half, half * 2, half * 2), Rect2(kind % 4 * ICON + 2, kind / 4 * ICON + 2, ICON - 4, ICON - 4), col)

const FLAMES := [Rect2(0, 0, 256, 256), Rect2(256, 0, 256, 256), Rect2(512, 0, 256, 256), Rect2(768, 0, 256, 256), Rect2(0, 256, 512, 512), Rect2(512, 256, 512, 512)]
## Лист огня: 0-3 языки (корень в начале координат, растёт вправо), 4 вспышка, 5 подпалина.
func _flame(l: Node2D, k: int, at: Vector2, rot: float, size: float, col := Color.WHITE, flip := 1.0) -> void:
	l.draw_set_transform(at, rot, Vector2(size, size * flip))
	l.draw_texture_rect_region(fire, Rect2(-0.08, -0.5, 1, 1) if k < 4 else Rect2(-1, -1, 2, 2), Rect2(FLAMES[k]).grow(-1.0), col)
	l.draw_set_transform(Vector2.ZERO)

## Огненный хвост: семь языков веером назад, каждый живёт сам. Меняются двенадцать раз в секунду, как в рисованном кино.
func _blaze(l: Node2D, at: Vector2, a: float, far: float, r: float) -> void:
	var f := int(v.clock * 12.0)
	for n: int in [0, 6, 1, 5, 2, 4, 3]:
		rng.seed = (f + n * 5) * 7919 + n
		var side := (n - 3) / 3.0
		var g := a + PI - side * 0.62 + rng.randf_range(-0.10, 0.10)
		var from := at + Vector2.from_angle(a + PI - side * 1.35) * r * 0.55
		_flame(l, (f + n) % 4, from, g, far * (1.0 - 0.42 * absf(side)) * rng.randf_range(0.85, 1.12), Color.WHITE, 1.0 if (f + n) % 2 == 0 else -1.0)

## Горящий боец: языки по кругу за плечами, ветром от бега сдувает назад.
func _burning(l: Node2D, p: Weight.Player, at: Vector2) -> void:
	var f := int(v.clock * 12.0)
	var grow := clampf((v.clock - float(burnt.get(p.id, -9.0))) / 0.18, 0.2, 1.0) * lerpf(1.25, 0.85, clampf(p.burn / float(Trick.BURN_T), 0.0, 1.0))
	var wind := Vector2(-p.vx, -p.vy) / 900.0
	for n in 8:                                      # корни за краем бойца: сам он и его замах видны
		rng.seed = (f + n * 3) * 104729 + n * 31
		var g := n * TAU / 8.0 + rng.randf_range(-0.14, 0.14)
		var out := (Vector2.from_angle(g) + wind).normalized()
		_flame(l, (f + n * 3) % 4, at + Vector2.from_angle(g) * 0.50, out.angle(), rng.randf_range(0.55, 0.85) * grow * (1.0 + 0.4 * maxf(0.0, wind.dot(Vector2.from_angle(g)))), Color.WHITE, 1.0 if n % 2 == 0 else -1.0)

## Треугольник без нового буфера на видеокарте.
func _tri(l: Node2D, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	l.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col, col, col]), PackedVector2Array())

## Молния: ломаная в чёрном контуре, новая тридцать раз в секунду. Отрезками, без новых буферов.
func bolt(l: Node2D, a: Vector2, b: Vector2, amp: float, w: float, a_: float, key: int, col := VOLT, step := 0.30) -> void:
	rng.seed = key * 7919 + beat * 104729
	var d := b - a
	var n := clampi(int(d.length() / step), 2, 40)
	var side := d.orthogonal().normalized()
	var pts := PackedVector2Array([a])
	for i in range(1, n): pts.append(a + d * (i + rng.randf_range(-0.25, 0.25)) / n + side * rng.randf_range(-amp, amp))
	pts.append(b)
	for i in n: l.draw_line(pts[i], pts[i + 1], Color(INK, 0.80 * a_), w * 2.3)
	for i in n: l.draw_line(pts[i], pts[i + 1], Color(col, a_), w)
	for i in n: l.draw_line(pts[i], pts[i + 1], Color(1, 1, 1, a_), w * 0.36)
	if n > 5:                                        # боковой отросток
		var k := rng.randi_range(1, n - 2)
		var to := pts[k] + (d.normalized() * 0.4 + side * rng.randf_range(-1.0, 1.0)) * 0.55
		l.draw_line(pts[k], to, Color(INK, 0.7 * a_), w * 1.7)
		l.draw_line(pts[k], to, Color(col, a_), w * 0.7)

func _lerp(m: Array) -> Vector2: return Vector2(m[1]).lerp(m[2], Engine.get_physics_interpolation_fraction())

func _mark(q: Dictionary) -> Vector2:
	for m: Array in live: if is_same(m[0], q): return _lerp(m)
	return Vector2(q.x, q.y) / U

# ---------- пол ----------
func floor_(l: Node2D) -> void:
	l.draw_set_transform(Vector2.ZERO)                # до нас рисовали со своим сдвигом
	for m: Array in live:
		var q: Dictionary = m[0]
		match int(q.k):
			Trick.SNARE:
				var on := clampf(q.t / float(Trick.SNARE_ON), 0.0, 1.0)
				var mine: bool = q.by == v.me or v.clean
				var a := 1.0 if mine else lerpf(0.85, 0.30, on)
				v.put(l, WeightView.SHADOW, m[2] + Vector2(0.05, 0.07), 0, 0.8, Color(1, 1, 1, 0.5 * a))
				thing(l, OPEN, m[2], 0.4, lerpf(0.62, 0.86, minf(1.0, on * 3.0)), Color(1, 1, 1, a))
				if on < 1.0: WeightView.arc(l, m[2], 0.62, -PI / 2, -PI / 2 + TAU * on, Color(VOLT, 0.9 if mine else 0.5), 0.06, 24)
			Trick.PULSE:                                 # выжженный круг под волной
				var r: float = q.r / U
				WeightView.disc(l, v.atlas, m[2], r, Color(TIDE, 0.26))
	for f: Dictionary in fx:
		if f.k == "shut":
			var k := clampf(f.t / 0.07, 0.0, 1.0)
			thing(l, SHUT, f.p, f.a, lerpf(1.25, 0.95, k), Color(1, 1, 1, clampf((f.life - f.t) / 0.15, 0.0, 1.0)))
		elif f.k == "scorch":
			var a := clampf((f.life - f.t) / 3.0, 0.0, 1.0)
			_flame(l, 5, f.p, f.a, 1.25, Color(1, 1, 1, 0.75 * a))
	for p in v.sim.players:                            # замах: куда полетит крюк
		if p.alive and p.casting > 0: _aim(l, p)
	_preview(l)
	l.draw_set_transform(Vector2.ZERO)

## Держит F: на полу видно, что будет, если отпустить. Кого заденет, тот в кольце.
func _preview(l: Node2D) -> void:
	var p := v.sim.players[v.me]
	if plan.is_empty() or not p.alive: return
	var on := Color(VOLT, 1.0 if plan.ok else 0.35)
	for n in plan.lanes.size():
		var pts: PackedVector2Array = plan.lanes[n].duplicate()
		pts[0] = v.pos(v.me) * U
		if p.trick == Trick.ZAP:
			pts[1] = v.ball(v.me) * U
			_wire(l, pts[0] / U, pts[1] / U, 0.45, on.a)
		else: v._lane(l, pts, VOLT, (0.62 if n == 0 else 0.45) * on.a, p.trick != Trick.DECOY)
	for i: int in plan.cells: WeightView.frame(l, Rect2(v.at_cell(i) - Vector2(0.46, 0.46), Vector2(0.92, 0.92)), on, 0.08)
	if plan.ring > 0:
		WeightView.disc(l, v.atlas, v.pos(v.me), plan.ring / U, Color(TIDE, 0.16 * on.a))
		WeightView.hoop(l, v.atlas, v.pos(v.me), plan.ring / U, on)
	for i: int in plan.hit:
		var at := v.pos(i)
		var r := 0.94 + 0.05 * sin(v.clock * 14.0)
		for q in 4: WeightView.arc(l, at, r, q * PI / 2 + 0.28, q * PI / 2 + PI / 2 - 0.28, INK, 0.20, 8)
		for q in 4: WeightView.arc(l, at, r, q * PI / 2 + 0.28, q * PI / 2 + PI / 2 - 0.28, on, 0.11, 8)

## Провод под током: искры бегут от хозяина к ядру, k - сколько уже набрал.
func _wire(l: Node2D, a: Vector2, b: Vector2, k: float, alpha := 1.0) -> void:
	var d := b - a
	var n := maxi(2, int(d.length() / 0.55))
	for i in n:
		if fposmod(i / float(n) - v.clock * 1.6, 1.0) > 0.30 + 0.70 * k: continue
		bolt(l, a + d * i / n, a + d * (i + 1.0) / n, 0.10 + 0.16 * k, 0.035 + 0.035 * k, alpha, i + 300, VOLT, 0.20)

func _aim(l: Node2D, p: Weight.Player) -> void:
	if Trick.loads(p.trick):                         # бросок способностью виден всем за шестую долю секунды
		var see := Trick.plan(v.sim, p, p.cast_a)
		for pts: PackedVector2Array in see.lanes: v._lane(l, pts, WeightView.hot(2) if p.trick == Trick.FIRE else VOLT, 0.50, true)
		return
	if not Trick.REACH.has(p.trick): return
	var at := v.pos(p.id)
	var way := Vector2.from_angle(p.cast_a * TAU / Weight.N)
	var h := v.sim.cast(p.x, p.y, int(way.x * Trick.REACH[p.trick]), int(way.y * Trick.REACH[p.trick]))
	var far: float = Trick.REACH[p.trick] / U * minf(1.0, h.x / float(Weight.T1))
	var k := 1.0 - p.casting / float(Trick.CAST[p.trick])
	var side := way.orthogonal()
	for n in int(far / 0.42):                        # звенья ложатся на пол одно за другим
		var a := at + way * (0.6 + n * 0.42)
		if (n + 1) * 0.42 > far: break
		var c := Color(VOLT, 0.75) if n * 0.42 < far * k * 1.3 else Color(VOLT, 0.22)
		l.draw_line(a, a + way * 0.24, Color(INK, c.a), 0.17)
		l.draw_line(a, a + way * 0.24, c, 0.09)
	for q: float in [-1.0, 1.0]: l.draw_line(at + way * far + side * q * 0.22 - way * 0.25, at + way * far, Color(VOLT, 0.8), 0.08)

## Железная плита вместо столба арены: падает сверху, под конец дрожит.
func slab(l: Node2D, i: int) -> bool:
	for q: Dictionary in v.sim.tricks:
		if int(q.k) != Trick.WALL or not q.cells.has(i): continue
		var t: float = q.t + Engine.get_physics_interpolation_fraction()
		var n: int = q.cells.find(i)
		var k := clampf((t - n * 3.0) / 8.0, 0.0, 1.0)
		var left: float = Trick.WALL_T - t
		var at := v.at_cell(i)
		if left < 45.0: at += Vector2(sin(t * 2.1 + i), cos(t * 2.7 + i)) * 0.035
		v.put(l, WeightView.UNDER, at, 0, 1.0, Color(1, 1, 1, k))
		thing(l, SLAB, at - Vector2(0, 0.9 * (1.0 - k)), 0, lerpf(1.45, 1.0, k * k), Color(1, 1, 1, minf(1.0, k * 4.0)))
		return true
	return false

# ---------- бойцы ----------
## Двойник: тот же боец, но руки пустые и цепи нет.
func actors(l: Node2D) -> void:
	for p in v.sim.players: if p.alive and p.burn > 0: _burning(l, p, v.pos(p.id))
	for m: Array in live:
		if int(m[0].k) != Trick.DECOY: continue
		var i: int = m[0].by
		var at := _lerp(m)
		var d := Vector2(m[0].vx, m[0].vy)
		var rot: float = d.angle() if d != Vector2.ZERO else m[0].a * TAU / Weight.N
		var man := WeightView.MAN * minf(1.0, 0.6 + m[0].t / 14.0)
		var walk := sin(v.clock * 14.0) * (1.0 if d != Vector2.ZERO else 0.0)
		var tint := Color(WeightView.INKS[v.metals[i]], 1.0)
		if i == v.me: tint.a = 0.72                     # своего видно насквозь: не перепутаешь
		v.put(l, WeightView.SHADOW, at + Vector2(0.12, 0.16), 0, man * 1.42)
		v.piece(l, WeightView.M_CLOTH[v.cloths[i]], at + Vector2(-0.38, 0).rotated(rot), rot, WeightView.BIG * man * 1.12, Color(WeightView.TEAM[i], tint.a), Vector2(0.95, 0.95 + 0.04 * sin(v.clock * 9.0)))
		for k in 2:
			var f := Vector2(0.46 + walk * (0.10 if k == 0 else -0.10), 0.27 if k == 0 else -0.27)
			var from := Vector2(0.02, 0.33 * signf(f.y))
			var w := (f - from).normalized()
			v.piece(l, WeightView.M_ARM, at + ((f - w * 0.28) * man).rotated(rot), rot + w.angle(), WeightView.BIG * man * 0.86, tint, Vector2(1.0, 1.0 if k == 0 else -1.0))
		v.piece(l, WeightView.M_SUIT[v.suits[i]], at, rot + walk * 0.07, WeightView.BIG * man, tint)
		v.piece(l, WeightView.M_HELM + v.helms[i], at + Vector2(0.03, 0).rotated(rot), rot - walk * 0.03, WeightView.BIG * man * 1.04, tint)
	l.draw_set_transform(Vector2.ZERO)

## Где рисовать полоску здоровья двойника и чью.
func doubles() -> Array:
	var out := []
	for m: Array in live: if int(m[0].k) == Trick.DECOY: out.append([m[0].by, _lerp(m)])
	return out

# ---------- поверх бойцов ----------
func over(l: Node2D) -> void:
	var s := v.sim
	l.draw_set_transform(Vector2.ZERO)
	for m: Array in live:
		var q: Dictionary = m[0]
		match int(q.k):
			Trick.HOOK, Trick.LINK:
				if q.has("to"): _bond(l, q)
				else:
					var at := _lerp(m)
					var a: float = q.a * TAU / Weight.N
					_chain(l, v.pos(q.by), at - Vector2.from_angle(a) * 0.4, 0.0)
					thing(l, DART, at, a, 0.92)
			Trick.TRIPLE:
				var at := _lerp(m)
				_comet(l, at, q.a * TAU / Weight.N, 0.9)
				v.piece(l, WeightView.M_BALL + v.balls[q.by], at, v.clock * 9.0, 0.62, Color(1.0, 0.62, 0.48))
				l.draw_set_transform(Vector2.ZERO)
				WeightView.hoop(l, v.atlas, at, 0.30, WeightView.hot(1), true)      # раскалён: он бьёт
				l.draw_set_transform(Vector2.ZERO)
			Trick.PULSE: _wave(l, m[2], q)
	for p in s.players:
		if not p.alive: continue
		var at := v.pos(p.id)
		if p.tug > 0:                                  # крюк сидит, цепь натянута
			var from := v.pos(p.tugger)
			_chain(l, from, at, 1.0)
			thing(l, DART, at + (from - at).normalized() * 0.25, (at - from).angle(), 0.8)
		if p.snared > 0: WeightView.arc(l, at, 0.84, -PI / 2, -PI / 2 + TAU * p.snared / float(Trick.STUCK), BONE, 0.08, 24)
		if p.mirror > 0:
			var k := clampf((Trick.MIRROR_T - p.mirror + Engine.get_physics_interpolation_fraction()) / 4.0, 0.0, 1.0)
			thing(l, GLASS, at, v.clock * 1.4, lerpf(0.55, 0.92, k))
			for n in 2:                                   # блик бежит по пластинам
				var g := v.clock * 13.0 + n * PI
				WeightView.arc(l, at, 0.76, g, g + 0.5, Color(1, 1, 1, 0.95), 0.12, 6)
		if p.casting > 0:
			var k := 1.0 - p.casting / float(Trick.CAST[p.trick])
			WeightView.arc(l, at, 0.96, -PI / 2, -PI / 2 + TAU * k, INK, 0.17, 24)
			WeightView.arc(l, at, 0.96, -PI / 2, -PI / 2 + TAU * k, VOLT, 0.09, 24)
			if p.trick == Trick.PULSE:                    # ток сбегается к бойцу
				for n in 5:
					var g := n * TAU / 5 + beat * 0.7
					bolt(l, at + Vector2.from_angle(g) * lerpf(1.9, 0.9, k), at + Vector2.from_angle(g + 0.4) * 0.45, 0.14, 0.05, 0.9, n + p.id * 10)
			if p.trick == Trick.FIRE: _flame(l, 4, v.aloft(p.id), v.clock * 5.0, 0.35 + 0.35 * k)
			if p.trick == Trick.ZAP:
				_wire(l, at, v.aloft(p.id), k)
				for n in 3: bolt(l, at + Vector2.from_angle(n * 2.1 + beat) * 0.9, at + Vector2.from_angle(n * 2.1 + beat + 1.4) * 0.6, 0.14, 0.05, 1.0, n + p.id * 10 + 330)
		if p.burn > 0: WeightView.arc(l, at, 0.98, -PI / 2, -PI / 2 + TAU * p.burn / float(Trick.BURN_T), WeightView.hot(2), 0.07, 24)
		if p.armed > 0: _loaded(l, p, at)
		if shock.has(p.id):
			for n in 3:
				var g := float(n * 2.1 + beat * 1.3)
				bolt(l, at + Vector2.from_angle(g) * 0.55, at + Vector2.from_angle(g + 2.0) * 0.55, 0.14, 0.045, minf(1.0, shock[p.id] * 4.0), n + p.id * 10 + 50)
	for c in s.cores:
		if c.state != Weight.FLY or c.trick < 0: continue
		var at := v.aloft(c.id)
		if c.trick == Trick.FIRE:
			_blaze(l, at, c.ang * TAU / Weight.N, 1.6, 0.56)
			v.piece(l, WeightView.M_BALL + v.balls[c.id], at, v.clock * 11.0, 0.92, Color(1.0, 0.55, 0.32))
			l.draw_set_transform(Vector2.ZERO)
			continue
		_comet(l, at, c.ang * TAU / Weight.N, 1.25)
		if c.trick == Trick.BANK:
			for n in 2: bolt(l, at + Vector2.from_angle(beat * 1.1 + n * PI) * 0.46, at + Vector2.from_angle(beat * 1.1 + n * PI + 1.5) * 0.46, 0.10, 0.05, 1.0, n + 90)
		elif c.trick == Trick.SWAP: _twins(l, at, 0.52, 1.0)
	for q: Dictionary in s.tricks:                      # цепь под током: молния от хозяина до ядра
		if int(q.k) != Trick.ZAP: continue
		var a := v.pos(q.by)
		var b := v.aloft(q.by)
		var on := clampf((Trick.ZAP_T - q.t) / 5.0, 0.25, 1.0)
		l.draw_line(a, b, Color(INK, 0.55), 0.84 * on)
		l.draw_line(a, b, TIDE.lightened(0.18), 0.62 * on)
		l.draw_line(a, b, VOLT, 0.42 * on)
		l.draw_line(a, b, Color.WHITE, 0.20 * on)
		for n in 3: bolt(l, a, b, 0.58, 0.07 * (0.5 + 0.5 * on), 1.0, n + 370)
	for f: Dictionary in fx: _spark(l, f)
	l.draw_set_transform(Vector2.ZERO)

func _chain(l: Node2D, a: Vector2, b: Vector2, tight: float) -> void:
	var full := a.distance_to(b)
	if full < 0.3: return
	var d := (b - a) / full
	var side := d.orthogonal()
	var n := maxi(2, int(full / 0.19))
	var pts := PackedVector2Array()
	for i in n + 1:
		var k := float(i) / n
		pts.append(a.lerp(b, k) + side * sin(k * PI) * sin(k * 11.0 - v.clock * 26.0) * 0.10 * (1.0 - tight))
	for i in n: l.draw_line(pts[i], pts[i + 1], INK, 0.20)
	for i in n:
		var m := pts[i].lerp(pts[i + 1], 0.5)
		var e := (pts[i + 1] - pts[i]) * 0.38
		l.draw_line(m - e, m + e, BONE if i % 2 else TIDE.lightened(0.25), 0.115 if i % 2 else 0.07)

## Связка: ошейник на каждом и общая цепь. Натянулась - по ней бежит ток.
func _bond(l: Node2D, q: Dictionary) -> void:
	var a := v.pos(q.by)
	var b := v.pos(q.to)
	var d := a.distance_to(b)
	var tight := clampf((d - 2.6) / 1.4, 0.0, 1.0)
	var way := (b - a).normalized()
	var left: float = (Trick.LINK_T - q.t) / float(Trick.LINK_T)
	_chain(l, a + way * 0.62, b - way * 0.62, tight)
	if tight > 0.55: bolt(l, a + way * 0.6, b - way * 0.6, 0.16, 0.045, tight, 7)
	for n: Array in [[a, way.angle()], [b, way.angle() + PI]]:
		thing(l, CLASP, n[0], n[1], 0.88)
		WeightView.arc(l, n[0], 0.80, n[1] + 0.4, n[1] + 0.4 + (TAU - 0.8) * left, VOLT, 0.05, 24)

## Волна тока: рваное кольцо, спицы к середине, пока оно маленькое.
func _wave(l: Node2D, at: Vector2, q: Dictionary) -> void:
	var r: float = (q.r + Trick.PULSE_V * (Engine.get_physics_interpolation_fraction() - 1.0)) / U
	var fade := clampf(1.6 - 1.1 * r / (Trick.PULSE_R / U), 0.35, 1.0)
	for i in 9:                                      # спицы: ток бьёт из середины
		var a := i * TAU / 9 + beat * 0.5
		bolt(l, at + Vector2.from_angle(a) * maxf(0.4, r - 1.7), at + Vector2.from_angle(a + 0.22) * r, 0.22, 0.06, fade, i + 40)
	for ring_ in 2:                                  # гребень и отставшая от него вторая волна
		var far := r - 0.55 * ring_
		if far < 0.5: continue
		for i in 14:
			var a := i * TAU / 14 + beat * (0.21 - 0.5 * ring_)
			bolt(l, at + Vector2.from_angle(a) * far, at + Vector2.from_angle(a + TAU / 14) * far, 0.17, 0.12 - 0.06 * ring_, fade * (1.0 - 0.35 * ring_), i + 100 * ring_, VOLT, 0.24)

func _comet(l: Node2D, at: Vector2, a: float, far: float) -> void:
	var d := Vector2.from_angle(a)
	var w := d.orthogonal() * 0.24
	l.draw_set_transform(Vector2.ZERO)
	_tri(l, at + w * 1.25, at - w * 1.25, at - d * far * 1.08, Color(INK, 0.8))
	_tri(l, at + w, at - w, at - d * far, VOLT)
	_tri(l, at + w * 0.5, at - w * 0.5, at - d * far * 0.6, Color.WHITE)

func _twins(l: Node2D, at: Vector2, r: float, a: float) -> void:      # две дуги гонятся друг за другом
	for n in 2:
		var g := v.clock * 9.0 + n * PI
		WeightView.arc(l, at, r, g, g + 2.0, Color(INK, a), 0.15, 10)
		WeightView.arc(l, at, r, g, g + 2.0, Color(VOLT, a), 0.075, 10)

## Следующий бросок особый: вокруг бойца то, что полетит.
func _loaded(l: Node2D, p: Weight.Player, at: Vector2) -> void:
	var a := 1.0 if p.armed > 70 or p.armed % 14 > 6 else 0.35
	match p.trick:
		Trick.SWAP: _twins(l, at, 0.88, a)
		Trick.BANK:
			for n in 3:
				var g := v.clock * 3.0 + n * TAU / 3
				bolt(l, at + Vector2.from_angle(g) * 0.88, at + Vector2.from_angle(g + 1.1) * 0.88, 0.13, 0.055, a, n + p.id * 10 + 20)
		Trick.FIRE: _blaze(l, v.aloft(p.id), v.clock * 2.0, 0.9 * a, 0.5)
		Trick.TRIPLE:
			for n: int in [-1, 1]:
				var b := v.clock * 3.4 + n * PI / 2
				v.piece(l, WeightView.M_BALL + v.balls[p.id], at + Vector2.from_angle(b) * 0.92, b, 0.52, Color(1, 1, 1, a))
				l.draw_set_transform(Vector2.ZERO)
			WeightView.hoop(l, v.atlas, at, 0.92, Color(VOLT, 0.5 * a))

func _spark(l: Node2D, f: Dictionary) -> void:
	var k: float = f.t / f.life
	match f.k:
		"badge":                                       # знак способности всплывает над бойцом
			if not v.sim.players[f.i].alive: return
			var pop := minf(1.0, f.t / 0.10)
			var a := clampf((f.life - f.t) / 0.22, 0.0, 1.0)
			var at := v.pos(f.i) + Vector2(0, (-2.05 if f.i == v.me else -1.62) - 0.22 * k)      # у своего над головой ещё и стрелка
			var r := lerpf(0.2, 0.46, pop) * (1.0 + 0.25 * maxf(0.0, 1.0 - absf(f.t - 0.10) / 0.06))
			WeightView.disc(l, v.atlas, at, r + 0.07, Color(BONE, a))
			WeightView.disc(l, v.atlas, at, r, Color(INK, a))
			icon(l, f.n, at, r * 0.74, Color(VOLT, a))
		"storm":                                       # волна ушла, по полу ещё бегут разряды
			var a := 1.0 - k
			var r := Trick.PULSE_R / U
			for n in 7:
				var g: float = f.a + n * TAU / 7 + 0.3 * sin(n * 5.0)
				var from: Vector2 = f.p + Vector2.from_angle(g) * r * (0.25 + 0.75 * k)
				bolt(l, from, f.p + Vector2.from_angle(g + 0.35) * r * (0.55 + 0.5 * k), 0.24, 0.07 * a, a, n + 200)
			if f.t < 0.09: v.put(l, WeightView.BURST, f.p, f.a, 2.6, Color(1, 1, 1, 0.9))
			l.draw_set_transform(Vector2.ZERO)
		"swap":
			var a := 1.0 - k
			for n in 3: bolt(l, f.p, f.q, 0.30 * (1.0 - 0.6 * k), 0.09 - 0.02 * n, a, n + 70)
			for at: Vector2 in [f.p, f.q]: _twins(l, at, 0.7 + 0.9 * k, a)
		"glare":
			var a := 1.0 - k
			var d := Vector2.from_angle(f.a)
			var w := d.orthogonal() * 0.34 * a
			_tri(l, f.p + w * 1.7, f.p + d * 6.5, f.p - w * 1.7, Color(VOLT, 0.55 * a))
			_tri(l, f.p + w, f.p + d * 6.0, f.p - w, Color(1, 1, 1, a))
			thing(l, GLASS, f.p, v.clock * 1.4, 0.92 + 0.35 * k, Color(1.5, 1.5, 1.5, a))
		"blaze":
			_flame(l, 4, f.p, f.a + k * 0.5, lerpf(0.8, 1.35, 1.0 - pow(1.0 - k, 3.0)), Color(1, 1, 1, clampf((1.0 - k) * 2.2, 0.0, 1.0)))
		"star6":                                       # ударило током: звезда и шесть разрядов
			var a := minf(1.0, 2.2 * (1.0 - k))
			v.put(l, WeightView.BURST, f.p, f.t * 3.0, 1.5 + 0.7 * k, Color(1, 1, 1, a))
			l.draw_set_transform(Vector2.ZERO)
			for n in 6: bolt(l, f.p, f.p + Vector2.from_angle(n * TAU / 6 + beat * 0.4) * (1.5 + 0.5 * k), 0.26, 0.07 * a, a, n + 380)
		"star":
			v.put(l, WeightView.BURST, f.p, f.a, 0.8 + 0.5 * k, Color(VOLT, 1.0 - k))
			v.put(l, WeightView.BURST, f.p, f.a + 0.4, 0.5 + 0.3 * k, Color(1, 1, 1, 1.0 - k))
			l.draw_set_transform(Vector2.ZERO)
