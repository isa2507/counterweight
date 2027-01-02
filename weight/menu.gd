class_name WeightMenu
extends Control
## Меню: афиша боя. Бумагу и бойца печатает WeightPoster позади, здесь слова, выбор и переходы.
## Устройство одно на всех экранах: сверху полоса разделов во всю ширину, слева боец, справа колонка набора, снизу плашка главного действия.
## Правило одно: что нажимается, то в рамке или на плашке, выбранное залито. Просто текст рамки не имеет.

signal go(what: String)
signal preferences_changed(key: String)

const INK := WeightPoster.INK
const BONE := WeightPoster.BONE
const RED := WeightPoster.RED
const STRIP := 520.0             # ширина полосы на паузе
const NIGHTLY := [WeightPoster.NIGHT, WeightPoster.KRAFT]      # бумага «Выбей с арены» и разминки
const OPENS := 0.62              # столько трясётся сундук
const SPIN := 3.4                # столько бежит лотерея по способностям
# не preload: в браузере игра идёт прямо из исходных файлов, шрифты там грузит Assets
static var DELA := Assets.typeface("res://assets/weight/menu/Dela.ttf")              # большие слова
static var SOFIA := Assets.typeface("res://assets/weight/menu/SofiaBold.ttf")        # строки
static var BLACK := Assets.typeface("res://assets/weight/menu/SofiaBlack.ttf")       # вкладки и выбор
const VERSION := "39"            # и в project.godot, config/version: приложение сравнивает его с выложенной версией
const POWER := ["Обычные", "Сильные", "Чемпионские"]
static var TOUR := ["По очереди"] + WeightLadder.ARENAS
enum { ALL, DUEL, EDGE, FREE, DRILL }                # что выбрано на главном экране
const MODES := ["Рейтинговый бой", "Дуэль", "Выбей с арены", "Свободный бой", "Разминка"]
const LESSONS := [["Основы", "drill"], ["Точный перехват", "precision_drill"], ["Бой у края", "drill_edge"]]
const PLAN := [["Лёгкий удар", "Разбей ящики", "Сильный удар", "Смертельный удар", "К своему ядру", "Попади в соперника", "Блок", "Рывок", "Перехват"], ["Поймай чужое ядро"],
	["Бросок", "Попадание", "Сильный удар", "Рывок", "Отбив", "Вернись из-за края", "Выбей с арены", "Перехват"]]      # чему учит каждый урок, как в main.gd
const LEAVES := ["fight", "duel", "descent", "play_edge", "play_free", "play_lab", "drill", "first_drill", "precision_drill", "drill_edge"]      # с этих кнопок боец уезжает вниз, в бой

var ladder: WeightLadder
var hud: WeightHud
var page := WeightPoster.new()
var replay_ready := false
var match_stats: Dictionary = {} # точные числа из симуляции, без догадок
# Старые ключи «вкл/выкл» читаются и дальше: сохранения прежних версий не ломаются.
const OPTIONS := ["sfx_on","music_on","assist","calm","tips","panel"]
static var VOLUME_LEVELS := range(5, 101, 5)      # ползунок ходит по пять
const FPS_LEVELS := [60,120,0] # 0 means no application-imposed cap
const EXTRA_PREFS := ["sfx_level","music_level","fps_limit","camera_close","fullscreen","pick","power","master"]
var sfx_on := true
var music_on := true
var assist := true
var calm := false
var tips := true
var panel := false                  # кнопки действий внизу экрана и после первых боёв
var sfx_level := 100
var music_level := 100
var fps_limit := 120
var camera_close := true # preserve the existing close-camera default
var fullscreen := false
var main_plate := Rect2()              # где сейчас красная кнопка: из неё заливается лист
var pick: int = ALL                   # какой бой напечатан на главном листе
var power := 1                        # сила ботов в боях без очков
var settings_tab := "audio"
var settings_return := "home"
var league_return := "home"
var chest_return := "shop"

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
	pick=_valid_pref_int(data.get_value("menu","pick",ALL),ALL,range(MODES.size()))
	power=_valid_pref_int(data.get_value("menu","power",1),1,range(POWER.size()))
	master=_valid_pref_bool(data.get_value("menu","master",false),false)      # мастерскую открывают один раз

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
var screen := ""                      # "", home, modes, looks, shop, chest, lot, league, rise, settings, school, pause, result, exit, lab
var mode := 1                         # чей это итог или пауза
var edge := false                     # и это был бой «Выбей с арены»
var head := ""                        # заголовок итога
var won := {}                         # итог лестницы из WeightLadder.result
var duel_won := {}                    # итог лиги дуэлей из WeightDuels.result
var lines: PackedStringArray = []     # цифры боя
var t := 0.0                          # сколько экран открыт
var idle := 0.0                       # когда читать следующий рисунок про запас; -1 - всё прочитано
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
var part := 0                         # что открыто у бойца: персонаж, ядро, способность
var shelf := 0                        # что открыто в магазине: бойцы, способности, сундуки
var trial := -1                       # что выбрано в магазине или нажато, хотя ещё закрыто
var page_ := 0                        # лиги: восьмёрка, дуэли, журнал завода
var rang := -1                        # уже прозвучала новая ступень
var up_at := 0.0
var leaving := ""                     # куда уходим, пока плашка заливает лист
var leave_t := 0.0
var spoke := ""                       # над чем щёлкнуло последний раз
var loot := ""                        # что выпало из сундука: trick_4, coins_30 или all, когда открыли все разом
var haul := []                        # для all: сколько было сундуков, сколько гирь, какие способности
var loot_t := 0.0
var lot_t := -1.0                # лотерея: -1 ещё не крутили, дальше секунды
var lot_at := -1
var lot_then := "fight"          # какой бой нажали: после лотереи он и начнётся
var X0 := 460.0                       # колонка набора: левый и правый край, верх плашки
var X1 := 1244.0
var BY := 599.0
var pal: Dictionary = WeightPoster.PAPERS[0]
var ink := INK
var master := false                   # видна кнопка мастерской: хозяин страницы или пять касаний по номеру версии
var knocks := 0
var newer := 0                   # вышла версия новее, встанет при следующем запуске
var newer_why := ""              # почему не встала при этом
var lab := {"league": 0, "arena": 0, "forge": 0, "god": 0, "meter": 0, "ring": 0, "trick": 1, "spare": 0, "rest": 0, "foes": 1, "full": 0}      # что выставлено в мастерской; ring: 0 восемь бойцов, 1 «Выбей с арены», 2 прежний бой на четверых
const LAB := {"league": 5, "arena": 5, "forge": 5, "god": 2, "meter": 2, "ring": 3, "trick": 23, "spare": 23, "rest": 2, "foes": 3, "full": 2}
const BUILD := ["Пустой", "Таран", "Взрыв", "Рикошет", "Все усиления"]
var bell: Callable                    # звук: имя, громкость, высота

func _ready() -> void:
	_settings_data(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(page)
	add_child(page.top)
	visible = false

func open(s: String) -> void:
	screen = s
	if s != "school": _drop_school()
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
	page.calm = calm
	page.print_()
	queue_redraw()

func close() -> void:
	screen = ""
	_drop_school()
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
	page.calm = calm
	if idle >= 0.0 and leaving == "" and not paused_():
		idle += dt
		if idle > (0.12 if OS.has_feature("threads") else 0.4): idle = 0.0 if WeightView.spare() else -1.0
	if leaving != "":
		leave_t += dt
		queue_redraw()
		if leave_t >= 0.30:
			var what := leaving
			leaving = ""
			go.emit(what)
		return
	if screen == "chest":
		var was := loot_t
		loot_t += dt
		if was < OPENS and loot_t >= OPENS and not calm: _burst()
		if loot_t < OPENS + 0.1: queue_redraw()
	if screen == "result" and mode == 1 and rang > 0 and not won.get("shown", false) and t > up_at + 0.55:      # ступень взята: отдельный праздничный лист
		_rise_open()
	if screen == "lot" and lot_t >= 0.0 and lot_t < SPIN + 0.1:
		var was := lot_t
		lot_t += dt
		var cell := _lot_cell()
		if cell != lot_at and lot_t < SPIN: bell.call("press", -11.0, 1.0 + 0.5 * lot_t / SPIN)
		lot_at = cell
		if was < SPIN and lot_t >= SPIN: _burst()
		queue_redraw()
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
	if focus != spoke:
		spoke = focus
		if focus != "" and t > 0.25 and bell.is_valid(): bell.call("ui_hover", -19.0)
	var result_motion := (screen=="result" or screen=="rise") and t<3.9
	if (result_motion or animating or page.slip>0.0 or t<0.30) and t-last_paint>=1.0/60.0-0.0005:
		last_paint=t
		queue_redraw()

func _rise_open() -> void:
	won.shown = true
	open("rise")
	bell.call("smash", -6.0, 0.9)
	bell.call("win", -6.0, 1.0)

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
		"campaign": wanted="descent"
		"lan": wanted="lan_go" if link != null else "lan_host"
		"settings": wanted="settings_tab_"+settings_tab
		"looks": wanted="part_%d" % part
		"league": wanted="page_%d" % page_
		"shop": wanted="shelf_%d" % shelf
		"rise": wanted="risen"
		"chest": wanted="chest_wear" if WeightSkins.kind(loot) == "trick" else "back"
		"lot": wanted="lot_spin" if lot_t < 0.0 else lot_then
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
		if screen == "home" and pick <= DUEL:
			if _own_window(): _tap("exit_game")
			else: return
		elif screen == "lab": _tap("lab_out")
		elif screen == "result": _tap("home")
		elif screen == "rise": _tap("risen")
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
		_tap(_fight() if screen == "home" and targets[current][1].begins_with("mode_") else targets[current][1])
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_TAB:
		current = _primary_index(targets) if current<0 else posmod(current+(-1 if reverse else 1),targets.size())
	elif key in [KEY_LEFT, KEY_RIGHT] and keyboard_action.begins_with("slide_"):
		var kind := keyboard_action.get_slice("_", 1)
		_slide(kind, (int(get(kind + "_level")) if get(kind + "_on") else 0) + (5 if key == KEY_RIGHT else -5))
		get_viewport().set_input_as_handled()
		return
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		if current<0:
			current=_primary_index(targets)
			if screen == "home":                     # на главном стрелки ведут по списку, Enter начинает
				for i in targets.size(): if targets[i][1] == "mode_%d" % pick: current = i
		else:
			var dir := Vector2.LEFT if key == KEY_LEFT else Vector2.RIGHT if key == KEY_RIGHT else Vector2.UP if key == KEY_UP else Vector2.DOWN
			var origin: Vector2 = targets[current][0].get_center()
			var best := INF
			var next := current
			for i in targets.size():
				var delta: Vector2 = targets[i][0].get_center()-origin
				var forward := delta.dot(dir)
				if forward <= 1.0: continue
				var side := absf(delta.cross(dir))
				var score := forward*(0.3 if side < 14.0 else 1.0)+side*2.4+(0.0 if side < forward else 400.0)      # то, что прямо по стрелке, важнее того, что ближе, но сбоку
				if score<best: best=score; next=i
			current=next
	else: return
	keyboard_action=targets[current][1]
	if screen == "home" and keyboard_action.begins_with("mode_"):      # строка под стрелкой сразу выбрана
		pick = int(keyboard_action.get_slice("_", 1))
		_commit_pref("pick")
	pointer_anchor=get_local_mouse_position()
	queue_redraw()
	get_viewport().set_input_as_handled()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed: return
	menu_joypad=false
	var key: Key = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if screen == "lan" and _lan_type(key): return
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
		if down.begins_with("slide_"): _slide_to(e.position.x)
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
		if down.begins_with("slide_"): _slide_to(e.position.x)
	elif id == finger and down.begins_with("slide_"):  # отпустил ползунок: теперь пишем
		_slide_to(e.position.x, true)
		down = ""
	elif id == finger:
		if hit != "" and hit == down: _tap(hit)
		down = ""
func _click(what: String) -> void:
	if what in LEAVES: bell.call("ui_start")
	elif what in ["back", "home"]: bell.call("ui_back")
	elif what in ["settings", "league", "modes", "looks", "shop", "campaign", "school", "exit_game"]: bell.call("ui_open")
	elif what == "chest_wear": bell.call("ui_equip")
	elif what.begins_with("mode_"): bell.call("ui_mode")
	elif ["settings_tab_", "part_", "page_", "lesson_", "chapter_", "shelf_"].any(func(q: String) -> bool: return what.begins_with(q)): bell.call("ui_tab")
	elif what.get_slice("_", 0) in ["fps", "camera", "fullscreen", "calm", "tips", "assist", "keys", "panel"]: bell.call("ui_toggle")
	elif what.begins_with("card_"): bell.call("ui_preview")
	elif not what in ["resume", "chest", "chest_skip"] and not what.begins_with("wear_") and not what.begins_with("slide_"): bell.call("ui_click")

func _tap(what: String) -> void:
	_click(what)
	if screen == "result" and mode == 1 and what in ["fight", "home"] and won.get("rank_to", 0) > won.get("rank_from", 0) and not won.get("shown", false):
		_rise_open()                                 # ушёл раньше, чем дошла полоса: новую ступень всё равно показываем
		return
	if what in ["fight", "duel", "descent", "play_free", "play_edge"] and ladder.raw(): what = "first_drill"
	elif what in ["fight", "duel"] and not ladder.ranked():
		open("campaign")
		return
	if what in ["fight", "duel"] and ladder.owed():      # первый бой за очки: сначала лотерея
		lot_then = what
		lot_t = -1.0
		lot_at = -1
		open("lot")
		return
	if what in LEAVES and not (paused_() and what != "resume"):
		if calm or DisplayServer.get_name() == "headless": go.emit(what)      # проверкам без экрана ждать нечего
		else:
			leaving = what
			leave_t = 0.0
		return
	var tail := what.get_slice("_", what.get_slice_count("_") - 1)
	var n := int(tail)
	if what.begins_with("topic_") or what.begins_with("chapter_"):
		if school == null: return
		var all := WeightLessons.all()
		for i in all.size():
			if what.begins_with("topic_") and i == n or what.begins_with("chapter_") and all[i].part == n:
				topic = i
				school.show_(all[i])
				queue_redraw()
				return
		return
	if what.begins_with("mode_"):
		pick = clampi(n, 0, MODES.size() - 1)
		_commit_pref("pick")
		open("home")                                 # выбрал - афиша сразу перепечатана
	elif what in ["power_1", "power_2"]:             # 1 вперёд, 2 назад
		power = posmod(power + (1 if n == 1 else -1), POWER.size())
		_commit_pref("power")
	elif what in ["tour_1", "tour_2"]:
		for k in TOUR.size():
			tour = posmod(tour + (1 if n == 1 else -1), TOUR.size())
			if tour == 0 or ladder.has_arena(tour - 1): break
	elif what in ["lesson_1", "lesson_2"]: lesson = posmod(lesson + (1 if n == 1 else -1), LESSONS.size())
	elif what.begins_with("part_"):
		part = clampi(n, 0, PART_SAY.size() - 1)
		trial = -1
	elif what.begins_with("shelf_"):
		shelf = clampi(n, 0, SHELF.size() - 1)
		trial = -1
	elif what.begins_with("wear_"):
		if ladder.call("has_" + PART[part], n):
			bell.call("ui_equip")
			if part == 2:
				ladder.put(n, hand)
				if ladder.second() < 0: hand = 1      # вторая клавиша пуста: следующая ляжет туда
			else: ladder.set(PART[part], n)
			ladder.save()
			trial = -1
			page.print_()
		elif part == 1 and n == Heroes.LADLE: open("campaign")
		else:                                        # закрытое продаётся: ведём прямо к нему
			_came()
			shelf = 1 if part == 2 else 3 if part == 3 else 0
			open("shop")
			trial = n
	elif what in ["hand_0", "hand_1"]:
		hand = n
		trial = -1
	elif what.begins_with("card_"): trial = clampi(n, 0, Heroes.SOLD - 1)
	elif what.begins_with("jig_"): trial = clampi(n, 0, Dance.COUNT - 1)
	elif what.begins_with("feat_"): trial = clampi(n, 0, Trick.NAMES.size() - 1)
	elif what == "buy":
		var want := _shown()
		if ladder.buy_dance(want) if shelf == 3 else ladder.buy_trick(want) if shelf == 1 else ladder.buy(want):
			trial = want
			bell.call("smash", -7.0, 1.1)
			bell.call("win", -9.0, 1.1)
			page.print_()
	elif what == "shop_none": bell.call("wood", -9.0, 0.7)
	elif what == "put_on":
		if shelf == 1: ladder.place(_shown(), hand)
		elif shelf == 3: ladder.jig = _shown()
		else:
			ladder.hero = _shown()
			ladder.ball = _shown()
		ladder.save()
		page.print_()
	elif what == "risen":
		open("result")
		t = 3.8
		rang = int(won.rank_to)
	elif what.begins_with("page_"): page_ = clampi(n, 0, 2)
	elif what == "version":
		knocks += 1
		if knocks >= 5 and not master:
			master = true
			_commit_pref("master")
	elif what.begins_with("lab_") and what != "lab_out":                     # мастерская: выбор по кругу
		var k := what.get_slice("_", 1)
		lab[k] = posmod(lab[k] + (1 if n == 1 else -1), LAB[k])
		if k == "league": ladder.jump(lab.league)
		elif k == "full": go.emit("lab_full")
	elif what.begins_with("settings_tab_"):
		if tail in ["audio","play","controls"] or tail=="display" and _desktop_settings(): settings_tab=tail
	elif what.begins_with("fps_"):
		if n in FPS_LEVELS and n != fps_limit:
			fps_limit = n
			_commit_pref("fps_limit")
	elif what.begins_with("camera_"): _set_pref("camera_close", n == 1)
	elif what.begins_with("fullscreen_"): _set_pref("fullscreen", n == 1)
	elif what.begins_with("calm_"): _set_pref("calm", n == 1)
	elif what.begins_with("tips_"): _set_pref("tips", n == 1)
	elif what.begins_with("panel_"): _set_pref("panel", n == 1)
	elif what.begins_with("assist_"): _set_pref("assist", n == 1)
	elif what == "keys_0": controls_pad = false
	elif what == "keys_1": controls_pad = true
	elif what == "settings":
		settings_return="pause" if screen=="pause" else "home"
		league_return = "home"
		controls_pad = menu_joypad
		open("settings")
	elif what == "exit_game": open("exit")
	elif what == "chest": _open_chest()
	elif what == "chest_all": _open_chest(true)
	elif what == "chest_skip": loot_t = OPENS - 0.01
	elif what == "lot_spin":
		loot = ladder.draw_lot()
		lot_t = SPIN + 1.0 if calm else 0.0
		if calm: _burst()
	elif what == "lot_skip": lot_t = SPIN - 0.01
	elif what == "chest_wear":
		ladder.wear(loot)
		ladder.save()
		page.print_()
	elif what == "league":
		_came()
		page_ = 1 if (pick == DUEL if screen == "home" else mode == 4) else 0
		open("league")
	elif what == "looks":
		_came()
		trial = -1
		open("looks")
	elif what == "shop":
		_came()
		open("shop")
	elif what == "chests":
		_came()
		shelf = 2
		open("shop")
	elif what == "play":
		_out()
		open("home")
	elif what == "modes":
		pick = maxi(pick, EDGE)
		_commit_pref("pick")
		open("home")
	elif what == "lan":
		lan_last = ""
		open("lan")
	elif what == "lan_wait": pass
	elif what == "back" and screen == "lan":
		go.emit("lan_off")
		open("home")
	elif what == "campaign": open("campaign")
	elif what == "school": open("school")
	elif what == "back":
		if screen == "chest" and chest_return == "shop":
			shelf = 2
			open("shop")
		elif screen in ["league", "looks", "chest", "shop"] and league_return == "result":
			league_return = "home"
			open("result")
			t = 3.8                                      # итог уже показан: второй раз не празднуем
			rang = int(won.get("rank_to",-1)) if int(won.get("rank_to",-1)) > int(won.get("rank_from",-1)) else -1
			up_at = 0.0
		elif screen in ["looks", "league", "shop"] and league_return == "lab":
			league_return = "home"
			open("lab")
		elif screen == "settings" and settings_return == "pause":
			settings_return = "home"
			open("pause")
		else:
			if screen == "home": _out()
			league_return = "home"
			open("home")
	else: go.emit(what)
	queue_redraw()

## Назад к главному списку из режимов без очков.
func _out() -> void:
	if pick > DUEL:
		pick = ALL
		_commit_pref("pick")

## Из итога боя к бойцу, в магазин и в лиги ходят и обратно возвращаются в итог.
func _came() -> void:
	if screen in ["result", "lab"]: league_return = screen
	elif not screen in ["looks", "league", "chest", "shop"]: league_return = "home"

## Сундук отдаёт вещь сразу и записывает её; то, что видно дальше, только показ.
func _open_chest(all := false) -> void:
	if ladder.chests <= 0: return
	if screen != "chest": chest_return = "shop" if screen == "shop" else "result"
	if screen == "result": league_return = "result"
	haul = []
	if all:
		haul = ladder.open_all()
		loot = "all"
	else: loot = ladder.open_chest()
	loot_t = 0.0
	open("chest")
	if calm: _burst()
	else: bell.call("ui_chest", -6.0)

func _burst() -> void:
	bell.call("ui_reward", -6.0)
	page.print_()

func paused_() -> bool: return screen == "pause"

func _set_pref(key: String, value: bool) -> void:
	if get(key) == value: return
	set(key, value)
	_commit_pref(key)

# ---------- рисование ----------
# ---------- набор ----------
## Краска и её сдвиг в тот миг, когда лист только лёг.
func _slip(col: Color) -> Vector2:
	if page.slip <= 0.0: return Vector2.ZERO
	return page.off(1 if col.is_equal_approx(BONE) else 2 if col.is_equal_approx(RED) else 0)

## Строка: at - середина по высоте. align: 0 по центру, 1 влево, 2 вправо. Не влезает в wide - набирается мельче.
func _text(f: Font, at: Vector2, s: String, size_: int, col: Color, align := 0, wide := 0.0) -> float:
	var preferred := size_
	if wide > 0:
		while size_ > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > wide: size_ -= 1
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var from := at - Vector2([w / 2, 0.0, w][align], -size_ * 0.35)
	draw_string(f, from + _slip(col), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, col)
	if audit_text and not s.is_empty():
		var cap := 0.73 if f == DELA else 0.66          # сами буквы: шапки и хвосты по замерам шрифтов
		var up := 0.0
		var tail := 0.0
		for c in s:
			up = maxf(up, cap * 1.27 if c in "ЙЁ" else cap if c != c.to_lower() or c in "0123456789«»№?!бёйф" else cap * 0.76)
			tail = maxf(tail, 0.27 if c in "урф" else 0.20 if c in "ЦЩДцщд," else 0.01)
		var bounds := Rect2(from - Vector2(0, size_ * up), Vector2(w, size_ * (up + tail)))
		text_bounds.append({"text": s, "bounds": bounds, "size": size_, "preferred": preferred, "width": wide})
	return w

func _wide(f: Font, s: String, size_: int) -> float: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x

## Большое слово: y - верх букв. Растёт до ширины wide или до размера cap. Возвращает [низ букв, ширина], а строки ещё и низ без хвостов.
func _big(s: String, x: float, y: float, wide: float, cap: float, col: Color) -> Array:
	var z := int(minf(cap, 100.0 * wide / _wide(DELA, s, 100)))
	var w := _text(DELA, Vector2(x - z * 0.03, y + z * 0.376), s, z, col, 1)
	return [y + z * 0.726, w]

func _big_lines(lines_: Array, y: float, cap: float, col: Color, wide := 0.0) -> Array:
	var w := wide if wide > 0.0 else X1 - X0
	var z := cap
	for s: String in lines_: z = minf(z, 100.0 * w / _wide(DELA, s, 100))
	var out := [y, 0.0]
	for n in lines_.size():                          # галочка над Й и хвост Д не должны встретиться
		if n > 0: y += z * (0.23 + 0.08 * float(_tail(lines_[n - 1])) + (0.10 if lines_[n].contains("Й") or lines_[n].contains("Ё") else 0.0))
		out = _big(lines_[n], X0, y, w, z, col)
		y = out[0]
	return [y + z * 0.20 * float(_tail(lines_[-1])), out[1], y]

func _tail(s: String) -> bool: return s.contains("Ц") or s.contains("Щ") or s.contains("Д")

func _rule(y: float, h := 2.7, x0 := -1.0, x1 := -1.0, col := Color.TRANSPARENT) -> void:
	var a := X0 if x0 < 0.0 else x0
	draw_rect(Rect2(a, y, (X1 if x1 < 0.0 else x1) - a, minf(h, 1.5)), Color(ink, 0.26) if col == Color.TRANSPARENT else col)

func _soft(k := 0.62) -> Color: return Color(ink, k)

func _count(n: int, one: String, few: String, many: String) -> String:
	var k := n % 100
	var d := n % 10
	return "%d %s" % [n, many if k > 10 and k < 20 or d == 0 or d > 4 else one if d == 1 else few]

# ---------- части листа ----------
## Размеры листа. На широком окне колонка уходит вправо и шире, на высоком всё чуть крупнее.
func _measure(whole := true) -> void:
	var tall := clampf(size.y / 720.0, 1.0, 1.18)
	page.strip = 0.0 if whole else minf(STRIP, size.x * 0.6)
	X0 = 460.0 * tall + maxf(0.0, size.x - 1280.0 * tall) * 0.30
	X1 = size.x - 36.0
	BY = size.y - 112.0 * tall
	var z := (size.y if size.y < 850.0 else 850.0) / 1441.0
	page.place = Vector3((X0 - 460.0 * tall) * 0.62 - 3.0, size.y - 1430.0 * z - 2.0, z)

func _lay(paper: int) -> void:
	page.paper = paper
	pal = page.pal()
	ink = pal.ink

const BAR := 52.0
## Полоса сверху во всю ширину: ячейки одинаковые, открытый раздел залит бумагой. way - выход отсюда, справа.
func _nav(items: Array, current: String, way: Array) -> void:
	var dark := INK
	draw_rect(Rect2(0, 0, size.x, BAR), dark)
	var right := size.x
	if not way.is_empty():
		var w := _wide(DELA, way[0], 16) + 48.0
		right -= w
		_cell_(Rect2(right, 0, w, BAR), way, current, 16)
		draw_rect(Rect2(right, 12, 2, BAR - 24), Color(BONE, 0.35))
	if screen in ["home", "modes", "campaign", "looks", "shop", "league", "rise", "settings", "school"] and settings_return != "pause":      # кошелёк виден всегда
		var s := str(ladder.coins)
		var w := _wide(DELA, s, 20)
		_text(DELA, Vector2(right - 20, BAR / 2.0 + 1), s, 20, BONE, 2)
		_coin(Vector2(right - 20 - w - 32, BAR / 2.0 - 1), 31)
		right -= w + 72.0
	if items.is_empty(): return
	var cell := minf(right / items.size(), 210.0)
	var z := 18
	for it: Array in items: while z > 12 and _wide(DELA, it[0], z) > cell - (30.0 if it.size() > 2 and it[2] > 0 else 16.0): z -= 1
	for n in items.size(): _cell_(Rect2(n * cell, 0, cell, BAR), items[n], current, z)

func _cell_(r: Rect2, it: Array, current: String, z: int) -> void:
	areas.append([r, it[1]])
	var on: bool = it[1] == current
	var k := _hover_amount(it[1])
	if on: draw_rect(r, pal.paper)
	elif k > 0.0: draw_rect(Rect2(r.position.x + 10, r.end.y - 6, (r.size.x - 20) * k, 4), BONE)
	var more: bool = it.size() > 2 and it[2] > 0
	var c := r.get_center() - Vector2(11.0 if more else 0.0, -1)
	_text(DELA, c, it[0], z, ink if on else BONE, 0)
	if more:                                         # сколько там неоткрытых сундуков
		var at := Vector2(c.x + _wide(DELA, it[0], z) / 2.0 + 16.0, c.y - 1)
		draw_circle(at, 11.0, RED if not on or pal.paper != WeightPoster.PAPERS[4].paper else INK, true, -1.0, true)
		_text(SOFIA, at, str(it[2]), 17, BONE, 0, 20)

const SECTIONS := [["ИГРАТЬ", "play"], ["БОЕЦ", "looks"], ["МАГАЗИН", "shop"], ["ЛИГИ", "league"]]
func _sections(current := "play") -> void:
	var back := league_return == "result"
	var lab_ := league_return == "lab" and current != "play"
	draw_rect(Rect2(0, 0, size.x, BAR), INK)
	var x := 28.0
	for it: Array in SECTIONS:
		if back and it[1] == "play": continue
		var w := _wide(DELA, it[0], 17)
		var on: bool = it[1] == current
		var k := 1.0 if on else _hover_amount(it[1])
		areas.append([Rect2(x - 16, 0, w + 32, BAR), it[1]])
		_text(DELA, Vector2(x, BAR / 2.0 + 1), it[0], 17, Color(BONE, 0.62 + 0.38 * k), 1)
		if on: draw_rect(Rect2(x, BAR - 5, w, 5), RED)
		x += w
		if it[1] == "shop" and ladder.chests > 0:        # сколько там неоткрытых сундуков
			draw_circle(Vector2(x + 16, BAR / 2.0), 10.0, RED, true, -1.0, true)
			_text(SOFIA, Vector2(x + 16, BAR / 2.0 + 1), str(ladder.chests), 16, BONE, 0, 20)
			x += 26.0
		x += 40.0
	x = size.x - 28.0
	var quiet := [["Выход", "exit_game"]] if _own_window() else []
	quiet.append(["Настройки", "settings"])
	if master: quiet.append(["Мастерская", "lab"])
	if back: quiet = [["К итогу", "back"]]
	elif lab_: quiet = [["В мастерскую", "back"]]
	for it: Array in quiet:
		var w := _wide(SOFIA, it[0], 20)
		var on: bool = it[1] == current
		areas.append([Rect2(x - w - 12, 0, w + 24, BAR), it[1]])
		_text(SOFIA, Vector2(x, BAR / 2.0 + 1), it[0], 20, Color(BONE, 1.0 if on else 0.66 + 0.34 * _hover_amount(it[1])), 2)
		if on: draw_rect(Rect2(x - w, BAR - 5, w, 5), RED)
		x -= w + 28.0
	draw_rect(Rect2(x + 4, 16, 1, BAR - 32), Color(BONE, 0.3))
	x -= 18.0
	var s := str(ladder.coins)
	_text(DELA, Vector2(x, BAR / 2.0 + 1), s, 17, BONE, 2)
	_coin(Vector2(x - _wide(DELA, s, 17) - 28.0, BAR / 2.0 - 1), 26)

## Ушёл из главного списка вглубь: слева сверху видно, как вернуться.
func _back_link() -> void:
	var r := Rect2(28, BAR + 12, 132, 34)
	areas.append([r, "back"])
	var k := _hover_amount("back")
	var c := Color(BONE, 0.72 + 0.28 * k)
	page.sign_(self, WeightPoster.ARROW, Vector2(38.0 - 3.0 * k, r.get_center().y), 22, c, true)
	_text(SOFIA, Vector2(56, r.get_center().y + 1), "Назад, Esc" if not menu_joypad else "Назад, B", 20, c, 1)

## Дно карточки: та же бумага, только темнее.
func _well() -> Color: return Color(pal.paper).darkened(0.34)

## Рамка: всё, что нажимается. Выбранное залито, под мышью рамка толще.
func _frame(r: Rect2, action: String, on := false, round_ := 2.0) -> Color:
	areas.append([r, action])
	var k := _hover_amount(action)
	if on: draw_rect(r, ink)
	else:
		if down == action: draw_rect(r, Color(ink, 0.18))
		elif k > 0.0: draw_rect(r, Color(ink, 0.09 * k))
		draw_rect(r.grow(-round_ / 2.0), Color(ink, 0.34 + 0.5 * k), false, round_)
	return INK if on else ink

## Кнопки внизу: красная главная, вторая, если есть, в рамке. Ширина по надписи, а не во весь лист.
func _buttons(first: Array, second := []) -> void:
	var h := size.y - BY - 38.0
	var z := 36
	var room := X1 - X0 - (12.0 if not second.is_empty() else 0.0)
	var need := func(it: Array, big: int) -> float: return 0.0 if it.is_empty() else maxf(220.0, _wide(DELA, it[0], big) + 72.0 + (84.0 if it.size() > 2 else 0.0))
	while z > 18 and need.call(first, z) + need.call(second, z) > room: z -= 1
	main_plate = Rect2(X0, BY, need.call(first, z), h)
	_button(main_plate, first, z, true)
	if not second.is_empty(): _button(Rect2(main_plate.end.x + 12.0, BY, need.call(second, z), h), second, z, false)

func _button(r: Rect2, it: Array, z: int, main: bool) -> void:
	areas.append([r, it[1]])
	var k := _hover_amount(it[1])
	var dead: bool = it[1] in ["shop_none", "lan_wait"]
	var at := Rect2(r.position + page.off(2) * float(page.slip > 0.0), r.size)
	if dead: draw_rect(at, _well())
	elif main: draw_rect(at, RED.darkened(0.2) if down == it[1] else RED.lightened(0.10 * k))
	else:
		draw_rect(at, Color(BONE, 0.18 if down == it[1] else 0.10 * k))
		draw_rect(at.grow(-1.0), Color(BONE, 0.5 + 0.5 * k), false, 2.0)
	var c := r.get_center()
	if it.size() > 2:                                # сундук на кнопке
		page.chest(self, 0, Rect2(r.position + Vector2(18, 10), Vector2((r.size.y - 20) * 1.24, r.size.y - 20)))
		c.x += 38.0
	_text(DELA, c + Vector2(0, 2), it[0], z, Color(BONE, 0.6 if dead else 1.0), 0)

## Выбор по кругу: подпись слева, справа рамка со стрелками по краям.
func _stepper(y: float, label: String, value: String, key: String, h := 62.0, z := 26) -> void:
	var from := X0 + (X1 - X0) * 0.34
	_text(SOFIA, Vector2(X0, y + h / 2.0 + 1), label, 25, ink, 1, from - X0 - 10)
	var box := Rect2(from, y + 2, X1 - from, h - 5)
	var back := Rect2(box.position, Vector2(54, box.size.y))
	var fore := Rect2(from + 54, box.position.y, box.size.x - 54, box.size.y)
	_frame(back, key + "_2")
	_frame(fore, key + "_1")
	page.sign_(self, WeightPoster.ARROW, back.get_center() - Vector2(2, 0), 30, ink, true)
	page.sign_(self, WeightPoster.ARROW, Vector2(fore.end.x - 26.0, fore.get_center().y), 30, ink)
	_text(DELA, Vector2(fore.position.x + 18, fore.get_center().y), value, z, ink, 1, fore.size.x - 70)

# ---------- дорога лиг ----------
## Герб лиги и под ним табличка со ступенью.
func _crest(rank: int, c: Vector2, z: float, plaque := true, fade := 1.0) -> void:
	var n := WeightLadder.crest(rank)
	var tex := WeightView.sheet("poster/crests")
	draw_texture_rect_region(tex, Rect2(c - Vector2.ONE * z / 2.0, Vector2.ONE * z), Rect2(n % 3 * 384 + 1, n / 3 * 384 + 1, 382, 382), Color(1, 1, 1, fade))
	if not plaque or rank >= WeightLadder.TOP: return
	var h := z * 0.23
	var r := Rect2(c.x - z * 0.24, c.y + z * 0.36, z * 0.48, h)
	draw_rect(r.grow(z * 0.018), BONE)
	draw_rect(r, INK)
	_text(DELA, r.get_center(), WeightLadder.ROMAN[rank % WeightLadder.STEPS], int(h * 0.78), BONE, 0)

## Награда ступени: сундук, гири, арена. at - левый край и середина. Возвращает ширину.
func _prize(rank: int, at: Vector2, h: float, z: int, col: Color, wide := 0.0, fade := 1.0) -> float:
	var x := at.x
	for g: Array in WeightLadder.RANKS[rank][2]:
		if x > at.x: x += 14.0
		match g[0]:
			"chests":
				page.chest(self, 0, Rect2(x, at.y - h / 2.0, h * 1.24, h), Color(1, 1, 1, fade))
				x += h * 1.24 + 6.0
				x += _text(BLACK, Vector2(x, at.y + 1), "x%d" % g[1] if g[1] > 1 else "сундук", z, col, 1)
			"coins":
				x += _coin(Vector2(x, at.y), h * 0.9, fade) + 6.0
				x += _text(BLACK, Vector2(x, at.y + 1), str(g[1]), z, col, 1)
			"arena": x += _text(BLACK, Vector2(x, at.y + 1), WeightLadder.ARENAS[g[1]], z, col, 1, wide - (x - at.x) if wide > 0.0 else 0.0)
	return x - at.x

## Полоса до следующей ступени: толстая, в рамке, с подписью, сколько осталось и что дадут. Высота 78.
func _ruler(y: float, pts: float, rank: int, note := "") -> void:
	var lo: int = WeightLadder.RANKS[rank][0]
	var top_ := rank >= WeightLadder.TOP
	var hi: int = lo + ((int(pts) - lo) / WeightLadder.LEGEND + 1) * WeightLadder.LEGEND if top_ else WeightLadder.RANKS[rank + 1][0]
	if top_: lo = hi - WeightLadder.LEGEND
	var box := Rect2(X0, y, X1 - X0, 26)
	var k := clampf((pts - lo) / float(hi - lo), 0.0, 1.0)
	draw_rect(box, Color(ink, 0.16))
	draw_rect(Rect2(box.position, Vector2(box.size.x * k, box.size.y)), pal.mark)
	draw_rect(box.grow(-1.5), ink, false, 3.0)
	if k > 0.0 and k < 1.0: draw_rect(Rect2(box.position.x + box.size.x * k - 1.5, y, 3, 26), ink)
	var yy := y + 52.0
	if note != "":
		_text(SOFIA, Vector2(X0, yy), note, 22, ink, 1, X1 - X0)
		return
	var w := _text(BLACK, Vector2(X0, yy), ("Ещё %s до сундука" if top_ else "Ещё %s, и " + WeightLadder.title(rank + 1)) % _count(hi - int(pts), "очко", "очка", "очков"), 24, ink, 1, (X1 - X0) * 0.58)
	if top_: return
	var wide := _gift_wide(rank + 1, 30.0, 24)
	if w + wide + 90.0 < X1 - X0: _text(SOFIA, Vector2(X1 - wide - 12, yy), "дадут", 21, ink, 2)
	_prize(rank + 1, Vector2(X1 - wide, yy), 30.0, 24, ink)

func _gift_wide(rank: int, h: float, z: int) -> float:
	var x := 0.0
	for g: Array in WeightLadder.RANKS[rank][2]:
		if x > 0.0: x += 14.0
		match g[0]:
			"chests": x += h * 1.24 + 6.0 + _wide(BLACK, "x%d" % g[1] if g[1] > 1 else "сундук", z)
			"coins": x += h * 0.9 * WeightParts.CHEST[2].size.x / WeightParts.CHEST[2].size.y + 6.0 + _wide(BLACK, str(g[1]), z)
			"arena": x += _wide(BLACK, WeightLadder.ARENAS[g[1]], z)
	return x

## Пять звеньев до боя за щит.
func _links(at: Vector2, count: int, z := 96.0, fresh := -1, blink := 0.0) -> float:
	for n in WeightDuels.LINKS:
		var c := at + Vector2(z * (0.42 + n * 0.98), 0)
		if n > 0: draw_rect(Rect2(c.x - z * 0.62, c.y - z * 0.035, z * 0.26, z * 0.07), ink)      # между ними звено ребром
		var new := fresh >= 0 and n >= fresh and n < count
		page.sign_(self, WeightPoster.LINK if n < count else WeightPoster.LINK_LINE, c, z * (1.0 + (0.30 * blink if new else 0.0)), pal.mark if new else ink)
	return z * 4.76

func _shield(n: int, c: Vector2, z: float, got: bool, now: bool) -> void:
	page.sign_(self, WeightPoster.SHIELD if got else WeightPoster.SHIELD_LINE, c, z, ink)
	_face(WeightLadder.RIVALS[WeightDuels.KEEPER[n]].hero, c + Vector2(0, -z * 0.03), z * 0.60, 1.0 if got or now else 0.55)

## Лицо соперника: у каждого персонажа своё.
func _face(who: int, c: Vector2, z: float, fade := 1.0) -> void: Heroes.face(self, who, c, z / 2.0, Color(1, 1, 1, fade))

func _duel_line(d: WeightDuels) -> String:
	if d.champion(): return "Защит подряд: %d, рекорд %d" % [d.held, d.held_best]
	if d.keeper(): return "Бой за %s" % WeightDuels.FOR[d.shield()]
	return "Ещё %s, и бой за щит" % _count(WeightDuels.LINKS - d.links, "звено", "звена", "звеньев")

func _own_paper() -> int: return WeightLadder.league(ladder.rank)
func _paper_of(arena: int) -> int: return WeightLadder.HOME.find(arena)

# ---------- лист целиком ----------
func _draw() -> void:
	areas.clear()
	if audit_text: text_bounds.clear()
	if screen == "" or ladder == null: return
	var paused := screen == "pause"
	_measure(not paused)
	page.calm = calm
	page.wear = {"hero": ladder.hero, "ball": ladder.ball}
	page.hero = not paused
	page.jig = -1
	page.flood = Rect2()
	page.show_behind_parent = true
	_lay(_own_paper())
	match screen:
		"home": _home()
		"lan": _lan()
		"campaign": _campaign()
		"looks": _looks()
		"shop": _shop()
		"chest": _chest()
		"lot": _lot()
		"league": _league()
		"rise": _rise()
		"settings": _settings()
		"pause": _pause()
		"result": _result()
		"exit": _exit()
		"lab": _lab()
		"school": _school()
	if not paused: _spine()
	if leaving != "": _pour()
	page.queue_redraw()
	if keyboard_action != "" and leaving == "":       # с клавиатуры и геймпада видно, где стоишь
		for a: Array in areas:
			if a[1] == keyboard_action:
				var plate: bool = a[0].position.y >= BY - 1.0 or a[0].end.x >= size.x - 1.0
				draw_rect(a[0].grow(-7.0 if plate else -1.0), BONE if plate else ink, false, 3.0)
				break

## Название вдоль левого края и номер оттиска, как выходные данные на афише.
func _spine() -> void:
	var x := 40.0
	var y := size.y - 25.0
	draw_set_transform(Vector2(x, y), -PI / 2.0)
	var w := _wide(DELA, "COUNTERWEIGHT", 27)
	draw_string(DELA, page.off(0) * float(page.slip > 0.0), "COUNTERWEIGHT", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, ink)
	var s := "№ %s" % VERSION if newer == 0 else "№ %s, вышла %d" % [VERSION, newer]
	var v := _wide(SOFIA, s, 22)
	draw_string(SOFIA, Vector2(w + 18.0, -1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, _soft(0.75) if newer == 0 else ink)
	draw_set_transform(Vector2.ZERO)
	if screen == "home":
		areas.append([Rect2(4, y - w - 18.0 - v - 8.0, 48, v + 16.0), "version"])
		if newer > 0 and _own_window(): _renew()

## Есть версия новее: плашка в верхнем углу. Нажал - игра перезапустится уже обновлённой.
func _renew() -> void:
	var r := Rect2(0, BAR, X0 - 30.0, 46)
	areas.append([r, "renew"])
	draw_rect(r, INK)
	var w := _text(BLACK, Vector2(20, BAR + 24), "ОБНОВИТЬ ДО № %d" % newer, 23, BONE, 1)
	if newer_why != "": _text(SOFIA, Vector2(20 + w + 16, BAR + 24), newer_why, 21, Color(BONE, 0.75), 1, r.size.x - w - 50)
	draw_rect(Rect2(20, BAR + 39, w * _hover_amount("renew"), 3), RED)

## Плашка заливает лист: уходим в бой.
func _pour() -> void:
	var k := clampf(ceilf(leave_t * 24.0) / 24.0 / 0.27, 0.0, 1.0)
	var from := main_plate
	page.flood = Rect2(from.position.lerp(Vector2.ZERO, k), from.size.lerp(size, k))
	page.flood_ink = pal.plate if k < 1.0 else INK

# ---------- главный экран ----------
func _home() -> void:
	_sections()
	if pick > DUEL:
		_modes()
		return
	var near := WeightView.PC and not OS.has_feature("web")      # в браузере такой сети нет
	var shut := "" if ladder.ranked() else "Откроется после первого зала кампании"
	var rows := [["Рейтинговый бой", "mode_0", shut if shut != "" else "8 бойцов, за очки лиги"], ["Дуэль", "mode_1", shut if shut != "" else "Один на один, до двух побед"],
		["Кампания", "campaign", "Четыре зала и Литейщик"], ["Дуэль с другом", "lan", "Два компьютера в одной сети Wi-Fi"],
		["Другие режимы", "modes", "Выбей с арены, свободный бой"], ["Обучение", "school", _count(WeightLessons.all().size(), "приём", "приёма", "приёмов") + " с показом"]]
	if not near: rows.remove_at(3)
	if not WeightView.PC: rows = rows.filter(func(q: Array) -> bool: return not q[1] in ["campaign", "school"])
	# светится то, что начнёт красная кнопка
	var lit := "school" if ladder.raw() else "campaign" if not ladder.ranked() else "mode_%d" % pick
	var left := X0
	X0 = minf(X0 + 56.0, X1 - 620.0) if X1 - X0 > 680.0 else X0
	var tall := size.y - 720.0
	var h := 62.0 + tall * 0.05
	var y := BAR + 28.0 + tall * 0.10
	for n in rows.size():
		_row(Rect2(X0, y + n * h, X1 - X0, h), rows[n][0], rows[n][1], rows[n][2], rows[n][1] == lit, n > 1, n < rows.size() - 1)
	y += rows.size() * h
	_stake(y + 26.0, BY - 10.0)
	if ladder.raw(): _buttons(["ПЕРВЫЙ УРОК", _fight()])
	elif not ladder.ranked(): _buttons(["В КАМПАНИЮ", _fight()])
	else: _buttons(["В БОЙ", _fight()])
	_hint("Стрелки: выбрать    Enter: начать")
	X0 = left

## Строка списка: слева дело, справа пара слов о нём. Стрелка значит, что откроется своя страница.
func _row(r: Rect2, name_: String, action: String, say: String, on: bool, door: bool, line := true) -> void:
	areas.append([r, action])
	var k := _hover_amount(action)
	if on: draw_rect(r, BONE)
	else:
		if down == action: draw_rect(r, Color(BONE, 0.16))
		elif k > 0.0: draw_rect(r, Color(BONE, 0.09 * k))
		if line: draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(BONE, 0.2))
	var c := INK if on else BONE
	var mid := r.get_center().y + 1
	var w := _text(DELA, Vector2(r.position.x + 20 + 5.0 * k * float(not on), mid), name_, 23, c, 1, r.size.x * 0.5)
	if door: page.sign_(self, WeightPoster.ARROW, Vector2(r.end.x - 22, mid - 1), 22, Color(c, 0.75))
	_text(SOFIA, Vector2(r.end.x - 46, mid), say, 20, Color(c, 0.78), 2, r.size.x - w - 96)

## Подсказка клавиш в правом нижнем углу.
func _hint(s: String) -> void:
	if WeightView.PC and not menu_joypad: _text(SOFIA, Vector2(X1, size.y - 24), s, 18, Color(BONE, 0.55), 2)

## Что стоит на кону в выбранном бою: одна мысль, без таблиц.
func _stake(y0: float, y1: float) -> void:
	var mid := (y0 + y1) / 2.0
	var x := X0 + 112.0
	var w := X1 - x
	if ladder.raw() or not ladder.ranked():
		_face(8 if ladder.raw() == false else ladder.hero, Vector2(X0 + 46, mid), 92.0)
		_text(DELA, Vector2(x, mid - 16), "Начни отсюда", 22, BONE, 1, w)
		_text(SOFIA, Vector2(x, mid + 18), "Короткий урок: удар, блок и рывок" if ladder.raw() else "Пройди первый зал, и откроются бои за очки", 21, Color(BONE, 0.8), 1, w)
		return
	if pick == DUEL:
		var d := ladder.duels
		_face(WeightLadder.cast(ladder.hero, [d.rival])[1], Vector2(X0 + 46, mid), 92.0)
		_text(DELA, Vector2(x, mid - 30), "Соперник: %s" % WeightLadder.RIVALS[d.rival].name, 22, BONE, 1, w)
		_text(SOFIA, Vector2(x, mid + 2), _duel_line(d), 21, Color(BONE, 0.8), 1, w)
		if not d.champion(): _links(Vector2(x - 8, mid + 36), d.links, 42.0)
		return
	var n := WeightLadder.crest(ladder.rank)
	_crest(ladder.rank, Vector2(X0 + 46, mid - 4), 96)
	_text(DELA, Vector2(x, mid - 30), WeightLadder.title(ladder.rank), 22, BONE, 1, w)
	var top_ := n == 5
	var lo: int = WeightLadder.RANKS[ladder.rank][0]
	var hi: int = lo + ((ladder.points - lo) / WeightLadder.LEGEND + 1) * WeightLadder.LEGEND if top_ else WeightLadder.RANKS[ladder.rank + 1][0]
	if top_: lo = hi - WeightLadder.LEGEND
	var bar := Rect2(x, mid - 4, minf(w, 360.0), 8)
	draw_rect(bar, Color(BONE, 0.2))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf((ladder.points - lo) / float(hi - lo), 0.0, 1.0), 8)), RED)
	_text(SOFIA, Vector2(x, mid + 28), "%s, до %s ещё %d" % [_count(ladder.points, "очко", "очка", "очков"), "сундука" if top_ else "следующей ступени", hi - ladder.points], 21, Color(BONE, 0.8), 1, w)

## Режимы без очков: выбрал в списке, настроил соперников и арену, начал.
func _modes() -> void:
	_back_link()
	_text(DELA, Vector2(X0, BAR + 44), "ДРУГИЕ РЕЖИМЫ", 36, pal.big, 1, X1 - X0)
	var h := 58.0
	var y := BAR + 80.0
	for n in 3: _row(Rect2(X0, y + n * h, X1 - X0, h), MODES[n + 2], "mode_%d" % (n + 2), MODE_SAY[n + 2], pick == n + 2, false, n < 2)
	y += 3 * h - 8.0
	if pick == EDGE: _note(y, "У каждого три жизни. Броня не спасает: чем она краснее, тем дальше ты летишь. В конце рушится пол.", 22)
	elif pick == FREE: _note(y, "Бой как рейтинговый, но очки лиги не меняются. Арену и силу соперников выбираешь сам.", 22)
	else:
		_note(y, "Приёмы по порядку: следующий откроется, когда получился прошлый.", 22)
		var plan: Array = PLAN[lesson]
		var step := minf(36.0, (BY - 74.0 - y - 74.0) / 3.0)
		for n in plan.size():
			var at := Vector2(X0 + (n / 3) * (X1 - X0) / 3.0, y + 88.0 + (n % 3) * step)
			_text(DELA, at, str(n + 1), 18, Color(BONE, 0.6), 1)
			_text(SOFIA, at + Vector2(28, 0), plan[n], 22, ink, 1, (X1 - X0) / 3.0 - 40.0)
	if pick == DRILL: _stepper(BY - 68.0, "Урок", LESSONS[lesson][0], "lesson", 52.0, 21)
	else:
		_stepper(BY - 126.0, "Соперники", POWER[power], "power", 52.0, 21)
		_stepper(BY - 68.0, "Арена", TOUR[tour], "tour", 52.0, 21)
	_buttons(["НАЧАТЬ" if pick == DRILL else "В БОЙ", _fight()])
	_hint("Стрелки: выбрать    Enter: начать")

func _frame_at(r: Rect2, action: String) -> Vector2:
	_frame(r, action)
	return r.get_center() + Vector2(0, 1)

## Абзац под большим словом.
func _note(y: float, s: String, z := 23) -> void:
	draw_multiline_string(SOFIA, Vector2(X0, y + 42), s, HORIZONTAL_ALIGNMENT_LEFT, minf(X1 - X0, 780.0), z, 4, ink)
	if audit_text: text_bounds.append({"text": s, "bounds": Rect2(Vector2(X0, y + 22), SOFIA.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, minf(X1 - X0, 780.0), z)), "size": z, "preferred": z, "width": 0.0})

# ---------- режимы ----------
# ---------- дуэль с другом по одной сети ----------
var link: WeightLink                  # даёт main.gd
var lan_last := ""                    # чем кончилась прошлая дуэль
var lan_address := ""
const LAN_KEYS := [KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]

func _lan_type(key: Key) -> bool:
	if link != null and link.state != WeightLink.SEEK and link.state != WeightLink.LOST: return false
	var n: int = LAN_KEYS.find(key) if key in LAN_KEYS else key - KEY_KP_0 if key >= KEY_KP_0 and key <= KEY_KP_9 else -1
	if key == KEY_BACKSPACE: lan_address = lan_address.left(-1)
	elif lan_address.length() > 14: return false
	elif n >= 0: lan_address += str(n)
	elif key in [KEY_PERIOD, KEY_KP_PERIOD, KEY_COMMA, KEY_SLASH]: lan_address += "."
	else: return false
	if link != null: link.address = lan_address
	queue_redraw()
	return true

func _lan() -> void:
	_sections("play")
	_back_link()
	var s: int = link.state if link != null else WeightLink.OFF
	var y: float = BAR + 74.0
	_text(DELA, Vector2(X0, BAR + 44), "ДУЭЛЬ С ДРУГОМ", 36, pal.big, 1, X1 - X0)
	var say := "Два компьютера в одной сети Wi-Fi, у обоих эта игра одной версии. Один создаёт бой, второй подключается. В лиги такая дуэль не идёт."
	match s:
		WeightLink.HOST: say = "Ждём друга. Пусть он нажмёт «Подключиться».\nЕсли не находит, пусть наберёт адрес: %s\nСпросит система про доступ к сети, разреши." % (", ".join(WeightLink.places().slice(0, 2)) if not WeightLink.places().is_empty() else "сети нет, включи Wi-Fi")
		WeightLink.SEEK: say = "Ищем бой друга в этой сети. Если долго не находит, набери цифрами адрес с его экрана.\nСпросит система про доступ к сети, разреши."
		WeightLink.READY: say = "Друг на связи. " + ("Начинай, когда оба готовы." if link.host else "Бой начнёт он.")
	_note(y, say, 27)
	var row := BY - 104.0
	if s == WeightLink.READY:
		_face(link.mine.hero, Vector2(X0 + 70, row - 20), 130.0)
		_face(link.theirs.hero, Vector2(X0 + 390, row - 20), 130.0)
		_text(DELA, Vector2(X0 + 230, row - 20), "ПРОТИВ", 26, ink)
	elif s == WeightLink.SEEK or s == WeightLink.LOST: _text(DELA, Vector2(X0, row), "АДРЕС: " + (lan_address if lan_address != "" else "НАЙДЁМ САМИ"), 30, ink, 1, X1 - X0)
	var news: String = link.why if link != null and link.why != "" else lan_last
	if news != "": _text(DELA, Vector2(X1, BY - 30.0), news, 26, pal.big, 2, X1 - X0)
	match s:
		WeightLink.READY: _buttons(["В БОЙ", "lan_go"] if link.host else ["ЖДЁМ ДРУГА", "lan_wait"], ["ОТКЛЮЧИТЬСЯ", "lan_off"])
		WeightLink.HOST, WeightLink.SEEK: _buttons(["ИЩЕМ..." if s == WeightLink.SEEK else "ЖДЁМ ДРУГА", "lan_wait"], ["ОТМЕНА", "lan_off"])
		_: _buttons(["СОЗДАТЬ БОЙ", "lan_host"], ["ПОДКЛЮЧИТЬСЯ", "lan_join"])

const MODE_SAY := ["8 бойцов, бой за очки лиги", "Один на один, до двух побед", "Четверо на рушащемся полу", "Без очков: выбираешь арену и соперников", "Девять шагов: удар, блок, рывок"]

# ---------- кампания ----------
var delve := {}                       # чем кончился последний спуск
## Залы цепью сверху вниз: кто стоит, чем берут и докуда ты уже доходил.
func _campaign() -> void:
	page.wear = {"hero": Heroes.LADLE, "ball": Heroes.LADLE}
	_sections("play")
	_back_link()
	_text(DELA, Vector2(X0, BAR + 46), "КАМПАНИЯ: КОТЕЛЬНАЯ", 40, pal.big, 1, X1 - X0)
	_text(SOFIA, Vector2(X0, BAR + 92), ("Четыре зала подряд, жизнь одна. Между залами +%d деления, перед Литейщиком здоровье полное" % Descent.HEAL) if ladder.ranked() else "Пройди первый зал, и откроются бои за очки. Жизнь одна на все четыре", 23, ink, 1, X1 - X0)
	_rooms(BAR + 116.0, BY - 74.0, ladder.deep, -1)
	_rule(BY - 64.0, 2.0)
	var won := ladder.sunk > 0
	_text(SOFIA, Vector2(X0, BY - 34), "Завод поднят на %s. За каждое %s" % [WeightLore.links(ladder.sunk), WeightSkins.coins(WeightLadder.SUNK_NEXT)] if won else "За первую победу ядро «Ковш» и %s" % WeightSkins.coins(WeightLadder.SUNK_FIRST), 24, ink, 1, X1 - X0 - 90)
	Heroes.shot(self, Heroes.LADLE, Vector2(X1 - 34, BY - 34), 29.0)
	_buttons(["ПЕРВЫЙ УРОК" if ladder.raw() else "СПУСТИТЬСЯ", "descent"])

func _rooms(y0: float, y1: float, passed: int, fell: int) -> void:
	var h := (y1 - y0) / 4.0
	draw_line(Vector2(X0 + 36, y0 + h / 2), Vector2(X0 + 36, y1 - h / 2), ink, 5.0)
	for n in Descent.ROOMS.size():
		var c := Vector2(X0 + 36, y0 + h * (n + 0.5))
		var z := minf(h * 0.92, 88.0 if n == 3 else 74.0)
		_face([9, 10, 11, 8][n], c, z)
		var x := X0 + 92.0
		var up := 15.0 if h > 62.0 else 0.0           # тесно: остаются только названия
		_text(DELA, Vector2(x, c.y - up), Descent.ROOMS[n].name.to_upper(), 27, Color("f0604a") if n == fell else ink, 1, X1 - x - 130)
		if up > 0.0: _text(SOFIA, Vector2(x, c.y + 16), Descent.ROOMS[n].say, 21, ink, 1, X1 - x - 10)
		var say := "здесь погиб" if n == fell else "пройден" if n < passed else ""
		if say != "": _text(SOFIA, Vector2(X1, c.y - up), say, 21, Color("f0604a") if n == fell else ink, 2)

func _result_delve() -> void:
	var won: bool = delve.won
	var y: float = _big_lines(["ЛИТЕЙЩИК", "ПОГАС"] if won else ["ЗАЛ %d ИЗ 4" % (int(delve.rooms) + 1)], 86.0, 96.0, pal.big)[0]
	var say := "Ядро «Ковш» твоё, оно уже лежит у бойца. И %s" % WeightSkins.coins(delve.coins) if delve.first else "За победу %s" % WeightSkins.coins(delve.coins) if won else "Дальше, чем раньше. Ещё немного" if delve.best else "Спуск начинается сначала"
	_text(SOFIA, Vector2(X0, y + 30), say, 25, ink, 1, X1 - X0)
	if won: _lines_(WeightLore.ENDING if delve.first else WeightLore.AGAIN, Vector2(X0, y + 62.0), X1 - X0, BY - 62.0 - y - 62.0, 30)
	else: _rooms(y + 54.0, BY - 62.0, int(delve.rooms), int(delve.rooms))
	var m := match_stats
	_text(SOFIA, Vector2(X0, BY - 30), "Попаданий %d из %d, выбито %d, время %d:%02d" % [m.hits, m.throws, m.kills, int(m.time) / 60, int(m.time) % 60], 22, ink, 1, X1 - X0)

# ---------- боец ----------
const PART := ["hero", "ball", "trick", "jig"]
const PART_SAY := ["ПЕРСОНАЖ", "ЯДРО", "СПОСОБНОСТИ", "ТАНЦЫ"]
var hand := 0                         # на какую клавишу кладём способность: 0 - F, 1 - Q
const SHELF := ["БОЙЦЫ", "СПОСОБНОСТИ", "СУНДУКИ", "ТАНЦЫ"]

func _name(kind: int, i: int) -> String: return [Heroes.WHO[i].name, Heroes.WHO[i].ball][kind] if kind < 2 else Trick.NAMES[i] if kind == 2 else Dance.NAMES[i]
func _size(kind: int) -> int: return Heroes.SOLD + kind if kind < 2 else Trick.NAMES.size() if kind == 2 else Dance.COUNT
func _have(kind: int, i: int) -> bool: return ladder.call("has_" + PART[kind], i)

## Гиря-значок высотой h, at - левый край и середина. Возвращает, сколько заняла.
func _coin(at: Vector2, h: float, fade := 1.0) -> float:
	var q: Rect2 = WeightParts.CHEST[2]
	var w := h * q.size.x / q.size.y
	page.chest(self, 2, Rect2(at.x, at.y - h / 2.0, w, h), Color(1, 1, 1, fade))
	return w

## Вкладки: ячейки одной ширины на всю колонку, выбранная залита.
func _tabs(items: Array, current: String) -> void:
	var z := 24
	var gap := 34.0
	var all := func() -> float: return items.reduce(func(a: float, it: Array) -> float: return a + _wide(BLACK, it[0], z) + gap, -gap)
	while z > 15 and all.call() > X1 - X0: z -= 1
	draw_rect(Rect2(X0, BAR + 57, X1 - X0, 1), Color(BONE, 0.2))
	var x := X0
	for it: Array in items:
		var w := _wide(BLACK, it[0], z)
		var on: bool = it[1] == current
		var r := Rect2(x - gap / 2.0 if x > X0 else x, BAR + 12.0, w + gap * (1.0 if x > X0 else 0.5), 46)
		areas.append([r, it[1]])
		_text(BLACK, Vector2(x, r.get_center().y + 1), it[0], z, Color(BONE, 1.0 if on else 0.6 + 0.4 * _hover_amount(it[1])), 1)
		if on: draw_rect(Rect2(x, r.end.y - 4, w, 4), RED)
		x += w + gap

const HEAD := BAR + 60.0                # отсюда начинается заголовок под вкладками
func _looks() -> void:
	var tabs := []
	for n in PART_SAY.size(): tabs.append([PART_SAY[n], "part_%d" % n])
	_tabs(tabs, "part_%d" % part)
	var worn: int = ladder.get(PART[part]) if part != 2 or hand == 0 else ladder.second()
	var seen := trial if trial >= 0 else worn
	for i in _size(part): if _hovered("wear_%d" % i): seen = i
	if part == 2:
		_feats("wear", worn, seen, HEAD + 122.0, size.y - 50.0)
		var got := range(Trick.NAMES.size()).filter(ladder.has_trick).size()
		_text(SOFIA, Vector2(X0, size.y - 26), "Всё открыто в мастерской" if ladder.full else "Собраны все способности" if got == Trick.NAMES.size() else "Собрано %d из %d. Остальные лежат в сундуках и продаются в магазине" % [got, Trick.NAMES.size()], 21, ink, 1, X1 - X0)
		_sections("looks")
		return
	if part == 3:
		page.jig = seen
		page.wear = {"hero": ladder.hero, "ball": ladder.ball}
		_text(DELA, Vector2(X0, HEAD + 38), Dance.NAMES[seen].to_upper(), 42, pal.big, 1, X1 - X0)
		_text(SOFIA, Vector2(X0, HEAD + 78), Dance.SAY[seen] + ". " + ("Надет" if seen == worn else "Нажми, чтобы надеть" if ladder.has_dance(seen) else "Нажми, и откроется магазин"), 23, ink, 1, X1 - X0)
		_steps("wear", worn, seen, HEAD + 104.0, size.y - 44.0)
		_sections("looks")
		_text(SOFIA, Vector2(X0, size.y - 22), "В бою встань и нажми %s. Танцует и победитель. Силы не прибавляет" % ("КРЕСТОВИНУ ВВЕРХ" if controls_pad else "H"), 21, ink, 1, X1 - X0)
		return
	var y0 := HEAD + 104.0
	var cw := (X1 - X0 + 8.0) / 4.0
	var ch := minf((size.y - 44.0 - y0) / 2.0, 270.0)
	var cols := 4 if _size(part) < 9 else 5
	cw = (X1 - X0 + 8.0) / cols
	for i in _size(part): _card(i, Rect2(X0 + (i % cols) * cw, y0 + (i / cols) * ch, cw - 8, ch - 8), "wear_%d" % i, i == worn, part == 1)
	page.wear[PART[part]] = seen
	var note := "Надето" if seen == worn else "Нажми, чтобы надеть" if _have(part, seen) else "Нажми, и откроется магазин" if seen < Heroes.SOLD else "Нажми, и откроется кампания"
	_text(DELA, Vector2(X0, HEAD + 38), _name(part, seen).to_upper(), 42, pal.big, 1, X1 - X0)
	_text(SOFIA, Vector2(X0, HEAD + 78), (Heroes.WHO[seen].say if part == 0 else "Ядро персонажа «%s», подходит любому" % Heroes.title(seen) if seen < Heroes.SOLD else "Награда за победу над Литейщиком в кампании") + ". " + note, 22, ink, 1, X1 - X0)
	_sections("looks")
	_text(SOFIA, Vector2(X0, size.y - 22), "Меняется только вид, силы никому не прибавляет. Все ядра одинаковы в ударе", 21, ink, 1, X1 - X0)

## Сундуки копятся: здесь видно, сколько их, что внутри и с каким шансом.
func _stash() -> void:
	var n := ladder.chests
	_text(DELA, Vector2(X0, HEAD + 38), "СУНДУКОВ НЕТ" if n == 0 else _count(n, "СУНДУК", "СУНДУКА", "СУНДУКОВ"), 42, pal.big, 1, X1 - X0)
	_text(SOFIA, Vector2(X0, HEAD + 78), "Сундук дают за каждую победу. Открывай сразу или копи, они не пропадут", 22, ink, 1, X1 - X0)
	var low := BY - 16.0 if n > 0 else size.y - 30.0
	var most := mini(maxi(n, 1), 9)
	var zone := Rect2(X0, HEAD + 104, (X1 - X0) * 0.56, low - HEAD - 104)
	var rows: Array = [[1], [2], [2, 1], [3, 1], [3, 2], [3, 2, 1], [4, 2, 1], [4, 3, 1], [4, 3, 2]][most - 1]      # сложены горкой
	var side := minf(zone.size.x / (rows[0] + 0.1), zone.size.y / (rows.size() * 0.76 + 0.12))
	for k in range(rows.size() - 1, -1, -1):
		for i: int in rows[k]:
			var c := Vector2(zone.get_center().x + (i - (rows[k] - 1) / 2.0) * side, zone.end.y - side * (0.42 + k * 0.72))
			page.chest(self, 0, Rect2(c - Vector2(side, side) * 0.49, Vector2(side, side) * 0.98), Color(1, 1, 1, 1.0 if n > 0 else 0.35))
	var x := X0 + (X1 - X0) * 0.60
	var y := HEAD + 146.0
	_text(BLACK, Vector2(x, y - 22), "ЧТО ВНУТРИ", 25, ink, 1)
	var luck := 100.0 / WeightLadder.LUCK if not ladder.crafts().is_empty() else 0.0
	var list := []
	for q: Array in WeightLadder.LOOT: list.append([WeightSkins.coins(q[1]), q[0] * (1.0 - luck / 100.0)])
	if luck > 0.0: list.append(["Новая способность", luck])
	for q: Array in list:
		_rule(y, 1.6, x, X1)
		_text(SOFIA, Vector2(x, y + 22), q[0], 23, ink, 1, X1 - x - 70)
		_text(SOFIA, Vector2(X1, y + 22), "%d %%" % roundi(q[1]), 23, ink, 2)
		y += 43.0
	_rule(y, 1.6, x, X1)
	draw_multiline_string(SOFIA, Vector2(x, y + 32), "Ещё сундуки и гири лежат на дороге лиг. ", HORIZONTAL_ALIGNMENT_LEFT, X1 - x, 20, 5, ink)
	if n > 1: _buttons(["ОТКРЫТЬ ОДИН", "chest", true], ["ВСЕ %d" % n, "chest_all"])
	elif n == 1: _buttons(["ОТКРЫТЬ", "chest", true])

# ---------- магазин ----------
func _shown() -> int:
	if shelf == 3:
		if trial >= 0: return trial
		for i in Dance.COUNT: if not ladder.has_dance(i): return i
		return ladder.jig
	if shelf != 1: return trial if trial >= 0 else ladder.hero
	if trial >= 0: return trial
	for i in Trick.NAMES.size(): if not ladder.has_trick(i): return i      # сразу то, чего ещё нет
	return maxi(ladder.trick, 0)

func _shop() -> void:
	if shelf == 1 and not WeightView.PC: shelf = 0
	var tabs := []
	for n in SHELF.size(): if n != 1 or WeightView.PC: tabs.append([SHELF[n] + (" %d" % ladder.chests if n == 2 and ladder.chests > 0 else ""), "shelf_%d" % n])
	_tabs(tabs, "shelf_%d" % shelf)
	_sections("shop")
	if shelf == 2:
		_stash()
		return
	if shelf == 3:
		_jigs()
		return
	var at := _shown()                               # выбор только нажатием: кнопка внизу всегда про того, кто на листе
	var cost: int = WeightSkins.CRAFT if shelf == 1 else Heroes.price(at)
	var own: bool = ladder.has_trick(at) if shelf == 1 else ladder.bought(at)
	var on: bool = own and (at in [ladder.trick, ladder.second()] if shelf == 1 else ladder.hero == at)
	if shelf == 1: _feats("feat", ladder.trick, at, HEAD + 122.0, BY - 6.0)
	else:
		var y0 := HEAD + 130.0
		var cw := (X1 - X0 + 8.0) / 4.0
		var ch := minf((BY - 6.0 - y0) / 2.0, 260.0)
		for i in Heroes.SOLD: _card(i, Rect2(X0 + (i % 4) * cw, y0 + (i / 4) * ch, cw - 8, ch - 8), "card_%d" % i, i == at)
		page.wear = {"hero": at, "ball": at}
		var who: Dictionary = Heroes.WHO[at]
		_text(DELA, Vector2(X0, HEAD + 36), who.name.to_upper(), 42, pal.big, 1, X1 - X0)
		_text(SOFIA, Vector2(X0, HEAD + 75), who.say, 23, ink, 1, X1 - X0)
		_text(SOFIA, Vector2(X0, HEAD + 104), "%s. В комплекте своё ядро: %s. Силы не прибавляет, меняется только вид" % ["Персонаж" if who.of < 0 else "Скин персонажа «%s»" % Heroes.title(who.of), str(who.ball).to_lower()], 21, ink, 1, X1 - X0)
	var first := ["ВЗЯТЬ В БОЙ" if shelf == 1 else "НАДЕТЬ", "put_on"]
	if not own: first = ["КУПИТЬ ЗА %d" % cost, "buy"] if ladder.coins >= cost else ["НЕ ХВАТАЕТ %d" % (cost - ladder.coins), "shop_none"]
	elif on: first = ["УЖЕ С ТОБОЙ" if shelf == 1 else "НАДЕТО", "shop_none"]
	_buttons(first)

## Танцы: слева боец пляшет выбранный, на карточках он же застыл в позе. Надет один.
func _jigs() -> void:
	var at := _shown()
	page.jig = at
	page.wear = {"hero": ladder.hero, "ball": ladder.ball}
	_text(DELA, Vector2(X0, HEAD + 36), Dance.NAMES[at].to_upper(), 42, pal.big, 1, X1 - X0)
	_text(SOFIA, Vector2(X0, HEAD + 75), Dance.SAY[at], 23, ink, 1, X1 - X0)
	_text(SOFIA, Vector2(X0, HEAD + 104), "Надетый танец пляшешь в бою клавишей H, его видят все. Силы не прибавляет", 21, ink, 1, X1 - X0)
	_steps("jig", ladder.jig, at, HEAD + 130.0, BY - 6.0)
	if ladder.has_dance(at): _buttons(["НАДЕТ", "shop_none"] if at == ladder.jig else ["НАДЕТЬ", "put_on"])
	elif ladder.coins >= Dance.PRICE[at]: _buttons(["КУПИТЬ ЗА %d" % Dance.PRICE[at], "buy"])
	else: _buttons(["НЕ ХВАТАЕТ %d" % (Dance.PRICE[at] - ladder.coins), "shop_none"])

## Карточки танцев, одни и те же у бойца и в магазине.
func _steps(act: String, worn: int, at: int, y0: float, low: float) -> void:
	var cols := 4 if Dance.COUNT > 4 else 2
	var cw := (X1 - X0 + 8.0) / cols
	var ch := minf((low - y0) / ceilf(Dance.COUNT / float(cols)), 400.0)
	for i in Dance.COUNT:
		var r := Rect2(X0 + (i % cols) * cw, y0 + (i / cols) * ch, cw - 8, ch - 8)
		var what := "%s_%d" % [act, i]
		areas.append([r, what])
		var have := ladder.has_dance(i)
		var k := _hover_amount(what)
		draw_rect(r, _well())
		if i == at: draw_rect(r.grow(1.0), BONE, false, 4.0)
		elif k > 0.0: draw_rect(r.grow(-1.0), Color(BONE, k), false, 3.0)
		var z := minf((r.size.y - 46.0) * 1.55, r.size.x * 1.25)
		Dance.front(self, ladder.hero, i, 0.0, Vector2(r.get_center().x, r.end.y - 50.0), z, Color(1, 1, 1, 1.0 if have else 0.6), Dance.LOOK[i])
		_text(SOFIA, Vector2(r.position.x + 12, r.end.y - 19), Dance.NAMES[i], 21, Color(BONE, 1.0 if have else 0.75), 1, r.size.x - 24 - (70 if i == worn else 0))
		if i == worn: _text(SOFIA, Vector2(r.end.x - 12, r.end.y - 19), "надет", 20, BONE, 2)
		if not have:
			var w := _text(BLACK, Vector2(r.end.x - 12, r.position.y + 20), str(Dance.PRICE[i]), 23, BONE if ladder.coins >= Dance.PRICE[i] else Color(BONE, 0.6), 2) + 24.0
			_coin(Vector2(r.end.x - 12 - w, r.position.y + 18), 23)

## Тёмная карточка: бойца видно так же, как на арене. Одна и та же у бойца и в магазине.
func _card(i: int, r: Rect2, action: String, on: bool, shot := false) -> void:
	areas.append([r, action])
	var k := _hover_amount(action)
	var own: bool = ladder.call("has_ball" if shot else "has_hero", i)
	var dark := _well()
	draw_rect(r, dark)
	if on: draw_rect(r.grow(1.0), BONE, false, 4.0)
	elif k > 0.0: draw_rect(r.grow(-1.0), Color(BONE, k), false, 3.0)
	var foot := 40.0
	var side := minf(r.size.x, r.size.y - foot)
	var c := Vector2(r.get_center().x, r.position.y + (r.size.y - foot) / 2.0 + 5.0 - 4.0 * k)
	var fade := Color(1, 1, 1, 1.0 if own or screen == "shop" else 0.5)
	if shot: Heroes.shot(self, i, c, side * 0.42, fade)
	else: Heroes.bust(self, i, c, side * (0.50 + 0.02 * k), fade)
	var s: String = Heroes.title(i)
	var tight := r.size.x < 190.0                    # узкая карточка: цена и «есть» уходят в верхний угол, имени вся строка
	var low := r.position.y + 20.0 if tight else r.end.y - 20.0
	var w := 0.0
	if on: w = _text(SOFIA, Vector2(r.end.x - 12, low), "надето" if screen == "looks" else "выбран", 20, BONE, 2)
	elif own: w = _text(SOFIA, Vector2(r.end.x - 12, low), "есть", 20, Color(BONE, 0.7), 2)
	elif i >= Heroes.SOLD: w = _text(SOFIA, Vector2(r.end.x - 12, low), "в кампании", 20, BONE, 2)
	else:
		w = _text(BLACK, Vector2(r.end.x - 12, low), str(Heroes.price(i)), 25, BONE if ladder.coins >= Heroes.price(i) else Color(BONE, 0.6), 2) + 24.0
		_coin(Vector2(r.end.x - 12 - w, low - 2), 25)
	_text(BLACK, Vector2(r.position.x + 12, r.end.y - 20), s.to_upper(), 23, BONE, 1, r.size.x - (0.0 if tight else w) - 24.0 - (0.0 if tight else 10.0))

## Способности: сверху, что делает выбранная, ниже все карточками. В бой берут две.
func _feats(action: String, worn: int, seen: int, y0: float, y1: float) -> void:
	var wide := X1 - X0 - (130.0 if action == "feat" else 250.0)
	if action == "wear":                             # две клавиши: нажми, какую меняешь
		for s in 2:
			var r := Rect2(X1 - 226 + s * 117, HEAD + 12, 109, 100)
			var c := _frame(r, "hand_%d" % s, hand == s)
			var i: int = [ladder.trick, ladder.second()][s]
			if i >= 0:
				draw_circle(r.position + Vector2(68, 50), 36, INK, true, -1.0, true)
				_mark(i, r.position + Vector2(68, 50), 34, Color.WHITE)
			else: _text(SOFIA, r.position + Vector2(68, 50), "пусто", 19, c)
			_text(BLACK, r.position + Vector2(18, 20), "FQ"[s], 24, c)
	if seen >= 0:
		_text(DELA, Vector2(X0, HEAD + 34), Trick.NAMES[seen].to_upper(), 38, pal.big, 1, wide)
		draw_multiline_string(SOFIA, Vector2(X0, HEAD + 74), Trick.SAY[seen], HORIZONTAL_ALIGNMENT_LEFT, wide, 21, 2, ink)
		if action == "feat":
			draw_circle(Vector2(X1 - 50, HEAD + 62), 48, INK, true, -1.0, true)
			_mark(seen, Vector2(X1 - 50, HEAD + 62), 46, Color.WHITE)
	else:
		_text(DELA, Vector2(X0, HEAD + 34), "ПОКА ПУСТО", 38, pal.big, 1, wide)
		draw_multiline_string(SOFIA, Vector2(X0, HEAD + 74), "Две на бой, F и Q, три заряда на обе. Зажал: видно, куда попадёт, отпустил: сработала", HORIZONTAL_ALIGNMENT_LEFT, wide, 21, 2, ink)
	var many := Trick.NAMES.size()
	var cols := 6
	var rows := ceili(many / float(cols))
	var cw := (X1 - X0 + 8.0) / cols
	var ch := minf((y1 - y0) / rows, 150.0)
	for i in many:
		var r := Rect2(X0 + (i % cols) * cw, y0 + (i / cols) * ch, cw - 8, ch - 8)
		var what := "%s_%d" % [action, i]
		areas.append([r, what])
		var have := ladder.has_trick(i)
		var on := i == (seen if action == "feat" else worn)
		var k := _hover_amount(what)
		draw_rect(r, _well())
		if on: draw_rect(r.grow(1.0), BONE, false, 4.0)
		elif k > 0.0: draw_rect(r.grow(-1.0), Color(BONE, k), false, 3.0)
		var half := minf(r.size.y - 30.0, r.size.x) / 2.0
		_mark(i, Vector2(r.get_center().x, r.position.y + 4 + half), half * 0.94, Color(1, 1, 1, 1.0 if have else 0.52))
		_text(SOFIA, Vector2(r.get_center().x, r.end.y - 15), Trick.NAMES[i], 18, Color(BONE, 1.0 if have else 0.62), 0, r.size.x - 10)
		var key := [ladder.trick, ladder.second()].find(i)
		if key >= 0: _text(BLACK, Vector2(r.end.x - 17, r.position.y + 18), "FQ"[key], 24, BONE)
		elif have: page.sign_(self, WeightPoster.TICK, Vector2(r.end.x - 17, r.position.y + 17), 22, BONE)

	if many % cols > 0 and action == "feat":         # цена одна на все: пишем её на свободном месте в последнем ряду
		var at := Vector2(X0 + (many % cols) * cw + 6, y0 + (rows - 0.5) * ch - 4)
		var w := _coin(at, 44.0)
		_text(DELA, at + Vector2(w + 10, -11), str(WeightSkins.CRAFT), 26, ink, 1)
		_text(SOFIA, at + Vector2(w + 10, 15), "цена любой", 19, ink, 1)

func _mark(n: int, at: Vector2, half: float, col: Color) -> void:
	var tex := WeightView.sheet("poster/tricks")
	var z := tex.get_width() / 4.0
	draw_texture_rect_region(tex, Rect2(at.x - half, at.y - half, half * 2, half * 2), Rect2(n % 4 * z + 2, n / 4 * z + 2, z - 4, z - 4), col)

# ---------- сундук ----------
const SHAKE := [0.0, 7.0, -6.0, 5.0, -8.0, 7.0, -4.0, 0.0]
func _chest() -> void:
	var opened := loot_t >= OPENS or calm
	var trick := WeightSkins.kind(loot) == "trick"
	var n := WeightSkins.number(loot)
	var many: int = haul[0] if loot == "all" else 1
	_nav([], "", ["НАЗАД", "back"])
	var zone := Rect2(X0, 84, X1 - X0, BY - 104)
	if not opened:
		var s: float = SHAKE[int(loot_t * 14.0) % SHAKE.size()] * clampf(loot_t * 2.0, 0.2, 1.0)
		page.chest(self, 0, Rect2(zone.position + Vector2(s, -absf(s)), zone.size).grow(-40))
		_text(BLACK, Vector2(24, BAR / 2.0 + 1), "СУНДУК ЗА ПОБЕДУ" if many == 1 else "СРАЗУ " + _count(many, "СУНДУК", "СУНДУКА", "СУНДУКОВ"), 23, BONE, 1)
		_buttons(["ОТКРЫВАЮ", "chest_skip"])
		return
	_text(BLACK, Vector2(24, BAR / 2.0 + 1), "ИЗ СУНДУКА" if many == 1 else "ИЗ " + _count(many, "СУНДУКА", "СУНДУКОВ", "СУНДУКОВ"), 23, BONE, 1)
	var arts: Array = [n] if trick else haul[2] if loot == "all" else []
	var sum: int = haul[1] if loot == "all" else 0 if trick else n
	var big := _big_lines([Trick.NAMES[n].to_upper() if trick else WeightSkins.coins(sum).to_upper()], 88.0, 118.0, pal.big)
	var say: String = "Способность. " + Trick.SAY[n] if trick else "На счету %s" % WeightSkins.coins(ladder.coins)
	if not trick:
		var lack := 0
		for i in Heroes.SOLD: if not ladder.bought(i) and Heroes.price(i) > ladder.coins and (lack == 0 or Heroes.price(i) - ladder.coins < lack): lack = Heroes.price(i) - ladder.coins
		if range(Heroes.SOLD).any(func(i: int) -> bool: return not ladder.bought(i) and Heroes.price(i) <= ladder.coins): say += ". Уже хватает на нового бойца"
		elif lack > 0: say += ". До следующего бойца ещё %d" % lack
	if loot == "all" and not arts.is_empty(): say += ". И способности: " + ", ".join(arts.map(func(i: int) -> String: return Trick.NAMES[i])) if arts.size() < 3 else ". И ещё " + _count(arts.size(), "способность", "способности", "способностей")
	_text(SOFIA, Vector2(X0, big[0] + 34), say, 25, ink, 1, X1 - X0)
	var y: float = big[0] + 60.0
	page.chest(self, 1, Rect2(X0, y, (X1 - X0) * (0.62 if not arts.is_empty() else 1.0), BY - y - 16))
	if not arts.is_empty():
		var c := Vector2(X0 + (X1 - X0) * 0.81, (y + BY - 16) / 2.0)
		var r := minf((BY - y - 20) / 2.0, (X1 - X0) * 0.18)
		draw_circle(c, r, INK, true, -1.0, true)
		_mark(arts[0], c, r * 0.96, Color.WHITE)
	var more: Array = ["ЕЩЁ %d" % ladder.chests, "chest", true] if ladder.chests > 0 else []
	if trick and not n in [ladder.trick, ladder.second()]: _buttons(["ВЗЯТЬ В БОЙ", "chest_wear"], more)
	else: _buttons(["ДАЛЬШЕ", "back"], more if ladder.chests > 0 else ["В МАГАЗИН", "shop"] if sum > 0 else [])

# ---------- лотерея первой способности ----------
## Знаки по кругу строками: ряд слева направо, следующий обратно. Останавливается на выпавшем.
const LOT := 6
func _lot_cell() -> int:
	var many := Trick.NAMES.size()
	var to := WeightSkins.number(loot)
	var steps := many * 2 + _snake(to)
	var k := clampf(lot_t / SPIN, 0.0, 1.0)
	return _snake(int(steps * (1.0 - pow(1.0 - k, 2.6)) + 0.02) % many)
## Место в змейке по номеру знака, и обратно тоже: ряд через один читается задом наперёд.
func _snake(i: int) -> int:
	var row := i / LOT
	if row % 2 == 0: return i
	return row * LOT + mini(LOT, Trick.NAMES.size() - row * LOT) - 1 - i % LOT

func _lot() -> void:
	var won_ := WeightSkins.number(loot) if lot_t >= 0.0 else -1
	var done := lot_t >= SPIN
	_nav([], "", ["НАЗАД", "back"] if lot_t < 0.0 else [])
	_text(BLACK, Vector2(24, BAR / 2.0 + 1), "ТВОЯ ПЕРВАЯ СПОСОБНОСТЬ", 23, BONE, 1)
	var w := X1 - X0
	var big := _big_lines([Trick.NAMES[won_].to_upper() if done else "ЛОТЕРЕЯ"], 88.0, 104.0, pal.big, w - 170.0 if done else w)
	var say: String = Trick.SAY[won_] if done else "Способность даём каждому, а какую, решит случай. Шанс у всех одинаковый."
	var room := w - 170.0 if done else w
	draw_multiline_string(SOFIA, Vector2(X0, big[0] + 36), say, HORIZONTAL_ALIGNMENT_LEFT, room, 23, 2, ink)
	if audit_text: text_bounds.append({"text": say, "bounds": Rect2(Vector2(X0, big[0] + 16), SOFIA.get_multiline_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, room, 23, 2)), "size": 23, "preferred": 23, "width": 0.0})
	if done:                                         # выпавшая крупно, как печать на афише
		var k := 1.0 if calm else 1.0 + 0.5 * pow(maxf(0.0, 1.0 - (lot_t - SPIN) / 0.1), 2.0)
		draw_circle(Vector2(X1 - 76.0, 160.0), 74.0 * k, INK, true, -1.0, true)
		_mark(won_, Vector2(X1 - 76.0, 160.0), 71.0 * k, Color.WHITE)
	var y := 244.0
	var many := Trick.NAMES.size()
	var h := (BY - 36.0 - y) / ceili(many / float(LOT))
	var cell := w / LOT
	for n in many:
		var c := Vector2(X0 + cell * (n % LOT + 0.5), y + h * (n / LOT + 0.5) - 11.0)
		var on := n == won_ if done else n == lot_at and lot_t >= 0.0
		var half := minf(cell, h - 24.0) * (0.50 if on else 0.44)
		var fade := 1.0 if on or lot_t < 0.0 else 0.30 if done else 0.55
		if on: draw_circle(c, half + 4.0, pal.mark, true, -1.0, true)
		draw_circle(c, half, Color(INK, fade), true, -1.0, true)
		_mark(n, c, half * 0.96, Color(1, 1, 1, fade))
		_text(SOFIA, Vector2(c.x, c.y + h * 0.5 - 1.0), Trick.NAMES[n], 18, ink if on or lot_t < 0.0 else _soft(0.55), 0, cell - 6.0)
	_text(SOFIA, Vector2(X0, BY - 20.0), "Она уже с тобой, клавиша F. Вторая ляжет на Q: они в магазине и в сундуках, в одном из %d" % WeightLadder.LUCK if done else "Одна на бой: три раза с перерывом 20 секунд, в дуэли один раз за раунд", 19, ink, 1, w)
	if done: _buttons(["В БОЙ", lot_then])
	elif lot_t < 0.0: _buttons(["КРУТИТЬ", "lot_spin"])
	else: _buttons(["КРУТИМ", "lot_skip"])

# ---------- лиги ----------
func _league() -> void:
	match page_:
		0: _league_all()
		1: _league_duels()
		2: _league_plant()
	_tabs([["ДОРОГА ЛИГ", "page_0"], ["ДУЭЛИ", "page_1"], ["ЗАВОД", "page_2"]], "page_%d" % page_)
	_sections("league")

## Вся дорога сразу: пять лиг по три ступени, на каждой видно награду, и «Легенда» в конце.
func _league_all() -> void:
	_lay(WeightPoster.NIGHT)
	var y := BAR + 72.0
	var h := (size.y - y - 10.0) / 6.0
	var side := 208.0
	for n in 6:
		var q: Dictionary = WeightPoster.PAPERS[mini(n, 4)]
		var band := Rect2(X0, y + n * h, X1 - X0, h - 8.0)
		var now := WeightLadder.crest(ladder.rank) == n
		draw_rect(band, Color("5c1a13") if n == 5 else Color(q.paper).lightened(0.05))
		var mid := band.get_center().y
		_crest(n * 3, Vector2(X0 + 44, mid), minf(82.0, band.size.y - 4.0), false)
		var x := X0 + 92.0
		_text(BLACK, Vector2(x, mid - 13), WeightLadder.LEAGUES[n].get_slice(" ", 0).to_upper(), 24, BONE, 1, side - 98)
		_text(SOFIA, Vector2(x, mid + 14), "с %d очков" % WeightLadder.RANKS[n * 3][0] if n > 0 else "с самого начала", 19, BONE, 1, side - 98)
		if n == 5:
			var s := "Очки растут без конца. Сундук за каждые %d сверху" % WeightLadder.LEGEND
			var wide := band.size.x - side - 20.0
			if ladder.rank < WeightLadder.TOP:
				_text(SOFIA, Vector2(X0 + side, mid - 14), s, 21, BONE, 1, wide)
				_prize(WeightLadder.TOP, Vector2(X0 + side, mid + 17), 27.0, 22, BONE)
			else:
				_text(DELA, Vector2(X0 + side, mid - 13), _count(ladder.points, "ОЧКО", "ОЧКА", "ОЧКОВ"), 25, BONE, 1, wide)
				_text(SOFIA, Vector2(X0 + side, mid + 17), "Рекорд %d. Сундук за каждую новую сотню" % ladder.peak, 21, BONE, 1, wide)
			continue
		var cell := (band.size.x - side - 4.0) / 3.0
		for k in 3:
			var at := n * 3 + k
			var r := Rect2(X0 + side + k * cell, band.position.y + 8.0, cell - 6.0, band.size.y - 16.0)
			var got := at <= ladder.rank
			var here := at == ladder.rank
			if got: draw_rect(r, INK)
			else: draw_rect(r.grow(-1.0), Color(BONE, 0.2), false, 2.0)
			if here: draw_rect(r.grow(1.0), BONE, false, 4.0)
			var c := BONE if got else Color(BONE, 0.72)
			_text(DELA, Vector2(r.position.x + 12, r.position.y + 20), WeightLadder.ROMAN[k], 21, c, 1)
			_text(SOFIA, Vector2(r.end.x - 10, r.position.y + 20), "ты здесь: %d" % ladder.points if here else "взята" if got else "%d" % WeightLadder.RANKS[at][0], 19, c, 2, r.size.x - 62)
			if at == 0: _text(SOFIA, Vector2(r.position.x + 12, r.end.y - 20), "отсюда начинают все", 18, Color(c, 0.8), 1, r.size.x - 20)
			else:
				var z := 19
				while z > 13 and _gift_wide(at, 24.0, z) > r.size.x - 22.0: z -= 1
				_prize(at, Vector2(r.position.x + 12, r.end.y - 20), 24.0, z, c)
		if now and ladder.rank < WeightLadder.TOP:
			var k := (ladder.points - ladder.floor_()) / float(ladder.top() - ladder.floor_())
			var r := Rect2(X0 + side + ladder.rank % 3 * cell, band.end.y - 11.0, cell - 6.0, 6)
			draw_rect(r, Color(BONE, 0.35))
			draw_rect(Rect2(r.position, Vector2(r.size.x * k, 6)), RED if n < 4 else BONE)

## Новая ступень или лига: весь лист о ней одной. Приходит сама, когда полоса в итоге дошла до конца.
func _rise() -> void:
	var at: int = won.get("rank_to", ladder.rank)
	var n := WeightLadder.crest(at)
	var fresh: bool = n > WeightLadder.crest(won.get("rank_from", 0))
	_lay(WeightLadder.league(at))
	_nav([], "", [])
	_text(BLACK, Vector2(24, BAR / 2.0 + 1), "ТЫ СТАЛ ЛЕГЕНДОЙ" if n == 5 else "ОТКРЫТА НОВАЯ ЛИГА" if fresh else "НОВАЯ СТУПЕНЬ", 24, BONE, 1)
	var now := 2.0 if calm else t
	var tall := size.y - 720.0
	var z := (214.0 + tall * 0.4) * (1.0 + 0.45 * pow(maxf(0.0, 1.0 - now / 0.22), 2.0))      # герб ударяет по листу, как печать
	var c := Vector2((X0 + X1) / 2.0, BAR + 162.0 + tall * 0.25)
	for i in 24:                                     # лучи краской от печати
		var a := TAU * i / 24.0
		var near := 122.0 + tall * 0.2
		var far := near + (30.0 if i % 2 == 0 else 14.0)
		if now > 0.16 and sin(a) < 0.6: draw_line(c + Vector2.from_angle(a) * near, c + Vector2.from_angle(a) * lerpf(near, far, clampf((now - 0.16) / 0.18, 0.0, 1.0)), pal.mark, 7.0 if i % 2 == 0 else 4.0)
	_crest(at, c, z)
	var y := c.y + 182.0 + tall * 0.2
	_text(DELA, Vector2(c.x, y), WeightLadder.title(at).to_upper(), 48, pal.big, 0, X1 - X0)
	_text(SOFIA, Vector2(c.x, y + 44), "Теперь бой идёт на арене «%s»" % WeightLadder.ARENAS[WeightLadder.HOME[n]] if fresh and n < 5 else "Очки дальше растут без конца, за каждую сотню сундук" if n == 5 else "Эту ступень уже не отнимут", 24, ink, 0, X1 - X0)
	_rule(y + 74, 2.0)
	_text(SOFIA, Vector2(X0, y + 108), "Твоя награда", 24, ink, 1)
	_prize(at, Vector2(X1 - _gift_wide(at, 48.0, 34), y + 108), 48.0, 34, ink)
	_buttons(["ДАЛЬШЕ", "risen"])

func _league_duels() -> void:
	var d := ladder.duels
	_text(SOFIA, Vector2(X0, 152), "Дуэлей %d, побед %d, лучшая серия %d" % [d.fights, d.wins, d.best], 22, ink, 1)
	var cell := (X1 - X0) / 5.0
	var y := 236.0
	for n in 5:
		var got := n < d.taken
		var now := n == d.shield() and not d.champion()
		var c := Vector2(X0 + cell * (n + 0.5), y)
		_shield(n, c, 138, got, now)
		_text(SOFIA, c + Vector2(0, 90), WeightDuels.SHIELDS[n], 22, ink if got or now else _soft(), 0, cell - 6)
		_text(SOFIA, c + Vector2(0, 115), ("взят, был у: " if got else "хозяин: ") + WeightLadder.RIVALS[WeightDuels.KEEPER[n]].name, 18, ink if got or now else _soft(), 0, cell - 4)
	_rule(382, 2.0)
	if d.champion(): _text(DELA, Vector2(X0, 442), "ВСЕ ЩИТЫ ТВОИ", 40, pal.big, 1, X1 - X0)
	else: _links(Vector2(X0, 442), d.links, minf(136.0, (X1 - X0) / 4.8))
	_text(DELA, Vector2(X0, 510), _duel_line(d), 24, ink, 1, X1 - X0)
	_note(530, "Победа даёт звено, победа 2:0 сразу два, поражение снимает одно. Собери пять звеньев и вызови хозяина щита.")
	_text(SOFIA, Vector2(X0, 650), "Следующий соперник: %s. %s" % [WeightLadder.RIVALS[d.rival].name, WeightLadder.RIVALS[d.rival].say], 22, ink, 1, X1 - X0)

## Журнал завода: лист открывается вместе с лигой, где этот ярус стоит.
func _league_plant() -> void:
	_text(SOFIA, Vector2(X0, 152), "Журнал завода. Чем ниже ярус, тем ближе к правде", 23, ink, 1, X1 - X0)
	var h := (size.y - 186.0) / 6.0
	for n in 6:
		var y := 176.0 + n * h
		var got := WeightLore.open_(ladder, n)
		_rule(y, 1.6)
		_crest(n * 3, Vector2(X0 + 38, y + h / 2.0), minf(74.0, h - 8.0), false)
		_text(DELA, Vector2(X0 + 88, y + h / 2.0), WeightLore.JOURNAL[n][0].to_upper(), 20, ink if got else _soft(), 1, 168)
		if got: _lines_(WeightLore.JOURNAL[n][1], Vector2(X0 + 268, y + 6.0), X1 - X0 - 268, h - 10.0)
		else: _text(SOFIA, Vector2(X0 + 268, y + h / 2.0), "Лист откроется: " + WeightLadder.title(n * 3), 20, _soft(), 1, X1 - X0 - 268)

## Абзац по середине отведённой высоты; тесно - мельче.
func _lines_(s: String, at: Vector2, wide: float, high: float, big := 20, col := Color.TRANSPARENT) -> void:
	var z := big
	var box := SOFIA.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, wide, z)
	while z > 13 and box.y > high:
		z -= 1
		box = SOFIA.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, wide, z)
	draw_multiline_string(SOFIA, at + Vector2(0, (high - box.y) / 2.0 + SOFIA.get_ascent(z)), s, HORIZONTAL_ALIGNMENT_LEFT, wide, z, -1, ink if col.a == 0.0 else col)

# ---------- настройки ----------
func _options(y: float, label: String, list: Array) -> void:
	_text(SOFIA, Vector2(X0, y), label, 25, ink, 1, 220)
	var from := X0 + (X1 - X0) * 0.30
	var cell := (X1 - from + 8.0) / list.size()
	var z := 25
	for it: Array in list: while z > 14 and _wide(BLACK, it[0], z) > cell - 20.0: z -= 1
	for n in list.size():
		var r := Rect2(from + n * cell, y - 23, cell - 8.0, 46)
		var c := _frame(r, list[n][1], list[n][2])
		_text(BLACK, r.get_center() + Vector2(0, 1), list[n][0], z, c)

## Громкость ползунком: мышью тянуть, с клавиатуры влево и вправо.
func _slider(y: float, label: String, kind: String) -> void:
	var action := "slide_" + kind
	var r := _rail()
	_text(SOFIA, Vector2(X0, y + 1), label, 25, ink, 1, r.position.x - X0 - 10)
	areas.append([Rect2(r.position.x - 10, y - 20, r.size.x + 20, 40), action])
	var v: int = get(kind + "_level") if get(kind + "_on") else 0
	var k := maxf(_hover_amount(action), float(down == action))
	var at := r.position.x + r.size.x * v / 100.0
	draw_rect(Rect2(r.position.x, y - 3, r.size.x, 6), Color(BONE, 0.22))
	draw_rect(Rect2(r.position.x, y - 3, at - r.position.x, 6), RED)
	draw_rect(Rect2(at - 6 - k, y - 14 - k, 12 + 2 * k, 28 + 2 * k), BONE)
	_text(BLACK, Vector2(X1, y + 1), "%d%%" % v if v > 0 else "выкл", 24, ink, 2)

func _rail() -> Rect2:
	var from := X0 + (X1 - X0) * 0.30
	return Rect2(from + 10, 0, X1 - from - 110.0, 0)

func _slide(kind: String, v: int, keep := true) -> void:
	v = clampi(roundi(v / 5.0) * 5, 0, 100)
	set(kind + "_on", v > 0)
	if v > 0: set(kind + "_level", v)                 # ноль выключает, прежняя громкость помнится
	if keep:
		_commit_pref(kind + "_on")
		_commit_pref(kind + "_level")
		bell.call("ui_volume")
	queue_redraw()

func _slide_to(x: float, keep := false) -> void:
	_measure()
	var r := _rail()
	_slide(down.get_slice("_", 1), roundi((x - r.position.x) / r.size.x * 100.0), keep)

func _onoff(y: float, label: String, key: String, note := "") -> void:
	_options(y, label, [["ВКЛ", key + "_1", get(key)], ["ВЫКЛ", key + "_0", not get(key)]])
	if note != "": _text(SOFIA, Vector2(X0, y + 36), note, 20, _soft(0.80), 1, X1 - X0)

func _settings() -> void:
	var desktop := _desktop_settings()
	if settings_tab == "display" and not desktop: settings_tab = "audio"
	match settings_tab:
		"audio":
			_slider(196.0, "Эффекты", "sfx")
			_slider(268.0, "Музыка", "music")
		"display":
			var y := 196.0
			if _own_window():
				_options(y, "Окно", [["ВЕСЬ ЭКРАН", "fullscreen_1", fullscreen], ["В ОКНЕ", "fullscreen_0", not fullscreen]])
				_options(y + 72, "Кадров в секунду", [["60", "fps_60", fps_limit == 60], ["120", "fps_120", fps_limit == 120], ["БЕЗ ПРЕДЕЛА", "fps_0", fps_limit == 0]])
				y += 144
			_options(y, "Камера", [["БЛИЖЕ К БОЙЦУ", "camera_1", camera_close], ["ВСЯ АРЕНА", "camera_0", not camera_close]])
			_text(SOFIA, Vector2(X0, y + 36), "В бою её переключает клавиша V", 20, _soft(0.80), 1, X1 - X0)
		"play":
			_onoff(196, "Подсказки", "tips", "Напоминания о приёмах во время боя")
			_onoff(286, "Спокойная картинка", "calm", "Меньше тряски и вспышек, афиша не шевелится")
			if hud == null or not hud.desk or DisplayServer.is_touchscreen_available(): _onoff(376, "Помощь прицелу", "assist", "Только когда играешь пальцем")
			else: _onoff(376, "Кнопки внизу", "panel", "Показывать всегда. Иначе они видны только первые три боя")
		"controls": _controls()
	var tabs := [["ЗВУК", "settings_tab_audio"], ["ЭКРАН", "settings_tab_display"], ["ИГРА", "settings_tab_play"], ["УПРАВЛЕНИЕ", "settings_tab_controls"]]
	if not desktop: tabs.remove_at(1)
	_tabs(tabs, "settings_tab_" + settings_tab)
	if settings_return == "pause": _nav([["БОЙ НА ПАУЗЕ", "back"]], "", [])
	else: _sections("settings")

func _controls() -> void:
	_options(172, "Чем играешь", [["КЛАВИАТУРА И МЫШЬ", "keys_0", not controls_pad], ["ГЕЙМПАД", "keys_1", controls_pad]])
	var keys := [["W A S D", "Движение"], ["ЛКМ", "Щёлкнуть: лёгкий удар. Зажать: сильный. Держать дольше: смертельный"], ["ПКМ, R", "Держать: блок. Пластин три, удар сбивает 1, 2 или 3. В последний миг: перехват"], ["ЛКМ ЕЩЁ РАЗ", "Рвануть своё ядро назад: бьёт всех на пути, лучше в спину"], ["ПКМ + ЛКМ", "Толчок щитом вплотную: сбивает замах"], ["ЛКМ, ПКМ", "Замахнуться и щёлкнуть ПКМ: обман, враг зря поднимет щит"], ["ПРОБЕЛ, SHIFT", "Рывок по ходу движения"], ["E", "Подтянуться к своему ядру"], ["F, Q", "Способности, заряды общие: зажми и целься, отпусти. Зеркало и Импульс сразу"], ["F, ПКМ", "Держа F, щёлкнуть ПКМ: ложная способность, заряд цел"], ["H", "Танец, пока стоишь. Выбрать можно в разделе БОЕЦ"], ["V", "Камера ближе или вся арена"], ["ESC", "Пауза"]]
	if _own_window(): keys.append(["F11", "Весь экран"])
	var pads := [["LS", "Движение"], ["RS", "Прицел"], ["RT", "Нажать: лёгкий удар. Держать: сильный. Дольше: смертельный"], ["RB", "Держать: блок. Пластин три, удар сбивает 1, 2 или 3. В последний миг: перехват"], ["RT ЕЩЁ РАЗ", "Рвануть своё ядро назад: бьёт всех на пути, лучше в спину"], ["RB + RT", "Толчок щитом вплотную: сбивает замах"], ["RT, RB", "Замахнуться и щёлкнуть RB: обман, враг зря поднимет щит"], ["A", "Рывок по ходу движения"], ["LB", "Подтянуться к своему ядру"], ["X", "Способность: зажми и целься, отпусти. Зеркало и Импульс сразу"], ["X, RB", "Держа X, нажать RB: ложная способность, заряд цел"], ["КРЕСТ ВВЕРХ", "Танец, пока стоишь. Выбрать можно в разделе БОЕЦ"], ["R3", "Камера ближе или вся арена"], ["START", "Пауза"]]
	var list: Array = pads if controls_pad else keys
	var h := minf(56.0, (size.y - 226.0) / list.size())
	for n in list.size():
		var y := 214.0 + n * h
		_rule(y, 1.6)
		_text(DELA, Vector2(X0, y + h / 2.0 + 1), list[n][0], 21, ink, 1, 220)
		_text(SOFIA, Vector2(X0 + 232, y + h / 2.0 + 1), list[n][1], 24, ink, 1, X1 - X0 - 232)

# ---------- пауза ----------
## Полоса афиши поверх боя: сам бой остаётся виден справа.
func _pause() -> void:
	draw_rect(Rect2(page.strip, 0, size.x - page.strip, size.y), Color(INK, 0.45))
	draw_rect(Rect2(page.strip, 0, 5, size.y), INK)
	var x := 64.0
	var w := page.strip - x - 24.0
	var passed: bool = mode == 0 and practice != null and practice.done()
	_big("ПАУЗА" if not passed else "ГОТОВО!", x, 84.0, w, 104.0, pal.big)
	var items := [["Продолжить", "resume"], ["Настройки", "settings"]]
	var note := ""
	match mode:
		0 when practice != null:
			if passed:
				items = [["Следующий урок", "next_school"], ["Ещё раз", "retry_practice"]]
				note = "«%s» отработано" % practice.lesson.name
			else: items.append(["Начать заново", "retry_practice"])
			items.append(["К урокам", "to_school"])
		0: items.append_array([["Начать заново", "retry_practice"], ["В меню", "quit"]])
		1:
			items.append(["Завершить бой", "quit"])
			if hud.sim != null: note = "Засчитается %d-е место" % maxi(2, hud.sim.players.filter(func(q): return q.alive).size())
		3: items.append(["В мастерскую", "quit"])
		4:
			items.append(["Сдаться", "quit"])
			note = "Дуэль будет проиграна"
			if link != null:
				items[-1][0] = "Выйти из дуэли"
				note = "Бой кончится у обоих"
		_: items.append(["В меню", "quit"])
	var lit: String = items[0][1] if not items.any(func(it: Array) -> bool: return _focus() == it[1]) else _focus()
	for n in items.size():
		var r := Rect2(0, 208.0 + n * 78.0, page.strip, 78)
		areas.append([r, items[n][1]])
		var on: bool = items[n][1] == lit
		if on: draw_rect(r, BONE)
		elif n > 0 and items[n - 1][1] != lit: draw_rect(Rect2(x, r.position.y, w, 1), Color(ink, 0.25))
		_text(DELA, Vector2(x, r.get_center().y), items[n][0], 29, INK if on else ink, 1, w)
	if note != "": _text(SOFIA, Vector2(x, 208.0 + items.size() * 78.0 + 28.0), note, 23, ink, 1, w)

# ---------- итог ----------
func _again() -> String: return {1: "fight", 2: "play_edge" if edge else "play_free", 3: "play_lab", 4: "duel", 5: "descent"}.get(mode, "drill")

func _result() -> void:
	var good := head.begins_with("Победа")
	_lay((_paper_of(ladder.duels.arena) if mode == 4 else _own_paper()) if good else WeightPoster.NIGHT)
	var chest := false
	if mode == 1 and not won.is_empty():
		_result_ladder()
		chest = won.get("chest", false)
	elif mode == 5 and not delve.is_empty(): _result_delve()
	elif mode == 4 and not duel_won.is_empty():
		_result_duel()
		chest = duel_won.get("chest", false)
	else: _result_plain()
	var items := []
	if replay_ready: items.append(["ПОВТОР", "replay"])
	if mode == 1: items.append_array([["БОЕЦ", "looks"], ["МАГАЗИН", "shop", ladder.chests]])
	if mode == 1 or mode == 4: items.append(["ЛИГИ", "league"])
	if mode == 5: items.append(["КАМПАНИЯ", "campaign"])
	_nav(items, "", ["МАСТЕРСКАЯ", "lab"] if mode == 3 else ["В МЕНЮ", "home"])
	_buttons(["ЕЩЁ РАЗ" if mode == 5 else "ЕЩЁ БОЙ" if mode != 4 else "БОЙ ЗА ЩИТ" if ladder.duels.keeper() else "ЕЩЁ ДУЭЛЬ", _again()], ["СУНДУК", "chest", true] if chest and ladder.chests > 0 else [])

func _tip(y: float) -> void:
	for line in lines:
		if line.begins_with("Совет:"):
			_text(SOFIA, Vector2(X0, y), line, 21, ink, 1, X1 - X0)
			return

func _deeds() -> String:
	if match_stats.is_empty(): return ""
	return "Попаданий %d из %d, выбито %d, перехватов %d" % [int(match_stats.get("hits", 0)), int(match_stats.get("throws", 0)), int(match_stats.get("kills", 0)), int(match_stats.get("catches", 0))]

func _result_ladder() -> void:
	var now := 3.8 if calm else t
	var delta := int(won.to) - int(won.from)
	var y: float = _big_lines([head.trim_suffix("!").to_upper()], 86.0, 104.0, pal.big)[0]
	_text(SOFIA, Vector2(X0, y + 27), _deeds(), 22, ink, 1, X1 - X0)
	y += 62.0
	var w := (X1 - X0) * 0.52
	for i in won.rows.size():                         # строки очков ложатся по одной
		if now < 0.25 + i * 0.20: continue
		var v: int = won.rows[i][1]
		var yy: float = y + i * 33.0
		_text(SOFIA, Vector2(X0, yy), won.rows[i][0], 24, ink, 1, w - 70)
		_text(SOFIA, Vector2(X0 + w, yy), "%+d" % v if v != 0 else "0", 24, ink, 2)
		draw_rect(Rect2(X0, yy + 16, w, 1.4), _soft(0.5))
	var from: float = 0.4 + won.rows.size() * 0.20
	var part_ := smoothstep(0, 1, clampf((now - from) / 0.9, 0, 1))
	if now >= from:
		_text(DELA, Vector2(X1, y + 40), "%+d" % delta if delta != 0 else "0", 98, pal.big, 2, X1 - X0 - w - 30)
		_text(SOFIA, Vector2(X1, y + 104), _count(absi(delta), "очко", "очка", "очков").get_slice(" ", 1) + " лиги", 22, ink, 2)
	var pts := lerpf(won.from, won.to, part_)
	var rank: int = won.rank_from
	while rank < won.rank_to and pts >= WeightLadder.RANKS[rank + 1][0]: rank += 1
	if rank == won.rank_to and rank > won.rank_from and rang != rank:
		rang = rank
		up_at = t
		bell.call("ui_rank")
		page.print_()
	var up := rang > 0
	var note := ""
	if up: note = "%s! Дали: %s" % [WeightLadder.title(rang), WeightLadder.gift(rang)]
	elif won.get("laps", 0) > 0 and part_ >= 1.0: note = "«Легенда»: ещё %s сверху" % _count(won.laps, "сундук", "сундука", "сундуков")
	elif int(won.to) == int(won.from) and delta == 0 and won.rows[0][1] < 0: note = "Ниже своей ступени очки не опускаются"
	var ry := BY - 82.0
	_crest(rank, Vector2(X0 + 30, ry - 30), 60, false)
	_text(DELA, Vector2(X0 + 70, ry - 26), WeightLadder.title(rank).to_upper(), 24, ink, 1, w)
	_text(SOFIA, Vector2(X1, ry - 25), _count(int(pts), "очко", "очка", "очков"), 23, ink, 2)
	_ruler(ry, pts, rank, note)
	# кто следующий
	var ny: float = (y + won.rows.size() * 33.0 - 14.0 + ry - 62.0) / 2.0
	if ry - 62.0 - ny > 30.0:
		_text(SOFIA, Vector2(X0, ny), "ДАЛЬШЕ", 19, ink, 1)
		var cell := (X1 - X0 - 90.0) / 3.0
		for n in 3:
			var i: int = ladder.next[n]
			var x := X0 + 90.0 + n * cell
			var z := minf(74.0, (ry - 64.0 - ny) * 2.0)
			_face(WeightLadder.RIVALS[i].hero, Vector2(x + z / 2, ny), z * 1.08)
			_text(SOFIA, Vector2(x + z + 8, ny), WeightLadder.RIVALS[i].name, 22, ink, 1, cell - z - 14)

func _result_duel() -> void:
	var d := ladder.duels
	var now := 3.8 if calm else t
	var was: Dictionary = duel_won.was
	var y: float = _big_lines(["%s %d:%d" % [head.to_upper(), int(match_stats.get("round_wins", 0)), int(match_stats.get("round_losses", 0))]], 86.0, 96.0, pal.big)[0]
	_text(SOFIA, Vector2(X0, y + 28), "Попаданий %d из %d, перехватов %d, уклонений %d" % [int(match_stats.get("hits", 0)), int(match_stats.get("throws", 0)), int(match_stats.get("catches", 0)), int(match_stats.get("dodges", 0))], 22, ink, 1, X1 - X0)
	var fresh: bool = duel_won.fresh
	var done := now > 0.8
	if fresh and done and rang < 0:
		rang = 1
		bell.call("ui_rank")
		page.print_()
	y += 74.0
	var say := ""
	if fresh: say = WeightDuels.SHIELDS[was.shield] + " твой"
	elif was.taken >= WeightDuels.SHIELDS.size(): say = "Щит отстоял" if duel_won.won else "Серия прервана"
	elif was.keeper: say = "Хозяин устоял"
	else:
		var gain: int = duel_won.links - was.links
		say = "+" + _count(gain, "звено", "звена", "звеньев") if gain > 0 else "Звено снято" if gain < 0 else "Без потерь"
	var side := 128.0
	_shield(was.shield, Vector2(X1 - side / 2.0, y + 34), side * (1.0 + (0.25 * clampf(1.0 - (now - 0.8) / 0.5, 0, 1) if fresh and done else 0.0)), fresh and done or was.taken > was.shield, true)
	_text(DELA, Vector2(X0, y), say.to_upper(), 36, ink, 1, X1 - X0 - side - 24)
	if d.champion(): _text(SOFIA, Vector2(X0, y + 48), _duel_line(d), 26, ink, 1, X1 - X0 - side - 24)
	else:
		var links: int = duel_won.links if done or fresh else was.links
		_links(Vector2(X0, y + 58), links, 92.0, was.links if duel_won.links > was.links else -1, clampf(1.0 - (now - 0.8) / 0.6, 0, 1))
		_text(SOFIA, Vector2(X0, y + 104), "Дальше " + WeightDuels.FOR[d.shield()] if fresh else _duel_line(d), 23, ink, 1, X1 - X0 - side - 24)
	y += 138.0
	_rule(y, 2.0)
	var z := minf(BY - y - 16.0, 176.0)
	_face(WeightLadder.RIVALS[d.rival].hero, Vector2(X1 - z / 2.0, y + (BY - y) / 2.0 + 1), z * 1.06)
	_text(SOFIA, Vector2(X0, y + 28), "СЛЕДУЮЩИЙ СОПЕРНИК", 19, ink, 1)
	_text(DELA, Vector2(X0, y + 72), WeightLadder.RIVALS[d.rival].name.to_upper(), 48, pal.big, 1, X1 - X0 - z - 20)
	_text(SOFIA, Vector2(X0, y + 116), WeightLadder.RIVALS[d.rival].say, 23, ink, 1, X1 - X0 - z - 20)

func _result_plain() -> void:
	var y: float = _big_lines([head.trim_suffix("!").to_upper()], 86.0, 104.0, pal.big)[0]
	_text(SOFIA, Vector2(X0, y + 28), "Мастерская" if mode == 3 else "Очки лиги не меняются", 22, ink, 1, X1 - X0)
	var m := match_stats
	var rows := [["%d из %d" % [int(m.get("hits", 0)), int(m.get("throws", 0))], "бросков попали"], [str(int(m.get("kills", 0))), "выбито"], ["%d из %d" % [int(m.get("catches", 0)), int(m.get("tries", 0))], "перехваты"], [str(int(m.get("dodges", 0))), "ушёл рывком"]]
	if edge: rows.append_array([[str(int(m.get("saves", 0))), "спасся у края"], [str(int(m.get("fell", 0))), "падения"]])
	elif not m.is_empty(): rows.append_array([[str(int(m.get("precise", 0))), "точные перехваты"], [str(int(m.get("crates", 0))), "разбито ящиков"]])
	if m.is_empty(): rows.clear()
	var y0 := y + 66.0
	var h := minf((BY - 52.0 - y0) / 3.0, 112.0)
	var w := (X1 - X0) / 2.0
	for n in rows.size():
		var at := Vector2(X0 + (n % 2) * w, y0 + (n / 2) * h)
		_rule(at.y, 2.0, at.x, at.x + w - (18.0 if n % 2 == 0 else 0.0))
		_text(DELA, at + Vector2(0, h * 0.40), rows[n][0], 38, ink, 1, w - 20)
		_text(SOFIA, at + Vector2(0, h * 0.78), rows[n][1], 22, ink, 1, w - 20)
	if mode == 3 and hud.meter != "": _text(SOFIA, Vector2(X0, BY - 26), hud.meter, 20, ink, 1, X1 - X0)
	else: _tip(BY - 26)

# ---------- туториал ----------
var school: WeightSchool              # живой показ; есть, только пока открыта вкладка
var topic := 0
var practice: WeightPractice          # что пробуют сейчас: от этого зависит, что предложить на паузе

func _drop_school() -> void:
	if school == null: return
	school.glass.queue_free()
	school.queue_free()
	school = null

## Слева приёмы главы, справа окно с настоящим боем: кнопки загораются, когда их жмут, подпись говорит, что происходит.
func _school() -> void:
	var all := WeightLessons.all()
	var on: Dictionary = all[topic]
	if school == null:
		school = WeightSchool.new()
		school.arena = ladder.arena
		school.wear = {"hero": ladder.hero, "ball": ladder.ball}
		add_child(school)
		add_child(school.glass)
		school.turned_page.connect(queue_redraw)
		school.show_(on)
	page.hero = false
	_sections("play")
	_back_link()
	var tabs := []
	for n in WeightSchool.CHAPTERS.size(): tabs.append([WeightSchool.CHAPTERS[n], "chapter_%d" % n])
	_tabs(tabs, "chapter_%d" % on.part)
	# список приёмов главы, отработанные с галочкой
	var from := 66.0
	var to := X0 - 30.0
	var passed := all.filter(func(l: Dictionary) -> bool: return ladder.taught.has(l.id)).size()
	_text(SOFIA, Vector2(from + 18, 114), "Отработано %d из %d" % [passed, all.size()], 20, _soft(0.75), 1)
	var many := all.filter(func(l: Dictionary) -> bool: return l.part == on.part).size()
	var cols := 2 if many > 12 else 1               # способностей много: в два столбца
	var step_ := minf(54.0, (size.y - 130.0 - 16.0) / ceili(many / float(cols)))
	var y := 130.0
	var nth := 0
	for n in all.size():
		if all[n].part != on.part: continue
		var action := "topic_%d" % n
		var w := (to - from) / cols
		var r := Rect2(from + w * (nth % cols), y, w - 4.0 * (cols - 1), step_ - 4.0)
		areas.append([r, action])
		var k := _hover_amount(action)
		var c := INK if n == topic else ink
		if n == topic: draw_rect(r, BONE)
		elif k > 0.0: draw_rect(Rect2(r.position.x + 18, r.end.y - 7, (r.size.x - 36) * k, 3), ink)
		var learnt: bool = ladder.taught.has(all[n].id)
		var pad := 18.0 if cols == 1 else 9.0
		_text(DELA if cols == 1 else BLACK, Vector2(r.position.x + pad, r.get_center().y), all[n].name, 22 if cols == 1 else 19, c, 1, r.size.x - pad * 2.0 - ((38.0 if cols == 1 else 18.0) if learnt else 0.0))
		if learnt: page.sign_(self, WeightPoster.TICK, Vector2(r.end.x - (26.0 if cols == 1 else 13.0), r.get_center().y), 30.0 if cols == 1 else 20.0, c)
		nth += 1
		if nth % cols == 0: y += step_
	# окно, под ним подпись и плашка «Попробовать» до края листа
	var wide := X1 - X0
	var win := Rect2(X0, 130, size.x - X0, roundf(minf(wide * WeightSchool.HALF.y / WeightSchool.HALF.x, (size.y - 130.0) * 0.555)))
	var bar := 58.0
	var cut := X1 - 262.0
	draw_rect(Rect2(win.position - Vector2(4, 4), win.size + Vector2(8, bar + 4)), INK)
	school.fit(win, get_viewport_transform().get_scale().x)
	_text(BLACK, Vector2(X0 + 14, win.end.y + bar / 2.0 + 1), school.caption(), 29, BONE, 1, cut - X0 - 30)
	var try_ := "try_" + str(on.id)
	var plate := Rect2(cut, win.end.y + 4, size.x - cut, bar - 4)
	var hot: Color = pal.plate if pal.plate != INK else RED
	areas.append([plate, try_])
	draw_rect(plate, hot.darkened(0.22) if down == try_ else hot.lightened(0.10 * _hover_amount(try_)))
	_text(DELA, Vector2(cut + 22 + 8.0 * _hover_amount(try_), plate.get_center().y), "ПОПРОБОВАТЬ", 27, BONE, 1, X1 - cut - 22)
	# словами и числами
	y = win.end.y + bar + 26.0
	draw_multiline_string(SOFIA, Vector2(X0, y), on.say, HORIZONTAL_ALIGNMENT_LEFT, wide, 22, 3, ink)
	y += 63.0
	var h: float = minf(46.0, (size.y - 14.0 - y) / on.facts.size())
	for f: Array in on.facts:
		_rule(y, 1.6)
		_text(BLACK, Vector2(X0, y + h / 2.0 + 1), f[0], 21, ink, 1, wide * 0.31)
		_text(SOFIA, Vector2(X0 + wide * 0.33, y + h / 2.0 + 1), f[1], 21, ink, 1, wide * 0.67)
		y += h

func _exit() -> void:
	var y: float = _big_lines(["ВЫЙТИ", "ИЗ ИГРЫ?"], 88.0, 128.0, pal.big)[0]
	_note(y, "Очки, гири и сундуки записаны.", 26)
	_buttons(["ОСТАТЬСЯ", "back"], ["ВЫЙТИ", "exit_confirm"])

## Мастерская: всё открыто, очки и рекорды игрока не меняются.
func _lab() -> void:
	_lay(_paper_of(lab.arena))
	_nav([["МЕНЮ ЛИГИ", "home"], ["БОЕЦ", "looks"]], "", ["ВЫЙТИ", "lab_out"])
	_text(DELA, Vector2(X0, 104), "МАСТЕРСКАЯ", 44, pal.big, 1)
	_text(SOFIA, Vector2(X0, 138), "Здесь открыто всё. Первая строка открывает всех бойцов и способности и в обычной игре", 22, ink, 1, X1 - X0)
	var rows := [["Лига", WeightLadder.LEAGUES[lab.league], "league"], ["Арена", WeightLadder.ARENAS[lab.arena], "arena"], ["Боец на старте", BUILD[lab.forge], "forge"],
		["Бой", ["8 бойцов", "Выбей с арены", "4 бойца и стены"][lab.ring], "ring"], ["Бессмертие", "Включено" if lab.god else "Выключено", "god"], ["Счётчик кадров", "Включён" if lab.meter else "Выключен", "meter"]]
	if WeightView.PC: rows.append_array([["Способность на F", "Нет" if lab.trick == 0 else Trick.NAMES[lab.trick - 1], "trick"], ["Способность на Q", "Нет" if lab.spare == 0 else Trick.NAMES[lab.spare - 1], "spare"], ["Перерыв у них", ["Без перерыва", "Как в бою"][lab.rest], "rest"], ["Способности врагов", ["Нет", "Как в этой лиге", "У всех"][lab.foes], "foes"]])
	rows.push_front(["Обычный профиль", "Всё открыто" if lab.full else "Что заработано", "full"])
	var h := minf((BY - 152.0) / rows.size(), 76.0)
	for i in rows.size(): _stepper(150.0 + i * h, rows[i][0], rows[i][1], "lab_" + rows[i][2], h, 25)
	_buttons(["В БОЙ", "play_lab"])
