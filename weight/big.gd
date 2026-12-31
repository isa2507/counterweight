class_name Big
extends RefCounted
## Железный великан в полный рост. Правила те же, меняется только вид: ноги, туловище, шлем и кулаки сняты с шестнадцати сторон,
## штоки поршней и цепь рисуются от плеча до кулака. Съёмка: art/weight/tall/colos.py, печать и лист: gprint.py.

const CELL := 50.0 / 0.42        # точек листа в клетке поля
const UNIT := 0.42               # единица модели в клетках: вдоль пола
const TALL := 0.2425             # и по высоте: столько клеток вверх по экрану
enum { STAND, LEFT, RIGHT, STOMP, TRUNK, TORN, HEAD, FIST, SHADE }
const SHOULDER := Vector3(2.55, 0.15, 6.7)      # вбок, вперёд, вверх
const REST := Vector3(2.9, 1.2, 4.2)
const DOOR := Vector3(0.0, -1.9, 6.15)          # топка на спине

var t: Tall
var v: WeightView
var e: Epic
var men: Texture2D
var map: PackedInt32Array
var side := 4

func _init(own: Tall) -> void:
	t = own
	v = own.v
	e = own.v.epic
	men = WeightView.sheet("rich/tall_big")
	map = Tall._read("big", TallMap.BIG)

func part(l: Node2D, k: int, d: int, at: Vector2, col: Color, s := 1.0) -> void:
	var i := (k * 16 + d) * 6
	var f := s / CELL
	var g := f * 50.0 / 16.0 if k == SHADE else f   # тень хранится мельче
	l.draw_texture_rect_region(men, Rect2(at.x + map[i + 4] * f, at.y + map[i + 5] * f, map[i + 2] * g, map[i + 3] * g), Rect2(map[i], map[i + 1], map[i + 2], map[i + 3]), col)

## Точка его тела на экране. Место на полу под ней - то же без последнего слагаемого.
func at_(q: Vector3) -> Vector2: return e._g() + Vector2(q.y, q.x).rotated(e.face) * UNIT - Vector2(0, q.z * TALL)

func chimney(n: float) -> Vector2: return at_(Vector3(1.02 * n, -0.95, 9.6))

## Два штока от плеча до наручи кулака.
func rods(l: Node2D, a: Vector2, b: Vector2, col: Color) -> void:
	if a.distance_to(b) < 0.25: return
	var n := (b - a).normalized().orthogonal()
	for q: Array in [[0.50, Color("161415")], [0.42, Color("ece4d4")], [0.30, Color("161415")]]: l.draw_line(a, b, Color(q[1], col.a), q[0])
	for m: float in [-0.12, 0.12]:
		l.draw_line(a + n * m, b + n * m, Color(Color("8d8479"), col.a), 0.13)
		l.draw_line(a + n * (m - 0.03), b + n * (m - 0.03), Color(Color("f2e8d2"), col.a), 0.045)
	var far := a.distance_to(b)
	for q in range(1, int(far / 0.62) + 1):           # муфты: шток не гладкая полоса
		var c := a.lerp(b, q * 0.62 / far)
		var w := (b - a).normalized() * 0.055
		l.draw_line(c - n * 0.30, c + n * 0.30, Color(Color("161415"), col.a), 0.17)
		l.draw_line(c - n * 0.27 - w * 0.4, c + n * 0.27 - w * 0.4, Color(Color("d9cfba"), col.a), 0.075)

## Кулак: туловище модели смотрит вперёд, сам кулак - куда бьёт.
func fist(l: Node2D, at: Vector2, rot: float, col: Color, s := 1.0) -> void: part(l, FIST, Tall.compass(rot), at, col, s)

func shadow(l: Node2D, g: Giant) -> void:
	var a := 1.0
	if not g.alive(): a = clampf(g.t / float(g.all) * 2.0, 0, 1)
	l.draw_set_transform(Vector2.ZERO)
	part(l, SHADE, _turn(), e._g(), Color(1, 1, 1, 0.62 * a))

func _turn() -> int:
	var x := fposmod(e.face, TAU) / TAU * 16.0
	if absf(wrapf(x - side, -8.0, 8.0)) > 0.62: side = posmod(roundi(x), 16)
	return side

func paint(l: Node2D, g: Giant) -> void:
	var at := e._g()
	var d := _turn()
	var k := 1.0 - g.t / float(g.all)
	var col := Color.WHITE.lerp(Color(1.9, 1.7, 1.5), e.flash * 0.7)
	var low := 0.10 * sin(e.bump * PI)               # присел от удара
	if g.state == Giant.DOWN:                        # колени подломились, темнеет и гаснет
		at += Vector2(sin(v.clock * 61.0), cos(v.clock * 53.0)) * 0.04 * (1.0 - k)
		low = 0.75 * minf(1.0, k * 2.2) * minf(1.0, k * 2.2)
		col = Color.WHITE.lerp(Color(0.30, 0.26, 0.26), minf(1.0, k * 1.5))
		col.a = clampf((1.0 - k) * 3.0, 0, 1)
	elif g.state == Giant.LEAVE:
		col = Color.WHITE.lerp(Color(0.3, 0.3, 0.32), minf(1.0, k * 2.0))
		col.a = 1.0 - k * k
	var move := at - e._g()
	var walking := g.state == Giant.WALK
	var ph := sin(e.stride * 3.0)
	var step := STAND
	if walking: step = LEFT if ph > 0.35 else (RIGHT if ph < -0.35 else STAND)
	elif g.state == Giant.STOMP and k < 0.88 and k > 0.12: step = STOMP
	if walking: low += 0.07 * absf(ph)
	elif g.state == Giant.REST: low += 0.10 + 0.03 * v.pulse(4.0)
	l.draw_set_transform(Vector2.ZERO)
	if g.state != Giant.DOWN or k < 0.6: part(l, step, d, at, col)
	var down := Vector2(0, low)
	var back := sin(e.face) < -0.12                   # стоит к нам спиной: руки за туловищем
	var right := REST + Vector3(0, -0.55 * ph if walking else 0.0, 0)
	var left := REST + Vector3(0, 0.55 * ph if walking else 0.0, 0)
	left.x = -left.x
	var turn := e.face
	var hot := col
	var far := Vector2.INF                            # кулак улетел на поршне
	if g.state == Giant.FIST:                         # заносит над плечом
		var q := minf(1.0, k * 1.7)
		if k > 0.9: q = 1.0 - (k - 0.9) / 0.1
		right = REST.lerp(Vector3(2.9, -0.6, 9.4), q)
		hot = col.lerp(Color(1.7, 0.95, 0.65), k * 0.7)
	elif g.state == Giant.BALL: left = Vector3(-2.7, 0.5, lerpf(4.2, 9.2, minf(1.0, k * 3.0)))
	elif g.state == Giant.STOMP:
		right = Vector3(3.2, 0.4, 5.6)
		left = Vector3(-3.2, 0.4, 5.6)
	elif g.state == Giant.REST:
		right = Vector3(2.7, 1.5, 3.3)
		left = Vector3(-2.7, 1.5, 3.3)
	if not e.punch.is_empty():                        # вылет быстрый, назад медленнее
		var p: float = minf(1.0, e.punch.t / 0.05) if e.punch.t < 0.26 else 1.0 - (e.punch.t - 0.26) / 0.36
		far = (at_(right) + move + down).lerp((e.punch.to as Vector2) - Vector2(0, 0.15), clampf(p, 0, 1))
		turn = ((e.punch.to as Vector2) - at).angle()
	var hr := far if far.is_finite() else at_(right) + move + down
	var hl := at_(left) + move + down
	var sr := at_(SHOULDER) + move + down
	var sl := at_(Vector3(-SHOULDER.x, SHOULDER.y, SHOULDER.z)) + move + down
	var gone := g.state == Giant.DOWN and k > 0.45
	var ball := _ball(g, k, left)                     # ядро: место на полу и высота
	var under := ball.y < at.y
	if ball.is_finite() and under: _shot(l, g, hl, ball, k, col)
	if back and not gone: _hands(l, hl, hr, sl, sr, turn, col, hot, far.is_finite() and hr.y > at.y - 1.0)
	part(l, TORN if g.rage else TRUNK, d, at + down, col)
	part(l, HEAD, d, at + down + Vector2(0, low * 0.3), col)
	if g.alive() and sin(e.face) < -0.3:              # топка светится, когда видна
		v.put(l, WeightView.GLOW, at_(DOOR) + down, 0, 0.62 + 0.10 * v.pulse(5.0), Color(1.0, 0.42, 0.10, 0.45))
		l.draw_set_transform(Vector2.ZERO)
	if not back and not gone: _hands(l, hl, hr, sl, sr, turn, col, hot, true)
	elif back and far.is_finite() and hr.y > at.y - 1.0:
		rods(l, sr, hr, col)
		fist(l, hr, turn, hot)
	if ball.is_finite() and not under: _shot(l, g, hl, ball, k, col)
	_seen(l, at)
	l.draw_set_transform(Vector2.ZERO)

func _hands(l: Node2D, hl: Vector2, hr: Vector2, sl: Vector2, sr: Vector2, turn: float, col: Color, hot: Color, skip: bool) -> void:
	var back := sin(e.face) < -0.12
	var one := func() -> void:
		rods(l, sl, hl, col)
		fist(l, hl, e.face, col)
	var two := func() -> void:
		if back and skip: return                       # этот рисуется потом, поверх туловища
		rods(l, sr, hr, col)
		fist(l, hr, turn, hot)
	if hl.y < hr.y:
		one.call()
		two.call()
	else:
		two.call()
		one.call()

func _ball(g: Giant, k: float, left: Vector3) -> Vector3:
	if not g.alive(): return Vector3.INF
	var at := e._g()
	var way := Vector2.from_angle(g.ang * TAU / Weight.N)
	if g.fly >= 0:
		var b := at + way * minf(g.far / Epic.U, (g.fly + Giant.LANE_V * Engine.get_physics_interpolation_fraction()) / Epic.U)
		return Vector3(b.x, b.y, 0.45)
	var near := at + Vector2(left.y + 1.7, left.x).rotated(e.face) * UNIT
	if not e.home.is_empty():
		var b := (e.home.from as Vector2).lerp(near, smoothstep(0.0, 1.0, e.home.t / 0.5))
		return Vector3(b.x, b.y, 0.40)
	if g.state == Giant.BALL:                         # раскручивает над головой
		var b := at + Vector2.from_angle(g.ang * TAU / Weight.N - (1.0 - k) * (1.0 - k) * TAU * 1.6) * lerpf(1.3, 1.9, k)
		return Vector3(b.x, b.y, lerpf(0.4, 2.0, minf(1.0, k * 3.0)))
	return Vector3(near.x, near.y, 0.40)

func _shot(l: Node2D, g: Giant, hand: Vector2, b: Vector3, k: float, col: Color) -> void:
	var at := Vector2(b.x, b.y - b.z)
	v.put(l, WeightView.SHADOW, Vector2(b.x + 0.10 + 0.3 * b.z, b.y + 0.06), 0, 1.15, Color(1, 1, 1, 0.75))
	if hand.distance_to(at) > 1.0: t.rope(l, Vector3(hand.x, hand.y, 0.0), Vector3(at.x, at.y, 0.0), Color("8d8479"), true, 2)
	var c := col
	if g.fly >= 0: c = Color(1.7, 1.0, 0.7)
	elif g.state == Giant.BALL: c = Color.WHITE.lerp(Color(1.7, 0.85, 0.5), k)
	e.shot(l, at, (at - hand).angle(), 0.56, c)
	l.draw_set_transform(Vector2.ZERO)

## Боец у него за спиной не пропадает: виден цветным контуром.
func _seen(l: Node2D, at: Vector2) -> void:
	for p in v.sim.players:
		if not p.alive or p.fall > 0: continue
		var q := v.pos(p.id)
		if q.y < at.y and q.y > at.y - 2.9 and absf(q.x - at.x) < 1.7: t.plain(l, p.id, q, t.facing(p), 1.0, Color(WeightView.TEAM[p.id].lightened(0.25), 0.55 * v.safe_alpha(p)))

## Падает сверху: сначала тень, потом он сам.
func fall(l: Node2D, at: Vector2, k: float) -> void:
	l.draw_set_transform(Vector2.ZERO)
	WeightView.disc(l, v.atlas, at, lerpf(1.35, 0.5, k), Color(0.086, 0.078, 0.082, 0.65 * (1.0 - k * 0.6)))
	var q := at - Vector2(0, 13.0 * k)
	for n: int in [STAND, TRUNK, HEAD]: part(l, n, 4, q, Color.WHITE)
	for n: float in [-1.0, 1.0]: fist(l, q + Vector2(REST.x * n * UNIT, REST.y * UNIT - (REST.z + 2.0) * TALL), PI / 2, Color.WHITE)

## Открыт со спины: на полу дуга за ним показывает, откуда бить.
func floor_(l: Node2D, g: Giant) -> void:
	if not g.alive() or v.clean: return
	var at := e._g()
	var half := Giant.BACK * TAU / Weight.N
	var on := 1.0 if g.state == Giant.REST else 0.45
	l.draw_set_transform(Vector2.ZERO)
	WeightView.arc(l, at, 1.55, e.face + PI - half, e.face + PI + half, Color("161415", 0.6 * on), 0.19, 24)
	WeightView.arc(l, at, 1.55, e.face + PI - half, e.face + PI + half, Color(WeightView.BONE, on), 0.085, 24)
	if g.state == Giant.REST:
		for n: float in [-0.75, 0.0, 0.75]:
			var w := e.face + PI + n
			for q: Array in [[0.62, Color("161415")], [0.50, WeightView.BONE]]: v.put(l, WeightView.CHEVRON, at + Vector2.from_angle(w) * (1.95 + 0.12 * v.pulse(9.0)), w + PI, q[0], q[1])
	l.draw_set_transform(Vector2.ZERO)
