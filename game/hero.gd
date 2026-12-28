class_name Hero
extends Node3D
## Общий персонаж: скелет и сменные части из assets/models/hero.glb.

const SIZE := 1.08
const TILT := 31.0           # отклонён к камере: лицо видно целиком
const LOOPS := ["idle", "run", "fly", "stun", "fall", "win", "lose"]
enum Face { CALM, BLINK, JOY, EFFORT, DIZZY, SHOCK, SAD, WINK }
const MOOD := {"idle": Face.CALM, "run": Face.CALM, "fly": Face.SHOCK, "stun": Face.DIZZY, "fall": Face.SHOCK, "win": Face.JOY, "lose": Face.SAD, "wave": Face.JOY}

static var shader: Shader
var tag := Label3D.new()     # имя над головой
var stand := Node3D.new()
var spin := Node3D.new()
var body: Node3D
var tree: AnimationTree
var mat: ShaderMaterial
var look := {}
var yaw := 0.0
var moving := false
var charges := 2
var mode := "walk"
var mode_t := 0.0
var clip := "idle"
var emote := -1            # выражение, выбранное вручную
var blink := 1.5
var lean := 0.0
var flash := 0.0
var par: Array[Vector4] = []

func _init() -> void:
	if shader == null:
		shader = load("res://game/shaders/hero.gdshader")
	mat = ShaderMaterial.new()
	mat.shader = shader
	mat.next_pass = Studio.ink(true)
	mat.set_shader_parameter("flat_z", 0.05)
	mat.set_shader_parameter("lift", 0.42)
	body = Assets.model("hero").duplicate()
	body.scale = Vector3.ONE * SIZE
	add_child(stand)
	stand.add_child(spin)
	spin.add_child(body)
	stand.rotation_degrees.x = -TILT
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 44
	tag.outline_size = 16
	tag.pixel_size = 0.0058
	tag.outline_modulate = Color("1a1230")
	tag.position = Vector3(0, 1.88, -1.0)
	tag.visible = false
	add_child(tag)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		m.extra_cull_margin = 0.6
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_tree()

func _build_tree() -> void:
	var ap: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	for n in LOOPS:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var bt := AnimationNodeBlendTree.new()
	var st := AnimationNodeTransition.new()
	var states := LOOPS + ["wave"]
	st.input_count = states.size()
	st.xfade_time = 0.1
	bt.add_node("state", st)
	for i in states.size():
		st.set_input_name(i, states[i])
		bt.add_node(states[i], _clip(states[i]))
		bt.connect_node("state", i, states[i])
	# установка катушки - только верх тела, ноги продолжают бежать
	var up := AnimationNodeOneShot.new()
	up.fadein_time = 0.04
	up.fadeout_time = 0.12
	up.filter_enabled = true
	var skel: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var base := str(ap.get_node(ap.root_node).get_path_to(skel))
	for b in ["spine", "head", "tip", "arm_l", "arm_r", "fore_l", "fore_r", "hand_l", "hand_r"]:
		up.set_filter_path(NodePath(base + ":" + b), true)
	bt.add_node("place_shot", up)
	bt.add_node("place", _clip("place"))
	bt.connect_node("place_shot", 0, "state")
	bt.connect_node("place_shot", 1, "place")
	var last := "place_shot"
	for n in ["land", "slam"]:
		var s := AnimationNodeOneShot.new()
		s.fadein_time = 0.02
		s.fadeout_time = 0.1
		bt.add_node(n + "_shot", s)
		bt.add_node(n, _clip(n))
		bt.connect_node(n + "_shot", 0, last)
		bt.connect_node(n + "_shot", 1, n)
		last = n + "_shot"
	bt.connect_node("output", 0, last)
	tree = AnimationTree.new()
	tree.tree_root = bt
	body.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true

func _clip(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a

## Имя над героем. Пустое - не показывать.
func title(t: String, f: Font) -> void:
	tag.text = t
	tag.font = f
	tag.visible = t != ""

func dress(l: Dictionary) -> void:
	look = l.duplicate()
	var hat: String = Wardrobe.SLOTS.hat[l.hat]
	var hair: String = Wardrobe.SLOTS.hair[l.hair]
	if hair != "" and hat != "":
		hair += "_avi" if hat == "hat_aviator" else "_cap"          # под шапкой волосы короче
	var on := ["head", "acc_pack", hat, hair, Wardrobe.SLOTS.outfit[l.outfit], Wardrobe.SLOTS.shoes[l.shoes], Wardrobe.SLOTS.acc[l.acc]]
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.name in on
	par = paint(mat, l, 0.35)
	mat.set_shader_parameter("face", Assets.texture(Wardrobe.SLOTS.face[l.face]))

## Палитра предметов: одна и та же у героя, его катушек и вещей.
static func paint(m: ShaderMaterial, l: Dictionary, glow: float) -> Array[Vector4]:
	var c: Array = Wardrobe.COLORS[l.color]
	var pal := [c[0], c[1], c[2], Color("a8623a"), Color("f0a04a"), Color("3a3358"), Wardrobe.SKINS[l.skin], Wardrobe.HAIRS[l.hair_c],
		Color("ffd21f"), Color("ffd21f"), Color("fffaf0"), Color("45507e"), Color("6fe0ff"), Color("f6e2c6")]
	#          блеск, свечение, металл, запас
	var p: Array[Vector4] = [Vector4(0.34, 0, 0, 0), Vector4(0.45, 0, 0, 0), Vector4(0.15, 0, 0, 0), Vector4(0.3, 0, 0, 0), Vector4(0.9, 0, 1, 0), Vector4(0.6, 0, 0, 0), Vector4(0.12, 0.12, 0, 0), Vector4(0.42, 0, 0, 0),
		Vector4(0.6, glow, 0, 0), Vector4(0.6, glow, 0, 0), Vector4(0.3, 0, 0, 0), Vector4(0.1, 0, 0, 0), Vector4(1, 0.15, 0.3, 0), Vector4(0.3, 0, 0, 0)]
	m.set_shader_parameter("pal", pal)
	m.set_shader_parameter("par", p)
	return p

func play(n: String) -> void:
	if clip != n:
		clip = n
		tree.set("parameters/state/transition_request", n)

func shot(n: String) -> void:
	tree.set("parameters/%s_shot/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func set_mode(m: String) -> void:
	if m == mode:
		return
	if mode == "fly" and m == "walk":
		shot("land")
	elif m == "stun":
		shot("slam")
	mode = m
	mode_t = 0.0

func animate(dt: float) -> void:
	mode_t += dt
	match mode:
		"walk": play("run" if moving else "idle")
		"fly", "stun", "win", "lose", "wave": play(mode)
		"out":
			play("fall")
			position.y -= dt * maxf(0.0, (mode_t - 0.12) * 17.0)
			visible = mode_t < 1.5
	# поворот: корпус наклоняется внутрь поворота
	var d := angle_difference(spin.rotation.y, yaw)
	spin.rotation.y += d * (1.0 - exp(-dt * 16.0))
	lean = lerpf(lean, clampf(d, -1.0, 1.0) * (0.42 if moving else 0.15), 1.0 - exp(-dt * 14.0))
	body.rotation.z = -lean
	tree.advance(dt)
	_mimic(dt)

func _mimic(dt: float) -> void:
	var f: int = MOOD.get(clip, 0)
	if mode == "walk":
		blink -= dt
		if blink < 0.12:
			f = Face.BLINK
		if blink < 0.0:
			blink = randf_range(1.6, 4.5)
	if emote >= 0 and f != Face.BLINK:
		f = emote
	mat.set_shader_parameter("face_cell", Vector2(f % 4, f / 4))
	for i in 2:
		par[8 + i].y = 0.35 if i < charges else -0.55
	mat.set_shader_parameter("par", par)
	flash = move_toward(flash, 0.0, dt * 4.0)
	mat.set_shader_parameter("flash", Color(1.0, 0.95, 0.55, flash))
