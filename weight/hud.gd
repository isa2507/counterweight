class_name WeightHud
extends CanvasLayer
## Управление и надписи: стик слева; справа бросок (зажать и тянуть туда, куда бить) и отбор; плашки, меню, итог.

signal play(mode: int)

const INK := Color("1a1719")
const BONE := Color("efe6d8")
const DIM := Color("c3b6a8")
const EMBER := Color("ff8a5c")
const MODES := ["Разминка", "Бой", "Сильные боты"]
const ARENAS := ["по очереди", "литейная", "котельная"]
const NAMES := ["Ты", "Решётка", "Колокол", "Клин"]
var font: FontVariation
var bold: FontVariation
var pad := Control.new()
var menu := VBoxContainer.new()
var shade := ColorRect.new()
var title: Label
var text: Label
var btns: Array[Button] = []
var again: Button
var pick: Button                 # выбор арены
var arena := 0                   # 0 по очереди, 1 литейная, 2 котельная
var sim: Weight
var team: Array[Color] = WeightView.TEAM
var atlas: Texture2D
var active := false              # управляет человек
var clean := false
var turn := Control.new()       # просьба повернуть телефон: игра только горизонтальная
var side := 0.0                  # ширина свободной полосы сбоку от поля
var stick := Vector2.ZERO
var stick_id := -1
var stick_from := Vector2.ZERO
var stick_at := Vector2.ZERO
var fire_id := -1
var fire_from := Vector2.ZERO
var pull := Vector2.ZERO         # куда тянет кнопку броска
var far := false                 # уже оттягивал: возврат пальца в середину отменяет бросок
var tap := false                 # нажатие, которое успело закончиться между тиками
var grab := false
var grab_id := -1
const WARM := [[30, 8, true], [26, 0, false], [27, 8, true], [64, 16, true], [52, 0, true], [24, 0, true], [21, 0, true], [19, 0, true], [16, 0, true]]   # размер, обводка, жирный
var warm := 0
const REACH := 78.0              # на столько тянется ручка
var big := ""
var big_t := 0.0
var hint := ""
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
	shade.color = Color(0.06, 0.05, 0.055, 0.74)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pad)
	add_child(shade)
	add_child(menu)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation", 18)
	title = _label(bold, 76, BONE)
	text = _label(font, 27, DIM)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in MODES.size():
		var b := _button(MODES[i], i == 1)
		b.pressed.connect(func(): play.emit(i))
		menu.add_child(b)
		btns.append(b)
	pick = _button("", false)
	pick.pressed.connect(func():
		arena = (arena + 1) % ARENAS.size()
		pick.text = "Арена: " + ARENAS[arena])
	pick.text = "Арена: " + ARENAS[arena]
	pick.add_theme_font_size_override("font_size", 24)
	pick.custom_minimum_size = Vector2(360, 62)
	menu.add_child(pick)
	again = _button("Ещё бой", true)
	again.pressed.connect(func(): play.emit(-1))
	again.visible = false
	add_child(again)
	turn.set_anchors_preset(Control.PRESET_FULL_RECT)
	turn.visible = false
	turn.draw.connect(_draw_turn)
	add_child(turn)

func _face(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = Assets.typeface("res://assets/Rubik.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f

func _label(f: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(l)
	return l

func _button(t: String, main: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(360, 78)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = (Color("d8542f") if main else Color("3a3337")).lightened(0.08 if st == "hover" else 0.0).darkened(0.18 if st == "pressed" else 0.0)
		s.set_corner_radius_all(6)
		s.border_width_bottom = 5
		s.border_color = Color("6e2412") if main else Color("1f1b1e")
		b.add_theme_stylebox_override(st, s)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, Color("1c1210") if main else BONE)
	return b

func show_menu(head: String, body: String, result := false) -> void:
	title.text = head
	text.text = body
	shade.visible = true
	menu.visible = true
	again.visible = false
	hint = ""
	layout()

func hide_menu() -> void:
	shade.visible = false
	menu.visible = false
	again.visible = false

func layout() -> void:
	var s := pad.get_viewport_rect().size
	var w := minf(760, s.x - 60)
	menu.size = Vector2(w, 0)
	text.custom_minimum_size = Vector2(w, 0)
	title.add_theme_font_size_override("font_size", 72)
	await get_tree().process_frame
	menu.size = Vector2(w, 0)
	menu.position = (s - menu.get_combined_minimum_size()) / 2
	menu.position.x = (s.x - w) / 2
	again.size = Vector2(300, 78)
	again.position = Vector2(s.x / 2 - 150, s.y - 110)

func shout(t: String, sec := 1.2) -> void:
	big = t
	big_t = sec

func pop(t: String) -> void:
	word = t
	word_t = 0.8

func reset() -> void:
	word_t = 0.0
	stick = Vector2.ZERO
	stick_id = -1
	fire_id = -1
	grab_id = -1
	pull = Vector2.ZERO
	far = false
	tap = false
	grab = false

## Что делают руки: [держит бросок, куда тянет, отменил, нажал отбор]
func hands() -> Array:
	var h := fire_id >= 0 or tap or Input.is_physical_key_pressed(KEY_SPACE)
	var out := [int(h), pull, far and pull == Vector2.ZERO, int(grab)]
	tap = false
	grab = false
	if fire_id < 0 and not h:
		pull = Vector2.ZERO
		far = false
	return out

func fire_pos() -> Vector2:
	var s := pad.size
	return Vector2(s.x - maxf(118, side * 0.55), s.y - 150)

func grab_pos() -> Vector2:
	return fire_pos() + Vector2(0, -196)

func home() -> Vector2:
	var s := pad.size
	return Vector2(maxf(124, side * 0.55), s.y - 150)

func _input(e: InputEvent) -> void:
	if not active or turn.visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if again.visible and again.get_global_rect().has_point(e.position):
				return
			if e.position.x < pad.size.x * 0.5:
				if stick_id < 0:
					stick_id = e.index
					stick_from = e.position
					stick_at = e.position
			elif e.position.distance_to(grab_pos()) < 84:
				grab = true
				grab_id = e.index
			elif fire_id < 0:
				fire_id = e.index
				fire_from = e.position
				pull = Vector2.ZERO
				far = false
				tap = true
		elif e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
		elif e.index == fire_id:
			fire_id = -1
		elif e.index == grab_id:
			grab_id = -1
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

func _process(dt: float) -> void:
	if turn.visible: turn.queue_redraw()
	big_t = maxf(0, big_t - dt)
	word_t = maxf(0, word_t - dt)
	pad.queue_redraw()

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
		_text(bold if q[2] else font, s / 2, "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789 .,:!?-×", q[0], Color(1, 1, 1, 0.004), 0, 0)
		if q[1]: pad.draw_string_outline(bold, s / 2, "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789:!-", HORIZONTAL_ALIGNMENT_LEFT, -1, q[0], q[1], Color(0, 0, 0, 0.004))
		warm += 1
	for i in 4:
		_plate(i, s)
	var sec := sim.tick / Weight.TPS
	_text(bold, Vector2(side / 2, 252) if side > 170 else Vector2(s.x / 2, 27), "%d:%02d" % [sec / 60, sec % 60], 30, DIM, 0, 8)
	if hint != "" and not menu.visible:
		var most := minf(860, s.x - 2 * maxf(side, 40) - 60)   # длинное переносится, а не мельчает
		var box := font.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, most, 26)
		var w := minf(box.x, most) + 44
		var h := box.y + 18
		var low := spot.y > view_mid                  # подсказка всегда на другой половине поля
		var y := s.y - 21 - h if not low else (65.0 if side <= 170 else 21.0)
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
	var b := stick_from if stick_id >= 0 else home()
	pad.draw_circle(b, 88, Color(INK, 0.42), true, -1, true)
	pad.draw_arc(b, 88, 0, TAU, 48, Color(DIM, 0.55), 3, true)
	var k := b + stick * 74.0
	pad.draw_circle(k, 41, Color("4b444a"), true, -1, true)
	pad.draw_arc(k, 41, 0, TAU, 36, Color(BONE, 0.85), 4, true)
	_draw_fire(p)
	_draw_grab(p)

## Кнопка броска: кольцо из трёх делений, внутри число - сила удара.
func _draw_fire(p: Weight.Player) -> void:
	var c := fire_pos()
	var core := sim.cores[0]
	var hold := p.core >= 0
	var caught := hold and p.core != 0
	var away := not hold and (core.state == Weight.FLY or core.state == Weight.LIE) and core.by == 0
	var ready := hold or away or core.state == Weight.HOME
	pad.draw_circle(c, 92, Color(INK, 0.55), true, -1, true)
	var lv := sim.level(sim.cores[p.core].heat) if hold else 0
	for n in 3:                                      # деления раскрутки
		var a: float = sim.rules.steps[n]
		var b: float = sim.rules.steps[n + 1] if n < 2 else a + 1.0
		var from := -PI / 2 + n * TAU / 3 + 0.06
		var part := clampf((sim.cores[p.core].heat - a) / (b - a), 0, 1) if hold else 0.0
		pad.draw_arc(c, 84, from, from + TAU / 3 - 0.12, 20, Color(DIM, 0.25), 11, true)
		if part > 0: pad.draw_arc(c, 84, from, from + (TAU / 3 - 0.12) * part, 20, WeightView.hot(lv), 13, true)
	var k := c + pull * 46.0
	var face := Color("d8542f") if ready else Color("4b444a")
	if away: face = Color("8a5a48")
	var stuck := away and core.stuck > 0            # в досках: рвать рано, но подтянуться можно
	if stuck: face = Color("4b444a")
	if away:                                         # ободок показывает, готова ли цепь подтянуть
		var cd := p.pull_cd / float(sim.rules.pull_cd)
		if cd > 0: pad.draw_arc(c, 84, -PI / 2, -PI / 2 + TAU * (1.0 - cd), 40, Color(DIM, 0.45), 6, true)
		else: pad.draw_arc(c, 84, 0, TAU, 48, BONE, 9, true)
	if hold: face = WeightView.hot(lv)
	var off := hold and far and pull == Vector2.ZERO
	if off: face = Color("4b444a")
	pad.draw_circle(k, 58, face, true, -1, true)
	if hold and pull != Vector2.ZERO:                # куда полетит
		var d := pull.normalized()
		var n := d.orthogonal()
		var t := c + d * 122.0
		pad.draw_colored_polygon(PackedVector2Array([t + d * 20, t + n * 15, t - n * 15]), BONE)
	var word_ := "Отмена" if off else ("Верни!" if caught and fire_id < 0 else (str(lv) if hold else ("Назад" if away else ("Бросок" if ready else "Ждём"))))
	if away and p.pull_cd == 0: _text(bold, c - Vector2(0, 114), "держи: к ядру", 21, BONE, 0, 8)
	if stuck: word_ = "Застряло"
	_text(bold, k, word_, 52 if hold and not off and word_.length() == 1 else 24, Color("1c1210") if ready and not off and not away else BONE)

## Отбор: после промаха остывает по кругу.
func _draw_grab(p: Weight.Player) -> void:
	var c := grab_pos()
	var cd := p.grab_cd / float(sim.rules.grab_cd)
	var can := cd <= 0 and p.core < 0 and p.open == 0
	pad.draw_circle(c, 60, Color(INK, 0.55), true, -1, true)
	pad.draw_circle(c, 50 if grab_id < 0 else 46, Color("7fd6ea") if can else Color("3c4a50"), true, -1, true)
	if cd > 0: pad.draw_arc(c, 55, -PI / 2, -PI / 2 + TAU * (1.0 - cd), 36, Color("7fd6ea"), 8, true)
	else: pad.draw_arc(c, 55, 0, TAU, 36, Color(BONE, 0.7), 4, true)
	_text(bold, c, "Отбор", 21, Color("10272d") if can else DIM)

## Плашка: имя, пластины, усиления, выбитые.
func _plate(i: int, s: Vector2) -> void:
	var p := sim.players[i]
	var w := 168.0
	var h := 50.0
	var x: float
	var y: float
	if side > 170:                                 # широкий телефон: плашки сбоку от поля
		w = minf(190, side - 16)
		x = 8.0 if i < 2 else s.x - w - 8
		y = 12 + (i % 2) * 104
		h = 92
	else:
		w = 236
		x = 8 + i * (w + 8) if i < 2 else s.x - (4 - i) * (w + 8)
		y = 4
	var tall := h > 60
	var on := 1.0 if p.alive else 0.4
	pad.draw_rect(Rect2(x, y, w, h), Color(INK, 0.86 * (0.6 + 0.4 * on)))
	pad.draw_rect(Rect2(x, y, 6, h), Color(team[i], on))
	_text(bold, Vector2(x + 16, y + 17), NAMES[i], 19, Color(BONE, on), 1)
	if p.kills > 0:
		_text(bold, Vector2(x + w - 10, y + (17 if tall else 37)), "×%d" % p.kills, 19 if tall else 16, Color(EMBER, on), 2)
	var n: int = sim.rules.hp
	var bw := (w - 26) / n if tall else 17.0
	for k in n:
		pad.draw_rect(Rect2(x + 16 + k * bw, y + 32, bw - 4, 10), Color(team[i], on) if k < p.hp else Color("4a4043"))
	var tail := x + w - (46 if p.kills > 0 else 16)
	if p.shield: _icon(Vector2(tail, y + 17) if tall else Vector2(x + w - 13, y + 14), WeightView.SHIELD, 34 if tall else 24, on)
	for u in 3:                                      # ход, жар, цепь: по три уровня
		var o := Vector2(x + 24 + u * (w - 18) / 3.0, y + 68) if tall else Vector2(x + 131 + u * 32, y + 24)
		_icon(o, WeightView.ICON[u], 28 if tall else 26, on if p.up[u] > 0 else on * 0.35)
		for lv in 3:
			var at := o + (Vector2(18 + lv * 6.5, 0) if tall else Vector2(-7 + lv * 7.0, 17))
			pad.draw_rect(Rect2(at - Vector2(2, 6 if tall else 2.5), Vector2(4.5, 12 if tall else 5)), Color(WeightView.TINT[u], on) if lv < p.up[u] else Color("4a4043"))

func _icon(at: Vector2, k: int, size: float, a := 1.0) -> void:
	var s := size * 1.95
	pad.draw_texture_rect_region(atlas, Rect2(at - Vector2(s, s) / 2, Vector2(s, s)), Rect2((k % 7) * 320, (k / 7) * 320, 320, 320), Color(1, 1, 1, a))
