class_name Epic
extends RefCounted
## Большое на поле: железный великан и события арен. Только рисунок, на бой не влияет.
## Рисует на слоях WeightView: пол, предупреждения, поверх бойцов, поверх бортов.

const U := float(Weight.U)
const BIG := 0.86                      # великан на поле: плечи шириной 2.6 клетки
const HALF := [1.806, 1.806, 1.143, 1.143, 1.143, 1.143]      # половина клетки листа в клетках поля
enum { TRUNK, TORN, HEAD, ARM, FOOT, SHOT }
const RED := Color("ff3b20")
const INK := Color("161415")
const BONE := Color("efe6d8")
const FALL := 24                       # за сколько тиков до удара видно, как он падает сверху

var v: WeightView
var big: Texture2D
var bits: Texture2D                    # вещи события этой арены
var was := Vector2.ZERO                # где великан был на прошлом тике и где теперь
var now_ := Vector2.ZERO
var face := 0.0
var look := 0.0
var stride := 0.0
var flash := 0.0
var punch := {}                        # кулак вылетел на поршне: {to, t}
var home := {}                         # ядро катится назад к хозяину: {from, t}
var bump := 0.0                        # присел после удара
var lifts := []                        # крюк уходит вверх, груз остался
var stains := []                       # остывшая лава и мокрый пол
var tracks := 0.0                      # насколько выдвинулись поперечные пути

func _init(view: WeightView) -> void: v = view

func start() -> void:
	punch = {}; home = {}
	lifts.clear(); stains.clear()
	flash = 0.0; bump = 0.0; stride = 0.0; tracks = 0.0
	var s := v.sim
	big = WeightView.sheet("rich/giant") if not s.rules.giant.is_empty() else null
	bits = WeightView.sheet("rich/omen_%d" % int(s.rules.arena)) if not s.rules.omens.is_empty() and int(s.rules.arena) in [0, 1, 2, 3] else null

# ---------- время ----------
func tick() -> void:
	var s := v.sim
	var g := s.giant
	if g != null:
		was = now_ if g.age > 1 else Vector2(g.x, g.y) / U
		now_ = Vector2(g.x, g.y) / U
		stride += was.distance_to(now_)
		if s.tick % (9 if g.rage else 16) == 0 and g.state != Giant.LEAVE:      # дым из двух труб
			for n: float in [-1.0, 1.0]:
				v.bits.append({"k": WeightView.SMOKE, "p": v.tall.big.chimney(n) if v.tall else now_ + Vector2(-0.18, 0.44 * n).rotated(face) * BIG, "v": Vector2.from_angle(face + PI + 0.5 * n) * randf_range(0.9, 1.6), "t": 0.0, "life": randf_range(0.6, 1.0), "c": Color(0.13, 0.12, 0.13, 0.55), "s": randf_range(0.28, 0.44), "drag": 0.4, "r": randf() * TAU, "w": 1.0})
		if g.rage and g.alive() and s.tick % 5 == 0: v._spray(now_ + Vector2(-0.05, 1.05).rotated(face) * BIG, 1, 5.0, Color("ffb35c"))
	var o := s.omen
	if o == null: return
	if o.kind == Happening.TRAIN:
		for p: Dictionary in o.parts:
			if not o.live(p): continue
			var at := o.train(s, p)
			var nose: float = (at.y if p.way > 0 else at.x) / U - 1.05 * p.way
			var c := (Vector2(p.rect.position) + Vector2(p.rect.size) / 2)
			c = Vector2(c.x, nose) if o.flips else Vector2(nose, c.y)
			if not Rect2(0, 0, s.W, s.H).has_point(c): continue
			var side := Vector2(1, 0) if o.flips else Vector2(0, 1)
			for n: float in [-1.0, 1.0]:                 # пар бьёт из цилиндров в стороны, сам паровоз не закрывает
				v.bits.append({"k": WeightView.SMOKE, "p": c + side * n * 1.05, "v": side * n * randf_range(3.0, 7.0) + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), "t": 0.0, "life": randf_range(0.35, 0.65), "c": Color(0.93, 0.90, 0.82, 0.8), "s": randf_range(0.35, 0.65), "drag": 3.5, "r": randf() * TAU, "w": 1.5})
			v.shake = maxf(v.shake, 0.035)
	elif o.kind == Happening.LAVA and s.tick % 4 == 0:
		for p: Dictionary in o.parts:
			if o.live(p): v._spray(v.at_cell(p.cells[randi() % p.cells.size()]), 1, 3.5, Color("ffb35c"))

func pass_time(dt: float) -> void:
	var g := v.sim.giant
	flash = maxf(0.0, flash - dt * 6.0)
	bump = maxf(0.0, bump - dt * 3.5)
	if g != null:
		face = lerp_angle(face, g.face * TAU / Weight.N, 1.0 - exp(-dt * 20.0))
		var foe := g.foe if g.foe >= 0 else g.last
		var want := 0.0
		if g.winding(): want = 0.0 if g.state == Giant.STOMP else angle_difference(face, (Vector2(g.tx, g.ty) / U - now_).angle() if g.state == Giant.FIST else g.ang * TAU / Weight.N)
		elif foe >= 0: want = angle_difference(face, (v.cur[foe] - now_).angle())
		look = lerpf(look, clampf(want, -0.6, 0.6), 1.0 - exp(-dt * 8.0))
	if not punch.is_empty():
		punch.t += dt
		if punch.t > 0.62: punch = {}
	if not home.is_empty():
		home.t += dt
		if home.t > 0.5: home = {}
	for q: Dictionary in lifts: q.t += dt
	lifts = lifts.filter(func(q): return q.t < 1.1)
	if v.sim.omen != null and v.sim.omen.flips: tracks = minf(1.0, tracks + dt * 0.8)

func react(e: Dictionary) -> void:
	var at := Vector2(e.get("x", 0), e.get("y", 0)) / U
	var close := clampf(1.4 - at.distance_to(v.cur[v.me]) / 12.0, 0.25, 1.0) if v.sim.players[v.me].alive else 0.6
	match e.e:
		"giant":
			face = PI / 2
			was = at
			now_ = at
			v.shake = maxf(v.shake, 0.30 * close)
			v.quakes.append({"p": at, "t": 0.0, "k": 1.0})
			v._ring(at, 6.5, BONE, 0.7)
			v._ring(at, 3.6, INK, 0.5)
			v._chips(at, 26, 13.0)
			v._smoke(at, 14, 1.8)
			v.scars.append({"p": at, "r": randf() * TAU, "s": 3.4, "t": 0.0, "k": WeightView.CRATER})
		"giant_step":
			v.shake = maxf(v.shake, 0.045 * close)
			v.quakes.append({"p": at, "t": 0.0, "k": 0.35})
			v._smoke(at, 2, 0.9)
		"giant_slam":
			punch = {"to": at, "t": 0.0}
			bump = 1.0
			v.shake = maxf(v.shake, 0.24 * close)
			v.quakes.append({"p": at, "t": 0.0, "k": 1.0})
			v._ring(at, e.r / U * 1.45, BONE, 0.4)
			v._chips(at, 16, 10.0)
			v._smoke(at, 8, 1.3)
			v.bursts.append({"p": at, "a": randf() * TAU, "s": 3.6, "t": 0.0, "life": 0.18, "c": Color("ff9a35")})
			v.scars.append({"p": at, "r": randf() * TAU, "s": 2.4, "t": 0.0, "k": WeightView.CRATER})
		"giant_throw":
			var way := Vector2.from_angle(e.a * TAU / Weight.N)
			bump = 0.7
			v.cuts.append({"p": at + way * 2.2, "a": way.angle(), "s": 4.2, "w": 0.9, "t": 0.0, "life": 0.22, "c": Color("ff9a35")})
			v._ring(at, 3.0, BONE, 0.3)
			v.shake = maxf(v.shake, 0.12 * close)
		"giant_ball":
			home = {"from": at, "t": 0.0}
			v.shake = maxf(v.shake, 0.20 * close)
			v.quakes.append({"p": at, "t": 0.0, "k": 0.8})
			v._ring(at, 2.6, BONE, 0.35)
			v._chips(at, 12, 9.0)
			v._smoke(at, 6, 1.1)
			v.scars.append({"p": at, "r": randf() * TAU, "s": 1.9, "t": 0.0, "k": WeightView.CRATER})
		"giant_stomp":
			bump = 1.0
			v.shake = maxf(v.shake, 0.26 * close)
			v.quakes.append({"p": at, "t": 0.0, "k": 1.0})
			for n in 10: v._smoke(at + Vector2.from_angle(n * TAU / 10) * 1.5, 1, 0.8)
			v.scars.append({"p": at + Vector2(0.3, 0.6).rotated(face), "r": randf() * TAU, "s": 1.8, "t": 0.0, "k": WeightView.CRATER})
		"giant_hit":
			flash = 1.0
			v._shards(at, 6 if e.weak else 4, Color("8b939b"), (at - now_))
			v._spray(at, 18 if e.weak else 9, 9.0 if e.weak else 6.0, Color("ffb35c") if e.weak else BONE, at - now_)
			v.bursts.append({"p": at, "a": (at - now_).angle(), "s": 2.2 if e.weak else 1.3, "t": 0.0, "life": 0.14, "c": Color("ff9a35")})
			if e.weak: v._ring(at, 2.0, Color("ffb35c"), 0.3)
		"giant_rage":
			v._ring(at, 5.0, Color("ff9a35"), 0.55)
			v._shards(at + Vector2(0, 1.0).rotated(face), 22, Color("8b939b"), Vector2(0, 1).rotated(face))
			v._smoke(at, 10, 1.4)
			v.shake = maxf(v.shake, 0.16 * close)
		"giant_down":
			for n in 3: v._ring(at, 3.0 + 2.4 * n, [BONE, Color("ff9a35"), BONE][n], 0.5 + 0.2 * n)
			v._shards(at, 40, Color("8b939b"), Vector2.RIGHT)
			v._shards(at, 40, Color("6e6660"), Vector2.LEFT)
			v._spray(at, 60, 15.0, Color("ffb35c"))
			v._smoke(at, 16, 2.0)
			v.bursts.append({"p": at, "a": 0.0, "s": 6.0, "t": 0.0, "life": 0.26, "c": Color("ff9a35")})
			v.scars.append({"p": at, "r": randf() * TAU, "s": 3.8, "t": 0.0, "k": WeightView.CRATER})
			v.quakes.append({"p": at, "t": 0.0, "k": 1.0})
			v.shake = maxf(v.shake, 0.34 * close)
			v.punch = 0.05 * close
			v.punch_at = at
		"giant_gone": v._smoke(at, 14, 1.8)
		"crush":
			v._chips(at, 7, 6.0)
			v._smoke(at, 2, 0.8)
		"strike": _strike(e, at, close)

func _strike(e: Dictionary, at: Vector2, close: float) -> void:
	match int(e.kind):
		Happening.CRANE:
			lifts.append({"p": at, "turn": v.sim.omen != null and v.sim.omen.flips, "t": 0.0})
			v.shake = maxf(v.shake, 0.24 * close)
			v.quakes.append({"p": at, "t": 0.0, "k": 1.0})
			v._ring(at, 4.0, BONE, 0.4)
			for i: int in e.cells: v._smoke(v.at_cell(i), 2, 1.1)
			v._chips(at, 14, 10.0)
		Happening.TRAIN: v.shake = maxf(v.shake, 0.12 * close)
		Happening.LAVA:
			for i: int in e.cells:
				v._spray(v.at_cell(i), 5, 8.0, Color("ffb35c"))
				if i % 2: v._smoke(v.at_cell(i), 1, 1.0)
			v._ring(at, 3.4, Color("ff9a35"), 0.4)
			v.shake = maxf(v.shake, 0.12 * close)
			stains.append({"cells": e.cells, "k": 0})
		Happening.PIPE:
			for i: int in e.cells: v._shards(v.at_cell(i), 2, Color("c47a4c"), Vector2.from_angle(randf() * TAU))
			v._ring(at, 3.6, BONE, 0.4)
			v.shake = maxf(v.shake, 0.14 * close)
		Happening.ICE:
			for i: int in e.cells: v._shards(v.at_cell(i), 4, Color("bfe0f2"), Vector2.from_angle(randf() * TAU))
			v._ring(at, 3.4, Color("bfe4ff"), 0.45)
			v.quakes.append({"p": at, "t": 0.0, "k": 0.8})
			v.shake = maxf(v.shake, 0.18 * close)

# ---------- помощники ----------
func _g() -> Vector2: return was.lerp(now_, Engine.get_physics_interpolation_fraction())

func part(l: Node2D, k: int, at: Vector2, rot: float, s: float, col := Color.WHITE) -> void:
	l.draw_set_transform(at, rot, Vector2(s, s))
	var h: float = HALF[k]
	l.draw_texture_rect_region(big, Rect2(-h, -h, h * 2, h * 2), Rect2((k % 3) * 640 + 1, (k / 3) * 640 + 1, 638, 638), col)

## Ядро великана, в том числе на цепи у того, кто его добыл.
func shot(l: Node2D, at: Vector2, rot: float, r: float, col := Color.WHITE) -> void: part(l, SHOT, at, rot + PI / 2, r / 0.5, col)

## Круг, который сейчас накроет: край сразу весь, красное растёт из середины и доходит в миг удара.
func _circle(l: Node2D, at: Vector2, r: float, k: float) -> void:
	l.draw_set_transform(Vector2.ZERO)
	WeightView.disc(l, v.atlas, at, r, Color(RED, 0.15))
	WeightView.disc(l, v.atlas, at, r * k, Color(RED, 0.26))
	WeightView.arc(l, at, r, 0, TAU, Color(INK, 0.6), 0.17, 44)
	WeightView.arc(l, at, r, 0, TAU, RED, 0.085, 44)

## Клетки, куда сейчас ударит: заливка густеет, по краю красная черта, внутри растёт столбик времени.
func _zone(l: Node2D, cells: Array, k: float) -> void:
	var w := v.sim.W
	var on := 0.13 + 0.30 * k + (0.10 * v.pulse(8.0 + 16.0 * k) if k > 0.6 else 0.0)
	for i: int in cells: v.put(l, WeightView.SOLID, v.at_cell(i), 0, 0.645, Color(0.95, 0.22, 0.06, on))
	l.draw_set_transform(Vector2.ZERO)
	for i: int in cells:
		for d: Vector2i in Weight.DIRS:
			var j := Vector2i(i % w, i / w) + d
			if cells.has(j.y * w + j.x) and j.x >= 0 and j.x < w: continue
			var c := v.at_cell(i) + Vector2(d) * 0.5
			var n := Vector2(d).orthogonal() * 0.53
			l.draw_line(c - n, c + n, Color(INK, 0.55), 0.17)
			l.draw_line(c - n, c + n, RED, 0.085)

# ---------- пол ----------
func ground(l: Node2D) -> void:
	var s := v.sim
	if int(s.rules.arena) == Happening.TRAIN and bits != null: _rails(l)
	for q: Dictionary in stains:                    # где была лава, остаётся чёрная корка
		for i: int in q.cells:
			if v._dry(v.at_cell(i)): WeightView.disc(l, v.atlas, v.at_cell(i) + _jit(i) * 0.06, 0.52, Color(0.05, 0.04, 0.045, 0.62))

func _jit(i: int) -> Vector2: return Vector2(sin(i * 12.9898), cos(i * 78.233))

## Пути в цехе лежат с начала боя: по ним видно, где пройдёт поезд. Поперечные выдвигаются ко второму событию.
func _rails(l: Node2D) -> void:
	var s := v.sim
	for turn in 2:
		if turn == 1 and tracks <= 0.0: continue
		var long := s.H if turn else s.W
		var across := (s.W if turn else s.H) / 2
		for k in 2:
			var row := across + (-6 if k == 0 else 5) - (2 if turn and k == 0 else 0) + (2 if turn and k == 1 else 0)
			for i in long:
				if turn and (i / float(long) if k == 0 else 1.0 - i / float(long)) > tracks: continue
				var at := Vector2(row + 1.0, i + 0.5) if turn else Vector2(i + 0.5, row + 1.0)
				if not v._dry(at - Vector2(0.5, 0.0) if turn else at - Vector2(0.0, 0.5)): continue
				l.draw_set_transform(at, PI / 2 if turn else 0.0)
				l.draw_texture_rect_region(bits, Rect2(-0.505, -1, 1.01, 2), Rect2(1024, 512, 256, 512), Color(0.72, 0.70, 0.68, 0.85))
	l.draw_set_transform(Vector2.ZERO)

## Дыры во льду: чёрная вода, рваный край, толщина плиты по кромке.
func holes(l: Node2D) -> void:
	var s := v.sim
	var px := v.abyss.texture.get_size().x / 6.5
	for part_ in 3:
		for i in s.cells.size():
			if s.cells[i] != Weight.HOLE: continue
			var c := Vector2(i % s.W, i / s.W)
			l.draw_set_transform(Vector2.ZERO)
			if part_ == 0:
				l.draw_rect(Rect2(c, Vector2.ONE).grow(0.10), INK)
				continue
			if part_ == 1:
				l.draw_texture_rect_region(v.abyss.texture, Rect2(c, Vector2.ONE), Rect2(Vector2(fposmod(c.x, 6.0), fposmod(c.y, 6.0)) * px, Vector2(px, px)), Color(0.70, 0.76, 0.82))
				continue
			for n in 4:
				var d: Vector2i = Weight.DIRS[n]
				var j := Vector2i(c) + d
				if s.cells[j.y * s.W + j.x] == Weight.HOLE: continue
				var m := c + Vector2(0.5, 0.5) + Vector2(d) * 0.5
				var side := Vector2(d).orthogonal()
				for q in 4:                                # зубцы льда над водой
					var a := m + side * (-0.5 + q * 0.25)
					var b := m + side * (-0.25 + q * 0.25)
					var deep := 0.10 + 0.15 * absf(sin((i * 4 + q + n * 7) * 2.37))
					var tip := a.lerp(b, 0.5 + 0.2 * sin(i + q * 1.7)) - Vector2(d) * deep
					l.draw_colored_polygon(PackedVector2Array([a, tip, b]), Color("16323f"))
					l.draw_colored_polygon(PackedVector2Array([a, tip - (tip - m) * 0.42, b]), Color("b9dbe8"))
				l.draw_line(m - side * 0.52, m + side * 0.52, Color("d8eef6"), 0.05)
	l.draw_set_transform(Vector2.ZERO)

# ---------- предупреждения ----------
func signals(l: Node2D) -> void:
	var s := v.sim
	var left := s.coming()
	if left >= 0:                                   # тень растёт посреди арены
		var k := 1.0 - left / float(Weight.COMING)
		var at := v.at_cell(s.HUB)
		WeightView.disc(l, v.atlas, at, 0.6 + 1.0 * k * k, Color(0, 0, 0, 0.25 + 0.45 * k))
		_circle(l, at, 1.65, k)
		for n in 4:
			var a := n * PI / 2 + PI / 4 + v.clock * 0.5
			v.put(l, WeightView.CHEVRON, at + Vector2.from_angle(a) * (2.05 + 0.12 * v.pulse(7.0)), a + PI, 0.6, Color(RED, 0.95))
		l.draw_set_transform(Vector2.ZERO)
	if s.giant != null: _threat(l, s.giant)
	if s.omen != null: _omen(l, s.omen)

func _threat(l: Node2D, g: Giant) -> void:
	var at := _g()
	var k := 1.0 - g.t / float(g.all)
	l.draw_set_transform(Vector2.ZERO)
	match g.state:
		Giant.FIST: _circle(l, Vector2(g.tx, g.ty) / U, Giant.FIST_R / U, k)
		Giant.BALL: _lane(l, at, k, 0.0, g)
		Giant.STOMP:
			var far := Giant.WAVE_FAR / U
			WeightView.disc(l, v.atlas, at, far, Color(RED, 0.07 + 0.05 * k))
			for n in 24: WeightView.arc(l, at, far, n * TAU / 24, (n + 0.62) * TAU / 24, RED, 0.09, 3)
			WeightView.arc(l, at, lerpf(far, 1.2, k), 0, TAU, Color(RED, 0.25 + 0.6 * k), 0.12, 44)      # круг стягивается к ноге
	if g.fly >= 0: _lane(l, at, 1.0, g.fly / U, g)
	if g.wave > 0:                                  # топот идёт кольцом: перепрыгнуть рывком или принять на блок
		var r := (g.wave + Giant.WAVE_V * Engine.get_physics_interpolation_fraction()) / U
		var fade := clampf((Giant.WAVE_FAR / U - r) / 1.2, 0.25, 1.0)
		WeightView.arc(l, at, r - 0.22, 0, TAU, Color(INK, 0.45 * fade), 0.42, 52)
		WeightView.arc(l, at, r, 0, TAU, Color(INK, 0.9 * fade), 0.46, 52)
		WeightView.arc(l, at, r, 0, TAU, Color("ff9a35", fade), 0.30, 52)
		WeightView.arc(l, at, r + 0.05, 0, TAU, Color(1, 0.96, 0.88, fade), 0.11, 52)
	l.draw_set_transform(Vector2.ZERO)

## Полоса под его ядро: та же, что у бойцов, только шире.
func _lane(l: Node2D, at: Vector2, k: float, gone: float, g: Giant) -> void:
	var way := Vector2.from_angle(g.ang * TAU / Weight.N)
	var from := at + way * maxf(0.9, gone)
	var to := at + way * (g.far / U)
	var n := way.orthogonal() * (Giant.LANE / U)
	if from.distance_to(to) < 0.1: return
	l.draw_line(from, to, Color(RED, 0.16), Giant.LANE / U * 2)
	l.draw_line(from, from.lerp(to, k), Color(RED, 0.24), Giant.LANE / U * 2)
	for q: Vector2 in [n, -n]:
		l.draw_line(from + q, to + q, Color(INK, 0.55), 0.17)
		l.draw_line(from + q, to + q, RED, 0.085)
	WeightView.arc(l, to, Giant.LANE / U, way.angle() - PI / 2, way.angle() + PI / 2, RED, 0.085, 14)

func _omen(l: Node2D, o: Happening) -> void:
	var s := v.sim
	var frac := Engine.get_physics_interpolation_fraction()
	for p: Dictionary in o.parts:
		if p.done: continue
		var left := o.left(p) - frac
		var k := clampf(1.0 - left / float(Happening.WARN), 0.0, 1.0)
		var on := o.live(p)
		match o.kind:
			Happening.TRAIN: if not on or _tail(o, p) > 0: _track(l, o, p, k, on)
			Happening.LAVA:
				if on: _pool(l, o, p)
				else:
					_zone(l, p.cells, k)
					for i: int in p.cells: v.put(l, WeightView.RIFT, v.at_cell(i), PI / 2 * (i % 4), 1.0, Color(1.0, 0.72, 0.36, k * k))
			Happening.PIPE:
				if on: for i: int in p.cells: v.put(l, WeightView.SOLID, v.at_cell(i), 0, 0.645, Color(0.95, 0.30, 0.12, 0.30))
				else: _zone(l, p.cells, k)
				_pipe(l, o, p, k, on)
			Happening.CRANE:
				var r := Rect2(p.rect)
				_zone(l, p.cells, k)
				l.draw_set_transform(r.get_center() + Vector2(sin(v.clock * 1.9), cos(v.clock * 1.4)) * 0.12 * (1.0 - k))
				l.draw_rect(Rect2(-r.size / 2, r.size).grow(-0.45 * (1.0 - k)), Color(0, 0, 0, 0.18 + 0.42 * k))
			Happening.ICE:
				_zone(l, p.cells, k)
				for i: int in p.cells: v.put(l, WeightView.RIFT, v.at_cell(i), PI / 2 * (i % 4), 1.0, Color(0.05, 0.10, 0.14, minf(1.0, k * 1.5)))
	l.draw_set_transform(Vector2.ZERO)

## Насколько поезд ещё не ушёл с поля.
func _tail(o: Happening, p: Dictionary) -> float:
	var s := v.sim
	var long := s.H if o.flips else s.W
	return long - (o.t - p.at) * Happening.TRAIN_V / U + Happening.TRAIN_LONG / U

func _track(l: Node2D, o: Happening, p: Dictionary, k: float, on: bool) -> void:
	var s := v.sim
	var r := Rect2(p.rect)
	l.draw_set_transform(Vector2.ZERO)
	l.draw_rect(r, Color(0.95, 0.22, 0.06, 0.34 if on else 0.10 + 0.20 * k + (0.08 * v.pulse(16.0) if k > 0.7 else 0.0)))
	var side := Vector2(1, 0) if o.flips else Vector2(0, 1)
	var run := Vector2(0, 1) if o.flips else Vector2(1, 0)
	var long := float(s.H if o.flips else s.W)
	for q in 2:
		var a := r.position + side * 2.0 * q
		l.draw_line(a, a + run * long, Color(INK, 0.55), 0.17)
		l.draw_line(a, a + run * long, RED, 0.085)
	if on: return
	var way: Vector2 = run * p.way
	var begin: Vector2 = r.position + side + (run * long if p.way < 0 else Vector2.ZERO)
	for n in int(long / 3.0) + 1:                   # стрелки бегут туда, куда пойдёт поезд
		var d := fposmod(n * 3.0 + v.clock * 4.0, long)
		var fade := clampf(minf(d, long - d) / 1.5, 0, 1)
		v.put(l, WeightView.CHEVRON, begin + way * d, way.angle(), 0.95, Color(RED, (0.45 + 0.5 * k) * fade))

func _pool(l: Node2D, o: Happening, p: Dictionary) -> void:
	var age: float = (o.t - p.at) / 60.0
	var rest: float = (p.at + Happening.LAST[Happening.LAVA] - o.t) / 60.0
	var k := minf(1.0, 0.4 + age / 0.25) * clampf(rest / 1.2 + 0.25, 0.0, 1.0)
	var cool := clampf(1.0 - rest / 2.0, 0, 1)
	var at := Rect2(p.rect).get_center()
	var glow := Color.WHITE.lerp(Color(0.30, 0.24, 0.24), cool)
	v.put(l, WeightView.GLOW, at, 0, 4.2, Color(1.0, 0.30, 0.06, (0.26 + 0.05 * v.pulse(2.2)) * k * (1.0 - cool)))
	l.draw_set_transform(at, 0, Vector2(k, k) * (1.0 + 0.006 * sin(v.clock * 2.1)))
	l.draw_texture_rect_region(bits, Rect2(-2.3, -2.3, 4.6, 4.6), Rect2(1, 1, 958, 958), Color(glow, clampf(rest / 0.8, 0.0, 1.0)))
	for i: int in p.cells:                          # пузыри вздуваются и лопаются
		var b := fposmod(v.clock * 0.8 + i * 0.37, 1.0)
		var c := v.at_cell(i) + _jit(i + int(v.clock * 0.8 + i * 0.37) * 7) * 0.32
		l.draw_set_transform(Vector2.ZERO)
		if b < 0.7:
			WeightView.disc(l, v.atlas, c, 0.17 * b / 0.7 * k, INK)
			WeightView.disc(l, v.atlas, c, 0.13 * b / 0.7 * k, Color("ffd98a").lerp(INK, cool))
		else: WeightView.arc(l, c, 0.15 + 0.12 * (b - 0.7) / 0.3, 0, TAU, Color(1.0, 0.91, 0.72, (1.0 - b) / 0.3 * (1.0 - cool)), 0.05, 12)
	l.draw_set_transform(Vector2.ZERO)

func _pipe(l: Node2D, o: Happening, p: Dictionary, k: float, on: bool) -> void:
	if bits == null: return
	var n: int = p.cells.size()
	var rest: float = (p.at + Happening.LAST[Happening.PIPE] - o.t) / 60.0
	for m in n:
		var i: int = p.cells[m]
		var grow := clampf(k * 9.0 - m * 0.18, 0.0, 1.0)      # пол вспучило: труба выходит из него звено за звеном
		if grow <= 0.0: continue
		var torn := on and m % 3 == 1
		var at := v.at_cell(i) + (_jit(i + int(v.clock * 30.0)) * 0.035 * k if not on else Vector2.ZERO)
		var col := Color.WHITE.lerp(Color(1.5, 0.72, 0.5), k * 0.8) if not on else Color(1, 1, 1, clampf(rest * 1.6, 0, 1))
		l.draw_set_transform(at + Vector2(0.06, 0.08), PI / 2 if not o.flips else 0.0, Vector2.ONE * grow)
		l.draw_texture_rect_region(bits, Rect2(-0.5, -0.5, 1, 1), Rect2(320 if torn else 0, 0, 320, 320), Color(0, 0, 0, 0.45 * col.a))
		l.draw_set_transform(at, PI / 2 if not o.flips else 0.0, Vector2.ONE * grow * (1.0 + 0.06 * k * sin(v.clock * 24.0 + m) if not on else 1.0))
		l.draw_texture_rect_region(bits, Rect2(-0.505, -0.5, 1.01, 1), Rect2(320 if torn else 0, 0, 320, 320), col)

# ---------- ящики ----------
func boxed(i: int) -> bool:
	for r: Rect2i in v.sim.boxes: if r.has_point(Vector2i(i % v.sim.W, i / v.sim.W)): return true
	return false

func blocks(l: Node2D) -> void:
	for r: Rect2i in v.sim.boxes: _crate(l, Rect2(r).get_center(), r.size.y > r.size.x, 1.0, 0, Color.WHITE)
	l.draw_set_transform(Vector2.ZERO)

## Контейнер (what 0) или траверса крана (1).
func _crate(l: Node2D, at: Vector2, turn: bool, s: float, what: int, col: Color) -> void:
	if bits == null: return
	if what == 0 and s <= 1.0:
		l.draw_set_transform(at + Vector2(0.10, 0.14), PI / 2 if turn else 0.0)
		l.draw_rect(Rect2(-1.46, -0.96, 2.92, 1.92), Color(0, 0, 0, 0.5))
	l.draw_set_transform(at, PI / 2 if turn else 0.0, Vector2(s, s))
	l.draw_texture_rect_region(bits, Rect2(-1.5, -1, 3, 2), Rect2(0, 512 * what, 768, 512), col)

# ---------- поверх бойцов ----------
func over(l: Node2D) -> void:
	var s := v.sim
	var tall: Big = v.tall.big if v.tall else null
	if s.giant != null:
		if tall == null: _colossus(l, s.giant)          # стоячий рисуется вместе с бойцами: кто ниже на экране, тот ближе
	elif tall != null and s.coming() >= 0 and s.coming() < FALL: tall.fall(l, v.at_cell(s.HUB), (s.coming() - Engine.get_physics_interpolation_fraction()) / float(FALL))
	elif s.coming() >= 0 and s.coming() < FALL:      # падает
		var k := (s.coming() - Engine.get_physics_interpolation_fraction()) / float(FALL)
		var col := Color(1, 1, 1, 1.0 - k * 0.7)
		var at := v.at_cell(s.HUB)
		part(l, TRUNK, at, PI / 2, BIG * (1.0 + 1.5 * k), col)
		part(l, HEAD, at + Vector2(0, 0.36), PI / 2, BIG * (1.0 + 1.5 * k), col)
	var o := s.omen
	if o != null:
		var frac := Engine.get_physics_interpolation_fraction()
		for p: Dictionary in o.parts:
			if p.done: continue
			if o.kind == Happening.TRAIN and o.live(p): _train(l, o, p, frac)
			elif o.kind == Happening.CRANE and not o.live(p):
				var left := o.left(p) - frac
				if left < 34:
					var h := clampf(left / 34.0, 0, 1)
					h = h * h
					var c := Rect2(p.rect).get_center()
					_crate(l, c, o.flips, 1.0 + 0.95 * h, 0, Color(1, 1, 1, 1.0 - 0.75 * h))
					_crate(l, c, o.flips, 1.02 + 1.0 * h, 1, Color(1, 1, 1, 1.0 - 0.75 * h))
			elif o.kind == Happening.PIPE and o.live(p): _steam(l, o, p)
	for q: Dictionary in lifts:
		var k: float = q.t / 1.1
		_crate(l, q.p, q.turn, 1.02 + 1.2 * k * k, 1, Color(1, 1, 1, 1.0 - k))
	l.draw_set_transform(Vector2.ZERO)

func _steam(l: Node2D, o: Happening, p: Dictionary) -> void:
	var rest: float = (p.at + Happening.LAST[Happening.PIPE] - o.t) / 60.0
	var force := clampf(rest, 0.0, 1.0) * minf(1.0, 0.3 + (o.t - p.at) / 10.0)
	for m in p.cells.size():
		var at := v.at_cell(p.cells[m])
		for n in 6:
			var k := fposmod(v.clock * 2.4 + m * 0.31 + n / 6.0, 1.0)
			var side := 1.0 if n % 2 else -1.0
			var way := Vector2(0, side) if o.flips else Vector2(side, 0)
			var q := at + way * (0.05 + 0.62 * k) + way.orthogonal() * 0.28 * sin(m * 5.0 + n * 2.1)
			var a := force * (1.0 - k) * 0.95
			v.put(l, WeightView.SMOKE, q, m + n + v.clock, (0.42 + 0.85 * k), Color(0.09, 0.08, 0.09, a * 0.35))
			v.put(l, WeightView.SMOKE, q - way * 0.05, m + n + v.clock, (0.36 + 0.74 * k), Color(0.95, 0.92, 0.86, a))

## Поезд: паровоз и два вагона, обрезанные ровно по краю поля.
func _train(l: Node2D, o: Happening, p: Dictionary, frac: float) -> void:
	if bits == null: return
	var s := v.sim
	var long := float(s.H if o.flips else s.W)
	var run: float = (o.t + frac - p.at) * Happening.TRAIN_V / U      # сколько прошёл нос
	var r := Rect2(p.rect)
	var turn: float = (PI / 2 if o.flips else 0.0) + (PI if p.way < 0 else 0.0)
	var begin: Vector2 = r.position + (Vector2(1, long if p.way < 0 else 0.0) if o.flips else Vector2(long if p.way < 0 else 0.0, 1))
	for sh in 2:
		var head := run
		for car: Array in [[0, 5.0, 1280], [512, 4.0, 1024], [512, 4.0, 1024]]:
			var a := maxf(0.0, head - car[1])
			var b := minf(long, head)
			if b > a:
				var u0: float = (a - (head - car[1])) / car[1]
				var u1: float = (b - (head - car[1])) / car[1]
				l.draw_set_transform(begin + (Vector2(0.14, 0.2) if sh == 0 else Vector2.ZERO), turn)
				if sh == 0: l.draw_rect(Rect2(a, -0.86, b - a, 1.72), Color(0, 0, 0, 0.5))
				else: l.draw_texture_rect_region(bits, Rect2(a, -1, b - a, 2), Rect2(u0 * car[2], car[0], (u1 - u0) * car[2], 512))
			head -= car[1] + 0.2
	l.draw_set_transform(Vector2.ZERO)

# ---------- великан ----------
func _colossus(l: Node2D, g: Giant) -> void:
	var at := _g()
	var f := Vector2.from_angle(face)
	var k := 1.0 - g.t / float(g.all)
	var col := Color.WHITE.lerp(Color(1.9, 1.7, 1.5), flash * 0.7)
	var s := BIG * (1.0 - 0.05 * sin(bump * PI))
	var a := 1.0
	if g.state == Giant.DOWN:                       # оседает, темнеет и гаснет
		at += Vector2(sin(v.clock * 61.0), cos(v.clock * 53.0)) * 0.05 * (1.0 - k)
		s *= 1.0 - 0.10 * k
		a = clampf((1.0 - k) * 3.0, 0, 1)
		col = Color.WHITE.lerp(Color(0.28, 0.24, 0.24), minf(1.0, k * 1.5))
	elif g.state == Giant.LEAVE:
		s *= 1.0 - 0.18 * k
		a = 1.0 - k * k
		col = Color.WHITE.lerp(Color(0.3, 0.3, 0.32), minf(1.0, k * 2.0))
	col.a = a
	l.draw_set_transform(Vector2.ZERO)
	for q: Array in [[Vector2.ZERO, 1.15], [Vector2(-0.05, 1.05), 0.78], [Vector2(-0.05, -1.05), 0.78]]:
		WeightView.disc(l, v.atlas, at + Vector2(0.26, 0.36) + (q[0] as Vector2).rotated(face) * s, q[1] * s, Color(0, 0, 0, 0.42 * a))
	var walking := g.state == Giant.WALK
	var ph := sin(stride * 3.0)
	for n: float in [-1.0, 1.0]:                     # ноги
		var up := 0.0
		if g.state == Giant.STOMP and n > 0: up = sin(minf(k * 1.15, 1.0) * PI * 0.5) * 0.30 if k < 0.88 else 0.30 * (1.0 - k) / 0.12
		part(l, FOOT, at + Vector2(0.24 * (ph * n if walking else 0.35) + 0.25 + up * 1.2, 0.52 * n).rotated(face) * s, face, s * (0.92 + up), col)
	var ready_ := g.state == Giant.FIST
	var hold := g.fly < 0 and home.is_empty() and g.alive()
	if g.state != Giant.DOWN or k < 0.5:
		_arm(l, at, -1.0, face + 0.18 - 0.16 * (ph if walking else 0.0), s, col, 0.0)
		if not ready_ and punch.is_empty(): _arm(l, at, 1.0, face - 0.18 - 0.16 * (ph if walking else 0.0), s, col, 0.0)
	var hand := at + Vector2(0.0, -1.09).rotated(face) * s + Vector2.from_angle(face + 0.18) * 1.15 * s
	if hold:                                         # ядро в левой руке; на замахе раскручивает его над головой
		var b := hand + f * 0.62
		if g.state == Giant.BALL:
			var spin := g.ang * TAU / Weight.N - (1.0 - k) * (1.0 - k) * TAU * 1.6
			b = at + Vector2.from_angle(spin) * lerpf(1.5, 1.9, k)
			v._rope(l, hand, b, Color("8d8479"), Weight.BACK, 2)
			shot(l, b, spin, 0.56 * (1.0 + 0.18 * sin(k * PI)), Color.WHITE.lerp(Color(1.7, 0.85, 0.5), k))
		else: shot(l, b, face, 0.52, col)
	part(l, TORN if g.rage else TRUNK, at, face + (0.045 * ph if walking else 0.0), s, Color(col.r * 0.86, col.g * 0.84, col.b * 0.82, a))
	l.draw_set_transform(Vector2.ZERO)
	WeightView.disc(l, v.atlas, at + Vector2(0.40, 0).rotated(face) * s + Vector2(0.08, 0.11), 0.47 * s, Color(0, 0, 0, 0.5 * a))
	part(l, HEAD, at + Vector2(0.40, 0).rotated(face) * s, face + look, s, col)
	if ready_ and (punch.is_empty() or punch.t > 0.34): _arm(l, at, 1.0, face + (0.75 * minf(1.0, k * 1.6) if k < 0.9 else 0.75 * (1.0 - k) / 0.1), s * (1.0 + 0.20 * minf(1.0, k * 1.6)), col.lerp(Color(1.7, 0.95, 0.65), k * 0.7), 0.0)
	elif not punch.is_empty():                       # поршень выстрелил: штоки тянутся от плеча до кулака
		var t: float = punch.t
		var part_ := minf(1.0, t / 0.05) if t < 0.26 else 1.0 - (t - 0.26) / 0.36
		var root_ := at + Vector2(0.0, 1.09).rotated(face) * s
		var to: Vector2 = punch.to - root_
		_arm(l, at, 1.0, lerp_angle(face - 0.18, to.angle(), clampf(part_ * 3.0, 0, 1)), s, col, maxf(0.0, to.length() - 1.1 * s) * part_)
	if g.fly >= 0 or not home.is_empty():
		var b: Vector2
		var way := Vector2.from_angle(g.ang * TAU / Weight.N)
		if g.fly >= 0: b = at + way * minf(g.far / U, (g.fly + Giant.LANE_V * Engine.get_physics_interpolation_fraction()) / U)
		else: b = (home.from as Vector2).lerp(hand, smoothstep(0.0, 1.0, home.t / 0.5))
		v._rope(l, hand, b, Color("8d8479"), Weight.BACK, 2)
		WeightView.disc(l, v.atlas, b + Vector2(0.16, 0.22), 0.55, Color(0, 0, 0, 0.45))
		shot(l, b, way.angle() + PI, 0.58, Color(1.7, 1.0, 0.7) if g.fly >= 0 else Color.WHITE)
	if g.alive():                                    # топка светится; когда он стоит открытый, на неё показывают стрелки
		var back := at - f * 0.52 * s
		v.put(l, WeightView.GLOW, back, 0, 1.5 + 0.15 * v.pulse(5.0), Color(1.0, 0.42, 0.10, 0.30))
		if g.state == Giant.REST and not v.clean:
			for n: float in [-0.75, 0.0, 0.75]:
				var w := face + PI + n
				v.put(l, WeightView.CHEVRON, back + Vector2.from_angle(w) * (1.15 + 0.12 * v.pulse(9.0)), w + PI, 0.62, INK)
				v.put(l, WeightView.CHEVRON, back + Vector2.from_angle(w) * (1.15 + 0.12 * v.pulse(9.0)), w + PI, 0.50, BONE)
	l.draw_set_transform(Vector2.ZERO)

## Рука от плеча: n - сторона, out - насколько выдвинут поршень.
func _arm(l: Node2D, at: Vector2, n: float, turn: float, s: float, col: Color, out: float) -> void:
	var from := at + Vector2(0.0, 1.09 * n).rotated(face) * s
	var way := Vector2.from_angle(turn)
	if out > 0.02:
		l.draw_set_transform(Vector2.ZERO)
		for q: Array in [[0.46, INK], [0.36, Color("8d8479")], [0.16, INK], [0.09, Color("e8dcc4")]]:
			l.draw_line(from, from + way * (out + 0.5), Color(q[1], col.a), q[0])
	part(l, ARM, from + way * (0.675 * s + out), turn, s, col)

# ---------- поверх бортов ----------
## Ворота, откуда выезжает поезд, и фонарь паровоза за секунду до него.
func gates(l: Node2D) -> void:
	var o := v.sim.omen
	if o == null or o.kind != Happening.TRAIN: return
	var s := v.sim
	var long := float(s.H if o.flips else s.W)
	for p: Dictionary in o.parts:
		if p.done: continue
		var r := Rect2(p.rect)
		var k := clampf(1.0 - o.left(p) / float(Happening.WARN), 0.0, 1.0)
		var open := clampf(k * 5.0, 0.0, 1.0)
		for end in 2:
			var at := r.position + (Vector2(1, long * end) if o.flips else Vector2(long * end, 1))
			var out := (Vector2(0, 1) if o.flips else Vector2(1, 0)) * (1.0 if end else -1.0)
			l.draw_set_transform(at + out * 0.36, out.angle())
			l.draw_rect(Rect2(-0.40, -1.05 * open, 0.80, 2.1 * open).grow(0.07), Color("cdbf98"))
			l.draw_rect(Rect2(-0.40, -1.05 * open, 0.80, 2.1 * open), Color("0b090a"))
			if (end == 0) == (p.way > 0) and not o.live(p) and k > 0.55:      # фонарь
				var b := (k - 0.55) / 0.45
				l.draw_set_transform(at, (-out).angle())
				l.draw_colored_polygon(PackedVector2Array([Vector2(-0.3, -0.18), Vector2(5.5 * b, -1.0), Vector2(5.5 * b, 1.0), Vector2(-0.3, 0.18)]), Color(1.0, 0.93, 0.72, 0.16 * b))
				WeightView.disc(l, v.atlas, Vector2(-0.3, 0), 0.26 + 0.14 * b, Color(1.0, 0.95, 0.8, b))
	l.draw_set_transform(Vector2.ZERO)
