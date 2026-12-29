class_name FightView
extends Node3D
## Рисует бой по состоянию Fight. На правила не влияет: замирание при попадании, дуга полёта
## и подпрыгивание плит существуют только на экране.

const DEEP := FightArt.DEEP
const W := Fight.W
const H := Fight.H
const HOT := Color("ff8a2e")
const COLD := Color("9fe4ff")
const SINP := 0.788010754
const COSP := 0.615661475

var sim: Fight
var me := 0
var team: Array[Color] = []
var fx := FightFx.new()
var cam := Camera3D.new()
var sky: ShaderMaterial
var heroes: Array[Fighter] = []
var who: Array = []               # состояние показа каждого игрока
var prev: Array[Vector2] = []
var cur: Array[Vector2] = []
var floors: Array[MultiMesh] = []
var crates: Array[MultiMesh] = []
var broken: Array[MultiMesh] = []
var walls: MultiMesh
var coils: MultiMesh
var things: Array[MultiMesh] = []
var shades: MultiMesh
var field: ImageTexture
var field_img: Image
var tiles: Array = []             # на каждую клетку: [вид плиты, номер в нём]
var heat_x := PackedFloat32Array()
var heat_y := PackedFloat32Array()
var white := PackedFloat32Array()
var hop: Dictionary = {}          # клетка -> [возраст, размах]
var drop: Dictionary = {}         # клетка -> возраст падения плиты
var jolt: Dictionary = {}         # клетка -> [возраст, направление]: тряска ящика или изолятора
var bits: Array = []              # разбитые ящики: [клетка, возраст, направление, вид, зерно]
var fronts: Array = []            # волны: [клетка, направление, клеток, возраст в тиках, сила]
var lamps: Array = []             # вспышки: [место, сила, угасание]
var lights: Array = []            # всё, что светит в этом кадре: [место, сила]
var born: Dictionary = {}         # когда появилась вещь: катушка или усиление
var kick := Vector2.ZERO
var kick_v := Vector2.ZERO
var strike := Vector3.ZERO
var anchor := Vector2.ZERO        # куда смотрит камера, в клетках от середины поля
var zoom := 0.0
var aim := true                   # показывать, куда улечу
var time := 0.0

func _ready() -> void:
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees.x = -FightArt.PITCH
	cam.near = 1.0
	cam.far = 200.0
	cam.size = 10.0
	sky = FightArt.material("sky", {"sky": "sky"}, -10)
	var s := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(44, 30)
	s.mesh = q
	s.material_override = sky
	s.position.z = -150
	cam.add_child(s)
	var tex := {"color_tex": "color", "light_tex": "light"}
	var baked := {"color_tex": "color", "light_tex": "light", "glow_tex": "glow"}
	var fm := FightArt.material("floor", tex)
	for i in 6:
		floors.append(FightArt.batch(self, FightArt.mesh("floor%d%d" % [i / 2, i % 2]), 60, fm))
	var bm := FightArt.material("baked", baked)
	for i in 3:
		crates.append(FightArt.batch(self, FightArt.mesh("crate%d" % i), 30, bm))
		var m := FightArt.material("broken", {"color_tex": "color"})
		m.set_shader_parameter("mid", FightArt.middles("broken%d" % i))
		broken.append(FightArt.batch(self, FightArt.mesh("broken%d" % i), 12, m))
		things.append(FightArt.batch(self, FightArt.mesh("item%d" % i), 16, bm))
	walls = FightArt.batch(self, FightArt.mesh("wall"), 30, bm)
	coils = FightArt.batch(self, FightArt.mesh("coil"), 16, bm)
	var r: Array = FightArt.doc().shadow
	var plane := FightArt.flat(r[2], r[3] * DEEP)
	plane.center_offset = Vector3(r[0] + r[2] / 2, 0, -(r[1] + r[3] / 2) * DEEP)
	var sm := FightArt.material("shade", {"shade_tex": "shade"})
	field_img = Image.create(W, H, false, Image.FORMAT_L8)
	field = ImageTexture.create_from_image(field_img)
	sm.set_shader_parameter("field", field)
	sm.set_shader_parameter("cells", Vector2(W, H))
	shades = FightArt.batch(self, plane, 90, sm)
	add_child(fx)
	fx.set_process(false)                      # порядок кадра задаём сами
	for i in Fight.PLAYERS:
		var h := Fighter.new(i)
		add_child(h)
		heroes.append(h)
		team.append(Color(Fighter.TEAM[i].color[0]))

func start(s: Fight, player := 0) -> void:
	sim = s
	me = player
	fx.clear()
	for a in [hop, drop, jolt, bits, fronts, lamps, born, tiles, who, prev, cur]:
		a.clear()
	heat_x.resize(W * H); heat_y.resize(W * H); white.resize(W * H)
	heat_x.fill(0.0); heat_y.fill(0.0); white.fill(0.0)
	var n := [0, 0, 0, 0, 0, 0]
	for y in H:
		for x in W:
			var k := (absi(x * 7 + y * 13 + x * y * 5) % 3) * 2 + (x + y) % 2
			tiles.append([k, n[k]])
			n[k] += 1
	for i in 6:
		floors[i].visible_instance_count = n[i]
	_field()
	for i in Fight.PLAYERS:
		var p := sim.players[i]
		var c := Vector2(p.x, p.y) / Fight.U
		prev.append(c)
		cur.append(c)
		who.append({"hold": 0.0, "from": Vector3.ZERO, "catch": 9.0, "sq": 9.0, "sq_k": 0.0, "arc": 0.0, "dist": 0, "roll": 0.0, "axis": Vector3.RIGHT, "out": 0.0, "u": 0.0, "dir": Vector2i.ZERO, "trail": 0.0, "low": false, "win": false})
		var h := heroes[i]
		h.visible = p.state != Fight.OUT
		h.scale = Vector3.ONE
		h.yaw = _yaw(p.face)
		h.spin.rotation.y = h.yaw
		h.set_mode("walk")
		h.moving = false
		h.flash = 0.0

func _field() -> void:
	for y in H:
		for x in W:
			field_img.set_pixel(x, y, Color.BLACK if sim.at(Vector2i(x, y)) == Fight.VOID else Color.WHITE)
	field.update(field_img)

static func at(c: Vector2, y := 0.0) -> Vector3:
	return Vector3(c.x - (W - 1) / 2.0, y, (c.y - (H - 1) / 2.0) * DEEP)

static func way(d: Vector2i) -> Vector3:
	return Vector3(d.x, 0, d.y * DEEP)

func _yaw(d: int) -> float:
	return [PI / 2, 0.0, -PI / 2, PI][d]

static func mark_yaw(d: Vector2i) -> float:
	return atan2(-d.y, d.x)

## Поставить поле в прямоугольник экрана (доли 0..1). half - видимый кусок поля в клетках от середины.
func fit(area: Rect2, view: Vector2, need := Vector2(W, H)) -> void:
	var asp := view.x / view.y
	var tall := maxf((need.y + 1.7) / area.size.y, (need.x + 0.3) / (area.size.x * asp))
	cam.size = tall
	var mid := area.get_center() - Vector2(0.5, 0.5)
	zoom = tall
	cam.set_meta("off", Vector2(-mid.x * tall * asp, mid.y * tall + 0.12))

# ---------- события ----------
func sync() -> void:
	for i in Fight.PLAYERS:
		var p := sim.players[i]
		prev[i] = cur[i]
		cur[i] = Vector2(p.x, p.y) / Fight.U
	for e: Dictionary in sim.events:
		match e.e:
			"place":
				born[e.id] = time
				heroes[e.p].shot("place")
			"boom": _boom(e)
			"zap": _wave_in(e)
			"break": _crate(e)
			"item":
				born[e.c] = time
			"pick":
				fx.shock(at(e.c), 0.3, 1.3, 0.3, [Color("5ff0ff"), Color("ffcb4a"), Color("ff6f88")][e.kind])
				fx.sparks(at(e.c, 0.5), 6, 1.4, 3.0, Color("fff0c0"))
			"push", "relay": _hit(e)
			"land": _landed(e.p)
			"slam": _slammed(e)
			"fall": _fell(e)
			"crumble":
				drop[e.c] = 0.0
				_field()
				fx.dust(at(e.c), 3, 0.9, 0.7)
				for i in 3:
					fx.add(FightFx.STONE, at(e.c) + Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4)), fx._around(0.6, 0.8), 0.8, 0.26, 0.10, Color.WHITE, 12.0)
			"over":
				if e.winner >= 0:
					who[e.winner].win = true

func _boom(e: Dictionary) -> void:
	var c := Vector2(e.c)
	var pos := at(c, 0.35)
	born.erase(e.id)
	for d in 4:
		fronts.append([e.c, Fight.DIRS[d], sim.lane(e.c, d).size(), 0.0, e.force])
	lamps.append([pos, 1.5, 5.0])
	hop[e.c] = [0.0, -0.10]
	white[e.c.y * W + e.c.x] = 1.3
	fx.scar(at(c))
	fx.add(FightFx.GLOW, pos, Vector3.ZERO, 0.26, 4.2, 1.4, Color("bfeaff"), 0.0, 1.0)
	fx.add(FightFx.HIT, pos, Vector3.ZERO, 0.11, 1.2, 2.0, Color.WHITE, 0.0, 0.5)
	fx.sparks(pos, 14, 4.6, 4.2, Color("d8f4ff"))
	fx.dust(at(c), 6, 2.2, 0.75)
	for i in 5:                                  # медь и чугун от самой катушки
		fx.add(FightFx.STONE, pos, fx._around(2.8, 5.0), randf_range(0.5, 0.8), 0.20, 0.12, Color("ffb27a"), 15.0)
	_shake(Vector2(randf_range(-1, 1), 1.0).normalized(), 0.05)

func _wave_in(e: Dictionary) -> void:
	if e.d < 0 or sim.at(e.c) == Fight.VOID:
		return
	var i: int = e.c.y * W + e.c.x
	white[i] = 1.2
	if Fight.DIRS[e.d].x != 0: heat_x[i] = 1.6
	else: heat_y[i] = 1.6
	hop[e.c] = [0.0, 0.10 + 0.035 * e.k]          # к концу пути волна быстрее и бьёт сильнее
	fx.dust(at(e.c), 2, 1.0, 0.45 + 0.08 * e.k, way(Fight.DIRS[e.d]) * 1.6)
	if e.k > 1:
		fx.add(FightFx.STONE, at(e.c, 0.1), fx._around(0.9, 3.0) + way(Fight.DIRS[e.d]) * 1.5, 0.5, 0.15, 0.08, Color.WHITE, 14.0)

func _crate(e: Dictionary) -> void:
	bits.append([e.c, 0.0, Fight.DIRS[e.d], _kind(e.c), randf()])
	hop[e.c] = [0.0, 0.10]
	lamps.append([at(e.c, 0.4), 0.7, 6.0])
	fx.dust(at(e.c, 0.2), 5, 1.6, 0.8, way(Fight.DIRS[e.d]) * 1.2)
	for i in 7:
		fx.add(FightFx.WOOD, at(e.c, 0.45), fx._around(2.0, 4.4) + way(Fight.DIRS[e.d]) * randf_range(0.5, 2.5), randf_range(0.5, 0.9), randf_range(0.16, 0.30), 0.10, Color.WHITE, 15.0)
	_shake(Vector2(Fight.DIRS[e.d]), 0.03)

func _kind(c: Vector2i) -> int:
	return absi(c.x * 5 + c.y * 3) % 3

func _hit(e: Dictionary) -> void:
	var w: Dictionary = who[e.p]
	var h := heroes[e.p]
	var d: Vector2i = Fight.DIRS[e.d]
	w.from = h.position
	w.hold = 0.12 if e.lethal else 0.075
	w.catch = 0.0
	w.dir = d
	w.dist = e.dist
	w.low = false
	w.arc = 0.42 + 0.27 * minf(e.dist, 5.0) + (0.35 if e.lethal else 0.0)
	w.roll = TAU if e.dist >= 4 or e.lethal else (0.0 if e.dist < 2 else -0.9)
	w.axis = Vector3(d.y, 0, -d.x)
	h.flash = 1.4
	h.yaw = _yaw((e.d + 2) % 4)
	h.spin.rotation.y = h.yaw
	h.spark = Vector4(-d.x, d.y, 0.2, 2.2)
	h.set_mode("fly")
	var pos := h.position + Vector3(0, 0.55, 0)
	var big: float = 1.0 + 0.16 * e.dist
	fx.add(FightFx.HIT, pos, Vector3.ZERO, 0.13, 1.0 * big, 1.9 * big, Color("fff6d8"), 0.0, 0.3)
	fx.add(FightFx.GLOW, pos, Vector3.ZERO, 0.22, 2.6 * big, 1.0, COLD if e.e == "push" else Color("ffd27a"), 0.0, 1.0)
	fx.sparks(pos, 8 + e.dist * 2, 1.8, 2.0, Color("e6f8ff"), way(d) * (3.0 + e.dist))
	fx.shock(at(Vector2(e.from)), 0.4, 1.5 + 0.25 * e.dist, 0.28, Color(1, 1, 1, 0.8))
	fx.dust(at(Vector2(e.from)), 3 + e.dist, 1.3, 0.6, way(d) * -1.0)
	if e.e == "relay":                          # тот, кто врезался, встаёт как вкопанный
		var s: int = e.src
		who[s].catch = 0.0
		who[s].from = heroes[s].position
		who[s].hold = 0.06
		who[s].sq = 0.0
		who[s].sq_k = 0.8
		heroes[s].shot("land")
		heroes[s].flash = 0.7
	_shake(Vector2(d), (0.16 if e.lethal else 0.05 + 0.018 * e.dist) * (1.0 if e.p == me or e.by == me else 0.6))

func _landed(i: int) -> void:
	var w: Dictionary = who[i]
	var c := Vector2i(cur[i].round())
	w.sq = 0.0
	w.sq_k = 0.5 + 0.12 * w.dist
	w.u = 0.0
	hop[c] = [0.0, -0.07 - 0.015 * w.dist]
	heroes[i].shot("land")
	fx.dust(at(cur[i]), 5 + w.dist, 1.7, 0.6, way(w.dir) * 1.0)
	fx.shock(at(cur[i]), 0.4, 1.3 + 0.12 * w.dist, 0.26, Color(0.8, 0.86, 1.0, 0.7))
	_shake(Vector2(0, 1), 0.018 * w.dist)

func _slammed(e: Dictionary) -> void:
	var w: Dictionary = who[e.p]
	var d: Vector2i = Fight.DIRS[e.d]
	w.sq = 0.0
	w.sq_k = 1.3
	w.u = 0.0
	jolt[e.c] = [0.0, d]
	var pos := at(cur[e.p], 0.6) + way(d) * 0.4
	heroes[e.p].flash = 0.8
	heroes[e.p].shot("slam")
	fx.add(FightFx.HIT, pos, Vector3.ZERO, 0.14, 1.0, 1.8, Color("ffe9b0"), 0.0, 0.3)
	fx.sparks(pos, 9, 2.4, 3.0, Color("ffe2a0"), way(d) * -2.0)
	fx.dust(at(cur[e.p]), 6, 1.6, 0.6)
	_shake(Vector2(d), 0.14)

func _fell(e: Dictionary) -> void:
	var w: Dictionary = who[e.p]
	w.out = 0.0
	heroes[e.p].set_mode("out")
	if e.by >= 0:
		fx.shock(at(cur[e.p]), 0.6, 3.2, 0.4, team[e.p].lerp(Color.WHITE, 0.35))
		_shake(Vector2(w.dir), 0.10)

func _shake(d: Vector2, k: float) -> void:
	kick_v += Vector2(d.x, -d.y) * k * 30.0

# ---------- кадр ----------
func _process(dt: float) -> void:
	if sim == null:
		return
	time += dt
	var frac := Engine.get_physics_interpolation_fraction()
	_waves(dt)
	_heat(dt)
	_board(dt)
	_objects(dt, frac)
	_lanes(frac)
	for i in Fight.PLAYERS:
		_hero(i, dt, frac)
	fx._flush(dt)
	kick_v += (-kick * 900.0 - kick_v * 34.0) * minf(dt, 0.02)
	kick += kick_v * minf(dt, 0.02)
	var off: Vector2 = cam.get_meta("off", Vector2.ZERO) + anchor + kick
	cam.size = zoom
	cam.position = Vector3(off.x, 0, 0) + Vector3(0, COSP, -SINP) * off.y + Vector3(0, SINP, COSP) * 60.0
	strike.z = move_toward(strike.z, 0.0, dt * 2.2)
	sky.set_shader_parameter("strike", strike if fmod(time, 0.12) > 0.03 else strike * Vector3(1, 1, 0.4))

## Где сейчас гребень: место в клетках от катушки. Первая клетка медленно, дальше рывок.
func _run(t: float) -> float:
	var a: Array = sim.rules.wave
	if t < a[0]: return 0.25 + 0.75 * pow(t / a[0], 1.6)
	if t < a[1]: return 1.0 + (t - a[0]) / (a[1] - a[0])
	if t < a[2]: return 2.0 + (t - a[1]) / (a[2] - a[1])
	return 3.0 + (t - a[2]) * 0.5

func _waves(dt: float) -> void:
	lights.clear()
	for l: Array in lamps:
		l[1] -= dt * l[2] * maxf(l[1], 0.25)
	lamps = lamps.filter(func(l): return l[1] > 0.02)
	for l: Array in lamps:
		lights.append([l[0], l[1]])
	for f: Array in fronts:
		var was: float = f[3]
		f[3] += dt * Fight.TPS
		var s := _run(f[3])
		var stop: float = f[2] - (0.45 if f[2] < sim.rules.reach else -0.45)
		if was == 0.0 and f[2] > 0:
			fx.bolt(at(Vector2(f[0])), f[1], stop, f[4], Color("6fc4ff"))
		if s < stop:
			var speed := clampf(s / 3.0, 0.2, 1.0)
			var pos := at(Vector2(f[0]) + Vector2(f[1]) * s, 0.22)
			var y := mark_yaw(f[1])
			fx.mark(FightFx.CREST, pos, y, 1.25 + 0.55 * speed, Color("8fd8ff"), 0.0, 0.0, 0.75 + 0.25 * speed)
			fx.sprite(FightFx.GLOW, pos + Vector3(0, 0.15, 0), 1.5 + speed * 0.9, Color("9fdcff"), 0.75, 1.0)
			lights.append([pos, 0.55 + 0.55 * speed])
			if randf() < dt * 60.0:
				fx.sparks(pos, 2, 1.4, 2.2, Color("d8f4ff"), way(f[1]) * 6.0 * speed)
	fronts = fronts.filter(func(f): return _run(f[3]) < f[2] + 0.45 and f[2] > 0)

func _heat(dt: float) -> void:
	var cool := exp(-dt * 2.6)
	var fade := exp(-dt * 11.0)
	for i in W * H:
		heat_x[i] *= cool
		heat_y[i] *= cool
		white[i] *= fade
	for d in sim.devices:
		var k := _tension(d)
		for dir in 4:
			var row := Fight.DIRS[dir].x != 0
			var cells := sim.lane(d.c, dir)
			for n in cells.size():
				if sim.at(cells[n]) == Fight.CRATE:
					continue
				var i := cells[n].y * W + cells[n].x
				if row: heat_x[i] = maxf(heat_x[i], k)
				else: heat_y[i] = maxf(heat_y[i], k)
		var o := d.c.y * W + d.c.x
		heat_x[o] = maxf(heat_x[o], k)
		heat_y[o] = maxf(heat_y[o], k)

## Насколько катушка близка к разряду: 0.35 сразу после установки, 1.2 перед самым ударом.
func _tension(d: Fight.Device) -> float:
	if d.held:
		return 0.72 + 0.14 * sin(time * 16.0)
	var left: float = d.fuse - Engine.get_physics_interpolation_fraction()
	var u := clampf(1.0 - left / sim.rules.fuse, 0.0, 1.0)
	return lerpf(0.38, 0.85, u) + 0.16 * sin(time * lerpf(8.0, 34.0, u * u)) + (0.35 if left < 9 else 0.0)

func _board(dt: float) -> void:
	for k in hop.keys():
		hop[k][0] += dt
		if hop[k][0] > 0.5: hop.erase(k)
	for k in jolt.keys():
		jolt[k][0] += dt
		if jolt[k][0] > 0.5: jolt.erase(k)
	for k in drop.keys():
		drop[k] += dt
	for i in W * H:
		var c := Vector2i(i % W, i / W)
		var b := Basis()
		var y := _lift(c)
		var alarm := 0.0
		if sim.grid[i] == Fight.VOID:
			if not drop.has(c) or drop[c] > 1.0:
				b = Basis.from_scale(Vector3.ONE * 0.0001)
			else:
				var t: float = drop[c]
				y = -9.0 * t * t
				b = Basis(Vector3(sin(i * 3.1), 0, cos(i * 1.7)).normalized(), t * 1.6).scaled(Vector3.ONE * (1.0 - t * 0.6))
		elif sim.warn.has(c):
			alarm = 0.35 + 0.35 * sin(time * 11.0)
			y += sin(time * 60.0 + i) * 0.012
		elif hop.has(c):
			b = Basis(Vector3(0, 0, 1), sin(i * 2.3) * y * 0.8) * Basis(Vector3(1, 0, 0), cos(i * 1.3) * y * 0.8)
		var m: MultiMesh = floors[tiles[i][0]]
		m.set_instance_transform(tiles[i][1], Transform3D(b, at(Vector2(c), y)))
		m.set_instance_custom_data(tiles[i][1], Color(heat_x[i], heat_y[i], white[i], alarm))

func _lift(c: Vector2i) -> float:
	if not hop.has(c):
		return 0.0
	var t: float = hop[c][0]
	return hop[c][1] * sin(minf(t / 0.16, 1.0) * PI) if t < 0.16 else -hop[c][1] * 0.25 * sin((t - 0.16) / 0.34 * PI)

func _lit(p: Vector3) -> Color:
	var r := Color(0, 0, 0, 0)
	for l: Array in lights:
		var d: Vector3 = l[0] - p
		var q := 1.3 * float(l[1]) / (0.35 + d.x * d.x + d.z * d.z * 0.62)
		if q > 0.04:
			var n := 1.0 / maxf(0.3, absf(d.x) + absf(d.z) * 0.8)
			r.r += q * maxf(-d.x, 0.0) * n
			r.g += q * maxf(d.x, 0.0) * n
			r.b += q * maxf(d.z, 0.0) * n
	return r

func _objects(dt: float, frac: float) -> void:
	var n := [0, 0, 0]
	var wn := 0
	var sn := 0
	for i in W * H:
		var g := sim.grid[i]
		if g != Fight.CRATE and g != Fight.WALL:
			continue
		var c := Vector2i(i % W, i / W)
		var pos := at(Vector2(c), _lift(c))
		var b := Basis()
		if jolt.has(c):
			var t: float = jolt[c][0]
			var s: float = exp(-t * 9.0) * cos(t * 46.0) * 0.10
			pos += way(jolt[c][1]) * s
			b = Basis(Vector3(jolt[c][1].y, 0, -jolt[c][1].x), s * 0.9)
		var l := _lit(pos)
		if g == Fight.CRATE:
			var k := _kind(c)
			l.a = _threat(c)                       # след на крышке раскаляется, если ящик под ударом
			crates[k].set_instance_transform(n[k], Transform3D(b, pos))
			crates[k].set_instance_color(n[k], Color(1.0, 0.42, 0.10, 0.0))
			crates[k].set_instance_custom_data(n[k], l)
			n[k] += 1
		else:
			walls.set_instance_transform(wn, Transform3D(b, pos))
			walls.set_instance_color(wn, Color(0, 0, 0, 0))
			walls.set_instance_custom_data(wn, l)
			wn += 1
		_shade(sn, 0 if g == Fight.CRATE else 1, pos, 1.0, 0.0)
		sn += 1
	for k in 3:
		crates[k].visible_instance_count = n[k]
	walls.visible_instance_count = wn
	# катушки
	var m := 0
	for d in sim.devices:
		var age := time - float(born.get(d.id, -9.0))
		var in_ := clampf(age / 0.16, 0.0, 1.0)
		var k := _tension(d)
		var left := d.fuse - frac
		var sq := 0.05 * sin(time * (10.0 + 26.0 * k)) * k
		if left < 7 and not d.held:                # вдох перед ударом
			sq += 0.22 * (1.0 - left / 7.0)
		sq += 0.35 * exp(-age * 14.0) * cos(age * 40.0)
		var pos := at(Vector2(d.c), _lift(d.c) + 0.9 * (1.0 - in_) * (1.0 - in_))
		var l := _lit(pos)
		l.a = 0.22 + k * 0.75
		coils.set_instance_transform(m, Transform3D(Basis.from_scale(Vector3(1.0 + sq * 0.6, 1.0 - sq, 1.0 + sq * 0.6)), pos))
		var col := team[d.owner].srgb_to_linear().lerp(Color(1.0, 0.95, 0.85), clampf((k - 0.8) * 1.4, 0.0, 0.8))
		coils.set_instance_color(m, Color(col.r, col.g, col.b, 0.25 * clampf((k - 1.0) * 2.0, 0.0, 1.0)))
		coils.set_instance_custom_data(m, l)
		lights.append([pos + Vector3(0, 0.3, 0), 0.10 + 0.22 * maxf(0.0, k - 0.5)])
		fx.sprite(FightFx.GLOW, pos + Vector3(0, 0.72, 0), 0.8 + k * 0.7, team[d.owner].lerp(Color.WHITE, 0.3), 0.25 + 0.35 * k, 1.0)
		if randf() < dt * (4.0 + 26.0 * k * k):
			fx.add(FightFx.STREAK, pos + Vector3(0, 0.75, 0), fx._around(1.6, 1.6), 0.16, 0.5, 0.1, Color("e8f8ff"), 6.0, 0.95, 0.2)
		_shade(sn, 2, pos, 1.0, 0.0)
		sn += 1
		m += 1
	coils.visible_instance_count = m
	# усиления
	n = [0, 0, 0]
	for c: Vector2i in sim.items:
		var k: int = sim.items[c]
		var age := time - float(born.get(c, -9.0))
		var y := 0.10 + 0.05 * sin(time * 3.2 + c.x) + (1.5 * age * (1.0 - age / 0.42) * 2.2 if age < 0.42 else 0.0)
		var pos := at(Vector2(c), y + _lift(c))
		var s := minf(1.0, age / 0.12) * 1.06
		things[k].set_instance_transform(n[k], Transform3D(Basis(Vector3.UP, sin(time * 2.4 + c.y) * 0.16).scaled(Vector3.ONE * s), pos))
		things[k].set_instance_color(n[k], Color(0, 0, 0, 0.35 * exp(-age * 7.0)))
		things[k].set_instance_custom_data(n[k], _lit(pos) * Color(1, 1, 1, 0))
		n[k] += 1
		_shade(sn, 3, at(Vector2(c)), 0.85, 1.0)
		sn += 1
	for k in 3:
		things[k].visible_instance_count = n[k]
	# обломки
	n = [0, 0, 0]
	for q: Array in bits:
		q[1] += dt
		var k: int = q[3]
		if q[1] < 0.9 and n[k] < 12:
			broken[k].set_instance_transform(n[k], Transform3D(Basis(), at(Vector2(q[0]))))
			broken[k].set_instance_custom_data(n[k], Color(q[1], q[2].x, q[2].y, q[4]))
			n[k] += 1
	bits = bits.filter(func(q): return q[1] < 0.9)
	for k in 3:
		broken[k].visible_instance_count = n[k]
	shades.set_meta("n", sn)

## Насколько сильно раскалён ящик: он последний в линии какой-то катушки.
func _threat(c: Vector2i) -> float:
	var r := 0.0
	for d in sim.devices:
		if (c.x == d.c.x or c.y == d.c.y) and absi(c.x - d.c.x) + absi(c.y - d.c.y) <= sim.rules.reach:
			for dir in 4:
				if c in sim.lane(d.c, dir):
					r = maxf(r, _tension(d))
	return r * 1.5

func _shade(i: int, kind: int, pos: Vector3, power: float, soft: float) -> void:
	if i >= shades.instance_count:
		return
	shades.set_instance_transform(i, Transform3D(Basis(), Vector3(pos.x, 0.004 + i * 0.00004, pos.z)))
	shades.set_instance_custom_data(i, Color(kind, power, soft, 0))

func _lanes(_frac: float) -> void:
	for d in sim.devices:
		var k := _tension(d)
		for dir in 4:
			var cells := sim.lane(d.c, dir)
			for n in cells.size():
				if sim.at(cells[n]) != Fight.FLOOR:
					continue
				var arrows := ceili(sim.throw_from(n + 1, d.force) / 2.0)
				fx.mark(FightFx.LANE, at(Vector2(cells[n]), 0.02), mark_yaw(Fight.DIRS[dir]), 0.97, Color("ff7a18"), arrows, 1.1 + k, 0.55 + 0.45 * k)
	if aim and me >= 0:
		_forecast()

## Подсказка только себе: стоишь на опасной клетке - видно, куда отсюда улетишь.
func _forecast() -> void:
	var p := sim.players[me]
	if p.state != Fight.WALK:
		return
	var c := p.cell()
	var soon := 9999
	var hit := []
	for d in sim.devices:
		if d.c == c:
			continue
		for dir in 4:
			var cells := sim.lane(d.c, dir)
			var k := cells.find(c)
			if k >= 0 and d.fuse < soon:
				soon = d.fuse
				hit = [dir, sim.throw_from(k + 1, d.force)]
	if hit.is_empty():
		return
	var f := sim.flight(c, hit[0], hit[1])
	var n := absi(f.land.x - c.x) + absi(f.land.y - c.y)
	var col := Color("ff3b3b") if f.lethal else (Color("ffc04a") if f.slam else Color("8ff0ff"))
	for i in range(1, n * 2):
		fx.mark(FightFx.DOT, at(Vector2(c) + Vector2(Fight.DIRS[hit[0]]) * i * 0.5, 0.03), 0, 0.26, col, 0, 0, 0.85)
	fx.mark(FightFx.LAND, at(Vector2(f.land), 0.03), 0, 1.15, col, 1.0 if f.lethal else 0.0, 0, 1.0)

func _hero(i: int, dt: float, frac: float) -> void:
	var p := sim.players[i]
	var h := heroes[i]
	var w: Dictionary = who[i]
	var c := prev[i].lerp(cur[i], frac) if p.state != Fight.OUT else cur[i]
	var pos := at(c, _lift(p.cell()))
	var roll := 0.0
	var size := 1.0
	h.charges = maxi(0, sim.coils(p) - p.devices)
	h.moving = p.moving
	match p.state:
		Fight.WALK:
			h.set_mode("win" if w.win else "walk")
			h.yaw = _yaw(p.face) if not w.win else 0.0
		Fight.STUNNED: h.set_mode("stun")
		Fight.FLY:
			w.u = clampf((p.t + frac) / maxf(1, p.dur), 0.0, 1.0)
			pos.y = 4.0 * w.arc * w.u * (1.0 - w.u)
			roll = w.roll * w.u if w.roll > 2.0 else w.roll * sin(w.u * PI)
			w.trail += dt
			if w.trail > 0.022:
				w.trail = 0.0
				fx.add(FightFx.GLOW, h.position + Vector3(0, 0.5, 0), Vector3.ZERO, 0.24, 0.9, 0.2, Color("7fd0ff"), 0.0, 0.9)
				if randf() < 0.5:
					fx.add(FightFx.PUFF, h.position + Vector3(0, 0.3, 0), Vector3(0, 0.3, 0), 0.4, 0.25, 0.5, Color(1.0, 0.94, 0.92, 0.42))
		Fight.OUT:
			w.out += dt
			var t: float = w.out
			if w.u > 0.0:                          # вылетел за край: дуга продолжается вниз
				var speed: float = 4.0 * w.arc / (maxf(6.0, p.dur) / Fight.TPS)
				pos += way(w.dir) * t * 1.6
				pos.y = -speed * t - 9.0 * t * t
				roll = TAU + t * 9.0
			else:
				pos.y = -10.0 * t * t
			size = 1.0 / (1.0 + 0.42 * maxf(0.0, -pos.y))
			if t < 0.75 and randf() < dt * 30.0:
				fx.add(FightFx.PUFF2, h.position + Vector3(0, 0.4, 0), Vector3.ZERO, 0.5, 0.4 * size, 0.7 * size, Color(1.0, 0.94, 0.92, 0.42))
			if t > 0.85 and h.visible:              # тучи глотают упавшего и вспыхивают
				h.visible = false
				var v := Vector3(pos.x, pos.y * COSP - pos.z * SINP, 0)
				strike = Vector3(v.x - cam.get_meta("off", Vector2.ZERO).x - anchor.x, v.y - cam.get_meta("off", Vector2.ZERO).y - anchor.y, 1.4)
				fx.add(FightFx.GLOW, pos, Vector3.ZERO, 0.35, 3.5, 0.8, Color("cfeaff"), 0.0, 1.0)
	# акцент попадания: герой на мгновение застывает, потом догоняет своё место
	if w.hold > 0.0:
		w.hold -= dt
		pos = w.from + Vector3(randf_range(-0.05, 0.05), randf_range(0, 0.04), randf_range(-0.04, 0.04))
		roll = 0.0
	elif w.catch < 0.09:
		w.catch += dt
		var k := clampf(w.catch / 0.09, 0.0, 1.0)
		pos = (w.from as Vector3).lerp(pos, k * k * (3.0 - 2.0 * k))
	var sq := 0.0
	if w.sq < 0.5:
		w.sq += dt
		sq = w.sq_k * exp(-w.sq * 9.0) * cos(w.sq * 24.0)
	elif w.hold > 0.0:
		sq = 0.5
	h.position = pos
	h.scale = Vector3.ONE * size
	var glow := 0.0
	var dirv := Vector3.ZERO
	for l: Array in lights:
		var d: Vector3 = l[0] - pos - Vector3(0, 0.5, 0)
		var q := 1.1 * float(l[1]) / (0.5 + d.length_squared())
		if q > glow:
			glow = q
			dirv = d
	if glow > h.spark.w and glow > 0.05:
		h.spark = Vector4(dirv.x, dirv.y * COSP - dirv.z * SINP, dirv.y * SINP + dirv.z * COSP, glow)
	h.animate(dt, roll, w.axis, sq)
	if not h.visible:
		return
	# тень уезжает вправо и размывается: по ней видна высота
	var up := maxf(0.0, pos.y)
	var n: int = shades.get_meta("n", 0)
	if p.state != Fight.OUT:
		_shade(n, 4, pos + Vector3(up * 0.78, 0, up * -0.18 * DEEP), clampf(1.0 - up * 0.34, 0.25, 1.0), up * 2.2)
		shades.set_meta("n", n + 1)
		fx.mark(FightFx.RING, at(c, 0.03 + maxf(0.0, _lift(p.cell())) * 1.3), mark_yaw(Fight.DIRS[p.face]), 1.02 if i == me else 0.92, team[i].lerp(Color.WHITE, 0.25), 1.0 if i == me else 0.0, 1.0 if i == me and p.state == Fight.WALK else 0.0, 1.0 if i == me else 0.75)
	shades.visible_instance_count = shades.get_meta("n", 0)
