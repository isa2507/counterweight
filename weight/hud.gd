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
# Мышь: запоминаем именно направление в событии отпускания, не следующую позицию курсора.
var desk_release_pending := false
var desk_release_dir := Vector2.RIGHT
var desk_last_dir := Vector2.RIGHT
# PC controller: analog movement, independent right-stick direction, no aim assist.
const JOY_DEAD := 0.20
var gamepad_mode := false
var joy_id := -1
var joy_move_raw := Vector2.ZERO
var joy_aim_raw := Vector2.ZERO
var joy_dir := Vector2.RIGHT
var joy_fire := false
var joy_trigger_held := false
var grab := false
var grab_id := NOBODY
var leap := false                # нажал «К ядру»
var leap_id := NOBODY
var page = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null      # страница: без разбора строки на каждое касание
var dash := false                # нажал «Рывок»
var dash_id := NOBODY
var ring: Ring                   # бой на открытой плите; иначе null
var tip := ""                    # маленькая строка под часами
const WARM := [[30, 8, true], [26, 0, false], [27, 8, true], [19, 8, true], [24, 8, true], [64, 16, true], [52, 0, true], [24, 0, true], [21, 0, true], [19, 0, true], [16, 0, true], [30, 0, true], [23, 0, true], [18, 0, true], [15, 0, true], [13, 0, true], [13, 0, false], [16, 0, false]]   # размер, обводка, жирный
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
var duel_round := 0
var duel_score := Vector2i.ZERO
var round_intro := ""
var notice := ""
var notice_detail := ""
var notice_color := Color("9be7ef")
var notice_t := 0.0
var camera_notice_t := 0.0
var lesson_total := 0
var lesson_done := 0
var lesson_title := ""
var lesson_detail := ""
var lesson_progress := ""
var map_texture: ImageTexture
var map_state := -1
var map_instance: Weight

func set_lesson(done:int,total:int,title:String,detail:String,progress:String="") -> void:
	lesson_done = done
	lesson_total = total
	lesson_title = title
	lesson_detail = detail
	lesson_progress = progress

func combat_notice(title: String, detail: String, color: Color) -> void:
	notice = title
	notice_detail = detail
	notice_color = color
	notice_t = 1.25

func _ready() -> void:
	Input.joy_connection_changed.connect(_joy_connection)
	font = _face(500)
	bold = _face(750)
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
	if OS.has_feature("pc"):
		# Same licensed type family as the desktop menu and review.
		f.base_font=Assets.typeface("res://assets/weight/menu/PlexBold.ttf" if w>=650 else "res://assets/weight/menu/PlexRegular.ttf")
	else:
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
	set_lesson(0,0,"","")
	map_instance = null
	map_state = -1
	map_texture = null
	camera_notice_t = 0.0
	word_t = 0.0
	notice_t = 0.0
	big_t = 0.0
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
	desk_release_pending = false
	desk_release_dir = Vector2.RIGHT
	desk_last_dir = Vector2.RIGHT
	joy_move_raw=Vector2.ZERO
	joy_aim_raw=Vector2.ZERO
	joy_fire=false
	joy_trigger_held=gamepad_mode and joy_id in Input.get_connected_joypads() and Input.get_joy_axis(joy_id,JOY_AXIS_TRIGGER_RIGHT)>0.35
	grab = false
	leap = false
	leap_id = NOBODY
	dash = false
	dash_id = NOBODY
	big_t = 0.0
	ring = sim as Ring

## Что делают руки: [держит бросок, куда тянет, отменил, нажал отбор, нажал «К ядру», нажал рывок]
func hands() -> Array:
	if gamepad_mode:_sample_joy_dir()
	if void_:
		void_ = false
		return [0, Vector2.ZERO, true, 0, 0, 0]
	var fire_down := joy_fire if gamepad_mode else fire_id != NOBODY
	var h := fire_down or tap
	if desk and (h or far or desk_release_pending):
		# Когда нажатие/отпускание попали между двумя тиками, отдаём их по очереди.
		# При быстром повторном нажатии сначала заканчиваем уже начатый бросок.
		var releasing := desk_release_pending and far
		if releasing: h = false
		pull = desk_release_dir if desk_release_pending and (releasing or not fire_down) else (joy_dir if gamepad_mode else _desk_direction(mouse))
		var way := [int(h), pull, false, int(grab), int(leap), int(dash)]
		if not h: desk_release_pending = false
		far = h
		tap = releasing and fire_down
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
	if desk: return Vector2(pad.size.x - 32, 28)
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

## Никакого самонаведения: внутри небольшого мёртвого круга оставляем последнюю осмысленную сторону.
func _desk_direction(at: Vector2) -> Vector2:
	if at.distance_to(spot) > 12.0: desk_last_dir = (at - spot).normalized()
	return desk_last_dir

## Мышь и клавиатура: левая - бросок, правая - отбор, пробел - рывок, E - к ядру, Esc - пауза.
func _desk(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and e.position.distance_to(pause_pos()) < 30:
				pause.emit()
				return
			if e.pressed:
				fire_id = MOUSE
				tap = true
				_desk_direction(e.position)
			elif fire_id == MOUSE:
				fire_id = NOBODY
				desk_release_dir = _desk_direction(e.position)
				desk_release_pending = true
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: _ward(fire_id == MOUSE)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_SPACE, KEY_SHIFT: dash = true
			KEY_E: leap = true
			KEY_Q: _ward(fire_id == MOUSE)

## Отбор. Если в руках раскрученное ядро и в тебя ничего не летит, та же кнопка просто гасит замах, без расплаты за промах.
func _ward(charging: bool) -> void:
	if not charging or sim == null or sim.players[0].core < 0 and sim.pc or sim.pc and sim.players[0].core == 0 and sim.incoming(sim.players[0], 26) >= 0:
		grab = true
		return
	fire_id = NOBODY
	joy_fire = false
	far = false
	tap = false
	desk_release_pending = false
	void_ = true

## The last deliberately used device owns gameplay; neutral drift never steals focus.
func _switch_gamepad(on:bool,id:int=-1) -> void:
	if gamepad_mode==on and (not on or joy_id==id):return
	if far or fire_id!=NOBODY or joy_fire or desk_release_pending:void_=true
	gamepad_mode=on
	joy_id=id if on else -1
	joy_move_raw=Vector2.ZERO
	joy_aim_raw=Vector2.ZERO
	joy_fire=false
	joy_trigger_held=false
	fire_id=NOBODY
	tap=false
	far=false
	desk_release_pending=false
	grab=false;dash=false;leap=false
	stick=Vector2.ZERO
	trail.clear()
	if on:
		desk=true
		joy_dir=desk_last_dir

func _joy_connection(id:int,connected:bool) -> void:
	if not connected and gamepad_mode and joy_id==id:_switch_gamepad(false)

func joy_move() -> Vector2:
	var mag:=minf(1.0,joy_move_raw.length())
	return joy_move_raw.normalized()*((mag-JOY_DEAD)/(1.0-JOY_DEAD)) if mag>JOY_DEAD else Vector2.ZERO

func _sample_joy_dir() -> Vector2:
	if joy_aim_raw.length()>JOY_DEAD+0.06: joy_dir=joy_aim_raw.normalized()
	return joy_dir

func desktop_aim() -> Vector2:
	return _sample_joy_dir()*1000.0 if gamepad_mode else mouse-spot

func _joy(e:InputEvent) -> void:
	if not OS.has_feature("pc") or turn.visible:return
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_START:
		if menu.visible and menu.screen=="pause":
			menu.go.emit("resume")
			get_viewport().set_input_as_handled()
		elif active and not menu.visible:
			_switch_gamepad(true,e.device)
			pause.emit()
			get_viewport().set_input_as_handled()
		return
	if not active or menu.visible:return
	var significant:=false
	if e is InputEventJoypadMotion:significant=absf(e.axis_value)>0.27
	elif e is InputEventJoypadButton:significant=e.pressed
	if not gamepad_mode or joy_id!=e.device:
		if not significant:return
		_switch_gamepad(true,e.device)
	if e is InputEventJoypadMotion:
		match e.axis:
			JOY_AXIS_LEFT_X:joy_move_raw.x=e.axis_value
			JOY_AXIS_LEFT_Y:joy_move_raw.y=e.axis_value
			JOY_AXIS_RIGHT_X:joy_aim_raw.x=e.axis_value
			JOY_AXIS_RIGHT_Y:joy_aim_raw.y=e.axis_value
			JOY_AXIS_TRIGGER_RIGHT:
				if not joy_trigger_held and e.axis_value>0.55:
					joy_trigger_held=true
					joy_fire=true
					tap=true
				elif joy_trigger_held and e.axis_value<0.35:
					joy_trigger_held=false
					if joy_fire:
						joy_fire=false
						desk_release_dir=_sample_joy_dir()
						desk_release_pending=true
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A:dash=true
			JOY_BUTTON_LEFT_SHOULDER:leap=true
			JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_B:
				if joy_fire or e.button_index==JOY_BUTTON_RIGHT_SHOULDER:_ward(joy_fire)
			JOY_BUTTON_Y:
				if view!=null and sim!=null and sim.W>15 and ring==null:
					view.close_camera=not view.close_camera
					camera_notice_t=1.15
	get_viewport().set_input_as_handled()

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion or e is InputEventJoypadButton:
		_joy(e)
		return
	if gamepad_mode and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.relative.length()>4.0) or (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventScreenTouch and e.pressed):
			_switch_gamepad(false)
	if e.device != InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouse or e is InputEventKey: desk = true
		elif e is InputEventScreenTouch and desk:
			desk = false
			fire_id = NOBODY
			desk_release_pending = false
	if view != null: view.tactical = desk
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V and desk and active and not menu.visible and view != null and sim != null and sim.W > 15 and ring == null:
		view.close_camera = not view.close_camera
		camera_notice_t = 1.15
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11 and OS.has_feature("pc"):      # во весь экран и обратно
		if DisplayServer.get_name()!="headless":
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			menu.sync_fullscreen(not full)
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
	if view != null: view.tactical = desk
	if turn.visible: turn.queue_redraw()
	if not pad.visible:
		dusk.visible = false
		return
	for i in hurt.size(): hurt[i] = maxf(0, hurt[i] - dt * 2.6)
	sting = maxf(0, sting - dt * 1.9)
	big_t = maxf(0, big_t - dt)
	word_t = maxf(0, word_t - dt)
	notice_t = maxf(0, notice_t - dt)
	camera_notice_t = maxf(0, camera_notice_t - dt)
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
		for n in 5: WeightView.frame(pad, Rect2(Vector2.ZERO, s).grow(-9.0 * n - 4), Color(0.90, 0.16, 0.08, sting * (0.34 - 0.065 * n) * (0.45 if desk and menu.calm else 1.0)), 9.5)
	if desk:
		var bottom:=148.0 if view!=null and view.tutorial_space else 84.0
		pad.draw_rect(Rect2(0,s.y-bottom,s.x,bottom),Color("171412"))
		pad.draw_rect(Rect2(0,s.y-bottom,s.x,1),Color("514640"))
		_draw_pc_header(s)
		_edges(s)
	else:
		if sim.PLAYERS > 4:
			_edges(s)
			_plate(0, s)
			for i in range(1, sim.PLAYERS): _row(i, s)
		else:
			for i in mini(4, sim.PLAYERS): _plate(i, s)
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
	if desk and lesson_total>0 and active and not menu.visible:
		_draw_lesson(s)
	elif hint != "" and not menu.visible:
		var hint := _keys(hint)
		var most := minf(860, s.x - 2 * maxf(side, 40) - 60)   # длинное переносится, а не мельчает
		var text_size := 18 if desk else 26
		var box := font.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, most, text_size)
		var w := minf(box.x, most) + 36
		var h := box.y + 14
		var low := spot.y > view_mid and sim.PLAYERS <= 4      # подсказка на другой половине поля; под большой ареной снизу всегда есть место
		var y := s.y - (76 if desk and active else 21) - h if not low else (65.0 if side <= 170 else 21.0)
		pad.draw_rect(Rect2(s.x / 2 - w / 2, y, w, h), Color(INK, 0.88))
		pad.draw_rect(Rect2(s.x / 2 - w / 2, y, 5, h), EMBER)
		pad.draw_multiline_string(font, Vector2(s.x / 2 - most / 2, y + 7 + font.get_ascent(text_size)), hint, HORIZONTAL_ALIGNMENT_CENTER, most, text_size, -1, BONE)
	if word_t > 0 and not menu.visible:
		_text(bold, spot - Vector2(0, 66 + 26 * (0.8 - word_t)), word, 27, Color(BONE, minf(1, word_t * 4)), 0, 8)
	if big_t > 0 and not menu.visible:
		if desk:
			var round_start := duel_round > 0 and big.begins_with("РАУНД ")
			var a := minf(1, big_t * 4)
			var w := minf(s.x - 42, 430.0 if round_start else 280.0)
			var y := s.y * 0.40 if round_start else 91.0
			var h := 108.0 if round_start else 45.0
			var r := Rect2(s.x / 2 - w / 2, y - h / 2, w, h)
			pad.draw_rect(r, Color(0.045,0.052,0.06,0.94*a))
			pad.draw_rect(Rect2(r.position, Vector2(w, 2.5)), Color(0.68,0.52,0.35,a))
			_text(bold, Vector2(s.x/2, y - 12 if round_start else y), big, 44 if round_start else 24, Color(BONE,a))
			if round_start: _text(font, Vector2(s.x/2,y+30),round_intro,14,Color(DIM,a))
		else: _text(bold, Vector2(s.x / 2, s.y * 0.38), big, 64, Color(BONE, minf(1, big_t * 3)), 0, 16)
	if notice_t > 0 and desk and not menu.visible:
		var a := minf(1.0, notice_t * 4.0)
		var r := Rect2(s.x/2 - 133, 67,266,56)
		pad.draw_rect(r,Color(0.045,0.058,0.066,0.95*a))
		pad.draw_rect(Rect2(r.position,Vector2(3,r.size.y)),Color(notice_color,a))
		_text(bold,Vector2(s.x/2,84),notice,20,Color(notice_color,a))
		_text(font,Vector2(s.x/2,107),notice_detail,13,Color(BONE,a))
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

## Dedicated PC tutorial rail outside the arena. The exercise never hides the target.
func _draw_lesson(s:Vector2) -> void:
	var w:=minf(s.x-34.0,950.0)
	var r:=Rect2((s.x-w)/2.0,s.y-147.0,w,59.0)
	pad.draw_rect(r,Color("201b18"))
	pad.draw_rect(Rect2(r.position,Vector2(w,1)),Color("51443e"))
	var margin:=14.0
	var done:=lesson_done>=lesson_total
	var badge:=("ГОТОВО" if done else "%02d / %02d"%[lesson_done+1,lesson_total])
	_text(bold,r.position+Vector2(margin,16),badge,15,BONE,1)
	var gx:=r.position.x+margin
	var part_w:=minf(10.0,95.0/maxf(1.0,lesson_total))
	for i in lesson_total:
		pad.draw_rect(Rect2(gx+i*(part_w+2.0),r.position.y+39,part_w,5.0),Color("df492f") if i<lesson_done else Color("50423b"))
	var tx:=r.position.x+132.0
	_text(bold,Vector2(tx,r.position.y+15),lesson_title,19,BONE,1)
	var right:=r.end.x-margin
	if lesson_progress!="":_text(bold,Vector2(right,r.position.y+15),lesson_progress,15,Color("e6b498"),2)
	var detail:=_pad_keys(lesson_detail) if gamepad_mode else lesson_detail
	var sz:=17
	var maxw:=right-tx
	while sz>12 and font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>maxw:sz-=1
	_text(font,Vector2(tx,r.position.y+40),detail,sz,DIM,1)

## ПК: одна информационная строка — своё здоровье слева, время и событие, остальные бойцы справа.
func _draw_pc_header(s: Vector2) -> void:
	if duel_round > 0 and sim.PLAYERS == 2:
		_draw_duel_header(s)
		return
	pad.draw_rect(Rect2(0, 0, s.x, 58), Color("161313"))
	pad.draw_rect(Rect2(0, 57, s.x, 1), Color("514640"))
	var own := sim.players[0]
	var us := minf(200.0, s.x * 0.18)
	var timer_w := minf(154.0, s.x * 0.14)
	pad.draw_rect(Rect2(12, 7, us - 18, 44), Color("272322"))
	pad.draw_rect(Rect2(12, 7, 3, 44), team[0])
	_text(bold, Vector2(23, 18), "ТЫ", 16, BONE, 1)
	var hp := int(sim.rules.hp)
	var meter_w := (us - 45.0) / maxf(1.0, hp)
	for k in hp:
		var r := Rect2(23 + k * meter_w, 35, meter_w - 4, 7)
		pad.draw_rect(r, team[0] if k < own.hp else Color("49413d"))
	if ring != null:
		var armour := clampf(1.0 - float(own.crack) / 100.0, 0.0, 1.0)
		pad.draw_rect(Rect2(23, 46, (us - 45.0) * armour, 2), Color("96a5b8"))
	# Косметики и индикаторы улучшений компактны: видна собственная сборка,
	# а в верхнем ряду соперников остаются только нужные для решений данные.
	for u in 3:
		var x := 65.0 + float(u) * (us - 100.0) / 3.0
		_icon(Vector2(x, 17), WeightView.ICON[u], 16, 1.0 if own.up[u] > 0 else 0.35)
		for k in 3:
			pad.draw_rect(Rect2(x - 7 + k * 5, 27, 3.5, 2.5), WeightView.TINT[u] if k < own.up[u] else Color("49413d"))
	if own.shield and own.kills == 0: _icon(Vector2(us - 22, 17), WeightView.SHIELD, 17)
	if own.kills > 0: _text(bold, Vector2(us - 13, 18), "×%d" % own.kills, 14, Color("c0d6ef"), 2)
	var sec := sim.tick / Weight.TPS
	var tx := us + timer_w * 0.5
	_text(bold, Vector2(tx, 19), "%d:%02d" % [sec / 60, sec % 60], 20, BONE)
	var living := sim.players.filter(func(q): return q.alive).size()
	_text(font, Vector2(tx, 41), tip if tip != "" else "%d / %d в бою" % [living, sim.PLAYERS], 13, EMBER if tip.begins_with("Обвал") else DIM)
	var start := us + timer_w + 4
	var ew := (s.x - start - 66.0) / maxf(1.0, sim.PLAYERS - 1)
	for i in range(1, sim.PLAYERS):
		var p := sim.players[i]
		var x := start + (i - 1) * ew
		var on := 1.0 if p.alive else 0.36
		pad.draw_rect(Rect2(x, 7, ew - 5, 44), Color("262221").lerp(Color("171414"), 1.0 - on))
		pad.draw_rect(Rect2(x, 7, 2.5, 44), Color(team[i], on))
		var title: String = names[i]
		var sz := 15
		while sz > 11 and bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > ew - 15: sz -= 1
		if bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > ew - 15: title = title.substr(0, 5) + "…"
		_text(bold, Vector2(x + 10, 18), title, sz, Color(BONE, on), 1)
		var bw := (ew - 20) / maxf(1.0, hp)
		for k in hp:
			pad.draw_rect(Rect2(x + 10 + k * bw, 35, maxf(1.0, bw - 3), 6), Color(team[i], on) if k < p.hp else Color("473f3b"))
		if ring != null:
			var armour := clampf(1.0 - float(p.crack) / 100.0, 0.0, 1.0)
			pad.draw_rect(Rect2(x + 10, 45, maxf(0.0, (ew - 20) * armour), 2), Color("96a5b8"))
	if active or menu.screen == "pause":
		var q := pause_pos()
		pad.draw_rect(Rect2(q - Vector2(21, 20), Vector2(42, 40)), Color("332b26"))
		for x: float in [-4, 4]: pad.draw_rect(Rect2(q + Vector2(x - 1.5, -8), Vector2(3, 16)), BONE)
	if meter != "": _text(font, Vector2(s.x / 2, 66), meter, 13, DIM)

## Дуэль: симметричные полосы здоровья, очки раундов и один центральный таймер.
func _draw_duel_header(s: Vector2) -> void:
	pad.draw_rect(Rect2(0,0,s.x,64),Color("161313"))
	pad.draw_rect(Rect2(0,63,s.x,1),Color("514640"))
	var center := s.x / 2.0
	var cw := minf(250.0,s.x*0.33)
	var card_w := minf(385.0,(s.x-cw)/2.0-28.0)
	for i in 2:
		var p := sim.players[i]
		var accent := team[i]
		var x := center-cw/2-card_w-8 if i == 0 else center+cw/2+8
		var rect := Rect2(x,9,card_w,46)
		pad.draw_rect(rect,Color("272322"))
		pad.draw_rect(Rect2(x,9,3,46),accent)
		var nm: String = "ТЫ" if i == 0 else names[1].to_upper()
		_text(bold,Vector2(x+12,20),nm,17,BONE,1)
		var score := duel_score.x if i == 0 else duel_score.y
		for k in 2:
			pad.draw_rect(Rect2(x+card_w-42+k*16,14,12,12),accent if k < score else Color("49413d"))
		var hp := int(sim.rules.hp)
		var uw := (card_w-25.0)/maxf(1.0,hp)
		for k in hp:
			pad.draw_rect(Rect2(x+12+k*uw,36,uw-4,9),accent if p.hp>k else Color("49413d"))
	var sec := maxi(0,int(sim.rules.limit)-int(sim.tick/Weight.TPS))
	_text(font,Vector2(center,10),"ДУЭЛЬ / РАУНД %d" % duel_round,12,DIM)
	_text(bold,Vector2(center,31),"%d:%02d" % [sec / 60, sec % 60],24,BONE)
	_text(font,Vector2(center,53),tip.to_upper() if tip != "" else "ДО ДВУХ ПОБЕД",12,EMBER if tip != "" else DIM)
	if active or menu.screen == "pause":
		var q := pause_pos()
		pad.draw_rect(Rect2(q-Vector2(21,20),Vector2(42,40)),Color("332b26"))
		for x: float in [-4,4]: pad.draw_rect(Rect2(q+Vector2(x-1.5,-8),Vector2(3,16)),BONE)

## PC: узкая панель клавиш вместо виртуальных мобильных кнопок.
func _desk_key(at: Vector2, w: float, key: String, label: String, status: String, part: float, ready: bool, alert: bool, col: Color) -> void:
	var r := Rect2(at - Vector2(w * 0.5, 25.0), Vector2(w, 50.0))
	pad.draw_rect(r, Color("161313").lerp(Color("3d251e"), 0.4 if alert else 0.0))
	pad.draw_rect(r, Color(col, 0.85 if alert else 0.22), false, 1.5)
	var cap := Rect2(r.position + Vector2(7, 8), Vector2(55, 32))
	pad.draw_rect(cap, Color(col, 0.82) if alert else Color("39312e"))
	_text(bold, cap.get_center(), key, 16 if key.length() <= 3 else 13, Color("151219") if alert else BONE)
	_text(bold, r.position + Vector2(70, 14), label, 16, BONE if ready or alert else DIM, 1)
	_text(font, r.position + Vector2(70, 33), status, 13, col if ready or alert else Color("aaa9a7"), 1)
	pad.draw_rect(Rect2(r.position + Vector2(1, 47), Vector2(maxf(0, w - 2), 2)), Color("4f423a"))
	if part > 0.0:
		pad.draw_rect(Rect2(r.position + Vector2(1, 47), Vector2((w - 2) * clampf(part, 0, 1), 2)), Color(col, 0.95 if alert else 0.65))

func _draw_desk(p: Weight.Player, s: Vector2) -> void:
	var core := sim.cores[0]
	var holding := p.core >= 0
	var away := not holding and (core.state == Weight.FLY or core.state == Weight.LIE) and core.by == 0
	var recovery := p.recover if sim.rules.get("desktop", false) else 0
	var can_fire := recovery == 0 and (holding or core.state == Weight.HOME or (away and core.stuck == 0))
	var level := sim.level(sim.cores[p.core].heat) if holding else 1
	var heat := float(sim.cores[p.core].heat) if holding else 0.0
	var max_heat := float(sim.rules.steps[2]) + 1.0
	var can_dash := sim.can_dash(p)
	var grab_ready := p.grab_cd == 0 and not holding and p.open == 0 and p.fall == 0
	var pull_ready := sim.can_pull(p) or p.hook or p.pull > 0
	var dash_label := "Таран" if p.forge == Weight.SPEED else "Рывок"
	var fire_label := "Бросок" if not away else "Возврат"
	var fire_status := ("СИЛА %d" % level) if holding else ("Застряло" if core.stuck > 0 else ("Цепь держит" if p.tied > 0 else ("Готов" if can_fire else "Ждём")))
	var charge_part := clampf(heat / max_heat, 0.0, 1.0) if holding else float(can_fire)
	# На третьем уровне полоска показывает оставшееся безопасное окно, а не мёртвые 100%.
	if holding and level == 3 and p.core == 0:
		var remaining := maxi(0, int(sim.rules.over) - sim.cores[p.core].over)
		charge_part = float(remaining) / maxf(1.0, sim.rules.over)
		fire_status = "3 · %.1f с" % (float(remaining) / Weight.TPS)
	elif p.forge == Weight.HEAT or p.forge == Weight.CHAIN: fire_status += " · %d" % p.charge
	if recovery > 0:
		fire_status = "Восст. %.2f с" % (float(recovery)/Weight.TPS)
		charge_part = 1.0 - clampf(float(recovery)/26.0,0,1)
	var falling := ring != null and p.fall > 0
	var dash_status := "Спасайся!" if falling and can_dash and not pull_ready else ("Готов" if can_dash else ("%.1f с" % (float(p.dash_cd) / Weight.TPS) if p.dash_cd > 0 else "Недоступно"))
	if p.forge == Weight.SPEED: dash_status += " · %d" % p.charge
	var precision_live: bool = p.grab > 0 and sim.rules.get("desktop",false) and p.grab > int(sim.rules.grab) - int(sim.rules.get("precision_ticks",3))
	var grab_status := "Отмена броска" if holding else ("Точное окно" if precision_live else ("Перехват" if p.grab > 0 else ("Готов" if grab_ready else ("%.1f с" % (float(p.grab_cd) / Weight.TPS) if p.grab_cd > 0 else "Недоступно"))))
	var pull_status := "Спасайся!" if falling and pull_ready else ("Готов" if pull_ready else ("%.1f с" % (float(p.pull_cd) / Weight.TPS) if p.pull_cd > 0 else "Недоступно"))
	var gap := 6.0
	var w := minf(204.0, (s.x - 32.0 - 3.0 * gap) / 4.0)
	var first := Vector2(s.x / 2.0 - (w + gap) * 1.5, s.y - 35.0)
	_desk_key(first, w, "RT" if gamepad_mode else "ЛКМ", fire_label, fire_status, charge_part, can_fire, urge == 1, WeightView.hot(level) if holding or urge == 1 else Color("9eb0c8"))
	_desk_key(first + Vector2(w + gap, 0), w, "A" if gamepad_mode else "Пробел", dash_label, dash_status, 1.0 - float(p.dash_cd) / maxf(1.0, sim.rules.dash_cd), can_dash, urge == 2 or (falling and can_dash and not pull_ready), EMBER if falling or urge == 2 else Color("a4bacf"))
	_desk_key(first + Vector2(2 * (w + gap), 0), w, "RB" if gamepad_mode else "ПКМ", "Перехват" if sim.rules.get("desktop",false) else "Отбор", grab_status, 1.0 - float(p.grab_cd) / maxf(1.0, sim.rules.grab_cd), grab_ready or holding, false, Color("7fd6ea"))
	_desk_key(first + Vector2(3 * (w + gap), 0), w, "LB" if gamepad_mode else "E", "К ядру", pull_status, 1.0 - float(p.pull_cd) / maxf(1.0, sim.rules.pull_cd), pull_ready, falling and pull_ready, EMBER if falling else Color("a4bacf"))
	var camera_available := sim.W > 15 and ring == null and view != null
	var commands := "LS · Движение     RS · Прицел     START · Пауза" if gamepad_mode else "WASD · Движение     ESC · Пауза     F11 · Экран"
	if camera_available: commands += ("     Y · Камера" if gamepad_mode else "     V · Камера")
	_text(font, Vector2(s.x / 2, s.y - 69), commands, 13, DIM)
	if camera_available and view.close_camera: _camera_map(s, w, gap)
	if camera_notice_t > 0 and camera_available:
		var msg := "Крупный план" if view.close_camera else "Вся арена"
		var alpha := minf(1.0,camera_notice_t*4.0)
		var badge := Rect2(s.x/2-104.0, s.y-123.0,208.0,30.0)
		pad.draw_rect(badge,Color(INK,0.92*alpha))
		_text(bold,badge.get_center(),msg,16,Color(BONE,alpha))
	var crosshair:=spot+joy_dir*maxf(72.0,view.zoom*1.8) if gamepad_mode else mouse
	var hold := p.core >= 0
	var col := WeightView.hot(sim.level(sim.cores[p.core].heat)) if hold else BONE
	for d: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		pad.draw_line(crosshair + d * 6.0, crosshair + d * 14.0, Color(INK, 0.85), 4.0)
		pad.draw_line(crosshair + d * 6.0, crosshair + d * 14.0, col, 2.0)
	_disc(crosshair, 2.5, col)
	if hold:                                         # три деления раскрутки прямо у прицела
		for n in 3:
			var a: float = sim.rules.steps[n]
			var b: float = sim.rules.steps[n + 1] if n < 2 else a + 1.0
			var from := -PI / 2 + n * TAU / 3 + 0.12
			WeightView.arc(pad, crosshair, 27, from, from + TAU / 3 - 0.24, Color(INK, 0.75), 8, 10)
			var part := clampf((sim.cores[p.core].heat - a) / (b - a), 0, 1)
			if part > 0: WeightView.arc(pad, crosshair, 27, from, from + (TAU / 3 - 0.24) * part, col, 6, 10)
		if level == 3 and p.core == 0:
			WeightView.arc(pad, crosshair, 36, -PI/2, -PI/2 + TAU * charge_part, EMBER, 2.5, 28)
	elif urge > 0: _text(bold, crosshair + Vector2(0, -36), ("RT" if urge == 1 else "A") if gamepad_mode else ("ЛКМ" if urge == 1 else "Пробел"), 22, BONE, 0, 8)

## ПК: карта крупного плана. Она показывает те же открытые сведения, что режим всей арены.
func _camera_map(s: Vector2, key_w: float, gap: float) -> void:
	var side_w := (s.x - key_w * 4.0 - gap * 3.0) * 0.5
	var width := minf(138.0, side_w - 30.0)
	if width < 84.0: return
	var h := minf(58.0, width * float(sim.H) / float(sim.W))
	var x := 17.0
	var y := s.y - h - 9.0
	var r := Rect2(x,y,width,h)
	pad.draw_rect(r.grow(5),Color("161313"))
	pad.draw_rect(r,Color("382f2b"))
	var scale := r.size / Vector2(sim.W,sim.H)
	var safe := Rect2(r.position + Vector2(sim.x0,sim.y0) / Weight.U * scale, Vector2(sim.x1-sim.x0,sim.y1-sim.y0) / Weight.U * scale)
	pad.draw_rect(safe,Color("50453d"))
	# Cache one tiny geometry texture; only refresh when the simulation changes a block.
	# No per-frame loop over hundreds of static cells. Players remain a live overlay.
	if map_instance != sim or map_state != sim.changed or map_texture == null:
		var img := Image.create(sim.W*3,sim.H*3,false,Image.FORMAT_RGBA8)
		img.fill(Color(0,0,0,0))
		for i in sim.cells.size():
			if sim.cells[i] != Weight.FREE:
				img.fill_rect(Rect2i((i % sim.W)*3,(i / sim.W)*3,2,2),Color("282320"))
		map_texture=ImageTexture.create_from_image(img)
		map_instance=sim
		map_state=sim.changed
	pad.draw_texture_rect(map_texture,r,false)
	if view.close_camera:
		var area := view._combat_box()
		var a := view.world.to_local(area.position)
		var b := view.world.to_local(area.end)
		var shown := Rect2(r.position+a*scale,(b-a)*scale).intersection(r)
		WeightView.frame(pad,shown,Color(BONE,0.54),1.0)
	for p in sim.players:
		if not p.alive: continue
		var at := r.position+Vector2(p.x,p.y)/Weight.U*scale
		if not r.has_point(at): continue
		var radius := 3.5 if p.id == 0 else 2.5
		pad.draw_circle(at,radius+1.3,Color("151212"))
		pad.draw_circle(at,radius,team[p.id])
	var txt := ("Y" if gamepad_mode else "V")+("  КРУПНО" if view.close_camera else "  ОБЗОР")
	_text(bold,Vector2(x,y-9),txt,11,DIM,1)

## На компьютере подсказки говорят про мышь и клавиши.
const SAY := [["Зажми БРОСОК, тяни палец в сторону и отпусти", "Зажми левую кнопку мыши, наведи и отпусти"], ["Зажми БРОСОК, тяни палец туда, куда бить, и отпусти", "Зажми левую кнопку мыши, наведи на врага и отпусти"],
	["Коротко коснёшься: летит в ближайшего, но бегущий увернётся. Тянешь: целься чуть впереди", "Целься чуть впереди бегущего"], ["коротко нажми БРОСОК", "щёлкни левой кнопкой"], ["веди стик вбок", "беги вбок"], ["веди стик", "беги"],
	["нажми «К ядру»", "нажми E"], ["жми «К ЯДРУ»", "жми E"], ["РЫВОК:", "РЫВОК, пробел:"], ["ОТБОР:", "ОТБОР, правая кнопка:"], ["Нажми паузу", "Нажми Esc"]]
func _pad_keys(t:String)->String:
	for q in [["ЛКМ","RT"],["ПКМ","RB"],["V —","Y —"],["Пробел","A"],["пробел","A"],["нажми E","нажми LB"],["нажми Esc","нажми Start"],["Esc","Start"],["курсором","правым стиком"],["курсор","правый стик"],["левую кнопку мыши","RT"],["правая кнопка","RB"]]:t=t.replace(q[0],q[1])
	return t
func _keys(t: String) -> String:
	if desk: for q: Array in SAY: t = t.replace(q[0], q[1])
	return _pad_keys(t) if gamepad_mode else t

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
	var seen_ := (view._combat_box() if desk else Rect2(Vector2.ZERO,s)).grow(-6)
	var i := view.offscreen_threat(p,seen_) if desk and sim.rules.get("desktop",false) else sim.incoming(p,110)
	if i >= 0:
		var at := view.on_screen(view.ball(i))
		if not seen_.has_point(at):
			_arrow(at,s,WeightView.hot(sim.cores[i].power),17.0 if desk else 30.0+5.0*sin(Time.get_ticks_msec()/45.0))
			if desk:return # a real incoming core takes priority over nearby enemy direction
	var best := -1
	var gap := 1e18
	for q in sim.players:
		if q.id == 0 or not q.alive: continue
		if seen_.has_point(view.on_screen(view.pos(q.id))): return
		var d := Vector2(q.x - p.x, q.y - p.y).length_squared()
		if d < gap:
			gap = d
			best = q.id
	if best > 0: _arrow(view.on_screen(view.pos(best)), s, Color(team[best], 0.85), 12.0 if desk else 20.0,not desk)

func _arrow(to: Vector2, s: Vector2, col: Color, size: float,filled:=true) -> void:
	var d := (to - spot).normalized()
	var room := view._combat_box().grow(-size-9.0) if desk else Rect2(Vector2.ZERO, s).grow_individual(-46 - nook, -86, -262 - nook, -52)
	var origin := Vector2(clampf(spot.x,room.position.x,room.end.x),clampf(spot.y,room.position.y,room.end.y)) if desk else spot
	var k := 1e9
	for a in 2:
		if absf(d[a]) > 0.001: k = minf(k, ((room.end[a] if d[a] > 0 else room.position[a]) - origin[a]) / d[a])
	var at := origin + d * (maxf(0.0,k) if desk else maxf(60.0,k))
	if not desk:
		var stick_ := home()
		if at.distance_to(stick_) < 150: at = Vector2(stick_.x + 170, at.y) if absf(d.y) > absf(d.x) else Vector2(at.x, stick_.y - 160)
	var n := d.orthogonal()
	if not filled:
		# Shape as well as color: hollow chevron = opponent, solid triangle = projectile.
		var tip:=at+d*size
		for side_ in [-1,1]:
			var wing:=at-d*size*0.55+n*size*float(side_)
			pad.draw_line(wing,tip,INK,7.0,true)
			pad.draw_line(wing,tip,col,3.0,true)
		return
	pad.draw_primitive(PackedVector2Array([at + d * (size + 4), at - d * (size * 0.55 + 3) + n * (size + 4), at - d * (size * 0.55 + 3) - n * (size + 4)]), PackedColorArray([INK]), PackedVector2Array())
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
