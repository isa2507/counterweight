class_name Shapes
extends RefCounted
## Простые скруглённые формы и мультяшные материалы. Всё строится кодом.

static var _boxes := {}
static var _mats := {}

static func box(size: Vector3, r: float) -> ArrayMesh:
	var key := [size, r]
	if _boxes.has(key):
		return _boxes[key]
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 2.0
	b.subdivide_width = 2
	b.subdivide_height = 2
	b.subdivide_depth = 2
	var arr := b.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var h := size * 0.5
	for i in v.size():
		var p := Vector3.ZERO
		for a in 3:
			var s := signf(v[i][a])
			p[a] = s * h[a] if absf(v[i][a]) > 0.9 else s * (h[a] - r)
		var inner := p.clamp(-(h - Vector3.ONE * r), h - Vector3.ONE * r)
		var o := (p - inner).normalized()
		v[i] = inner + o * r
		n[i] = o
	var m := ArrayMesh.new()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_boxes[key] = m
	return m

static func ball(r: float, squash := 1.0) -> SphereMesh:
	var key := ["ball", r, squash]
	if not _boxes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0 * squash
		s.radial_segments = 20
		s.rings = 10
		_boxes[key] = s
	return _boxes[key]

static func tube(top: float, bottom: float, h: float) -> CylinderMesh:
	var key := ["tube", top, bottom, h]
	if not _boxes.has(key):
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = 20
		c.rings = 1
		_boxes[key] = c
	return _boxes[key]

static func ring(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 28
	t.ring_segments = 8
	return t

static func mat(c: Color, outline := false, rough := 0.55) -> StandardMaterial3D:
	var key := [c, outline, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.6
	if outline:
		var o := StandardMaterial3D.new()
		o.albedo_color = Color(0.09, 0.08, 0.2)
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = 0.022
		m.next_pass = o
	_mats[key] = m
	return m

static func glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func put(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.position = pos
	i.rotation_degrees = rot
	i.scale = scl
	parent.add_child(i)
	return i

## Звук и шрифт: из импорта (сборки для телефонов) или прямо из файла (веб).
static func sound(path: String) -> AudioStream:
	return load(path) if ResourceLoader.exists(path) else AudioStreamWAV.load_from_file(path)

static func typeface(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	var f := FontFile.new()
	f.load_dynamic_font(path)
	return f
