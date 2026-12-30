class_name WeightHall
extends Control
## Сцена меню: весы. Слева на цепях площадка с твоим бойцом, справа на другом конце той же цепи висит то, что выбрано:
## арена лиги с кубком, плита дуэли с соперником, чучело для разминки. Чем ближе новый ранг, тем выше боец и ниже арена.
## Слов здесь нет, их пишет WeightMenu поверх. Размеры - в точках холста 1280x720, рисунки печатает art/weight/menu.

const HERO := Vector2(220, 588)          # середина верха площадки
const SLAB := Vector2(760, 303)          # середина верха плиты
const WHEEL := Vector2(453.3, 50)
const TURN := 53.3                       # по какому радиусу цепь огибает колесо
const LUG := Vector2(181.3, -25)         # ухо площадки от её середины
const EAR := Vector2(256, -18)           # ухо плиты
const FAR := -540.0                      # плита поднята за край экрана
const LINK := Vector2(59.5, 48.2)        # один повтор цепи: ширина рисунка и длина
const HALF := 0.5                        # вещи напечатаны вдвое крупнее холста
const TONES := [Color.WHITE, Color(1.04, 0.86, 0.76), Color(1.07, 1.0, 0.75), Color(1.14, 1.14, 1.17), Color(1.2, 1.04, 0.68)]

static var art := {}                     # рисунки одни на всю игру: меню открывают много раз

var ladder: WeightLadder
var wear := {}                           # примерка: что показать вместо надетого
var bare := false                        # пауза: сцены нет, остаётся только гирька-указатель
var calm := false
var lift := 0.5                          # 0 боец внизу, 1 наверху
var want := {}                           # что должно висеть: {"slab": номер, "top": "cup"|"rival"|"dummy", "n": номер, "metal": ..}
var shown := {}
var named := false                       # имя игры вверху: только на главном экране
var near := 0.0                          # навели на кубок или соперника: чуть ближе
var flare := 0.0                         # глаза разгораются, когда выбран бой
var gone := 0.0                          # 0..1: площадка уходит вниз, в бой
var mark := Vector2.ZERO                 # куда встать гирьке
var marked := false
var bell: Callable

var t := 0.0
var low := 0.0
var low_v := 0.0
var hoist := FAR
var hoist_v := 0.0
var tilt := 0.0
var tilt_v := 0.0
var lean := 0.0                          # качание плиты
var lean_v := 0.0
var ball := Vector2.ZERO                 # гирька сейчас
var ball_v := Vector2.ZERO
var glow := 0.0
var roll := 0.0                          # сколько цепи прошло через колесо
var crane := 0.0                         # 1: справа ничего не висит, колесо убрано вверх
var eyes: Array = []                     # где светятся прорези: [место, шлем, сила]
var fire := Control.new()                # огонь рисуется сложением
var haze: GradientTexture2D
var soft: GradientTexture2D

static func _pic(name: String) -> Texture2D:
	if not art.has(name): art[name] = WeightView.picture("menu/" + name)
	return art[name]

static func _spot(inner: Color, outer: Color) -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.gradient.colors = PackedColorArray([inner, inner.lerp(outer, 0.62), outer])
	return g

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = TEXTURE_REPEAT_ENABLED
	fire.mouse_filter = MOUSE_FILTER_IGNORE
	fire.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = add
	fire.draw.connect(_fire)
	add_child(fire)
	haze = _spot(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	soft = _spot(Color(0, 0, 0, 1), Color(0, 0, 0, 0))

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fire.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for n: String in ["back", "disc", "plate", "body_steel", "body_kit", "busts", "eyes", "balls", "wheel", "chain", "heads", "cups", "duels", "dummy"]: _pic(n)
	for n in 8: _pic("slab_%d" % n)            # всё сразу при запуске: потом меню ни разу не запнётся

func origin() -> Vector2: return Vector2((size.x - 1280.0) / 2.0, (size.y - 720.0) / 2.0)

## Площадка приезжает снизу, плита спускается сверху: вход в игру и возвращение из боя.
func arrive() -> void:
	gone = 0.0
	if calm: return
	low = 430.0
	low_v = -300.0
	hoist = FAR
	hoist_v = 0.0

func kick(a: float) -> void:
	if not calm: tilt_v += a

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	dt = minf(dt, 0.05)
	t += dt
	if calm:
		low = (0.5 - lift) * 44.0
		tilt = 0.0
		lean = 0.0
		if want != shown: shown = want.duplicate()
		hoist = FAR if shown.is_empty() else 0.0
		crane = float(want.is_empty())
		ball = mark
		glow = flare
	else:
		var goal := 0.0 if want == shown and not shown.is_empty() else FAR
		var was := hoist
		hoist_v += ((goal - hoist) * (74.0 if goal == 0.0 else 58.0) - hoist_v * (12.5 if goal == 0.0 else 11.0)) * dt
		hoist = maxf(hoist + hoist_v * dt, FAR - 30.0)
		if want != shown and (hoist < -430.0 or shown.is_empty()):
			shown = want.duplicate()
			hoist = FAR
			hoist_v = 0.0
		elif goal == 0.0 and was < -14.0 and hoist >= -14.0 and hoist_v > 90.0:      # цепь выбрала слабину
			lean_v += randf_range(-0.10, 0.10)
			if bell.is_valid(): bell.call("clank", -25.0, 0.62)
		var aim := (0.5 - lift) * 44.0 + clampf(-hoist_v * 0.028, -20.0, 30.0)
		low_v += ((aim - low) * 62.0 - low_v * 11.5) * dt
		low += low_v * dt
		tilt_v += (-tilt * 7.5 - tilt_v * 0.85 + sin(t * 0.83) * 0.010 + sin(t * 2.1 + 1.0) * 0.006) * dt
		tilt += tilt_v * dt
		lean_v += (-lean * 9.0 - lean_v * 0.95 + sin(t * 0.71 + 2.0) * 0.012) * dt
		lean += lean_v * dt
		roll += (hoist - was) / TURN
		ball_v += ((mark - ball) * Vector2(190.0, 230.0) - ball_v * Vector2(12.0, 21.0)) * dt
		ball += ball_v * dt
		glow = move_toward(glow, flare, dt * 5.0)
		crane = lerpf(crane, float(want.is_empty()), 1.0 - exp(-dt * 9.0))
	queue_redraw()
	fire.queue_redraw()

# ---------- рисование ----------
## Цепь вдоль ломаной. Звенья сцеплены с её началом: поехала вещь, поехали и звенья.
func _chain(path: PackedVector2Array, z: float, tint: Color) -> void:
	var n := path.size()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var run := 0.0
	for i in n:
		var d: Vector2 = (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-d.y, d.x) * LINK.x * 0.5 * z
		if i > 0: run += path[i].distance_to(path[i - 1])
		pts.append(path[i] - side)
		pts.append(path[i] + side)
		uvs.append(Vector2(0, -run / (LINK.y * z)))
		uvs.append(Vector2(1, -run / (LINK.y * z)))
		cols.append(tint)
		cols.append(tint)
		if i > 0: idx.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), _pic("chain").get_rid())

func _over_wheel(from: Vector2, hub: Vector2, left: bool, tint: Color) -> void:
	var path := PackedVector2Array([from, Vector2(hub.x + (-TURN if left else TURN), hub.y)])
	for k in range(1, 8):
		var a := (PI + k * PI / 14.0) if left else -k * PI / 14.0
		path.append(hub + Vector2.from_angle(a) * TURN)
	_chain(path, 1.0, tint)

func _shadow(at: Vector2, r: Vector2, a: float) -> void:
	draw_texture_rect(soft, Rect2(at - r, r * 2.0), false, Color(1, 1, 1, a))

## Боец в полный рост: at - где стоит, z - крупность.
func _fighter(at: Vector2, z: float, helm: int, core: int, metal: int, breath: float, light: Color, power: float) -> void:
	var tone: Color = TONES[clampi(metal, 0, TONES.size() - 1)] * light
	tone.a = light.a
	_shadow(at + Vector2(-2, 2) * z, Vector2(150, 34) * z, 0.72 * light.a)
	_shadow(at + Vector2(110, 26) * z, Vector2(58, 21) * z, 0.8 * light.a)
	var box := Rect2(at.x - 153.35 * z, at.y - 336.7 * z, 306.7 * z, 373.4 * z)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var rows := [0.0, 0.16, 0.22, 0.28, 0.35, 0.43, 1.0]      # выше пояса тело поднимается вместе с дыханием
	for i in rows.size():
		var v: float = rows[i]
		var up := breath * z * (1.0 - smoothstep(0.16, 0.43, v))
		for u in 2:
			pts.append(Vector2(box.position.x + box.size.x * u, box.position.y + box.size.y * v - up))
			uvs.append(Vector2(u, v))
		if i > 0: idx.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2])
	for part in 2:
		var cols := PackedColorArray()
		cols.resize(pts.size())
		cols.fill(tone if part == 0 else light)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), _pic("body_steel" if part == 0 else "body_kit").get_rid())
	var side := 218.1 * z
	var head := Rect2(at.x - side / 2.0, at.y - 281.8 * z - side - breath * z, side, side)
	draw_texture_rect_region(_pic("busts"), head, Rect2((helm % 3) * 512 + 1, (helm / 3) * 512 + 1, 510, 510), tone)
	eyes.append([head, helm, power * light.a])
	var r := 116.6 * z
	draw_texture_rect_region(_pic("balls"), Rect2(at.x + 108.7 * z - r / 2.0, at.y - 4.0 * z - r / 2.0, r, r), Rect2(core * 233 + 1, 1, 231, 231), light)

func _draw() -> void:
	eyes.clear()
	if not visible: return
	if bare:
		_bob()
		return
	var o := origin()
	draw_rect(Rect2(Vector2.ZERO, size), Color("0f0d0d"))
	var back := _pic("back")
	var far := maxf(size.x / 1720.0, size.y / 720.0)
	draw_texture_rect(back, Rect2(size.x / 2.0 - 860.0 * far, size.y - 720.0 * far - 0.0, 1720.0 * far, 720.0 * far), false)
	var drop := gone * gone * 620.0
	var foot := o + HERO + Vector2(0, low + drop)
	var lit := Color.WHITE
	# оттиск за спиной стоит на месте, движется только железо
	draw_texture_rect(_pic("disc"), Rect2(o + Vector2(220, 312) - Vector2.ONE * 184, Vector2.ONE * 368), false, Color(1, 1, 1, 1.0 - gone))
	if named: draw_texture_rect(_pic("../wordmark"), Rect2(o + Vector2(87, 40), Vector2(267, 37.9)), false, Color(1, 1, 1, 1.0 - gone))
	var hub := Vector2(o.x + WHEEL.x, WHEEL.y - 130.0 * crane)
	var hang := o + SLAB + Vector2(0, hoist - low * 0.9 - drop)
	var deep: float = shown.get("deep", 0.0)
	hang.y += deep
	# цепи
	var l := foot + Vector2(-LUG.x, LUG.y).rotated(tilt)
	var r := foot + LUG.rotated(tilt)
	_chain(PackedVector2Array([l, Vector2(foot.x - LUG.x, -4)]), 1.0, lit)
	_over_wheel(r, hub, true, lit)
	if not shown.is_empty() and hang.y > -170.0:
		_over_wheel(hang + Vector2(-EAR.x, EAR.y).rotated(lean), hub, false, lit)
		_chain(PackedVector2Array([hang + EAR.rotated(lean), Vector2(hang.x + EAR.x, -4)]), 1.0, lit)
	# колесо: десять рисунков на пятую часть оборота
	var step := posmod(int(floor((roll - low / TURN) / (TAU / 50.0))), 10)
	draw_texture_rect_region(_pic("wheel"), Rect2(hub - Vector2.ONE * 63.25, Vector2.ONE * 126.5), Rect2(step % 5 * 253, step / 5 * 253, 253, 253), lit)
	if not shown.is_empty() and hang.y > -170.0: _stage(hang)
	# взятый щит лиги дуэлей висит на своей цепи
	if ladder != null and ladder.duels.taken > 0:
		draw_set_transform(foot, tilt)
		_shadow(Vector2(LUG.x + 3, LUG.y - 196), Vector2(46, 54), 0.6)
		draw_texture_rect_region(_pic("duels"), Rect2(LUG.x - 55, LUG.y - 262, 110, 110), Rect2((ladder.duels.taken - 1) * 384 + 1, 1, 382, 382), lit)
	# площадка и боец
	draw_set_transform(foot, tilt)
	draw_texture_rect(_pic("plate"), Rect2(-216, -119.5 + 25.2, 432, 239), false)
	var breath := 0.0 if calm else sin(t * 1.75) * 1.7
	var h: int = wear.get("helm", ladder.helm if ladder else 0)
	var c: int = wear.get("core", ladder.core if ladder else 0)
	var m: int = wear.get("metal", ladder.metal if ladder else 0)
	_fighter(Vector2(0, 12), 1.0, h, c, m, breath, lit, 0.55 + glow * 0.45)
	draw_set_transform(Vector2.ZERO)
	_bob()
	if gone > 0.6: draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.03, (gone - 0.6) / 0.4))

## Плита и то, что на ней стоит.
func _stage(at: Vector2) -> void:
	draw_set_transform(at, lean)
	draw_texture_rect(_pic("slab_%d" % shown.slab), Rect2(-285.75, -166.25 + 21.0, 571.5, 332.5), false)
	var n: int = shown.get("n", 0)
	var big := 1.0 + 0.05 * near
	match shown.get("top", ""):
		"cup":
			_shadow(Vector2(0, 10), Vector2(74, 22), 0.75)
			var z := 156.0 * big
			draw_texture_rect_region(_pic("cups"), Rect2(-z / 2.0, 22.0 - z, z, z), Rect2(n * 384 + 1, 1, 382, 382))
		"rival":
			_fighter(Vector2(0, 12), 0.465 * big, n, shown.get("core", 0), shown.get("metal", 0), 0.0 if calm else sin(t * 1.6 + 2.0) * 1.7, Color.WHITE, 0.8)
		"dummy":
			_shadow(Vector2(0, 2), Vector2(60, 18), 0.7)
			draw_texture_rect(_pic("dummy"), Rect2(-96.0, -199.0, 192.5, 266.0), false)
	draw_set_transform(Vector2.ZERO)

## Гирька на тонкой цепи показывает, что выбрано.
func _bob() -> void:
	if not marked: return
	var top := Vector2(mark.x, -4)
	_chain(PackedVector2Array([ball - Vector2(0, 10), top]), 0.30, Color(0.92, 0.90, 0.90))
	var z := 38.0
	draw_texture_rect_region(_pic("balls"), Rect2(ball - Vector2(z / 2.0, z * 0.56), Vector2(z, z)), Rect2(1, 1, 231, 231))

func _fire() -> void:
	if bare or not visible: return
	var o := origin()
	var beat := 1.0 if calm else 0.94 + 0.06 * sin(t * 2.3) * sin(t * 1.1 + 0.7)
	fire.draw_texture_rect(haze, Rect2(o.x + 130.0, size.y - 170.0, 900.0, 420.0), false, Color(0.42, 0.13, 0.03, 0.34 * beat))
	fire.draw_texture_rect(haze, Rect2(o.x + 640.0, size.y - 90.0, 700.0, 260.0), false, Color(0.40, 0.11, 0.02, 0.22 * beat))
	for e: Array in eyes:
		var a: float = e[2] * (1.0 if calm else 0.82 + 0.18 * sin(t * 2.0 + e[1]))
		fire.draw_set_transform(Vector2.ZERO)
		if e[0].size.x > 200.0: fire.draw_set_transform(o + HERO + Vector2(0, low + gone * gone * 620.0), tilt)
		else: fire.draw_set_transform(o + SLAB + Vector2(0, hoist - low * 0.9 - gone * gone * 620.0 + float(shown.get("deep", 0.0))), lean)
		fire.draw_texture_rect_region(_pic("eyes"), e[0], Rect2((e[1] % 3) * 128 + 1, (e[1] / 3) * 128 + 1, 126, 126), Color(1, 1, 1, a))
	fire.draw_set_transform(Vector2.ZERO)
	if calm: return
	for i in 44:                              # искры от металла внизу
		var s := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var q := fposmod(sin(i * 78.233) * 12543.1234, 1.0)
		var k := fposmod(t * (0.045 + 0.06 * s) + q, 1.0)
		var x := size.x * fposmod(s * 7.31 + q * 3.7, 1.0) + sin(t * (0.6 + q) + i) * 16.0 * k
		var y := size.y + 12.0 - k * size.y * (0.45 + 0.5 * q)
		var a := smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.55, 1.0, k)) * (0.35 + 0.65 * s)
		var z := 1.1 + 1.7 * q
		fire.draw_texture_rect(haze, Rect2(x - z * 3.0, y - z * 3.0, z * 6.0, z * 6.0), false, Color(1.0, 0.32, 0.06, a * 0.42))
		fire.draw_rect(Rect2(x - z * 0.4, y - z * 0.7, z * 0.8, z * 1.4), Color(1.0, 0.62, 0.30, a))
