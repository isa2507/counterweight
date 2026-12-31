class_name WeightMenu
extends Control
## Меню: афиша боя. Бумагу и бойца печатает WeightPoster позади, здесь слова, выбор и переходы.
## Устройство одно на всех экранах: слева боец, справа колонка набора, сверху разделы, снизу плашка до края листа.

signal go(what: String)
signal preferences_changed(key: String)

const INK := WeightPoster.INK
const BONE := WeightPoster.BONE
const RED := WeightPoster.RED
const STRIP := 520.0             # ширина полосы на паузе
const NIGHTLY := [WeightPoster.NIGHT, WeightPoster.KRAFT]      # бумага «Выбей с арены» и разминки
const OPENS := 0.62              # столько трясётся сундук
const SPIN := 3.4                # столько бежит лотерея по двенадцати способностям
# не preload: в браузере игра идёт прямо из исходных файлов, шрифты там грузит Assets
static var DELA := Assets.typeface("res://assets/weight/menu/Dela.ttf")              # большие слова
static var SOFIA := Assets.typeface("res://assets/weight/menu/SofiaBold.ttf")        # строки
static var BLACK := Assets.typeface("res://assets/weight/menu/SofiaBlack.ttf")       # вкладки и выбор
const VERSION := "30"            # и в project.godot, config/version: приложение сравнивает его с выложенной версией
const POWER := ["Обычные", "Сильные", "Чемпионские"]
static var TOUR := ["По очереди"] + WeightLadder.ARENAS
enum { ALL, DUEL, EDGE, FREE, DRILL }                # что выбрано на главном экране
const MODES := ["Рейтинговый бой", "Дуэль", "Выбей с арены", "Свободный бой", "Разминка"]
const LESSONS := [["Основы", "drill"], ["Точный перехват", "precision_drill"], ["Бой у края", "drill_edge"]]
const PLAN := [["Лёгкий удар", "Разбей ящики", "Сильный удар", "Смертельный удар", "К своему ядру", "Попади в соперника", "Блок", "Рывок", "Перехват"], ["Поймай чужое ядро"],
	["Бросок", "Попадание", "Сильный удар", "Рывок", "Отбив", "Вернись из-за края", "Выбей с арены", "Перехват"]]      # чему учит каждый урок, как в main.gd
const LEAVES := ["fight", "duel", "play_edge", "play_free", "play_lab", "drill", "precision_drill", "drill_edge"]      # с этих кнопок боец уезжает вниз, в бой

var ladder: WeightLadder
var hud: WeightHud
var page := WeightPoster.new()
var replay_ready := false
var match_stats: Dictionary = {} # точные числа из симуляции, без догадок
# Старые ключи «вкл/выкл» читаются и дальше: сохранения прежних версий не ломаются.
const OPTIONS := ["sfx_on","music_on","assist","calm","tips"]
const VOLUME_LEVELS := [25,50,75,100]
const FPS_LEVELS := [60,120,0] # 0 means no application-imposed cap
const EXTRA_PREFS := ["sfx_level","music_level","fps_limit","camera_close","fullscreen","pick","power","master"]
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
var pick: int = ALL                   # какой бой напечатан на главном листе
var power := 1                        # сила ботов в боях без очков
var settings_tab := "audio"
var settings_return := "home"
var league_return := "home"
var chest_return := "looks"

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
var screen := ""                      # "", home, modes, looks, chest, league, settings, pause, result, exit, lab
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
var part := 0                         # что открыто у бойца: персонаж, ядро, способность, сундуки
var trial := -1                       # что выбрано в магазине или нажато, хотя ещё закрыто
var page_ := 0                        # лиги: восьмёрка, дуэли, соперники
var rang := -1                        # уже прозвучал новый ранг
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
var lab := {"league": 0, "arena": 0, "forge": 0, "god": 0, "meter": 0, "ring": 0, "trick": 1, "rest": 0, "foes": 1, "full": 0}      # что выставлено в мастерской; ring: 0 восемь бойцов, 1 «Выбей с арены», 2 прежний бой на четверых
const LAB := {"league": 5, "arena": 5, "forge": 5, "god": 2, "meter": 2, "ring": 3, "trick": 12, "rest": 2, "foes": 3, "full": 2}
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
		if focus != "" and t > 0.25 and bell.is_valid(): bell.call("press", -27.0, 1.5)
	var result_motion := screen=="result" and t<3.9
	if (result_motion or animating or page.slip>0.0 or t<0.30) and t-last_paint>=1.0/60.0-0.0005:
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
		"league": wanted="page_%d" % page_
		"shop": wanted="buy"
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
			bell.call("yank", -9.0, 0.8)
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
	elif what.begins_with("wear_"):
		if ladder.call("has_" + PART[part], n):
			ladder.set(PART[part], n)
			ladder.save()
			trial = -1
			page.print_()
		elif part == 2: trial = n
		else:                                        # закрытое продаётся: ведём прямо к нему
			_came()
			open("shop")
			trial = n
	elif what.begins_with("card_"): trial = clampi(n, 0, Heroes.WHO.size() - 1)
	elif what == "buy":
		if ladder.buy(_shown()):
			bell.call("smash", -7.0, 1.1)
			bell.call("win", -9.0, 1.1)
			page.print_()
	elif what == "shop_none": bell.call("wood", -9.0, 0.7)
	elif what == "put_on":
		ladder.hero = _shown()
		ladder.ball = _shown()
		ladder.save()
		page.print_()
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
	elif what.begins_with("calm_"): _set_pref("calm", n == 1)
	elif what.begins_with("tips_"): _set_pref("tips", n == 1)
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
		open("looks")
		part = 3
	elif what == "modes": open("modes")
	elif what == "school": open("school")
	elif what == "back":
		if screen == "chest" and chest_return == "looks": open("looks")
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
			league_return = "home"
			open("home")
	else: go.emit(what)
	queue_redraw()

## Из итога боя к бойцу, в магазин и в лиги ходят и обратно возвращаются в итог.
func _came() -> void:
	if screen in ["result", "lab"]: league_return = screen
	elif not screen in ["looks", "league", "chest", "shop"]: league_return = "home"

## Сундук отдаёт вещь сразу и записывает её; то, что видно дальше, только показ.
func _open_chest(all := false) -> void:
	if ladder.chests <= 0: return
	if screen != "chest": chest_return = "looks" if screen == "looks" else "result"
	if screen == "result": league_return = "result"
	haul = []
	if all:
		haul = ladder.open_all()
		loot = "all"
	else: loot = ladder.open_chest()
	loot_t = 0.0
	open("chest")
	if calm: _burst()
	else: bell.call("wood", -6.0, 0.8)

func _burst() -> void:
	bell.call("smash", -5.0, 0.9)
	bell.call("win", -9.0, 1.0)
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
	draw_rect(Rect2(a, y, (X1 if x1 < 0.0 else x1) - a, h), ink if col == Color.TRANSPARENT else col)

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
	BY = size.y - 121.0 * tall
	var z := (size.y if size.y < 850.0 else 850.0) / 1441.0
	page.place = Vector3((X0 - 460.0 * tall) * 0.62 - 3.0, size.y - 1430.0 * z - 2.0, z)

func _lay(paper: int) -> void:
	page.paper = paper
	pal = page.pal()
	ink = pal.ink

## Строка сверху: разделы и справа выход отсюда. Толстая черта стоит под открытым.
func _nav(items: Array, current: String, way: Array) -> void:
	_rule(64.0)
	var z := 18
	var gap := 31.0
	var room := X1 - X0 - (_wide(DELA, way[0], z) + 40.0 if not way.is_empty() else 0.0)
	for pair: Array in [[18, 31.0], [15, 22.0], [14, 17.0], [13, 13.0], [12, 9.0]]:      # сколько влезет: с мастерской строка длиннее всего
		z = pair[0]
		gap = pair[1]
		var sum := 0.0
		for it: Array in items: sum += _wide(DELA, it[0], z) + gap + (8.0 if it.size() > 2 and it[2] > 0 else 0.0)
		if sum <= room: break
	var x := X0
	for it: Array in items: x = _word(it, x, z, gap, current)
	if not way.is_empty(): _word(way, X1 - _wide(DELA, way[0], z), z, gap, current)

func _word(it: Array, x: float, z: int, gap: float, current: String) -> float:
	var w := _wide(DELA, it[0], z)
	areas.append([Rect2(x - gap * 0.45, 12, w + gap * 0.9, 54), it[1]])
	var k := 1.0 if it[1] == current else _hover_amount(it[1]) * 0.6
	_text(DELA, Vector2(x, 45), it[0], z, ink, 1)
	if k > 0.0: draw_rect(Rect2(x, 67.0 - 9.0 * k, w, 9.0 * k), ink)
	if it.size() > 2 and it[2] > 0:                  # сколько там неоткрытых сундуков
		var c := Vector2(x + w + 9.0, 29.0)
		draw_circle(c, 9.5, RED if pal.plate != INK else INK, true, -1.0, true)
		_text(SOFIA, c, str(it[2]), 16, BONE, 0)
		x += 8.0
	return x + w + gap

const SECTIONS := [["РЕЖИМЫ", "modes"], ["ТУТОРИАЛ", "school"], ["БОЕЦ", "looks"], ["МАГАЗИН", "shop"], ["ЛИГИ", "league"], ["НАСТРОЙКИ", "settings"]]
func _sections(current := "") -> void:
	var items := []
	for it: Array in SECTIONS:
		if league_return == "result" and current != "" and not it[1] in ["looks", "league", "shop"]: continue
		if it[1] == "school" and not WeightView.PC: continue
		items.append(it + ([ladder.chests] if it[1] == "looks" else []))
	if master and current == "": items.append(["МАСТЕРСКАЯ", "lab"])
	_nav(items, current, ["НАЗАД", "back"] if current != "" else ["ВЫХОД", "exit_game"] if _own_window() else [])

## Плашки внизу до самого края листа: первая главная, вторая, если есть, чёрная.
func _buttons(first: Array, second := []) -> void:
	var w := size.x - X0
	var cut := X0 + (w if second.is_empty() else roundf(w * 0.60))
	_button(Rect2(X0, BY, cut - X0, size.y - BY), first, pal.plate)
	if not second.is_empty(): _button(Rect2(cut, BY, size.x - cut, size.y - BY), second, INK if pal.plate != INK else RED)

func _button(r: Rect2, it: Array, fill: Color) -> void:
	areas.append([r, it[1]])
	var k := _hover_amount(it[1])
	if page.paper == WeightPoster.NIGHT and fill == INK: fill = Color("3b353a")
	var c := fill.lightened(0.10 * k)
	if it[1] == "shop_none": c = fill.lerp(pal.paper, 0.45)
	elif down == it[1]: c = fill.darkened(0.22)
	draw_rect(Rect2(r.position + page.off(2) * float(page.slip > 0.0) - Vector2(0, 5.0 * k), r.size + Vector2(20, 25)), c)
	var pad := 28.0
	if it.size() > 2:                                # сундук на плашке
		page.chest(self, 0, Rect2(r.position + Vector2(20, 12), Vector2(116, r.size.y - 24)))
		pad = 152.0
	var tail := _tail(it[0])
	var z := int(minf(r.size.y * (0.86 if tail else 1.0), 100.0 * (r.size.x - pad - 34.0) / _wide(DELA, it[0], 100)))
	_text(DELA, Vector2(r.position.x + pad + 10.0 * k, r.get_center().y + z * (0.0 if tail else 0.05)), it[0], z, BONE, 1)

## Выбор по кругу крупным набором: стрелки по бокам, сама строка тоже листает вперёд.
func _stepper(y: float, label: String, value: String, key: String, h := 62.0, z := 30) -> void:
	_rule(y, 2.0)
	var from := X0 + (X1 - X0) * 0.34
	_text(SOFIA, Vector2(X0, y + h / 2.0 + 1), label, 25, ink, 1, from - X0 - 10)
	var back := Rect2(from, y + 3, 52, h - 4)
	var fore := Rect2(from + 52, y + 3, X1 - from - 52, h - 4)
	areas.append([back, key + "_2"])
	areas.append([fore, key + "_1"])
	page.sign_(self, WeightPoster.ARROW, back.get_center() - Vector2(6.0 + 4.0 * _hover_amount(key + "_2"), 0), 34, ink, true)
	page.sign_(self, WeightPoster.ARROW, Vector2(fore.end.x - 14.0 + 4.0 * _hover_amount(key + "_1"), fore.get_center().y), 34, ink)
	_text(DELA, Vector2(fore.position.x + 6, fore.get_center().y), value, z, ink, 1, fore.size.x - 50)

## Лестница как мерная линейка: десять рангов, стрелка там, где ты сейчас.
func _ruler(y: float, pts: float, rank: int, note := "") -> void:
	var lo: int = WeightLadder.RANKS[rank][1]
	var hi: int = WeightLadder.RANKS[rank + 1][1] if rank + 1 < WeightLadder.RANKS.size() else -1
	var w := X1 - X0
	var at := X0 + w * (rank + (clampf((pts - lo) / float(hi - lo), 0.0, 1.0) if hi > 0 else 1.0)) / 10.0
	_text(DELA, Vector2(X0, y - 22), WeightLadder.RANKS[rank][0].to_upper(), 24, ink, 1, w * 0.36)
	_text(SOFIA, Vector2(X1, y - 21), _count(int(pts), "очко", "очка", "очков"), 23, ink, 2)
	for n in 5: page.sign_(self, WeightPoster.CUP if n <= rank / 2 else WeightPoster.CUP_LINE, Vector2(X0 + w * 0.43 + n * 58.0, y - 27), 46, ink)
	for k in 101:
		var h := 20.0 if k % 10 == 0 else 12.0 if k % 5 == 0 else 7.0
		var b := 3.2 if k % 10 == 0 else 1.4
		draw_rect(Rect2(clampf(X0 + w * k / 100.0 - b / 2.0, X0, X1 - b), y, b, h), ink)
	_rule(y - 1.0)
	draw_rect(Rect2(X0, y - 5.0, at - X0, 6.6), pal.mark)
	page.sign_(self, WeightPoster.HAND, Vector2(at, y + 15), 34, pal.mark)
	var left := 0.0
	if note != "": left = _text(SOFIA, Vector2(X0, y + 42), note, 21, ink, 1, w)
	elif hi > 0:
		left = _text(SOFIA, Vector2(X0, y + 42), "ещё %d до ранга %s" % [hi - int(pts), WeightLadder.RANKS[rank + 1][0]], 21, ink, 1)
		var gift := WeightLadder.gift(rank + 1)
		if gift != "" and not (screen == "home" and ladder.fights == 0): _text(SOFIA, Vector2(X1, y + 42), "там " + gift, 21, ink, 2, w - left - 30.0)
	else: _text(SOFIA, Vector2(X0, y + 42), "Высший ранг", 21, ink, 1)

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
	page.flood = Rect2()
	page.show_behind_parent = true
	_lay(_own_paper())
	match screen:
		"home": _home()
		"modes": _modes()
		"looks": _looks()
		"shop": _shop()
		"chest": _chest()
		"lot": _lot()
		"league": _league()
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
	var r := Rect2(0, 0, X0 - 30.0, 46)
	areas.append([r, "renew"])
	draw_rect(r, INK if ink == INK else Color("3b353a"))
	var w := _text(BLACK, Vector2(20, 24), "ОБНОВИТЬ ДО № %d" % newer, 23, BONE, 1)
	if newer_why != "": _text(SOFIA, Vector2(20 + w + 16, 24), newer_why, 21, Color(BONE, 0.75), 1, r.size.x - w - 50)
	draw_rect(Rect2(20, 39, w * _hover_amount("renew"), 3), RED)

## Плашка заливает лист: уходим в бой.
func _pour() -> void:
	var k := clampf(ceilf(leave_t * 24.0) / 24.0 / 0.27, 0.0, 1.0)
	var from := Rect2(X0, BY, size.x - X0, size.y - BY)
	page.flood = Rect2(from.position.lerp(Vector2.ZERO, k), from.size.lerp(size, k))
	page.flood_ink = pal.plate if k < 1.0 else INK

# ---------- главный экран ----------
func _home() -> void:
	match pick:
		ALL: _home_all()
		DUEL: _home_duel()
		EDGE, FREE, DRILL: _home_plain()
	_sections()
	_buttons(["В БОЙ" if pick != DRILL else "НАЧАТЬ", _fight()])

func _home_all() -> void:
	var league := WeightLadder.league(ladder.rank)
	var words_: PackedStringArray = WeightLadder.ARENAS[ladder.arena].to_upper().split(" ")
	var ry := BY - 64.0
	var tall := size.y - 720.0
	var big := _big_lines(Array(words_), 88.0, 118.0 + tall * 0.12 if words_.size() > 1 else 190.0, pal.big)
	var y: float = big[0]
	if X1 - X0 - big[1] > 200.0:
		_text(SOFIA, Vector2(X1, big[2] - 40), WeightLadder.LEAGUES[league].to_upper(), 23, ink, 2)
		_text(SOFIA, Vector2(X1, big[2] - 13), "8 бойцов, один бой", 21, ink, 2)
	else:
		_text(SOFIA, Vector2(X0, y + 34), WeightLadder.LEAGUES[league].to_upper(), 25, ink, 1)
		_text(SOFIA, Vector2(X1, y + 34), "8 бойцов, один бой", 25, ink, 2)
		y += 42.0
	# кто выйдет: трое с именами и четверо подмастерьев
	var who := ladder.next.slice(0, 3) + [-1, -1, -1, -1]
	var cast := WeightLadder.cast(ladder.hero, who)
	var room := ry - 46.0 - y
	var z := clampf(room - 66.0, 84.0, 158.0)
	var top := y + (room - z - 58.0) / 2.0 + 8.0
	_text(SOFIA, Vector2(X0, top), "СЕГОДНЯ ПРОТИВ ТЕБЯ", 19, ink, 1)
	var cell := (X1 - X0) / 7.0
	for n in 7:
		var small := n > 2
		var zz := z * (0.74 if small else 1.0)
		var cx := X0 + cell * (n + 0.5)
		_face(cast[n + 1], Vector2(cx, top + 14 + z - zz / 2.0), minf(zz, cell - 4.0) * 1.06)
		var foe: bool = not small and who[n] == ladder.foe
		var name_: String = WeightLadder.HANDS[(n) % 4] if small else WeightLadder.RIVALS[who[n]].name
		if foe:
			var w := minf(_wide(SOFIA, "Реванш: " + name_, 19), cell + 14)
			draw_rect(Rect2(cx - w / 2 - 6, top + z + 18, w + 12, 25), pal.mark)
			_text(SOFIA, Vector2(cx, top + z + 30), "Реванш: " + name_, 19, INK if pal.mark == BONE else BONE, 0, cell + 14)
		else: _text(SOFIA, Vector2(cx, top + z + 30), name_, 19, ink, 0, cell - 6)
	_ruler(ry, ladder.points, ladder.rank)
	if ladder.fights == 0 and not ladder.drill:       # новичку одна строка, дальше её нет
		var w := _wide(SOFIA, "Впервые здесь? Сначала разминка", 21)
		areas.append([Rect2(X1 - w - 12, ry + 23, w + 12, 38), "drill"])
		_text(SOFIA, Vector2(X1, ry + 42), "Впервые здесь? Сначала разминка", 21, ink, 2)
		draw_rect(Rect2(X1 - w, ry + 55, w, 1.5 + 2.0 * _hover_amount("drill")), ink)

func _home_duel() -> void:
	var d := ladder.duels
	_lay(_paper_of(d.arena))
	var who: Dictionary = WeightLadder.RIVALS[d.rival]
	var big := _big_lines([who.name.to_upper()], 88.0, 128.0, pal.big)
	var y: float = big[0]
	var zone := Rect2(X0 + (X1 - X0) * 0.56, y + 16, (X1 - X0) * 0.44, BY - y - 32)
	var side := minf(zone.size.x, zone.size.y)
	draw_texture_rect(WeightView.sheet("poster/hero_" + Heroes.WHO[WeightLadder.cast(ladder.hero, [d.rival])[1]].file), Rect2(zone.get_center() - Vector2(side, side) * 0.56, Vector2(side, side) * 1.12), false)
	var w := zone.position.x - X0 - 10.0
	_text(SOFIA, Vector2(X0, y + 36), "ЛИГА ДУЭЛЕЙ", 25, ink, 1)
	_text(SOFIA, Vector2(X0, y + 66), who.say, 23, ink, 1, w)
	_text(SOFIA, Vector2(X0, y + 94), "%s, до двух побед" % WeightLadder.ARENAS[d.arena], 23, ink, 1, w)
	var low := BY - 40.0
	for n in 5: _shield(n, Vector2(X0 + 35 + n * 78.0, low - 24), 84, n < d.taken, n == d.shield())
	_text(DELA, Vector2(X0, low - 98), _duel_line(d), 21, ink, 1, w)
	if not d.champion(): _links(Vector2(X0, low - 148), d.links, 80.0)

func _home_plain() -> void:
	var y := 0.0
	var cap := 118.0
	if pick == EDGE:
		_lay(NIGHTLY[0])
		y = _big_lines(["ВЫБЕЙ", "С АРЕНЫ"], 88.0, cap, pal.big)[0]
		_note(y, "Четверо, у каждого три жизни. Броня не спасает: чем она краснее, тем дальше ты летишь. В конце рушится сам пол.")
	elif pick == FREE:
		_lay(_paper_of(tour - 1) if tour > 0 else _own_paper())
		y = _big_lines(["СВОБОДНЫЙ", "БОЙ"], 88.0, cap, pal.big)[0]
		_note(y, "Восемь бойцов, очки лиги не меняются.")
	else:
		_lay(NIGHTLY[1])
		y = _big_lines(["РАЗМИНКА"], 88.0, 128.0, pal.big)[0]
		_note(y, "Приёмы по одному: следующий откроется, когда получился прошлый. Здоровье возвращается.")
	if pick == DRILL:
		var plan: Array = PLAN[lesson]
		var step := minf(46.0, (BY - 130.0 - y - 96.0) / 3.0)
		for n in plan.size():
			var at := Vector2(X0 + (n / 3) * (X1 - X0) / 3.0, y + 118.0 + (n % 3) * step)
			_text(DELA, at, str(n + 1), 22, RED, 1)
			_text(SOFIA, at + Vector2(32, 0), plan[n], 25, ink, 1, (X1 - X0) / 3.0 - 44.0)
		_stepper(BY - 100.0, "Урок", LESSONS[lesson][0], "lesson")
		_rule(BY - 38.0, 2.0)
	else:
		_stepper(BY - 158.0, "Соперники", POWER[power], "power")
		_stepper(BY - 96.0, "Арена", TOUR[tour], "tour")
		_rule(BY - 34.0, 2.0)
	if pick == FREE and BY - 158.0 - y > 150.0: _things(y + 60.0, BY - 172.0, tour - 1 if tour > 0 else ladder.arena)

## Абзац под большим словом.
func _note(y: float, s: String, z := 23) -> void:
	draw_multiline_string(SOFIA, Vector2(X0, y + 42), s, HORIZONTAL_ALIGNMENT_LEFT, minf(X1 - X0, 620.0), z, 4, ink)
	if audit_text: text_bounds.append({"text": s, "bounds": Rect2(Vector2(X0, y + 22), SOFIA.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, minf(X1 - X0, 620.0), z)), "size": z, "preferred": z, "width": 0.0})

## Из чего сложена арена: те же оттиски, что в бою.
func _things(y0: float, y1: float, arena: int) -> void:
	var tex := WeightView.sheet("rich/kit_%d" % arena)
	var cell := (X1 - X0) / 5.0
	var z := minf(y1 - y0 - 24.0, cell * 0.92)
	for n in 5:
		var k: int = [0, 1, 3, 4, 5][n]
		var c := Vector2(X0 + cell * (n + 0.5), y0 + z / 2.0)
		draw_texture_rect_region(tex, Rect2(c - Vector2.ONE * z / 2.0, Vector2.ONE * z), Rect2((k % 3) * 320 + 1, (k / 3) * 320 + 1, 318, 318))
		_text(SOFIA, Vector2(c.x, y0 + z + 10), ["Стена", "Ящик", "Кованый ящик", "Котёл", "Ловушка"][n], 19, ink, 0, cell - 6)

# ---------- режимы ----------
const MODE_SAY := ["8 бойцов, бой за очки лиги", "Один на один, до двух побед", "Четверо на рушащемся полу", "Без очков: выбираешь арену и соперников", "Приёмы по одному"]

func _modes() -> void:
	_sections("modes")
	var h := (size.y - 67.0) / MODES.size()
	for n in MODES.size():
		var action := "mode_%d" % n
		var r := Rect2(X0, 67.0 + n * h, size.x - X0, h)
		areas.append([r, action])
		var on := n == pick
		var k := _hover_amount(action)
		var c := ink
		if on:
			draw_rect(r, INK if ink == INK else BONE)
			c = BONE if ink == INK else INK
		elif n > 0 and n - 1 != pick: _rule(r.position.y, 2.0)
		var x := X0 + (22.0 if on else 0.0) + 12.0 * k
		_text(DELA, Vector2(x, r.get_center().y - 13), MODES[n].to_upper(), 38, c, 1, (X1 - X0) * 0.72)
		_text(SOFIA, Vector2(x, r.get_center().y + 25), MODE_SAY[n], 21, c, 1, (X1 - X0) * 0.66)
		var at := Vector2(X1 - 52.0, r.get_center().y)
		match n:
			ALL:
				var foes := WeightLadder.cast(ladder.hero, ladder.next)
				for i in 3: _face(foes[3 - i], at - Vector2(i * 62.0, 0), 82.0)
			DUEL: _face(WeightLadder.cast(ladder.hero, [ladder.duels.rival])[1], at, 100.0)
			EDGE: for i in 3: page.sign_(self, WeightPoster.ARROW, at + Vector2(16.0 - i * 26.0, 0), 58 - i * 10, c)
			FREE:
				for i in 3:                              # из чего сложена арена
					var cell: int = [4, 1, 0][i]
					draw_texture_rect_region(WeightView.sheet("rich/kit_%d" % ladder.arena), Rect2(at - Vector2(i * 76.0 + 40.0, 40), Vector2(80, 80)), Rect2((cell % 3) * 320 + 1, (cell / 3) * 320 + 1, 318, 318))
			DRILL: page.sign_(self, WeightPoster.TICK, at, 66, c)

# ---------- боец ----------
const PART := ["hero", "ball", "trick"]
const PART_SAY := ["ПЕРСОНАЖ", "ЯДРО", "СПОСОБНОСТЬ", "СУНДУКИ"]

func _name(kind: int, i: int) -> String: return [Heroes.WHO[i].name, Heroes.WHO[i].ball][kind] if kind < 2 else Trick.NAMES[i]
func _size(kind: int) -> int: return Heroes.WHO.size() if kind < 2 else Trick.NAMES.size()
func _have(kind: int, i: int) -> bool: return ladder.call("has_" + PART[kind], i)

## Гиря-значок высотой h, at - левый край и середина. Возвращает, сколько заняла.
func _coin(at: Vector2, h: float, fade := 1.0) -> float:
	var q: Rect2 = WeightParts.CHEST[2]
	var w := h * q.size.x / q.size.y
	page.chest(self, 2, Rect2(at.x, at.y - h / 2.0, w, h), Color(1, 1, 1, fade))
	return w

## Сколько гирь на счету: в правом верхнем углу листа.
func _purse(y: float) -> float:
	var s := str(ladder.coins)
	var w := _wide(DELA, s, 34)
	_text(DELA, Vector2(X1, y), s, 34, ink, 2)
	_coin(Vector2(X1 - w - 46.0, y - 3.0), 44.0)
	return w + 60.0

## Вкладки: та же строка, что в настройках и лигах.
func _tabs(items: Array, current: String) -> void:
	var z := 29
	var sum := 0.0
	for it: Array in items: sum += _wide(BLACK, it[0], z) + 28.0
	if sum > X1 - X0 + 14.0: z = 25
	var x := X0
	for it: Array in items:
		var w := _wide(BLACK, it[0], z) + 28.0
		var r := Rect2(x, 78, w, 42)
		areas.append([r, it[1]])
		var on: bool = it[1] == current
		if on: draw_rect(r, ink)
		else: draw_rect(Rect2(x + 14, 116, (w - 28) * _hover_amount(it[1]), 3), ink)
		_text(BLACK, r.get_center() + Vector2(0, 1), it[0], z, (pal.paper if ink == BONE else BONE) if on else ink)
		x += w

func _looks() -> void:
	var tabs := []
	for n in PART_SAY.size(): tabs.append([PART_SAY[n] + (" %d" % ladder.chests if n == 3 and ladder.chests > 0 else ""), "part_%d" % n])
	if part == 3:
		_stash(tabs)
		return
	var count := _size(part)
	var worn: int = ladder.get(PART[part])
	var seen := trial if trial >= 0 else worn
	var y0 := 224.0
	var y1 := size.y - 56.0
	var cw := (X1 - X0) / 4.0
	var rows := ceili(count / 4.0)
	var ch := minf((y1 - y0) / rows, 250.0)
	for i in count:
		var action := "wear_%d" % i
		var r := Rect2(X0 + (i % 4) * cw, y0 + (i / 4) * ch, cw - 4, ch - 4)
		areas.append([r, action])
		if _hovered(action): seen = i
		_item(i, r, i == worn, _hover_amount(action))
	if part == 2:
		_feats(tabs, worn, seen)
		return
	page.wear[PART[part]] = seen
	var note := "Надето" if seen == worn else "Нажми, чтобы надеть" if _have(part, seen) else "%s. Нажми, и откроется магазин" % WeightSkins.coins(Heroes.price(seen))
	_tabs(tabs, "part_%d" % part)
	var purse := _purse(157)
	_text(DELA, Vector2(X0, 157), _name(part, seen).to_upper(), 42, pal.big, 1, X1 - X0 - purse)
	_text(SOFIA, Vector2(X0, 197), (Heroes.WHO[seen].say if part == 0 else "Ядро персонажа «%s», подходит любому" % Heroes.title(seen)) + ". " + note, 22, ink, 1, X1 - X0)
	_sections("looks")
	_text(SOFIA, Vector2(X0, size.y - 28), "Меняется только вид, силы никому не прибавляет. Все ядра одинаковы в ударе", 21, ink, 1, X1 - X0)

## Сундуки копятся: здесь видно, сколько их, что внутри и с каким шансом.
func _stash(tabs: Array) -> void:
	_tabs(tabs, "part_3")
	var purse := _purse(157)
	var n := ladder.chests
	_text(DELA, Vector2(X0, 157), "СУНДУКОВ НЕТ" if n == 0 else _count(n, "СУНДУК", "СУНДУКА", "СУНДУКОВ"), 42, pal.big, 1, X1 - X0 - purse)
	_text(SOFIA, Vector2(X0, 197), "Сундук дают за каждую победу. Открывай сразу или копи, они не пропадут", 22, ink, 1, X1 - X0)
	var low := BY - 16.0 if n > 0 else size.y - 30.0
	var most := mini(maxi(n, 1), 9)
	var zone := Rect2(X0, 222, (X1 - X0) * 0.56, low - 222)
	var rows: Array = [[1], [2], [2, 1], [3, 1], [3, 2], [3, 2, 1], [4, 2, 1], [4, 3, 1], [4, 3, 2]][most - 1]      # сложены горкой
	var side := minf(zone.size.x / (rows[0] + 0.1), zone.size.y / (rows.size() * 0.76 + 0.12))
	for k in range(rows.size() - 1, -1, -1):
		for i: int in rows[k]:
			var c := Vector2(zone.get_center().x + (i - (rows[k] - 1) / 2.0) * side, zone.end.y - side * (0.42 + k * 0.72))
			page.chest(self, 0, Rect2(c - Vector2(side, side) * 0.49, Vector2(side, side) * 0.98), Color(1, 1, 1, 1.0 if n > 0 else 0.35))
	var x := X0 + (X1 - X0) * 0.60
	var y := 262.0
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
	draw_multiline_string(SOFIA, Vector2(x, y + 32), "Ещё гири дают за новый ранг: %d. И за пятую победу над одним соперником: %d." % [WeightLadder.RANK_COINS, WeightLadder.TROPHY_COINS], HORIZONTAL_ALIGNMENT_LEFT, X1 - x, 20, 5, ink)
	_sections("looks")
	if n > 1: _buttons(["ОТКРЫТЬ ОДИН", "chest", true], ["ВСЕ %d" % n, "chest_all"])
	elif n == 1: _buttons(["ОТКРЫТЬ", "chest", true])

# ---------- магазин ----------
func _shown() -> int: return trial if trial >= 0 else ladder.hero

func _shop() -> void:
	var at := _shown()                               # выбор только нажатием: кнопка внизу всегда про того, кто на листе
	var y0 := 222.0
	var cw := (X1 - X0) / 4.0
	var ch := minf((BY - 12.0 - y0) / 2.0, 260.0)
	for i in Heroes.WHO.size():
		var action := "card_%d" % i
		var r := Rect2(X0 + (i % 4) * cw, y0 + (i / 4) * ch, cw - 6, ch - 6)
		areas.append([r, action])
		_card(i, r, i == at, _hover_amount(action))
	page.wear = {"hero": at, "ball": at}
	var who: Dictionary = Heroes.WHO[at]
	var purse := _purse(108)
	_text(DELA, Vector2(X0, 108), who.name.to_upper(), 44, pal.big, 1, X1 - X0 - purse)
	_text(SOFIA, Vector2(X0, 150), who.say, 23, ink, 1, X1 - X0)
	_text(SOFIA, Vector2(X0, 182), "%s. В комплекте своё ядро: %s. Силы не прибавляет, меняется только вид" % ["Персонаж" if who.of < 0 else "Скин персонажа «%s»" % Heroes.title(who.of), str(who.ball).to_lower()], 21, ink, 1, X1 - X0)
	_sections("shop")
	var cost: int = Heroes.price(at)
	var first := ["НАДЕТЬ", "put_on"]
	if not ladder.bought(at): first = ["КУПИТЬ ЗА %d" % cost, "buy"] if ladder.coins >= cost else ["НЕ ХВАТАЕТ %d" % (cost - ladder.coins), "shop_none"]
	elif ladder.hero == at: first = ["НАДЕТО", "shop_none"]
	_buttons(first, ["СУНДУКИ %d" % ladder.chests, "chests"] if ladder.chests > 0 else [])

func _card(i: int, r: Rect2, on: bool, k: float) -> void:
	var own: bool = ladder.bought(i)
	var dark := Color("2c2426") if page.paper != WeightPoster.NIGHT else Color("3b353a")
	draw_rect(r, dark)                               # тёмная карточка: бойца видно так же, как на арене
	if on: draw_rect(r.grow(2.0), pal.mark if pal.mark != INK else BONE, false, 5.0)
	var foot := 40.0
	var side := minf(r.size.x, r.size.y - foot)
	Heroes.bust(self, i, Vector2(r.get_center().x, r.position.y + (r.size.y - foot) / 2.0 + 5.0 - 4.0 * k), side * (0.50 + 0.02 * k))
	_text(BLACK, Vector2(r.position.x + 12, r.end.y - 20), Heroes.title(i).to_upper(), 23, BONE, 1, r.size.x - (60 if own else 88))
	if own: _text(SOFIA, Vector2(r.end.x - 12, r.end.y - 20), "есть", 20, Color(BONE, 0.7), 2)
	else:
		var w := _text(BLACK, Vector2(r.end.x - 12, r.end.y - 20), str(Heroes.price(i)), 25, BONE if ladder.coins >= Heroes.price(i) else Color(BONE, 0.6), 2)
		_coin(Vector2(r.end.x - 12 - w - 24, r.end.y - 22), 25)
## Способность берут в бой одну. Что она делает, написано и у той, которой ещё нет.
func _feats(tabs: Array, worn: int, seen: int) -> void:
	_tabs(tabs, "part_%d" % part)
	var wide := X1 - X0 - 150
	if seen >= 0:
		_text(DELA, Vector2(X0, 152), Trick.NAMES[seen].to_upper(), 40, pal.big, 1, wide)
		draw_multiline_string(SOFIA, Vector2(X0, 190), Trick.SAY[seen], HORIZONTAL_ALIGNMENT_LEFT, wide, 20, 2, ink)
		draw_circle(Vector2(X1 - 52, 173), 48, INK, true, -1.0, true)
		_mark(seen, Vector2(X1 - 52, 173), 46, Color.WHITE)
	else:
		_text(DELA, Vector2(X0, 152), "ПОКА БЕЗ СПОСОБНОСТИ", 40, pal.big, 1, wide)
		draw_multiline_string(SOFIA, Vector2(X0, 190), "Одна на бой, три раза с перерывом 20 секунд. Зажал F: видно, куда попадёт, отпустил: сработала. Без неё тоже побеждают: она не сильнее сильного удара", HORIZONTAL_ALIGNMENT_LEFT, wide, 20, 2, ink)
	_sections("looks")
	var got := range(Trick.NAMES.size()).filter(ladder.has_trick).size()
	_text(SOFIA, Vector2(X0, size.y - 30), "Всё открыто в мастерской" if ladder.full else "Собраны все способности" if got == Trick.NAMES.size() else "Первую даёт лотерея, остальные лежат в сундуках за победу: в одном из двенадцати. Собрано %d из %d" % [got, Trick.NAMES.size()], 21, ink, 1, X1 - X0)

func _mark(n: int, at: Vector2, half: float, col: Color) -> void:
	var tex := WeightView.sheet("poster/tricks")
	var z := tex.get_width() / 4.0
	draw_texture_rect_region(tex, Rect2(at.x - half, at.y - half, half * 2, half * 2), Rect2(n % 4 * z + 2, n / 4 * z + 2, z - 4, z - 4), col)

func _item(i: int, r: Rect2, worn: bool, k: float) -> void:
	var have := _have(part, i)
	var tag := 26.0
	var price := not have and part < 2
	var box := Rect2(r.position + Vector2(6, 4 - 5.0 * k), r.size - Vector2(12, tag * (2.0 if price else 1.2) + 6.0))
	var half := minf(box.size.x, box.size.y) / 2.0
	var fade := Color(1, 1, 1, 1.0 if have else 0.45)
	match part:
		0: Heroes.bust(self, i, box.get_center(), half * 1.08, fade)
		1: Heroes.shot(self, i, box.get_center(), half, fade)
		2:
			draw_circle(box.get_center(), half, Color(INK, 1.0 if have else 0.35), true, -1.0, true)
			_mark(i, box.get_center(), half * 0.96, Color(1, 1, 1, 1.0 if have else 0.75))
	var c := Vector2(r.get_center().x, r.end.y - tag * (1.5 if price else 0.7))
	var s := _name(part, i)
	if worn:
		var w := minf(_wide(SOFIA, s, 20) + 16.0, r.size.x)
		draw_rect(Rect2(c.x - w / 2, c.y - 12, w, 25), ink)
	_text(SOFIA, c + Vector2(0, 1), s, 20, (BONE if ink == INK else INK) if worn else ink, 0, r.size.x - 10)
	if price:
		var w := _wide(SOFIA, str(Heroes.price(i)), 20)
		_coin(c + Vector2(-w / 2.0 - 14.0, 23), 22)
		_text(SOFIA, c + Vector2(10, 25), str(Heroes.price(i)), 20, ink, 0)
	if k > 0.0 and not worn: draw_rect(Rect2(r.position.x + 8, r.end.y - 3, (r.size.x - 16) * k, 3), ink)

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
		_text(SOFIA, Vector2(X0, 45), "СУНДУК ЗА ПОБЕДУ" if many == 1 else "СРАЗУ " + _count(many, "СУНДУК", "СУНДУКА", "СУНДУКОВ"), 23, ink, 1)
		_buttons(["ОТКРЫВАЮ", "chest_skip"])
		return
	_text(SOFIA, Vector2(X0, 45), "ИЗ СУНДУКА" if many == 1 else "ИЗ " + _count(many, "СУНДУКА", "СУНДУКОВ", "СУНДУКОВ"), 23, ink, 1)
	var arts: Array = [n] if trick else haul[2] if loot == "all" else []
	var sum: int = haul[1] if loot == "all" else 0 if trick else n
	var big := _big_lines([Trick.NAMES[n].to_upper() if trick else WeightSkins.coins(sum).to_upper()], 88.0, 118.0, pal.big)
	var say: String = "Способность. " + Trick.SAY[n] if trick else "На счету %s" % WeightSkins.coins(ladder.coins)
	if not trick:
		var lack := 0
		for i in Heroes.WHO.size(): if not ladder.bought(i) and Heroes.price(i) > ladder.coins and (lack == 0 or Heroes.price(i) - ladder.coins < lack): lack = Heroes.price(i) - ladder.coins
		if range(Heroes.WHO.size()).any(func(i: int) -> bool: return not ladder.bought(i) and Heroes.price(i) <= ladder.coins): say += ". Уже хватает на нового бойца"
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
	if trick and ladder.trick != n: _buttons(["ВЗЯТЬ В БОЙ", "chest_wear"], more)
	else: _buttons(["ДАЛЬШЕ", "back"], more if ladder.chests > 0 else ["В МАГАЗИН", "shop"] if sum > 0 else [])

# ---------- лотерея первой способности ----------
## Круг из двенадцати знаков: верхний ряд слева направо, нижний обратно.
func _lot_cell() -> int:
	var to := WeightSkins.number(loot)
	var steps := 48 + (to if to < 6 else 17 - to)
	var k := clampf(lot_t / SPIN, 0.0, 1.0)
	var at := int(steps * (1.0 - pow(1.0 - k, 2.6)) + 0.02) % 12
	return at if at < 6 else 17 - at

func _lot() -> void:
	var won_ := WeightSkins.number(loot) if lot_t >= 0.0 else -1
	var done := lot_t >= SPIN
	_nav([], "", ["НАЗАД", "back"] if lot_t < 0.0 else [])
	_text(SOFIA, Vector2(X0, 45), "ТВОЯ ПЕРВАЯ СПОСОБНОСТЬ", 23, ink, 1)
	var w := X1 - X0
	var big := _big_lines([Trick.NAMES[won_].to_upper() if done else "ЛОТЕРЕЯ"], 88.0, 104.0, pal.big, w - 170.0 if done else w)
	var say: String = Trick.SAY[won_] if done else "Способность даём каждому, а какую - решит случай. Шанс у всех двенадцати одинаковый."
	var room := w - 170.0 if done else w
	draw_multiline_string(SOFIA, Vector2(X0, big[0] + 36), say, HORIZONTAL_ALIGNMENT_LEFT, room, 23, 2, ink)
	if audit_text: text_bounds.append({"text": say, "bounds": Rect2(Vector2(X0, big[0] + 16), SOFIA.get_multiline_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, room, 23, 2)), "size": 23, "preferred": 23, "width": 0.0})
	if done:                                         # выпавшая крупно, как печать на афише
		var k := 1.0 if calm else 1.0 + 0.5 * pow(maxf(0.0, 1.0 - (lot_t - SPIN) / 0.1), 2.0)
		draw_circle(Vector2(X1 - 76.0, 160.0), 74.0 * k, INK, true, -1.0, true)
		_mark(won_, Vector2(X1 - 76.0, 160.0), 71.0 * k, Color.WHITE)
	var y := 252.0
	var h := (BY - 40.0 - y) / 2.0
	var cell := w / 6.0
	for n in 12:
		var c := Vector2(X0 + cell * (n % 6 + 0.5), y + h * (n / 6 + 0.5) - 10.0)
		var on := n == won_ if done else n == lot_at and lot_t >= 0.0
		var half := minf(cell, h - 34.0) * (0.47 if on else 0.40)
		var fade := 1.0 if on or lot_t < 0.0 else 0.30 if done else 0.55
		if on: draw_circle(c, half + 7.0, pal.mark, true, -1.0, true)
		draw_circle(c, half, Color(INK, fade), true, -1.0, true)
		_mark(n, c, half * 0.96, Color(1, 1, 1, fade))
		_text(SOFIA, Vector2(c.x, c.y + minf(cell, h - 34.0) * 0.47 + 20.0), Trick.NAMES[n], 18, ink if on or lot_t < 0.0 else _soft(0.55), 0, cell - 6.0)
	_text(SOFIA, Vector2(X0, BY - 20.0), "Она уже с тобой, клавиша F. Остальные лежат в сундуках за победу, в одном из %d" % WeightLadder.LUCK if done else "Одна на бой: три раза с перерывом 20 секунд, в дуэли один раз за раунд", 19, ink, 1, w)
	if done: _buttons(["В БОЙ", lot_then])
	elif lot_t < 0.0: _buttons(["КРУТИТЬ", "lot_spin"])
	else: _buttons(["КРУТИМ", "lot_skip"])

# ---------- лиги ----------
func _league() -> void:
	match page_:
		0: _league_all()
		1: _league_duels()
		2: _league_rivals()
	_tabs([["ВСЕ ПРОТИВ ВСЕХ", "page_0"], ["ДУЭЛИ", "page_1"], ["СОПЕРНИКИ", "page_2"]], "page_%d" % page_)
	_sections("league")

## Пять полос, каждая напечатана на бумаге своей лиги.
func _league_all() -> void:
	_lay(WeightPoster.NIGHT)
	var now := WeightLadder.league(ladder.rank)
	var y := 132.0
	var small := (size.y - y) * 0.158
	var tall := size.y - y - small * 4.0
	for n in 5:
		var h := tall if n == now else small
		var q: Dictionary = WeightPoster.PAPERS[n]
		draw_rect(Rect2(X0, y, size.x - X0, h + 1), q.paper)
		var x := X0 + 22.0
		var w := X1 - x
		page.sign_(self, WeightPoster.CUP if n <= now else WeightPoster.CUP_LINE, Vector2(X1 - 38, y + minf(h / 2.0, 48.0)), 78, INK)
		_text(DELA, Vector2(x, y + 31), WeightLadder.LEAGUES[n].to_upper(), 27, BONE, 1, w - 100)
		if n != now:
			_text(SOFIA, Vector2(x, y + 64), "%s, с %d очков: %s" % [WeightLadder.ARENAS[WeightLadder.HOME[n]], WeightLadder.RANKS[n * 2][1], WeightLadder.RANKS[n * 2][0]] if n > 0 else "%s, отсюда начинают все" % WeightLadder.ARENAS[WeightLadder.HOME[n]], 21, INK, 1, w - 100)
		else:
			_text(SOFIA, Vector2(x, y + 62), "%s. Боёв %d, побед %d, лучшая серия %d" % [WeightLadder.ARENAS[WeightLadder.HOME[n]], ladder.fights, ladder.wins, ladder.best_streak], 21, INK, 1, w - 100)
			var hi := ladder.top()
			var part_ := (ladder.points - ladder.floor_()) / float(hi - ladder.floor_()) if hi > 0 else 1.0
			for k in 2:                              # два ранга лиги и то, что каждый открывает
				var r := n * 2 + k
				var yy := y + h - 78.0 + k * 40.0
				var gift := WeightLadder.gift(r)
				var c := INK if r <= ladder.rank else Color(INK, 0.62)
				_text(DELA, Vector2(x, yy), WeightLadder.RANKS[r][0].to_upper(), 20, c, 1, 190)
				_text(SOFIA, Vector2(x + 262, yy), "%d" % (ladder.points if r == ladder.rank else WeightLadder.RANKS[r][1]), 22, c, 2)
				_text(SOFIA, Vector2(x + 282, yy), gift, 21, c, 1, w - 282)
				if r == ladder.rank: draw_rect(Rect2(x, yy + 14, w * part_, 4), q.mark)
		y += h

func _league_duels() -> void:
	var d := ladder.duels
	_lay(_paper_of(d.arena))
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

func _league_rivals() -> void:
	_text(SOFIA, Vector2(X0, 152), "Выбей каждого пять раз в боях за очки: за пятый раз %s" % WeightSkins.coins(WeightLadder.TROPHY_COINS), 22, ink, 1, X1 - X0)
	var cell := (X1 - X0) / 4.0
	var h := (size.y - 186.0) / 2.0
	for i in WeightLadder.RIVALS.size():
		var c := Vector2(X0 + cell * (i % 4 + 0.5), 180.0 + h * (i / 4))
		var who: Dictionary = WeightLadder.RIVALS[i]
		var got: int = ladder.taken[i]
		var met: bool = who.from <= ladder.rank or got > 0 or ladder.duels.taken > 0
		var z := minf(h - 122.0, 146.0)
		_face(who.hero, c + Vector2(0, z / 2.0 + 4), z * 1.08, 1.0 if met else 0.35)
		_text(DELA, c + Vector2(0, z + 28), who.name.to_upper(), 18, ink if met else _soft(), 0, cell - 10)
		var note: String = who.say if met else "выйдет с ранга %s" % WeightLadder.RANKS[who.from][0]
		if ladder.next.has(i): note = "реванш в следующем бою" if i == ladder.foe else "выйдет в следующем бою"
		_text(SOFIA, c + Vector2(0, z + 54), note, 17, ink if met else _soft(), 0, cell - 6)
		if got >= WeightLadder.TROPHY: _text(SOFIA, c + Vector2(0, z + 79), "гири получены", 19, ink, 0, cell - 10)
		else: for n in WeightLadder.TROPHY: draw_rect(Rect2(c + Vector2(-58 + n * 24, z + 74), Vector2(20, 9)), ink, n < got, -1.0 if n < got else 1.6)

# ---------- настройки ----------
func _options(y: float, label: String, list: Array) -> void:
	_text(SOFIA, Vector2(X0, y), label, 26, ink, 1, 220)
	var x := X0 + 232.0
	var z := 28
	var sum := 0.0
	for it: Array in list: sum += _wide(BLACK, it[0], z) + 26.0
	if x + sum > X1 + 8.0: z = 24
	for it: Array in list:
		var w := _wide(BLACK, it[0], z) + 26.0
		var r := Rect2(x, y - 22, w, 44)
		areas.append([r, it[1]])
		if it[2]: draw_rect(r.grow_individual(0, -2, 0, -2), ink)
		else: draw_rect(Rect2(x + 13, y + 16, (w - 26) * _hover_amount(it[1]), 3), ink)
		_text(BLACK, r.get_center() + Vector2(0, 1), it[0], z, (BONE if ink == INK else INK) if it[2] else ink)
		x += w

func _onoff(y: float, label: String, key: String, note := "") -> void:
	_options(y, label, [["ВКЛ", key + "_1", get(key)], ["ВЫКЛ", key + "_0", not get(key)]])
	if note != "": _text(SOFIA, Vector2(X0, y + 36), note, 20, _soft(0.80), 1, X1 - X0)

func _settings() -> void:
	var desktop := _desktop_settings()
	if settings_tab == "display" and not desktop: settings_tab = "audio"
	match settings_tab:
		"audio":
			for n in 2:
				var kind: String = ["sfx", "music"][n]
				var on: bool = get(kind + "_on")
				var list := [["ВЫКЛ", "volume_%s_0" % kind, not on]]
				if desktop:
					for v: int in VOLUME_LEVELS: list.append(["%d%%" % v, "volume_%s_%d" % [kind, v], on and get(kind + "_level") == v])
				else: list.append(["ВКЛ", "volume_%s_100" % kind, on])
				_options(196.0 + n * 72.0, ["Эффекты", "Музыка"][n], list)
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
		"controls": _controls()
	var tabs := [["ЗВУК", "settings_tab_audio"], ["ЭКРАН", "settings_tab_display"], ["ИГРА", "settings_tab_play"], ["УПРАВЛЕНИЕ", "settings_tab_controls"]]
	if not desktop: tabs.remove_at(1)
	_tabs(tabs, "settings_tab_" + settings_tab)
	if settings_return == "pause": _nav([["БОЙ НА ПАУЗЕ", "back"]], "", [])
	else: _sections("settings")

func _controls() -> void:
	_options(172, "Чем играешь", [["КЛАВИАТУРА И МЫШЬ", "keys_0", not controls_pad], ["ГЕЙМПАД", "keys_1", controls_pad]])
	var keys := [["W A S D", "Движение"], ["ЛКМ", "Щёлкнуть: лёгкий удар. Зажать: сильный. Держать дольше: смертельный"], ["ПКМ, Q", "Держать: блок. Пластин три, удар сбивает 1, 2 или 3. В последний миг: перехват"], ["ЛКМ ЕЩЁ РАЗ", "Рвануть своё ядро назад: бьёт всех на пути, лучше в спину"], ["ПКМ + ЛКМ", "Толчок щитом вплотную: сбивает замах"], ["ЛКМ, ПКМ", "Замахнуться и щёлкнуть ПКМ: обман, враг зря поднимет щит"], ["ПРОБЕЛ, SHIFT", "Рывок по ходу движения"], ["E", "Подтянуться к своему ядру"], ["F", "Способность: зажми и целься, отпусти. Зеркало и Импульс сразу"], ["V", "Камера ближе или вся арена"], ["ESC", "Пауза"]]
	if _own_window(): keys.append(["F11", "Весь экран"])
	var pads := [["LS", "Движение"], ["RS", "Прицел"], ["RT", "Нажать: лёгкий удар. Держать: сильный. Дольше: смертельный"], ["RB", "Держать: блок. Пластин три, удар сбивает 1, 2 или 3. В последний миг: перехват"], ["RT ЕЩЁ РАЗ", "Рвануть своё ядро назад: бьёт всех на пути, лучше в спину"], ["RB + RT", "Толчок щитом вплотную: сбивает замах"], ["RT, RB", "Замахнуться и щёлкнуть RB: обман, враг зря поднимет щит"], ["A", "Рывок по ходу движения"], ["LB", "Подтянуться к своему ядру"], ["X", "Способность: зажми и целься, отпусти. Зеркало и Импульс сразу"], ["Y", "Камера ближе или вся арена"], ["START", "Пауза"]]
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
		_: items.append(["В меню", "quit"])
	var lit: String = items[0][1] if not items.any(func(it: Array) -> bool: return _focus() == it[1]) else _focus()
	for n in items.size():
		var r := Rect2(0, 208.0 + n * 78.0, page.strip, 78)
		areas.append([r, items[n][1]])
		var on: bool = items[n][1] == lit
		if on: draw_rect(r, INK)
		elif n > 0 and items[n - 1][1] != lit: draw_rect(Rect2(x, r.position.y, w, 2), ink)
		_text(DELA, Vector2(x, r.get_center().y), items[n][0], 29, BONE if on else ink, 1, w)
	if note != "": _text(SOFIA, Vector2(x, 208.0 + items.size() * 78.0 + 28.0), note, 23, ink, 1, w)

# ---------- итог ----------
func _again() -> String: return {1: "fight", 2: "play_edge" if edge else "play_free", 3: "play_lab", 4: "duel"}.get(mode, "drill")

func _result() -> void:
	var good := head.begins_with("Победа")
	_lay((_paper_of(ladder.duels.arena) if mode == 4 else _own_paper()) if good else WeightPoster.NIGHT)
	var chest := false
	if mode == 1 and not won.is_empty():
		_result_ladder()
		chest = won.get("chest", false)
	elif mode == 4 and not duel_won.is_empty():
		_result_duel()
		chest = duel_won.get("chest", false)
	else: _result_plain()
	var items := []
	if replay_ready: items.append(["ПОВТОР", "replay"])
	if mode == 1: items.append_array([["БОЕЦ", "looks"], ["МАГАЗИН", "shop"]])
	if mode == 1 or mode == 4: items.append(["ЛИГИ", "league"])
	_nav(items, "", ["МАСТЕРСКАЯ", "lab"] if mode == 3 else ["В МЕНЮ", "home"])
	_buttons(["ЕЩЁ БОЙ" if mode != 4 else "БОЙ ЗА ЩИТ" if ladder.duels.keeper() else "ЕЩЁ ДУЭЛЬ", _again()], ["СУНДУК", "chest", true] if chest and ladder.chests > 0 else [])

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
		_text(DELA, Vector2(X1, y + 40), "%+d" % delta if delta != 0 else "0", 98, pal.mark if pal.mark != RED or page.paper != 1 else INK, 2, X1 - X0 - w - 30)
		_text(SOFIA, Vector2(X1, y + 104), _count(absi(delta), "очко", "очка", "очков").get_slice(" ", 1) + " лиги", 22, ink, 2)
	var pts := lerpf(won.from, won.to, part_)
	var rank: int = won.rank_from
	while rank < won.rank_to and pts >= WeightLadder.RANKS[rank + 1][1]: rank += 1
	if rank > won.rank_from and rang != rank:
		rang = rank
		up_at = t
		bell.call("win")
		page.print_()
	var up := rang > 0
	var note := ""
	if up: note = ("Новая лига! " if WeightLadder.league(rang) > WeightLadder.league(won.rank_from) else "Новый ранг! ") + WeightLadder.gift(rang)
	elif not won.beaten.is_empty(): note = "%s выбит пятый раз: +%s" % [WeightLadder.RIVALS[won.beaten[0]].name, WeightSkins.coins(WeightLadder.TROPHY_COINS)]
	elif int(won.to) == int(won.from) and delta == 0 and won.rows[0][1] < 0: note = "Ниже ранга очки не опускаются"
	var ry := BY - 64.0
	_ruler(ry, pts, rank, note)
	# кто следующий
	var ny: float = (y + won.rows.size() * 33.0 - 14.0 + ry - 48.0) / 2.0
	if ry - 48.0 - ny > 30.0:
		_text(SOFIA, Vector2(X0, ny), "ДАЛЬШЕ", 19, ink, 1)
		var cell := (X1 - X0 - 90.0) / 3.0
		for n in 3:
			var i: int = ladder.next[n]
			var x := X0 + 90.0 + n * cell
			var z := minf(74.0, (ry - 50.0 - ny) * 2.0)
			_face(WeightLadder.RIVALS[i].hero, Vector2(x + z / 2, ny), z * 1.08)
			_text(SOFIA, Vector2(x + z + 8, ny), "Реванш, +%d" % WeightLadder.REVENGE if i == ladder.foe else WeightLadder.RIVALS[i].name, 22, ink, 1, cell - z - 14)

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
		bell.call("win")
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
	_sections("school")
	var tabs := []
	for n in WeightSchool.CHAPTERS.size(): tabs.append([WeightSchool.CHAPTERS[n], "chapter_%d" % n])
	_tabs(tabs, "chapter_%d" % on.part)
	# список приёмов главы, отработанные с галочкой
	var from := 66.0
	var to := X0 - 30.0
	var passed := all.filter(func(l: Dictionary) -> bool: return ladder.taught.has(l.id)).size()
	_text(SOFIA, Vector2(from + 18, 101), "Отработано %d из %d" % [passed, all.size()], 23, ink, 1)
	var many := all.filter(func(l: Dictionary) -> bool: return l.part == on.part).size()
	var step_ := minf(54.0, (size.y - 130.0 - 16.0) / many)
	var y := 130.0
	for n in all.size():
		if all[n].part != on.part: continue
		var action := "topic_%d" % n
		var r := Rect2(from, y, to - from, step_ - 4.0)
		areas.append([r, action])
		var k := _hover_amount(action)
		var c := (BONE if ink == INK else INK) if n == topic else ink
		if n == topic: draw_rect(r, INK if ink == INK else BONE)
		elif k > 0.0: draw_rect(Rect2(r.position.x + 18, r.end.y - 7, (r.size.x - 36) * k, 3), ink)
		var learnt: bool = ladder.taught.has(all[n].id)
		_text(DELA, Vector2(from + 18, r.get_center().y), all[n].name, 22, c, 1, r.size.x - (74.0 if learnt else 36.0))
		if learnt: page.sign_(self, WeightPoster.TICK, Vector2(r.end.x - 26, r.get_center().y), 30, c)
		y += step_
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
	_text(SOFIA, Vector2(X0, 142), "Здесь открыто всё. Первая строка открывает всех бойцов и способности и в обычной игре", 22, ink, 1, X1 - X0)
	var rows := [["Лига", WeightLadder.LEAGUES[lab.league], "league"], ["Арена", WeightLadder.ARENAS[lab.arena], "arena"], ["Боец на старте", BUILD[lab.forge], "forge"],
		["Бой", ["8 бойцов", "Выбей с арены", "4 бойца и стены"][lab.ring], "ring"], ["Бессмертие", "Включено" if lab.god else "Выключено", "god"], ["Счётчик кадров", "Включён" if lab.meter else "Выключен", "meter"]]
	if WeightView.PC: rows.append_array([["Твоя способность", "Нет" if lab.trick == 0 else Trick.NAMES[lab.trick - 1], "trick"], ["Перерыв у неё", ["Без перерыва", "Как в бою"][lab.rest], "rest"], ["Способности врагов", ["Нет", "Как в этой лиге", "У всех"][lab.foes], "foes"]])
	rows.push_front(["Обычный профиль", "Всё открыто" if lab.full else "Что заработано", "full"])
	var h := minf((BY - 180.0) / rows.size(), 76.0)
	for i in rows.size(): _stepper(168.0 + i * h, rows[i][0], rows[i][1], "lab_" + rows[i][2], h, 25)
	_buttons(["В БОЙ", "play_lab"])
