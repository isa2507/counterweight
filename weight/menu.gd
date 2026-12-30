class_name WeightMenu
extends Control
## Экраны вне боя: главный с лестницей, итог, доспехи, вольный бой, пауза. Рисуются целиком сами, кнопки - прямоугольники.

signal go(what: String)

## Цвета заставки: чёрная бумага, кость и красная печать.
const INK := Color("0e0c0b")
const BONE := Color("f4dfbc")
const DIM := Color("b3a184")
const EMBER := Color("d8240f")
const HOT := Color("ff4a2a")
const STEEL := Color("2a2420")
const CARD := Color("191513")
const VERSION := "14"            # и в project.godot, config/version: приложение сравнивает его с выложенной версией
const POWER := ["обычные", "сильные", "чемпионские"]
const TOUR := ["по очереди", "литейная", "котельная", "цех", "цепной док", "ледяная кузня"]
var ladder: WeightLadder
var hud: WeightHud
var faces: Texture2D
var wordmark: Texture2D
var cups: Texture2D
var seal: Texture2D
var cover: Texture2D
const OPTIONS := ["sfx_on", "music_on", "assist", "calm", "tips"]
var sfx_on := true
var music_on := true
var assist := true
var calm := false
var tips := true

func _settings_data(write: bool) -> void:
	var data := ConfigFile.new()
	var web := OS.has_feature("web")
	var path := "user://counterweight_settings.cfg"
	if write:
		for k in OPTIONS: data.set_value("menu",k,get(k))
		if web: JavaScriptBridge.eval("try { localStorage.setItem('cwPrefs', %s) } catch {}" % JSON.stringify(data.encode_to_text()),true)
		else: data.save(path)
		return
	if web:
		var raw = JavaScriptBridge.eval("(() => { try { return localStorage.getItem('cwPrefs') } catch {return null} })()", true)
		if not raw is String or data.parse(raw) != OK: return
	elif data.load(path) != OK: return
	for k in OPTIONS: set(k,bool(data.get_value("menu",k,get(k))))

var screen := ""                      # "", home, result, looks, free, pause
var mode := 1                         # чей это итог или пауза
var edge := false                     # и это был бой «Выбей с арены»
var head := ""                        # заголовок итога
var won := {}                         # итог лестницы из WeightLadder.result
var lines: PackedStringArray = []     # цифры боя
var t := 0.0                          # сколько экран открыт
var areas := []                       # [прямоугольник, что нажато]
var down := ""
var finger := 0                       # какой палец нажал: второй палец на экране не мешает
var power := 0                        # вольный бой: сила ботов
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
	visible = false

func open(s: String) -> void:
	screen = s
	slot = -1
	visible = true
	t = 0.0
	down = ""
	rang = -1
	queue_redraw()

func close() -> void:
	screen = ""
	visible = false

func _process(dt: float) -> void:
	if not visible: return
	t += dt
	if screen == "result" or t < 0.4: queue_redraw()

func _gui_input(e: InputEvent) -> void:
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
	bell.call("grab")
	if what.begins_with("helm"): ladder.helm = int(what.trim_prefix("helm"))
	elif what.begins_with("core"): ladder.core = int(what.trim_prefix("core"))
	elif what.begins_with("metal"): ladder.metal = int(what.trim_prefix("metal"))
	elif what == "power": power = (power + 1) % POWER.size()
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
	elif what.begins_with("opt_"):
		var key := what.trim_prefix("opt_")
		if key in OPTIONS:
			set(key,not get(key))
			_settings_data(true)
			queue_redraw()
	elif what in ["looks", "free", "edge", "settings", "rivals", "league"]: open(what)
	elif what == "back":
		if screen == "looks": ladder.save()
		open("home")
	else: go.emit(what)

# ---------- рисование ----------
func _text(f: Font, at: Vector2, s: String, size: int, col: Color, align := 0, wide := 0.0) -> void:
	if wide > 0:                                  # не влезает - мельче
		while size > 14 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide: size -= 1
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(f, at - Vector2([w / 2, 0.0, w][align], -size * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _para(f: Font, r: Rect2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, most := -1) -> void:
	draw_multiline_string(f, r.position + Vector2(0, f.get_ascent(size)), s, align, r.size.x, size, most, col)

func _slab(r: Rect2, col: Color, edge := Color.TRANSPARENT) -> void:
	draw_rect(r, col)
	if edge.a > 0: draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x, 5)), edge)

func _btn(r: Rect2, s: String, what: String, main := false, size := 28) -> void:
	areas.append([r, what])
	var c := EMBER if main else STEEL
	if down == what: c = c.darkened(0.2)
	_slab(r, c, Color("7c1208") if main else Color("120f0d"))
	if not main: draw_rect(r.grow(-1), Color(BONE, 0.16), false, 2)
	_text(hud.bold, r.get_center() - Vector2(0, 2), s, size, BONE, 0, r.size.x - 24)

func _pic(k: int, at: Vector2, size: float, rot := 0.0, col := Color.WHITE) -> void:      # size - сторона клетки поля на экране
	draw_set_transform(at, rot, Vector2(size, size))
	draw_texture_rect_region(hud.atlas, Rect2(-0.775, -0.775, 1.55, 1.55), Rect2((k % 7) * 320 + 5, (k / 7) * 320 + 5, 310, 310), col)
	draw_set_transform(Vector2.ZERO)

## Красный круг с заставки. inside - не вылезать за эту рамку.
func _seal(at: Vector2, radius: float, col := Color.WHITE, inside := Rect2()) -> void:
	var r := Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2)
	var q := r.intersection(inside) if inside.size.x > 0 else r
	if q.size.x <= 0 or q.size.y <= 0: return
	draw_texture_rect_region(seal, q, Rect2((q.position - r.position) / r.size * seal.get_size(), q.size / r.size * seal.get_size()), col)

func _face(i: int, r: Rect2, col := Color.WHITE) -> void:
	draw_texture_rect_region(faces, r, Rect2((i % 3) * 320 + 1, (i / 3) * 320 + 1, 318, 318), col)

## Кубок лиги. Ещё не взятый - тёмный силуэт.
func _cup(n: int, at: Vector2, size: float, have := true) -> void:
	draw_texture_rect_region(cups, Rect2(at - Vector2(size, size) / 2, Vector2(size, size)), Rect2(n * 256 + 1, 1, 254, 254), Color.WHITE if have else Color(0.20, 0.17, 0.19))

func _man(at: Vector2, size: float, helm: int, core: int, metal: int, turn := -PI / 2) -> void:
	var tint := WeightView.METAL[metal]
	_pic(WeightView.SHADOW, at + Vector2(0.10, 0.13) * size, size)
	var ball := at + Vector2(0.78, 0.26) * size
	_pic(WeightView.SHADOW, ball + Vector2(0.08, 0.1) * size, size * 0.72)
	for n in 5: draw_circle(at.lerp(ball, 0.36 + n * 0.11), size * 0.035, Color("4aa3ff").lightened(0.28 if n % 2 else 0.0), true, -1, true)
	_pic(WeightView.CORES[core], ball, size)
	for k in 3: _pic(WeightView.ARMOR, at, size, turn + PI + (k - 1) * 1.05, WeightView.TEAM[0])
	for s: float in [-0.31, 0.31]: _pic(WeightView.FIST, at + Vector2(0.23, s).rotated(turn) * size, size, turn, tint)
	_pic(WeightView.BODY, at, size, turn, tint)
	_pic(WeightView.HELMS[helm], at, size, turn, tint)
	_pic(WeightView.SLIT, at, size, turn, WeightView.TEAM[0].lightened(0.25))

# Сплошная обложка, одна основная команда. Остальные сведения открываются отдельно.
func _plate(r: Rect2, fill: Color, cut := 12.0) -> void:
	var a := r.position
	var b := r.end
	draw_colored_polygon(PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)]), fill)

func _chevron(at: Vector2, h: float, col: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-0.46, -1) * h, at + Vector2(0.46, 0) * h, at + Vector2(-0.46, 1) * h]), col, maxf(2.5, h * 0.27), true)

func _mode_link(r: Rect2, action: String, label: String) -> void:
	areas.append([r,action])
	_plate(r, Color("655647") if down == action else Color("77644e"), 10)
	_plate(r.grow(-1.5), Color("4a372b") if down == action else Color("201b17"), 9)
	var at := r.position + Vector2(36 if r.size.x > 250 else 28, r.size.y / 2)      # на узком экране значок ближе к краю
	if action == "free":
		for sign_ in [-1,1]:
			var d := Vector2(sign_, -1)
			draw_line(at - d * 14, at + d * 14, BONE, 4.0, true)
			draw_line(at - d * 9 - Vector2(6, 6 * sign_), at - d * 9 + Vector2(6, 6 * sign_), BONE, 3.0, true)
	elif action == "edge":                             # плита над провалом и тот, кто с неё летит
		draw_rect(Rect2(at + Vector2(-17, -13), Vector2(24, 24)), BONE, false, 3.0)
		draw_line(at + Vector2(-9, 3), at + Vector2(9, -15), Color("ff5a36"), 3.5, true)
		draw_polyline(PackedVector2Array([at + Vector2(1, -17), at + Vector2(12, -18), at + Vector2(11, -7)]), Color("ff5a36"), 3.5, true)
		draw_circle(at + Vector2(-9, 3), 4.5, BONE, true, -1, true)
	else:
		for rad in [14,8]: draw_arc(at, rad, 0, TAU, 34, BONE, 2.3, true)
		draw_circle(at, 3, BONE, true, -1, true)
	var fresh := action == "drill" and not ladder.dash       # новый приём стоит попробовать до боя
	var mid := Vector2((at.x + 22 + r.end.x - 10) / 2, r.get_center().y)
	var wide := r.end.x - at.x - 36
	_text(hud.bold, mid + Vector2(0, -12 if fresh else -1), label, 24, BONE, 0, wide)
	if fresh: _text(hud.bold, mid + Vector2(0, 17), "новое: рывок", 17, Color("ff5a36"), 0, wide)

func _gear(at: Vector2) -> void:
	areas.append([Rect2(at - Vector2(36,36), Vector2(72,72)), "settings"])
	draw_circle(at, 30, STEEL if down == "settings" else Color(INK,0.90), true, -1, true)
	draw_arc(at, 30, 0, TAU, 48, Color(BONE,0.48), 1.4, true)
	for n in 8:
		var d := Vector2.from_angle(n * TAU / 8.0)
		draw_line(at + d * 11, at + d * 16, BONE, 5, true)
	draw_arc(at, 10, 0, TAU, 32, BONE, 5, true)

var arenas: Array[Texture2D] = []
const PART := ["helm","core","metal"]
const PIECES := ["Шлем","Ядро","Броня"]
var slot := -1

func _kit_icon(kind: int, index: int, at: Vector2, z: float, can := true) -> void:
	var shade := Color.WHITE if can else Color(0.42,0.39,0.38)
	if kind == 0: _face(index,Rect2(at-Vector2.ONE*z/2,Vector2.ONE*z),shade)
	elif kind == 1: _pic(WeightView.CORES[index], at, z*1.84,0,shade)
	else:
		_pic(WeightView.BODY, at, z*1.21, -PI/2, WeightView.METAL[index]*shade)
		_pic(WeightView.HELMS[ladder.helm],at,z*1.21,-PI/2,WeightView.METAL[index]*shade)

func _kit(at: Vector2, w: float) -> void:
	var cx := at.x+w/2
	var span := minf(357,w-17)
	var rect := Rect2(cx-span/2,at.y+119,span,span)
	_seal(rect.get_center()+Vector2(0,13),span*0.47)
	var tint := [Color.WHITE,Color(1.12,0.82,0.7),Color(1.12,0.98,0.69),Color(1.18,1.19,1.20),Color(1.24,1.07,0.66)]
	_face(ladder.helm,rect,tint[ladder.metal])
	if slot < 0:
		areas.append([rect,"looks"])
		_text(hud.bold,Vector2(cx,at.y+515),"ДОСПЕХИ",21,DIM)
	else:
		var count := 9 if slot == 0 else 5
		var step := minf(95,w/3)
		var origin := Vector2(cx-1.5*step,at.y+134)
		_plate(Rect2(at+Vector2(0,110),Vector2(w,365)),Color(INK,0.94))
		for i in count:
			var tile := Rect2(origin+Vector2(i%3,i/3)*step,Vector2.ONE*step).grow(-3)
			var available := bool(ladder.call("has_"+PART[slot],i))
			var active := int(ladder.get(PART[slot])) == i
			_plate(tile,Color("82311d") if active else STEEL,6)
			_kit_icon(slot,i,tile.get_center()-Vector2(0,8),step*0.55,available)
			var label := "Свой"
			if slot == 0 and i > 0: label = WeightLadder.RIVALS[i-1].name
			if slot == 1: label = WeightLadder.CORES[i]
			if slot == 2: label = WeightLadder.METALS[i]
			if not available: label = "%d / 5" % ladder.taken[i-1] if slot == 0 else "Ранг %d" % (WeightLadder.rank_of(PART[slot],i)+1)
			else: areas.append([tile,"wear_"+str(i)])
			_text(hud.font,tile.get_center()+Vector2(0,step*0.32),label,16,BONE if available else DIM,0,tile.size.x-4)
		_btn(Rect2(at+Vector2(5,478),Vector2(w-10,58)),"К бойцу","slot_back",false,21)
	for k in 3:
		var r := Rect2(at+Vector2(k*(w+10)/3,552),Vector2((w-20)/3,114))
		areas.append([r,"slot_"+str(k)])
		_plate(r,Color("ae4024") if k==slot else Color("665345"),9)
		_plate(r.grow(-1.6),Color("452318") if k==slot else Color("211c18"),8)
		_kit_icon(k,ladder.get(PART[k]),r.get_center()-Vector2(0,16),64)
		_text(hud.font,r.get_center()+Vector2(0,34),PIECES[k],19,BONE)

func _arena(at: Vector2, w: float, league: int) -> void:
	var x := w*0.475
	var y := x*0.48
	var l := at+Vector2(-x,0)
	var r := at+Vector2(x,0)
	var b := at+Vector2(0,y)
	var a := at-Vector2(0,y)
	var h := Vector2(0,28)
	draw_colored_polygon(PackedVector2Array([l,b,b+h,l+h]),Color("573624"))
	draw_colored_polygon(PackedVector2Array([r,b,b+h,r+h]),Color("302720"))
	draw_polyline(PackedVector2Array([l+h,b+h,r+h]),Color("856043"),2,true)
	for v: Vector2 in [l,r]:
		for n in 7:
			var q := b.lerp(v,(n+0.5)/7)+h/2
			draw_circle(q,3,Color("aa8057"),true,-1,true)
	if arenas.size() == 5:
		draw_set_transform_matrix(Transform2D(r-a,l-a,a))
		draw_texture_rect(arenas[ladder.arena],Rect2(0,0,1,1),false)
		draw_set_transform(Vector2.ZERO)
	draw_polyline(PackedVector2Array([l,a,r,b,l]),Color("c4945f"),2,true)
	draw_set_transform(at+Vector2(0,24),0,Vector2(1,0.29))
	draw_circle(Vector2.ZERO,84,Color(0,0,0,0.56),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	_cup(league,at-Vector2(0,53),184)

func _home() -> void:
	var s := size
	var w := minf(1450.0,s.x-94-hud.nook*3.2)
	var o := (s-Vector2(w,720))/2
	var left := w*0.31
	var mid := w*0.435
	var center := o+Vector2(w*0.55,0)
	var right := w*0.195
	var side := o+Vector2(w-right,0)
	var rank := ladder.rank
	var league := WeightLadder.league(rank)
	var hi := ladder.top()
	var lo := ladder.floor_()
	draw_rect(Rect2(Vector2.ZERO,s),INK)
	if cover: draw_texture_rect_region(cover,Rect2(Vector2.ZERO,s),Rect2(0,0,748,650))
	for x: float in [o.x+w*0.32,o.x+w*0.784]:
		draw_line(Vector2(x,o.y+48),Vector2(x,o.y+666),Color(BONE,0.16),1)
	if wordmark: draw_texture_rect(wordmark,Rect2(o+Vector2(0,46),Vector2(left-10,(left-10)*104/732)),false)
	_kit(o,left-10)
	var zone := Rect2(center+Vector2(-mid/2,30),Vector2(mid,433))
	areas.append([zone,"league"])
	_text(hud.bold,center+Vector2(0,52),WeightLadder.LEAGUES[league].to_upper(),24,Color("e7b780"))
	_text(hud.bold,center+Vector2(0,108),WeightLadder.ARENAS[ladder.arena],49,BONE,0,mid-20)
	_arena(center+Vector2(0,307),minf(531,mid),league)
	var bar := mid-48
	var pct := clampf((ladder.points-lo)/float(hi-lo),0,1) if hi > 0 else 1.0
	_text(hud.bold,center+Vector2(-bar/2,494),WeightLadder.RANKS[rank][0],24,BONE,1)
	_text(hud.font,center+Vector2(bar/2,494),"%d / %d" % [ladder.points,hi] if hi>0 else "%d очков" % ladder.points,21,DIM,2)
	draw_rect(Rect2(center+Vector2(-bar/2,518),Vector2(bar,7)),Color("504035"))
	draw_rect(Rect2(center+Vector2(-bar/2,518),Vector2(bar*pct,7)),HOT)
	var play := Rect2(center+Vector2(-bar/2,552),Vector2(bar,114))
	areas.append([play,"fight"])
	_plate(play,Color("801703"),16)
	var face := Rect2(play.position+Vector2(0,4 if down=="fight" else 0),play.size-Vector2(0,7))
	_plate(face, Color("b82712") if down=="fight" else Color("db2a12"),16)
	draw_line(face.position+Vector2(16,1),face.position+Vector2(bar,1),Color("ff663a"),2)
	_text(hud.bold, face.get_center()-Vector2(0,2),"В БОЙ",42,Color("fff1d6"))
	for n in [31,45]: _chevron(face.get_center()+Vector2(bar/2-n,0),13,BONE)
	_gear(side+Vector2(right-34,70))
	_text(hud.font,side+Vector2(0,70 if newer == 0 else 60),"Версия "+VERSION,17,DIM,1)
	if newer > 0: _text(hud.font,side+Vector2(0,83),"Есть %d: перезапусти игру" % newer,17,HOT,1,right-70)
	areas.append([Rect2(side+Vector2(0,40),Vector2(115,60)),"version"])
	var row := Rect2(side+Vector2(0,122),Vector2(right,170))
	areas.append([row,"rivals"])
	for n in 3:
		var q := row.get_center()+Vector2((n-1)*right*0.267,-20)
		draw_circle(q,40,INK,true,-1,true)
		draw_circle(q,36,Color("32251e"),true,-1,true)
		_face(ladder.next[n]+1,Rect2(q-Vector2(30,30),Vector2(60,60)))
		draw_arc(q,36,0,TAU,48,Color("896747"),1.5,true)
	_text(hud.bold,row.get_center()+Vector2(-7,51),"Соперники",22,BONE)
	_chevron(row.get_center()+Vector2(82,51),8,DIM)
	_mode_link(Rect2(side+Vector2(0,310),Vector2(right,78)),"drill","Разминка")
	_mode_link(Rect2(side+Vector2(0,400),Vector2(right,78)),"free","Вольный бой")
	_mode_link(Rect2(side+Vector2(0,490),Vector2(right,78)),"edge","Выбей с арены")
	if master: _btn(Rect2(side+Vector2(0,589),Vector2(right,77)),"Мастерская","lab",false,22)
	else:
		_text(hud.bold,side+Vector2(right/2,606),"%d / %d" % [ladder.wins,ladder.fights],26,BONE)
		_text(hud.font,side+Vector2(right/2,641),"Победы / Бои",18,DIM)

func _settings(o: Vector2, w: float) -> void:
	var x := o + Vector2((w-710)/2,0)
	_text(hud.bold,x+Vector2(0,83),"Настройки",50,BONE,1)
	var names := ["Звуки", "Музыка", "Помощь при прицеливании", "Мягкая камера", "Подсказки в бою"]
	for i in OPTIONS.size():
		var key: String = OPTIONS[i]
		var y := 181.0 + 82*i
		var on := bool(get(key))
		_text(hud.font,x+Vector2(0,y),names[i],25,BONE,1)
		draw_line(x+Vector2(0,y+41),x+Vector2(710,y+41),Color(BONE,0.17),1)
		_btn(Rect2(x+Vector2(538,y-31),Vector2(172,62)), "Вкл" if on else "Выкл", "opt_"+key, on,22)
	_btn(Rect2(x+Vector2(0,600),Vector2(710,75)),"Назад","back")

func _league(o: Vector2,w: float) -> void:
	var x := o+Vector2((w-828)*0.5,0)
	_text(hud.bold,x+Vector2(0,70),"Путь лиг",52,BONE,1)
	_rank(x+Vector2(0,124),828,ladder.points,ladder.rank)
	_road(x+Vector2(0,355),828)
	_text(hud.bold,x+Vector2(0,539),"Боёв %d     Побед %d     Серия %d" % [ladder.fights,ladder.wins,ladder.streak],26,BONE,1)
	if ladder.streak > 0: _text(hud.font,x+Vector2(828,539),"+%d за следующую победу" % mini(WeightLadder.STREAK*ladder.streak,15),21,HOT,2)
	_btn(Rect2(x+Vector2(0,604),Vector2(828,76)), "Назад", "back")

func _draw() -> void:
	areas.clear()
	if screen == "" or ladder == null: return
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.80 if screen == "pause" else 0.965))
	var pad := 44.0 + maxf(0, (s.x - 1380) / 2)       # на широком телефоне отступ от выреза
	var o := Vector2(pad, (s.y - 720) / 2)
	var w := s.x - pad * 2
	var half := minf(500, w * 0.42)
	match screen:
		"home": _home()
		"settings": _settings(o,w)
		"league": _league(o,w)
		"rivals":
			_text(hud.bold, o+Vector2(0,110), "Соперники", 51, BONE, 1, half)
			_rank(o+Vector2(0,196),half,ladder.points,ladder.rank)
			_road(o+Vector2(0,424),half)
			_btn(Rect2(o+Vector2(0,560),Vector2(half,108)), "Назад", "back")
			_next(Rect2(o + Vector2(half + 44, 52), Vector2(w - half - 44, 616)), "В бой")
		"result": _result(o, w, half)
		"looks": _looks(o, w)
		"free", "edge":
			_seal(Vector2(s.x / 2, o.y + 330), 400, Color(1, 1, 1, 0.92))
			draw_rect(Rect2(s.x / 2 - 300, o.y + 225, 600, 450), INK)
			_text(hud.bold, Vector2(s.x / 2, o.y + 130), "Вольный бой" if screen == "free" else "Выбей с арены", 56, BONE)
			_text(hud.font, Vector2(s.x / 2, o.y + 192), "Без очков: проверить себя или арену" if screen == "free" else "Другой бой, без очков: стен нет, соперников выбивают за край", 24, BONE, 0, s.x - 80)
			var r := Rect2(s.x / 2 - 260, o.y + 250, 520, 74)
			_btn(r, "Соперники: " + POWER[power], "power", false, 26)
			_btn(Rect2(r.position + Vector2(0, 90), r.size), "Арена: " + TOUR[tour], "tour", false, 26)
			_btn(Rect2(r.position + Vector2(0, 196), Vector2(520, 88)), "В бой", "play_" + screen, true, 34)
			var wide := 520.0 if screen == "free" else 250.0
			_btn(Rect2(r.position + Vector2(0, 300), Vector2(wide, 74)), "Назад", "back", false, 26)
			if screen == "edge": _btn(Rect2(r.position + Vector2(270, 300), Vector2(wide, 74)), "Разминка", "drill_edge", false, 26)
		"lab": _lab(o, w)
		"pause":
			_seal(Vector2(s.x / 2, o.y + 330), 330, Color(1, 1, 1, 0.95))
			draw_rect(Rect2(s.x / 2 - 260, o.y + 262, 520, 232), INK)
			_text(hud.bold, Vector2(s.x / 2, o.y + 200), "Пауза", 62, BONE)
			var r := Rect2(s.x / 2 - 230, o.y + 290, 460, 88)
			_btn(r, "Продолжить", "resume", true, 32)
			_btn(Rect2(r.position + Vector2(0, 106), Vector2(460, 74)), "Сдаться: %d-е место" % maxi(2, hud.sim.players.filter(func(q): return q.alive).size()) if mode == 1 else ("В мастерскую" if mode == 3 else "В меню"), "quit", false, 26)

## Мастерская: всё открыто, очки и рекорды игрока не меняются.
func _lab(o: Vector2, w: float) -> void:
	_text(hud.bold, o + Vector2(0, 62), "Мастерская", 56, BONE, 1)
	_text(hud.font, o + Vector2(w, 62), "Открыто всё. Твой настоящий ранг не меняется", 22, DIM, 2)
	var left := 360.0
	draw_rect(Rect2(o + Vector2(0, 112), Vector2(left, 440)), CARD)
	_cup(lab.league, o + Vector2(left / 2, 252), 250)
	_text(hud.bold, o + Vector2(left / 2, 404), WeightLadder.LEAGUES[lab.league], 27, BONE, 0, left - 24)
	_text(hud.font, o + Vector2(left / 2, 438), "Сила соперников: %d из 100" % int(WeightLadder.RANKS[lab.league * 2 + 1][2] * 100), 20, DIM)
	_btn(Rect2(o + Vector2(16, 468), Vector2(left - 32, 68)), "Другая лига", "lab_league", false, 24)
	var x := left + 32
	var rows := [
		["Арена", WeightLadder.ARENAS[lab.arena], "lab_arena"], ["Боец на старте", BUILD[lab.forge], "lab_forge"],
		["Бессмертие", "включено" if lab.god else "выключено", "lab_god"], ["Счётчик кадров", "включён" if lab.meter else "выключен", "lab_meter"], ["Бой", ["8 бойцов", "«Выбей с арены»", "4 бойца и стены"][lab.ring], "lab_ring"]]
	for i in rows.size():
		var y := 112.0 + i * 90
		_text(hud.font, o + Vector2(x, y + 40), rows[i][0], 25, DIM, 1)
		_btn(Rect2(o + Vector2(x + 250, y + 4), Vector2(w - x - 250, 74)), rows[i][1], rows[i][2], false, 27)
	var bw := (left - 12) / 2
	_btn(Rect2(o + Vector2(0, 590), Vector2(bw, 78)), "Выйти", "lab_out", false, 24)
	_btn(Rect2(o + Vector2(bw + 12, 590), Vector2(bw, 78)), "Меню лиги", "home", false, 24)
	_btn(Rect2(o + Vector2(x, 590), Vector2(w - x, 78)), "В бой", "play_lab", true, 36)

## Знак ранга, полоса и что откроется дальше.
func _rank(at: Vector2, w: float, pts: float, rank: int, flash := 0.0) -> void:
	var n := WeightLadder.league(rank)
	_cup(n, at + Vector2(60, 58), 132 + 34 * flash)
	if flash > 0: draw_arc(at + Vector2(60, 58), 66 + 60 * (1 - flash), 0, TAU, 48, Color(HOT, flash), 8, true)
	_text(hud.font, at + Vector2(140, 30), WeightLadder.LEAGUES[n], 21, DIM, 1)
	_text(hud.font, at + Vector2(w, 30), "ранг %d из %d" % [rank + 1, WeightLadder.RANKS.size()], 19, DIM, 2)
	_text(hud.bold, at + Vector2(140, 72), WeightLadder.RANKS[rank][0], 44, BONE, 1, w - 140)
	var lo: int = WeightLadder.RANKS[rank][1]
	var hi: int = WeightLadder.RANKS[rank + 1][1] if rank + 1 < WeightLadder.RANKS.size() else -1
	var bar := Rect2(at + Vector2(0, 142), Vector2(w, 24))
	draw_rect(bar, Color("2a2420"))
	var part := clampf((pts - lo) / float(hi - lo), 0, 1) if hi > 0 else 1.0
	draw_rect(Rect2(bar.position + Vector2(3, 3), Vector2((w - 6) * part, 18)), HOT)
	if hi > 0:
		_text(hud.bold, at + Vector2(w, 122), "ещё %d" % (hi - int(pts)), 22, HOT, 2)
		_text(hud.font, at + Vector2(0, 190), "Дальше «%s»: %s" % [WeightLadder.RANKS[rank + 1][0], WeightLadder.gift(rank + 1)], 22, DIM, 1, w)
	else: _text(hud.font, at + Vector2(0, 190), "Вершина лестницы. Очков: %d" % int(pts), 21, DIM, 1, w)

## Пять кубков: где ты сейчас и что впереди.
func _road(at: Vector2, w: float) -> void:
	var step := w / 5
	var now := WeightLadder.league(ladder.rank)
	draw_rect(Rect2(at + Vector2(step / 2, 46), Vector2(step * 4, 6)), Color("3a322b"))
	draw_rect(Rect2(at + Vector2(step / 2, 46), Vector2(step * now, 6)), HOT)
	for n in 5:
		var c := at + Vector2(step * (n + 0.5), 44)
		if n == now: draw_rect(Rect2(c - Vector2(step / 2, 40), Vector2(step, 80)), Color(HOT, 0.16))
		_cup(n, c, minf(step, 100.0) * (1.04 if n == now else 0.90), n <= now)
		_text(hud.font, c + Vector2(0, 58), str(WeightLadder.RANKS[n * 2][1]), 17, BONE if n == now else DIM)

## Кто в следующем бою: три соперника, у каждого счёт до его шлема.
func _next(r: Rect2, go_: String) -> void:
	_text(hud.font, r.position + Vector2(0, 20), "Эти трое и ещё четверо", 23, DIM, 1)
	_text(hud.bold, r.position + Vector2(r.size.x, 20), WeightLadder.ARENAS[ladder.arena], 25, BONE, 2)
	var gap := 14.0
	var cw := (r.size.x - 2 * gap) / 3
	for n in 3:
		var i: int = ladder.next[n]
		var who: Dictionary = WeightLadder.RIVALS[i]
		var foe := i == ladder.foe
		var c := Rect2(r.position + Vector2(n * (cw + gap), 48), Vector2(cw, 440))
		_slab(c, CARD)
		var col := WeightView.TEAM[n + 1]
		_seal(c.position + Vector2(cw * 0.5, cw * 0.47), cw * 0.46, Color.WHITE, Rect2(c.position, Vector2(cw, cw + 6)))
		draw_rect(Rect2(c.position, Vector2(cw, 6)), col)
		_face(i + 1, Rect2(c.position + Vector2(0, 6), Vector2(cw, cw)))
		if foe:
			draw_rect(Rect2(c.position + Vector2(0, cw - 28), Vector2(cw, 34)), BONE)
			_text(hud.bold, c.position + Vector2(cw / 2, cw - 12), "Реванш +%d" % WeightLadder.REVENGE, 20, Color("1c1210"), 0, cw - 12)
		var y := cw + 34
		_text(hud.bold, c.position + Vector2(14, y), who.name, 27, BONE, 1, cw - 28)
		_para(hud.font, Rect2(c.position + Vector2(14, y + 18), Vector2(cw - 24, 80)), who.say, 19, DIM, HORIZONTAL_ALIGNMENT_LEFT, 3)
		var got: int = ladder.taken[i]
		if got >= WeightLadder.TROPHY: _text(hud.font, c.position + Vector2(14, 418), "Шлем твой", 18, col.lightened(0.2), 1, cw - 28)
		else:
			_text(hud.font, c.position + Vector2(14, 392), "До шлема", 17, DIM, 1, cw - 28)
			for k in WeightLadder.TROPHY: draw_rect(Rect2(c.position + Vector2(14 + k * (cw - 28) / 5, 408), Vector2((cw - 28) / 5 - 5, 12)), col if k < got else Color("3a322b"))
	_btn(Rect2(r.position + Vector2(0, 508), Vector2(r.size.x, 108)), "Реванш" if ladder.foe >= 0 and screen == "result" else go_, "fight", true, 42)

func _result(o: Vector2, w: float, half: float) -> void:
	if head == "Победа!":                             # победа: печать за спиной и свой шлем на ней
		var k := 1.0 - pow(1.0 - clampf(t / 0.35, 0, 1), 3)
		var at := o + Vector2(half - 98, 152)
		_seal(at, 108 * k)
		_face(ladder.helm, Rect2(at - Vector2(98, 104) * k, Vector2(196, 196) * k))
	_text(hud.bold, o + Vector2(0, 74), head, 62, BONE, 1, half - 200 if head == "Победа!" else half)
	if mode != 1 or won.is_empty():                   # вольный бой и разминка: только цифры
		for i in lines.size(): _text(hud.font, o + Vector2(0, 150 + i * 36), lines[i], 24, DIM, 1, w)
		_btn(Rect2(o + Vector2(0, 590), Vector2(240, 78)), "В мастерскую" if mode == 3 else "В меню", "lab" if mode == 3 else "home")
		_btn(Rect2(o + Vector2(260, 590), Vector2(w - 260, 78)), "Ещё бой" if mode >= 2 else "В бой", {2: "play_edge" if edge else "play_free", 3: "play_lab"}.get(mode, "fight"), true, 34)
		return
	var y := 134.0
	var edge := half - (222.0 if head == "Победа!" else 0.0)
	for i in won.rows.size():                         # строки очков выезжают по одной
		var k := clampf((t - 0.25 - i * 0.22) * 5.0, 0, 1)
		if k <= 0: continue
		var v: int = won.rows[i][1]
		_text(hud.font, o + Vector2(0, y + i * 36), won.rows[i][0], 25, Color(DIM, k), 1, edge - 60)
		_text(hud.bold, o + Vector2(edge, y + i * 36), ("+%d" if v >= 0 else "%d") % v, 27, Color(HOT if v > 0 else DIM, k), 2)
	var from: float = 0.4 + won.rows.size() * 0.22
	var part := smoothstep(0, 1, clampf((t - from) / 0.9, 0, 1))
	var pts := lerpf(won.from, won.to, part)
	var rank: int = won.rank_from
	while rank < won.rank_to and pts >= WeightLadder.RANKS[rank + 1][1]: rank += 1
	if rank > won.rank_from and rang != rank:
		rang = rank
		up_at = t
		bell.call("win")
	_rank(o + Vector2(0, 306), half, pts, rank, clampf(1.0 - (t - up_at) / 0.8, 0, 1) if rang > 0 else 0.0)
	if rang > 0:
		var r := Rect2(o + Vector2(0, 514), Vector2(half, 62))
		_slab(r, Color("7a2f16"))
		var up := WeightLadder.league(rang)
		_text(hud.bold, r.position + Vector2(18, 20), WeightLadder.LEAGUES[up] + "!" if up > WeightLadder.league(won.rank_from) else "Новый ранг!", 24, BONE, 1, half - 36)
		_text(hud.font, r.position + Vector2(18, 45), "Открыто: " + WeightLadder.gift(rang), 20, BONE, 1, half - 36)
	elif not won.helms.is_empty():
		var i: int = won.helms[0]
		var r := Rect2(o + Vector2(0, 514), Vector2(half, 62))
		_slab(r, Color("4d3a1c"))
		_text(hud.bold, r.position + Vector2(18, 30), "Твой трофей: шлем «%s»" % WeightLadder.RIVALS[i].name, 23, BONE, 1, half - 36)
	elif won.foe >= 0 and won.foe != won.was: _text(hud.font, o + Vector2(0, 544), "%s ждёт реванша" % WeightLadder.RIVALS[won.foe].name, 24, HOT, 1, half)
	var bw := (half - 12) / 2
	_btn(Rect2(o + Vector2(0, 590), Vector2(bw, 78)), "Доспехи", "looks", false, 25)
	_btn(Rect2(o + Vector2(bw + 12, 590), Vector2(bw, 78)), "В меню", "home", false, 25)
	_next(Rect2(o + Vector2(half + 44, 52), Vector2(w - half - 44, 616)), "Ещё бой")
var up_at := 0.0

func _looks(o: Vector2, w: float) -> void:
	_text(hud.bold, o + Vector2(0, 74), "Доспехи", 56, BONE, 1)
	_text(hud.font, o + Vector2(w, 74), "Меняют только вид, силы не дают", 22, DIM, 2)
	var left := 300.0
	draw_rect(Rect2(o + Vector2(0, 126), Vector2(left - 24, 430)), CARD)
	_seal(o + Vector2(138, 246), 112)
	_face(ladder.helm, Rect2(o + Vector2(24, 134), Vector2(228, 228)))
	_man(o + Vector2(108, 458), 118, ladder.helm, ladder.core, ladder.metal)
	_btn(Rect2(o + Vector2(0, 590), Vector2(left - 24, 78)), "Назад", "back", true)
	var x := left
	var cw := (w - left + 10) / 9.0
	var rows := [
		["Шлем: выбей соперника %d раз" % WeightLadder.TROPHY, "helm", WeightLadder.RIVALS.size() + 1, 126.0],
		["Ядро", "core", WeightLadder.CORES.size(), 318.0], ["Броня", "metal", WeightLadder.METALS.size(), 510.0]]
	for row: Array in rows:
		_text(hud.bold, o + Vector2(x, row[3] + 12), row[0], 23, BONE, 1)
		var wide: float = cw if row[1] == "helm" else (w - left + 10) / 5.0
		for i in row[2]:
			var r := Rect2(o + Vector2(x + i * wide, row[3] + 32), Vector2(wide - 10, 126))
			var have: bool = ladder.call("has_" + row[1], i)
			var on: bool = ladder.get(row[1]) == i
			_slab(r, Color("3a1a12") if on else CARD)
			if on: draw_rect(r, HOT, false, 3)
			if have: areas.append([r, row[1] + str(i)])
			var at := r.position + Vector2(r.size.x / 2, 50)
			var dark := Color.WHITE if have else Color(0.16, 0.14, 0.15)
			match row[1]:
				"helm": _pic(WeightView.HELMS[i], at, 132, -PI / 2, WeightView.METAL[ladder.metal] if have else dark)
				"core": _pic(WeightView.CORES[i], at, 124, 0, dark)
				"metal":
					_pic(WeightView.BODY, at, 104, -PI / 2, WeightView.METAL[i] if have else dark)
					_pic(WeightView.HELMS[ladder.helm], at, 104, -PI / 2, WeightView.METAL[i] if have else dark)
			var name_ := ""
			match row[1]:
				"helm": name_ = "Свой" if i == 0 else (WeightLadder.RIVALS[i - 1].name if have else "%d из %d" % [ladder.taken[i - 1], WeightLadder.TROPHY])
				"core": name_ = WeightLadder.CORES[i] if have else "Ранг %d" % (WeightLadder.rank_of("core", i) + 1)
				"metal": name_ = WeightLadder.METALS[i] if have else "Ранг %d" % (WeightLadder.rank_of("metal", i) + 1)
			_text(hud.font, r.position + Vector2(r.size.x / 2, 108), name_, 18, BONE if have else DIM, 0, r.size.x - 8)
