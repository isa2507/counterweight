class_name WeightHud
extends CanvasLayer
## Управление и надписи в бою: стик слева; справа бросок (зажать и тянуть туда, куда бить), рывок, отбор и «К ядру». Остальные экраны в menu.gd.

signal pause

const INK := Color("1a1719")
const BONE := Color("efe6d8")
const DIM := Color("c3b6a8")
const EMBER := Color("ff8a5c")
var font: FontVariation
var bold: FontVariation
var pad := Control.new()
var menu := WeightMenu.new()
var dusk := TextureRect.new()    # дуэль: края поля темнеют
var names := ["Ты", "", "", "", "", "", "", ""]
var view: WeightView              # где что на экране
var desk := OS.has_feature("pc") and not OS.has_feature("editor")                # играют мышью и клавиатурой
var mouse := Vector2.ZERO
const MOUSE := 7001              # «палец» левой кнопки мыши
var urge := 0                    # какая кнопка горит: 1 бросок, 2 рывок
var sim: Weight
var team: Array[Color] = WeightView.TEAM
var atlas: Texture2D
var active := false              # управляет человек
var clean := false
var turn := Control.new()       # просьба повернуть телефон: игра только горизонтальная
var side := 0.0                  # ширина свободной полосы сбоку от поля
var nook := 0.0                  # приложение на телефоне с вырезом: отступ от скруглённых углов и камеры
const NOBODY := 1 << 40          # пальца нет. Именно не -1: телефон нумерует пальцы любыми целыми, бывают и отрицательные
var stick := Vector2.ZERO
var stick_id := NOBODY
var stick_from := Vector2.ZERO
var stick_at := Vector2.ZERO
var fire_id := NOBODY
var fire_from := Vector2.ZERO
var pull := Vector2.ZERO         # куда тянет кнопку броска
var aim := Vector2.ZERO          # прицел без дрожи пальца
var trail: Array[Vector2] = []   # каким он был последние тики
var far := false                 # уже оттягивал: возврат пальца в середину отменяет бросок
var void_ := false               # пальцы убрала сама игра (пауза, поворот): бросок отменить, а не выпустить
var tap := false                 # нажатие, которое успело закончиться между тиками
var grab := false
var grab_id := NOBODY
var leap := false                # нажал «К ядру»
var leap_id := NOBODY
var page = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null      # страница: без разбора строки на каждое касание
var dash := false                # нажал «Рывок»
var dash_id := NOBODY
var ring: Ring                   # бой на открытой плите; иначе null
var tip := ""                    # маленькая строка под часами
const WARM := [[30, 8, true], [26, 0, false], [27, 8, true], [19, 8, true], [24, 8, true], [64, 16, true], [52, 0, true], [24, 0, true], [21, 0, true], [19, 0, true], [16, 0, true], [30, 0, true], [23, 0, true], [18, 0, true], [15, 0, true]]   # размер, обводка, жирный
const ABC := "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789 .,:;!?-+×%«»()"
var warm := 0
const REACH := 100.0              # на столько тянется ручка
var big := ""
var big_t := 0.0
var hint := ""
var meter := ""                 # счётчик кадров мастерской
var word := ""                  # короткое слово рядом с бойцом: поле не закрывает
var word_t := 0.0
var spot := Vector2.ZERO        # где боец на экране
var view_mid := 360.0

func _ready() -> void:
	font = _face(600)
	bold = _face(800)
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	var g := GradientTexture2D.new()
	g.width = 128
	g.height = 72
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.08, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.45, 1.0])
	g.gradient.colors = PackedColorArray([Color(0.05, 0.03, 0.035, 0.0), Color(0.05, 0.03, 0.035, 1.0)])
	dusk.texture = g
	dusk.stretch_mode = TextureRect.STRETCH_SCALE
	dusk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dusk.set_anchors_preset(Control.PRESET_FULL_RECT)
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dusk.modulate.a = 0.0
	dusk.visible = false
	menu.hud = self
	add_child(dusk)
	add_child(pad)
	add_child(menu)
	turn.set_anchors_preset(Control.PRESET_FULL_RECT)
	turn.visible = false
	turn.draw.connect(_draw_turn)
	add_child(turn)

func _face(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = Assets.typeface("res://assets/Rubik.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f

func shout(t: String, sec := 1.2) -> void:
	big = t
	big_t = sec

func pop(t: String) -> void:
	word = t
	word_t = 0.8

func reset() -> void:
	word_t = 0.0
	stick = Vector2.ZERO
	stick_id = NOBODY
	fire_id = NOBODY
	grab_id = NOBODY
	void_ = true
	pull = Vector2.ZERO
	aim = Vector2.ZERO
	trail.clear()
	far = false
	tap = false
	grab = false
	leap = false
	leap_id = NOBODY
	dash = false
	dash_id = NOBODY
	big_t = 0.0
	ring = sim as Ring

## Что делают руки: [держит бросок, куда тянет, отменил, нажал отбор, нажал «К ядру», нажал рывок]
func hands() -> Array:
	if void_:
		void_ = false
		return [0, Vector2.ZERO, true, 0, 0, 0]
	var h := fire_id != NOBODY or tap
	if desk and (h or far):                          # мышь: ядро летит туда, где курсор, без сглаживания
		pull = (mouse - spot).normalized() if mouse.distance_to(spot) > 12.0 else Vector2.RIGHT
		var way := [int(h), pull, false, int(grab), int(leap), int(dash)]
		far = h
		tap = false
		grab = false
		leap = false
		dash = false
		if not h: pull = Vector2.ZERO
		return way
	var out := [int(h), _steady(h), far and pull == Vector2.ZERO, int(grab), int(leap), int(dash)]
	tap = false
	grab = false
	leap = false
	dash = false
	if fire_id == NOBODY and not h:
		pull = Vector2.ZERO
		far = false
	return out

## Медленный палец сглаживается, быстрый слушается сразу. При отрыве палец смазывает прицел на пару градусов: берём, каким он был 50 мс назад.
func _steady(held: bool) -> Vector2:
	if held:
		if pull == Vector2.ZERO:
			trail.clear()
			aim = pull
			return aim
		aim = pull if trail.is_empty() else aim.lerp(pull, clampf(0.25 + aim.distance_to(pull) * 5.0, 0.25, 1.0))
		trail.append(aim)
		if trail.size() > 4: trail.pop_front()
		return aim
	if trail.is_empty() or pull == Vector2.ZERO: return pull
	var was := trail[0] if trail.size() == 4 else pull
	trail.clear()
	return was if absf(was.angle_to(pull)) < 0.10 else pull

func fire_pos() -> Vector2:
	var s := pad.size
	return Vector2(s.x - maxf(118, side * 0.55), s.y - 150)

## На широком телефоне три кнопки стоят над броском и поле не закрывают, на узком экране расходятся веером.
func dash_pos() -> Vector2: return fire_pos() + (Vector2(32 - nook, -182) if side > 170 else Vector2(0, -196))

func grab_pos() -> Vector2: return fire_pos() + (Vector2(-83 - nook, -182) if side > 170 else Vector2(-116, -160))

func leap_pos() -> Vector2: return fire_pos() + (Vector2(-26 - nook, -292) if side > 170 else Vector2(-148, -26))

## Какую из трёх малых кнопок задел палец: ближайшую, с запасом вокруг.
func _small(at: Vector2) -> String:
	var out := ""
	var best := 18.0
	for b: Array in [["dash", dash_pos(), 62.0], ["grab", grab_pos(), 47.0], ["leap", leap_pos(), 54.0]]:
		var d: float = at.distance_to(b[1]) - b[2]
		if d < best:
			best = d
			out = b[0]
	return out

func pause_pos() -> Vector2:
	return Vector2(side / 2 + nook * 1.3, 330) if side > 170 else Vector2(pad.size.x / 2 + 78, 27)

func home() -> Vector2:
	var s := pad.size
	return Vector2(maxf(124, side * 0.55), s.y - 150)

## Телефон не всегда сообщает, что палец убрали (шторка, звонок). Сверяемся, сколько пальцев на стекле на самом деле.
func _lost(right: bool) -> void:
	if not OS.has_feature("web"): return
	var held := [stick_id, fire_id, grab_id, leap_id, dash_id].filter(func(i): return i != NOBODY).size()
	if held == 0: return
	var real := int(page.fingers) if page != null and page.fingers != null else 99
	if real > held: return
	if real == 1 or not right:
		stick_id = NOBODY
		stick = Vector2.ZERO
	if real == 1 or right:
		if fire_id != NOBODY: void_ = true
		fire_id = NOBODY
		grab_id = NOBODY
		leap_id = NOBODY
		dash_id = NOBODY

## Мышь и клавиатура: левая - бросок, правая - отбор, пробел - рывок, E - к ядру, Esc - пауза.
func _desk(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and e.position.distance_to(pause_pos()) < 30:
				pause.emit()
				return
			fire_id = MOUSE if e.pressed else NOBODY
			if e.pressed: tap = true
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			if fire_id == MOUSE:                             # передумал бросать
				fire_id = NOBODY
				far = false
				void_ = true
			else: grab = true
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_SPACE, KEY_SHIFT: dash = true
			KEY_E: leap = true
			KEY_Q: grab = true

func _input(e: InputEvent) -> void:
	if e.device != InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouse or e is InputEventKey: desk = true
		elif e is InputEventScreenTouch and desk:
			desk = false
			fire_id = NOBODY
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11 and OS.has_feature("pc"):      # во весь экран и обратно
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and not turn.visible:
		if menu.visible and menu.screen == "pause": menu.go.emit("resume")
		elif active and not menu.visible: pause.emit()
		return
	if not active or turn.visible or menu.visible:      # на паузе касания только для меню
		return
	if desk:
		_desk(e)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_lost(e.position.x >= pad.size.x * 0.5)
			if e.position.distance_to(pause_pos()) < 44:
				pause.emit()
				return
			if e.position.x < pad.size.x * 0.5:
				if stick_id == NOBODY:
					stick_id = e.index
					stick_from = e.position
					stick_at = e.position
			elif _small(e.position) == "dash":
				dash = true
				dash_id = e.index
			elif ring != null and sim.players[0].fall > 0:      # повис над провалом: спасает касание в любом месте справа
				if ring.can_pull(sim.players[0]) or not ring.can_dash(sim.players[0]):
					leap = true
					leap_id = e.index
				else:                                            # ядра на плите нет: остаётся рывок
					dash = true
					dash_id = e.index
			elif _small(e.position) == "grab":
				grab = true
				grab_id = e.index
			elif _small(e.position) == "leap":
				leap = true
				leap_id = e.index
			elif fire_id == NOBODY:
				fire_id = e.index
				fire_from = e.position
				pull = Vector2.ZERO
				far = false
				tap = true
		elif e.index == stick_id:
			stick_id = NOBODY
			stick = Vector2.ZERO
		elif e.index == fire_id:
			fire_id = NOBODY
		elif e.index == grab_id:
			grab_id = NOBODY
		elif e.index == leap_id:
			leap_id = NOBODY
		elif e.index == dash_id:
			dash_id = NOBODY
	elif e is InputEventScreenDrag and e.index == fire_id:
		var v: Vector2 = e.position - fire_from
		if v.length() > REACH:                          # основа тянется за пальцем: развернуть прицел легко
			fire_from = e.position - v.normalized() * REACH
			v = e.position - fire_from
		pull = v / REACH if v.length() > 20.0 else Vector2.ZERO
		if v.length() > 34.0: far = true
	elif e is InputEventScreenDrag and e.index == stick_id:
		stick_at = e.position
		var v := stick_at - stick_from
		if v.length() > 76.0:                         # база тянется за пальцем
			stick_from = stick_at - v.normalized() * 76.0
			v = stick_at - stick_from
		stick = v / 76.0 if v.length() > 12.0 else Vector2.ZERO

func _draw_turn() -> void:
	var s := turn.size
	turn.draw_rect(Rect2(Vector2.ZERO, s), Color("171416"))
	var k := smoothstep(0.25, 0.7, fposmod(Time.get_ticks_msec() / 1800.0, 1.0))      # телефон ложится набок
	turn.draw_set_transform(s / 2 - Vector2(0, 110), -k * PI / 2, Vector2(2, 2))
	turn.draw_rect(Rect2(-62, -112, 124, 224), Color("d8542f"))
	turn.draw_rect(Rect2(-52, -94, 104, 188), Color("2b2528"))
	turn.draw_circle(Vector2(0, 103), 4.5, INK)
	turn.draw_set_transform(Vector2.ZERO)
	var w := bold.get_string_size("Поверни телефон", HORIZONTAL_ALIGNMENT_LEFT, -1, 110).x
	turn.draw_string(bold, Vector2(s.x / 2 - w / 2, s.y / 2 + 300), "Поверни телефон", HORIZONTAL_ALIGNMENT_LEFT, -1, 110, BONE)

var hurt := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]      # плашка вздрагивает, потерянное деление вспыхивает
var lost := [0, 0, 0, 0, 0, 0, 0, 0]
var sting := 0.0                      # красный край экрана: попали в тебя
func struck(i: int, n: int) -> void:
	hurt[i] = 1.0
	lost[i] = n
	if i == 0: sting = minf(1.0, 0.45 + 0.3 * n)

func _process(dt: float) -> void:
	if turn.visible: turn.queue_redraw()
	if not pad.visible:
		dusk.visible = false
		return
	for i in hurt.size(): hurt[i] = maxf(0, hurt[i] - dt * 2.6)
	sting = maxf(0, sting - dt * 1.9)
	big_t = maxf(0, big_t - dt)
	word_t = maxf(0, word_t - dt)
	if sim == null: return
	var want := Input.MOUSE_MODE_HIDDEN if desk and active and sim.players[0].alive and not menu.visible and not turn.visible else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want: Input.mouse_mode = want
	dusk.modulate.a = move_toward(dusk.modulate.a, 0.85 if sim.duel > 0 and not clean else 0.0, dt * 0.8)
	dusk.visible = dusk.modulate.a > 0.01
	pad.queue_redraw()

func _disc(at: Vector2, r: float, col: Color) -> void: WeightView.disc(pad, atlas, at, r, col)

func _text(f: Font, at: Vector2, t: String, size: int, col: Color, align := 0, line := 0) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2([w / 2, 0.0, w][align], -size * 0.35)
	if line > 0:
		pad.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, line, Color(INK, 0.9))
	pad.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_pad() -> void:
	if sim == null or clean:
		return
	var s := pad.size
	if warm < WARM.size():                          # буквы всех размеров рисуются заранее, невидимо: иначе первая надпись в бою даёт заминку
		var q: Array = WARM[warm]
		_text(bold if q[2] else font, s / 2, ABC, q[0], Color(1, 1, 1, 0.004), 0, 0)
		if q[1]: pad.draw_string_outline(bold, s / 2, ABC, HORIZONTAL_ALIGNMENT_LEFT, -1, q[0], q[1], Color(0, 0, 0, 0.004))
		warm += 1
	if sting > 0:
		for n in 5: WeightView.frame(pad, Rect2(Vector2.ZERO, s).grow(-9.0 * n - 4), Color(0.90, 0.16, 0.08, sting * (0.34 - 0.065 * n)), 9.5)
	if sim.PLAYERS > 4:
		_edges(s)
		_plate(0, s)
		for i in range(1, sim.PLAYERS): _row(i, s)
	else:
		for i in 4: _plate(i, s)
	var sec := sim.tick / Weight.TPS
	var left := side / 2 + nook * 1.3
	if side > 170: pad.draw_rect(Rect2(left - 56, 231, 112, 68 if tip != "" and not menu.visible else 42), Color(INK, 0.72))      # под таймером край арены
	_text(bold, Vector2(left, 252) if side > 170 else Vector2(s.x / 2, 27), "%d:%02d" % [sec / 60, sec % 60], 30, DIM, 0, 8)
	if active or menu.screen == "pause":
		var q := pause_pos()
		_disc(q, 27, Color(INK, 0.6))
		for x: float in [-6.0, 6.0]: pad.draw_rect(Rect2(q + Vector2(x - 3, -10), Vector2(6, 20)), DIM)
	if meter != "": _text(bold, Vector2(s.x / 2, s.y - 14), meter, 19, BONE, 0, 8)
	if tip != "" and not menu.visible: _text(bold, Vector2(left, 284) if side > 170 else Vector2(s.x / 2, 60), tip, 19, EMBER if sim.PLAYERS <= 4 else BONE, 0, 8)
	if hint != "" and not menu.visible:
		var hint := _keys(hint)
		var most := minf(860, s.x - 2 * maxf(side, 40) - 60)   # длинное переносится, а не мельчает
		var box := font.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, most, 26)
		var w := minf(box.x, most) + 44
		var h := box.y + 18
		var low := spot.y > view_mid and sim.PLAYERS <= 4      # подсказка на другой половине поля; под большой ареной снизу всегда есть место
		var y := s.y - (150 if desk and active else 21) - h if not low else (65.0 if side <= 170 else 21.0)
		pad.draw_rect(Rect2(s.x / 2 - w / 2, y, w, h), Color(INK, 0.88))
		pad.draw_rect(Rect2(s.x / 2 - w / 2, y, 5, h), EMBER)
		pad.draw_multiline_string(font, Vector2(s.x / 2 - most / 2, y + 9 + font.get_ascent(26)), hint, HORIZONTAL_ALIGNMENT_CENTER, most, 26, -1, BONE)
	if word_t > 0 and not menu.visible:
		_text(bold, spot - Vector2(0, 66 + 26 * (0.8 - word_t)), word, 27, Color(BONE, minf(1, word_t * 4)), 0, 8)
	if big_t > 0 and not menu.visible:
		_text(bold, Vector2(s.x / 2, s.y * 0.38), big, 64, Color(BONE, minf(1, big_t * 3)), 0, 16)
	if not active or not sim.players[0].alive:
		return
	var p := sim.players[0]
	if desk:
		_draw_desk(p, s)
		return
	var b := stick_from if stick_id != NOBODY else home()
	_disc(b, 88, Color(INK, 0.42))
	WeightView.hoop(pad, atlas, b, 88, Color(DIM, 0.55))
	var k := b + stick * 74.0
	_disc(k, 41, Color("4b444a"))
	WeightView.hoop(pad, atlas, k, 41, Color(BONE, 0.85), true)
	_draw_fire(p)
	_draw_grab(p)
	_draw_dash(p)
	_draw_leap(p)

## Управление мышью: внизу четыре маленькие кнопки с подписью клавиш, у курсора - сила удара.
func _draw_desk(p: Weight.Player, s: Vector2) -> void:
	var row := [[_draw_fire, fire_pos(), "ЛКМ", 0.44], [_draw_dash, dash_pos(), "Пробел", 0.62], [_draw_grab, grab_pos(), "ПКМ", 0.74], [_draw_leap, leap_pos(), "E", 0.66]]
	for n in row.size():
		var at := Vector2(s.x / 2 + (n - 1.5) * 104, s.y - 72)
		pad.draw_set_transform(at - row[n][1] * row[n][3], 0, Vector2.ONE * row[n][3])
		row[n][0].call(p)
		pad.draw_set_transform(Vector2.ZERO)
		_text(bold, at + Vector2(0, 53), row[n][2], 16, DIM, 0, 6)
	var hold := p.core >= 0
	var col := WeightView.hot(sim.level(sim.cores[p.core].heat)) if hold else BONE
	WeightView.hoop(pad, atlas, mouse, 17, Color(INK, 0.8), true)
	WeightView.hoop(pad, atlas, mouse, 15, col, true)
	_disc(mouse, 3.5, col)
	if hold:                                         # три деления раскрутки прямо у прицела
		for n in 3:
			var a: float = sim.rules.steps[n]
			var b: float = sim.rules.steps[n + 1] if n < 2 else a + 1.0
			var from := -PI / 2 + n * TAU / 3 + 0.12
			WeightView.arc(pad, mouse, 27, from, from + TAU / 3 - 0.24, Color(INK, 0.75), 8, 10)
			var part := clampf((sim.cores[p.core].heat - a) / (b - a), 0, 1)
			if part > 0: WeightView.arc(pad, mouse, 27, from, from + (TAU / 3 - 0.24) * part, col, 6, 10)
	elif urge > 0: _text(bold, mouse + Vector2(0, -36), "ЛКМ" if urge == 1 else "Пробел", 22, BONE, 0, 8)

## На компьютере подсказки говорят про мышь и клавиши.
const SAY := [["Зажми БРОСОК, тяни палец в сторону и отпусти", "Зажми левую кнопку мыши, наведи и отпусти"], ["Зажми БРОСОК, тяни палец туда, куда бить, и отпусти", "Зажми левую кнопку мыши, наведи на врага и отпусти"],
	["Коротко коснёшься: летит в ближайшего, но бегущий увернётся. Тянешь: целься чуть впереди", "Целься чуть впереди бегущего"], ["коротко нажми БРОСОК", "щёлкни левой кнопкой"], ["веди стик вбок", "беги вбок"], ["веди стик", "беги"],
	["нажми «К ядру»", "нажми E"], ["жми «К ЯДРУ»", "жми E"], ["РЫВОК:", "РЫВОК, пробел:"], ["ОТБОР:", "ОТБОР, правая кнопка:"], ["Нажми паузу", "Нажми Esc"]]
func _keys(t: String) -> String:
	if desk: for q: Array in SAY: t = t.replace(q[0], q[1])
	return t

## Кнопка броска: кольцо из трёх делений, внутри число - сила удара.
func _draw_fire(p: Weight.Player) -> void:
	var c := fire_pos()
	var core := sim.cores[0]
	var hold := p.core >= 0
	var caught := hold and p.core != 0
	var away := not hold and (core.state == Weight.FLY or core.state == Weight.LIE) and core.by == 0
	var ready := hold or away or core.state == Weight.HOME
	_disc(c, 92, Color(INK, 0.55))
	var lv := sim.level(sim.cores[p.core].heat) if hold else 0
	WeightView.stamp(pad, atlas, WeightView.DIAL, c, 84 * 0.79 / 0.69, Color(DIM, 0.25))
	for n in 3:                                      # деления раскрутки
		var a: float = sim.rules.steps[n]
		var b: float = sim.rules.steps[n + 1] if n < 2 else a + 1.0
		var from := -PI / 2 + n * TAU / 3 + 0.06
		var part := clampf((sim.cores[p.core].heat - a) / (b - a), 0, 1) if hold else 0.0
		if part > 0: WeightView.arc(pad, c, 84, from, from + (TAU / 3 - 0.12) * part, WeightView.hot(lv), 13, 16)
	var k := c + pull * (0.0 if desk else 46.0)
	var face := Color("d8542f") if ready else Color("4b444a")
	if away: face = Color("8a5a48")
	var stuck := away and core.stuck > 0            # в досках: рвать рано
	if stuck: face = Color("4b444a")
	if hold: face = WeightView.hot(lv)
	var hot_ := not hold and core.warm > 0 and core.state == Weight.HOME      # раскалено полётом к ядру
	if hot_: face = WeightView.hot(core.warm_lv).lerp(BONE, 0.26 + 0.12 * sin(Time.get_ticks_msec() / 140.0))
	var off := hold and far and pull == Vector2.ZERO
	if off: face = Color("4b444a")
	_disc(k, 58, face)
	if hold and pull != Vector2.ZERO and not desk:      # куда полетит
		var d := pull.normalized()
		var n := d.orthogonal()
		var t := c + d * 122.0
		pad.draw_primitive(PackedVector2Array([t + d * 20, t + n * 15, t - n * 15]), PackedColorArray([BONE]), PackedVector2Array())
	var word_ := "Отмена" if off else ("Верни!" if caught and fire_id == NOBODY else (str(lv) if hold else ("Назад" if away else ("Бросок" if ready else "Ждём"))))
	if not desk and hold and not caught and pull == Vector2.ZERO and not far and core.wound > 12: _text(bold, c - Vector2(0, 112), "тяни!", 24, BONE, 0, 8)
	if core.warm > 0 and core.state == Weight.HOME:   # ядро раскалено: раскрутка начнётся сразу с этой силы
		WeightView.arc(pad, c, 84, -PI / 2, -PI / 2 + TAU * minf(1.0, core.warm / float(maxi(core.warm_total, 1))), WeightView.hot(core.warm_lv), 13, 40)
	if away and not stuck and core.state == Weight.LIE and not p.hook and p.pull == 0:
		var limit := maxi(1, int(sim.rules.lie) * 100 / int(sim.rules.back_up[p.up[Weight.CHAIN]]))
		WeightView.arc(pad, c, 84, -PI / 2, -PI / 2 + TAU * clampf(float(core.t) / limit, 0, 1), BONE, 8, 32)
	if stuck: word_ = "Застряло"
	if p.tied > 0:                                   # расплата: сколько ещё держит цепь
		WeightView.arc(pad, c, 84, -PI / 2, -PI / 2 + TAU * p.tied / float(sim.rules.whiff), BONE, 13, 32)
		_text(bold, c - Vector2(0, 116), "Цепь держит!", 24, BONE, 0, 8)
	elif hot_: word_ = "Сила %d" % core.warm_lv
	elif urge == 1:                                  # летит ядро, которое собьёт тап
		_flare(c, 58)
		_disc(k, 60, Color("fff3dc"))
	elif urge == 2 and not hold:                     # это не сбить: горит рывок, а бросок гаснет
		_disc(k, 58, Color("4b444a"))
		ready = false
	_text(bold, k, word_, 52 if hold and not off and word_.length() == 1 else 24, Color("1c1210") if ready and not off and not away else BONE)
	if p.forge == Weight.HEAT or p.forge == Weight.CHAIN: _uses(c + Vector2(76, -76), p)

## Кнопка горит: жми её прямо сейчас. Больше ничего на экране так не светится.
func _flare(c: Vector2, r: float) -> void:
	var k := fposmod(Time.get_ticks_msec() / 260.0, 1.0)
	_disc(c, r + 46, Color(EMBER, 0.30))
	WeightView.hoop(pad, atlas, c, r + 16 + 44 * k, Color(1.0, 0.93, 0.80, 1.0 - k), true)
	WeightView.hoop(pad, atlas, c, r + 22, EMBER, true)

## Стрелки у края экрана: красная - оттуда в тебя летит ядро, цветная - где ближайший враг, если рядом никого не видно.
func _edges(s: Vector2) -> void:
	if view == null or not view.roams() or not active or not sim.players[0].alive or menu.visible: return
	var p := sim.players[0]
	var seen_ := Rect2(Vector2.ZERO, s).grow(-6)
	var i := sim.incoming(p, 110)
	if i >= 0:
		var at := view.on_screen(view.ball(i))
		if not seen_.has_point(at): _arrow(at, s, WeightView.hot(sim.cores[i].power), 30.0 + 5.0 * sin(Time.get_ticks_msec() / 45.0))
	var best := -1
	var gap := 1e18
	for q in sim.players:
		if q.id == 0 or not q.alive: continue
		if seen_.has_point(view.on_screen(view.pos(q.id))): return
		var d := Vector2(q.x - p.x, q.y - p.y).length_squared()
		if d < gap:
			gap = d
			best = q.id
	if best > 0: _arrow(view.on_screen(view.pos(best)), s, Color(team[best], 0.85), 20.0)

func _arrow(to: Vector2, s: Vector2, col: Color, size: float) -> void:
	var d := (to - spot).normalized()
	var room := Rect2(Vector2.ZERO, s).grow_individual(-46 - nook, -86, -262 - nook, -52)      # справа кнопки и список
	var k := 1e9
	for a in 2:
		if absf(d[a]) > 0.001: k = minf(k, ((room.end[a] if d[a] > 0 else room.position[a]) - spot[a]) / d[a])
	var at := spot + d * maxf(60.0, k)
	var stick_ := home()
	if at.distance_to(stick_) < 150: at = Vector2(stick_.x + 170, at.y) if absf(d.y) > absf(d.x) else Vector2(at.x, stick_.y - 160)
	var n := d.orthogonal()
	pad.draw_primitive(PackedVector2Array([at + d * (size + 5), at - d * (size * 0.55 + 4) + n * (size + 5), at - d * (size * 0.55 + 4) - n * (size + 5)]), PackedColorArray([INK]), PackedVector2Array())
	pad.draw_primitive(PackedVector2Array([at + d * size, at - d * size * 0.55 + n * size, at - d * size * 0.55 - n * size]), PackedColorArray([col]), PackedVector2Array())

## Перековка у кнопки, которую она меняет: знак и сколько раз ещё сработает.
func _uses(at: Vector2, p: Weight.Player) -> void:
	_disc(at, 27, Color(INK, 0.85))
	_icon(at - Vector2(0, 5), WeightView.ICON[p.forge], 30)
	for n in 3: pad.draw_rect(Rect2(at + Vector2(-13 + n * 9.5, 13), Vector2(7, 6)), WeightView.TINT[p.forge] if n < p.charge else Color("4a4043"))

## Рывок: главная защита. Кольцо показывает, когда будет готов.
func _draw_dash(p: Weight.Player) -> void:
	var c := dash_pos()
	var cd := p.dash_cd / float(sim.rules.dash_cd)
	var can := sim.can_dash(p)
	var ram := p.forge == Weight.SPEED
	if ring != null and p.fall > 0 and can and not ring.can_pull(p):      # ядро не поможет: спасёт только рывок
		var beat := 1.0 + 0.10 * sin(Time.get_ticks_msec() / 45.0)
		_disc(c, 104 * beat, Color(EMBER, 0.35))
		_disc(c, 78 * beat, EMBER)
		WeightView.arc(pad, c, 92, -PI / 2, -PI / 2 + TAU * p.fall / float(sim.rules.fall), BONE, 12, 32)
		_text(bold, c, "РЫВОК!", 30, Color("1c1210"))
		return
	if urge == 2: _flare(c, 52)
	_disc(c, 62, Color(INK, 0.55))
	if urge == 2: _disc(c, 60, Color("fff3dc"))
	else: _disc(c, 52 if dash_id == NOBODY else 47, (WeightView.TINT[Ring.TOOL] if ram else BONE) if can else Color("4b444a"))
	if cd > 0: WeightView.arc(pad, c, 57, -PI / 2, -PI / 2 + TAU * (1.0 - cd), BONE, 8, 32)
	else: WeightView.hoop(pad, atlas, c, 57, Color(BONE, 0.8), true)
	_text(bold, c, "Таран" if ram else "Рывок", 24 if urge == 2 else 23, Color("1c1210") if can else DIM)
	if ram: _uses(c + Vector2(44, -46), p)

## Отбор: после промаха остывает по кругу.
func _draw_grab(p: Weight.Player) -> void:
	var at := grab_pos()
	var rest := p.grab_cd / float(sim.rules.grab_cd)
	var ok := rest <= 0 and p.core < 0 and p.open == 0 and p.fall == 0
	_disc(at, 47, Color(INK, 0.5))
	_disc(at, 38 if grab_id == NOBODY else 34, Color("7fd6ea") if ok else Color("3c4a50"))
	if rest > 0: WeightView.arc(pad, at, 43, -PI / 2, -PI / 2 + TAU * (1.0 - rest), Color("7fd6ea"), 6, 24)
	_text(bold, at, "Отбор", 18, Color("10272d") if ok else DIM)

## «К ядру»: светлая, когда лететь есть куда.
func _draw_leap(p: Weight.Player) -> void:
	var at := leap_pos()
	var can := sim.can_pull(p) or p.hook or p.pull > 0
	if ring != null and p.fall > 0 and can:            # вылетел: самая большая кнопка на экране
		var beat := 1.0 + 0.10 * sin(Time.get_ticks_msec() / 45.0)
		_disc(at, 104 * beat, Color(EMBER, 0.35))
		_disc(at, 78 * beat, EMBER)
		WeightView.arc(pad, at, 92, -PI / 2, -PI / 2 + TAU * p.fall / float(sim.rules.fall), BONE, 12, 32)
		_text(bold, at, "К ЯДРУ!", 30, Color("1c1210"))
		return
	var rest := p.pull_cd / float(sim.rules.pull_cd)
	_disc(at, 54, Color(INK, 0.5))
	_disc(at, 44 if leap_id == NOBODY else 40, BONE if can else Color("4b444a"))
	if rest > 0: WeightView.arc(pad, at, 50, -PI / 2, -PI / 2 + TAU * (1.0 - rest), BONE, 6, 24)
	_text(bold, at, "К ядру", 19, Color("1c1210") if can else DIM)

## Плашка нового боя: имя, жизни, сколько осталось брони, усиления, оружие.
func _tag(i: int, s: Vector2) -> void:
	var p := sim.players[i]
	var tall := side > 170
	var w := minf(190, side - 16 - nook) if tall else 236.0
	var h := 92.0 if tall else 50.0
	var x := (8.0 + nook if i < 2 else s.x - w - 8 - nook) if tall else (8 + i * (w + 8) if i < 2 else s.x - (4 - i) * (w + 8))
	var y := 12.0 + (i % 2) * 104 if tall else 4.0
	if hurt[i] > 0: x += sin(hurt[i] * 34.0) * 7.0 * hurt[i] * hurt[i]
	var on := 1.0 if p.hp > 0 else 0.4
	pad.draw_rect(Rect2(x, y, w, h), Color(INK, 0.86 * (0.6 + 0.4 * on)))
	pad.draw_rect(Rect2(x, y, 6, h), Color(team[i], on))
	var letters := 19                                  # длинное имя мельчает, а не лезет на жизни
	while letters > 13 and bold.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > w - 86: letters -= 1
	_text(bold, Vector2(x + 16, y + 17), names[i], letters, Color(BONE, on), 1)
	var row := Vector2(x + w - 18, y + 17)            # жизни: ядра в ряд
	for k in int(sim.rules.hp):
		var at := row - Vector2(20 * (int(sim.rules.hp) - 1 - k), 0)
		_disc(at, 8, Color(team[i], on) if k < p.hp else Color("4a4043"))
		if k >= p.hp and hurt[i] > 0 and k < p.hp + lost[i]: _disc(at, 8 + 14 * (1.0 - hurt[i]), Color(1.0, 0.93, 0.84, hurt[i]))
	var part := 1.0 - p.crack / 100.0 if p.alive else 0.0
	var bar := Rect2(x + 16, y + 32, w - 26, 11)
	pad.draw_rect(bar, Color("4a4043"))
	if part > 0: pad.draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, 11)), Color(WeightView.plating(part), on))
	elif p.alive and fmod(Time.get_ticks_msec() / 1000.0, 0.3) < 0.18: pad.draw_rect(bar, Color("ff4a26"))
	if p.hp > 0 and not p.alive: _text(bold, bar.get_center(), "вернётся через %d" % (p.back / 60 + 1), 15, BONE)
	if not tall: return
	if p.kills > 0: _text(bold, Vector2(x + w - 10, y + 68), "×%d" % p.kills, 19, Color(EMBER, on), 2)
	var n := 0
	var gap := 16.0 if p.forge >= 0 else 0.0            # справа от оружия - заряды
	if p.forge >= 0:
		_icon(Vector2(x + 26, y + 68), WeightView.ICON[Ring.TOOL + p.forge], 32, on)
		for k in p.charge: pad.draw_rect(Rect2(x + 46 + k * 7, y + 61, 5, 14), Color(WeightView.TINT[Ring.TOOL + p.forge], on))
		n = 1
	if p.shield:
		_icon(Vector2(x + 26 + gap + n * 42, y + 68), WeightView.SHIELD, 28, on)
		n += 1
	for u in 3:
		if p.up[u] == 0 or n > 2: continue
		var at := Vector2(x + 26 + gap + n * 42, y + 68)
		_icon(at, WeightView.ICON[u], 24, on)
		for k in p.up[u]: pad.draw_rect(Rect2(at + Vector2(14, 5 - k * 6), Vector2(6, 4)), Color(WeightView.TINT[u], on))
		n += 1

## Плашка: имя, пластины, усиления, выбитые.
func _plate(i: int, s: Vector2) -> void:
	if ring != null:
		_tag(i, s)
		return
	var p := sim.players[i]
	var w := 168.0
	var h := 50.0
	var x: float
	var y: float
	if side > 170:                                 # широкий телефон: плашки сбоку от поля
		w = minf(190, side - 16 - nook)
		x = 8.0 + nook if i < 2 else s.x - w - 8 - nook
		y = 12 + (i % 2) * 104
		h = 92
	else:
		w = 236
		x = 8 + i * (w + 8) if i < 2 else s.x - (4 - i) * (w + 8)
		y = 4
	if hurt[i] > 0: x += sin(hurt[i] * 34.0) * 7.0 * hurt[i] * hurt[i]
	var tall := h > 60
	var on := 1.0 if p.alive else 0.4
	pad.draw_rect(Rect2(x, y, w, h), Color(INK, 0.86 * (0.6 + 0.4 * on)))
	pad.draw_rect(Rect2(x, y, 6, h), Color(team[i], on))
	var letters := 16 if bold.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > (w - 62 if tall else 98.0) else 19      # длинное имя мельче, а не лезет на усиления; оба размера есть в WARM
	_text(bold, Vector2(x + 16, y + 17), names[i], letters, Color(BONE, on), 1)
	if p.kills > 0:
		_text(bold, Vector2(x + w - 10, y + (17 if tall else 37)), "×%d" % p.kills, 19 if tall else 16, Color(EMBER, on), 2)
	var n: int = sim.rules.hp
	var bw := (w - 26) / n if tall else 17.0
	for k in n:
		pad.draw_rect(Rect2(x + 16 + k * bw, y + 32, bw - 4, 10), Color(team[i], on) if k < p.hp else Color("4a4043"))
		if hurt[i] > 0 and k >= p.hp and k < p.hp + lost[i]: pad.draw_rect(Rect2(x + 16 + k * bw, y + 32, bw - 4, 10).grow(7.0 * (1.0 - hurt[i])), Color(1.0, 0.93, 0.84, hurt[i]))
	var tail := x + w - (58 if p.kills > 0 else 18)
	if p.shield: _icon(Vector2(tail, y + 17) if tall else Vector2(x + w - 13, y + 14), WeightView.SHIELD, 30 if tall else 24, on)
	for u in 3:                                      # ход, жар, цепь: по три уровня
		var o := Vector2(x + 24 + u * (w - 18) / 3.0, y + 68) if tall else Vector2(x + 131 + u * 32, y + 24)
		_icon(o, WeightView.ICON[u], 28 if tall else 26, on if p.up[u] > 0 else on * 0.35)
		if p.forge == u: WeightView.frame(pad, Rect2(o - Vector2(15, 15), Vector2(30, 30)), Color(WeightView.TINT[u], on), 3)      # перековано: деления белые, это оставшиеся применения
		for lv in 3:
			if lv == 2 and p.forge >= 0 and p.forge != u: continue      # выше двух уже не вырастет
			var at := o + (Vector2(18 + lv * 6.5, 0) if tall else Vector2(-7 + lv * 7.0, 17))
			pad.draw_rect(Rect2(at - Vector2(2, 6 if tall else 2.5), Vector2(4.5, 12 if tall else 5)), Color("4a4043") if lv >= (p.charge if p.forge == u else p.up[u]) else Color(BONE if p.forge == u else WeightView.TINT[u], on))

## Большой бой: соперники списком. Цвет, имя, здоровье, сколько выбил; выбывшие гаснут.
func _row(i: int, s: Vector2) -> void:
	var p := sim.players[i]
	var tall := side > 170
	var w := 158.0 if tall else 98.0
	var x := s.x - w - 8 - nook if tall else (252.0 + (i - 1) * (w + 6) if i < 4 else s.x - (sim.PLAYERS - i) * (w + 6) - 2)
	var y := 10.0 + (i - 1) * 27 if tall else 4.0
	var h := 24.0 if tall else 50.0
	if hurt[i] > 0: x += sin(hurt[i] * 34.0) * 6.0 * hurt[i] * hurt[i]
	var on := 1.0 if p.alive else 0.32
	pad.draw_rect(Rect2(x, y, w, h), Color(INK, 0.80 * on + 0.1))
	pad.draw_rect(Rect2(x, y, 5, h), Color(team[i], on))
	_text(bold, Vector2(x + 12, y + 13 if tall else y + 15), names[i], 16 if tall or names[i].length() < 8 else 14, Color(BONE, on), 1)
	if p.forge >= 0 and p.alive: _icon(Vector2(x + w - 62, y + 12) if tall else Vector2(x + w - 13, y + 36), WeightView.ICON[p.forge], 20)
	elif p.kills > 0: _text(bold, Vector2(x + w - 56, y + 13) if tall else Vector2(x + w - 6, y + 36), "×%d" % p.kills, 16, Color(EMBER, on), 2 if not tall else 0)
	for k in int(sim.rules.hp):
		var r := Rect2(x + w - 44 + k * 14, y + 7, 11, 10) if tall else Rect2(x + 12 + k * 17, y + 31, 14, 10)
		pad.draw_rect(r, team[i] if k < p.hp else Color(0.29, 0.25, 0.26, on))
		if hurt[i] > 0 and k >= p.hp and k < p.hp + lost[i]: pad.draw_rect(r.grow(6.0 * (1.0 - hurt[i])), Color(1.0, 0.93, 0.84, hurt[i]))

func _icon(at: Vector2, k: int, size: float, a := 1.0) -> void:
	var s := size * 1.95
	pad.draw_texture_rect_region(atlas, Rect2(at - Vector2(s, s) / 2, Vector2(s, s)), Rect2((k % 7) * 320, (k / 7) * 320, 320, 320), Color(1, 1, 1, a))
