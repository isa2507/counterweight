class_name View
extends Node3D
## Рисует состояние Sim. Ничего не решает.

const TEAM := [Color("ff5447"), Color("ffc928"), Color("8a63ff"), Color("ff7fc4")]
const HATS := ["plug", "beanie", "cap", "bulb"]
const FLOOR_A := Color("3cc4b2")
const FLOOR_B := Color("31ada0")
const SAFE := Color(0.72, 1.0, 0.98)
const DEADLY := Color(1.0, 0.2, 0.36)

var cam := Camera3D.new()
var heroes: Array[Hero] = []
var pucks := {}
var tiles: MultiMeshInstance3D
var roots: MultiMeshInstance3D
var lanes: MultiMeshInstance3D
var marks: MultiMeshInstance3D
var clouds: MultiMeshInstance3D
var cloud_pos: Array[Vector3] = []
var flash := {}                # клетка -> сколько ещё светится
var drop := {}                 # клетка -> секунд с начала падения
var prev: Array[Vector2] = []
var cur: Array[Vector2] = []
var bolts: Array[MeshInstance3D] = []
var bolt_t: Array[float] = []
var bolt_meshes: Array[ArrayMesh] = []
var bolt_i := 0
var bursts: Array[CPUParticles3D] = []
var burst_i := 0
var shake := 0.0
var time := 0.0
var sim: Sim
var cam_base := Vector3.ZERO
var match_root: Node3D

static func world(c: Vector2, y := 0.0) -> Vector3:
	return Vector3(c.x - Sim.W / 2, y, c.y - Sim.H / 2)

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ffb58c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9c4ff")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, -32, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_opacity = 0.7
	add_child(sun)
	cam.fov = 26
	add_child(cam)
	_clouds()
	for i in 4:
		bolt_meshes.append(_bolt(i))
	for i in 56:
		var b := MeshInstance3D.new()
		b.material_override = Shapes.glow(Color("fffbd0"))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		bolts.append(b)
		bolt_t.append(0.0)
	for i in 10:
		bursts.append(_burst())

func _multi(mesh: Mesh, m: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = m
	return i

func _vertex_mat(unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.75
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _lin(c: Color) -> Color:
	return c.srgb_to_linear()

func _clouds() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var puff := SphereMesh.new()
	puff.radial_segments = 40
	puff.rings = 20
	puff.radius = 1.0
	puff.height = 2.0
	clouds = _multi(puff, _vertex_mat(true), 70)
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(clouds)
	for i in 14:
		var o := Vector3(r.randf_range(-22, 22), r.randf_range(-13, -8), r.randf_range(-20, 18))
		for k in 5:
			cloud_pos.append(o + Vector3((k - 2) * 1.5, 0, r.randf_range(-0.6, 0.6)))
			var s := 2.1 - absf(k - 2) * 0.55 + r.randf() * 0.4
			clouds.multimesh.set_instance_transform(cloud_pos.size() - 1, Transform3D(Basis().scaled(Vector3(s * 1.25, s * 0.7, s)), cloud_pos[-1]))
			clouds.multimesh.set_instance_color(cloud_pos.size() - 1, _lin(Color("ffd9bd").lerp(Color("fff1e2"), clampf((o.y + 13) / 5.0, 0, 1))))

## Плоская ломаная молния длиной в клетку, вдоль X.
func _bolt(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s + 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 2:
		var pts: Array[Vector3] = []
		for i in 7:
			var e := 0.0 if i == 0 or i == 6 else 1.0
			pts.append(Vector3(-0.52 + i * 1.04 / 6.0, 0.35 + e * r.randf_range(-0.12, 0.2), e * r.randf_range(0.08, 0.27) * (1 if (i + strand) % 2 else -1)))
		var w := 0.075 if strand == 0 else 0.03
		for i in 6:
			var a := pts[i]
			var b := pts[i + 1]
			var n := Vector3(-(b - a).z, 0, (b - a).x).normalized() * w
			for v in [a - n, b - n, b + n, a - n, b + n, a + n, a - n, b + n, b - n, a - n, a + n, b + n]:
				st.add_vertex(v)
	return st.commit()

func _burst() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.mesh = Shapes.box(Vector3(0.17, 0.17, 0.17), 0.03)
	p.material_override = _vertex_mat()
	p.direction = Vector3.UP
	p.spread = 75
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12, 0)
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func burst(pos: Vector3, c: Color) -> void:
	var p := bursts[burst_i]
	burst_i = (burst_i + 1) % bursts.size()
	p.position = pos
	p.color = _lin(c)
	p.restart()

func start(s: Sim, me: int) -> void:
	sim = s
	if match_root:
		match_root.queue_free()
	match_root = Node3D.new()
	add_child(match_root)
	heroes.clear()
	pucks.clear()
	drop.clear()
	flash.clear()
	prev.clear()
	cur.clear()
	for b in bolts:
		b.visible = false
	var n := Sim.W * Sim.H
	tiles = _multi(Shapes.box(Vector3(0.97, 0.34, 0.97), 0.07), _vertex_mat(), n)
	roots = _multi(Shapes.box(Vector3(0.86, 1.0, 0.86), 0.12), _vertex_mat(), n)
	roots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lanes = _multi(Shapes.box(Vector3(0.84, 0.02, 0.84), 0.005), _vertex_mat(true), 120)
	marks = _multi(_chevron(), _vertex_mat(true), 40)
	for m in [lanes, marks]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in [tiles, roots, lanes, marks]:
		match_root.add_child(m)
	for y in Sim.H:
		for x in Sim.W:
			var c := Vector2i(x, y)
			if s.at(c) == Sim.WALL:
				_insulator(c)
	for i in 4:
		var h := Hero.new()
		h.setup(TEAM[i], HATS[i], i, i == me)
		match_root.add_child(h)
		heroes.append(h)
		var p := s.players[i]
		var v := Vector2(p.x, p.y) / Sim.U
		prev.append(v)
		cur.append(v)
		h.yaw = _yaw(p.face)
		h.rotation.y = h.yaw
	_tiles(0.0)

## Стены - керамические изоляторы: ток сквозь них не проходит.
func _insulator(c: Vector2i) -> void:
	var o := Node3D.new()
	o.position = world(c)
	o.name = "w%d_%d" % [c.x, c.y]
	match_root.add_child(o)
	var cream := Shapes.mat(Color("b7aef0"), true)
	Shapes.put(o, Shapes.box(Vector3(0.92, 0.3, 0.92), 0.08), Shapes.mat(Color("34305e"), true), Vector3(0, 0.13, 0))
	var neck := Shapes.mat(Color("6d62b8"))
	for i in 2:
		var w := 0.45 - i * 0.07
		Shapes.put(o, Shapes.tube(w * 0.6, w * 0.6, 0.26), neck, Vector3(0, 0.36 + i * 0.25, 0))
		Shapes.put(o, Shapes.tube(w * 0.72, w, 0.13), cream, Vector3(0, 0.42 + i * 0.25, 0))
	Shapes.put(o, Shapes.ball(0.15), Shapes.mat(Color("ff8a4c"), true), Vector3(0, 0.8, 0))

func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in [-1.0, 1.0]:
		var a := Vector3(-0.16, 0, z * 0.34)
		var b := Vector3(0.1, 0, z * 0.34)
		var c := Vector3(0.36, 0, 0)
		var d := Vector3(0.1, 0, 0)
		var q := [a, b, c, a, c, d] if z < 0 else [a, c, b, a, d, c]
		for v in q:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

func _yaw(face: int) -> float:
	var d := Sim.DIRS[face]
	return atan2(float(d.x), float(d.y))

## Вызывается после каждого шага правил.
func sync() -> void:
	for i in 4:
		var p := sim.players[i]
		prev[i] = cur[i]
		cur[i] = Vector2(p.x, p.y) / Sim.U
		var h := heroes[i]
		h.moving = p.moving
		h.charges = Sim.MAX_DEVICES - p.devices
		if p.state != Sim.OUT:
			h.yaw = _yaw(p.face)
		h.set_mode(["walk", "fly", "stun", "out"][p.state])
	for e: Dictionary in sim.events:
		match e.e:
			"place":
				_puck(e.id, e.c, e.p)
			"boom":
				_unpuck(e.id)
				burst(world(e.c, 0.3), TEAM[e.p])
				shake = maxf(shake, 0.05)
			"lost":
				_unpuck(e.id)
			"zap":
				_strike(e.c, e.d)
			"slam":
				burst(world(cur[e.p], 0.7), Color("fff3dc"))
				shake = maxf(shake, 0.12)
			"fall":
				burst(world(cur[e.p], 0.2), TEAM[e.p])
				shake = maxf(shake, 0.16)
			"crumble":
				drop[e.c] = 0.0

func _puck(id: int, c: Vector2i, owner: int) -> void:
	var o := Node3D.new()
	o.position = world(c)
	match_root.add_child(o)
	var col: Color = TEAM[owner]
	Shapes.put(o, Shapes.tube(0.3, 0.37, 0.16), Shapes.mat(Color("34305e"), true), Vector3(0, 0.09, 0))
	Shapes.put(o, Shapes.tube(0.25, 0.3, 0.08), Shapes.mat(col, true), Vector3(0, 0.2, 0))
	for i in 3:
		Shapes.put(o, Shapes.ring(0.1, 0.19 - i * 0.02), Shapes.mat(Color("ff8a4c")), Vector3(0, 0.29 + i * 0.09, 0))
	var orb := Shapes.put(o, Shapes.ball(0.15), Shapes.glow(Color("ffe45c")), Vector3(0, 0.62, 0))
	orb.name = "orb"
	pucks[id] = {"n": o, "orb": orb, "t": 0.0}

func _unpuck(id: int) -> void:
	if pucks.has(id):
		pucks[id].n.queue_free()
		pucks.erase(id)

func _strike(c: Vector2i, dir: int) -> void:
	flash[c] = 0.26
	var n := 2 if dir < 0 else 1
	for i in n:
		var b := bolts[bolt_i]
		bolt_t[bolt_i] = 0.24
		bolt_i = (bolt_i + 1) % bolts.size()
		b.mesh = bolt_meshes[randi() % 4]
		b.position = world(c)
		b.rotation.y = -PI / 2.0 * (i if dir < 0 else dir)
		b.visible = true

func _process(dt: float) -> void:
	time += dt
	for i in bolts.size():
		if bolt_t[i] > 0.0:
			bolt_t[i] -= dt
			bolts[i].visible = bolt_t[i] > 0.0
			if randf() < 0.35:
				bolts[i].mesh = bolt_meshes[randi() % 4]
	clouds.position.x = sin(time * 0.05) * 2.5
	if sim == null:
		return
	var a := Engine.get_physics_interpolation_fraction()
	for i in 4:
		var h := heroes[i]
		if h.mode != "out":
			var arc := 0.0
			h.position = world(prev[i].lerp(cur[i], a), arc)
		h.animate(dt)
	for id in pucks:
		var p: Dictionary = pucks[id]
		p.t += dt
		var k := clampf(p.t / (Sim.FUSE / 30.0), 0, 1)
		var pulse := absf(sin(p.t * (5.0 + 16.0 * k * k)))
		p.n.scale = Vector3.ONE * minf(1.0, p.t * 9.0) * (1.0 + pulse * 0.08 * k)
		p.orb.scale = Vector3.ONE * (0.75 + 0.6 * k + pulse * 0.25)
		p.orb.material_override.albedo_color = Color("ffe45c").lerp(Color.WHITE, pulse * k)
	for c in flash.keys():
		flash[c] -= dt
		if flash[c] <= 0.0:
			flash.erase(c)
	for c in drop:
		drop[c] += dt
	_tiles(dt)
	_lanes()
	shake = move_toward(shake, 0.0, dt * 0.45)
	cam.position = cam_base + cam.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake

func _tiles(_dt: float) -> void:
	for y in Sim.H:
		for x in Sim.W:
			var c := Vector2i(x, y)
			var i := y * Sim.W + x
			var pos := world(c, -0.17)
			var s := 1.0
			var col := FLOOR_A if (x + y) % 2 == 0 else FLOOR_B
			var base := Color("7a4a5e")
			if sim.at(c) == Sim.VOID:
				if drop.has(c):
					var t: float = drop[c]
					pos.y -= 14.0 * t * t
					s = clampf(1.0 - t * 0.7, 0.0, 1.0)
					col = Color("e0564f")
				else:
					s = 0.0
			elif sim.warn.has(c):
				var left: float = (sim.warn[c] - sim.tick) / 90.0
				var f := 0.5 + 0.5 * sin(time * (8.0 + 12.0 * (1.0 - left)))
				col = Color("ffa23d").lerp(Color("ff4a3d"), f)
				pos.x += sin(time * 55.0 + i) * 0.025
				pos.y -= 0.04 * f
			var b := Basis().scaled(Vector3.ONE * maxf(s, 0.0001))
			tiles.multimesh.set_instance_transform(i, Transform3D(b, pos))
			tiles.multimesh.set_instance_color(i, _lin(col))
			roots.multimesh.set_instance_transform(i, Transform3D(b, pos + Vector3(0, -0.6 * s, 0)))
			roots.multimesh.set_instance_color(i, _lin(base))
			var w := match_root.get_node_or_null("w%d_%d" % [x, y])
			if w:
				w.position = pos + Vector3(0, 0.17, 0)
				w.visible = s > 0.01

## Зона удара видна заранее: светлая - толкнёт, красная - выбросит в пропасть.
func _lanes() -> void:
	var n := 0
	var m := 0
	for d in sim.devices:
		var k := 1.0 - float(d.fuse) / Sim.FUSE
		var al := 0.42 + 0.35 * k + 0.12 * sin(time * (6 + 14 * k))
		for dir in 4:
			var a := sim.arm(d.c, dir)
			var col: Color = DEADLY if a.lethal else SAFE
			for c: Vector2i in a.cells:
				if sim.at(c) != Sim.VOID and n < 120:
					lanes.multimesh.set_instance_transform(n, Transform3D(Basis(), world(c, 0.012 + n * 0.0002)))
					lanes.multimesh.set_instance_color(n, _lin(Color(col, minf(1.0, al + 0.3) if a.lethal else al * 0.65)))
					n += 1
			if not a.wall and m < 40:
				var slide := fmod(time * 1.6, 1.0)
				var pos := world(a.land, 0.07)
				var dd := Sim.DIRS[dir]
				pos += Vector3(dd.x, 0, dd.y) * (slide * 0.3 - 0.3)
				marks.multimesh.set_instance_transform(m, Transform3D(Basis(Vector3.UP, -PI / 2.0 * dir), pos))
				marks.multimesh.set_instance_color(m, _lin(Color(col, (0.55 + 0.45 * k) * (1.0 - slide * 0.5))))
				m += 1
	for c: Vector2i in flash.keys():
		if sim.at(c) == Sim.FLOOR and n < 120:
			lanes.multimesh.set_instance_transform(n, Transform3D(Basis(), world(c, 0.05)))
			lanes.multimesh.set_instance_color(n, _lin(Color(Color("ffd21f"), minf(1.0, flash[c] * 6.0))))
			n += 1
	lanes.multimesh.visible_instance_count = n
	marks.multimesh.visible_instance_count = m

## Вписать арену в прямоугольник экрана (доли 0..1).
func fit(area: Rect2, view: Vector2) -> void:
	var pitch := deg_to_rad(-62.0 if view.y > view.x else -52.0)
	cam.basis = Basis(Vector3.RIGHT, pitch)
	var dist := 30.0
	var target := Vector3.ZERO
	for step in 14:
		cam.position = target + cam.basis.z * dist
		cam.far = dist + 60.0
		var r := Rect2()
		var first := true
		for x in [-6.5, 6.5]:
			for z in [-5.6, 5.6]:
				for y in [-0.2, 1.0]:
					var s := cam.unproject_position(Vector3(x, y, z)) / view
					if first:
						r = Rect2(s, Vector2.ZERO)
						first = false
					else:
						r = r.expand(s)
		dist *= lerpf(1.0, maxf(r.size.x / area.size.x, r.size.y / area.size.y), 0.8)
		var off := r.get_center() - area.get_center()
		var h := 2.0 * dist * tan(deg_to_rad(cam.fov) / 2.0)
		target += cam.basis.x * off.x * h * view.x / view.y - cam.basis.y * off.y * h
	cam_base = target + cam.basis.z * dist
	cam.position = cam_base
