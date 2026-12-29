class_name FightHud
extends CanvasLayer
## Управление и надписи теста: стик слева, кнопка справа, сверху плашки игроков и выбор показа.

signal scene(n: int)
signal hold_mode(on: bool)

const INK := Color("0e1226")
const PAPER := Color("f4ecdc")
const COPPER := Color("e8893a")
const SCENES := ["Бой", "Толчок", "Цепь", "Край", "Столкновение", "Удержание"]
var font: FontVariation
var pad := Control.new()
var bar: Control
var btns: Array[Button] = []
var hold_btn: Button
var again: Button
var stick := Vector2.ZERO
var stick_id := -1
var stick_from := Vector2.ZERO
var stick_at := Vector2.ZERO
var fire_id := -1
var fired := false
var portrait := false
var sim: Fight
var me := 0
var team: Array[Color] = []
var names := ["Ты", "Вольт", "Ампер", "Искра"]
var note := ""                  # пояснение внизу
var big := ""
var big_t := 0.0
var play := false               # управляет человек
var clean := false              # снимок без кнопок

func _ready() -> void:
	font = FontVariation.new()
	font.base_font = Assets.typeface("res://assets/Rubik.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)
	bar = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 8)
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(bar)
	for i in SCENES.size():
		var b := _button(SCENES[i])
		b.pressed.connect(func(): scene.emit(i))
		btns.append(b)
	hold_btn = _button("")
	hold_btn.toggle_mode = true
	hold_btn.toggled.connect(func(on): hold_text(on); hold_mode.emit(on))
	again = Button.new()
	again.text = "Ещё бой"
	_skin(again, COPPER, 30, INK)
	again.custom_minimum_size = Vector2(240, 76)
	again.pressed.connect(func(): scene.emit(0))
	again.visible = false
	add_child(again)

func hold_text(on: bool) -> void:
	hold_btn.text = "Бой с удержанием: да" if on else "Бой с удержанием: нет"
	hold_btn.set_pressed_no_signal(on)

func _button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	_skin(b, Color(INK, 0.72), 19, PAPER)
	bar.add_child(b)
	return b

func _skin(b: Button, bg: Color, size: int, ink: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(st, ink)
	for st in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, INK)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = COPPER if st.contains("pressed") else bg
		s.set_corner_radius_all(12)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 9
		s.content_margin_bottom = 9
		s.border_color = Color(COPPER, 0.7)
		s.set_border_width_all(2)
		b.add_theme_stylebox_override(st, s)

func choose(n: int) -> void:
	for i in btns.size():
		btns[i].toggle_mode = true
		btns[i].set_pressed_no_signal(i == n)
	again.visible = false

func layout() -> void:
	var s := pad.get_viewport_rect().size
	bar.visible = not clean
	again.position = Vector2(s.x * 0.5 - 120, s.y - (330 if portrait else 96))
	if portrait:
		bar.position = Vector2(16, 16)
		bar.size = Vector2(s.x - 32, 0)
	else:
		bar.position = Vector2(s.x * 0.5 - 470, 8)
		bar.size = Vector2(940, 0)

func shout(t: String, sec := 1.2) -> void:
	big = t
	big_t = sec

func take_fire() -> int:
	var f := int(fired) | (2 if fire_id >= 0 or Input.is_physical_key_pressed(KEY_SPACE) else 0)
	fired = false
	return f

func fire_pos() -> Vector2:
	var s := pad.size
	return Vector2(s.x - 150, s.y - 200) if portrait else Vector2(s.x - 130, s.y - 150)

func home() -> Vector2:
	var s := pad.size
	return Vector2(160, s.y - 200) if portrait else Vector2(140, s.y - 150)

func _input(e: InputEvent) -> void:
	if not play:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if bar.get_global_rect().grow(6).has_point(e.position) or (again.visible and again.get_global_rect().has_point(e.position)):
				return
			if e.position.x < pad.size.x * 0.5 and stick_id < 0:
				stick_id = e.index
				stick_from = e.position
				stick_at = e.position
			elif e.position.x >= pad.size.x * 0.5:
				fire_id = e.index
				fired = true
		elif e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
		elif e.index == fire_id:
			fire_id = -1
	elif e is InputEventScreenDrag and e.index == stick_id:
		stick_at = e.position
		var v := stick_at - stick_from
		if v.length() > 80.0:                    # база тянется за пальцем
			stick_from = stick_at - v.normalized() * 80.0
			v = stick_at - stick_from
		stick = v / 80.0 if v.length() > 14.0 else Vector2.ZERO
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		fired = true

func _process(dt: float) -> void:
	big_t = maxf(0, big_t - dt)
	pad.queue_redraw()

func _text(pos: Vector2, t: String, size: int, col: Color, align := 0) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2([w / 2, 0.0, w][align], -size * 0.35)
	pad.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 5), Color(INK, 0.85))
	pad.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_pad() -> void:
	if sim == null:
		return
	var s := pad.size
	if not clean:
		for i in 4:
			_plate(i, s)
	if note != "":
		var a := note
		if portrait:                             # узкий экран: в две строки
			var cut := note.find(" ", note.length() / 2)
			a = note.substr(0, cut)
			_text(Vector2(s.x / 2, s.y - 394), note.substr(cut + 1), 24, PAPER)
		_text(Vector2(s.x / 2, s.y - (430 if portrait else 26)), a, 24, PAPER)
	if big_t > 0:
		_text(Vector2(s.x / 2, s.y * (0.40 if portrait else 0.46)), big, 92, Color("ffd9a0"))
	if not play or sim.players[me].state == Fight.OUT:
		return
	var b := stick_from if stick_id >= 0 else home()
	pad.draw_circle(b, 90, Color(INK, 0.38), true, -1, true)
	pad.draw_arc(b, 90, 0, TAU, 48, Color(COPPER, 0.85), 4, true)
	var k := b + stick * 78.0
	pad.draw_circle(k + Vector2(0, 4), 42, Color(INK, 0.6), true, -1, true)
	pad.draw_circle(k, 40, PAPER, true, -1, true)
	pad.draw_circle(k - Vector2(8, 10), 20, Color(1, 1, 1, 0.5), true, -1, true)
	var f := fire_pos()
	var p := sim.players[me]
	var free := sim.coils(p) - p.devices
	var r := 78.0 if fire_id < 0 else 72.0
	pad.draw_circle(f + Vector2(0, 6), r, Color(INK, 0.7), true, -1, true)
	pad.draw_circle(f, r, COPPER if free > 0 else Color("6b6f86"), true, -1, true)
	pad.draw_arc(f, r - 5, PI * 1.05, PI * 1.75, 24, Color(1, 1, 1, 0.55), 5, true)
	pad.draw_arc(f, r, 0, TAU, 56, Color(INK, 0.9), 4, true)
	for i in 5:                                     # катушка: витки
		pad.draw_line(f + Vector2(-24 + i * 1.5, -26 + i * 11), f + Vector2(24 - i * 1.5, -30 + i * 11), INK, 6, true)
	for i in sim.coils(p):
		var c := f + Vector2((i - (sim.coils(p) - 1) / 2.0) * 32, 50)
		pad.draw_circle(c, 11, INK, true, -1, true)
		pad.draw_circle(c, 7, Color("9ff0ff") if i < free else Color("3d4160"), true, -1, true)

## Плашка: цвет, имя, выбивания и уровни усилений.
func _plate(i: int, s: Vector2) -> void:
	var p := sim.players[i]
	var w := 168.0
	var h := 62.0
	var x := 14.0 if i % 2 == 0 else s.x - w - 14
	var y := (150.0 if portrait else 70.0) + (i / 2) * (h + 10)
	var alive := p.state != Fight.OUT
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.74 if alive else 0.45)
	sb.set_corner_radius_all(12)
	sb.border_color = team[i] if alive else Color("4a4e66")
	sb.border_width_left = 8
	pad.draw_style_box(sb, Rect2(x, y, w, h))
	var ink := PAPER if alive else Color("8a8ea6")
	_text(Vector2(x + 20, y + 19), names[i], 20, ink, 1)
	_text(Vector2(x + w - 12, y + 19), str(p.kills), 24, Color("ffd9a0") if alive else ink, 2)
	var cols := [Color("38cfe0"), Color("ffb62e"), Color("f0506e")]
	var top := [sim.rules.speed.size() - 1, sim.rules.coils.size() - 1, sim.rules.force.size() - 1]
	var q := x + 25
	for k in 3:
		for n in top[k]:
			var on: bool = n < p.up[k]
			pad.draw_circle(Vector2(q, y + 45), 7, cols[k] if on else Color(cols[k], 0.18), true, -1, true)
			if not on:
				pad.draw_arc(Vector2(q, y + 45), 7, 0, TAU, 20, Color(cols[k], 0.6), 1.5, true)
			q += 19
		q += 9
