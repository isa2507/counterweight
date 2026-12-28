extends Node3D
## Образец нового стиля: небольшой остров, герой с гардеробом, ящики, препятствия, катушка.
## Правила настоящие (core/sim.gd), отличается только раскладка.

const ISLAND := [
	"ooooooo",
	"ooooooo",
	"oo.S..#",
	"oo#.#..",
	"oo...#.",
	"oo#.#..",
]
const SKINS := {
	Vector2i(6, 2): "crate", Vector2i(6, 8): "crate",
	Vector2i(2, 3): "barrel", Vector2i(10, 3): "crate", Vector2i(2, 7): "crate", Vector2i(10, 7): "barrel",
	Vector2i(4, 3): "tower", Vector2i(8, 3): "tower", Vector2i(4, 7): "tower", Vector2i(8, 7): "tower",
	Vector2i(5, 4): "crate", Vector2i(7, 4): "barrel", Vector2i(5, 6): "barrel", Vector2i(7, 6): "crate",
	Vector2i(2, 5): "tower", Vector2i(10, 5): "tower", Vector2i(4, 5): "boulder", Vector2i(8, 5): "boulder",
}
var view := View.new()
var hud := Hud.new()
var sim: Sim
var bot: Bot
var look: Dictionary = Wardrobe.TEAM[0].duplicate()
var wait := 0.0
var args := {}
var bar := HFlowContainer.new()
var close := false                # крупный план героя
var zoom := 0.0
var pose := 0
var pose_b: Button
var fps: Label
var turn := 0.35
const POSES := [["idle", "Стоит"], ["run", "Бежит"], ["place", "Ставит"], ["fly", "Отлетает"], ["stun", "Оглушён"], ["win", "Победа"], ["lose", "Поражение"], ["wave", "Машет"]]

func _ready() -> void:
	add_child(view)
	add_child(hud)
	hud.lite = true
	view.marker = false
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() == 2 else ""
	if args.has("look"):
		var v: PackedStringArray = args.look.split(",")
		for i in v.size():
			look[look.keys()[i]] = int(v[i])
	_buttons()
	get_window().size_changed.connect(_layout)
	_restart()
	_layout()
	if args.has("shot"):
		_shoot()

func _restart() -> void:
	sim = Sim.new(ISLAND)
	sim.next_crumble = 1 << 30                 # остров-образец не осыпается
	bot = Bot.new(1, randi(), 0.35)
	var others := [Wardrobe.TEAM[1], Wardrobe.TEAM[2], Wardrobe.TEAM[3]]
	view.looks = [look] + others
	view.start(sim, 0, SKINS)
	for i in [2, 3]:                            # в образце двое: ты и напарник для проверки толчка
		sim.players[i].state = Sim.OUT
		view.heroes[i].mode = "out"
		view.heroes[i].visible = false
		view.heroes[i].mode_t = 9.0
	hud.begin(sim, 0, ["Ты", "Вольт", "", ""], view.team)
	view.heroes[0].title("1  Ты", hud.font)
	view.heroes[1].title("2  Вольт", hud.font)
	wait = 0.0

func _layout() -> void:
	var w := get_window()
	hud.portrait = w.size.y > w.size.x
	w.content_scale_size = Vector2i(720, 1280) if hud.portrait else Vector2i(1280, 720)
	await get_tree().process_frame
	var full := args.has("matchsize")            # тот же размер клетки, что в обычном матче
	var area := Rect2(0.02, 0.20, 0.96, 0.46) if hud.portrait else Rect2(0.08, 0.115, 0.84, 0.865)
	if full:
		area = Rect2(0.015, 0.13, 0.97, 0.56) if hud.portrait else Rect2(0.17, 0.12, 0.66, 0.85)
	view.fit(area, get_viewport().get_visible_rect().size, Vector2(6.5, 5.5) if full else Vector2(4.5, 3.5))
	far_pos = view.cam_base
	far_basis = view.cam.basis
	base_ok = true

# ---------- гардероб ----------
func _buttons() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 8)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = 10
	layer.add_child(bar)
	_button("Крупный план", Color("ffd23f"), _toggle)
	for slot in ["hat", "hair", "face", "outfit", "shoes", "acc", "color", "skin", "hair_c"]:
		_button(Wardrobe.TITLES[slot], Color("fff6e6"), _next.bind(slot))
	pose_b = _button("Стоит", Color("8fe3da"), _pose)
	pose_b.visible = false
	fps = hud._label("", 18, Color.WHITE, false)
	fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	fps.offset_top = -30
	fps.offset_left = 14
	fps.autowrap_mode = TextServer.AUTOWRAP_OFF
	layer.add_child(fps)
	bar.visible = not args.has("shot") or args.has("ui")

func _button(t: String, bg: Color, what: Callable) -> Button:
	var b := hud._button(t, 19, bg)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(what)
	bar.add_child(b)
	return b

func _next(slot: String) -> void:
	var n: int = {"color": Wardrobe.COLORS, "skin": Wardrobe.SKINS, "hair_c": Wardrobe.HAIRS}.get(slot, Wardrobe.SLOTS.get(slot)).size()
	look[slot] = (look[slot] + 1) % n
	var h := view.heroes[0]
	h.dress(look)
	view.team[0] = Wardrobe.COLORS[look.color][0]
	Hero.paint(view.coil_mats[0], {"color": look.color, "skin": 0, "hair_c": 0}, 0.5)
	view.fx.puffs(h.position + Vector3(0, 0.3, 0), 6, 1.4, 0.5)

func _toggle() -> void:
	close = not close
	pose = 0
	pose_b.visible = close
	pose_b.text = POSES[0][1]
	_restart()
	hud.pad.visible = not close
	hud.active = not close
	if close:
		view.heroes[0].tag.visible = false
		_at(0, Vector2(5, 8), 1)
		view.heroes[1].visible = false
		turn = 0.35

func _pose() -> void:
	pose = (pose + 1) % POSES.size()
	pose_b.text = POSES[pose][1]
	_act()

func _act() -> void:
	var h := view.heroes[0]
	var n: String = POSES[pose][0]
	h.set_mode("walk" if n in ["idle", "run", "place"] else n)
	h.moving = n == "run"
	if n == "place":
		h.shot("place")

func _process(dt: float) -> void:
	fps.text = "%d к/с" % Engine.get_frames_per_second()
	hud.dead_top = bar.position.y + bar.size.y + 6.0
	zoom = move_toward(zoom, 1.0 if close else 0.0, dt * 2.2)
	if close:
		turn += dt * 0.5
		view.heroes[0].yaw = 0.45 * sin(turn) if pose != 1 else 0.7 + 0.3 * sin(turn)
	if base_ok:
		var k := zoom * zoom * (3.0 - 2.0 * zoom)
		var b := Basis(Vector3.RIGHT, deg_to_rad(-22.0))
		var near_pos: Vector3 = View.world(Vector2(5, 8), 0.85) + b.z * view.cam_dist
		view.cam.basis = far_basis.slerp(b, k)
		view.cam_base = far_pos.lerp(near_pos, k)
		view.cam.size = lerpf(view.cam_size, 4.6 if hud.portrait else 3.0, k)
		view.heroes[0].stand.rotation_degrees.x = -Hero.TILT * (1.0 - k)

var far_pos := Vector3.ZERO
var far_basis := Basis()
var base_ok := false

func _physics_process(dt: float) -> void:
	if args.has("shot") or close:
		return
	if sim.over:
		wait += dt
		if wait > 2.0:
			_restart()
		for i in 4:
			view.prev[i] = view.cur[i]
		return
	sim.step([_human(), bot.think(sim), Vector3i.ZERO, Vector3i.ZERO])
	view.sync()

func _human() -> Vector3i:
	var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	var s := k if k != Vector2.ZERO else hud.stick
	return Vector3i(int(s.x * 100), int(s.y * 100), int(hud.take_fire()))

# ---------- снимки ----------
func _at(i: int, c: Vector2, face: int) -> void:
	var p := sim.players[i]
	p.x = int(c.x * Sim.U)
	p.y = int(c.y * Sim.U)
	p.face = face
	view.prev[i] = c
	view.cur[i] = c
	view.heroes[i].yaw = view._yaw(face)
	view.heroes[i].spin.rotation.y = view.heroes[i].yaw

func _shoot() -> void:
	RenderingServer.render_loop_enabled = false
	hud.visible = args.has("ui")
	fps.visible = false
	if args.has("close"):
		_toggle()
		zoom = 1.0
		pose = int(args.get("pose", "0"))
		_act()
		for i in 26:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()
		return
	for i in 3:
		await get_tree().process_frame
	_at(0, Vector2(float(args.get("cx", "3")), float(args.get("cy", "6"))), 1)
	_at(1, Vector2(9, 4), 1)
	var none := [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	sim.step([Vector3i(0, 0, 1), Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO])
	view.sync()
	_at(0, Vector2(float(args.get("x", "6")), float(args.get("y", "6"))), 1)
	for t in int(args.get("at", "24")):
		sim.step(none)
		view.sync()
		for k in 2:
			await get_tree().process_frame
	view.heroes[0].spin.rotation.y = float(args.get("yaw", "0.25"))
	view.heroes[0].yaw = view.heroes[0].spin.rotation.y
	view.heroes[1].yaw = -0.3
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args.shot)
	if args.has("stats"):
		print("вызовов отрисовки: %d, треугольников: %d (с тенями)" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
