class_name Effects
extends Node3D
## Молнии, частицы и разметка на земле. Каждый вид рисуется одним вызовом.

enum { PUFF, SPARK, STAR, RING, LEAF, GLOW, CHUNK, HIT }
const MAX := 200
const BOLTS := 64
const MARKS := 150
var parts: Array = []            # [вид, место, скорость, возраст, срок, размер0, размер1, цвет, тяжесть, поворот, вращение, свет]
var now: Array = []              # спрайты на один кадр
var fx: MultiMesh
var bolts: MultiMesh
var bolt_t := PackedFloat32Array()
var bolt_d: Array = []
var bolt_i := 0
var ground: MultiMesh
var n_marks := 0

func _ready() -> void:
	var q := QuadMesh.new()
	fx = _layer(q, MAX, "fx", 3)
	(fx_node.material_override as ShaderMaterial).set_shader_parameter("atlas", Assets.texture("fx"))
	var b := PlaneMesh.new()
	b.size = Vector2(1.04, 1.3)
	bolts = _layer(b, BOLTS, "bolt", 2)
	var g := PlaneMesh.new()
	g.size = Vector2.ONE
	ground = _layer(g, MARKS, "ground", 1)
	bolt_t.resize(BOLTS)
	bolt_d.resize(BOLTS)
	clear()

var fx_node: MultiMeshInstance3D
func _layer(mesh: Mesh, n: int, shader: String, prio: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var m := ShaderMaterial.new()
	m.shader = load("res://game/shaders/%s.gdshader" % shader)
	m.render_priority = prio
	fx_node = MultiMeshInstance3D.new()
	fx_node.multimesh = mm
	fx_node.material_override = m
	fx_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx_node)
	return mm

func clear() -> void:
	parts.clear()
	bolt_t.fill(0.0)
	fx.visible_instance_count = 0
	bolts.visible_instance_count = 0
	ground.visible_instance_count = 0

# ---------- частицы ----------
func add(kind: int, pos: Vector3, vel: Vector3, span: float, s0: float, s1: float, col := Color.WHITE, grav := 0.0, light := 0.0) -> void:
	if parts.size() < MAX - 24:
		parts.append([kind, pos, vel, 0.0, span, s0, s1, col, grav, randf() * TAU, randf_range(-3, 3), light])

func sprite(kind: int, pos: Vector3, size: float, col := Color.WHITE, alpha := 1.0, light := 0.0, rot := 0.0) -> void:
	now.append([kind, pos, size, col, alpha, light, rot])

func _around(spread: float, up: float) -> Vector3:
	var a := randf() * TAU
	return Vector3(cos(a) * spread, up, sin(a) * spread) * randf_range(0.6, 1.1)

func puffs(pos: Vector3, n: int, spread: float, size := 0.45) -> void:
	for i in n:
		add(PUFF, pos + Vector3(randf_range(-0.1, 0.1), 0.08, randf_range(-0.1, 0.1)), _around(spread, 0.7), randf_range(0.35, 0.6), size * 0.45, size, Color(1, 1, 1, 0.9), 0.6)

func boom(pos: Vector3, col: Color) -> void:
	add(GLOW, pos + Vector3(0, 0.4, 0), Vector3.ZERO, 0.30, 1.4, 3.4, col.lerp(Color("ffe98a"), 0.5), 0.0, 1.0)
	add(HIT, pos + Vector3(0, 0.45, 0), Vector3.ZERO, 0.16, 0.8, 1.5)
	add(RING, pos + Vector3(0, 0.06, 0), Vector3.ZERO, 0.34, 0.5, 2.6, Color("fff3b0"), 0.0, 0.6)
	for i in 9:
		add(SPARK, pos + Vector3(0, 0.45, 0), _around(3.2, 2.6), randf_range(0.25, 0.5), 0.42, 0.05, Color("fff0a0"), 8.0, 0.8)
	puffs(pos, 5, 1.5, 0.5)

func slam(pos: Vector3, d: Vector3) -> void:
	var at := pos + d * 0.42 + Vector3(0, 0.55, 0)
	add(HIT, at, Vector3.ZERO, 0.20, 0.7, 1.35)
	for i in 5:
		add(STAR, at, _around(1.8, 2.8) - d * 1.2, randf_range(0.45, 0.7), 0.30, 0.10, Color.WHITE, 9.0)
	for i in 4:
		add(CHUNK, at, _around(1.5, 2.2) - d, randf_range(0.4, 0.6), 0.16, 0.08, Color("f3dcc4"), 10.0)

func landing(pos: Vector3) -> void:
	puffs(pos, 7, 1.7, 0.5)
	add(RING, pos + Vector3(0, 0.05, 0), Vector3.ZERO, 0.28, 0.3, 1.3, Color(1, 1, 1, 0.7))

func fall(pos: Vector3, col: Color) -> void:
	add(RING, pos + Vector3(0, 0.1, 0), Vector3.ZERO, 0.40, 0.4, 2.0, col.lerp(Color.WHITE, 0.4))
	for i in 7:
		add(LEAF, pos, _around(1.3, 3.0), randf_range(0.6, 1.0), 0.20, 0.10, Color("7fe0a0"), 5.0)
	for i in 6:
		add(STAR, pos, _around(1.6, 3.6), randf_range(0.5, 0.8), 0.24, 0.06, col.lerp(Color.WHITE, 0.3), 8.0)

func crumble(pos: Vector3) -> void:
	puffs(pos - Vector3(0, 0.2, 0), 4, 0.9, 0.6)
	for i in 4:
		add(CHUNK, pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), _around(0.8, 1.4), randf_range(0.6, 0.9), 0.20, 0.08, Color("e8a083"), 9.0)

# ---------- молнии ----------
func zap(pos: Vector3, vertical: bool, col: Color, seed_: float) -> void:
	bolt_t[bolt_i] = 1.0
	bolt_d[bolt_i] = [Transform3D(Basis(Vector3.UP, -PI / 2.0 if vertical else 0.0).scaled(Vector3(1, 1, Arena.DEEP)), pos + Vector3(0, 0.42, 0)), vertical, seed_, col]
	bolt_i = (bolt_i + 1) % BOLTS
	add(SPARK, pos + Vector3(randf_range(-0.3, 0.3), 0.4, randf_range(-0.3, 0.3)), _around(1.0, 1.6), 0.3, 0.30, 0.05, Color("fff3b0"), 4.0, 0.8)

# ---------- разметка ----------
func begin_marks() -> void:
	n_marks = 0

func mark(kind: int, pos: Vector3, yaw: float, size: float, col: Color, danger := 0.0, order := 0.0, power := 1.0) -> void:
	if n_marks >= MARKS:
		return
	ground.set_instance_transform(n_marks, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size, size, size * Arena.DEEP)), pos + Vector3(0, n_marks * 0.0001, 0)))
	ground.set_instance_color(n_marks, col.srgb_to_linear())
	ground.set_instance_custom_data(n_marks, Color(kind, danger, order, power))
	n_marks += 1

func _process(dt: float) -> void:
	ground.visible_instance_count = n_marks
	var m := 0
	for i in BOLTS:
		if bolt_t[i] > 0.0:
			bolt_t[i] -= dt * 3.6
			if bolt_t[i] <= 0.0:
				continue
			var b: Array = bolt_d[i]
			bolts.set_instance_transform(m, b[0])
			bolts.set_instance_color(m, b[3])
			bolts.set_instance_custom_data(m, Color(1.0 if b[1] else 0.0, b[2], bolt_t[i], 0))
			m += 1
	bolts.visible_instance_count = m
	var n := 0
	var keep := []
	for p: Array in parts:
		p[3] += dt
		if p[3] >= p[4]:
			continue
		keep.append(p)
		var k: float = p[3] / p[4]
		p[2] = p[2] * (1.0 - dt * 1.6) - Vector3(0, p[8] * dt, 0)
		p[1] += p[2] * dt
		p[9] += p[10] * dt
		var c: Color = p[7]
		_sprite(n, p[0], p[1], lerpf(p[5], p[6], 1.0 - (1.0 - k) * (1.0 - k)), c, c.a * (1.0 if k < 0.5 else 2.0 - 2.0 * k), p[11], p[9])
		n += 1
	parts = keep
	for s: Array in now:
		if n >= MAX:
			break
		_sprite(n, s[0], s[1], s[2], s[3], s[4], s[5], s[6])
		n += 1
	now.clear()
	fx.visible_instance_count = n

func _sprite(i: int, kind: int, pos: Vector3, size: float, col: Color, alpha: float, light: float, rot: float) -> void:
	fx.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), pos))
	fx.set_instance_color(i, col.srgb_to_linear())
	fx.set_instance_custom_data(i, Color(kind, alpha, rot, light))
