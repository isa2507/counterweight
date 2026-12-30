class_name WeightMenu
extends Control
## PC-first native 2D menus. Original arena/armory sprites, explicit hit rectangles,
## one play hierarchy. All menu motion is cosmetic and independent of combat.

signal go(what: String)
signal preferences_changed(key: String)

## Цвета заставки: чёрная бумага, кость и красная печать.
const INK := Color("11100f")
const BONE := Color("f2e6d3")
const DIM := Color("ad9f8e")
const EMBER := Color("dc3c25")
const HOT := Color("f49062")
const STEEL := Color("332721")
const CARD := Color("211d1a")
const LINE := Color("504139")
const FONT = preload("res://assets/weight/menu/PlexRegular.ttf")
const BOLD = preload("res://assets/weight/menu/PlexBold.ttf")
const TITLE = preload("res://assets/weight/menu/BebasNeue.ttf")
const VERSION := "19"            # и в project.godot, config/version: приложение сравнивает его с выложенной версией
const POWER := ["обычные", "сильные", "чемпионские"]
const TOUR := ["по очереди", "литейная", "котельная", "цех", "цепной док", "ледяная кузня"]
var ladder: WeightLadder
var hud: WeightHud
var faces: Texture2D
var cups: Texture2D
var replay_ready := false
var match_stats: Dictionary = {} # exact counts supplied by the simulation, never inferred percentages
# Старые ключи «вкл/выкл» читаются и дальше: сохранения прежних версий не ломаются.
const OPTIONS := ["sfx_on","music_on","assist","calm","tips"]
const VOLUME_LEVELS := [25,50,75,100]
const FPS_LEVELS := [60,120,0] # 0 means no application-imposed cap
const EXTRA_PREFS := ["sfx_level","music_level","fps_limit","camera_close","fullscreen","glow"]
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

func _desktop_settings() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile")

var screen := ""                      # "", home, result, looks, free, pause
var mode := 1                         # чей это итог или пауза
var edge := false                     # и это был бой «Выбей с арены»
var head := ""                        # заголовок итога
var won := {}                         # итог лестницы из WeightLadder.result
var lines: PackedStringArray = []     # цифры боя
var t := 0.0                          # сколько экран открыт
var last_paint := -1.0
var hover_weights := {}
var areas := []                       # [прямоугольник, что нажато]
var audit_text := false               # для проверки: запомнить, где лежат надписи
var audit_draw_time := false
var draw_samples_usec: Array[int] = []
var text_bounds: Array[Dictionary] = []
var down := ""
var keyboard_action := ""
var menu_joypad := false
var controls_pad := false
var joy_axis := Vector2.ZERO
var joy_latched := false
var pointer_anchor := Vector2.ZERO
var finger := 0                       # какой палец нажал: второй палец на экране не мешает
var power := 1                        # вольный бой: сила ботов
var duel_record: Array[Dictionary] = [{"played":0,"wins":0,"streak":0,"best":0},{"played":0,"wins":0,"streak":0,"best":0},{"played":0,"wins":0,"streak":0,"best":0}]
var tour := 0                         # и арена
var rang := -1                        # уже прозвучал новый ранг
var master := false                   # видна кнопка мастерской: хозяин страницы или пять касаний по номеру версии
var knocks := 0
var newer := 0                   # вышла версия новее, встанет при следующем запуске
var lab := {"league": 0, "arena": 0, "forge": 0, "god": 0, "meter": 0, "ring": 0}      # что выставлено в мастерской; ring: 0 восемь бойцов, 1 «Выбей с арены», 2 прежний бой на четверых
const BUILD := ["пустой", "Таран", "Взрыв", "Рикошет", "все усиления"]
var bell: Callable                    # звук: имя

func _ready() -> void:
	_settings_data(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	visible = false

func open(s: String) -> void:
	screen = s
	slot = -1
	visible = true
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
	queue_redraw()

func close() -> void:
	screen = ""
	visible = false

func _hot(r: Rect2,action: String) -> bool:
	return keyboard_action==action if keyboard_action!="" else r.has_point(get_local_mouse_position())

func _hovered(action: String) -> bool:
	if keyboard_action!="": return keyboard_action==action
	for item: Array in areas:
		if item[1]==action and item[0].has_point(get_local_mouse_position()): return true
	return false

func _hover_amount(action: String) -> float:
	return float(_hovered(action)) if calm else float(hover_weights.get(action,0.0))

func _process(dt: float) -> void:
	if not visible: return
	t+=dt
	var focus := keyboard_action
	if focus=="":
		var at := get_local_mouse_position()
		for item: Array in areas:
			if item[0].has_point(at): focus=item[1]; break
	if focus!="" and not hover_weights.has(focus): hover_weights[focus]=0.0
	var animating := false
	for key: String in hover_weights.keys():
		var old: float=hover_weights[key]
		var target := 1.0 if key==focus else 0.0
		var next := target if calm else move_toward(old,target,dt*10.0)
		if absf(next-old)>0.001: animating=true
		if next<0.001 and target==0.0: hover_weights.erase(key)
		else: hover_weights[key]=next
	var moving := screen in ["home","duel_setup","free","edge"] and not calm and slot<0
	var result_motion := screen=="result" and t<3.7
	# A 60 Hz upper bound for cosmetic redraws; the simulation is never touched.
	if (result_motion or moving or animating or t<0.30) and t-last_paint>=1.0/60.0-0.0005:
		last_paint=t
		queue_redraw()

# Keyboard and gamepad menu navigation. Gameplay input still belongs to WeightHud.
# Start on the main action, then use actual hit-rect geometry for directional focus.
func _primary_index(targets: Array) -> int:
	var wanted := "back"
	match screen:
		"home","rivals": wanted="fight"
		"settings": wanted="settings_tab_"+settings_tab
		"controls": wanted="controls_pad" if controls_pad else "controls_mouse"
		"duel_setup": wanted="duel"
		"free","edge": wanted="play_"+screen
		"pause": wanted="resume"
		"lab": wanted="play_lab"
		"result": wanted="home"
	for i in targets.size():
		if targets[i][1]==wanted: return i
	return 0

func _nav_key(key: Key, repeated := false, reverse := false) -> void:
	if not visible or screen=="" or t<0.25: return
	if key == KEY_ESCAPE:
		if repeated or screen == "pause": return
		if slot>=0: _tap("slot_back")
		elif screen == "home":
			if not OS.has_feature("web") and not OS.has_feature("mobile"): _tap("exit_game")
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
			# Home is two visual columns. Right from a play mode goes to the league
			# panel even when its vertical centre is lower; left returns to the mode rail.
			if screen=="home" and slot<0 and key==KEY_RIGHT and targets[current][1] in ["fight","drill","duel_setup","free","edge","rivals"]:
				for i in targets.size():
					if targets[i][1]=="league": next=i; break
			elif screen=="home" and key==KEY_LEFT and targets[current][1]=="league":
				for i in targets.size():
					if targets[i][1]=="fight": next=i; break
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
	if t < 0.25: return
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
	if what.begins_with("helm"): ladder.helm = int(what.trim_prefix("helm"))
	elif what.begins_with("core"): ladder.core = int(what.trim_prefix("core"))
	elif what.begins_with("metal"): ladder.metal = int(what.trim_prefix("metal"))
	elif what == "power": power = (power + 1) % POWER.size()
	elif what.begins_with("difficulty_"): power = clampi(int(what.trim_prefix("difficulty_")),0,POWER.size()-1)
	elif what.begins_with("arena_"):
		var choice := int(what.trim_prefix("arena_"))
		if choice == 0 or (choice > 0 and choice < TOUR.size() and ladder.has_arena(choice-1)): tour = choice
	elif what == "tour":
		tour = (tour + 1) % TOUR.size()
		while tour > 0 and not ladder.has_arena(tour - 1): tour = (tour + 1) % TOUR.size()
	elif what == "slot_back": slot = -1
	elif what.begins_with("slot_"):
		var item := int(what.trim_prefix("slot_"))
		slot = -1 if slot == item else item
	elif what.begins_with("wear_") and slot >= 0:
		var item := int(what.trim_prefix("wear_"))
		if ladder.call("has_"+PART[slot],item):
			ladder.set(PART[slot],item)
			ladder.save()
			slot = -1
	elif what == "version":
		knocks += 1
		if knocks >= 5: master = true
	elif what.begins_with("lab_") and what != "lab_out":                     # мастерская: выбор по кругу
		var k := what.trim_prefix("lab_")
		lab[k] = (lab[k] + 1) % {"league": 5, "arena": 5, "forge": BUILD.size(), "god": 2, "meter": 2, "ring": 3}[k]
		if k == "league": ladder.jump(lab.league)
	elif what.begins_with("settings_tab_"):
		var tab := what.trim_prefix("settings_tab_")
		if tab in ["audio","play"] or tab=="display" and _desktop_settings(): settings_tab=tab
		queue_redraw()
	elif what.begins_with("volume_sfx_") and _desktop_settings():
		var value := int(what.trim_prefix("volume_sfx_"))
		if value in VOLUME_LEVELS and value!=sfx_level:
			sfx_level=value
			_commit_pref("sfx_level")
		bell.call("grab")
	elif what.begins_with("volume_music_") and _desktop_settings():
		var value := int(what.trim_prefix("volume_music_"))
		if value in VOLUME_LEVELS and value!=music_level:
			music_level=value
			_commit_pref("music_level")
	elif what.begins_with("fps_") and _desktop_settings():
		var value := int(what.trim_prefix("fps_"))
		if value in FPS_LEVELS and value!=fps_limit:
			fps_limit=value
			_commit_pref("fps_limit")
	elif what in ["camera_0","camera_1"] and _desktop_settings():
		var value := what=="camera_1"
		if camera_close!=value:
			camera_close=value
			_commit_pref("camera_close")
	elif what in ["fullscreen_0","fullscreen_1"] and _desktop_settings():
		var value := what=="fullscreen_1"
		if fullscreen!=value:
			fullscreen=value
			_commit_pref("fullscreen")
	elif what.begins_with("opt_"):
		var key := what.trim_prefix("opt_")
		if key in OPTIONS:
			set(key,not get(key))
			_commit_pref(key)
	elif what == "controls":
		controls_pad=menu_joypad
		open("controls")
	elif what == "controls_mouse": controls_pad=false
	elif what == "controls_pad": controls_pad=true
	elif what == "settings":
		settings_return="pause" if screen=="pause" else "home"
		open("settings")
	elif what == "exit_game": open("exit")
	elif what == "exit_confirm": go.emit("exit_confirm")
	elif what=="league":
		league_return="result" if screen=="result" else "home"
		open("league")
	elif what in ["looks", "free", "edge", "rivals", "duel_setup"]: open(what)
	elif what == "back":
		if screen=="league" and league_return=="result":
			league_return="home"
			open("result")
			# Return to the already-awarded result, not a repeated celebration.
			t=3.8;rang=int(won.get("rank_to",-1)) if int(won.get("rank_to",-1))>int(won.get("rank_from",-1)) else -1
			up_at=0.0
			queue_redraw()
			return
		if screen=="looks": ladder.save()
		if screen=="settings" and settings_return=="pause":
			settings_return="home"
			open("pause")
		else:
			settings_return="home"
			open("home")
	else: go.emit(what)

# ---------- рисование ----------
func _text(f: Font, at: Vector2, s: String, size: int, col: Color, align := 0, wide := 0.0) -> void:
	var preferred := size
	if wide>0:
		while size>14 and f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>wide: size-=1
	var w := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var from := at-Vector2([w/2,0.0,w][align],-size*0.35)
	draw_string(f,from,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)
	if audit_text and not s.is_empty():
		var bounds := Rect2(from-Vector2(0,f.get_ascent(size)),Vector2(w,f.get_height(size)))
		text_bounds.append({"text":s,"bounds":bounds,"size":size,"preferred":preferred,"width":wide})

func _para(f: Font, r: Rect2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, most := -1) -> void:
	draw_multiline_string(f, r.position + Vector2(0, f.get_ascent(size)), s, align, r.size.x, size, most, col)

func _slab(r: Rect2, col: Color, edge := Color.TRANSPARENT) -> void:
	draw_rect(r, col)
	if edge.a > 0: draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x, 5)), edge)

func _btn(r: Rect2, s: String, what: String, main := false, size := 28) -> void:
	areas.append([r,what])
	var k := _hover_amount(what)
	var c := EMBER.lerp(EMBER.lightened(0.10),k) if main else CARD.lerp(STEEL,k)
	if down==what: c=c.darkened(0.16)
	if main: _plate(r,c,8.0)
	else:
		draw_rect(r,c)
		draw_rect(r,LINE.lerp(EMBER,k),false,1.0)
	_text(BOLD,r.get_center(),s,size,BONE,0,r.size.x-24)

func _pic(k: int, at: Vector2, size: float, rot := 0.0, col := Color.WHITE) -> void:      # size - сторона клетки поля на экране
	draw_set_transform(at, rot, Vector2(size, size))
	draw_texture_rect_region(hud.atlas, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 7) * 320 + 5, (k / 7) * 320 + 5, 310, 310), col)
	draw_set_transform(Vector2.ZERO)

func _face(i: int, r: Rect2, col := Color.WHITE) -> void:
	draw_texture_rect_region(faces, r, Rect2((i % 3) * 320 + 1, (i / 3) * 320 + 1, 318, 318), col)

## Кубок лиги. Ещё не взятый - тёмный силуэт.
func _cup(n: int, at: Vector2, size: float) -> void:
	# Preserve the entire original sprite cell and its full colour for every league.
	draw_texture_rect_region(cups,Rect2(at-Vector2.ONE*size/2.0,Vector2.ONE*size),Rect2(n*256,0,256,256),Color.WHITE)

func _plate(r: Rect2, fill: Color, cut := 12.0) -> void:
	var a := r.position
	var b := r.end
	draw_colored_polygon(PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)]), fill)

func _chevron(at: Vector2, h: float, col: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-0.46, -1) * h, at + Vector2(0.46, 0) * h, at + Vector2(-0.46, 1) * h]), col, maxf(2.5, h * 0.27), true)

const PART := ["helm","core","metal"]
const PIECES := ["Шлем","Ядро","Броня"]
var slot := -1

func _kit_icon(kind: int, index: int, at: Vector2, z: float, can := true) -> void:
	var shade := Color.WHITE if can else Color(0.42,0.39,0.38)
	if kind == 0: _pic(WeightView.HELMS[index],at,z*1.55,-PI/2,WeightView.METAL[ladder.metal]*shade)
	elif kind == 1: _pic(WeightView.CORES[index], at, z*1.84,0,shade)
	else:
		_pic(WeightView.BODY, at, z*1.21, -PI/2, WeightView.METAL[index]*shade)
		_pic(WeightView.HELMS[ladder.helm],at,z*1.21,-PI/2,WeightView.METAL[index]*shade)

# Main menu: a single fight command, original game's red/bone palette, actual overhead
# arena artwork. No generated cover or faux metal UI. All art is drawn in CanvasItem.
func _brand_mark(at: Vector2, z: float, col: Color) -> void:
	# Two masses and a short diagonal chain: a recognizable silhouette even at 24 px.
	var a := at + Vector2(-0.29,0.26)*z
	var b := at + Vector2(0.28,-0.24)*z
	draw_circle(a,0.23*z,col,true,-1,true)
	draw_circle(b,0.27*z,col,false,maxf(1.7,z*0.075),true)
	draw_line(a.lerp(b,0.32),a.lerp(b,0.64),col,maxf(1.8,z*0.09),true)

func _nav(r: Rect2,label: String,action: String,active := false) -> void:
	areas.append([r,action])
	var hot := _hot(r,action)
	_text(FONT,r.get_center(),label,19,BONE if hot or active else DIM,0,r.size.x-6)
	if hot or active: draw_rect(Rect2(r.position.x+15,r.end.y-3,r.size.x-30,2),EMBER)

func _fighter(at: Vector2,z: float,helm: int,metal: int,face: float,team: Color) -> void:
	var tint := WeightView.METAL[metal]
	_pic(WeightView.SHADOW,at+Vector2(0.06,0.10)*z,z)
	for k in 3: _pic(WeightView.ARMOR,at,z,face+PI+(k-1)*1.05,team)
	for s: float in [-0.31,0.31]: _pic(WeightView.FIST,at+Vector2(0.23,s).rotated(face)*z,z,face,tint)
	_pic(WeightView.BODY,at,z,face,tint)
	_pic(WeightView.HELMS[helm],at,z,face,tint)
	_pic(WeightView.SLIT,at,z,face,team.lightened(0.22))

func _chain_line(a: Vector2,b: Vector2,col: Color,fat := 2.6) -> void:
	var d := b-a
	if d.length() <= 1: return
	var along := d.normalized()
	var n := maxi(1,int(d.length()/11.0))
	draw_line(a,b,Color("0d0b0b"),fat+2.8,true)
	for k in n:
		var p := a.lerp(b,float(k)/float(n))
		var q := a.lerp(b,float(k+1)/float(n))
		draw_line(p+along*1.2,q-along*1.2,col.lightened(0.14) if k%2==0 else col.darkened(0.22),fat,true)

func _arena_plane(r: Rect2,index: int,ranked := true,ring_mode := false) -> void:
	# A deliberately overhead stage assembled only with the original V14 art.
	# Frames reference the actual arena materials, not a generated background.
	var duel_style := not ranked and not ring_mode
	var grid := Vector2(11,7) if duel_style else Vector2(13,8)
	var tile := minf(r.size.x/(grid.x+2.0),r.size.y/(grid.y+2.0))
	var field := Rect2(r.get_center()-grid*tile*0.5,grid*tile)
	var a := field.position
	var z := field.size
	var rim := tile*0.58
	var abyss_index: int = [0,0,0,1,2][index]
	var backdrop := field.grow(tile*0.96)
	if hud.view.abysses.size()>abyss_index:
		draw_texture_rect(hud.view.abysses[abyss_index],backdrop,false,Color(0.67,0.65,0.64))
	else: draw_rect(backdrop,Color("2c1712"))
	var fade := tile*0.30
	var br := backdrop.end
	var tl := backdrop.position
	var clear := Color(INK,0.0)
	var opaque := Color(INK,1.0)
	draw_polygon(PackedVector2Array([tl,Vector2(br.x,tl.y),Vector2(br.x,tl.y+fade),tl+Vector2(0,fade)]),PackedColorArray([opaque,opaque,clear,clear]))
	draw_polygon(PackedVector2Array([Vector2(tl.x,br.y-fade),Vector2(br.x,br.y-fade),br,Vector2(tl.x,br.y)]),PackedColorArray([clear,clear,opaque,opaque]))
	draw_polygon(PackedVector2Array([tl,tl+Vector2(fade,0),Vector2(tl.x+fade,br.y),Vector2(tl.x,br.y)]),PackedColorArray([opaque,clear,clear,opaque]))
	draw_polygon(PackedVector2Array([Vector2(br.x-fade,tl.y),Vector2(br.x,tl.y),br,Vector2(br.x-fade,br.y)]),PackedColorArray([clear,opaque,opaque,clear]))
	if ring_mode:
		draw_rect(field.grow(2),Color("0c0a0c"))
	else:
		# Original side strips retain every arena's recognisable pipes, wood, chains,
		# furnaces and ice. Rotate for upper/lower rims; no perspective/3D projection.
		var src := Rect2(index*128+1,0,126,1024)
		var tint := Color(0.85,0.82,0.78)
		draw_texture_rect_region(hud.view.sides,Rect2(a-Vector2(rim,0),Vector2(rim,z.y)),src,tint)
		draw_set_transform(Vector2(a.x+z.x+rim,a.y),0,Vector2(-1,1))
		draw_texture_rect_region(hud.view.sides,Rect2(0,0,rim,z.y),src,tint)
		draw_set_transform(Vector2(a.x,a.y),-PI/2)
		draw_texture_rect_region(hud.view.sides,Rect2(0,0,rim,z.x),src,tint)
		draw_set_transform(Vector2(a.x+z.x,a.y+z.y),PI/2)
		draw_texture_rect_region(hud.view.sides,Rect2(0,0,rim,z.x),src,tint)
		draw_set_transform(Vector2.ZERO)
		draw_rect(field.grow(3),Color("0c0a0c"))
		draw_rect(field.grow(4),Color("8b7566"),false,1.0)
	if hud.view.floors.size() > index:
		var floor_tex: Texture2D = hud.view.floors[index]
		# Original texture is tiled 15×9. Region-sized cells do not introduce a second
		# misaligned grid (and retain the correct steel plates, rivets, plank joints).
		var source := Rect2(Vector2.ZERO,floor_tex.get_size()*Vector2(grid.x/15.0,grid.y/9.0))
		draw_texture_rect_region(floor_tex,field,source,Color.WHITE)
	else: draw_rect(field,CARD)
	if ring_mode: draw_rect(field,Color("877064"),false,1.8)
	# Clear diagonal attack lane with original illustrated blocks grouped on its flanks.
	var blocks := [[Vector2(1,1),WeightView.CRATE_A],[Vector2(2,1),WeightView.CRATE_B],[Vector2(1,2),WeightView.CRATE_B],
		[Vector2(11,5),WeightView.CRATE_A],[Vector2(12,5),WeightView.CRATE_B],[Vector2(12,6),WeightView.CRATE_B],
		[Vector2(4,5),WeightView.PILLAR],[Vector2(8,2),WeightView.PILLAR],[Vector2(5,1),WeightView.CRATE_A],[Vector2(7,6),WeightView.CRATE_B]]
	if ring_mode:
		blocks=[]
	elif duel_style:
		blocks=[[Vector2(5,1),WeightView.PILLAR],[Vector2(5,5),WeightView.PILLAR]]
	else:
		match index:
			0:
				blocks.append([Vector2(10,1),WeightView.BOILER])
				blocks.append([Vector2(2,6),WeightView.BOILER])
			1:
				for pos in [Vector2(9,1),Vector2(3,6),Vector2(6,2)]: blocks.append([pos,WeightView.GRATE])
			2:
				blocks.append([Vector2(10,1),WeightView.BOILER])
				for pos in [Vector2(3,6),Vector2(10,6)]: blocks.append([pos,WeightView.GRATE])
			3:
				for pos in [Vector2(10,1),Vector2(2,6),Vector2(6,2)]: blocks.append([pos,WeightView.MOOR])
			4:
				for pos in [Vector2(10,1),Vector2(2,6),Vector2(5,5)]: blocks.append([pos,WeightView.CRYSTAL])
	for b: Array in blocks: _pic(b[1],a+(b[0]+Vector2(0.5,0.5))*tile,tile)
	# Move only two masses in the preview. Four short phases show the chain mechanic,
	# not a fabricated cinematic; animation respects the existing calm-camera setting.
	var phase := 2.85 if calm else fposmod(t,6.6)
	var p := a+(Vector2(2.5,3.5) if duel_style else Vector2(3.5,4.0))*tile
	var q := a+(Vector2(8.5,3.5) if duel_style else Vector2(9.5,4.0))*tile
	if ranked or ring_mode:
		var extra := [Vector2(6.5,1.5),Vector2(6.5,6.5)] if ring_mode else [Vector2(1.5,4.5),Vector2(3.5,6.5),Vector2(6.5,1.5),Vector2(6.5,6.5),Vector2(9.5,1.5),Vector2(11.5,3.5)]
		for n in extra.size():
			var who: Vector2 = a+extra[n]*tile
			var dir := (field.get_center()-who).angle()
			var color := WeightView.TEAM[n+2]
			var cold := who+Vector2.from_angle(dir+0.95)*tile*0.69
			_chain_line(who,cold,color.darkened(0.15),1.8)
			_pic(WeightView.CORES[(n+1)%5],cold,tile*0.74,0.0,Color.WHITE)
			_fighter(who,tile*0.99,(n+1)%9,0,dir,color)
	var throw_from := p+Vector2(1.15,0)*tile
	var catch_at := q-Vector2(0.88,0)*tile
	var ball := throw_from
	var owner := p
	var color := WeightView.TEAM[0]
	var live := false
	if phase < 2.75:
		var theta := TAU*(phase/2.75-1.0)
		ball = p + Vector2.from_angle(theta)*tile*1.15
		# One warm tapered arc, rather than bright circles all over the screen.
		draw_arc(p,tile*1.15,theta-1.9,theta,30,Color(HOT,0.75),tile*0.065,true)
	elif phase < 3.55:
		ball = throw_from.lerp(catch_at,(phase-2.75)/0.8)
		live = true
		draw_line(throw_from,ball,HOT,tile*0.075,true)
	elif phase < 4.55:
		owner = q
		color = WeightView.TEAM[1]
		ball = catch_at
		var spread := smoothstep(3.55,4.55,phase)
		draw_arc(q,tile*(0.65+0.42*spread),PI-0.72,PI+0.72,24,Color(color,0.95*(1.0-spread)),tile*0.082,true)
	elif phase < 5.35:
		owner = q
		color = WeightView.TEAM[1]
		ball = catch_at.lerp(throw_from,(phase-4.55)/0.80)
		live = true
		draw_line(catch_at,ball,HOT,tile*0.08,true)
	else:
		ball = throw_from
		var settle := smoothstep(5.35,6.6,phase)
		draw_arc(p,tile*(0.65+0.35*settle),-0.62,0.62,24,Color(BONE,0.70*(1.0-settle)),tile*0.06,true)
	# Draw the physical chain behind the fighter and the hot core.
	if owner==p:
		var idle := q+Vector2(0.58,0.65)*tile
		_chain_line(q,idle,WeightView.TEAM[1],tile*0.045)
		_pic(WeightView.CORE,idle,tile*0.75)
	_chain_line(owner,ball,color,tile*0.064)
	_pic(WeightView.CORES[ladder.core],ball,tile*1.05,0.0,Color.WHITE)
	if live:
		_pic(WeightView.CRACKS,ball,tile*1.05,0.0,Color("ff8343"))
		_pic(WeightView.RIM,ball,tile*1.05,0.0,Color("ffb46a"))
	else: _pic(WeightView.RIM,ball,tile*1.05,0.0,color)
	_fighter(p,tile*1.12,ladder.helm,ladder.metal,0.0,WeightView.TEAM[0])
	_fighter(q,tile*1.04,5,0,PI,WeightView.TEAM[1])
	for i in 2:
		var who := p if i==0 else q
		var c := WeightView.TEAM[i]
		draw_arc(who,tile*0.62,-PI*0.92,-PI*0.07,22,Color(c,0.80),tile*0.055,true)
		draw_arc(who,tile*0.62,PI*0.08,PI*0.93,22,Color(c,0.42),tile*0.038,true)

func _hero_art(r: Rect2,index: int,ranked := true,ring_mode := false) -> void:
	_arena_plane(r,index,ranked,ring_mode)

func _home_league(r: Rect2) -> void:
	# One obvious route to the trophy cabinet. The whole progress panel is clickable.
	areas.append([r,"league"])
	var active := _hover_amount("league")
	var rank := ladder.rank
	var league := WeightLadder.league(rank)
	var hi := ladder.top()
	var lo := ladder.floor_()
	var trophy_at := r.position+Vector2(64,r.size.y/2)
	draw_rect(r,Color(CARD,0.48+active*0.35))
	draw_line(r.position,r.position+Vector2(r.size.x,0),LINE,1.0,true)
	draw_line(r.position+Vector2(0,r.size.y),r.end,LINE,1.0,true)
	draw_circle(trophy_at,56,Color("33211b"),true,-1,true)
	draw_arc(trophy_at,57,-PI*0.86,PI*0.70,50,Color("6c3929").lerp(EMBER,active),1.4,true)
	_cup(league,trophy_at,119)
	var x := r.position+Vector2(132,0)
	var room := r.size.x-146.0
	_text(BOLD,x+Vector2(0,14),"Моя лига",19,HOT if active>0.01 else BONE,1,room)
	_text(BOLD,x+Vector2(0,42),WeightLadder.LEAGUES[league],28,BONE,1,room-26)
	_chevron(r.position+Vector2(r.size.x-15,42),9,DIM.lerp(EMBER,active))
	_text(FONT,x+Vector2(0,76),WeightLadder.RANKS[rank][0],20,BONE,1,room*0.62)
	_text(FONT,Vector2(r.end.x-15,r.position.y+76),"Ранг %d / %d"%[rank+1,WeightLadder.RANKS.size()],16,DIM,2,room*0.36)
	var pct := clampf((ladder.points-lo)/float(hi-lo),0.0,1.0) if hi>0 else 1.0
	var bar := Rect2(x+Vector2(0,97),Vector2(room,6))
	draw_rect(bar,LINE)
	if pct>0: draw_rect(Rect2(bar.position,Vector2(bar.size.x*pct,bar.size.y)),EMBER)
	_text(FONT,x+Vector2(0,119),"%d / %d очков"%[ladder.points,hi] if hi>0 else "%d очков"%ladder.points,16,BONE,1,room*0.66)
	if hi<0: _text(FONT,Vector2(r.end.x-15,r.position.y+119),"Высший ранг",16,DIM,2,room*0.34)

func _rivals_home(r: Rect2) -> void:
	# The other progression route is an actual roster, not a duplicate league link.
	areas.append([r,"rivals"])
	var hot := _hot(r,"rivals")
	if hot: draw_rect(r,CARD)
	_text(FONT,r.position+Vector2(12,r.size.y/2),"Соперники",20,BONE if hot else DIM,1,r.size.x*0.45)
	for n in 3:
		var at := Vector2(r.end.x-111+n*35,r.get_center().y)
		var pic := Rect2(at-Vector2.ONE*18,Vector2.ONE*36)
		draw_circle(at,17,Color("2a201a"),true,-1,true)
		_face(ladder.next[n]+1,pic)
	_chevron(r.end-Vector2(12,r.size.y/2),8,EMBER if hot else DIM)

func _home_mode(r: Rect2,label: String,detail: String,action: String) -> void:
	areas.append([r,action])
	var k := _hover_amount(action)
	if k>0.001: draw_rect(r,Color(STEEL,k*0.8))
	draw_line(r.position+Vector2(0,r.size.y),r.end,LINE,1.0,true)
	if k>0.001: draw_rect(Rect2(r.position,Vector2(3,r.size.y)),Color(EMBER,k))
	_text(BOLD,r.position+Vector2(12,r.size.y/2),label,22,BONE,1,r.size.x*0.66-24)
	_text(FONT,r.end-Vector2(32,r.size.y/2),detail,16,DIM,2,r.size.x*0.34)
	_chevron(r.end-Vector2(12.0-k*2.0,r.size.y/2),7,DIM.lerp(EMBER,k))

func _home_slots(at: Vector2,w: float) -> void:
	# Quick equipment selector, compactly below the arena instead of three large cards.
	var rail := Rect2(at,Vector2(w,46))
	draw_line(rail.position,rail.position+Vector2(w,0),LINE,1.0,true)
	draw_line(rail.position+Vector2(0,46),rail.end,LINE,1.0,true)
	var label_w := minf(142.0,w*0.22)
	var gear_rect := Rect2(at,Vector2(label_w,46))
	areas.append([gear_rect,"looks"])
	var open_ := _hot(gear_rect,"looks")
	if open_: draw_rect(gear_rect,CARD)
	_text(BOLD,gear_rect.position+Vector2(12,23),"Доспехи",18,BONE,1,label_w-36)
	_chevron(gear_rect.end-Vector2(15,23),7,EMBER if open_ else DIM)
	var item_w := (w-label_w)/3.0
	for n in 3:
		var r := Rect2(at+Vector2(label_w+n*item_w,0),Vector2(item_w-1.0,46))
		areas.append([r,"slot_"+str(n)])
		var hover := _hot(r,"slot_"+str(n))
		if slot==n or hover: draw_rect(r,CARD)
		_kit_icon(n,ladder.get(PART[n]),r.position+Vector2(25,23),27,true)
		_text(FONT,r.position+Vector2(46,23),PIECES[n],17,EMBER if slot==n else BONE,1,r.size.x-52)
		draw_line(r.position,r.position+Vector2(0,46),LINE,1.0,true)
	if slot < 0: return
	# The right pane becomes the quick wardrobe. No hidden arena/score text is
	# painted beneath it, and each unlocked item has a comfortable hit target.
	var box := Rect2(at-Vector2(0,493),Vector2(w,479))
	draw_line(box.position,box.position+Vector2(w,0),LINE,1.0,true)
	var count := 9 if slot==0 else 5
	var cols := 3
	var cell := Vector2((w-30)/cols,116)
	var origin := box.position+Vector2(15,34 if count==9 else 87)
	for i in count:
		var tile := Rect2(origin+Vector2((i%cols)*cell.x,(i/cols)*cell.y),cell-Vector2(8,9))
		var available := bool(ladder.call("has_"+PART[slot],i))
		var active := int(ladder.get(PART[slot]))==i
		var action := "wear_"+str(i)
		var hot := available and _hot(tile,action)
		draw_rect(tile,STEEL if active or hot else CARD if available else Color("191715"))
		if active: draw_rect(tile,EMBER,false,1.5)
		elif hot: draw_rect(tile,LINE,false,1.0)
		_kit_icon(slot,i,tile.get_center()-Vector2(0,20 if not available else 13),44 if not available else 49,available)
		var label := "Свой"
		var requirement := ""
		if slot==0 and i>0:
			label=WeightLadder.RIVALS[i-1].name
			if not available: requirement="%d / %d" % [ladder.taken[i-1],WeightLadder.TROPHY]
		if slot==1:
			label=WeightLadder.CORES[i]
			if not available: requirement="Ранг %d" % (WeightLadder.rank_of("core",i)+1)
		if slot==2:
			label=WeightLadder.METALS[i]
			if not available: requirement="Ранг %d" % (WeightLadder.rank_of("metal",i)+1)
		if available: areas.append([tile,action])
		_text(FONT,tile.get_center()+Vector2(0,34 if available else 17),label,17,BONE if available else DIM,0,tile.size.x-6)
		if not requirement.is_empty(): _text(FONT,tile.get_center()+Vector2(0,38),requirement,15,DIM,0,tile.size.x-6)
	_btn(Rect2(box.position+Vector2(15,423),Vector2(w-30,42)),"Закрыть","slot_back",false,20)

func _utility(r: Rect2,label: String,action: String,icon: int) -> void:
	areas.append([r,action])
	var hot := _hot(r,action)
	if hot: draw_rect(r,CARD)
	var at := r.position+Vector2(19,r.size.y/2)
	match icon:
		0: _pic(WeightView.HELMS[ladder.helm],at,38,-PI/2)
		2: _pic(WeightView.HELMS[ladder.next[0]+1],at,37,-PI/2,Color.WHITE)
		3:
			draw_rect(Rect2(at-Vector2(13,10),Vector2(26,20)),DIM,false,1.5)
			for n in 3: draw_line(at+Vector2(-8+n*8,-4),at+Vector2(-4+n*8,-4),DIM,2.0,true)
			draw_line(at+Vector2(-7,3),at+Vector2(7,3),DIM,2.0,true)
		4:
			for n in 8:
				var d := Vector2.from_angle(n*TAU/8.0)
				draw_line(at+d*8,at+d*12,DIM,3.0,true)
			draw_arc(at,7.5,0,TAU,24,DIM,2.6,true)
	_text(FONT,r.position+Vector2(40,r.size.y/2),label,18,BONE if hot else DIM,1,r.size.x-44)
	if hot: draw_rect(Rect2(r.position+Vector2(3,r.size.y-2),Vector2(r.size.x-6,2)),EMBER)

func _home() -> void:
	# A game menu, not a website header. The modes and utilities use one vertical rail.
	var s := size
	var w := minf(1392.0,s.x-92.0-hud.nook*3.2)
	var o := Vector2((s.x-w)/2,(s.y-720)/2)
	var left := minf(w*0.39,452.0)
	var gap := 56.0
	var right := w-left-gap
	var l := o
	_brand_mark(l+Vector2(21,53),45,EMBER)
	_text(TITLE,l+Vector2(52,55),"COUNTERWEIGHT",64,BONE,1,left-50)
	# Main command always launches the original eight-player survival match.
	_text(FONT,l+Vector2(0,125),"Рейтинговый бой",20,DIM,1,left)
	_btn(Rect2(l+Vector2(0,151),Vector2(left,82)),"В БОЙ","fight",true,39)
	_chevron(l+Vector2(left-31,192),13,BONE)
	_text(FONT,l+Vector2(0,253),"8 бойцов · каждый за себя",18,DIM,1,left)
	_home_mode(Rect2(l+Vector2(0,279),Vector2(left,47)),"Тренировка","без очков","drill")
	_home_mode(Rect2(l+Vector2(0,332),Vector2(left,47)),"Дуэль","1 на 1","duel_setup")
	_home_mode(Rect2(l+Vector2(0,385),Vector2(left,47)),"Свободный бой","8 бойцов","free")
	_home_mode(Rect2(l+Vector2(0,438),Vector2(left,47)),"Выбей с арены","4 бойца","edge")
	# Progress and configuration live under the play modes; no global chrome.
	_rivals_home(Rect2(l+Vector2(0,511),Vector2(left,55)))
	draw_line(l+Vector2(0,574),l+Vector2(left,574),LINE,1.0,true)
	_utility(Rect2(l+Vector2(0,584),Vector2(left/2-6,44)),"Управление","controls",3)
	_utility(Rect2(l+Vector2(left/2+6,584),Vector2(left/2-6,44)),"Настройки","settings",4)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		_nav(Rect2(l+Vector2(0,650),Vector2(102,33)),"Выход","exit_game")
	if master: _btn(Rect2(l+Vector2(115,650),Vector2(175,33)),"Мастерская","lab",false,15)
	# The destination owns its own hierarchy: arena, actual illustrated plan, rank.
	var right_at := o+Vector2(left+gap,0)
	if slot<0:
		_text(FONT,right_at+Vector2(0,43),"Следующий бой",17,DIM,1,right)
		_text(BOLD,right_at+Vector2(0,80),WeightLadder.ARENAS[ladder.arena],43,BONE,1,right*0.76)
		_hero_art(Rect2(right_at+Vector2(0,107),Vector2(right,348)),ladder.arena,true)
		# Original league trophy is a useful symbol, not a stock badge.
		_home_league(Rect2(right_at+Vector2(0,460),Vector2(right,137)))
	else:
		_text(FONT,right_at+Vector2(0,43),"Доспехи",17,DIM,1,right)
		_text(BOLD,right_at+Vector2(0,80),PIECES[slot],43,BONE,1,right)
	_home_slots(right_at+Vector2(0,606),right)
	var ver := Rect2(o+Vector2(w-74,661),Vector2(74,31))
	areas.append([ver,"version"])
	_text(FONT,ver.get_center(),"V"+VERSION,15,DIM)
	_text(FONT,right_at+Vector2(0,677),"Победы %d  /  боёв %d" % [ladder.wins,ladder.fights],17,DIM,1,right-85)
	if newer>0: _text(FONT,o+Vector2(w-90,699),"Версия %d доступна" % newer,15,HOT,2,right-90)

func _keycap(r: Rect2,label: String) -> void:
	draw_rect(r,CARD)
	draw_rect(r,LINE,false,1.0)
	draw_line(r.position+Vector2(0,r.size.y-3),r.end-Vector2(0,3),Color("806653"),1.5,true)
	_text(BOLD,r.get_center(),label,19,BONE,0,r.size.x-14)

func _controls(o: Vector2,w: float) -> void:
	_subhead(o,w,"Управление","Компьютер")
	var wide := minf(w,930.0)
	var x := o+Vector2((w-wide)/2,0)
	var tabs := [["Клавиатура и мышь","controls_mouse"],["Геймпад","controls_pad"]]
	for n in tabs.size():
		var r := Rect2(x+Vector2(n*wide/2,121),Vector2(wide/2-4,41))
		areas.append([r,tabs[n][1]])
		var selected := (n==1)==controls_pad
		var hot: bool = _hot(r,tabs[n][1])
		draw_rect(r,CARD if selected or hot else INK)
		draw_line(r.position+Vector2(0,r.size.y),r.end,LINE,1.0,true)
		if selected: draw_rect(Rect2(r.position+Vector2(0,r.size.y-3),Vector2(r.size.x,3)),EMBER)
		_text(BOLD,r.get_center(),tabs[n][0],21,BONE if selected or hot else DIM)
	var keys := [["W A S D","Движение"],["ЛКМ","Зажать — раскрутка, отпустить — бросок"],["ПКМ / Q","Поймать чужое ядро / отменить раскрутку"],["Пробел / Shift","Рывок: по WASD или к курсору"],["E","Подтянуться к своему ядру"],["V","Камера ближе / дальше в больших боях"],["Esc","Пауза"],["F11","Полный экран"]]
	var pad_keys := [["LS","Движение: левый стик"],["RS","Прицел: правый стик"],["RT","Зажать — раскрутка, отпустить — бросок"],["RB","Поймать чужое ядро / отменить раскрутку"],["A","Рывок"],["LB","Подтянуться к своему ядру"],["Y","Камера ближе / дальше в больших боях"],["Start","Пауза"]]
	var items: Array = pad_keys if controls_pad else keys
	for n in items.size():
		var y := 177.0+n*48.5
		_keycap(Rect2(x+Vector2(0,y+4),Vector2(180,38)),items[n][0])
		_text(FONT,x+Vector2(214,y+24),items[n][1],21,BONE,1,wide-219)
		draw_line(x+Vector2(0,y+48),x+Vector2(wide,y+48),LINE,1.0,true)
	if controls_pad: _text(FONT,x+Vector2(0,589),"Обозначения кнопок Xbox",16,DIM,1,wide)
	_btn(Rect2(x+Vector2(0,614),Vector2(wide*0.34,59)),"Назад","back",false,23)
	_btn(Rect2(x+Vector2(wide*0.34+12,614),Vector2(wide*0.66-12,59)),"Тренироваться","drill",true,26)

func _switch(r: Rect2,action: String,on: bool) -> void:
	areas.append([r,action])
	var hot := _hot(r,action)
	var pill := Rect2(r.end-Vector2(58,r.size.y/2+14),Vector2(54,28))
	var bg := EMBER if on else STEEL
	if down==action: bg=bg.darkened(0.22)
	draw_rect(Rect2(pill.position+Vector2(14,0),Vector2(26,28)),bg)
	draw_circle(pill.position+Vector2(14,14),14,bg,true,-1,true)
	draw_circle(pill.position+Vector2(40,14),14,bg,true,-1,true)
	draw_circle(pill.position+Vector2(40 if on else 14,14),10,BONE if on or hot else DIM,true,-1,true)
	_text(FONT,r.position+Vector2(7,r.size.y/2),"Вкл" if on else "Выкл",17,BONE if on else DIM,1)

func _setting_tab(r: Rect2,label: String,key: String) -> void:
	var action := "settings_tab_"+key
	areas.append([r,action])
	var selected := settings_tab==key
	var hot := _hot(r,action)
	if selected or hot: draw_rect(r,CARD)
	draw_line(r.position+Vector2(0,r.size.y),r.end,LINE,1.0,true)
	if selected: draw_rect(Rect2(r.position+Vector2(0,r.size.y-3),Vector2(r.size.x,3)),EMBER)
	_text(BOLD,r.get_center(),label,21,BONE if selected or hot else DIM)

func _segment(r: Rect2,label: String,action: String,selected: bool,dimmed := false) -> void:
	areas.append([r,action])
	var hot := _hot(r,action)
	var c := STEEL if selected or hot else CARD
	if down==action: c=c.darkened(0.15)
	draw_rect(r,c)
	draw_rect(r,EMBER if selected else LINE,false,1.5 if selected else 1.0)
	if selected: draw_rect(Rect2(r.position,Vector2(3,r.size.y)),EMBER)
	_text(BOLD,r.get_center(),label,19,DIM if dimmed and not hot else BONE if selected or hot else DIM,0,r.size.x-14)

func _audio_volume(at: Vector2,w: float,title: String,kind: String,on: bool,value: int) -> void:
	_text(BOLD,at+Vector2(0,17),title,25,BONE,1,w-160)
	_switch(Rect2(at+Vector2(w-142,-8),Vector2(142,58)),"opt_"+kind+"_on",on)
	_text(FONT,at+Vector2(0,58),"Громкость",18,DIM,1)
	var sw := (w-24)/4.0
	for n in VOLUME_LEVELS.size():
		var amount: int=VOLUME_LEVELS[n]
		_segment(Rect2(at+Vector2(n*(sw+8),80),Vector2(sw,49)),"%d%%"%amount,"volume_"+kind+"_"+str(amount),value==amount,not on)
	draw_line(at+Vector2(0,151),at+Vector2(w,151),LINE,1.0,true)

func _setting_row(at: Vector2,w: float,title: String,detail: String,key: String,on: bool) -> void:
	_text(BOLD,at+Vector2(0,21),title,23,BONE,1,w-164)
	_text(FONT,at+Vector2(0,50),detail,17,DIM,1,w-164)
	_switch(Rect2(at+Vector2(w-142,6),Vector2(142,61)),"opt_"+key,on)
	draw_line(at+Vector2(0,79),at+Vector2(w,79),LINE,1.0,true)

func _settings(o: Vector2, w: float) -> void:
	_subhead(o,w,"Настройки","Бой на паузе" if settings_return=="pause" else "")
	var wide := minf(w,850.0)
	var x := o+Vector2((w-wide)/2,0)
	var desktop := _desktop_settings()
	var tabs := [["Звук","audio"],["Экран","display"],["Игра","play"]] if desktop else [["Звук","audio"],["Игра","play"]]
	if settings_tab=="display" and not desktop: settings_tab="audio"
	var tw := (wide-8.0*(tabs.size()-1))/float(tabs.size())
	for n in tabs.size(): _setting_tab(Rect2(x+Vector2(n*(tw+8),121),Vector2(tw,42)),tabs[n][0],tabs[n][1])
	match settings_tab:
		"audio":
			if desktop:
				_audio_volume(x+Vector2(0,204),wide,"Звуковые эффекты","sfx",sfx_on,sfx_level)
				_audio_volume(x+Vector2(0,384),wide,"Музыка","music",music_on,music_level)
			else:
				_setting_row(x+Vector2(0,205),wide,"Звуковые эффекты","Звуки ядра, цепи и ударов","sfx_on",sfx_on)
				_setting_row(x+Vector2(0,315),wide,"Музыка","Музыкальное сопровождение","music_on",music_on)
		"display":
			_text(BOLD,x+Vector2(0,201),"Режим экрана",23,BONE,1,wide)
			var half := (wide-8.0)/2.0
			_segment(Rect2(x+Vector2(0,223),Vector2(half,49)),"Оконный","fullscreen_0",not fullscreen)
			_segment(Rect2(x+Vector2(half+8,223),Vector2(half,49)),"Полный экран","fullscreen_1",fullscreen)
			_text(BOLD,x+Vector2(0,311),"Лимит кадров",23,BONE,1,wide)
			var third := (wide-16.0)/3.0
			for n in FPS_LEVELS.size():
				var cap: int=FPS_LEVELS[n]
				_segment(Rect2(x+Vector2(n*(third+8),333),Vector2(third,49)),"%d FPS"%cap if cap>0 else "Без лимита","fps_"+str(cap),fps_limit==cap)
			_text(BOLD,x+Vector2(0,421),"Камера в больших боях",23,BONE,1,wide)
			_text(FONT,x+Vector2(wide,421),"При старте боя",17,DIM,2,wide*0.34)
			_segment(Rect2(x+Vector2(0,443),Vector2(half,49)),"Крупный план","camera_1",camera_close)
			_segment(Rect2(x+Vector2(half+8,443),Vector2(half,49)),"Вся арена","camera_0",not camera_close)
			_setting_row(x+Vector2(0,511),wide,"Спокойные эффекты","Меньше вспышек, статичное меню","calm",calm)
		_:
			_setting_row(x+Vector2(0,205),wide,"Подсказки в бою","Напоминания о приёмах","tips",tips)
			_setting_row(x+Vector2(0,315),wide,"Помощь при прицеливании","Только для сенсорного управления","assist",assist)
			if not desktop: _setting_row(x+Vector2(0,425),wide,"Мягкая камера","Меньше тряски, статичное меню","calm",calm)
	_btn(Rect2(x+Vector2(0,614),Vector2(wide,59)),"К паузе" if settings_return=="pause" else "Назад","back",false,23)

func _gift_lines(rank: int) -> PackedStringArray:
	var original := WeightLadder.gift(rank)
	if original.is_empty(): return PackedStringArray(["Начальный ранг"])
	var rows := original.split(", ",false)
	for n in rows.size():
		var line := rows[n]
		if not line.is_empty(): rows[n]=line.substr(0,1).to_upper()+line.substr(1)
	return rows

func _rank_milestone(r: Rect2,rank_id: int,current: int) -> void:
	var now := rank_id==current
	var earned := rank_id<current
	if now:
		draw_rect(r,STEEL)
		draw_rect(Rect2(r.position,Vector2(3,r.size.y)),EMBER)
	else: draw_line(r.position+Vector2(0,r.size.y),r.end,LINE,1.0,true)
	var mark := r.position+Vector2(12,15)
	if now: draw_circle(mark,4.2,EMBER,true,-1,true)
	elif earned:
		draw_line(mark+Vector2(-5,0),mark+Vector2(-1,4),BONE,1.8,true)
		draw_line(mark+Vector2(-1,4),mark+Vector2(5,-4),BONE,1.8,true)
	else: draw_circle(mark,4,Color("8b7e6e"),false,1.2,true)
	var style := BONE if now or earned else DIM
	_text(BOLD,r.position+Vector2(25,15),WeightLadder.RANKS[rank_id][0],19,style,1,r.size.x-74)
	_text(FONT,r.end-Vector2(8,r.size.y-15),str(WeightLadder.RANKS[rank_id][1]),16,style,2,50)
	var gift := _gift_lines(rank_id)
	for n in gift.size():
		_text(FONT,r.position+Vector2(25,38+n*18),gift[n],15,DIM if not now else BONE,1,r.size.x-31)

func _league(o: Vector2,w: float) -> void:
	# Five original trophies in full colour, ten real milestones. Only status and
	# framing change; future art must remain recognisable and worth earning.
	_subhead(o,w,"Моя лига","Боёв %d · Побед %d · Серия %d"%[ladder.fights,ladder.wins,ladder.streak])
	var wide := minf(w,1192.0)
	var x := o+Vector2((w-wide)/2,0)
	var rank := ladder.rank
	var league := WeightLadder.league(rank)
	var step := wide/5.0
	# Original cups have clean silhouettes. Use an open cabinet instead of
	# five boxed cards, and a discreet red stand for the current league.
	for n in 5:
		var center := x+Vector2(step*(n+0.5),218)
		if n==league:
			draw_circle(center,84,Color("30201a"),true,-1,true)
			draw_arc(center,85,-PI*0.88,PI*0.76,58,EMBER,1.8,true)
		_cup(n,center,178 if n==league else 160)
		if n==league: draw_rect(Rect2(center+Vector2(-60,88),Vector2(120,4)),EMBER)
		_text(BOLD,center+Vector2(0,112),WeightLadder.LEAGUES[n],21,BONE,0,step-12)
		var status := "Твоя лига" if n==league else "Получена" if n<league else "Закрыта до %d очков"%WeightLadder.RANKS[n*2][1]
		_text(FONT,center+Vector2(0,141),status,16,HOT if n==league else BONE if n<league else DIM,0,step-12)
		# No faded trophy images: locked state is communicated with text/marks.
		var line_x := x.x+n*step+8
		draw_line(Vector2(line_x,o.y+378),Vector2(line_x+step-16,o.y+378),EMBER if n==league else LINE,1.2,true)
		for k in 2:
			var id := n*2+k
			_rank_milestone(Rect2(x+Vector2(n*step+8,388+k*72),Vector2(step-16,67)),id,rank)
	# Current rank progress only once, with exact point threshold.
	var hi := ladder.top()
	var lo := ladder.floor_()
	var pct := clampf((ladder.points-lo)/float(hi-lo),0,1) if hi>0 else 1.0
	_text(BOLD,x+Vector2(0,557),"Твой ранг: "+WeightLadder.RANKS[rank][0],23,BONE,1,wide*0.63)
	_text(FONT,x+Vector2(wide,557),"%d / %d очков"%[ladder.points,hi] if hi>0 else "%d очков · высший ранг"%ladder.points,19,BONE,2,wide*0.35)
	var bar := Rect2(x+Vector2(0,580),Vector2(wide,6))
	draw_rect(bar,LINE)
	if pct>0: draw_rect(Rect2(bar.position,Vector2(bar.size.x*pct,bar.size.y)),EMBER)
	_text(FONT,x+Vector2(0,603),"Ранг не теряется",16,DIM,1,wide)
	_btn(Rect2(x+Vector2(0,626),Vector2(wide,52)),"К итогам" if league_return=="result" else "Назад","back",false,23)

func _choice(r: Rect2, title: String, detail: String, action: String, selected: bool, enabled := true) -> void:
	if enabled: areas.append([r,action])
	var hot := enabled and (_hot(r,action) or down==action)
	draw_rect(r,STEEL if selected or hot else CARD if enabled else Color("191715"))
	draw_rect(r,EMBER if selected else LINE if enabled else Color("302923"),false,1.5 if selected else 1.0)
	if selected: draw_rect(Rect2(r.position,Vector2(4,r.size.y)),EMBER)
	_text(BOLD,r.position+Vector2(13,r.size.y*0.34),title,22,BONE if enabled else Color("817569"),1,r.size.x-26)
	_text(FONT,r.position+Vector2(13,r.size.y*0.73),detail,16,DIM if enabled else Color("817569"),1,r.size.x-26)

func _subhead(o: Vector2,w: float,title: String,detail: String) -> void:
	_brand_mark(o+Vector2(18,54),36,EMBER)
	_text(BOLD,o+Vector2(50,54),title,41,BONE,1,w*0.63-50)
	_text(FONT,o+Vector2(w,57),detail,18,DIM,2,w*0.34)
	draw_line(o+Vector2(0,100),o+Vector2(w,100),LINE,1.0,true)

func _duel_setup(o: Vector2,w: float) -> void:
	_subhead(o,w,"Дуэль","Ранг не меняется")
	var left := minf(w*0.45,480.0)
	var gap := 54.0
	var x := o+Vector2(0,0)
	_text(BOLD,x+Vector2(0,153),"До двух побед",44,BONE,1,left)
	_text(FONT,x+Vector2(0,198),"Один на один · без усилений",22,DIM,1,left)
	_text(FONT,x+Vector2(0,254),"Сила бота",21,BONE,1)
	var bw := (left-16)/3.0
	for n in 3:
		_choice(Rect2(x+Vector2(n*(bw+8),280),Vector2(bw,83)),["Обычный","Сильный","Чемпион"][n],["Медленный ответ","Быстрый ответ","Ловит промахи"][n],"difficulty_"+str(n),power==n)
	var record: Dictionary = duel_record[power]
	_text(FONT,x+Vector2(0,404),"Личный счёт",18,DIM,1,left)
	_text(BOLD,x+Vector2(0,436),"%d / %d" % [record.wins,record.played] if record.played>0 else "Пока нет матчей",28,BONE,1,left)
	if record.played>0: _text(FONT,x+Vector2(left,437),"Лучшая серия %d"%record.best,17,DIM,2,left/2)
	_btn(Rect2(x+Vector2(0,486),Vector2(left,72)),"Начать дуэль","duel",true,28)
	_btn(Rect2(x+Vector2(0,582),Vector2(left*0.39,53)),"Назад","back",false,21)
	_btn(Rect2(x+Vector2(left*0.39+8,582),Vector2(left*0.61-8,53)),"Тренажёр перехвата","precision_drill",false,19)
	var right := Rect2(o+Vector2(left+gap,116),Vector2(w-left-gap,480))
	_hero_art(right,0,false)

func _match_setup(o: Vector2, w: float) -> void:
	if tour<0 or tour>=TOUR.size() or (tour>0 and not ladder.has_arena(tour-1)): tour=0
	var ring_mode := screen == "edge"
	_subhead(o,w,"Выбей с арены" if ring_mode else "Свободный бой","Ранг не меняется")
	var left := w*0.43
	var x := o+Vector2(left+44,0)
	var rw := w-left-44
	var image_index := ladder.arena if tour == 0 else tour-1
	_text(BOLD,o+Vector2(0,145),"По очереди" if tour==0 else WeightLadder.ARENAS[image_index],34,BONE,1,left)
	_text(FONT,o+Vector2(0,184),"Четверо, без бортов" if ring_mode else "Восемь бойцов, каждый за себя",20,DIM,1,left)
	_hero_art(Rect2(o+Vector2(0,198),Vector2(left,365)),image_index,not ring_mode,ring_mode)
	_text(FONT,x+Vector2(0,146),"Сила соперников",20,BONE,1)
	var bw := (rw-16)/3.0
	for n in 3:
		_choice(Rect2(x+Vector2(n*(bw+8),172),Vector2(bw,75)),POWER[n].capitalize(),["Медленный ответ","Быстрый ответ","Ловят промахи"][n],"difficulty_"+str(n),power==n)
	_text(FONT,x+Vector2(0,284),"Арена",20,BONE,1)
	var aw := (rw-10)/2.0
	for n in TOUR.size():
		var unlocked := n == 0 or ladder.has_arena(n-1)
		var label: String = "По очереди" if n==0 else WeightLadder.ARENAS[n-1]
		var detail: String = "Доступные арены" if n==0 else "Доступна" if unlocked else "Ранг %d" % (WeightLadder.rank_of("arena",n-1)+1)
		_choice(Rect2(x+Vector2((n%2)*(aw+10),310+(n/2)*73),Vector2(aw,64)),label,detail,"arena_"+str(n),tour==n,unlocked)
	_btn(Rect2(o+Vector2(0,613),Vector2(left,61)),"Назад","back",false,23)
	if ring_mode: _btn(Rect2(x+Vector2(0,538),Vector2(rw,57)),"Тренировка","drill_edge",false,24)
	_btn(Rect2(x+Vector2(0,613),Vector2(rw,61)),"Начать бой","play_"+screen,true,28)

func _draw() -> void:
	var start_usec := Time.get_ticks_usec() if audit_draw_time else 0
	areas.clear()
	if audit_text: text_bounds.clear()
	if screen == "" or ladder == null: return
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.83 if screen == "pause" else 1.0))
	var pad := 44.0 + maxf(0, (s.x - 1380) / 2)       # на широком телефоне отступ от выреза
	var o := Vector2(pad, (s.y - 720) / 2)
	var w := s.x - pad * 2
	var half := minf(500, w * 0.42)
	match screen:
		"home": _home()
		"settings": _settings(o,w)
		"controls": _controls(o,w)
		"league": _league(o,w)
		"rivals":
			_text(BOLD, o+Vector2(0,110), "Соперники", 51, BONE, 1, half)
			_rank(o+Vector2(0,196),half,ladder.points,ladder.rank)
			_road(o+Vector2(0,424),half)
			_btn(Rect2(o+Vector2(0,560),Vector2(half,108)), "Назад", "back")
			_next(Rect2(o + Vector2(half + 44, 52), Vector2(w - half - 44, 616)), "В бой")
		"result": _result(o, w, half)
		"looks": _looks(o, w)
		"free", "edge": _match_setup(o,w)
		"duel_setup": _duel_setup(o,w)
		"lab": _lab(o, w)
		"exit":
			var modal := Rect2(s.x/2-275,o.y+174,550,348)
			draw_rect(modal,CARD)
			draw_rect(Rect2(modal.position,Vector2(550,4)),EMBER)
			_text(BOLD,Vector2(s.x/2,o.y+238),"Выйти из игры?",41,BONE)
			_btn(Rect2(s.x/2-225,o.y+347,450,63),"Остаться","back",true,26)
			_btn(Rect2(s.x/2-225,o.y+424,450,51),"Выйти","exit_confirm",false,23)
		"pause":
			var modal := Rect2(s.x/2-290,o.y+118,580,478)
			draw_rect(modal,Color(INK,0.98))
			draw_rect(modal,LINE,false,1)
			draw_rect(Rect2(modal.position,Vector2(580,3)),EMBER)
			_text(BOLD,Vector2(s.x/2,o.y+180),"Пауза",59,BONE)
			var r := Rect2(s.x/2-230,o.y+247,460,74)
			_btn(r,"Продолжить","resume",true,31)
			_btn(Rect2(r.position+Vector2(0,88),Vector2(460,63)),"Настройки","settings",false,25)
			if mode==0:
				_btn(Rect2(r.position+Vector2(0,165),Vector2(224,65)),"Заново","retry_practice",false,25)
				_btn(Rect2(r.position+Vector2(236,165),Vector2(224,65)),"В меню","quit",false,25)
			else:
				_btn(Rect2(r.position+Vector2(0,165),Vector2(460,65)),"Завершить бой: %d-е место" % maxi(2,hud.sim.players.filter(func(q):return q.alive).size()) if mode==1 and hud.sim!=null else ("В мастерскую" if mode==3 else "В меню"),"quit",false,25)
			_text(FONT,Vector2(s.x/2,o.y+536),"B / Start — продолжить" if menu_joypad else "Esc — продолжить",17,DIM)

	if keyboard_action != "":
		for a: Array in areas:
			if a[1] == keyboard_action:
				draw_rect(a[0].grow(3),BONE,false,2.4)
				break
	if screen in ["home","free","edge","duel_setup"]:
		var hint := "Стик / крестовина · A выбрать" if menu_joypad else "Tab / стрелки · Enter выбрать"
		if screen!="home": hint+=" · B назад" if menu_joypad else " · Esc назад"
		_text(FONT,Vector2(s.x/2,o.y+703),hint,13,DIM,0,s.x-50)
	if audit_draw_time: draw_samples_usec.append(Time.get_ticks_usec()-start_usec)

## Мастерская: всё открыто, очки и рекорды игрока не меняются.
func _lab(o: Vector2, w: float) -> void:
	_text(BOLD, o + Vector2(0, 62), "Мастерская", 56, BONE, 1)
	_text(FONT, o + Vector2(w, 62), "Открыто всё. Твой настоящий ранг не меняется", 22, DIM, 2)
	var left := 360.0
	draw_rect(Rect2(o + Vector2(0, 112), Vector2(left, 440)), CARD)
	_cup(lab.league, o + Vector2(left / 2, 252), 250)
	_text(BOLD, o + Vector2(left / 2, 404), WeightLadder.LEAGUES[lab.league], 27, BONE, 0, left - 24)
	_text(FONT, o + Vector2(left / 2, 438), "Сила соперников: %d из 100" % int(WeightLadder.RANKS[lab.league * 2 + 1][2] * 100), 20, DIM)
	_btn(Rect2(o + Vector2(16, 468), Vector2(left - 32, 68)), "Другая лига", "lab_league", false, 24)
	var x := left + 32
	var rows := [
		["Арена", WeightLadder.ARENAS[lab.arena], "lab_arena"], ["Боец на старте", BUILD[lab.forge], "lab_forge"],
		["Бессмертие", "включено" if lab.god else "выключено", "lab_god"], ["Счётчик кадров", "включён" if lab.meter else "выключен", "lab_meter"], ["Бой", ["8 бойцов", "«Выбей с арены»", "4 бойца и стены"][lab.ring], "lab_ring"]]
	for i in rows.size():
		var y := 112.0 + i * 90
		_text(FONT, o + Vector2(x, y + 40), rows[i][0], 25, DIM, 1)
		_btn(Rect2(o + Vector2(x + 250, y + 4), Vector2(w - x - 250, 74)), rows[i][1], rows[i][2], false, 27)
	var bw := (left - 12) / 2
	_btn(Rect2(o + Vector2(0, 590), Vector2(bw, 78)), "Выйти", "lab_out", false, 24)
	_btn(Rect2(o + Vector2(bw + 12, 590), Vector2(bw, 78)), "Меню лиги", "home", false, 24)
	_btn(Rect2(o + Vector2(x, 590), Vector2(w - x, 78)), "В бой", "play_lab", true, 36)

## Current rank: the actual original league trophy, not a generic numeral tile.
func _rank(at: Vector2, w: float, pts: float, rank: int, flash := 0.0, link := false) -> void:
	if link:
		var r:=Rect2(at-Vector2(4,4),Vector2(w+8,206))
		areas.append([r,"league"])
		var k:=_hover_amount("league")
		if k>0.001:draw_rect(r,Color(CARD,k*0.72))
		_chevron(at+Vector2(w-10,23),7,DIM.lerp(EMBER,k))
	var n := WeightLadder.league(rank)
	if flash>0: draw_arc(at+Vector2(56,57),56,-PI/2,PI*1.5,48,Color(EMBER,flash),3.0,true)
	_cup(n,at+Vector2(55,56),102)
	_text(FONT,at+Vector2(126,23),WeightLadder.LEAGUES[n],20,DIM,1,w-126-(26 if link else 0))
	_text(BOLD,at+Vector2(126,58),WeightLadder.RANKS[rank][0],37,BONE,1,w-126)
	var lo: int = WeightLadder.RANKS[rank][1]
	var hi: int = WeightLadder.RANKS[rank+1][1] if rank+1<WeightLadder.RANKS.size() else -1
	_text(FONT,at+Vector2(126,97),"Ранг %d / %d"%[rank+1,WeightLadder.RANKS.size()],18,DIM,1)
	_text(FONT,at+Vector2(w,97),"%d / %d"%[int(pts),hi] if hi>0 else "%d очков" % int(pts),18,BONE,2)
	var bar := Rect2(at+Vector2(0,131),Vector2(w,6))
	draw_rect(bar,LINE)
	var part := clampf((pts-lo)/float(hi-lo),0,1) if hi>0 else 1.0
	if part>0: draw_rect(Rect2(bar.position,Vector2(bar.size.x*part,bar.size.y)),EMBER)
	if hi>0:
		_text(FONT,at+Vector2(0,160),"Осталось очков",18,DIM,1,w-85)
		_text(BOLD,at+Vector2(w,160),"%d" % maxi(0,hi-int(pts)),21,HOT,2)
		var gift := WeightLadder.gift(rank+1)
		_text(FONT,at+Vector2(0,190),"Откроется: "+gift if not gift.is_empty() else "Следующий ранг: "+WeightLadder.RANKS[rank+1][0],19,BONE,1,w)
	else:
		_text(FONT,at+Vector2(0,168),"Высший ранг",20,BONE,1,w)

## Five original trophies and threshold positions. The progression is visual.
func _road(at: Vector2, w: float) -> void:
	var step := w/5.0
	var now := WeightLadder.league(ladder.rank)
	var beam := Rect2(at+Vector2(step/2,44),Vector2(step*4,3))
	draw_rect(beam,LINE)
	if now>0: draw_rect(Rect2(beam.position,Vector2(step*now,3)),EMBER)
	for n in 5:
		var c := at+Vector2(step*(n+0.5),44)
		draw_circle(c,31,Color("37231d") if n==now else INK,true,-1,true)
		if n==now: draw_arc(c,31,0,TAU,40,EMBER,1.5,true)
		_cup(n,c,62)
		_text(FONT,c+Vector2(0,48),str(WeightLadder.RANKS[n*2][1]),17,BONE if n==now else DIM)

## The named opponents, using their original approved portrait sheet.
func _next(r: Rect2, go_: String) -> void:
	_text(FONT,r.position+Vector2(0,20),"Следующие соперники",21,BONE,1,r.size.x*0.63)
	_text(FONT,r.position+Vector2(r.size.x,20),WeightLadder.ARENAS[ladder.arena],19,DIM,2,r.size.x*0.34)
	for n in 3:
		var i: int = ladder.next[n]
		var who: Dictionary = WeightLadder.RIVALS[i]
		var foe := i==ladder.foe
		var row := Rect2(r.position+Vector2(0,50+n*145),Vector2(r.size.x,134))
		if foe:
			draw_rect(row,CARD)
			draw_rect(Rect2(row.position,Vector2(3,row.size.y)),EMBER)
		draw_line(row.position+Vector2(0,row.size.y),row.end,LINE,1.0,true)
		var face_size := 116.0
		var portrait := Rect2(row.position+Vector2(3,10),Vector2.ONE*face_size)
		draw_circle(portrait.get_center(),face_size*0.48,Color("2a201a"),true,-1,true)
		_face(i+1,portrait)
		_text(BOLD,row.position+Vector2(138,26),who.name,27,BONE,1,row.size.x*0.54)
		if foe: _text(FONT,row.end-Vector2(13,108),"Реванш +%d"%WeightLadder.REVENGE,16,HOT,2,row.size.x*0.31)
		_para(FONT,Rect2(row.position+Vector2(138,46),Vector2(row.size.x-153,47)),who.say,18,DIM,HORIZONTAL_ALIGNMENT_LEFT,2)
		var got: int=ladder.taken[i]
		_text(FONT,row.position+Vector2(138,101),"Шлем получен" if got>=WeightLadder.TROPHY else "До шлема: %d/%d"%[got,WeightLadder.TROPHY],17,BONE if got>=WeightLadder.TROPHY else DIM,1,row.size.x-153)
		if got<WeightLadder.TROPHY:
			for k in WeightLadder.TROPHY:
				draw_rect(Rect2(row.position+Vector2(138+k*24,117),Vector2(20,4)),EMBER if k<got else LINE)
	_text(FONT,r.position+Vector2(0,504),"И ещё четверо бойцов",17,DIM,1,r.size.x)
	_btn(Rect2(r.position+Vector2(0,531),Vector2(r.size.x,85)),"Реванш" if ladder.foe>=0 and screen=="result" else go_,"fight",true,32)

func _stats_strip(at: Vector2,w: float,items: Array,big := true) -> void:
	if items.is_empty(): return
	var step := w/float(items.size())
	for n in items.size():
		var p := at+Vector2(step*n,0)
		if n>0: draw_line(p-Vector2(18,5),p+Vector2(-18,79 if big else 62),LINE,1.0,true)
		_text(FONT,p+Vector2(0,8),items[n][0],18,DIM,1,step-24)
		_text(BOLD,p+Vector2(0,55 if big else 45),str(items[n][1]),43 if big else 29,BONE,1,step-24)

func _result(o: Vector2, w: float, half: float) -> void:
	if mode!=1 or won.is_empty():
		_subhead(o,w,"Итоги боя","Без изменения ранга" if mode!=3 else "Мастерская")
		var show_w := minf(w,960.0)
		var x := o+Vector2((w-show_w)/2,0)
		var victory := head.begins_with("Победа")
		_text(BOLD,x+Vector2(0,169),head,62,BONE,1,show_w)
		draw_rect(Rect2(x+Vector2(0,216),Vector2(92,4)),EMBER if victory else LINE)
		var advice := ""
		var plain: Array[String]=[]
		for row in lines:
			if row.begins_with("Совет:"):
				advice=row.trim_prefix("Совет:").strip_edges()
				if not advice.is_empty(): advice=advice.substr(0,1).to_upper()+advice.substr(1)
			else: plain.append(row)
		var advice_y := 476.0
		if not match_stats.is_empty():
			# A hit is not a unique throw, so we deliberately show raw counts rather
			# than a fabricated accuracy percentage. The player can review the replay.
			var m := match_stats
			var primary := [["Попадания / броски","%d / %d"%[int(m.get("hits",0)),int(m.get("throws",0))]],
				["Выбито",int(m.get("kills",0))] if mode!=4 else ["Раунды",int(m.get("rounds",0))],
				["Перехваты / попытки","%d / %d"%[int(m.get("catches",0)),int(m.get("tries",0))]] if m.has("tries") else ["Перехваты",int(m.get("catches",0))]]
			_stats_strip(x+Vector2(0,251),show_w,primary,true)
			draw_line(x+Vector2(0,343),x+Vector2(show_w,343),LINE,1.0,true)
			var secondary := [["Уклонения",int(m.get("dodges",0))]]
			if not edge: secondary.append(["Точные перехваты",int(m.get("precise",0))])
			if edge:
				secondary.append(["Спасения",int(m.get("saves",0))])
				secondary.append(["Падения",int(m.get("fell",0))])
			elif mode!=4: secondary.append(["Ящиков разбито",int(m.get("crates",0))])
			_stats_strip(x+Vector2(0,365),show_w,secondary,false)
			if mode==3 and not hud.meter.is_empty(): _text(FONT,x+Vector2(0,449),hud.meter,16,DIM,1,show_w)
		else:
			# Historical manual result callers and tutorial screens still work.
			for n in plain.size():
				var y := 263.0+n*46.0
				_text(FONT,x+Vector2(0,y),plain[n],24,BONE,1,show_w)
				draw_line(x+Vector2(0,y+24),x+Vector2(show_w,y+24),LINE,1.0,true)
			advice_y=maxf(452.0,263.0+plain.size()*46.0+12.0)
		if not advice.is_empty():
			draw_rect(Rect2(x+Vector2(0,advice_y-12),Vector2(3,58)),EMBER)
			_text(BOLD,x+Vector2(17,advice_y),"На следующий бой",18,DIM,1,show_w-17)
			_para(FONT,Rect2(x+Vector2(17,advice_y+17),Vector2(show_w-17,47)),advice,21,BONE,HORIZONTAL_ALIGNMENT_LEFT,2)
		var bottom_left := 240.0
		_btn(Rect2(o+Vector2(0,590),Vector2(bottom_left,78)),"В мастерскую" if mode==3 else "В меню","lab" if mode==3 else "home",false,26)
		var replay_width := 230.0 if replay_ready else 0.0
		if replay_ready:
			_btn(Rect2(o+Vector2(bottom_left+12,590),Vector2(replay_width,78)),"Повтор боя","replay",false,25)
		var action_x := bottom_left+12+(replay_width+12 if replay_ready else 0.0)
		_btn(Rect2(o+Vector2(action_x,590),Vector2(w-action_x,78)),"Ещё бой" if mode>=2 else "В бой",{2:"play_edge" if edge else "play_free",3:"play_lab",4:"duel"}.get(mode,"fight"),true,34)
		return
	var has_metrics := not match_stats.is_empty()
	var delta:=int(won.to)-int(won.from)
	var total:=0
	for row in won.rows:total+=int(row[1])
	_text(BOLD,o+Vector2(0,64 if has_metrics else 74),head,52 if has_metrics else 56,BONE,1,half*0.62)
	_text(BOLD,o+Vector2(half,63 if has_metrics else 74),("+%d очков"%delta) if delta>0 else "%d очков"%delta,27,HOT if delta>0 else DIM,2,half*0.34)
	if total!=delta:
		_text(FONT,o+Vector2(half,88 if has_metrics else 101),"Ранг защищён",15,DIM,2,half*0.36)
	if has_metrics:
		_text(FONT,o+Vector2(0,111),"Попадания %d / броски %d  ·  точные перехваты %d" % [int(match_stats.get("hits",0)),int(match_stats.get("throws",0)),int(match_stats.get("precise",0))],16,DIM,1,half)
	var y := 151.0 if has_metrics else 134.0
	var edge := half
	var result_t:=3.8 if calm else t
	for i in won.rows.size():                         # строки очков выезжают по одной
		var k := clampf((result_t - 0.25 - i * 0.22) * 5.0, 0, 1)
		if k <= 0: continue
		var v: int = won.rows[i][1]
		_text(FONT, o + Vector2(0, y + i * 36), won.rows[i][0], 25, Color(DIM, k), 1, edge - 60)
		_text(BOLD, o + Vector2(edge, y + i * 36), ("+%d" if v >= 0 else "%d") % v, 27, Color(BONE if v > 0 else DIM,k), 2)
	var from: float = 0.4 + won.rows.size() * 0.22
	var part := smoothstep(0, 1, clampf((result_t - from) / 0.9, 0, 1))
	var pts := lerpf(won.from, won.to, part)
	var rank: int = won.rank_from
	while rank < won.rank_to and pts >= WeightLadder.RANKS[rank + 1][1]: rank += 1
	if rank > won.rank_from and rang != rank:
		rang = rank
		up_at = t
		bell.call("win")
	_rank(o + Vector2(0, 306), half, pts, rank, clampf(1.0 - (t - up_at) / 0.8, 0, 1) if rang > 0 and not calm else 0.0,true)
	if rang > 0:
		var r := Rect2(o + Vector2(0, 514), Vector2(half, 62))
		_slab(r, Color("7a2f16"))
		var up := WeightLadder.league(rang)
		_text(BOLD, r.position + Vector2(18, 20), WeightLadder.LEAGUES[up] + "!" if up > WeightLadder.league(won.rank_from) else "Новый ранг!", 24, BONE, 1, half - 36)
		_text(FONT, r.position + Vector2(18, 45), "Открыто: " + WeightLadder.gift(rang), 20, BONE, 1, half - 36)
	elif not won.helms.is_empty():
		var i: int = won.helms[0]
		var r := Rect2(o + Vector2(0, 514), Vector2(half, 62))
		_slab(r, Color("4d3a1c"))
		_text(BOLD, r.position + Vector2(18, 30), "Твой трофей: шлем «%s»" % WeightLadder.RIVALS[i].name, 23, BONE, 1, half - 36)
	elif won.foe >= 0 and won.foe != won.was: _text(FONT, o + Vector2(0, 544), "%s ждёт реванша" % WeightLadder.RIVALS[won.foe].name, 24, HOT, 1, half)
	var actions := [["Доспехи","looks"],["В меню","home"]]
	if replay_ready: actions.insert(1,["Повтор боя","replay"])
	var bw := (half-12.0*(actions.size()-1))/float(actions.size())
	for n in actions.size():
		_btn(Rect2(o+Vector2(n*(bw+12),590),Vector2(bw,78)),actions[n][0],actions[n][1],false,22 if replay_ready else 25)
	_next(Rect2(o + Vector2(half + 44, 52), Vector2(w - half - 44, 616)), "Ещё бой")
	for line in lines:
		if line.begins_with("Совет:"):
			_text(FONT,o+Vector2(0,694),line,18,Color("e7b780"),1,w)
			break
var up_at := 0.0

func _looks(o: Vector2, w: float) -> void:
	_subhead(o,w,"Доспехи","Меняют только внешний вид")
	var left := minf(306.0,w*0.25)
	var cx := o.x+left*0.47
	var center := Vector2(cx,o.y+269)
	var radius := minf(101.0,left*0.36)
	# The original V14 portrait sheet is the approved visual identity. No large
	# top-down render here: the live kit sample below stays game-sized.
	draw_circle(center,radius,Color("a52b20"),true,-1,true)
	draw_arc(center,radius+5,-PI*0.82,PI*0.22,48,Color("cf4931"),1.6,true)
	var portrait_size := minf(211.0,left*0.77)
	var tones: Array[Color]=[Color.WHITE,Color(1.04,0.86,0.76),Color(1.07,1.00,0.75),Color(1.12,1.12,1.13),Color(1.18,1.05,0.71)]
	_face(ladder.helm,Rect2(center-Vector2.ONE*portrait_size/2.0,Vector2.ONE*portrait_size),tones[ladder.metal])
	_text(BOLD,Vector2(cx,o.y+145),"Твой боец",25,BONE,0,left-15)
	var sample := Vector2(cx-25,o.y+404)
	var z := 62.0
	var ball := sample+Vector2(56,10)
	_chain_line(sample,ball,BONE,2.4)
	_pic(WeightView.CORES[ladder.core],ball,z*0.88)
	_pic(WeightView.RIM,ball,z*0.88,0,WeightView.TEAM[0])
	_fighter(sample,z,ladder.helm,ladder.metal,-PI/2,WeightView.TEAM[0])
	var current := [["Шлем","Свой" if ladder.helm==0 else WeightLadder.RIVALS[ladder.helm-1].name],
		["Ядро",WeightLadder.CORES[ladder.core]],["Броня",WeightLadder.METALS[ladder.metal]]]
	for n in current.size():
		var y := o.y+456+n*45
		_text(FONT,Vector2(o.x,y),current[n][0],17,DIM,1,left*0.36)
		_text(BOLD,Vector2(o.x+left-20,y),current[n][1],18,BONE,2,left*0.60)
		draw_line(Vector2(o.x,y+22),Vector2(o.x+left-20,y+22),LINE,1.0,true)
	_btn(Rect2(o+Vector2(0,614),Vector2(left-20,59)),"Назад","back",false,23)
	var x := left+18
	var cw := (w-x+8)/9.0
	var rows := [["Шлемы · выбей соперника %d раз" % WeightLadder.TROPHY,"helm",WeightLadder.RIVALS.size()+1,123.0],
		["Ядра","core",WeightLadder.CORES.size(),305.0],["Материалы брони","metal",WeightLadder.METALS.size(),487.0]]
	for row: Array in rows:
		_text(BOLD,o+Vector2(x,row[3]+13),row[0],23,BONE,1,w-x)
		var wide: float = cw if row[1]=="helm" else (w-x+8)/5.0
		for i in row[2]:
			var r := Rect2(o+Vector2(x+i*wide,row[3]+34),Vector2(wide-8,130))
			var have: bool = ladder.call("has_"+row[1],i)
			var on: bool = ladder.get(row[1])==i
			var action: String = row[1]+str(i)
			var hover := have and (_hot(r,action))
			draw_rect(r,STEEL if on or hover else CARD if have else Color("191715"))
			if on:
				draw_rect(r,EMBER,false,1.8)
				draw_rect(Rect2(r.position,Vector2(r.size.x,3)),EMBER)
			elif hover: draw_rect(r,LINE,false,1.0)
			if have: areas.append([r,action])
			var at := r.position+Vector2(r.size.x/2,47 if not have else 53)
			var dark := Color.WHITE if have else Color(0.58,0.53,0.51)
			match row[1]:
				"helm": _pic(WeightView.HELMS[i],at,minf(120,r.size.x*1.18),-PI/2,WeightView.METAL[ladder.metal] if have else dark)
				"core": _pic(WeightView.CORES[i],at,115,0,dark)
				"metal":
					_pic(WeightView.BODY,at,98,-PI/2,WeightView.METAL[i] if have else dark)
					_pic(WeightView.HELMS[ladder.helm],at,98,-PI/2,WeightView.METAL[i] if have else dark)
			var name_ := ""
			var requirement := ""
			match row[1]:
				"helm":
					name_="Свой" if i==0 else WeightLadder.RIVALS[i-1].name
					if not have: requirement="%d / %d" % [ladder.taken[i-1],WeightLadder.TROPHY]
				"core":
					name_=WeightLadder.CORES[i]
					if not have: requirement="Ранг %d" % (WeightLadder.rank_of("core",i)+1)
				"metal":
					name_=WeightLadder.METALS[i]
					if not have: requirement="Ранг %d" % (WeightLadder.rank_of("metal",i)+1)
			_text(FONT,r.position+Vector2(r.size.x/2,109 if have else 91),name_,17,BONE if have else DIM,0,r.size.x-8)
			if not requirement.is_empty(): _text(FONT,r.position+Vector2(r.size.x/2,114),requirement,15,DIM,0,r.size.x-8)
