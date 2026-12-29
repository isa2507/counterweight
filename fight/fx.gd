class_name FightFx
extends Node3D
## Частицы, разряды и разметка. Каждый вид рисуется одним вызовом.

enum { PUFF, PUFF2, WOOD, STONE, GLOW, STREAK, HIT, SHOCK }
enum { LANE, LAND, RING, SCORCH, CREST, DOT }
const MAX := 260
const DEEP := FightArt.DEEP
var parts: Array = []            # [вид, место, скорость, возраст, срок, размер0, размер1, цвет, тяжесть, поворот, вращение, свет, вытянутость]
var now: Array = []
var marks: Array = []
var scars: Array = []            # следы разрядов на полу: [место, вид, возраст, поворот]
var fx: MultiMesh
var bolts: MultiMesh
var ground: MultiMesh
var lines: Array = []            # разряды: [откуда, направление, клеток, жизнь, зерно, сила, цвет]

func _ready() -> void:
	ground = FightArt.batch(self, FightArt.flat(), 180, FightArt.material("mark", {"scorch": "scorch"}, 1))
	bolts = FightArt.batch(self, FightArt.flat(), 48, FightArt.material("bolt", {}, 2))
	fx = FightArt.batch(self, QuadMesh.new(), MAX, FightArt.material("fx", {"atlas": "fx"}, 3))

func clear() -> void:
	for a in [parts, now, marks, scars, lines]:
		a.clear()

func add(kind: int, pos: Vector3, vel: Vector3, span: float, s0: float, s1: float, col := Color.WHITE, grav := 0.0, light := 0.0, long := 1.0) -> void:
	if parts.size() < MAX - 40:
		parts.append([kind, pos, vel, 0.0, span, s0, s1, col, grav, randf() * TAU, randf_range(-5, 5), light, long])

func sprite(kind: int, pos: Vector3, size: float, col := Color.WHITE, alpha := 1.0, light := 0.0, rot := 0.0, long := 1.0) -> void:
	now.append([kind, pos, size, col, alpha, light, rot, long])

func mark(kind: int, pos: Vector3, yaw: float, size: float, col: Color, y := 0.0, z := 0.0, power := 1.0) -> void:
	marks.append([kind, pos, yaw, size, col, y, z, power])

func _around(spread: float, up: float) -> Vector3:
	var a := randf() * TAU
	return Vector3(cos(a) * spread, up, sin(a) * spread * DEEP) * randf_range(0.6, 1.15)

func dust(pos: Vector3, n: int, spread: float, size := 0.5, along := Vector3.ZERO) -> void:
	for i in n:
		add(PUFF + i % 2, pos + Vector3(randf_range(-0.15, 0.15), 0.08, randf_range(-0.15, 0.15)), _around(spread, 0.9) + along * randf_range(0.4, 1.0), randf_range(0.35, 0.65), size * 0.35, size, Color(1.0, 0.94, 0.90, 0.55), 0.4)

func sparks(pos: Vector3, n: int, spread: float, up: float, col: Color, along := Vector3.ZERO) -> void:
	for i in n:
		add(STREAK, pos, _around(spread, up) + along * randf_range(0.5, 1.2), randf_range(0.18, 0.42), 0.55, 0.12, col, 9.0, 0.95, 0.22)

func shock(pos: Vector3, s0: float, s1: float, span: float, col: Color) -> void:
	add(SHOCK, pos + Vector3(0, 0.05, 0), Vector3.ZERO, span, s0, s1, col, 0.0, 0.7)

func bolt(from: Vector3, dir: Vector2i, cells: float, power: float, col: Color) -> void:
	lines.append([from, dir, cells, 1.0, randf() * 9.0, power, col])

func scar(pos: Vector3) -> void:
	if scars.size() > 9:
		scars.pop_front()
	scars.append([pos, randi() % 3, 0.0, randi() % 4 * PI / 2.0])

func _process(dt: float) -> void:
	_flush(dt)

func _flush(dt: float) -> void:
	var m := 0
	for s: Array in scars:
		s[2] += dt
	scars = scars.filter(func(s): return s[2] < 9.0)
	for s: Array in scars:                          # сила: 1 раскалён, 0.5 остыл, дальше тает
		var w: float = 1.0 - 0.45 * clampf(s[2] / 0.9, 0.0, 1.0) if s[2] < 5.0 else 0.55 * (9.0 - s[2]) / 4.0
		_mark(m, SCORCH, s[0], s[3], 1.7, Color.WHITE, s[1], 0.0, w)
		m += 1
	for k: Array in marks:
		if m >= ground.instance_count:
			break
		_mark(m, k[0], k[1], k[2], k[3], k[4], k[5], k[6], k[7])
		m += 1
	marks.clear()
	ground.visible_instance_count = m
	m = 0
	for l: Array in lines:
		l[3] -= dt * 3.4
	lines = lines.filter(func(l): return l[3] > 0.0)
	for l: Array in lines:
		if m >= bolts.instance_count:
			break
		var d: Vector2i = l[1]
		var n: float = l[2]
		var mid: Vector3 = l[0] + Vector3(d.x * n * 0.5, 0.30, d.y * n * 0.5 * DEEP)
		var x := Vector3(d.x * n, 0, d.y * n * DEEP)
		var z := Vector3(-d.y * 1.5, 0, d.x * 1.5 * DEEP)
		bolts.set_instance_transform(m, Transform3D(Basis(x, Vector3.UP, z), mid))
		bolts.set_instance_color(m, l[6])
		bolts.set_instance_custom_data(m, Color(n, l[4], l[3], l[5]))
		m += 1
	bolts.visible_instance_count = m
	m = 0
	var keep := []
	for p: Array in parts:
		p[3] += dt
		if p[3] >= p[4]:
			continue
		keep.append(p)
		var k: float = p[3] / p[4]
		p[2] = p[2] * (1.0 - minf(0.9, dt * 2.0)) - Vector3(0, p[8] * dt, 0)
		p[1] += p[2] * dt
		if p[1].y < 0.05 and p[2].y < 0.0 and p[0] in [WOOD, STONE]:
			p[1].y = 0.05
			p[2] = Vector3(p[2].x * 0.6, -p[2].y * 0.35, p[2].z * 0.6)
		var rot: float = p[9]
		if p[0] == STREAK:                          # искра смотрит вдоль полёта на экране
			var v: Vector3 = p[2]
			rot = atan2(v.y * 0.616 - v.z * 0.788, v.x)
		else:
			p[9] += p[10] * dt * (1.0 if p[0] in [WOOD, STONE] else 0.12)
		var c: Color = p[7]
		_sprite(m, p[0], p[1], lerpf(p[5], p[6], 1.0 - (1.0 - k) * (1.0 - k)), c, c.a * (1.0 if k < 0.4 else (1.0 - k) / 0.6), p[11], rot, p[12])
		m += 1
	parts = keep
	for s: Array in now:
		if m >= MAX:
			break
		_sprite(m, s[0], s[1], s[2], s[3], s[4], s[5], s[6], s[7])
		m += 1
	now.clear()
	fx.visible_instance_count = m

func _mark(i: int, kind: int, pos: Vector3, yaw: float, size: float, col: Color, y: float, z: float, w: float) -> void:
	# сначала поворот на клетке, потом растяжение клетки в глубину
	var b := Basis.from_scale(Vector3(size, 1, size * DEEP)) * Basis(Vector3.UP, yaw)
	ground.set_instance_transform(i, Transform3D(b, pos + Vector3(0, 0.012 + i * 0.0002, 0)))
	ground.set_instance_color(i, col.srgb_to_linear())
	ground.set_instance_custom_data(i, Color(kind, y, z, w))

func _sprite(i: int, kind: int, pos: Vector3, size: float, col: Color, alpha: float, light: float, rot: float, long: float) -> void:
	fx.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, size * long, size)), pos))
	fx.set_instance_color(i, col.srgb_to_linear())
	fx.set_instance_custom_data(i, Color(kind, alpha, rot, light))
