class_name FightArt
extends RefCounted
## Атласы и сетки образца v3 (их делает art/fight). Всё без источников света и теней в движке:
## свет запечён с игровой камеры, поэтому кадр дешёвый даже для слабого телефона.

const PITCH := 52.0
const DEEP := 1.26901821        # клетка вытянута по глубине, чтобы с камеры быть квадратной
static var _tex := {}
static var _doc := {}
static var _mat := {}

static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var img := Image.new()
		img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/fight/%s.webp" % name))
		img.generate_mipmaps()
		_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]

static func doc() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fight/shapes.json"))
	return _doc

static func mesh(name: String) -> ArrayMesh:
	var s: Dictionary = doc().shapes[name]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in s.v.size() / 3:
		v.append(Vector3(s.v[i * 3], s.v[i * 3 + 1], s.v[i * 3 + 2]))
		uv.append(Vector2(s.uv[i * 2], s.uv[i * 2 + 1]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(s.i)
	if s.has("p"):
		var u2 := PackedVector2Array()
		for p in s.p:
			u2.append(Vector2(p, 0))
		a[Mesh.ARRAY_TEX_UV2] = u2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Середины кусков ящика: вокруг них они кувыркаются.
static func middles(name: String) -> PackedVector3Array:
	var s: Dictionary = doc().shapes[name]
	var sum := []
	var n := []
	for i in 12:
		sum.append(Vector3.ZERO)
		n.append(0)
	for i in s.p.size():
		sum[int(s.p[i])] += Vector3(s.v[i * 3], s.v[i * 3 + 1], s.v[i * 3 + 2])
		n[int(s.p[i])] += 1
	var res := PackedVector3Array()
	for i in 12:
		res.append(sum[i] / maxi(1, n[i]))
	return res

static func material(shader: String, textures := {}, prio := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://fight/shaders/%s.gdshader" % shader)
	m.render_priority = prio
	for k in textures:
		m.set_shader_parameter(k, tex(textures[k]))
	return m

static func batch(parent: Node, mesh_: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh_
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return mm

static func flat(w := 1.0, h := 1.0) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2(w, h)
	return p
