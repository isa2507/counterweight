class_name WeightMenu
extends Control
## Меню. Живую сцену с бойцом рисует WeightHall позади, здесь слова, выбор и переходы.
## Устройство одно на всех экранах: слева боец, посередине то, о чём экран, справа столбец с гирькой-указателем.

signal go(what: String)
signal preferences_changed(key: String)

const INK := Color("11100f")
const BONE := Color("f2e6d3")
const DIM := Color("a89a89")
const EMBER := Color("dc3c25")
const HOT := Color("f49062")
const SAND := Color("d9a06a")
const LINE := Color("453831")
# не preload: в браузере игра идёт прямо из исходных файлов, шрифты там грузит Assets
static var FONT := Assets.typeface("res://assets/weight/menu/PlexRegular.ttf")
static var BOLD := Assets.typeface("res://assets/weight/menu/PlexBold.ttf")
static var HEAD := Assets.typeface("res://assets/weight/menu/SofiaBlack.ttf")
static var NAV := Assets.typeface("res://assets/weight/menu/SofiaBold.ttf")
const VERSION := "19"            # и в project.godot, config/version: приложение сравнивает его с выложенной версией
const POWER := ["Обычные", "Сильные", "Чемпионские"]
const TOUR := ["По очереди", "Литейная", "Котельная", "Цех", "Цепной док", "Ледяная кузня"]
const MID := 760.0               # середина содержания, левый и правый его край, столбец справа
const L := 466.0
const R := 1036.0
const SIDE := 1084.0
enum { ALL, DUEL, EDGE, FREE, DRILL }                # что выбрано на главном экране
const MODES := ["Все против всех", "Дуэль", "Выбей с арены", "Свободный бой", "Разминка"]
const LESSONS := [["Основы", "drill"], ["Точный перехват", "precision_drill"], ["Бой у края", "drill_edge"]]
const LEAVES := ["fight", "duel", "play_edge", "play_free", "play_lab", "drill", "precision_drill", "drill_edge"]      # с этих кнопок боец уезжает вниз, в бой

var ladder: WeightLadder
var hud: WeightHud
var hall := WeightHall.new()
var replay_ready := false
var match_stats: Dictionary = {} # точные числа из симуляции, без догадок
# Старые ключи «вкл/выкл» читаются и дальше: сохранения прежних версий не ломаются.
const OPTIONS := ["sfx_on","music_on","assist","calm","tips"]
const VOLUME_LEVELS := [25,50,75,100]
const FPS_LEVELS := [60,120,0] # 0 means no application-imposed cap
const EXTRA_PREFS := ["sfx_level","music_level","fps_limit","camera_close","fullscreen","glow","pick","power"]
var sfx_on := true
var music_on := true
var assist := true
var calm := false
var tips := true
var sfx_level := 100
var music_level := 100
var fps_limit := 120
var camera_close := true # preserve the existing close-camera default
var fullscreen := false
var glow := true                      # живой свет в бою
var pick: int = ALL                   # какой бой висит на цепи
var power := 1                        # сила ботов в боях без очков
var settings_tab := "audio"
var settings_return := "home"
var league_return := "home"

func _valid_pref_int(raw: Variant, fallback: int, allowed: Array) -> int:
	if not (raw is int or raw is float or raw is String and raw.is_valid_int()): return fallback
	if raw is float and (is_nan(raw) or is_inf(raw) or raw!=floorf(raw)): return fallback
	var n := WeightLadder._number(raw,fallback)
	return n if n in allowed else fallback

func _valid_pref_bool(raw: Variant,fallback: bool) -> bool:
	if raw is bool: return raw
	if raw is int and raw in [0,1]: return raw==1
	if raw is String:
		if raw.to_lower() in ["true","1"]: return true
		if raw.to_lower() in ["false","0"]: return false
	return fallback

func _prefs_config() -> ConfigFile:
	var data := ConfigFile.new()
	for k in OPTIONS+EXTRA_PREFS: data.set_value("menu",k,get(k))
	return data

func _apply_prefs_config(data: ConfigFile) -> void:
	for k in OPTIONS: set(k,_valid_pref_bool(data.get_value("menu",k,get(k)),bool(get(k))))
	sfx_level=_valid_pref_int(data.get_value("menu","sfx_level",100),100,VOLUME_LEVELS)
	music_level=_valid_pref_int(data.get_value("menu","music_level",100),100,VOLUME_LEVELS)
	fps_limit=_valid_pref_int(data.get_value("menu","fps_limit",120),120,FPS_LEVELS)
	camera_close=_valid_pref_bool(data.get_value("menu","camera_close",true),true)
	fullscreen=_valid_pref_bool(data.get_value("menu","fullscreen",false),false)
	glow=_valid_pref_bool(data.get_value("menu","glow",true),true)
	pick=_valid_pref_int(data.get_value("menu","pick",ALL),ALL,range(MODES.size()))
	power=_valid_pref_int(data.get_value("menu","power",1),1,range(POWER.size()))

func _settings_data(write: bool) -> void:
	var web := OS.has_feature("web")
	var path := "user://counterweight_settings.cfg"
	if write:
		var data := _prefs_config()
		if web: JavaScriptBridge.eval("try { localStorage.setItem('cwPrefs', %s) } catch {}" % JSON.stringify(data.encode_to_text()),true)
		elif OS.has_feature("pc"):
			if not _write_prefs(path,data):push_warning("COUNTERWEIGHT: настройки не записаны; предыдущая запись оставлена.")
		else: data.save(path)
		return
	var data := ConfigFile.new()
	if web:
		var raw=JavaScriptBridge.eval("(() => { try { return localStorage.getItem('cwPrefs') } catch {return null} })()",true)
		if not raw is String or data.parse(raw)!=OK: return
	elif OS.has_feature("pc"):
		if not _read_prefs(path,data):return
	elif data.load(path)!=OK: return
	_apply_prefs_config(data)

## The same replace-after-complete-write contract as the PC rank file.
static func _read_prefs(path:String,data:ConfigFile)->bool:
	if FileAccess.file_exists(path) and data.parse(FileAccess.get_file_as_string(path))==OK:return true
	data.clear()
	return FileAccess.file_exists(path+".bak") and data.parse(FileAccess.get_file_as_string(path+".bak"))==OK

static func _write_prefs(path:String,data:ConfigFile)->bool:
	if FileAccess.file_exists(path):
		var old:=ConfigFile.new()
		var raw:=FileAccess.get_file_as_string(path)
		if old.parse(raw)==OK and not WeightLadder._write_then_replace(path+".bak",raw):return false
	return WeightLadder._write_then_replace(path,data.encode_to_text())

func _commit_pref(key: String) -> void:
	_settings_data(true)
	preferences_changed.emit(key)
	queue_redraw()

## The game calls this after an external F11 window-mode change. Do not emit a
## preference signal again: the display has already been applied by WeightHud.
func sync_fullscreen(value: bool) -> void:
	fullscreen=value
	_settings_data(true)
	queue_redraw()

func _desktop_settings() -> bool: return WeightView.PC or not OS.has_feature("web") and not OS.has_feature("mobile")

## Своё окно, свой выход: в браузере и на телефоне этим распоряжается не игра.
func _own_window() -> bool: return not OS.has_feature("web") and not OS.has_feature("mobile")
var screen := ""                      # "", home, modes, looks, league, settings, pause, result, exit, lab
var mode := 1                         # чей это итог или пауза
var edge := false                     # и это был бой «Выбей с арены»
var head := ""                        # заголовок итога
var won := {}                         # итог лестницы из WeightLadder.result
var duel_won := {}                    # итог лиги дуэлей из WeightDuels.result
var lines: PackedStringArray = []     # цифры боя
var t := 0.0                          # сколько экран открыт
var last_paint := -1.0
var hover_weights := {}
var areas := []                       # [прямоугольник, что нажато]
var audit_text := false               # для проверки: запомнить, где лежат надписи
var text_bounds: Array[Dictionary] = []
var down := ""
var keyboard_action := ""
var menu_joypad := false
var controls_pad := false
var joy_axis := Vector2.ZERO
var joy_latched := false
var pointer_anchor := Vector2.ZERO
var finger := 0                       # какой палец нажал: второй палец на экране не мешает
var glass := false                    # последним было касание: поднятый палец ни над чем не висит
var tour := 0                         # арена в боях без очков
var lesson := 0                       # урок разминки
var part := 0                         # что выбираем в доспехах: шлем, ядро, броня
var trial := -1                       # примерка на телефоне: что нажали, хотя оно ещё закрыто
var page := 0                         # лиги: восьмёрка, дуэли, соперники
var rang := -1                        # уже прозвучал новый ранг
var up_at := 0.0
var leaving := ""                     # куда уходим, пока площадка едет вниз
var leave_t := 0.0
var spoke := ""                       # над чем гирька звякнула последний раз
var cover := 0.0                      # плита едет мимо названия: оно гаснет, пока та не встанет
var master := false                   # видна кнопка мастерской: хозяин страницы или пять касаний по номеру версии
var knocks := 0
var newer := 0                   # вышла версия новее, встанет при следующем запуске
var lab := {"league": 0, "arena": 0, "forge": 0, "god": 0, "meter": 0, "ring": 0}      # что выставлено в мастерской; ring: 0 восемь бойцов, 1 «Выбей с арены», 2 прежний бой на четверых
const LAB := {"league": 5, "arena": 5, "forge": 5, "god": 2, "meter": 2, "ring": 3}
const BUILD := ["Пустой", "Таран", "Взрыв", "Рикошет", "Все усиления"]
var bell: Callable                    # звук: имя, громкость, высота

func _ready() -> void:
	_settings_data(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	add_child(hall)
	visible = false

func open(s: String) -> void:
	var fresh := not visible
	screen = s
	trial = -1
	visible = true
	leaving = ""
	if hud!=null and hud.gamepad_mode: menu_joypad=true
	t = 0.0
	last_paint = -1.0
	hover_weights.clear()
	joy_axis=Vector2.ZERO
	joy_latched=false
	down = ""
	keyboard_action = ""
	pointer_anchor=get_local_mouse_position()
	rang = -1
	hall.calm = calm
	hall.bell = bell
	if fresh and s != "pause": hall.arrive()
	queue_redraw()

func close() -> void:
	screen = ""
	visible = false

func _at() -> Vector2: return Vector2.INF if glass and down == "" else get_local_mouse_position()

func _hovered(action: String) -> bool:
	if keyboard_action!="": return keyboard_action==action
	var at := _at()
	for item: Array in areas:
		if item[1]==action and item[0].has_point(at): return true
	return false

func _hover_amount(action: String) -> float:
	return float(_hovered(action)) if calm else float(hover_weights.get(action,0.0))

func _process(dt: float) -> void:
	if not visible: return
	t+=dt
	hall.calm = calm
	if leaving != "":
		leave_t += dt
		hall.gone = clampf(leave_t / 0.40, 0.0, 1.0)
		self_modulate.a = 1.0 - clampf(leave_t / 0.12, 0.0, 1.0)
		if leave_t >= 0.42:
			var what := leaving
			leaving = ""
			hall.gone = 0.0
			go.emit(what)
		return
	self_modulate.a = 1.0 if calm else clampf(t / 0.16, 0.0, 1.0)
	var focus := _focus()
	if focus!="" and not hover_weights.has(focus): hover_weights[focus]=0.0
	var animating := false
	for key: String in hover_weights.keys():
		var old: float=hover_weights[key]
		var target := 1.0 if key==focus else 0.0
		var next := target if calm else move_toward(old,target,dt*10.0)
		if absf(next-old)>0.001: animating=true
		if next<0.001 and target==0.0: hover_weights.erase(key)
		else: hover_weights[key]=next
	if focus != spoke:                               # гирька перекатилась на другую строку
		spoke = focus
		if focus != "" and t > 0.25 and bell.is_valid(): bell.call("press", -27.0, 1.5)
	var way := 0.0 if calm or not screen in ["home", "modes"] else clampf((-hall.hoist - 36.0) / 110.0, 0.0, 1.0)
	if way != cover:
		cover = way
		animating = true
	var result_motion := screen=="result" and t<3.9
	if (result_motion or animating or t<0.30) and t-last_paint>=1.0/60.0-0.0005:
		last_paint=t
		queue_redraw()

func _focus() -> String:
	if keyboard_action != "": return keyboard_action
	var at := _at()
	for item: Array in areas:
		if item[0].has_point(at): return item[1]
	return ""

func _fight() -> String: return ["fight", "duel", "play_edge", "play_free", LESSONS[lesson][1]][pick]

# Keyboard and gamepad menu navigation. Gameplay input still belongs to WeightHud.
# Start on the main action, then use actual hit-rect geometry for directional focus.
func _primary_index(targets: Array) -> int:
	var wanted := "back"
	match screen:
		"home": wanted=_fight()
		"modes": wanted="mode_%d" % pick
		"settings": wanted="settings_tab_"+settings_tab
		"looks": wanted="part_%d" % part
		"league": wanted="page_%d" % page
		"pause": wanted="resume"
		"lab": wanted="play_lab"
		"result": wanted=_again()
	for i in targets.size():
		if targets[i][1]==wanted: return i
	return 0

func _nav_key(key: Key, repeated := false, reverse := false) -> void:
	if not visible or screen=="" or t<0.25 or leaving!="": return
	if key == KEY_ESCAPE:
		if repeated or screen == "pause": return
		if screen == "home":
			if _own_window(): _tap("exit_game")
			else: return
		elif screen == "lab": _tap("lab_out")
		elif screen == "result": _tap("home")
		else: _tap("back")
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	var targets: Array = []
	for a: Array in areas:
		if a[1] != "version": targets.append(a)
	if targets.is_empty(): return
	var current := -1
	for i in targets.size():
		if targets[i][1] == keyboard_action: current = i
	if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if repeated: return
		if current < 0: current = _primary_index(targets)
		_tap(targets[current][1])
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_TAB:
		current = _primary_index(targets) if current<0 else posmod(current+(-1 if reverse else 1),targets.size())
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		if current<0: current=_primary_index(targets)
		else:
			var dir := Vector2.LEFT if key == KEY_LEFT else Vector2.RIGHT if key == KEY_RIGHT else Vector2.UP if key == KEY_UP else Vector2.DOWN
			var origin: Vector2 = targets[current][0].get_center()
			var best := INF
			var next := current
			for i in targets.size():
				var delta: Vector2 = targets[i][0].get_center()-origin
				var forward := delta.dot(dir)
				if forward <= 1.0: continue
				var score := forward+absf(delta.cross(dir))*2.4
				if score<best: best=score; next=i
			current=next
	else: return
	keyboard_action=targets[current][1]
	pointer_anchor=get_local_mouse_position()
	queue_redraw()
	get_viewport().set_input_as_handled()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed: return
	menu_joypad=false
	var key: Key = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	_nav_key(key,e.echo,e.shift_pressed)

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if absf(e.axis_value)>0.25: menu_joypad=true
		if e.axis==JOY_AXIS_LEFT_X: joy_axis.x=e.axis_value
		else: joy_axis.y=e.axis_value
		if joy_axis.length()<0.34: joy_latched=false
		elif joy_axis.length()>0.68 and not joy_latched:
			joy_latched=true
			if absf(joy_axis.x)>absf(joy_axis.y): _nav_key(KEY_RIGHT if joy_axis.x>0 else KEY_LEFT)
			else: _nav_key(KEY_DOWN if joy_axis.y>0 else KEY_UP)
		return
	if not e is InputEventJoypadButton or not e.pressed: return
	menu_joypad=true
	match e.button_index:
		JOY_BUTTON_A: _nav_key(KEY_ENTER)
		JOY_BUTTON_B:
			if screen=="pause":
				_tap("resume")
				get_viewport().set_input_as_handled()
			else: _nav_key(KEY_ESCAPE)
		JOY_BUTTON_DPAD_LEFT: _nav_key(KEY_LEFT)
		JOY_BUTTON_DPAD_RIGHT: _nav_key(KEY_RIGHT)
		JOY_BUTTON_DPAD_UP: _nav_key(KEY_UP)
		JOY_BUTTON_DPAD_DOWN: _nav_key(KEY_DOWN)

func _gui_input(e: InputEvent) -> void:
	if e.device != InputEvent.DEVICE_ID_EMULATION: glass = e is InputEventScreenTouch      # мышь изображает палец, палец - мышь: верим только настоящему
	if e is InputEventMouseMotion:
		# A stationary mouse must not compete with keyboard/controller focus.
		if e.position.distance_to(pointer_anchor)>4.0 or e.relative.length()>3.0:
			keyboard_action=""
			menu_joypad=false
			pointer_anchor=e.position
		queue_redraw()
		return
	if e is InputEventMouseButton or e is InputEventScreenTouch: menu_joypad=false
	keyboard_action = ""
	var touch := e is InputEventScreenTouch
	if not touch and not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION): return
	if t < 0.25 or leaving != "": return
	var id: int = e.index if touch else 0
	queue_redraw()
	var hit := ""
	for a: Array in areas:
		if a[0].has_point(e.position): hit = a[1]
	if e.pressed:
		down = hit
		finger = id
	elif id == finger:
		if hit != "" and hit == down: _tap(hit)
		down = ""
func _tap(what: String) -> void:
	if not what.begins_with("volume_sfx_"): bell.call("grab")
	if what in LEAVES and not (paused_() and what != "resume"):
		if calm or DisplayServer.get_name() == "headless": go.emit(what)      # проверкам без экрана ждать нечего
		else:
			leaving = what
			leave_t = 0.0
			bell.call("yank", -9.0, 0.8)
		return
	var tail := what.get_slice("_", what.get_slice_count("_") - 1)
	var n := int(tail)
	if what.begins_with("mode_"):
		pick = clampi(n, 0, MODES.size() - 1)
		_commit_pref("pick")
	elif what in ["power_1", "power_2"]:             # 1 вперёд, 2 назад
		power = posmod(power + (1 if n == 1 else -1), POWER.size())
		_commit_pref("power")
	elif what in ["tour_1", "tour_2"]:
		for k in TOUR.size():
			tour = posmod(tour + (1 if n == 1 else -1), TOUR.size())
			if tour == 0 or ladder.has_arena(tour - 1): break
	elif what in ["lesson_1", "lesson_2"]: lesson = posmod(lesson + (1 if n == 1 else -1), LESSONS.size())
	elif what.begins_with("part_"):
		part = clampi(n, 0, PART.size() - 1)
		trial = -1
	elif what.begins_with("wear_"):
		if ladder.call("has_" + PART[part], n):
			ladder.set(PART[part], n)
			ladder.save()
			trial = -1
			hall.kick(0.05)
		else: trial = n
	elif what.begins_with("page_"): page = clampi(n, 0, 2)
	elif what == "version":
		knocks += 1
		if knocks >= 5: master = true
	elif what.begins_with("lab_") and what != "lab_out":                     # мастерская: выбор по кругу
		var k := what.get_slice("_", 1)
		lab[k] = posmod(lab[k] + (1 if n == 1 else -1), LAB[k])
		if k == "league": ladder.jump(lab.league)
	elif what.begins_with("settings_tab_"):
		if tail in ["audio","play","controls"] or tail=="display" and _desktop_settings(): settings_tab=tail
	elif what.begins_with("volume_"):                # ноль выключает, громкость при этом помнится
		var kind := what.get_slice("_", 1)
		if n == 0:
			set(kind + "_on", false)
			_commit_pref(kind + "_on")
		elif n in VOLUME_LEVELS:
			set(kind + "_level", n)
			_commit_pref(kind + "_level")
			if not get(kind + "_on"):
				set(kind + "_on", true)
				_commit_pref(kind + "_on")
		bell.call("grab")
	elif what.begins_with("fps_"):
		if n in FPS_LEVELS and n != fps_limit:
			fps_limit = n
			_commit_pref("fps_limit")
	elif what.begins_with("camera_"): _set_pref("camera_close", n == 1)
	elif what.begins_with("fullscreen_"): _set_pref("fullscreen", n == 1)
	elif what.begins_with("glow_"): _set_pref("glow", n == 1)
	elif what.begins_with("calm_"): _set_pref("calm", n == 1)
	elif what.begins_with("tips_"): _set_pref("tips", n == 1)
	elif what.begins_with("assist_"): _set_pref("assist", n == 1)
	elif what == "keys_0": controls_pad = false
	elif what == "keys_1": controls_pad = true
	elif what == "settings":
		settings_return="pause" if screen=="pause" else "home"
		controls_pad = menu_joypad
		open("settings")
	elif what == "exit_game": open("exit")
	elif what == "league":
		league_return = "result" if screen == "result" else "home"
		page = 1 if (pick == DUEL if screen == "home" else mode == 4) else 0
		open("league")
	elif what == "looks":
		league_return = "result" if screen == "result" else "home"
		open("looks")
	elif what == "modes": open("modes")
	elif what == "back":
		if screen in ["league", "looks"] and league_return == "result":
			league_return = "home"
			open("result")
			t = 3.8                                      # итог уже показан: второй раз не празднуем
			rang = int(won.get("rank_to",-1)) if int(won.get("rank_to",-1)) > int(won.get("rank_from",-1)) else -1
			up_at = 0.0
		elif screen == "settings" and settings_return == "pause":
			settings_return = "home"
			open("pause")
		else: open("home")
	else: go.emit(what)
	queue_redraw()

func paused_() -> bool: return screen == "pause"

func _set_pref(key: String, value: bool) -> void:
	if get(key) == value: return
	set(key, value)
	_commit_pref(key)

# ---------- рисование ----------
func _text(f: Font, at: Vector2, s: String, size_: int, col: Color, align := 0, wide := 0.0) -> float:
	var preferred := size_
	if wide>0:
		while size_>14 and f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x>wide: size_-=1
	var w := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x
	var from := at-Vector2([w/2,0.0,w][align],-size_*0.35)
	draw_string(f,from,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size_,col)
	if audit_text and not s.is_empty():
		var bounds := Rect2(from-Vector2(0,f.get_ascent(size_)),Vector2(w,f.get_height(size_)))
		text_bounds.append({"text":s,"bounds":bounds,"size":size_,"preferred":preferred,"width":wide})
	return w

func _pic(k: int, at: Vector2, size_: float, rot := 0.0, col := Color.WHITE) -> void:      # вид сверху, как в бою; size_ - сторона клетки поля на экране
	draw_set_transform(at, rot, Vector2(size_, size_))
	draw_texture_rect_region(hud.atlas, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 7) * 320 + 5, (k / 7) * 320 + 5, 310, 310), col)
	draw_set_transform(Vector2.ZERO)

func _bust(i: int, at: Vector2, z: float, col := Color.WHITE) -> void:      # голова из портрета
	draw_texture_rect_region(WeightHall._pic("heads"), Rect2(at - Vector2.ONE * z / 2.0, Vector2.ONE * z), Rect2(i * 256 + 1, 1, 254, 254), col)

func _cup(n: int, at: Vector2, z: float, col := Color.WHITE, kind := "cups") -> void:
	draw_texture_rect_region(WeightHall._pic(kind), Rect2(at - Vector2.ONE * z / 2.0, Vector2.ONE * z), Rect2(n * 384 + 1, 1, 382, 382), col)

func _plate(r: Rect2, fill: Color, cut := 12.0) -> void:
	var a := r.position
	var b := r.end
	draw_colored_polygon(PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)]), fill)

func _chevron(at: Vector2, h: float, col: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-0.46, -1) * h, at + Vector2(0.46, 0) * h, at + Vector2(-0.46, 1) * h]), col, maxf(2.2, absf(h) * 0.30), true)

func _bar(at: Vector2, w: float, part_: float, h := 4.0) -> void:
	draw_rect(Rect2(at, Vector2(w, h)), LINE)
	if part_ > 0.0: draw_rect(Rect2(at, Vector2(w * clampf(part_, 0.0, 1.0), h)), EMBER)

## Единственная тяжёлая кнопка экрана.
func _main(o: Vector2, label: String, action: String, y := 578.0) -> void:
	var r := Rect2(o + Vector2(MID - 173.5, y), Vector2(347, 78))
	areas.append([r, action])
	var k := _hover_amount(action)
	var c := EMBER.lerp(Color("f4502f"), k)
	if down == action: c = c.darkened(0.2)
	_plate(r.grow(2.0 * k), c, 12.0)
	_text(HEAD, r.get_center() + Vector2(0, 1), label, 54, BONE, 0, r.size.x - 40)
	hall.flare = maxf(hall.flare, k)

## Столбец справа. Гирька висит у выбранного, а под рукой перекатывается к тому, на что смотришь.
## loose: выбранного ещё нет, это только первая строка (пауза, выход) - светлой остаётся одна.
func _side(o: Vector2, items: Array, current := "", y0 := 254.0, x := SIDE, loose := false) -> void:
	var step := 52.0 if hud == null or hud.desk else 64.0
	var spot := Vector2(o.x + x - 27.0, o.y + y0 - 58.0)
	var over := Vector2.INF
	var busy := loose and items.any(func(it: Array) -> bool: return it[1] != current and _focus() == it[1])
	for n in items.size():
		var y := o.y + y0 + n * step
		var action: String = items[n][1]
		areas.append([Rect2(o.x + x - 46.0, y - step / 2.0, 232.0, step), action])
		var k := _hover_amount(action)
		_text(NAV, Vector2(o.x + x, y), items[n][0].to_upper(), 31, BONE if action == current and not busy else DIM.lerp(BONE, k), 1, 184)
		if action == current: spot.y = y
		if _hovered(action): over = Vector2(spot.x, y)
	hall.mark = spot if over == Vector2.INF else over
	if not hall.marked: hall.ball = hall.mark
	hall.marked = true

func _title(o: Vector2, small: String, big: String) -> void:
	_text(BOLD, o + Vector2(MID, 44), small, 17, Color(SAND, 1.0 - cover), 0, 440)
	_text(HEAD, o + Vector2(MID, 87), big.to_upper(), 70, Color(BONE, 1.0 - cover), 0, 470)

## Заголовок внутреннего экрана: слева, под ним одна строка.
func _headline(o: Vector2, big: String, small: String) -> void:
	_text(HEAD, o + Vector2(L, 70), big.to_upper(), 58, BONE, 1, R - L)
	_text(FONT, o + Vector2(L, 111), small, 17, DIM, 1, R - L)

## Выбор по кругу: стрелки по бокам, сама строка тоже листает вперёд.
func _stepper(o: Vector2, y: float, label: String, value: String, key: String, x := MID - 173.5, w := 347.0) -> void:
	_text(FONT, o + Vector2(x, y), label, 18, DIM, 1, w * 0.4)
	var from := x + w * 0.40
	var back := Rect2(o + Vector2(from, y - 18), Vector2(36, 36))
	var fore := Rect2(o + Vector2(from + 36, y - 18), Vector2(w * 0.60 - 36, 36))
	areas.append([back, key + "_2"])
	areas.append([fore, key + "_1"])
	var a := _hover_amount(key + "_2")
	var b := _hover_amount(key + "_1")
	_chevron(back.get_center() + Vector2(4, 0), -7, DIM.lerp(EMBER, a))
	_chevron(Vector2(fore.end.x - 6, fore.get_center().y), 7, DIM.lerp(EMBER, b))
	_text(BOLD, Vector2((back.end.x + fore.end.x - 12) / 2.0, o.y + y), value, 19, BONE, 0, fore.size.x - 26)

## Ранг: имя, очки, черта и что откроет следующий.
func _rank(o: Vector2, y: float, pts: float, rank: int, x := MID - 173.5, w := 347.0) -> void:
	var lo: int = WeightLadder.RANKS[rank][1]
	var hi: int = WeightLadder.RANKS[rank + 1][1] if rank + 1 < WeightLadder.RANKS.size() else -1
	_text(NAV, o + Vector2(x, y), WeightLadder.RANKS[rank][0].to_upper(), 30, BONE, 1, w * 0.62)
	_text(FONT, o + Vector2(x + w, y + 1), _count(int(pts), "очко", "очка", "очков"), 17, DIM, 2)
	_bar(o + Vector2(x, y + 20), w, (pts - lo) / float(hi - lo) if hi > 0 else 1.0)
	var gift := WeightLadder.gift(rank + 1) if hi > 0 else ""
	var left := _text(FONT, o + Vector2(x + w, y + 42), "ещё %d" % (hi - int(pts)), 15, DIM, 2) if hi > 0 else 0.0
	_text(FONT, o + Vector2(x, y + 42), "Дальше: " + gift if gift != "" else ("Дальше: ранг " + WeightLadder.RANKS[rank + 1][0] if hi > 0 else "Высший ранг"), 15, DIM, 1, w - left - 16.0)

## Пять звеньев до боя за щит.
func _links(at: Vector2, count: int, fresh := -1, blink := 0.0) -> void:
	for n in WeightDuels.LINKS:
		var c := at + Vector2(27.0 + n * 47.0, 0)
		var pts := PackedVector2Array()
		for k in 25:
			var a := PI / 2.0 + k * PI / 12.0 if k <= 12 else -PI / 2.0 + (k - 12) * PI / 12.0
			pts.append(c + Vector2((-16.0 if k <= 12 else 16.0) + cos(a) * 10.0, sin(a) * 10.0))
		pts.append(pts[0])
		var on := n < count
		var col := EMBER if on else LINE
		if on and fresh >= 0 and n >= fresh: col = EMBER.lerp(Color("ffd9a0"), blink)
		draw_polyline(pts, Color(INK, 0.9), 9.0, true)
		draw_polyline(pts, col, 4.6, true)

func _count(n: int, one: String, few: String, many: String) -> String:
	var k := n % 100
	var d := n % 10
	return "%d %s" % [n, many if k > 10 and k < 20 or d == 0 or d > 4 else one if d == 1 else few]

func _duel_line(d: WeightDuels) -> String:
	if d.champion(): return "Защит подряд: %d · рекорд %d" % [d.held, d.held_best]
	if d.keeper(): return "Бой за %s" % WeightDuels.FOR[d.shield()]
	return "Ещё %s, и бой за щит" % _count(WeightDuels.LINKS - d.links, "звено", "звена", "звеньев")

func _draw() -> void:
	areas.clear()
	if audit_text: text_bounds.clear()
	if screen == "" or ladder == null: return
	hall.ladder = ladder
	hall.wear = {}
	hall.near = 0.0
	hall.flare = 0.0
	hall.named = screen in ["home", "modes", "exit"]
	hall.bare = screen == "pause" or screen == "settings" and settings_return == "pause"
	hall.show_behind_parent = not hall.bare
	var hang := {}
	var o := Vector2((size.x - 1280.0) / 2.0, (size.y - 720.0) / 2.0)
	if hall.bare: draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.86 if screen == "pause" else 0.95))
	match screen:
		"home", "modes": hang = _home(o)
		"looks": _looks(o)
		"league": _league(o)
		"settings": _settings(o)
		"pause": _pause(o)
		"result": _result(o)
		"exit":
			_text(HEAD, o + Vector2(MID, 330), "ВЫЙТИ ИЗ ИГРЫ?", 70, BONE, 0, 520)
			_side(o, [["Остаться", "back"], ["Выйти", "exit_confirm"]], "back", 304, SIDE, true)
		"lab": _lab(o)
	hall.want = hang
	if keyboard_action != "" and not _in_side(keyboard_action):      # с клавиатуры видно, где стоишь
		for a: Array in areas:
			if a[1] == keyboard_action:
				draw_rect(a[0].grow(3), Color(BONE, 0.85), false, 2.0)
				break

func _in_side(action: String) -> bool:
	for a: Array in areas:
		if a[1] == action: return a[0].size.x == 232.0
	return false

# ---------- главный экран ----------
func _home(o: Vector2) -> Dictionary:
	var hang := {}
	match pick:
		ALL:
			var league := WeightLadder.league(ladder.rank)
			hang = {"slab": ladder.arena, "top": "cup", "n": league}
			_title(o, "%s · 8 бойцов" % WeightLadder.LEAGUES[league], WeightLadder.ARENAS[ladder.arena])
			_rank(o, 516, ladder.points, ladder.rank)
			var hi := ladder.top()
			hall.lift = (ladder.points - ladder.floor_()) / float(hi - ladder.floor_()) if hi > 0 else 1.0
			areas.append([Rect2(o + Vector2(MID - 90, 160), Vector2(180, 180)), "league"])
			hall.near = _hover_amount("league")
		DUEL:
			var d := ladder.duels
			hang = {"slab": 5, "top": "rival", "n": d.rival + 1, "metal": d.metal(), "core": d.rival % 5, "deep": 34.0}
			_title(o, "Лига дуэлей · " + ("бой за " + WeightDuels.FOR[d.shield()] if d.keeper() else WeightLadder.ARENAS[d.arena]), WeightLadder.RIVALS[d.rival].name)
			_text(FONT, o + Vector2(MID - 173.5, 515), WeightLadder.RIVALS[d.rival].say, 16, DIM, 1, 270)
			if d.champion(): _text(BOLD, o + Vector2(MID - 173.5, 547), _duel_line(d), 17, BONE, 1, 290)
			else:
				_links(o + Vector2(MID - 173.5, 547), d.links)
				_cup(d.shield(), o + Vector2(MID + 138, 530), 72, Color.WHITE, "duels")
			hall.lift = 1.0 if d.champion() else d.links / float(WeightDuels.LINKS)
			areas.append([Rect2(o + Vector2(MID - 90, 130), Vector2(180, 220)), "league"])
			hall.near = _hover_amount("league")
		EDGE, FREE:
			hang = {"slab": 6} if pick == EDGE else {"slab": tour - 1 if tour > 0 else ladder.arena}
			_title(o, "4 бойца · без очков" if pick == EDGE else "8 бойцов · без очков", MODES[pick])
			_stepper(o, 512, "Соперники", POWER[power], "power")
			_stepper(o, 548, "Арена", TOUR[tour], "tour")
			hall.lift = 0.5
		DRILL:
			hang = {"slab": 7, "top": "dummy"}
			_title(o, "Без очков", MODES[pick])
			_stepper(o, 532, "Урок", LESSONS[lesson][0], "lesson")
			hall.lift = 0.5
	_main(o, "В БОЙ" if pick != DRILL else "НАЧАТЬ", _fight())
	if pick == ALL and ladder.fights == 0 and not ladder.drill and screen == "home":      # новичку одна строка, дальше её нет
		areas.append([Rect2(o + Vector2(MID - 173.5, 662), Vector2(347, 44)), "drill"])
		_text(FONT, o + Vector2(MID, 684), "Впервые здесь? Сначала разминка", 17, DIM.lerp(BONE, _hover_amount("drill")), 0, 347)
	if screen == "modes":
		var items := []
		for n in MODES.size(): items.append([MODES[n], "mode_%d" % n])
		items.append(["Назад", "back"])
		_side(o, items, "mode_%d" % pick, 204)
		return hang
	var items := [["Режимы", "modes"], ["Доспехи", "looks"], ["Лиги", "league"], ["Настройки", "settings"]]
	if master: items.append(["Мастерская", "lab"])
	_side(o, items)
	if _own_window():
		var r := Rect2(o + Vector2(SIDE - 12, 640), Vector2(90, 44))
		areas.append([r, "exit_game"])
		_text(NAV, o + Vector2(SIDE, 662), "ВЫХОД", 22, DIM.darkened(0.25).lerp(BONE, _hover_amount("exit_game")), 1)
	var ver := Rect2(o + Vector2(1200, 640), Vector2(68, 44))
	areas.append([ver, "version"])
	_text(FONT, ver.get_center() + Vector2(24, 0), "вышла %d" % newer if newer > 0 else VERSION, 14, HOT if newer > 0 else Color(DIM, 0.45), 2)
	return hang

# ---------- доспехи ----------
const PART := ["helm", "core", "metal"]

func _name(kind: int, i: int) -> String:
	return ["Свой шлем" if i == 0 else WeightLadder.RIVALS[i - 1].name, WeightLadder.CORES[mini(i, 4)], WeightLadder.METALS[mini(i, 4)]][kind]

func _looks(o: Vector2) -> void:
	var worn: int = ladder.get(PART[part])
	var count: int = [9, 5, 5][part]
	var seen := trial if trial >= 0 else worn
	var tall := 146.0 if part == 0 else 192.0
	for i in count:
		var col := i % 3
		var row := i / 3
		var x := L - 8.0 + col * 194.0 + (97.0 if part > 0 and row == 1 else 0.0)
		var r := Rect2(o + Vector2(x, (146.0 if part == 0 else 176.0) + row * tall), Vector2(188, tall - 4.0))
		var action := "wear_%d" % i
		areas.append([r, action])
		var have: bool = ladder.call("has_" + PART[part], i)
		var k := _hover_amount(action)
		if _hovered(action): seen = i
		var c := r.get_center() - Vector2(0, 8)
		var shade := Color.WHITE if have else Color(0.30, 0.28, 0.29)
		var z := 1.0 + 0.06 * k
		match part:
			0: _bust(i, c, 118.0 * z, WeightHall.TONES[ladder.metal] * shade)
			1: draw_texture_rect_region(WeightHall._pic("balls"), Rect2(c - Vector2.ONE * 68.0 * z, Vector2.ONE * 136.0 * z), Rect2(i * 233 + 1, 1, 231, 231), shade)
			2: _bust(ladder.helm, c, 148.0 * z, WeightHall.TONES[i] * shade)
		if i == worn: draw_rect(Rect2(Vector2(c.x - 24, r.end.y - 11), Vector2(48, 3)), EMBER)
		elif not have:
			if part == 0:
				for n in WeightLadder.TROPHY: draw_rect(Rect2(Vector2(c.x - 34 + n * 14, r.end.y - 11), Vector2(11, 3)), HOT if n < ladder.taken[i - 1] else LINE)
			else: _text(FONT, Vector2(c.x, r.end.y - 9), "Ранг %d" % (WeightLadder.rank_of(PART[part], i) + 1), 15, DIM)
	hall.wear = {PART[part]: seen}
	hall.lift = 0.5
	var note := "Надето"
	if not ladder.call("has_" + PART[part], seen):
		if part == 0:
			var left: int = WeightLadder.TROPHY - ladder.taken[seen - 1]
			note = "Закрыто. Выбей этого соперника ещё %s в боях за очки" % _count(left, "раз", "раза", "раз")
		else:
			var need := WeightLadder.rank_of(PART[part], seen)
			note = "Закрыто. Откроется на ранге %s, %d очков" % [WeightLadder.RANKS[need][0], WeightLadder.RANKS[need][1]]
	elif seen != worn: note = "Нажми, чтобы надеть"
	_headline(o, _name(part, seen), note)
	# таким бойца видно в бою
	var at := o + Vector2(MID - 30, 650)
	_text(FONT, o + Vector2(L, 650), "Так тебя видно в бою", 16, DIM, 1, 180)
	var kit := {"helm": ladder.helm, "core": ladder.core, "metal": ladder.metal}
	kit[PART[part]] = seen
	var tint: Color = WeightView.METAL[kit.metal]
	var z := 74.0
	var ball_at := at + Vector2(98, 6)
	for n in 6: draw_line(at.lerp(ball_at, 0.30 + n * 0.095), at.lerp(ball_at, 0.36 + n * 0.095), WeightView.TEAM[0], 5.0 if n % 2 else 3.4, true)
	_pic(WeightView.CORES[kit.core], ball_at, z * 0.9)
	for s: float in [-0.31, 0.31]: _pic(WeightView.FIST, at + Vector2(0.23, s) * z, z, 0.0, tint)
	_pic(WeightView.BODY, at, z, 0.0, tint)
	_pic(WeightView.HELMS[kit.helm], at, z, 0.0, tint)
	_pic(WeightView.SLIT, at, z, 0.0, WeightView.TEAM[0].lightened(0.22))
	_side(o, [["Шлем", "part_0"], ["Ядро", "part_1"], ["Броня", "part_2"], ["Назад", "back"]], "part_%d" % part)

# ---------- лиги ----------
func _league(o: Vector2) -> void:
	match page:
		0: _league_all(o)
		1: _league_duels(o)
		2: _league_rivals(o)
	_side(o, [["Все против всех", "page_0"], ["Дуэли", "page_1"], ["Соперники", "page_2"], ["Назад", "back"]], "page_%d" % page)

func _trophies(o: Vector2, kind: String, now: int, got: int) -> void:
	for n in 5:
		var c := o + Vector2(L + 57 + n * 114, 188)
		_cup(n, c, 116.0 if n == now else 96.0, Color.WHITE if n < got or n == now else Color(0.26, 0.245, 0.25), kind)
		if n == now: draw_rect(Rect2(c + Vector2(-24, 64), Vector2(48, 3)), EMBER)

func _league_all(o: Vector2) -> void:
	var rank := ladder.rank
	var hi := ladder.top()
	hall.lift = (ladder.points - ladder.floor_()) / float(hi - ladder.floor_()) if hi > 0 else 1.0
	_headline(o, WeightLadder.LEAGUES[WeightLadder.league(rank)], "Боёв %d · побед %d · лучшая серия %d" % [ladder.fights, ladder.wins, ladder.best_streak])
	_trophies(o, "cups", WeightLadder.league(rank), WeightLadder.league(rank))
	for n in WeightLadder.RANKS.size():
		var y := 283.0 + n * 40.0
		var now := n == rank
		var col := BONE if now else DIM if n < rank else Color(DIM, 0.62)
		if now:
			draw_rect(Rect2(o + Vector2(L - 14, y - 15), Vector2(3, 30)), EMBER)
			_bar(o + Vector2(L, y + 17), R - L, hall.lift, 2.0)
		_text(NAV, o + Vector2(L, y), WeightLadder.RANKS[n][0].to_upper(), 25, col, 1, 170)
		_text(FONT, o + Vector2(L + 236, y), "%d" % (ladder.points if now else WeightLadder.RANKS[n][1]), 17, col, 2)
		var gift := WeightLadder.gift(n)
		_text(FONT, o + Vector2(L + 266, y), gift.substr(0, 1).to_upper() + gift.substr(1), 16, col, 1, R - L - 266)

func _league_duels(o: Vector2) -> void:
	var d := ladder.duels
	hall.lift = 1.0 if d.champion() else d.links / float(WeightDuels.LINKS)
	_headline(o, "Лига дуэлей", "Дуэлей %d · побед %d · лучшая серия %d" % [d.fights, d.wins, d.best])
	_trophies(o, "duels", d.shield(), d.taken)
	if d.champion(): _text(BOLD, o + Vector2(L, 302), "Все щиты твои", 21, BONE, 1, 250)
	else: _links(o + Vector2(L, 302), d.links)
	_text(BOLD, o + Vector2(R, 302), _duel_line(d), 19, BONE, 2, 290)
	for n in 5:
		var y := 372.0 + n * 52.0
		var now := n == d.shield() and not d.champion()
		var got := n < d.taken
		var col := BONE if now else DIM if got else Color(DIM, 0.62)
		if now: draw_rect(Rect2(o + Vector2(L - 14, y - 17), Vector2(3, 34)), EMBER)
		_text(NAV, o + Vector2(L, y), WeightDuels.SHIELDS[n].to_upper(), 25, col, 1, 200)
		_bust(WeightDuels.KEEPER[n] + 1, o + Vector2(L + 262, y), 50.0, WeightHall.TONES[n] * (Color.WHITE if now or got else Color(0.4, 0.38, 0.39)))
		_text(FONT, o + Vector2(L + 302, y), ("Отбит у хозяина: " if got else "Хозяин: ") + WeightLadder.RIVALS[WeightDuels.KEEPER[n]].name, 17, col, 1, 260)
	_text(FONT, o + Vector2(L, 640), "Победа даёт звено, победа 2:0 сразу два, поражение снимает одно.", 16, DIM, 1, R - L)
	_text(FONT, o + Vector2(L, 664), "Собери пять звеньев и вызови хозяина щита.", 16, DIM, 1, R - L)

func _league_rivals(o: Vector2) -> void:
	_headline(o, "Соперники", "Выбей каждого пять раз в боях за очки, и его шлем твой")
	hall.lift = 0.5
	for i in WeightLadder.RIVALS.size():
		var at := o + Vector2(L + (i % 2) * 292.0, 192.0 + (i / 2) * 128.0)
		var who: Dictionary = WeightLadder.RIVALS[i]
		var got: int = ladder.taken[i]
		var met: bool = who.from <= ladder.rank or got > 0 or ladder.duels.taken > 0
		_bust(i + 1, at + Vector2(46, 0), 100.0, Color.WHITE if met else Color(0.30, 0.28, 0.29))
		_text(NAV, at + Vector2(104, -34), who.name.to_upper(), 27, BONE if met else DIM, 1, 176)
		draw_multiline_string(FONT, at + Vector2(104, -8), who.say if met else "Выйдет с ранга %s" % WeightLadder.RANKS[who.from][0], HORIZONTAL_ALIGNMENT_LEFT, 170, 14, 2, DIM)
		if got >= WeightLadder.TROPHY: _text(BOLD, at + Vector2(104, 27), "Шлем твой", 15, SAND, 1, 176)
		else: for n in WeightLadder.TROPHY: draw_rect(Rect2(at + Vector2(104 + n * 22, 26), Vector2(18, 4)), HOT if n < got else LINE)
		if ladder.next.has(i): _text(FONT, at + Vector2(104, 47), "Реванш в следующем бою" if i == ladder.foe else "Выйдет в следующем бою", 14, HOT if i == ladder.foe else SAND, 1, 180)

# ---------- настройки ----------
func _options(o: Vector2, y: float, label: String, list: Array) -> void:
	_text(BOLD, o + Vector2(L, y), label, 20, BONE, 1, 214)
	var x := L + 232.0
	for it: Array in list:
		var w := BOLD.get_string_size(it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		areas.append([Rect2(o + Vector2(x - 11, y - 24), Vector2(w + 22, 48)), it[1]])
		_text(BOLD, o + Vector2(x, y), it[0], 19, BONE if it[2] else DIM.lerp(BONE, _hover_amount(it[1])), 1)
		if it[2]: draw_rect(Rect2(o + Vector2(x, y + 16), Vector2(w, 3)), EMBER)
		x += w + 23.0

func _onoff(o: Vector2, y: float, label: String, key: String, note := "") -> void:
	_options(o, y, label, [["Вкл", key + "_1", get(key)], ["Выкл", key + "_0", not get(key)]])
	if note != "": _text(FONT, o + Vector2(L, y + 31), note, 15, DIM, 1, R - L)

func _settings(o: Vector2) -> void:
	var desktop := _desktop_settings()
	if settings_tab == "display" and not desktop: settings_tab = "audio"
	var names := {"audio": "Звук", "display": "Экран", "play": "Игра", "controls": "Управление"}
	_headline(o, names[settings_tab], "Бой на паузе" if settings_return == "pause" else "Настройки")
	match settings_tab:
		"audio":
			for n in 2:
				var kind: String = ["sfx", "music"][n]
				var on: bool = get(kind + "_on")
				var list := [["Выкл", "volume_%s_0" % kind, not on]]
				if desktop:
					for v: int in VOLUME_LEVELS: list.append(["%d%%" % v, "volume_%s_%d" % [kind, v], on and get(kind + "_level") == v])
				else: list.append(["Вкл", "volume_%s_100" % kind, on])
				_options(o, 190.0 + n * 72.0, ["Эффекты", "Музыка"][n], list)
		"display":
			var y := 190.0
			if _own_window():
				_options(o, y, "Окно", [["Весь экран", "fullscreen_1", fullscreen], ["В окне", "fullscreen_0", not fullscreen]])
				_options(o, y + 72, "Кадров в секунду", [["60", "fps_60", fps_limit == 60], ["120", "fps_120", fps_limit == 120], ["Без предела", "fps_0", fps_limit == 0]])
				y += 144
			_options(o, y, "Камера", [["Ближе к бойцу", "camera_1", camera_close], ["Вся арена", "camera_0", not camera_close]])
			_text(FONT, o + Vector2(L, y + 31), "В бою её переключает клавиша V", 15, DIM, 1, R - L)
			_onoff(o, y + 86, "Живой свет", "glow", "Тени и отсветы от раскалённых ядер. На слабом компьютере выключается сам")
		"play":
			_onoff(o, 190, "Подсказки", "tips", "Напоминания о приёмах во время боя")
			_onoff(o, 276, "Спокойная картинка", "calm", "Меньше тряски и вспышек, меню стоит на месте")
			if hud == null or not hud.desk or DisplayServer.is_touchscreen_available(): _onoff(o, 362, "Помощь прицелу", "assist", "Только когда играешь пальцем")
		"controls": _controls(o)
	var items := [["Звук", "settings_tab_audio"], ["Экран", "settings_tab_display"], ["Игра", "settings_tab_play"], ["Управление", "settings_tab_controls"], ["Назад", "back"]]
	if not desktop: items.remove_at(1)
	_side(o, items, "settings_tab_" + settings_tab)

func _controls(o: Vector2) -> void:
	_options(o, 170, "Чем играешь", [["Клавиатура и мышь", "keys_0", not controls_pad], ["Геймпад", "keys_1", controls_pad]])
	var keys := [["W A S D", "Движение"], ["ЛКМ", "Держать и отпустить: раскрутка и бросок"], ["ПКМ, Q", "Поймать чужое ядро, отменить раскрутку"], ["Пробел, Shift", "Рывок по ходу движения"], ["E", "Подтянуться к своему ядру"], ["V", "Камера ближе или вся арена"], ["Esc", "Пауза"]]
	if _own_window(): keys.append(["F11", "Весь экран"])
	var pad := [["LS", "Движение"], ["RS", "Прицел"], ["RT", "Держать и отпустить: раскрутка и бросок"], ["RB", "Поймать чужое ядро, отменить раскрутку"], ["A", "Рывок по ходу движения"], ["LB", "Подтянуться к своему ядру"], ["Y", "Камера ближе или вся арена"], ["Start", "Пауза"]]
	var list: Array = pad if controls_pad else keys
	for n in list.size():
		var y := 240.0 + n * 48.0
		_text(NAV, o + Vector2(L, y), list[n][0].to_upper(), 27, SAND, 1, 200)
		_text(FONT, o + Vector2(L + 232, y), list[n][1], 18, BONE, 1, R - L - 232)

# ---------- пауза ----------
func _pause(o: Vector2) -> void:
	_text(HEAD, o + Vector2(560, 196), "ПАУЗА", 82, BONE, 1)
	var items := [["Продолжить", "resume"], ["Настройки", "settings"]]
	var note := ""
	match mode:
		0: items.append_array([["Начать заново", "retry_practice"], ["В меню", "quit"]])
		1:
			items.append(["Завершить бой", "quit"])
			if hud.sim != null: note = "Засчитается %d-е место" % maxi(2, hud.sim.players.filter(func(q): return q.alive).size())
		3: items.append(["В мастерскую", "quit"])
		4:
			items.append(["Сдаться", "quit"])
			note = "Дуэль будет проиграна"
		_: items.append(["В меню", "quit"])
	_side(o, items, "resume", 290, 562, true)
	if note != "": _text(FONT, o + Vector2(562, 290 + items.size() * (52 if hud.desk else 64) - 18), note, 16, DIM, 1)

# ---------- итог ----------
func _again() -> String: return {1: "fight", 2: "play_edge" if edge else "play_free", 3: "play_lab", 4: "duel"}.get(mode, "drill")

func _result(o: Vector2) -> void:
	hall.lift = 0.5
	if mode == 1 and not won.is_empty(): _result_ladder(o)
	elif mode == 4 and not duel_won.is_empty(): _result_duel(o)
	else: _result_plain(o)
	_main(o, "ЕЩЁ БОЙ" if mode != 4 else "БОЙ ЗА ЩИТ" if ladder.duels.keeper() else "ЕЩЁ ДУЭЛЬ", _again())
	var items := []
	if replay_ready: items.append(["Повтор", "replay"])
	if mode == 1: items.append(["Доспехи", "looks"])
	if mode == 1 or mode == 4: items.append(["Лиги", "league"])
	items.append(["Мастерская", "lab"] if mode == 3 else ["В меню", "home"])
	_side(o, items)
	for line in lines:
		if line.begins_with("Совет:"):
			_text(FONT, o + Vector2(MID, 686), line, 16, DIM, 0, R - L)
			break

func _result_head(o: Vector2, right: String, col: Color) -> void:
	_text(HEAD, o + Vector2(L, 76), head.to_upper(), 76, BONE, 1, R - L - 130)
	if right != "": _text(HEAD, o + Vector2(R, 76), right, 76, col, 2, 150)

func _deeds() -> String:
	if match_stats.is_empty(): return ""
	return "Попаданий %d из %d · выбито %d · перехватов %d" % [int(match_stats.get("hits", 0)), int(match_stats.get("throws", 0)), int(match_stats.get("kills", 0)), int(match_stats.get("catches", 0))]

func _result_ladder(o: Vector2) -> void:
	var now := 3.8 if calm else t
	var delta := int(won.to) - int(won.from)
	_result_head(o, "%+d" % delta if delta != 0 else "0", HOT if delta > 0 else DIM)
	_text(FONT, o + Vector2(L, 124), _deeds(), 16, DIM, 1, R - L)
	var y := 168.0
	for i in won.rows.size():                         # строки очков выезжают по одной
		var k := clampf((now - 0.25 - i * 0.20) * 5.0, 0, 1)
		if k <= 0: continue
		var v: int = won.rows[i][1]
		_text(FONT, o + Vector2(L, y + i * 31), won.rows[i][0], 19, Color(BONE, k), 1, 400)
		_text(BOLD, o + Vector2(R, y + i * 31), "%+d" % v if v != 0 else "0", 20, Color(HOT if v > 0 else DIM, k), 2)
	var from: float = 0.4 + won.rows.size() * 0.20
	var part_ := smoothstep(0, 1, clampf((now - from) / 0.9, 0, 1))
	var pts := lerpf(won.from, won.to, part_)
	var rank: int = won.rank_from
	while rank < won.rank_to and pts >= WeightLadder.RANKS[rank + 1][1]: rank += 1
	if rank > won.rank_from and rang != rank:
		rang = rank
		up_at = t
		bell.call("win")
		hall.kick(0.12)
	var lo: int = WeightLadder.RANKS[rank][1]
	var hi: int = WeightLadder.RANKS[rank + 1][1] if rank + 1 < WeightLadder.RANKS.size() else -1
	hall.lift = clampf((pts - lo) / float(hi - lo), 0.0, 1.0) if hi > 0 else 1.0
	var flash := clampf(1.0 - (t - up_at) / 0.9, 0, 1) if rang > 0 and not calm else 0.0
	_cup(WeightLadder.league(rank), o + Vector2(L + 62, 372), 128.0 + 26.0 * flash)
	areas.append([Rect2(o + Vector2(L, 306), Vector2(124, 132)), "league"])
	var x := L + 150.0
	var up := rang > 0
	_text(BOLD, o + Vector2(x, 326), ("Новая лига!" if WeightLadder.league(rang) > WeightLadder.league(won.rank_from) else "Новый ранг!") if up else WeightLadder.LEAGUES[WeightLadder.league(rank)], 17, HOT if up else SAND, 1)
	_rank(o, 358, pts, rank, x, R - x)
	if up: _text(BOLD, o + Vector2(x, 428), "Открыто: " + WeightLadder.gift(rang), 17, HOT, 1, R - x)
	elif not won.helms.is_empty(): _text(BOLD, o + Vector2(x, 428), "Твой трофей: шлем «%s»" % WeightLadder.RIVALS[won.helms[0]].name, 17, HOT, 1, R - x)
	elif int(won.to) == int(won.from) and delta == 0 and won.rows[0][1] < 0: _text(FONT, o + Vector2(x, 428), "Ниже ранга очки не опускаются", 15, DIM, 1, R - x)
	_text(FONT, o + Vector2(L, 486), "Дальше", 17, DIM, 1)
	_text(NAV, o + Vector2(L, 514), WeightLadder.ARENAS[ladder.arena].to_upper(), 27, BONE, 1, 160)
	for n in 3:
		var i: int = ladder.next[n]
		var c := o + Vector2(L + 232 + n * 128, 498)
		_bust(i + 1, c, 84.0)
		_text(BOLD if i == ladder.foe else FONT, c + Vector2(0, 50), "Реванш +%d" % WeightLadder.REVENGE if i == ladder.foe else WeightLadder.RIVALS[i].name, 15, HOT if i == ladder.foe else DIM, 0, 124)

func _result_duel(o: Vector2) -> void:
	var d := ladder.duels
	var now := 3.8 if calm else t
	var was: Dictionary = duel_won.was
	_result_head(o, "%d:%d" % [int(match_stats.get("round_wins", 0)), int(match_stats.get("round_losses", 0))], HOT if duel_won.won else DIM)
	_text(FONT, o + Vector2(L, 124), "Попаданий %d из %d · перехватов %d · уклонений %d" % [int(match_stats.get("hits", 0)), int(match_stats.get("throws", 0)), int(match_stats.get("catches", 0)), int(match_stats.get("dodges", 0))], 16, DIM, 1, R - L)
	var fresh: bool = duel_won.fresh
	var done := now > 0.8
	var shield: int = was.shield
	_cup(shield, o + Vector2(L + 92, 262), 176.0 + (30.0 * clampf(1.0 - (now - 0.8) / 0.6, 0, 1) if fresh and done else 0.0), Color.WHITE if fresh and done or was.taken > shield else Color(0.42, 0.40, 0.41) if not was.keeper else Color(0.8, 0.78, 0.78), "duels")
	var x := L + 206.0
	if fresh and done and rang < 0:
		rang = 1
		bell.call("win")
		hall.kick(0.12)
	if fresh: _text(NAV, o + Vector2(x, 226), WeightDuels.SHIELDS[shield].to_upper() + " ТВОЙ", 36, HOT, 1, R - x)
	elif was.taken >= WeightDuels.SHIELDS.size(): _text(NAV, o + Vector2(x, 226), "ЩИТ ОТСТОЯЛ" if duel_won.won else "СЕРИЯ ПРЕРВАНА", 36, BONE, 1, R - x)
	elif was.keeper: _text(NAV, o + Vector2(x, 226), "ХОЗЯИН УСТОЯЛ", 36, BONE, 1, R - x)
	else:
		var gain: int = duel_won.links - was.links
		_text(NAV, o + Vector2(x, 226), ("+" + _count(gain, "звено", "звена", "звеньев")).to_upper() if gain > 0 else "ЗВЕНО СНЯТО" if gain < 0 else "БЕЗ ПОТЕРЬ", 36, HOT if gain > 0 else BONE, 1, R - x)
	if d.champion(): _text(BOLD, o + Vector2(x, 272), _duel_line(d), 18, BONE, 1, R - x)
	else:
		var links: int = duel_won.links if done or fresh else was.links
		_links(o + Vector2(x, 272), links, was.links if duel_won.links > was.links else -1, clampf(1.0 - (now - 0.8) / 0.7, 0, 1))
		_text(FONT, o + Vector2(x, 306), "Дальше " + WeightDuels.FOR[d.shield()] if fresh else _duel_line(d), 17, DIM, 1, R - x)
		hall.lift = links / float(WeightDuels.LINKS)
	_text(FONT, o + Vector2(L, 420), "Следующий соперник", 17, DIM, 1)
	_text(HEAD, o + Vector2(L, 456), WeightLadder.RIVALS[d.rival].name.to_upper(), 46, BONE, 1, 330)
	_text(FONT, o + Vector2(L, 494), WeightLadder.RIVALS[d.rival].say, 17, DIM, 1, 370)
	_bust(d.rival + 1, o + Vector2(R - 84, 452), 168.0, WeightHall.TONES[d.metal()])

func _result_plain(o: Vector2) -> void:
	_result_head(o, "", DIM)
	_text(FONT, o + Vector2(L, 124), "Мастерская" if mode == 3 else "Очки лиги не меняются", 16, DIM, 1, R - L)
	var m := match_stats
	var rows := [["Попаданий из бросков", "%d / %d" % [int(m.get("hits", 0)), int(m.get("throws", 0))]], ["Выбито", str(int(m.get("kills", 0)))], ["Перехваты", "%d / %d" % [int(m.get("catches", 0)), int(m.get("tries", 0))]], ["Уклонения рывком", str(int(m.get("dodges", 0)))]]
	if edge: rows.append_array([["Спасся у края", str(int(m.get("saves", 0)))], ["Падения", str(int(m.get("fell", 0)))]])
	elif not m.is_empty(): rows.append_array([["Точные перехваты", str(int(m.get("precise", 0)))], ["Разбито ящиков", str(int(m.get("crates", 0)))]])
	if m.is_empty():
		rows.clear()
		for line in lines: if not line.begins_with("Совет:"): rows.append([line, ""])
	for n in rows.size():
		var y := 196.0 + n * 46.0
		_text(FONT, o + Vector2(L, y), rows[n][0], 20, DIM, 1, R - L - 110)
		_text(NAV, o + Vector2(R, y), rows[n][1], 32, BONE, 2)
	if mode == 3 and hud.meter != "": _text(FONT, o + Vector2(L, 500), hud.meter, 16, DIM, 1, R - L)

## Мастерская: всё открыто, очки и рекорды игрока не меняются.
func _lab(o: Vector2) -> void:
	_headline(o, "Мастерская", "Открыто всё. Твой настоящий ранг не меняется")
	hall.lift = 0.5
	var rows := [["Лига", WeightLadder.LEAGUES[lab.league], "league"], ["Арена", WeightLadder.ARENAS[lab.arena], "arena"], ["Боец на старте", BUILD[lab.forge], "forge"],
		["Бой", ["8 бойцов", "Выбей с арены", "4 бойца и стены"][lab.ring], "ring"], ["Бессмертие", "Включено" if lab.god else "Выключено", "god"], ["Счётчик кадров", "Включён" if lab.meter else "Выключен", "meter"]]
	for i in rows.size(): _stepper(o, 190.0 + i * 58.0, rows[i][0], rows[i][1], "lab_" + rows[i][2], L, R - L)
	_main(o, "В БОЙ", "play_lab")
	_side(o, [["Меню лиги", "home"], ["Выйти", "lab_out"]])
