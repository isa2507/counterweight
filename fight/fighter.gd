class_name Fighter
extends Node3D
## Герой образца v3: те же скелет и сменные части, но голова меньше, объём настоящий, без «наклейки».

const SIZE := 1.2
const TILT := 9.0               # чуть откинут, чтобы под полями шляпы было видно лицо
const LOOPS := ["idle", "run", "fly", "stun", "fall", "win", "lose"]
enum Face { CALM, BLINK, JOY, EFFORT, DIZZY, SHOCK, SAD, WINK }
const MOOD := {"idle": Face.EFFORT, "run": Face.EFFORT, "fly": Face.SHOCK, "stun": Face.DIZZY, "fall": Face.SHOCK, "win": Face.JOY, "lose": Face.SAD}
## Основной цвет, тёмный, отделка: приглушены, чтобы объём читался светом, а не заливкой.
const TEAM := [
	{"color": ["e8a50e", "8f5410", "3a4a6e"], "hat": "hat_storm", "hair": "hair_tousle_cap", "outfit": "coat", "shoes": "boots", "acc": "", "face": "face_a", "skin": "eeb183", "hair_c": "5a2f20"},
	{"color": ["c8322c", "6d1c2a", "d9b26a"], "hat": "hat_aviator", "hair": "hair_tousle_avi", "outfit": "coat", "shoes": "boots", "acc": "acc_scarf", "face": "face_c", "skin": "c98556", "hair_c": "2f2430"},
	{"color": ["2a8f86", "174c52", "e0c890"], "hat": "hat_storm", "hair": "hair_bob_cap", "outfit": "coat", "shoes": "boots", "acc": "", "face": "face_a", "skin": "e0a074", "hair_c": "a8432c"},
	{"color": ["7447c0", "3a2470", "d8c8a0"], "hat": "hat_beanie", "hair": "hair_bob_cap", "outfit": "overall", "shoes": "sneakers", "acc": "", "face": "face_b", "skin": "8f5a3c", "hair_c": "241c30"},
]
## Материал каждой краски: плащ 0, ткань 1, кожа 2, волосы 3, металл 4, кожаные вещи 5, стекло 6, резина 7
const KIND := [0, 0, 1, 5, 4, 7, 2, 3, 6, 6, 1, 1, 6, 5, 0, 0]

var stand := Node3D.new()       # наклон к камере и кувырок в полёте
var spin := Node3D.new()
var body: Node3D
var tree: AnimationTree
var mat := ShaderMaterial.new()
var yaw := 0.0
var moving := false
var mode := "walk"
var mode_t := 0.0
var clip := "idle"
var blink := randf_range(0.6, 4.0)
var lean := 0.0
var flash := 0.0
var spark := Vector4.ZERO
var charges := 2
static var _src: Node

func _init(i := 0) -> void:
	if _src == null:
		var path := "res://assets/fight/hero.glb"
		if not FileAccess.file_exists(path):
			path = "res://assets/fight/hero.json"
		var d := GLTFDocument.new()
		var st := GLTFState.new()
		d.append_from_buffer(FileAccess.get_file_as_bytes(path), "", st)
		_src = d.generate_scene(st)
	body = _src.duplicate()
	body.scale = Vector3.ONE * SIZE
	add_child(stand)
	stand.add_child(spin)
	spin.add_child(body)
	mat.shader = load("res://fight/shaders/hero.gdshader")
	var line := ShaderMaterial.new()
	line.shader = load("res://fight/shaders/line.gdshader")
	mat.next_pass = line
	for t in ["matcap", "matspec"]:
		mat.set_shader_parameter(t, FightArt.tex(t))
	var l: Dictionary = TEAM[i]
	var c := [Color(l.color[0]), Color(l.color[1]), Color(l.color[2])]
	var pal := [c[0], c[1], c[2], Color("6b3a22"), Color("d9903e"), Color("2a2838"), Color(l.skin), Color(l.hair_c), Color("5fd8ff"), Color("5fd8ff"), Color("efe6d4"), Color("39405e"), Color("6fd0ea"), Color("7a4a2c"), Color.WHITE, Color.WHITE]
	for k in 16:
		pal[k] = (pal[k] as Color).srgb_to_linear()
	mat.set_shader_parameter("pal", pal)
	line.set_shader_parameter("pal", pal)
	mat.set_shader_parameter("kind", PackedFloat32Array(KIND))
	mat.set_shader_parameter("face", Assets.texture(l.face))
	var on := ["head", "acc_pack", l.hat, l.hair, l.outfit, l.shoes, l.acc]
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.name in on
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
	st.input_count = LOOPS.size()
	st.xfade_time = 0.07
	bt.add_node("state", st)
	for i in LOOPS.size():
		st.set_input_name(i, LOOPS[i])
		bt.add_node(LOOPS[i], _clip(LOOPS[i]))
		bt.connect_node("state", i, LOOPS[i])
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
		s.fadein_time = 0.0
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

func play(n: String) -> void:
	if clip != n:
		clip = n
		tree.set("parameters/state/transition_request", n)

func shot(n: String) -> void:
	tree.set("parameters/%s_shot/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func set_mode(m: String) -> void:
	if m == mode:
		return
	mode = m
	mode_t = 0.0

## roll - кувырок вокруг оси поперёк полёта, axis - эта ось; pull - вытянуть вдоль полёта, squash - сплющить.
func animate(dt: float, roll := 0.0, axis := Vector3.RIGHT, squash := 0.0) -> void:
	mode_t += dt
	match mode:
		"walk": play("run" if moving else "idle")
		"out": play("fall")
		_: play(mode)
	var d := angle_difference(spin.rotation.y, yaw)
	spin.rotation.y += d * (1.0 - exp(-dt * 18.0))
	lean = lerpf(lean, clampf(d, -1.0, 1.0) * (0.42 if moving else 0.12), 1.0 - exp(-dt * 14.0))
	body.rotation.z = -lean
	var b := Basis(Vector3.RIGHT, -deg_to_rad(TILT))
	if roll != 0.0:                                 # крутится вокруг середины тела, а не вокруг пяток
		b = Basis(axis, roll) * b
	var s := Vector3(1.0 + squash * 0.35, 1.0 - squash * 0.5, 1.0 + squash * 0.35)
	stand.basis = b.scaled(s) if roll == 0.0 else b
	stand.position = Vector3(0, 0.55, 0) - stand.basis * Vector3(0, 0.55, 0) if roll != 0.0 else Vector3.ZERO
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
	mat.set_shader_parameter("face_cell", Vector2(f % 4, f / 4))
	mat.set_shader_parameter("power", PackedFloat32Array([1.6 if charges > 0 else -0.05, 1.6 if charges > 1 else -0.05]))
	flash = move_toward(flash, 0.0, dt * 11.0)
	mat.set_shader_parameter("flash", Color(0.86, 0.97, 1.0, clampf(flash, 0.0, 1.0)))
	spark.w = move_toward(spark.w, 0.0, dt * 6.0)
	mat.set_shader_parameter("spark", spark)
