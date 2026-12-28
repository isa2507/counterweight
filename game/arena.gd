class_name Arena
extends Node3D
## Остров: клетки, препятствия, трава, декорации. Обновляются только клетки, с которыми что-то происходит.

const PITCH := 52.0             # наклон камеры
const DEEP := 1.2690            # 1/sin(PITCH): глубина клетки растянута, поэтому на экране она квадратная
const LIGHT := Color(1.0, 1.0, 1.0)
const DARK := Color(0.84, 0.84, 0.88)
var sim: Sim
var cells := {}                # клетка -> список [MultiMesh, номер, поворот, смещение]
var warned := {}
var drop := {}                 # клетка -> секунд с начала падения
var time := 0.0
var board: Node3D
var sky_mat: ShaderMaterial
static var _mats := {}

static func world(c: Vector2, y := 0.0) -> Vector3:
	return Vector3(c.x - Sim.W / 2, y, (c.y - Sim.H / 2) * DEEP)

## tex: какая рисованная текстура ложится поверх росписи.
static func material(tex := "", amount := 0.0, sway := 0.0, ink := -1.0) -> ShaderMaterial:
	var key := [tex, amount, sway, ink]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://game/shaders/world.gdshader")
		if tex != "":
			m.set_shader_parameter("detail", Assets.texture(tex))
		m.set_shader_parameter("detail_amount", amount)
		m.set_shader_parameter("sway", sway)
		if ink >= 0.0:
			m.next_pass = Studio.ink(false, ink)
		_mats[key] = m
	return _mats[key]

func _ready() -> void:
	_scenery()

## Рисованный фон. Стоит всегда, к матчу не относится.
func _scenery() -> void:
	var sky := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	sky.mesh = q
	sky.extra_cull_margin = 16000.0
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/shaders/sky.gdshader")
	sm.set_shader_parameter("art", Assets.texture("sky"))
	sky.material_override = sm
	add_child(sky)
	sky_mat = sm

## skins: клетка -> имя модели препятствия. Правила видят обычную стену.
func build(s: Sim, skins := {}) -> void:
	sim = s
	if board:
		board.queue_free()
	board = Node3D.new()
	add_child(board)
	cells.clear()
	warned.clear()
	drop.clear()
	var items := {}              # имя сетки -> список [клетка, поворот, смещение, цвет]
	for y in Sim.H:
		for x in Sim.W:
			var c := Vector2i(x, y)
			var what := s.at(c)
			if what == Sim.VOID:
				continue
			cells[c] = []
			var r := RandomNumberGenerator.new()
			r.seed = hash(c)
			var tint := LIGHT if (x + y) % 2 == 0 else DARK
			var dice := r.randf()
			var paved := what == Sim.FLOOR and dice < 0.07
			_want(items, "top_%d" % (3 if paved else 1 if dice < 0.20 else 2 if dice < 0.33 else 0), c, 0.0, Vector3.ZERO, tint)
			_want(items, "rock_%d" % r.randi_range(0, 2), c, r.randi_range(0, 3) * PI / 2, Vector3.ZERO, Color.WHITE)
			var key := Vector2i(mini(x, Sim.W - 1 - x), mini(y, Sim.H - 1 - y))
			if what == Sim.WALL:
				var skin: String = skins.get(c, "tower" if key.x == 6 or key.x == 3 else "boulder")
				var turn := 0.0
				_want(items, skin, c, turn, Vector3.ZERO, Color.WHITE)
				_want(items, "shade", c, 0.0, Vector3(0, 0.012, 0), Color.WHITE)
			# зелень только по краям клетки, чтобы центр оставался чистым
			for i in (0 if paved or what == Sim.WALL or r.randf() < 0.55 else 1):
				var a := r.randf_range(0, TAU)
				var o := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.40, 0.45)
				_want(items, "tuft", c, r.randf_range(0, TAU), o, Color.WHITE, r.randf_range(0.75, 1.15))
	for n: String in items:
		var list: Array = items[n]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _shade_mesh() if n == "shade" else Assets.mesh("arena", "top" if n.begins_with("top") else n)
		mm.instance_count = list.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var small := n == "tuft"
		node.material_override = _floor(int(n[-1])) if n.begins_with("top") else material("", 0.0, 0.35) if small else material("wood", 0.35, 0.0, 0.14) if n in ["crate", "barrel"] else material("", 0.0, 0.0, 0.14)
		if n == "shade":
			node.material_override = _shade_mat()
		if small or n == "shade" or n.begins_with("rock"):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.add_child(node)
		for i in list.size():
			var it: Array = list[i]
			mm.set_instance_color(i, it[3])
			cells[it[0]].append([mm, i, Basis(Vector3.UP, it[1]).scaled(Vector3.ONE * it[4]), it[2], n.begins_with("rock")])
	for c: Vector2i in cells:
		_put(c)

## Плиты пола: рисунок у каждой свой, из одного атласа.
static func _floor(i: int) -> ShaderMaterial:
	var key := "floor%d" % i
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://game/shaders/world.gdshader")
		m.set_shader_parameter("detail", Assets.texture("floor"))
		m.set_shader_parameter("detail_amount", 0.75)
		m.set_shader_parameter("cell", float(i))
		m.next_pass = Studio.ink(false, 0.7, true)
		_mats[key] = m
	return _mats[key]

## Мягкая тень-опора под препятствием: предмет стоит на земле, а не висит.
static func _shade_mesh() -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2(1.46, 1.46)
	return p

static func _shade_mat() -> ShaderMaterial:
	if not _mats.has("shade"):
		var m := ShaderMaterial.new()
		m.shader = load("res://game/shaders/shade.gdshader")
		_mats["shade"] = m
	return _mats["shade"]

func _want(items: Dictionary, n: String, c: Vector2i, yaw: float, off: Vector3, tint: Color, size := 1.0) -> void:
	if not items.has(n):
		items[n] = []
	items[n].append([c, yaw, off, tint, size])

func _put(c: Vector2i, off := Vector3.ZERO, spin := Basis(), size := 1.0, heat := 0.0) -> void:
	# скала снизу видна только у края: остальные не рисуем
	var edge := size > 0.0 and (heat > 0.0 or drop.has(c))
	for d in Sim.DIRS:
		var n := c + d
		edge = edge or n.x < 0 or n.y < 0 or n.x >= Sim.W or n.y >= Sim.H or sim.at(n) == Sim.VOID or warned.has(n)
	var o := world(c) + off
	for it: Array in cells[c]:
		var k := size if edge or not it[4] else 0.0
		var b: Basis = (spin * it[2]).scaled(Vector3(1, 1, DEEP) * maxf(k, 0.0001))
		it[0].set_instance_transform(it[1], Transform3D(b, o + spin * it[3] * k * Vector3(1, 1, DEEP)))
		it[0].set_instance_custom_data(it[1], Color(heat, c.x * 0.37, c.y * 0.61, 0))

func crumble(c: Vector2i) -> void:
	drop[c] = 0.0
	for d in Sim.DIRS:
		if cells.has(c + d) and not drop.has(c + d):
			_put(c + d)

func _process(dt: float) -> void:
	time += dt
	if sim == null:
		return
	for c: Vector2i in sim.warn:
		if not warned.has(c):
			warned[c] = true
			for d in Sim.DIRS:
				if cells.has(c + d) and not drop.has(c + d) and not sim.warn.has(c + d):
					_put(c + d)
		if drop.has(c):
			continue
		var left: float = (sim.warn[c] - sim.tick) / float(Sim.CRUMBLE_WARN)
		var f := 0.5 + 0.5 * sin(time * (8.0 + 14.0 * (1.0 - left)))
		var amp := 0.012 + 0.030 * (1.0 - left)
		_put(c, Vector3(sin(time * 57.0 + c.x) * amp, -0.05 * f, cos(time * 49.0 + c.y) * amp), Basis(), 1.0, 0.30 + 0.35 * (1.0 - left) + 0.30 * f)
	for c: Vector2i in drop:
		var t: float = drop[c]
		if t > 1.4:
			continue
		t += dt
		drop[c] = t
		var ax := Vector3(sin(c.x * 3.1), 0.2, cos(c.y * 2.3)).normalized()
		_put(c, Vector3(0, -12.0 * t * t, 0), Basis(ax, t * 1.5), clampf(1.5 - t, 0.0, 1.0) if t < 1.4 else 0.0, 0.4)
