extends Node
## Первый экран приложения на телефоне. Подключает скачанную версию игры и отдаёт дело update.gd.
## Сам этот файл обновить по сети нельзя, только кабелем, поэтому здесь лишь самое нужное и никаких классов игры.
const DIR := "user://update"
const STATE := DIR + "/state.cfg"

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("0e0c0b"))
	if OS.has_feature("pc"):
		get_tree().change_scene_to_file.call_deferred("res://weight/main.tscn")
		return
	var build := int(str(ProjectSettings.get_setting("application/config/version", "0")))      # что поставлено кабелем
	var s := ConfigFile.new()
	s.load(STATE)
	var had: int = s.get_value("pack", "build", 0)
	var starts: int = s.get_value("pack", "starts", 0)
	var pack := DIR + "/%d.pck" % had
	if had > 0 and (had <= build or starts >= 2 or not FileAccess.file_exists(pack)):
		if had > build: s.set_value("pack", "bad", had)               # дважды не запустилась: вернуться к своей и не качать снова
		s.set_value("pack", "build", 0)
		s.set_value("pack", "starts", 0)
		s.save(STATE)
		DirAccess.remove_absolute(pack)
	elif had > 0:
		s.set_value("pack", "starts", starts + 1)                     # меню открылось - игра обнулит
		s.save(STATE)
		if ProjectSettings.load_resource_pack(pack): build = had
	var step: GDScript = load("res://weight/update.gd")
	if step == null or not step.can_instantiate():
		get_tree().change_scene_to_file.call_deferred("res://weight/main.tscn")
		return
	var node: Node = step.new()
	node.set("build", build)
	add_child(node)
