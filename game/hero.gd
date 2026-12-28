class_name Hero
extends Node3D
## Один общий персонаж. Внешность - набор слотов (цвет, головной убор),
## на правила они не влияют. Анимации процедурные.

const SKIN := [Color("ffc08a"), Color("c07f50"), Color("f0a878"), Color("8d5a3b")]
const SIZE := 1.22
var color: Color
var root := Node3D.new()        # наклоны и сжатие
var head := Node3D.new()
var hands: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var cells: Array[MeshInstance3D] = []
var stars := Node3D.new()
var arrow: MeshInstance3D
var phase := 0.0
var squash := 0.0
var yaw := 0.0
var mode := "walk"
var mode_t := 0.0
var moving := false
var charges := 2
var lit := Shapes.glow(Color("ffe45c"))
var dark := Shapes.mat(Color("3b3560"))

func setup(c: Color, hat: String, skin: int, mine: bool) -> void:
	color = c
	add_child(root)
	var coat := Shapes.mat(c, true)
	var deep := Shapes.mat(c.darkened(0.35), true)
	var white := Shapes.mat(Color("fff6e6"), true)
	var navy := Shapes.mat(Color("2c2950"), true)
	var face := Shapes.mat(SKIN[skin], true)
	# туловище, пояс, ранец-батарея с двумя зарядами
	Shapes.put(root, Shapes.box(Vector3(0.44, 0.38, 0.34), 0.13), coat, Vector3(0, 0.36, 0))
	Shapes.put(root, Shapes.box(Vector3(0.46, 0.08, 0.36), 0.035), navy, Vector3(0, 0.25, 0))
	Shapes.put(root, Shapes.box(Vector3(0.12, 0.09, 0.04), 0.015), Shapes.mat(Color("ffd23f")), Vector3(0, 0.25, 0.19))
	Shapes.put(root, Shapes.box(Vector3(0.36, 0.34, 0.16), 0.06), navy, Vector3(0, 0.4, -0.24))
	for i in 2:
		cells.append(Shapes.put(root, Shapes.box(Vector3(0.12, 0.24, 0.05), 0.02), lit, Vector3(-0.085 + i * 0.17, 0.41, -0.32)))
	for s in [-1, 1]:
		hands.append(Shapes.put(root, Shapes.ball(0.095), white, Vector3(s * 0.31, 0.36, 0.05)))
		feet.append(Shapes.put(root, Shapes.box(Vector3(0.17, 0.13, 0.25), 0.055), deep, Vector3(s * 0.12, 0.075, 0.03)))
	# голова крупная, чтобы лицо читалось сверху
	head.position = Vector3(0, 0.79, 0.02)
	head.rotation_degrees.x = -24
	root.add_child(head)
	Shapes.put(head, Shapes.box(Vector3(0.62, 0.52, 0.54), 0.22), face)
	for s in [-1, 1]:
		Shapes.put(head, Shapes.ball(0.085), Shapes.mat(Color.WHITE), Vector3(s * 0.135, 0.02, 0.245), Vector3.ZERO, Vector3(0.95, 1.25, 0.45))
		Shapes.put(head, Shapes.ball(0.05), Shapes.glow(Color("1d1a38")), Vector3(s * 0.125, 0.015, 0.278), Vector3.ZERO, Vector3(1, 1.35, 0.4))
		Shapes.put(head, Shapes.ball(0.045), Shapes.mat(Color("ff8f7a")), Vector3(s * 0.23, -0.09, 0.21), Vector3.ZERO, Vector3(1.2, 0.7, 0.4))
	Shapes.put(head, Shapes.box(Vector3(0.11, 0.035, 0.03), 0.012), Shapes.glow(Color("5b2436")), Vector3(0, -0.115, 0.27))
	_hat(hat, coat, deep, white, navy)
	# звёзды оглушения
	stars.position = Vector3(0, 1.6, 0)
	stars.visible = false
	add_child(stars)
	for i in 3:
		var a := TAU * i / 3.0
		Shapes.put(stars, Shapes.box(Vector3(0.13, 0.13, 0.13), 0.02), lit, Vector3(cos(a), 0, sin(a)) * 0.34, Vector3(45, 45, 0))
	# кольцо и стрелка своего игрока
	if mine:
		var r := Shapes.put(self, Shapes.ring(0.4, 0.48), Shapes.glow(Color.WHITE), Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.15, 1))
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arrow = Shapes.put(self, Shapes.tube(0.17, 0.0, 0.26), Shapes.mat(Color("ffe45c"), true), Vector3(0, 2.0, 0))
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _hat(kind: String, coat: Material, deep: Material, white: Material, navy: Material) -> void:
	match kind:
		"plug":      # шлем-вилка
			Shapes.put(head, Shapes.box(Vector3(0.66, 0.3, 0.6), 0.14), coat, Vector3(0, 0.23, -0.06))
			for s in [-1, 1]:
				Shapes.put(head, Shapes.box(Vector3(0.07, 0.24, 0.12), 0.025), Shapes.mat(Color("ffd23f"), true), Vector3(s * 0.12, 0.42, -0.02))
		"beanie":    # шапка с помпоном
			Shapes.put(head, Shapes.box(Vector3(0.66, 0.34, 0.6), 0.16), coat, Vector3(0, 0.23, -0.07))
			Shapes.put(head, Shapes.box(Vector3(0.7, 0.13, 0.64), 0.06), white, Vector3(0, 0.16, -0.05))
			Shapes.put(head, Shapes.ball(0.12), white, Vector3(0, 0.43, -0.03))
		"cap":       # кепка козырьком вперёд
			Shapes.put(head, Shapes.box(Vector3(0.65, 0.28, 0.58), 0.13), coat, Vector3(0, 0.23, -0.07))
			Shapes.put(head, Shapes.box(Vector3(0.46, 0.07, 0.3), 0.03), deep, Vector3(0, 0.19, 0.3))
			Shapes.put(head, Shapes.ball(0.045), white, Vector3(0, 0.35, -0.03))
		"bulb":      # очки и лампочка
			Shapes.put(head, Shapes.box(Vector3(0.65, 0.24, 0.58), 0.11), navy, Vector3(0, 0.23, -0.07))
			Shapes.put(head, Shapes.box(Vector3(0.68, 0.09, 0.62), 0.04), coat, Vector3(0, 0.16, -0.05))
			Shapes.put(head, Shapes.tube(0.08, 0.1, 0.12), coat, Vector3(0, 0.36, -0.03))
			Shapes.put(head, Shapes.ball(0.14), lit, Vector3(0, 0.5, -0.03))

func set_mode(m: String) -> void:
	if m == mode:
		return
	if mode == "fly" and (m == "walk" or m == "stun"):
		squash = 1.0
	mode = m
	mode_t = 0.0
	stars.visible = m == "stun"
	if arrow:
		arrow.visible = m != "out"

func animate(dt: float) -> void:
	mode_t += dt
	if arrow:
		arrow.position.y = 1.95 + absf(sin(Time.get_ticks_msec() * 0.004)) * 0.14
	squash = move_toward(squash, 0.0, dt * 5.0)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-dt * 18.0))
	for i in 2:
		cells[i].material_override = lit if i < charges else dark
	var sw := 0.0
	var bob := 0.0
	root.rotation = Vector3.ZERO
	root.position = Vector3.ZERO
	match mode:
		"walk":
			if moving:
				phase += dt * 15.0
				sw = sin(phase)
				bob = absf(cos(phase)) * 0.06
				root.rotation.x = 0.12
				root.rotation.z = sw * 0.05
			else:
				phase += dt * 3.0
				bob = sin(phase) * 0.012
		"fly":
			root.rotation.x = -0.9
			root.position.y = 0.25
			sw = sin(mode_t * 40.0) * 0.8
		"stun":
			root.rotation.z = sin(mode_t * 14.0) * 0.16
			stars.rotation.y += dt * 6.0
		"out":
			root.rotation.x = -mode_t * 6.0
			position.y -= dt * (3.0 + mode_t * 14.0)
			scale = Vector3.ONE * clampf(1.15 - mode_t * 0.8, 0.01, 1.0)
			visible = mode_t < 1.2
		"win":
			var j := absf(sin(mode_t * 5.0))
			root.position.y = j * 0.45
			yaw = sin(mode_t * 2.0) * 0.5
			sw = 0.0
	var up := 0.42 if mode == "win" else (0.2 if mode == "fly" else 0.0)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		hands[i].position = Vector3(s * 0.31, 0.36 + up + absf(sw) * 0.03, 0.05 + sw * s * 0.15)
		feet[i].position = Vector3(s * 0.12, 0.075 + maxf(0.0, -sw * s) * 0.09, 0.03 - sw * s * 0.13)
	root.position.y += bob
	root.scale = Vector3(1.0 + squash * 0.22, 1.0 - squash * 0.28, 1.0 + squash * 0.22) * SIZE
