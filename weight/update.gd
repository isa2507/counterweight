extends Node
## Обновление приложения: спросить номер версии, скачать новую и запустить уже её. Нет сети - играем в ту, что есть.
## Классов игры здесь нет намеренно: они не должны загрузиться раньше новой версии.
const FEED := "https://raw.githubusercontent.com/isa2507/counterweight/main/app/"      # телефон; пусто - обновлений нет
const FEED_PC := "https://raw.githubusercontent.com/isa2507/counterweight/pc/"           # компьютер: лежит рядом с архивами (pc/build.sh). В магазине обновляет магазин: там сделать пустым
const DIR := "user://update"
const STATE := DIR + "/state.cfg"
const MOST := 60 * 1024 * 1024

var build := 0
var feed := shop()
var net := HTTPRequest.new()
var info := {}
var note: Label
var bar: ColorRect
var t := 0.0
var tries := 0
var done := false
var heard := 0                                       # сколько уже скачано и когда приходило последнее
var quiet := 0.0
const ASK := 6.0                                     # столько секунд ждём ответа, дважды
const STALL := 25.0                                  # и столько тишины, прежде чем бросить загрузку

static func shop() -> String: return FEED_PC if OS.has_feature("pc") else FEED

func _ready() -> void:
	for a in OS.get_cmdline_user_args():             # проверка на компьютере
		if a.begins_with("--feed="): feed = a.trim_prefix("--feed=")
	if feed == "":
		_play()
		return
	_draw_wait()
	add_child(net)
	net.accept_gzip = false                          # файл уже сжат, а так полоса загрузки честная
	_ask()

func _ask() -> void:
	tries += 1
	net.timeout = ASK
	net.request_completed.connect(_asked, CONNECT_ONE_SHOT)
	if net.request(feed + "version.json") != OK: _give("не вышло спросить")

## Обновиться не вышло: играем в прежнюю, а меню скажет почему и предложит ещё раз.
func _give(why: String) -> void:
	var s := ConfigFile.new()
	s.load(STATE)
	s.set_value("miss", "build", int(info.get("build", 0)))
	s.set_value("miss", "why", why)
	DirAccess.make_dir_recursive_absolute(DIR)
	s.save(STATE)
	_play()

## Ждать не хочется: любая клавиша, а во время загрузки Esc.
func _input(e: InputEvent) -> void:
	if note == null or done or t < 1.0: return
	var any: bool = e is InputEventKey and e.pressed or e is InputEventMouseButton and e.pressed or e is InputEventScreenTouch and e.pressed
	if not any or not info.is_empty() and not (e is InputEventKey and e.physical_keycode == KEY_ESCAPE): return
	net.cancel_request()
	_give("загрузка остановлена" if not info.is_empty() else "")

func _draw_wait() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var back := ColorRect.new()
	back.color = Color("0e0c0b")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(back)
	var logo := TextureRect.new()
	var im := Image.new()                              # рисунки лежат в игре как есть, без импорта
	if im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/weight/wordmark.webp")) == OK: logo.texture = ImageTexture.create_from_image(im)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	logo.anchor_top = 0.5
	logo.anchor_bottom = 0.5
	logo.offset_left = -260
	logo.offset_right = 260
	logo.offset_top = -130
	logo.offset_bottom = -30
	ui.add_child(logo)
	note = Label.new()
	note.add_theme_font_override("font", load("res://assets/Rubik.ttf"))
	note.add_theme_font_size_override("font_size", 26)
	note.add_theme_color_override("font_color", Color("f1e6d6"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	note.anchor_top = 0.5
	note.anchor_bottom = 0.5
	note.offset_left = -400
	note.offset_right = 400
	ui.add_child(note)
	for k in 2:                                       # тёмная полоса и красная поверх
		var r := ColorRect.new()
		r.color = Color("2b2523") if k == 0 else Color("db2a12")
		r.anchor_left = 0.5
		r.anchor_right = 0.5
		r.anchor_top = 0.5
		r.anchor_bottom = 0.5
		r.offset_left = -220
		r.offset_right = 220 if k == 0 else -220
		r.offset_top = 56
		r.offset_bottom = 64
		r.visible = false
		ui.add_child(r)
		if k == 1: bar = r
		else: r.name = "Under"

func _process(dt: float) -> void:
	t += dt
	if note == null: return
	if info.is_empty():
		if t > 0.8: note.text = "Проверяю обновление" + ("\nЛюбая клавиша: играть сейчас" if t > 3.0 else "")
		return
	quiet += dt
	if net.get_downloaded_bytes() != heard:
		heard = net.get_downloaded_bytes()
		quiet = 0.0
	if quiet > STALL:
		net.cancel_request()
		_give("связь оборвалась")
		return
	var part := clampf(net.get_downloaded_bytes() / maxf(1.0, float(info.size)), 0, 1)
	note.text = "Обновление до версии %d: %d%%" % [info.build, roundi(part * 100)] + ("\nEsc: играть в прежней" if t > 15.0 else "")
	bar.visible = true
	bar.get_parent().get_node("Under").visible = true
	bar.offset_right = -220 + 440 * part

## Годится ли запись о версии. Сеть могла отдать что угодно.
static func read(body: PackedByteArray) -> Dictionary:
	var d: Variant = JSON.parse_string(body.get_string_from_utf8()) if body.size() < 4000 else null
	if not d is Dictionary: return {}
	var file: String = str(d.get("file", ""))
	var size := int(str(d.get("size", 0)).to_float())
	var sum: String = str(d.get("sha256", ""))
	if not file.is_valid_filename() or not file.ends_with(".pck") or size <= 0 or size > MOST or sum.length() != 64: return {}
	return {"build": int(str(d.get("build", 0)).to_float()), "base": int(str(d.get("base", 0)).to_float()), "file": file, "size": size, "sha256": sum}

func _asked(result: int, code: int, _head: PackedStringArray, body: PackedByteArray) -> void:
	if done: return
	var d := read(body) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else {}
	if d.is_empty():
		if tries < 2 and result == HTTPRequest.RESULT_TIMEOUT: _ask()
		else: _give("нет связи" if result != HTTPRequest.RESULT_SUCCESS else "ответ не разобрать")
		return
	var s := ConfigFile.new()
	s.load(STATE)
	var own := int(str(ProjectSettings.get_setting("application/config/version", "0")))
	if d.build > build and (d.build == int(s.get_value("pack", "bad", 0)) or own < d.base):      # base - самая старая установка, которой подходит эта версия
		info = d
		_give("не запустилась" if own >= d.base else "нужна новая установка")
		return
	if d.build <= build:
		if s.has_section("miss"):
			s.erase_section("miss")
			s.save(STATE)
		_play()
		return
	info = d
	t = 0.0
	DirAccess.make_dir_recursive_absolute(DIR)
	net.timeout = 0.0                                # медленная сеть не помеха, пока байты идут: следит _process
	net.download_file = DIR + "/part"
	net.request_completed.connect(_got, CONNECT_ONE_SHOT)
	if net.request(feed + str(d.file)) != OK: _give("не вышло начать загрузку")

func _got(result: int, code: int, _head: PackedStringArray, _body: PackedByteArray) -> void:
	if done: return
	net.download_file = ""
	var part := DIR + "/part"
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(part) or FileAccess.get_sha256(part) != info.sha256:
		if FileAccess.file_exists(part): DirAccess.remove_absolute(part)
		_give("связь оборвалась" if result != HTTPRequest.RESULT_SUCCESS else "файл пришёл битым")
		return
	var pack := DIR + "/%d.pck" % info.build         # имя у каждой версии своё: прежняя ещё открыта
	if DirAccess.rename_absolute(part, pack) != OK:
		_give("не записать на диск")
		return
	var s := ConfigFile.new()
	s.load(STATE)
	s.set_value("pack", "build", info.build)
	s.set_value("pack", "starts", 1)
	if s.has_section("miss"): s.erase_section("miss")
	s.save(STATE)
	if ProjectSettings.load_resource_pack(pack): build = info.build
	_play()

func _play() -> void:
	if done: return
	done = true
	set_process(false)
	var main: GDScript = load("res://weight/main.gd")
	if main == null or not main.can_instantiate():    # новая версия не собралась: выбросить её, прежняя вернётся со следующего запуска
		var s := ConfigFile.new()
		s.load(STATE)
		s.set_value("pack", "starts", 9)
		s.save(STATE)
		if note == null: _draw_wait()
		note.text = "Обновление не подошло. Закрой игру и открой снова"
		return
	get_tree().change_scene_to_file.call_deferred("res://weight/main.tscn")

## Игра открылась и работает: эту версию можно запускать и дальше, а прошлые удалить.
static func fine() -> void:
	var s := ConfigFile.new()
	if s.load(STATE) != OK or int(s.get_value("pack", "starts", 0)) == 0: return
	s.set_value("pack", "starts", 0)
	s.save(STATE)
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".pck") and f != "%d.pck" % int(s.get_value("pack", "build", 0)): DirAccess.remove_absolute(DIR + "/" + f)

## Почему в прошлый раз не обновились: {build, why}; пусто - всё в порядке.
static func missed() -> Dictionary:
	var s := ConfigFile.new()
	if s.load(STATE) != OK or not s.has_section("miss"): return {}
	return {"build": int(s.get_value("miss", "build", 0)), "why": str(s.get_value("miss", "why", ""))}

## Кнопка «Обновить»: попробовать заново с чистого листа, даже если эта версия уже не запускалась.
static func again() -> void:
	var s := ConfigFile.new()
	s.load(STATE)
	s.set_value("pack", "bad", 0)
	s.save(STATE)

## Приложение вернули на экран, не закрывая: нет ли новой версии. Встанет она при следующем запуске.
static func ask(host: Node, own: int, then: Callable) -> void:
	if shop() == "": return
	var q := HTTPRequest.new()
	q.timeout = 15.0
	host.add_child(q)
	q.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		q.queue_free()
		var d := read(body) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else {}
		if not d.is_empty() and d.build > own: then.call(d.build))
	if q.request(shop() + "version.json") != OK: q.queue_free()
