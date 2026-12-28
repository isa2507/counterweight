class_name View
extends Node3D
## Рисует состояние Sim. Ничего не решает.

const SAFE := Color("a4fff0")
const DEADLY := Color("ff2f4e")
var cam := Camera3D.new()
var sun: DirectionalLight3D
var arena := Arena.new()
var fx := Effects.new()
var heroes: Array[Hero] = []
var looks: Array = Wardrobe.TEAM
var team: Array[Color] = []      # цвета игроков в этом матче
var coils := {}
var coil_mats: Array[ShaderMaterial] = []
var flash := {}                  # клетка -> [сколько ещё светится, цвет]
var prev: Array[Vector2] = []
var cur: Array[Vector2] = []
var step_t: Array[float] = [0.0, 0.0, 0.0, 0.0]
var me := -1
var marker := true
var shake := 0.0
var time := 0.0
var sim: Sim
var cam_base := Vector3.ZERO
var cam_dist := 40.0
var cam_size := 12.0
var match_root: Node3D

static func world(c: Vector2, y := 0.0) -> Vector3:
	return Arena.world(c, y)

func _ready() -> void:
	sun = Studio.light(self, Color("5ec3f0"), false)   # тени рисованные: дешевле и читаются чище
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL   # без перспективы: поле как нарисованное
	add_child(cam)
	add_child(arena)
	add_child(fx)

func start(s: Sim, player: int, skins := {}) -> void:
	sim = s
	me = player
	if match_root:
		match_root.queue_free()
	match_root = Node3D.new()
	add_child(match_root)
	heroes.clear()
	coils.clear()
	flash.clear()
	prev.clear()
	cur.clear()
	team.clear()
	coil_mats.clear()
	arena.build(s, skins)
	fx.clear()
	for i in 4:
		team.append(Wardrobe.COLORS[looks[i].color][0])
		coil_mats.append(_coil_mat(looks[i].color))
		var h := Hero.new()
		match_root.add_child(h)
		h.dress(looks[i])
		heroes.append(h)
		var p := s.players[i]
		var v := Vector2(p.x, p.y) / Sim.U
		prev.append(v)
		cur.append(v)
		h.yaw = _yaw(p.face)
		h.spin.rotation.y = h.yaw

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
		# отброшенный летит спиной вперёд, лицом к катушке
		if p.state != Sim.OUT:
			h.yaw = _yaw(p.face) + (PI if p.state in [Sim.FLY, Sim.STUNNED] else 0.0)
		h.set_mode(["walk", "fly", "stun", "out"][p.state])
	for e: Dictionary in sim.events:
		match e.e:
			"place":
				_coil(e.id, e.c, e.p)
				heroes[e.p].shot("place")
				fx.puffs(world(e.c), 4, 1.0, 0.36)
			"boom":
				_uncoil(e.id)
				fx.boom(world(e.c), team[e.p])
				shake = maxf(shake, 0.06)
			"lost":
				_uncoil(e.id)
			"zap":
				_strike(e.c, e.d, e.p)
			"push":
				heroes[e.p].flash = 1.0
			"slam":
				var d := Sim.DIRS[sim.players[e.p].face]
				fx.slam(world(cur[e.p]), Vector3(d.x, 0, d.y))
				shake = maxf(shake, 0.12)
			"land":
				fx.landing(world(cur[e.p]))
			"fall":
				fx.fall(world(cur[e.p], 0.3), team[e.p])
				shake = maxf(shake, 0.16)
			"crumble":
				arena.crumble(e.c)
				fx.crumble(world(e.c))

func _coil_mat(color: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/shaders/hero.gdshader")
	m.next_pass = Studio.ink(true)
	m.set_shader_parameter("flat_z", 0.05)
	m.set_shader_parameter("lift", 0.42)
	Hero.paint(m, {"color": color, "skin": 0, "hair_c": 0}, 0.5)
	return m

func _coil(id: int, c: Vector2i, owner: int) -> void:
	var o := Node3D.new()
	o.position = world(c)
	match_root.add_child(o)
	var body := MeshInstance3D.new()
	body.mesh = Assets.mesh("arena", "coil")
	body.material_override = coil_mats[owner]
	body.rotation.y = 0.5
	o.add_child(body)
	var orb := MeshInstance3D.new()
	orb.mesh = Assets.mesh("arena", "orb")
	# шар рисуется на той же глубине, что и катушка: лапы обнимают его спереди
	var om: ShaderMaterial = coil_mats[owner].duplicate()
	om.next_pass = om.next_pass.duplicate()
	for m: ShaderMaterial in [om, om.next_pass]:
		m.set_shader_parameter("lift", -0.104)
	orb.material_override = om
	orb.position.y = 0.70
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.add_child(orb)
	coils[id] = {"n": o, "orb": orb, "t": 0.0, "col": team[owner]}

func _uncoil(id: int) -> void:
	if coils.has(id):
		coils[id].n.queue_free()
		coils.erase(id)

func _strike(c: Vector2i, dir: int, owner: int) -> void:
	var col := team[owner].lerp(Color("ffe45c"), 0.45)
	flash[c] = [0.28, col]
	if dir < 0 or dir % 2 == 0:
		fx.zap(world(c), false, col, float(owner) + c.y * 0.37)
	if dir < 0 or dir % 2 == 1:
		fx.zap(world(c), true, col, float(owner) + c.x * 0.53)

func _process(dt: float) -> void:
	time += dt
	if sim == null:
		return
	var a := Engine.get_physics_interpolation_fraction()
	fx.begin_marks()
	for i in 4:
		_hero(i, a, dt)
	for id: int in coils:
		_animate_coil(coils[id], dt)
	for c: Vector2i in flash.keys():
		flash[c][0] -= dt
		if flash[c][0] <= 0.0:
			flash.erase(c)
	_lanes()
	shake = move_toward(shake, 0.0, dt * 0.45)
	cam.position = cam_base + cam.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake

func _hero(i: int, a: float, dt: float) -> void:
	var h := heroes[i]
	var p := sim.players[i]
	if h.mode != "out":
		var y := 0.0
		if p.state == Sim.FLY:
			var k := clampf((p.t + a) / p.dur, 0.0, 1.0)
			y = 0.16 * p.dur / Sim.FLY_STEP * 4.0 * k * (1.0 - k) * (0.6 if p.slam else 1.0)
		h.position = world(prev[i].lerp(cur[i], a), y)
		var own := 1.0 if i == me else 0.0
		fx.mark(4, world(prev[i].lerp(cur[i], a), 0.02), 0.0, 0.80, Color(0.05, 0.10, 0.10))
		fx.mark(2, world(prev[i].lerp(cur[i], a), 0.03), 0.0, 1.06 if own else 0.94, team[i].lerp(Color.WHITE, 0.15), own, 0.0, 0.95 if own else 0.7)
	h.animate(dt)
	if h.mode == "walk" and p.moving:
		step_t[i] -= dt
		if step_t[i] < 0.0:
			step_t[i] = 0.17
			fx.add(Effects.PUFF, h.position + Vector3(randf_range(-0.1, 0.1), 0.08, randf_range(-0.1, 0.1)), Vector3(0, 0.5, 0), 0.38, 0.14, 0.34, Color(1, 1, 1, 0.75), 0.2)
	elif h.mode == "stun":
		for k in 3:
			var g := time * 5.0 + k * TAU / 3.0
			fx.sprite(Effects.STAR, h.position + Vector3(cos(g) * 0.46, 1.50 + 0.14 * sin(g), -0.75), 0.24, Color.WHITE, 1.0, 0.0, g)
	elif h.mode == "fly" and randf() < dt * 30.0:
		fx.add(Effects.SPARK, h.position + Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 0.9), randf_range(-0.3, 0.3)), Vector3.ZERO, 0.22, 0.34, 0.05, Color("fff3a0"), 0.0, 0.8)
	if i == me and h.mode != "out" and sim.tick < 90 and marker:
		fx.sprite(Effects.LEAF, h.position + Vector3(0, 1.85 + 0.09 * sin(time * 6.0), 0), 0.36, team[i].lerp(Color.WHITE, 0.25))

func _animate_coil(c: Dictionary, dt: float) -> void:
	c.t += dt
	var k := clampf(c.t / (Sim.FUSE / float(Sim.TPS)), 0, 1)
	var pulse := absf(sin(c.t * (5.0 + 16.0 * k * k)))
	var pop := minf(1.0, c.t * 7.0)
	pop = pop * (1.0 + 0.45 * sin(pop * PI))               # пружинит при установке
	c.n.scale = Vector3(1.0 + pulse * 0.06 * k, pop * (1.0 + pulse * 0.10 * k), 1.0 + pulse * 0.06 * k)
	c.orb.scale = Vector3.ONE * (0.92 + 0.22 * k + pulse * 0.10)
	c.orb.position.y = 0.70 + 0.04 * k
	fx.sprite(Effects.GLOW, c.n.position + Vector3(0, 0.72, 0), 1.0 + 0.9 * k + 0.5 * pulse, Color("ffe066").lerp(Color.WHITE, k * pulse), 0.55 + 0.35 * pulse, 1.0)
	if randf() < dt * (3.0 + 16.0 * k):
		fx.add(Effects.SPARK, c.n.position + Vector3(randf_range(-0.2, 0.2), randf_range(0.5, 0.95), randf_range(-0.2, 0.2)), Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), 0.22, 0.26, 0.04, Color("fff3a0"), 0.0, 0.8)

## Зона удара видна заранее: светлая - толкнёт, красная - выбросит в пропасть.
func _lanes() -> void:
	for d in sim.devices:
		var k := 1.0 - float(d.fuse) / Sim.FUSE
		var al := 0.70 + 0.22 * k + 0.08 * sin(time * (6 + 14 * k))
		for dir in 4:
			var a := sim.arm(d.c, dir)
			var col: Color = DEADLY if a.lethal else SAFE
			var i := 0
			for c: Vector2i in a.cells:
				if sim.at(c) != Sim.VOID:
					fx.mark(0, world(c, 0.018), -PI / 2.0 * dir, 1.0, col, 1.0 if a.lethal else 0.0, i, al if a.lethal else al * 0.85)
				i += 1
			if not a.wall:
				fx.mark(1, world(a.land, 0.05), 0.0, 1.05, col, 1.0 if a.lethal else 0.0, 0.0, al)
	for c: Vector2i in flash:
		if sim.at(c) == Sim.FLOOR:
			fx.mark(3, world(c, 0.06), 0.0, 1.0, flash[c][1], 0.0, 0.0, minf(1.0, flash[c][0] * 5.0))

## Дальности камеры и теней под расстояние до сцены: так тени остаются чёткими.
func depth(d: float) -> void:
	cam.near = 5.0
	cam.far = d + 45.0
	sun.directional_shadow_max_distance = d + 12.0
	arena.sky_mat.set_shader_parameter("depth", cam.far * 0.98)

## Вписать арену в прямоугольник экрана (доли 0..1). half - половина поля в клетках.
func fit(area: Rect2, view: Vector2, half := Vector2(6.5, 5.5)) -> void:
	cam.basis = Basis(Vector3.RIGHT, deg_to_rad(-Arena.PITCH))
	var w := half.x * 2.0
	var h := half.y * 2.0 + 0.78                          # запас: сверху рост предметов, снизу толщина плиты
	# cam.size - высота кадра в клетках
	cam_size = maxf(h / area.size.y, w / area.size.x * view.y / view.x)
	var off := area.get_center() - Vector2(0.5, 0.5)
	cam_base = cam.basis.z * cam_dist - cam.basis.x * off.x * cam_size * view.x / view.y + cam.basis.y * (off.y * cam_size + 0.17)
	cam.position = cam_base
	cam.size = cam_size
	depth(cam_dist)
