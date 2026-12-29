class_name WeightHud
extends CanvasLayer
## Управление и надписи: стик слева, одна кнопка справа, плашки бойцов, меню и итог боя.

signal play(mode: int)

const INK := Color("1a1719")
const BONE := Color("efe6d8")
const DIM := Color("c3b6a8")
const EMBER := Color("ff8a5c")
const MODES := ["Разминка", "Бой", "Сильные боты"]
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
var sim: Weight
var team: Array[Color] = WeightView.TEAM
var atlas: Texture2D
var active := false              # управляет человек
var clean := false
var portrait := false
var side := 0.0                  # ширина свободной полосы сбоку от поля
var stick := Vector2.ZERO
var stick_id := -1
var stick_from := Vector2.ZERO
var stick_at := Vector2.ZERO
var fire_id := -1
var tap := false                 # нажатие, которое успело закончиться между тиками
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
	again = _button("Ещё бой", true)
	again.pressed.connect(func(): play.emit(-1))
	again.visible = false
	add_child(again)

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
	title.add_theme_font_size_override("font_size", 64 if portrait else 72)
	await get_tree().process_frame
	menu.size = Vector2(w, 0)
	menu.position = (s - menu.get_combined_minimum_size()) / 2
	menu.position.x = (s.x - w) / 2
	again.size = Vector2(300, 78)
	again.position = Vector2(s.x / 2 - 150, s.y - (300 if portrait else 110))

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
	tap = false

func held() -> int:
	var h := fire_id >= 0 or tap or Input.is_physical_key_pressed(KEY_SPACE)
	tap = false
	return int(h)

func fire_pos() -> Vector2:
	var s := pad.size
	return Vector2(s.x - 150, s.y - 170) if portrait else Vector2(s.x - maxf(118, side * 0.55), s.y - 150)

func home() -> Vector2:
	var s := pad.size
	return Vector2(160, s.y - 170) if portrait else Vector2(maxf(124, side * 0.55), s.y - 150)

func _input(e: InputEvent) -> void:
	if not active:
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
			elif fire_id < 0:
				fire_id = e.index
				tap = true
		elif e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
		elif e.index == fire_id:
			fire_id = -1
	elif e is InputEventScreenDrag and e.index == stick_id:
		stick_at = e.position
		var v := stick_at - stick_from
		if v.length() > 76.0:                         # база тянется за пальцем
			stick_from = stick_at - v.normalized() * 76.0
			v = stick_at - stick_from
		stick = v / 76.0 if v.length() > 12.0 else Vector2.ZERO

func _process(dt: float) -> void:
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
	for i in 4:
		_plate(i, s)
	var sec := sim.tick / Weight.TPS
	_text(bold, Vector2(s.x / 2, 26) if portrait else (Vector2(side / 2, 252) if side > 170 else Vector2(s.x / 2, 27)), "%d:%02d" % [sec / 60, sec % 60], 30, DIM, 0, 8)
	if hint != "" and not menu.visible:
		var f := mini(26, int(26.0 * (s.x - 70) / font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x))
		var w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x + 44
		var low := spot.y > view_mid                  # подсказка всегда на другой половине поля
		var y := (s.y - 300 if not low else 200.0) if portrait else (s.y - 46 if not low else (90.0 if side <= 170 else 46.0))
		pad.draw_rect(Rect2(s.x / 2 - w / 2, y - 25, w, 50), Color(INK, 0.86))
		pad.draw_rect(Rect2(s.x / 2 - w / 2, y - 25, 5, 50), EMBER)
		_text(font, Vector2(s.x / 2, y), hint, f, BONE)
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
	var c := fire_pos()                             # кнопка показывает накал, а подпись - что она сделает
	var core := sim.cores[0]
	var spin := p.core >= 0
	var lost := not spin and (core.state == Weight.LOOSE or core.by != 0)
	var catch_ := not spin and sim.incoming(p, sim.rules.parry) >= 0
	var r := 86.0 if fire_id < 0 else 81.0
	var face := Color("d8542f")
	if spin: face = Color("7a2f16")
	elif catch_: face = Color("7fd6ea")
	elif lost: face = Color("4b444a")
	pad.draw_circle(c, r, Color(INK, 0.72), true, -1, true)
	pad.draw_circle(c, r - 9, face, true, -1, true)
	pad.draw_arc(c, r - 4, 0, TAU, 56, Color(DIM, 0.30), 9, true)
	pad.draw_arc(c, r - 4, -PI / 2 + TAU * sim.rules.white / 3000.0, -PI / 2 + TAU, 14, Color(1, 1, 1, 0.55), 9, true)     # отсюда бросок убивает
	if spin:
		var h := sim.cores[p.core]
		var col := WeightView.hot(h.heat)
		if h.over > 0 and (h.over / 4) % 2: col = Color("ff5236")
		pad.draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * maxf(0.02, h.heat / 3000.0), 56, col, 11, true)
		_text(bold, c - Vector2(0, 0), "Насмерть" if h.heat >= sim.rules.white else "Бросай", 25 if h.heat < sim.rules.white else 23, Color.WHITE if h.heat >= sim.rules.white else BONE)
	elif lost and core.state == Weight.LOOSE:
		pad.draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * (1.0 - clampf(core.forge / float(sim.rules.forge), 0, 1)), 40, team[0], 9, true)
		_text(bold, c, "Лови!" if catch_ else "Сорвано", 23, BONE)
	else:
		_text(bold, c, "Лови!" if catch_ else ["Крути", "", "Назад", "Назад", "Держи", ""][core.state], 28, Color("1c1210"))
	for mark: float in [sim.rules.warm / 3000.0, sim.rules.white / 3000.0]:
		pad.draw_arc(c, r - 4, -PI / 2 + TAU * mark - 0.03, -PI / 2 + TAU * mark + 0.03, 4, INK, 13, true)

## Плашка: имя, пластины, усиления, выбитые.
func _plate(i: int, s: Vector2) -> void:
	var p := sim.players[i]
	var w := 168.0
	var h := 50.0
	var x: float
	var y: float
	if portrait:
		w = (s.x - 50) / 4
		x = 10 + i * (w + 10)
		y = 48
	elif side > 170:                                 # широкий телефон: плашки сбоку от поля
		w = minf(190, side - 16)
		x = 8.0 if i < 2 else s.x - w - 8
		y = 12 + (i % 2) * 104
		h = 92
	else:
		w = 236
		x = 8 + i * (w + 8) if i < 2 else s.x - (4 - i) * (w + 8)
		y = 4
	var tall := h > 60 or portrait
	if portrait: h = 92
	var on := 1.0 if p.alive else 0.4
	pad.draw_rect(Rect2(x, y, w, h), Color(INK, 0.86 * (0.6 + 0.4 * on)))
	pad.draw_rect(Rect2(x, y, 6, h), Color(team[i], on))
	_text(bold, Vector2(x + 16, y + 17), NAMES[i], 19, Color(BONE, on), 1)
	if p.kills > 0 and (tall or p.curse < 0):
		_text(bold, Vector2(x + w - 10, y + (17 if tall else 37)), "×%d" % p.kills, 19 if tall else 16, Color(EMBER, on), 2)
	var n: int = sim.rules.hp
	var bw := (w - 26) / n if tall else 17.0
	for k in n:
		pad.draw_rect(Rect2(x + 16 + k * bw, y + 32, bw - 4, 10), Color(team[i], on) if k < p.hp else Color("4a4043"))
	var tail := x + w - (46 if p.kills > 0 else 16)
	if p.shield: _icon(Vector2(tail, y + 17) if tall else Vector2(x + w - 13, y + 14), WeightView.SHIELD, 34 if tall else 24, on)
	if p.curse >= 0: _icon(Vector2(tail - 26, y + 17) if tall else Vector2(x + w - 13, y + 37), WeightView.SKULL, 34 if tall else 24, on)
	for u in 3:                                      # ход, жар, цепь: по три уровня
		var o := Vector2(x + 24 + u * (w - 18) / 3.0, y + 68) if tall else Vector2(x + 131 + u * 32, y + 24)
		_icon(o, WeightView.ICON[u], 28 if tall else 26, on if p.up[u] > 0 else on * 0.35)
		for lv in 3:
			var at := o + (Vector2(18 + lv * 6.5, 0) if tall else Vector2(-7 + lv * 7.0, 17))
			pad.draw_rect(Rect2(at - Vector2(2, 6 if tall else 2.5), Vector2(4.5, 12 if tall else 5)), Color(WeightView.TINT[u], on) if lv < p.up[u] else Color("4a4043"))

func _icon(at: Vector2, k: int, size: float, a := 1.0) -> void:
	var s := size * 1.95
	pad.draw_texture_rect_region(atlas, Rect2(at - Vector2(s, s) / 2, Vector2(s, s)), Rect2((k % 7) * 320, (k / 7) * 320, 320, 320), Color(1, 1, 1, a))
