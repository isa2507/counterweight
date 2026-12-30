class_name WeightLight
extends Node2D
## Живой свет на компьютере: раскалённое ядро освещает плиты и бросает тени от столбов, удар вспыхивает.
## Горячий свет бывает только от опасного. На исход боя не влияет, в телефонной сборке его нет.
const HOT := 8                   # по огню на ядро, дальше вспышки
const MORE := 6
const SHADED := 4                # тени бросают только самые яркие
var view: WeightView
var lamps: Array[PointLight2D] = []
var mine := PointLight2D.new()   # холодный свет над своим бойцом: взгляд его не теряет
var walls := []                  # заслонки: [RID, где стоит]
var shapes := {}                 # размер -> RID многоугольника
var seen := -1
var shady := true                # тени от столбов
var glow := []                   # плавная яркость огней
var want := []                   # вспышки этого кадра: [место, цвет, сила, радиус]
static var spot: GradientTexture2D
const FIRE: Array[Color] = [Color(1.0, 0.24, 0.10), Color(1.0, 0.43, 0.13), Color(1.0, 0.70, 0.40)]      # свет насыщеннее самого ядра: на сером чугуне он бледнеет

static func ready_for(v: WeightView) -> bool:
	return v != null and OS.has_feature("pc") and FileAccess.file_exists("res://assets/weight/rich/atlas_n.webp")

func _init(v: WeightView) -> void:
	view = v
	if spot == null:
		spot = GradientTexture2D.new()
		spot.width = 256
		spot.height = 256
		spot.fill = GradientTexture2D.FILL_RADIAL
		spot.fill_from = Vector2(0.5, 0.5)
		spot.fill_to = Vector2(1.0, 0.5)
		spot.gradient = Gradient.new()
		var at := PackedFloat32Array()
		var col := PackedColorArray()
		for n in 12:                                  # широкий мягкий круг: в середине не слепит, к краю ровно в ноль
			var r := n / 11.0
			var a := pow(1.0 - r * r, 2.0) / (1.0 + 1.6 * r * r)
			at.append(r)
			col.append(Color(a, a, a))
		spot.gradient.offsets = at
		spot.gradient.colors = col
	for n in HOT + MORE + 1:
		var l := mine if n == HOT + MORE else PointLight2D.new()
		l.texture = spot
		l.enabled = false
		l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		l.shadow_filter_smooth = 2.0
		l.shadow_color = Color(0, 0, 0, 1)
		l.range_item_cull_mask = 1
		add_child(l)
		if l != mine: lamps.append(l)
	glow.resize(HOT)
	glow.fill(0.0)

func clear() -> void:
	seen = -1
	glow.fill(0.0)
	for l in lamps: l.enabled = false
	mine.enabled = false
	_open()

func _open() -> void:
	for w: Array in walls: RenderingServer.free_rid(w[0])
	walls.clear()

func _exit_tree() -> void:
	clear()
	for r: RID in shapes.values(): RenderingServer.free_rid(r)
	shapes.clear()

func _lit(l: PointLight2D, at: Vector2, col: Color, power: float, r: float) -> void:
	l.enabled = power > 0.02
	if not l.enabled: return
	l.position = at
	l.color = col
	l.energy = power
	l.texture_scale = r / 128.0
	l.height = 0.62 * view.zoom

## Заслонки: соседние клетки в ряду сливаются в один прямоугольник.
func _blocks() -> void:
	var s := view.sim
	if seen == s.changed: return
	seen = s.changed
	_open()
	for y in s.H:
		var x := 0
		while x < s.W:
			if s.cells[y * s.W + x] == Weight.FREE:
				x += 1
				continue
			var n := 1
			while x + n < s.W and s.cells[y * s.W + x + n] != Weight.FREE: n += 1
			if not shapes.has(n):
				var p := RenderingServer.canvas_occluder_polygon_create()
				var h := 0.43
				RenderingServer.canvas_occluder_polygon_set_shape(p, PackedVector2Array([Vector2(-h, -h), Vector2(n - 1 + h, -h), Vector2(n - 1 + h, h), Vector2(-h, h)]), true)
				RenderingServer.canvas_occluder_polygon_set_cull_mode(p, RenderingServer.CANVAS_OCCLUDER_POLYGON_CULL_COUNTER_CLOCKWISE)      # сам ящик освещён, тень начинается за ним
				shapes[n] = p
			var o := RenderingServer.canvas_light_occluder_create()
			RenderingServer.canvas_light_occluder_set_polygon(o, shapes[n])
			RenderingServer.canvas_light_occluder_attach_to_canvas(o, get_canvas())
			walls.append([o, Vector2(x + 0.5, y + 0.5)])
			x += n

func shine(at: Vector2, col: Color, power: float, r: float) -> void: want.append([at, col, power, r])

func frame(dt: float) -> void:
	var s := view.sim
	_blocks()
	var here := get_global_transform()
	for w: Array in walls: RenderingServer.canvas_light_occluder_set_transform(w[0], here * Transform2D(0.0, w[1]))
	var calm := 0.35 if view.reduce_flashes else 1.0
	var order := []
	for i in HOT:
		var l := lamps[i]
		if i >= s.cores.size():
			l.enabled = false
			continue
		var c := s.cores[i]
		var goal := 0.0
		var r := 3.0
		var col := FIRE[0]
		if c.live():
			var k := s.level(c.heat) if c.state == Weight.HOLD else c.power
			var f := clampf(c.heat / float(s.rules.steps[2]), 0, 1) if c.state == Weight.HOLD else (k - 1) / 2.0
			col = FIRE[0].lerp(FIRE[1], clampf(f * 2.0, 0, 1)).lerp(FIRE[2], clampf(f * 2.0 - 1.0, 0, 1))
			goal = 0.9 + 1.5 * f if c.state == Weight.HOLD else 1.5 + 0.55 * k
			if k == 3 and not view.reduce_flashes: goal *= 1.0 + 0.10 * sin(view.clock * 37.0) + 0.06 * sin(view.clock * 61.0)
			r = 2.6 + 1.9 * f
		glow[i] = lerpf(glow[i], goal, 1.0 - exp(-dt * (22.0 if goal > glow[i] else 9.0)))      # гаснет медленнее, чем вспыхивает
		_lit(l, view.ball(i), col, glow[i], r)
		if l.enabled: order.append([glow[i], i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for n in order.size(): lamps[order[n][1]].shadow_enabled = shady and n < SHADED
	# вспышки
	want.clear()
	for q: Dictionary in view.bursts: shine(q.p, (q.c as Color).lerp(Color.WHITE, 0.25), 2.6 * q.s * (1.0 - q.t / q.life) * calm, 2.0 + 1.3 * q.s)
	for j: Dictionary in view.jets: shine(j.p, Color(1.0, 0.62, 0.30), 6.0 * pow(1.0 - j.t / 0.5, 1.5) * calm, 6.0)
	for i: int in s.lit:
		var k: float = 1.0 - clampf(s.lit[i].t / float(s.rules.fuse), 0, 1)
		shine(view.at_cell(i), Color(1.0, 0.42, 0.16), 0.9 + 1.6 * k + 0.3 * view.pulse(12.0), 2.6 + k)
	for i: int in s.grates:
		var v := s.vent(i)
		if v.x == 1 and s.cells[i] == Weight.FREE: shine(view.at_cell(i), Color(1.0, 0.36, 0.14), 1.3 * v.y, 2.0)
	if s.chest_hp > 0: shine(view.at_cell(s.HUB), Color(1.0, 0.80, 0.42), 1.3, 3.2)
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	for n in MORE:
		var l := lamps[HOT + n]
		if n < want.size(): _lit(l, want[n][0], want[n][1], want[n][2], want[n][3])
		else: l.enabled = false
		l.shadow_enabled = shady and n == 0 and l.enabled and want[n][2] > 2.0
	var p := s.players[view.me]
	_lit(mine, view.pos(view.me), Color(0.70, 0.84, 1.0), 0.34 if p.alive and not view.clean else 0.0, 4.6)
	mine.height = 1.4 * view.zoom
