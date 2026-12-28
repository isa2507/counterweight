class_name Hud
extends CanvasLayer
## Стик, кнопка, плашки игроков, меню. Касания обрабатываем сами: нужен мультитач.

signal play(skill: float)

const INK := Color("241f47")
const CREAM := Color("fff6e6")
const YELLOW := Color("ffd23f")
var font: FontVariation
var pad: Control
var menu: Control
var over_box: Control
var skill := 0.55
var skill_btns: Array[Button] = []
var stick := Vector2.ZERO
var stick_id := -1
var stick_from := Vector2.ZERO
var stick_at := Vector2.ZERO
var fire_id := -1
var fired := false
var portrait := false
var sim: Sim
var me := 0
var titles: Array = []
var colors: Array[Color] = []
var note := ""
var note_t := 0.0
var big := ""
var big_t := 0.0
var active := false
var dead_top := 0.0             # сверху кнопки: касания там не управляют героем
var lite := false                # только управление, без плашек и таймера
var title_l: Label
var sub_l: Label
var rows: VBoxContainer
var skip: Button

func _ready() -> void:
	font = FontVariation.new()
	font.base_font = Assets.typeface("res://assets/Rubik.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 750}
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)
	_build_menu()
	_build_over()

func _panel(w: float) -> Array:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = w
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(34)
	sb.set_content_margin_all(30)
	sb.border_color = INK
	sb.set_border_width_all(5)
	sb.border_width_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	p.add_child(v)
	return [c, v]

func _label(t: String, size: int, col := INK, center := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _button(t: String, size: int, bg: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, INK)
	_skin(b, bg)
	return b

func _skin(b: Button, bg: Color) -> void:
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = bg.darkened(0.08) if st == "pressed" else bg
		s.set_corner_radius_all(22)
		s.set_content_margin_all(14)
		s.border_color = INK
		s.set_border_width_all(4)
		s.border_width_bottom = 4 if st == "pressed" else 9
		b.add_theme_stylebox_override(st, s)

func _build_menu() -> void:
	var a := _panel(600)
	menu = a[0]
	var v: VBoxContainer = a[1]
	v.add_child(_label("Импульс", 72))
	v.add_child(_label("Ставь катушку. Через 2 секунды ток ударит в четыре стороны и вынесет всех на линии.", 25, INK.lightened(0.15)))
	v.add_child(_label("Красная линия ведёт в пропасть.", 25, Color("d42446")))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	for d in [["Легко", 0.2], ["Средне", 0.55], ["Сложно", 0.95]]:
		var b := _button(d[0], 24, Color.WHITE)
		b.set_meta("v", d[1])
		b.pressed.connect(func(): skill = b.get_meta("v"); _mark_skill())
		h.add_child(b)
		skill_btns.append(b)
	_mark_skill()
	var go := _button("Играть", 40, YELLOW)
	go.pressed.connect(func(): play.emit(skill))
	v.add_child(go)

func _mark_skill() -> void:
	for b in skill_btns:
		_skin(b, Color("8fe3da") if b.get_meta("v") == skill else Color.WHITE)

func _build_over() -> void:
	var a := _panel(560)
	over_box = a[0]
	var v: VBoxContainer = a[1]
	title_l = _label("", 54)
	sub_l = _label("", 25, INK.lightened(0.15))
	v.add_child(title_l)
	v.add_child(sub_l)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	v.add_child(rows)
	var again := _button("Ещё матч", 36, YELLOW)
	again.pressed.connect(func(): play.emit(skill))
	v.add_child(again)
	var back := _button("Сменить сложность", 22, Color.WHITE)
	back.pressed.connect(func(): over_box.visible = false; menu.visible = true)
	v.add_child(back)
	over_box.visible = false
	# выбывший может не досматривать матч
	skip = _button("Новый матч", 28, YELLOW)
	skip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	skip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skip.custom_minimum_size = Vector2(260, 72)
	skip.offset_bottom = -28
	skip.offset_top = -100
	skip.pressed.connect(func(): play.emit(skill))
	skip.visible = false
	add_child(skip)

func begin(s: Sim, player: int, names: Array, cols: Array[Color]) -> void:
	colors = cols
	sim = s
	me = player
	titles = names
	menu.visible = false
	over_box.visible = false
	active = true
	fired = false
	note = ""
	stick_id = -1
	fire_id = -1
	stick = Vector2.ZERO

func finish(head: String, sub: String) -> void:
	active = false
	stick_id = -1
	stick = Vector2.ZERO
	title_l.text = head
	sub_l.text = sub
	sub_l.visible = sub != ""
	for c in rows.get_children():
		c.queue_free()
	var ps := sim.players.duplicate()
	ps.sort_custom(func(x, y): return x.place < y.place)
	for p in ps:
		var h := HBoxContainer.new()
		var l := _label("%d. %s" % [p.place, titles[p.id]], 27, INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dot := ColorRect.new()
		dot.color = colors[p.id]
		dot.custom_minimum_size = Vector2(14, 34)
		h.add_theme_constant_override("separation", 14)
		h.add_child(dot)
		h.add_child(l)
		var k := _label("выбил: %d" % p.kills, 23, INK.lightened(0.2), false)
		k.autowrap_mode = TextServer.AUTOWRAP_OFF
		h.add_child(k)
		rows.add_child(h)
	over_box.visible = true

func say(t: String) -> void:
	note = t
	note_t = 2.2

func shout(t: String, sec := 0.8) -> void:
	big = t
	big_t = sec

func take_fire() -> bool:
	var f := fired
	fired = false
	return f

func fire_pos() -> Vector2:
	var s := pad.size
	return Vector2(s.x - 150, s.y - 230) if portrait else Vector2(s.x - 140, s.y - 160)

func home() -> Vector2:
	var s := pad.size
	return Vector2(170, s.y - 230) if portrait else Vector2(150, s.y - 160)

func _input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventScreenTouch:
		if e.pressed and e.position.y < dead_top:
			return
		if e.pressed:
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
	note_t = maxf(0, note_t - dt)
	big_t = maxf(0, big_t - dt)
	skip.visible = active and sim.players[me].state == Sim.OUT and sim.players[me].t > 45
	pad.queue_redraw()

func _text(pos: Vector2, t: String, size: int, col: Color, outline := 0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0, -size * 0.35)
	if outline:
		pad.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	pad.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_pad() -> void:
	if sim == null or menu.visible:
		return
	var s := pad.size
	var top := 58.0 if portrait else 40.0
	# плашки игроков: по две с каждой стороны, в центре таймер
	var bw := 118.0
	for i in (0 if lite else 4):
		var p := sim.players[i]
		var x := 20.0 + i * (bw + 10) if i < 2 else s.x - 20 - (4 - i) * (bw + 10) + 10
		var r := Rect2(x, top - 24, bw, 48)
		var alive := p.state != Sim.OUT
		var sb := StyleBoxFlat.new()
		sb.bg_color = colors[i] if alive else Color("8d86a8")
		sb.set_corner_radius_all(24)
		sb.border_color = Color.WHITE if i == me else INK
		sb.set_border_width_all(4)
		pad.draw_style_box(sb, r)
		_text(Vector2(x + 15, top), titles[i], 19, INK if alive else Color("5d5778"), 0, HORIZONTAL_ALIGNMENT_LEFT)
		_text(Vector2(x + bw - 22, top), str(p.kills), 22, INK if alive else Color("5d5778"))
	var left := maxi(0, ceili((Sim.CRUMBLE_START - sim.tick) / 30.0))
	var ty := top + (64.0 if portrait else 0.0)
	if lite:
		pass
	elif left > 0:
		_text(Vector2(s.x / 2, ty), "Обвал через %d:%02d" % [left / 60, left % 60], 25, Color.WHITE, 10)
	else:
		_text(Vector2(s.x / 2, ty), "Арена рушится", 25, YELLOW, 10)
	if note_t > 0:
		_text(Vector2(s.x / 2, ty + 46), note, 27, Color.WHITE, 11)
	if big_t > 0:
		_text(Vector2(s.x / 2, s.y * (0.36 if portrait else 0.45)), big, 130, YELLOW, 26)
	if not active or sim.players[me].state == Sim.OUT:
		return
	# стик
	var b := stick_from if stick_id >= 0 else home()
	pad.draw_circle(b, 92, Color(INK, 0.35), true, -1, true)
	pad.draw_arc(b, 92, 0, TAU, 48, Color(1, 1, 1, 0.75), 5, true)
	var k := b + stick * 80.0
	pad.draw_circle(k, 44, CREAM, true, -1, true)
	pad.draw_arc(k, 44, 0, TAU, 40, INK, 5, true)
	# кнопка с катушкой и двумя зарядами
	var f := fire_pos()
	var free := Sim.MAX_DEVICES - sim.players[me].devices
	var r2 := 82.0 if fire_id < 0 else 76.0
	pad.draw_circle(f + Vector2(0, 8), r2, INK, true, -1, true)
	pad.draw_circle(f, r2, YELLOW if free > 0 else Color("a49fbb"), true, -1, true)
	pad.draw_arc(f, r2, 0, TAU, 56, INK, 6, true)
	var z := PackedVector2Array([Vector2(8, -48), Vector2(-28, 6), Vector2(-4, 6), Vector2(-10, 44), Vector2(28, -12), Vector2(4, -12)])
	for i in z.size():
		z[i] += f - Vector2(0, 6)
	pad.draw_colored_polygon(z, INK)
	for i in 2:
		var c := f + Vector2(-20 + i * 40, 62)
		pad.draw_circle(c, 14, INK, true, -1, true)
		pad.draw_circle(c, 9, Color("8ff5ff") if i < free else Color("6d678a"), true, -1, true)
