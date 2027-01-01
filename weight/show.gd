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
enum { MAG, PITCH, MINE, WELL, SPOT, STAKE }      # лист rich/trick2
enum { DART, OPEN, SHUT, SLAB, CLASP, GLASS }
const HALF := [0.768, 0.768, 0.768, 0.614, 1.024, 1.126]      # половина клетки листа в клетках поля

var v: WeightView
var things: Texture2D
var more: Texture2D            # вещи на полу у способностей с двенадцатой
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
	more = WeightView.sheet("rich/trick2")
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
				Trick.ICE:
					for i: int in _cells(e.p): v._spray(v.at_cell(i), 3, 5.0, BONE)
				Trick.CARRY: _puff(_at(e), 5, 0.7)
				Trick.VEIL: v._ring(_at(e), 1.2, VOLT, 0.22)
		"sham": _puff(_at(e), 4, 0.5)
		"recall":
			var b := Vector2(e.x2, e.y2) / U
			fx.append({"k": "trace", "p": _at(e), "q": b, "t": 0.0, "life": 0.42})
			for n in 4: v.ghosts.append({"p": _at(e).lerp(b, n / 4.0), "r": s.players[e.p].face * TAU / Weight.N, "t": -0.05 * n, "id": e.p})
			v._ring(_at(e), 1.5, VOLT, 0.30)
			v._ring(b, 2.0, VOLT, 0.36)
			v._spray(b, 12, 8.0, VOLT)
		"seized":
			v._impact(_at(e), Vector2.from_angle(s.players[e.by].cast_a * TAU / Weight.N), 0, e.p == v.me or e.by == v.me)
			v._spray(_at(e), 12, 8.0, BONE)
		"kicked":
			var d := Vector2.from_angle(e.a * TAU / Weight.N)
			v._ring(_at(e), 1.3, BONE, 0.22)
			v._spray(_at(e), 12, 9.0, BONE, d)
			_puff(_at(e) - d * 0.3, 4, 0.6)
		"hung":
			v._ring(_at(e), 1.5, VOLT, 0.35)
			v._spray(_at(e), 10, 5.0, VOLT)
		"clap":
			fx.append({"k": "clap", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 0.38})
			v.quakes.append({"p": _at(e), "t": 0.0, "k": 1.0})
			v._spray(_at(e), 26, 14.0, VOLT)
			_puff(_at(e), 8, 0.9)
			v.shake = maxf(v.shake, 0.12 if e.p == v.me else 0.05)
		"hop":
			for at: Vector2 in [_at(e), Vector2(e.x2, e.y2) / U]:
				v._ring(at, 1.5, VOLT, 0.30)
				v._spray(at, 8, 7.0, VOLT)
		"faded": _puff(_at(e), 3, 0.5)
		"flame":
			if e.has("big"):
				for n in 5: fx.append({"k": "blaze", "p": _at(e) + Vector2.from_angle(n * TAU / 5) * 0.7, "a": randf() * TAU, "t": -0.04 * n, "life": 0.34})
				v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.8})
			fx.append({"k": "scorch", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 9.0, "s": 2.0 if e.has("big") else 0.9})
		"grapple":
			v._ring(_at(e), 1.2, BONE, 0.24)
			v._spray(_at(e), 14, 8.0, BONE)
			v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.4})
		"pin":
			fx.append({"k": "crack", "p": _at(e), "a": randf() * TAU, "t": 0.0, "life": 6.0})
			_puff(_at(e), 8, 0.8)
			v._spray(_at(e), 16, 9.0, BONE)
			v.quakes.append({"p": _at(e), "t": 0.0, "k": 0.9})
		"trip":
			_puff(_at(e), 6, 0.6)
			v._spray(_at(e), 10, 6.0, BONE)
		"sled": _puff(_at(e), 5, 0.7)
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

func _cells(by: int) -> Array:
	for q: Dictionary in v.sim.tricks: if int(q.k) == Trick.ICE and int(q.by) == by: return q.cells
	return []

# ---------- кисти ----------
## Вещь с листа rich/trick2: size - половина клетки листа в клетках поля.
func prop(l: Node2D, k: int, at: Vector2, rot: float, size: float, col := Color.WHITE) -> void:
	l.draw_set_transform(at, rot, Vector2.ONE * size)
	l.draw_texture_rect_region(more, Rect2(-1, -1, 2, 2), Rect2(k % 3 * 512 + 1, k / 3 * 512 + 1, 510, 510), col)
	l.draw_set_transform(Vector2.ZERO)

## Брошенное под курсор летит дугой: тень ползёт по полу, вещь крупнее в середине пути. Возвращает, где оно и насколько выше пола.
func _arc_of(q: Dictionary) -> Array:
	var t := clampf((q.t + Engine.get_physics_interpolation_fraction()) / Trick.TOSS_T, 0.0, 1.0)
	return [Vector2(q.x0, q.y0).lerp(Vector2(q.x, q.y), t) / U, sin(t * PI) if t < 1.0 else 0.0]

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
			Trick.MAGNET, Trick.TAR, Trick.CHARGE, Trick.HATCH, Trick.MARK: _lying(l, q)
			Trick.FLAME: _flame(l, 5, m[2], 0.7, q.get("r", Trick.FLAME_R) / U * 1.5, Color(1, 1, 1, 0.8))
	for f: Dictionary in fx:
		if f.k == "crack":
			v.put(l, WeightView.CRATER, f.p, f.a, 1.0, Color(1, 1, 1, 0.85 * clampf((f.life - f.t) / 2.0, 0.0, 1.0)))
			l.draw_set_transform(Vector2.ZERO)
		elif f.k == "shut":
			var k := clampf(f.t / 0.07, 0.0, 1.0)
			thing(l, SHUT, f.p, f.a, lerpf(1.25, 0.95, k), Color(1, 1, 1, clampf((f.life - f.t) / 0.15, 0.0, 1.0)))
		elif f.k == "scorch":
			var a := clampf((f.life - f.t) / 3.0, 0.0, 1.0)
			_flame(l, 5, f.p, f.a, f.get("s", 1.25), Color(1, 1, 1, 0.75 * a))
	for p in v.sim.players:                            # замах: куда полетит крюк
		if p.alive and p.casting > 0: _aim(l, p)
	_preview(l)
	l.draw_set_transform(Vector2.ZERO)

## Магнит, смола, заряд, люк и метка на полу. Кольцо цвета хозяина говорит, чьё.
func _lying(l: Node2D, q: Dictionary) -> void:
	var at := Vector2(q.x, q.y) / U
	var t: float = q.t + Engine.get_physics_interpolation_fraction()
	var whose: Color = WeightView.TEAM[q.by]
	var up := 0.0
	if q.has("x0") and q.t <= Trick.TOSS_T and not q.has("x2"):
		var w := _arc_of(q)
		at = w[0]
		up = w[1]
		if int(q.k) != Trick.HATCH: v.put(l, WeightView.SHADOW, at + Vector2(0.1, 0.14) * (1.0 + 3.0 * up), 0, 0.6)
	var down := clampf((t - Trick.TOSS_T) / 8.0, 0.0, 1.0)      # раскрывается, коснувшись пола
	match int(q.k):
		Trick.MAGNET:
			var left := clampf((Trick.MAGNET_T + Trick.TOSS_T - t) / 20.0, 0.0, 1.0)
			var r := Trick.MAGNET_R / U
			if down > 0.0:
				WeightView.hoop(l, v.atlas, at, r, Color(TIDE, 0.55 * left))
				for n in 3:                            # кольца сбегаются к середине: сюда и тянет
					var k := fposmod(n / 3.0 - v.clock * 0.55, 1.0)
					WeightView.arc(l, at, r * k, 0.0, TAU, Color(VOLT, 0.45 * left * (1.0 - k) + 0.05), 0.06, 30)
			prop(l, MAG, at, v.clock * 0.6, 0.66 + 0.35 * up, Color.WHITE)
			WeightView.arc(l, at, 0.52, 0.0, TAU, whose, 0.07, 24)
		Trick.TAR:
			var left := clampf((Trick.TAR_T + Trick.TOSS_T - t) / 30.0, 0.0, 1.0)
			if down <= 0.0: WeightView.disc(l, v.atlas, at, 0.26 + 0.2 * up, INK)
			else:
				prop(l, PITCH, at, 0.3 + q.x % 7, Trick.TAR_R / U * 1.22 * lerpf(0.35, 1.0, down * (2.0 - down)) * lerpf(0.8, 1.0, left), Color(1, 1, 1, minf(1.0, left * 1.5)))
				for n in 3:                            # пузыри лопаются
					var k := fposmod(v.clock * 0.7 + n * 0.37, 1.0)
					WeightView.hoop(l, v.atlas, at + Vector2.from_angle(n * 2.2 + floorf(v.clock * 0.7 + n * 0.37)) * 0.6, 0.05 + 0.13 * k, Color(BONE, 0.5 * (1.0 - k) * left))
				WeightView.arc(l, at, Trick.TAR_R / U, 0.0, TAU, Color(whose, 0.8 * left), 0.05, 36)
		Trick.CHARGE:
			if down > 0.0:
				var mine: bool = q.by == v.me or v.clean
				WeightView.hoop(l, v.atlas, at, Trick.CHARGE_R / U, Color(VOLT if mine else BONE, 0.65 if mine else 0.45))
				WeightView.arc(l, at, 0.62, -PI / 2, -PI / 2 + TAU * clampf(1.0 - t / Trick.CHARGE_T, 0.0, 1.0), BONE, 0.07, 24)
			prop(l, MINE, at, v.clock * 0.5, 0.74 + 0.35 * up, Color.WHITE.lerp(Color(1.7, 1.7, 1.7), 0.6 * v.pulse(7.0 if t < Trick.CHARGE_T - 60 else 24.0)))
			WeightView.arc(l, at, 0.50, 0.0, TAU, whose, 0.06, 24)
		Trick.HATCH:
			if q.has("x2"):
				var b := Vector2(q.x2, q.y2) / U
				var d := b - at
				for n in int(d.length() / 0.5):        # огоньки бегут под полом от люка к люку
					var c := at + d.normalized() * (n * 0.5 + fposmod(v.clock * 1.5, 0.5))
					if c.distance_to(at) > 0.7 and c.distance_to(b) > 0.7: WeightView.disc(l, v.atlas, c, 0.045, Color(VOLT, 0.55))
				_well(l, b, whose, minf(1.0, t / 8.0), clampf((Trick.HATCH_T + Trick.TOSS_T - t) / float(Trick.HATCH_T), 0.0, 1.0))
				_well(l, at, whose, 1.0, clampf((Trick.HATCH_T + Trick.TOSS_T - t) / float(Trick.HATCH_T), 0.0, 1.0))
			else: _well(l, Vector2(q.x, q.y) / U, Color(whose, 0.55), minf(1.0, t / 10.0), 1.0 - t / Trick.HATCH_WAIT)
		Trick.MARK:
			var k := clampf(1.0 - (t - Trick.TOSS_T) / Trick.MARK_T, 0.0, 1.0)
			prop(l, SPOT, at, v.clock * 1.2, 0.86)
			WeightView.arc(l, at, 0.86, -PI / 2, -PI / 2 + TAU * k, whose, 0.09, 30)

func _well(l: Node2D, at: Vector2, whose: Color, open: float, left: float) -> void:
	prop(l, WELL, at, 0.0, 0.78 * lerpf(0.4, 1.0, open * (2.0 - open)))
	WeightView.arc(l, at, 0.74, -PI / 2, -PI / 2 + TAU * left, whose, 0.09, 30)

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
		var mid: Vector2 = Vector2(plan.at) / U if plan.has("at") else v.pos(v.me)
		if plan.has("at"):
			var old := Trick.again(v.sim, p)
			var from: Vector2 = Vector2(old.x, old.y) / U if not old.is_empty() else v.pos(v.me)
			var d := mid - from
			for n in range(2, int(d.length() / 0.32)): WeightView.disc(l, v.atlas, from + d.normalized() * n * 0.32, 0.055, on)
			if p.trick == Trick.HATCH: prop(l, WELL, mid, 0.0, 0.78, Color(1, 1, 1, 0.65 * on.a))
			else: WeightView.disc(l, v.atlas, mid, 0.14, on)
		WeightView.disc(l, v.atlas, mid, plan.ring / U, Color(TIDE, 0.16 * on.a))
		WeightView.hoop(l, v.atlas, mid, plan.ring / U, on)
	if plan.has("bar"):
		var a := Vector2(plan.bar[0]) / U
		var b := Vector2(plan.bar[1]) / U
		l.draw_line(a, b, Color(INK, 0.7 * on.a), 0.30)
		l.draw_line(a, b, Color(on, 0.75 * on.a), 0.16)
		for at: Vector2 in [a, b]: WeightView.disc(l, v.atlas, at, 0.17, on)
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
	if p.trick == Trick.CARRY or p.trick == Trick.KICK:
		for pts: PackedVector2Array in Trick.plan(v.sim, p, p.cast_a).lanes: v._lane(l, pts, VOLT, 0.50, p.trick == Trick.KICK)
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
		var man := WeightView.MAN_NOW * minf(1.0, 0.6 + m[0].t / 14.0)
		var foot := sin(v.clock * 14.0) if d != Vector2.ZERO else 0.0
		v.put(l, WeightView.SHADOW, at + Vector2(0.12, 0.16), 0, WeightView.MAN * 1.42)
		Heroes.man(l, v.cast[i], Heroes.RUN_A if foot > 0.35 else Heroes.RUN_B if foot < -0.35 else Heroes.STAND, at, rot, man, Color(1, 1, 1, 0.72 if i == v.me else 1.0), WeightView.TEAM[i])      # своего видно насквозь: не перепутаешь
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
					_chain(l, v.pos(q.by) + Vector2.from_angle(a) * 0.55, at - Vector2.from_angle(a) * 0.4, 0.0)
					thing(l, DART, at, a, 0.92)
			Trick.TRIPLE:
				var at := _lerp(m)
				_comet(l, at, q.a * TAU / Weight.N, 0.9)
				Heroes.ball(l, v.balls[q.by], at, v.clock * 9.0, 0.72, Color(1.0, 0.72, 0.58), WeightView.TEAM[q.by], WeightView.hot(1))
				l.draw_set_transform(Vector2.ZERO)
				WeightView.hoop(l, v.atlas, at, 0.30, WeightView.hot(1), true)      # раскалён: он бьёт
				l.draw_set_transform(Vector2.ZERO)
			Trick.PULSE: _wave(l, m[2], q)
			Trick.VEIL: _curtain(l, m[2], q)
			Trick.FLAME: _bonfire(l, m[2], q)
			Trick.SLED:
				var at := _lerp(m)
				var d := Vector2.from_angle(q.a * TAU / Weight.N)
				var w := d.orthogonal()
				for n in 3: l.draw_line(at - d * 0.55 + w * (n - 1) * 0.3, at - d * (1.5 + 0.35 * (n % 2)) + w * (n - 1) * 0.3, Color(BONE, 0.55), 0.07)
				v.put(l, WeightView.UNDER, at, 0, 1.0)
				v.thing(l, v.A_ if int(q.look) % 2 else v.B_, at, 0.05 * sin(v.clock * 40.0), 1.06)
				l.draw_set_transform(Vector2.ZERO)
				if q.has("hot"): for n in 4: _flame(l, (int(v.clock * 12.0) + n) % 4, at - d * 0.1 + w * (n - 1.5) * 0.25, d.angle() + PI, 0.9)
	for p in s.players:
		if not p.alive: continue
		var at := v.pos(p.id)
		if p.rush > 0:                                 # захват: плечом вперёд, за спиной полосы
			var d := Vector2.from_angle(p.cast_a * TAU / Weight.N)
			var w := d.orthogonal()
			for n in 5:
				var far := 1.1 + 0.5 * absf(sin(n * 2.3 + v.clock * 30.0))
				l.draw_line(at - d * 0.5 + w * (n - 2) * 0.2, at - d * far + w * (n - 2) * 0.24, Color(BONE, 0.6), 0.055)
			var nose := at if p.load_ < 0 else v.pos(p.load_)
			WeightView.arc(l, nose, 0.78, d.angle() - 0.9, d.angle() + 0.9, INK, 0.20, 12)
			WeightView.arc(l, nose, 0.78, d.angle() - 0.9, d.angle() + 0.9, VOLT, 0.10, 12)
		if p.tug > 0 and p.tugger == p.id:             # гарпун в стене: цепь несёт хозяина
			var hold := Vector2(p.tug_x, p.tug_y) / U
			_chain(l, at + (hold - at).normalized() * 0.55, hold, 1.0)
			thing(l, DART, hold, (hold - at).angle(), 0.8)
		elif p.tug > 0:                                # крюк сидит, цепь натянута
			var from := v.pos(p.tugger)
			_chain(l, from + (at - from).normalized() * 0.55, at, 1.0)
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
		if c.state == Weight.FLY and c.hang > 0:        # висит в завесе: дрожит, дуга показывает, сколько ещё
			var at := v.aloft(c.id)
			WeightView.arc(l, at, 0.62, -PI / 2, -PI / 2 + TAU * c.hang / float(Trick.HANG), INK, 0.17, 24)
			WeightView.arc(l, at, 0.62, -PI / 2, -PI / 2 + TAU * c.hang / float(Trick.HANG), VOLT, 0.09, 24)
			for n in 2: bolt(l, at + Vector2.from_angle(beat * 1.1 + n * PI) * 0.5, at + Vector2.from_angle(beat * 1.1 + n * PI + 1.5) * 0.5, 0.10, 0.04, 0.9, n + c.id * 10 + 500)
		if c.state != Weight.FLY or c.trick < 0: continue
		var at := v.aloft(c.id)
		if c.trick == Trick.FIRE:
			_blaze(l, at, c.ang * TAU / Weight.N, 1.6, 0.56)
			Heroes.ball(l, v.balls[c.id], at, v.clock * 11.0, 1.07, Color(1.0, 0.62, 0.40), WeightView.TEAM[c.id], WeightView.hot(2))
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

## Завеса: два столбика и рябь между ними.
func _curtain(l: Node2D, at: Vector2, q: Dictionary) -> void:
	var t: float = q.t + Engine.get_physics_interpolation_fraction()
	var a := minf(clampf(t / 8.0, 0.0, 1.0), clampf((Trick.VEIL_T - t) / 20.0, 0.0, 1.0))
	var side := Vector2.from_angle(q.a * TAU / Weight.N + PI / 2)
	var out := Vector2.from_angle(q.a * TAU / Weight.N)
	var w := Trick.VEIL_W / U
	l.draw_line(at - side * w, at + side * w, Color(TIDE, 0.42 * a), 0.62)
	for n in 3:                                      # три нити, каждая колышется сама
		var was := at - side * w
		for i in range(1, 17):
			var k := i / 16.0
			var to := at + side * w * (k * 2.0 - 1.0) + out * ((n - 1) * 0.17 + 0.09 * sin(k * 13.0 + v.clock * (5.0 + n) + n * 2.0) * sin(k * PI))
			l.draw_line(was, to, Color(VOLT if n == 1 else BONE, (0.95 if n == 1 else 0.6) * a), 0.07 if n == 1 else 0.04)
			was = to
	for g: float in [-1.0, 1.0]:
		prop(l, STAKE, at + side * w * g, 0.0, 0.62, Color(1, 1, 1, a))
		WeightView.arc(l, at + side * w * g, 0.36, 0.0, TAU, Color(WeightView.TEAM[q.by], a), 0.06, 20)

## Огонь на полу: языки по всему пятну, к концу ниже.
func _bonfire(l: Node2D, at: Vector2, q: Dictionary) -> void:
	var f := int(v.clock * 12.0)
	var r: float = q.get("r", Trick.FLAME_R) / U
	var left := clampf((Trick.FLAME_T - q.t) / 30.0, 0.0, 1.0)
	var n := 16 if r > 1.0 else 7
	for i in n:
		rng.seed = (f + i * 3) * 7907 + i
		var g := i * 2.4
		var p := at + Vector2.from_angle(g) * r * sqrt((i + 0.3) / n) * 0.9
		_flame(l, (f + i) % 4, p, -PI / 2 + rng.randf_range(-0.35, 0.35), (0.62 if r < 1.0 else 0.85) * rng.randf_range(0.8, 1.15) * (0.35 + 0.65 * left), Color.WHITE, 1.0 if (f + i) % 2 else -1.0)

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
				Heroes.ball(l, v.balls[p.id], at + Vector2.from_angle(b) * 0.92, b, 0.60, Color(1, 1, 1, a), WeightView.TEAM[p.id])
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
		"trace":                                       # вернулся к метке: след
			var a := 1.0 - k
			for n in 2: bolt(l, f.p, f.q, 0.22 * a, 0.08 - 0.03 * n, a, n + 440)
			_twins(l, f.q, 0.7 + 0.8 * k, a)
		"clap":                                        # кольцо до самого края, дальше него не бьёт
			var a := minf(1.0, 2.0 * (1.0 - k))
			var r := Trick.CHARGE_R / U * (1.0 - pow(1.0 - k, 3.0))
			v.put(l, WeightView.BURST, f.p, f.a, 1.6 + 0.8 * k, Color(1, 1, 1, a))
			l.draw_set_transform(Vector2.ZERO)
			WeightView.arc(l, f.p, r, 0.0, TAU, Color(INK, 0.8 * a), 0.34 * a + 0.05, 40)
			WeightView.arc(l, f.p, r, 0.0, TAU, Color(VOLT, a), 0.20 * a + 0.03, 40)
			for n in 8: l.draw_line(f.p + Vector2.from_angle(f.a + n * TAU / 8) * r * 0.55, f.p + Vector2.from_angle(f.a + n * TAU / 8) * r * 0.9, Color(1, 1, 1, a), 0.09 * a)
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
