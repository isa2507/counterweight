class_name WeightPlant
extends RefCounted
## Живой цех: станки, которые стоят на поле колоннами, их движущиеся части и свет арены. Только рисунок, на исход не влияет.
## Где что стоит, решают Fields.PLANT и кампания (sim.plant); листы, пол и карты света печёт art/weight/look/bake.py.

enum { FURNACE, ENGINE, CARGO, PRESS, PUMP }
const SIZE := Weight.PLANT_SIZE
const PX := 140.0                     # точек листа на клетку
## Вырезка на листе и середина вещи в клетках листа, масштаб на поле.
const CUT := [Rect2(0.15, 0.38, 3.45, 3.05), Rect2(3.72, 0.25, 4.45, 2.42), Rect2(8.65, 0.2, 3.12, 2.15), Rect2(0.5, 3.52, 2.72, 2.85), Rect2(3.84, 3.52, 2.14, 1.14)]
const MID := [Vector2(1.85, 1.92), Vector2(5.95, 1.46), Vector2(10.2, 1.28), Vector2(1.85, 4.96), Vector2(4.9, 4.09)]
const GROW := [0.94, 0.94, 0.98, 1.10, 0.98]
const COG := Rect2(6.48, 3.2, 2.04, 2.08)
const COG_AT := Vector2(1.18, -0.05)      # ось большой шестерни от середины паровой машины
const LIT := preload("res://weight/plant.gdshader")

var v: WeightView
var sheet: Texture2D
var glow: Texture2D                   # карта света этой арены; null - ровный свет
var skin := ShaderMaterial.new()

func _init(view: WeightView) -> void:
	v = view
	skin.shader = LIT

func start() -> void:
	var s := v.sim
	var n := int(s.rules.arena)
	var name_ := "svet_k" if s.descent != null else "svet_%d_%d" % [n, s.map] if s.W == 39 else ""
	glow = WeightView.sheet("rich/" + name_) if WeightView.PC and name_ != "" and v.ring == null else null
	sheet = WeightView.sheet("rich/stan_%d" % n) if not s.plant.is_empty() else null
	skin.set_shader_parameter("lit", glow)
	for n_: String in ["blocks", "litter", "ground", "frost"]: v.layers[n_].material = skin if glow != null else null
	v.floor_.material = skin if glow != null else null

## Свет привязан к полю, а не к экрану: каждый кадр шейдеру говорят, где поле сейчас.
func tick() -> void:
	if glow == null: return
	var t := v.world.get_global_transform_with_canvas()
	var view := v.get_viewport_rect().size
	skin.set_shader_parameter("org", t.origin / view)
	skin.set_shader_parameter("span", Vector2(v.sim.W, v.sim.H) * t.get_scale() / view)

## Станок цел, пока стоят все его клетки: обвалился край - остаются обычные колонны.
func whole(q: Array) -> bool:
	var z: Vector2i = SIZE[q[0]]
	for y in range(q[2], q[2] + z.y): for x in range(q[1], q[1] + z.x):
		if v.sim.cells[y * v.sim.W + x] != Weight.PILLAR: return false
	return true

func covers(i: int) -> bool:
	var at := Vector2i(i % v.sim.W, i / v.sim.W)
	for q: Array in v.sim.plant: if Rect2i(Vector2i(q[1], q[2]), SIZE[q[0]]).has_point(at) and whole(q): return true
	return false

static func middle(q: Array) -> Vector2: return Vector2(q[1], q[2]) + Vector2(SIZE[q[0]]) / 2.0

func _put(l: Node2D, cut: Rect2, mid: Vector2, at: Vector2, grow: float, rot := 0.0, col := Color.WHITE) -> void:
	l.draw_set_transform(at, rot, Vector2(grow, grow))
	l.draw_texture_rect_region(sheet, Rect2(cut.position - mid, cut.size), Rect2(cut.position * PX, cut.size * PX), col)

## Неподвижное: вместе с ящиками.
func blocks(l: Node2D) -> void:
	for q: Array in v.sim.plant: if whole(q): _put(l, CUT[q[0]], MID[q[0]], middle(q), GROW[q[0]])

## Живое: шестерня крутится, молот дышит, топка мерцает, насос подтравливает пар.
func moving(l: Node2D) -> void:
	if sheet == null: return
	var seen := Rect2(-v.world.position / v.world.scale, v.get_viewport_rect().size / v.world.scale).grow(3.0)
	for q: Array in v.sim.plant:
		var c := middle(q)
		if not seen.has_point(c) or not whole(q): continue
		var t: float = v.clock + q[1] * 1.3 + q[2] * 0.7
		match int(q[0]):
			ENGINE:
				var shade := _at(c + COG_AT)
				_put(l, COG, COG.get_center(), c + COG_AT, 0.94, t * 0.9, shade)
			FURNACE: v.put(l, WeightView.GLOW, c + Vector2(0, 1.02), 0, 1.15, Color(1.0, 0.42, 0.12, 0.30 + 0.07 * sin(t * 7.0) + 0.05 * sin(t * 11.3)))
			PRESS:
				var k := fposmod(t * 0.55, 1.0)           # раз в две секунды бьёт по заготовке
				v.put(l, WeightView.GLOW, c + Vector2(0, 0.80), 0, 0.55 + 0.5 * maxf(0.0, 1.0 - k * 5.0), Color(1.0, 0.50, 0.16, 0.22 + 0.45 * maxf(0.0, 1.0 - k * 5.0)))
			PUMP:
				var k := fposmod(t * 0.35, 1.0)
				if k < 0.5: v.put(l, WeightView.SMOKE, c + Vector2(0.75 + 0.3 * k, -0.35 - 0.8 * k), t, 0.25 + 0.7 * k, Color(0.85, 0.88, 0.92, 0.35 * (1.0 - k * 2.0)))
	l.draw_set_transform(Vector2.ZERO)

var _img: Image
## Свет в точке: им подкрашено то, что рисуется поверх карты света.
func _at(p: Vector2) -> Color:
	if glow == null: return Color.WHITE
	if _img == null or _from != glow:
		_img = glow.get_image()
		_from = glow
	var z := _img.get_size()
	return _img.get_pixel(clampi(int(p.x / v.sim.W * z.x), 0, z.x - 1), clampi(int(p.y / v.sim.H * z.y), 0, z.y - 1))
var _from: Texture2D
