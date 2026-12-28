class_name Arena
extends Node3D
## Остров: клетки, препятствия, трава, декорации. Обновляются только клетки, с которыми что-то происходит.

const LIGHT := Color(1.10, 1.10, 1.02)
const DARK := Color(0.86, 0.92, 0.95)
var sim: Sim
var cells := {}                # клетка -> список [MultiMesh, номер, поворот, смещение]
var warned := {}
var drop := {}                 # клетка -> секунд с начала падения
var time := 0.0
var blades: Node3D
var clouds: Array[Node3D] = []
var board: Node3D
static var _mats := {}

static func world(c: Vector2, y := 0.0) -> Vector3:
	return Vector3(c.x - Sim.W / 2, y, c.y - Sim.H / 2)

## tex: какая рисованная текстура ложится поверх росписи.
static func material(tex := "", amount := 0.0, sway := 0.0) -> ShaderMaterial:
	var key := [tex, amount, sway]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://game/shaders/world.gdshader")
		if tex != "":
			m.set_shader_parameter("detail", Assets.texture(tex))
		m.set_shader_parameter("detail_amount", amount)
		m.set_shader_parameter("sway", sway)
		_mats[key] = m
	return _mats[key]

func _ready() -> void:
	_scenery()

## Острова вокруг арены, облака и небо. Стоят всегда, к матчу не относятся.
func _scenery() -> void:
	var sky := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	sky.mesh = q
	sky.extra_cull_margin = 16000.0
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/shaders/sky.gdshader")
	sky.material_override = sm
	add_child(sky)
	var mill := _prop("isle_mill", Vector3(-10.4, -2.6, -4.2), 0.35, 1.5)
	blades = _prop("blades", Vector3(0.35, 1.05, 0.37), 0.0, 1.0, mill)
	_prop("isle_rod", Vector3(10.6, -2.4, -3.4), -0.5, 1.45)
	_prop("isle_wood", Vector3(10.2, -3.6, 5.6), 0.5, 1.35)
	_prop("isle_wood", Vector3(-10.2, -4.2, 6.2), 2.6, 1.25)
	_prop("isle_rod", Vector3(-3.6, -5.4, -10.6), 0.9, 1.3)
	_prop("isle_wood", Vector3(4.2, -5.0, -10.2), 1.2, 1.4)
	_prop("isle_mill", Vector3(3.4, -7.0, 11.5), -0.4, 1.2)
	_prop("isle_wood", Vector3(-4.0, -6.0, 11.0), 0.2, 1.4)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 16:
		var c := _prop("cloud_%d" % (i % 2), Vector3(r.randf_range(-19, 19), r.randf_range(-10.0, -6.5), r.randf_range(-16, 15)), r.randf_range(-0.3, 0.3), r.randf_range(1.5, 2.8))
		c.set_meta("x", c.position.x)
		clouds.append(c)

func _prop(n: String, pos: Vector3, yaw: float, size: float, parent: Node3D = self) -> Node3D:
	var m := MeshInstance3D.new()
	m.mesh = Assets.mesh("arena", n)
	m.material_override = material() if n.begins_with("cloud") else material("rock", 0.45)
	m.position = pos
	m.rotation.y = yaw
	m.scale = Vector3.ONE * size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func build(s: Sim) -> void:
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
			_want(items, "top_%d" % r.randi_range(0, 2), c, r.randi_range(0, 3) * PI / 2, Vector3.ZERO, tint)
			_want(items, "rock_%d" % r.randi_range(0, 2), c, r.randi_range(0, 3) * PI / 2, Vector3.ZERO, Color.WHITE)
			var key := Vector2i(mini(x, Sim.W - 1 - x), mini(y, Sim.H - 1 - y))
			if what == Sim.WALL:
				if key.x == 6 or key.x == 3:
					_want(items, "tower", c, 0.0, Vector3.ZERO, Color.WHITE)
				else:
					_want(items, "boulder", c, r.randi_range(0, 3) * PI / 2, Vector3.ZERO, Color.WHITE)
			# зелень только по краям клетки, чтобы центр оставался чистым
			for i in (3 if what == Sim.WALL else r.randi_range(0, 2)):
				var a := r.randf_range(0, TAU)
				var o := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.40, 0.45)
				var rare := r.randf()
				_want(items, "tuft" if rare < 0.72 else "flower", c, r.randf_range(0, TAU), o, Color.WHITE if rare < 0.72 or rare > 0.88 else Color(1.0, 0.72, 0.80), r.randf_range(0.75, 1.15))
	for n: String in items:
		var list: Array = items[n]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Assets.mesh("arena", n)
		mm.instance_count = list.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var small := n in ["tuft", "flower"]
		node.material_override = material("grass", 0.55) if n.begins_with("top") else material("", 0.0, 0.35) if small else material("rock", 0.12 if n == "tower" else 0.6)
		if small or n.begins_with("rock"):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.add_child(node)
		for i in list.size():
			var it: Array = list[i]
			mm.set_instance_color(i, it[3])
			cells[it[0]].append([mm, i, Basis(Vector3.UP, it[1]).scaled(Vector3.ONE * it[4]), it[2], n.begins_with("rock")])
	for c: Vector2i in cells:
		_put(c)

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
		var b: Basis = (spin * it[2]).scaled(Vector3.ONE * maxf(k, 0.0001))
		it[0].set_instance_transform(it[1], Transform3D(b, o + spin * it[3] * k))
		it[0].set_instance_custom_data(it[1], Color(heat, c.x * 0.37, c.y * 0.61, 0))

func crumble(c: Vector2i) -> void:
	drop[c] = 0.0
	for d in Sim.DIRS:
		if cells.has(c + d) and not drop.has(c + d):
			_put(c + d)

func _process(dt: float) -> void:
	time += dt
	blades.rotation.z = time * 0.9
	for i in clouds.size():
		var x: float = clouds[i].get_meta("x") + time * (0.10 + 0.02 * (i % 4))
		clouds[i].position.x = fposmod(x + 22.0, 44.0) - 22.0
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
