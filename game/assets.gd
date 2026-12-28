class_name Assets
extends RefCounted
## Загрузка моделей, текстур, звука. Файлы читаются напрямую, поэтому
## код одинаков для редактора, телефона и веба (там модели лежат как текстовый glTF).

static var _cache := {}

static func model(name: String) -> Node:
	if not _cache.has(name):
		var path := "res://assets/models/%s.glb" % name
		if not FileAccess.file_exists(path):
			path = "res://assets/models/%s.json" % name
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", st)
		assert(err == OK, "не загрузилась модель " + name)
		_cache[name] = doc.generate_scene(st)
	return _cache[name]

## Сетка одного предмета из файла модели.
static func mesh(name: String, node: String) -> Mesh:
	return (model(name).find_child(node, true, false) as MeshInstance3D).mesh

static func texture(name: String) -> Texture2D:
	if not _cache.has(name):
		var img := Image.new()
		img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/tex/%s.png" % name))
		img.generate_mipmaps()
		_cache[name] = ImageTexture.create_from_image(img)
	return _cache[name]

static func sound(name: String) -> AudioStream:
	var path := "res://assets/sfx/%s.wav" % name
	return load(path) if ResourceLoader.exists(path) else AudioStreamWAV.load_from_file(path)

static func typeface(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	var f := FontFile.new()
	f.load_dynamic_font(path)
	return f
