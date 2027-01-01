class_name WeightDesk
extends RefCounted
## Экран боя на компьютере: арена во весь экран, без полос и рамок. Сверху лица бойцов и время, снизу четыре действия.
## Здоровье видно на броне самого бойца, сила броска на курсоре: одна дуга, две, три. Картинки печатает art/weight/print.

const INK := Color("1a1719")
const BONE := Color("efe6d8")
const DIM := Color("c3b6a8")
const EMBER := Color("ff8a5c")
const COLD := Color("9be7ef")
const KEYS := [["ЛКМ", "Пробел", "ПКМ", "E", "F", "Q"], ["RT", "A", "RB", "LB", "X", "Y"]]
const SAYS := ["Удар", "Рывок", "Блок", "К ядру"]
const SAYS_RING := ["Бросок", "Рывок", "Перехват", "К ядру"]
const HOW := {"steam": WeightView.GRATE, "blast": WeightView.BOILER, "burst": WeightView.TOOL_BLAST, "ram": WeightView.TOOL_RAM, "fall": WeightView.RIFT, "event": WeightView.RIFT}      # чем выбит; остальное - ядром
const WARM := [[26, 8, true], [26, 0, true], [19, 0, false], [24, 8, true], [14, 6, true], [13, 6, true], [58, 16, 2], [92, 20, 2], [27, 8, true], [22, 8, true], [18, 6, false], [16, 6, false], [12, 0, true]]      # буквы этих размеров рисуются заранее
var h: WeightHud
var sight: Image                       # четыре прицела в ряд, по 128 px
var sights: Texture2D
var cross: Array[ImageTexture] = []
var cross_px := 0
var tone := -2                         # какой курсор сейчас: -1 обычная стрелка, 0..3 сила
var feed := []                         # кто кого выбил
var deny := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]       # какие гнёзда дёргаются: нажато рано
var plate: GradientTexture2D           # мягкая тень под строкой
var shade: GradientTexture2D           # и под верхним рядом
var high := Control.new()              # лица и часы
var low := Control.new()               # кнопки. Оба бледнеют, когда под ними идёт бой
var veil := 0.0                        # бой проступает из темноты

func _init(hud: WeightHud) -> void:
	h = hud
	sight = Image.new()
	sight.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/weight/rich/cursor.webp"))
	sights = WeightView.picture("rich/cursor")
	plate = _fade([0.0, 0.22, 0.78, 1.0], [0.0, 0.72, 0.72, 0.0], Vector2(1, 0))
	shade = _fade([0.0, 1.0], [0.62, 0.0], Vector2(0, 1))
	for c: Control in [high, low]:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # лица и ядра нарисованы крупно, а стоят мелко
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.visible = false
		h.add_child(c)
		h.move_child(c, h.pad.get_index() + 1)
	high.draw.connect(_draw_high)
	low.draw.connect(_draw_low)

func _fade(at: Array, how: Array, to: Vector2) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.width = 128 if to.x > 0 else 4
	t.height = 4 if to.x > 0 else 64
	t.fill_to = to
	t.gradient = Gradient.new()
	t.gradient.offsets = PackedFloat32Array(at)
	t.gradient.colors = PackedColorArray(how.map(func(a: float) -> Color: return Color(0.055, 0.045, 0.05, a)))
	return t

func clear() -> void:
	feed.clear()
	deny.fill(0.0)
	veil = 1.0

## Нажал, а действие ещё не готово и за время ожидания не поспеет: гнездо дёргается, звучит глухой щелчок. Отвечает, было ли такое.
func tried(what: Array, p: Weight.Player) -> bool:
	var sim := h.sim
	var soon := int(sim.rules.buffer)
	var out := false
	for n in [1, 2, 3, 4]:
		var at: int = 4 + (int(what[6]) >> 2 & 1) if n == 4 and what.size() > 6 else n
		if n == 4 and p.trick < 0 or what.size() <= [0, 5, 3, 4, 6][n] or not what[[0, 5, 3, 4, 6][n]]: continue
		var late := false
		match n:
			1: late = maxi(p.dash_cd, p.open) > soon or p.tied > soon
			2: late = maxi(p.grab_cd, p.open) > soon
			3: late = not sim.can_pull(p) and not p.hook and p.pull == 0 and (p.pull_cd > soon or sim.cores[h.me].state == Weight.HOME)
			4:
				var kind := Trick.kind(p, at - 4)
				late = p.uses <= 0 or p.trick_cd > soon or p.armed > 0 or kind == Trick.WALL and not Trick.peek(p, at - 4, Trick.can.bind(sim, p)) or kind == Trick.KICK and Trick.lying(sim, p) == null
		if late and p.alive:
			deny[at] = 1.0
			out = true
	return out

func fell(by: int, who: int, how: String) -> void:
	feed.append({"by": by, "who": who, "how": how, "t": 0.0})
	if feed.size() > 4: feed.pop_front()

func tick(dt: float) -> void:
	var on := h.desk and h.pad.visible and h.sim != null and not h.clean
	high.visible = on
	low.visible = on and h.keys and h.active and h.sim.players[h.me].alive and not h.menu.visible
	if on:
		var s := h.pad.size
		var wide := 480.0 if _two() else 262.0 if h.sim.PLAYERS > 4 else 200.0
		high.modulate.a = move_toward(high.modulate.a, 0.38 if _busy(Rect2(s.x / 2 - wide, 0, wide * 2, 66)) else 1.0, dt * 6.0)
		low.modulate.a = move_toward(low.modulate.a, 0.38 if _busy(Rect2(s.x / 2 - 205, s.y - 96, 410, 96)) else 1.0, dt * 6.0)
		high.queue_redraw()
		low.queue_redraw()
	veil = maxf(0.0, veil - dt * 3.6)
	for q: Dictionary in feed: q.t += dt
	for n in 6: deny[n] = maxf(0.0, deny[n] - dt * 4.0)
	feed = feed.filter(func(q: Dictionary) -> bool: return q.t < 4.5)

## Под кнопками живой боец или опасное ядро.
func _busy(r: Rect2) -> bool:
	if h.menu.visible or h.view.cur.is_empty(): return false
	var room := r.grow(h.view.zoom * 0.35)
	for p in h.sim.players: if p.alive and room.has_point(h.view.on_screen(h.view.pos(p.id))): return true
	for c in h.sim.cores: if c.live() and room.has_point(h.view.on_screen(h.view.ball(c.id))): return true
	return false

## Курсор рисует сама система: он идёт за рукой без опоздания на кадр. Размер растёт вместе с окном.
func point(level: int) -> void:
	if DisplayServer.get_name() == "headless": return
	var win := h.get_window()
	var px := 50.0 * win.size.y / maxf(1.0, h.pad.size.y)
	if OS.has_feature("macos") or OS.has_feature("web"): px /= maxf(1.0, DisplayServer.screen_get_scale(win.current_screen))      # там картинку курсора меряют в точках, а не в пикселях
	var n := clampi(roundi(px / 8.0) * 8, 32, 128)
	if n != cross_px:
		cross_px = n
		tone = -2
		cross.clear()
		for k in 4:
			var img := sight.get_region(Rect2i(k * 128, 0, 128, 128))
			if n != 128: img.resize(n, n, Image.INTERPOLATE_LANCZOS)
			cross.append(ImageTexture.create_from_image(img))
	if level == tone: return
	tone = level
	if level < 0: Input.set_custom_mouse_cursor(null)
	else: Input.set_custom_mouse_cursor(cross[level], Input.CURSOR_ARROW, Vector2(n, n) / 2.0)

# ---------- рисование ----------
var on_: CanvasItem                    # куда сейчас рисуем
func _draw_high() -> void:
	if h.sim == null: return
	on_ = high
	var s := high.size
	if veil > 0.0: high.draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.03, 0.03, veil))
	if _two(): _versus(s)
	else: _strip(s)
	on_ = h.pad

func _draw_low() -> void:
	if h.sim == null: return
	on_ = low
	_actions(h.sim.players[h.me], low.size)
	on_ = h.pad

func draw(s: Vector2) -> void:
	on_ = h.pad
	if h.meter != "": _text(h.font, Vector2(s.x / 2, s.y - 118), h.meter, 14, DIM, 0, 6)
	if h.menu.visible: return
	_feed(s)
	var p := h.sim.players[h.me]
	if h.active:
		var q := h.pause_pos()
		var near := h.mouse.distance_to(q) < 26.0 and not h.gamepad_mode
		for x: float in [-6.0, 6.0]:
			on_.draw_rect(Rect2(q + Vector2(x - 4, -11), Vector2(8, 22)), Color(INK, 0.7))
			on_.draw_rect(Rect2(q + Vector2(x - 2.5, -9.5), Vector2(5, 19)), Color(BONE, 1.0 if near else 0.62))
	if h.active and p.alive and h.gamepad_mode: _aim(p)
	_words(p, s)

func _text(f: Font, at: Vector2, t: String, size: int, col: Color, align := 0, line := 0) -> void: h.write(on_, f, at, t, size, col, align, line)
func _disc(at: Vector2, r: float, col: Color) -> void: WeightView.disc(on_, h.atlas, at, r, col)

func _clock(at: Vector2, sec: int) -> void: _text(h.bold, at, "%d:%02d" % [sec / 60, sec % 60], 26, BONE, 0, 8)

func _strip(s: Vector2) -> void:
	if h.sim.descent != null:
		_delve(s)
		return
	var n := h.sim.PLAYERS
	var r := 19.0 if n > 4 else 25.0
	var each := r * 2.0 + 11.0
	var x := s.x / 2 - (96.0 + n * each) / 2.0             # часы и все головы одной полосой: два ряда по четыре читались как команды
	high.draw_rect(Rect2(x, r - 3.0, 84, 34), INK)
	_clock(Vector2(x + 42, 14.0 + r), h.sim.tick / Weight.TPS)
	var said := h.tip
	if said.begins_with("Осталось") and h.sim.tick < 900: said = "Каждый за себя"
	var calm := (h.sim.giant == null or not h.sim.giant.alive()) and h.sim.coming() <= 0 and h.sim.omen == null
	if said != "" and (calm or said.begins_with("Обвал")): _text(h.bold, Vector2(s.x / 2, 30.0 + r * 2.0), said, 18, EMBER if said.begins_with("Обвал") else BONE, 0, 6)
	_boss(s)
	_alarm(s)
	for i in n: face(i, Vector2(x + 96.0 + each * (i + 0.5), 14.0 + r), r, not h.sim.rules.block)      # здоровье у каждого над головой, здесь только кто жив

## Кампания: часы и цепь залов, у последнего под ними здоровье хозяина с засечками, где он меняется.
var master_ := 1.0
func _delve(s: Vector2) -> void:
	var d := h.sim.descent
	var mid := s.x / 2
	high.draw_rect(Rect2(mid - 148, 14, 84, 34), INK)
	_clock(Vector2(mid - 106, 31), h.sim.tick / Weight.TPS)
	on_.draw_line(Vector2(mid - 34, 31), Vector2(mid + 130, 31), INK, 9.0)
	on_.draw_line(Vector2(mid - 34, 31), Vector2(mid + 130, 31), Color("8d8479"), 4.0)
	for n in Descent.ROOMS.size():
		var at := Vector2(mid - 34 + n * 54.0, 31)
		var r := 21.0 if n == 3 else 16.0
		_disc(at, r + 3.0, INK)
		Heroes.face(on_, [9, 10, 11, 8][n], at, r, Color.WHITE if n == d.room else Color(0.42, 0.40, 0.42))
		if n == d.room: WeightView.hoop(on_, h.atlas, at, r + 2.0, BONE, true)
		if n < d.room:
			for w: Array in [[7.0, INK], [3.5, Color("e2502c")]]:
				on_.draw_line(at - Vector2(10, 10), at + Vector2(10, 10), w[1], w[0], true)
				on_.draw_line(at + Vector2(10, -10), at + Vector2(-10, 10), w[1], w[0], true)
	if d.boss < 0 or not h.sim.players[d.boss].alive:
		if h.tip != "": _text(h.bold, Vector2(mid, 70), h.tip, 18, BONE, 0, 8)
		return
	var p := h.sim.players[d.boss]
	var part := p.hp / float(p.full)
	master_ = 1.0 if h.sim.tick < 5 else maxf(part, master_ - 0.006)
	var w := minf(560.0, s.x * 0.46)
	var bar := Rect2(mid - w / 2, 66, w, 18)
	on_.draw_rect(bar.grow(5.0), INK)
	on_.draw_rect(bar, Color("4a4043"))
	on_.draw_rect(Rect2(bar.position, Vector2(w * master_, 18)), Color("fff6e6"))
	on_.draw_rect(Rect2(bar.position, Vector2(w * part, 18)), WeightView.GAPE if h.sim.exposed(p) else Color("c2453c"))
	for k in range(1, p.full): on_.draw_rect(Rect2(bar.position + Vector2(w * k / p.full - 1.0, 0), Vector2(2, 18)), Color(INK, 0.45))
	for k in [1, 2]: on_.draw_rect(Rect2(bar.position + Vector2(w * k / 3.0 - 2.5, -4), Vector2(5, 26)), INK)
	_text(h.bold, Vector2(mid, 100), "Литейщик открыт" if h.sim.exposed(p) else "Литейщик в броне", 17, WeightView.GAPE if h.sim.exposed(p) else BONE, 0, 8)

## Голова великана с листа его частей.
func _iron(at: Vector2, r: float, a := 1.0) -> void:
	var t := WeightView.sheet("rich/giant")
	_disc(at, r + 3.0, Color(INK, 0.9 * a))
	on_.draw_set_transform(at, PI / 2)
	on_.draw_texture_rect_region(t, Rect2(-r * 1.18, -r * 1.12, r * 2.24, r * 2.24), Rect2(1280 + 120, 120, 400, 400), Color(1, 1, 1, a))
	on_.draw_set_transform(Vector2.ZERO)

## Великан на поле: его здоровье одной полосой под часами. Засечка посередине - там он приходит в ярость.
var boss := 1.0
func _boss(s: Vector2) -> void:
	var g := h.sim.giant
	if g == null:
		boss = 1.0
		return
	if not g.alive(): return
	var part := g.hp / float(g.most)
	boss = maxf(part, boss - 0.006)
	var w := minf(420.0, s.x * 0.36)
	var bar := Rect2(s.x / 2 - w / 2 + 16.0, 82, w, 13)
	on_.draw_rect(bar.grow(4.0), Color(INK, 0.92))
	on_.draw_rect(bar, Color("4a4043"))
	on_.draw_rect(Rect2(bar.position, Vector2(w * boss, 13)), Color("fff6e6"))
	on_.draw_rect(Rect2(bar.position, Vector2(w * part, 13)), Color("e2502c") if g.rage else Color("d9cdb4"))
	for k in range(1, 10): on_.draw_rect(Rect2(bar.position + Vector2(w * k / 10.0 - 1.0, 0), Vector2(2, 13)), Color(INK, 0.95 if k == 5 else 0.35))
	_iron(Vector2(bar.position.x - 18.0, 88), 17.0)
	_text(h.bold, Vector2(bar.get_center().x, 106), "Железный великан", 14, BONE, 0, 6)

## До удара арены: большие секунды под часами, пока не бьёт.
func _alarm(s: Vector2) -> void:
	var o := h.sim.omen
	var left := h.sim.coming()
	if o != null and not o.parts.is_empty(): left = o.left(o.parts[0])
	if left <= 0: return
	var sec := ceili(left / 60.0)
	var beat := 1.0 + 0.25 * pow(1.0 - (left % 60) / 60.0 if left % 60 > 0 else 0.0, 6)
	on_.draw_set_transform(Vector2(s.x / 2, 86), 0, Vector2.ONE * 1.7 * beat)
	_text(h.bold, Vector2.ZERO, str(sec), 26, Color("ff6a4a"), 0, 8)
	on_.draw_set_transform(Vector2.ZERO)

func _two() -> bool: return h.duel_round > 0 and h.sim.PLAYERS == 2 or not h.duo.is_empty()

## Один на один: два больших лица по сторонам от часов и броня во всю ширину. В дуэли под часами выигранные раунды.
func _versus(s: Vector2) -> void:
	var mid := s.x / 2
	var last: bool = not h.duo.is_empty()
	var slide := 260.0 * pow(maxf(0.0, 1.0 - h.duo_t / 0.35), 3) if last else 0.0      # в финале вылетают с двух сторон
	high.draw_rect(Rect2(mid - 42, 8, 84, 34), INK)
	_clock(Vector2(mid, 26), h.sim.tick / Weight.TPS if last else maxi(0, int(h.sim.rules.limit) - h.sim.tick / Weight.TPS))
	if h.tip != "" and not h.tip.begins_with("Осталось"): _text(h.bold, Vector2(mid, 60 if last else 76), h.tip, 14, EMBER, 0, 6)
	for side_ in 2:
		var i: int = h.duo[side_] if last else (side_ + h.me) % 2
		var way := -1.0 if side_ == 0 else 1.0
		var at := Vector2(mid + way * (92.0 + slide), 42)
		face(i, at, 32.0, false)
		var x := at.x + way * 46.0
		var name_: String = h.names[i]
		_text(h.bold, Vector2(x, 20), name_, 22, BONE, 2 if side_ == 0 else 1, 8)
		var n := int(h.sim.rules.hp)
		var w := 300.0 / n
		var weak := h.sim.players[i].alive and h.sim.players[i].hp == 1
		high.draw_rect(Rect2(x - (300.0 if side_ == 0 else 0.0), 37, 300, 19).grow(3.0), INK if not weak else Color(EMBER, 0.65 + 0.35 * sin(Time.get_ticks_msec() / 90.0)))
		for k in n:
			var q := Rect2(x + way * (k * w) - (w - 4.0 if side_ == 0 else 0.0), 38, w - 4.0, 17)
			_pip(q, i, k)
		if last: continue
		var _side := side_
		for k in 2:                                      # раунды: две лунки у часов
			var won := k < (h.duel_score.x if _side == 0 else h.duel_score.y)
			var hole := Vector2(mid + way * (12.0 + k * 17.0), 52)
			_disc(hole, 7.0, Color(INK, 0.9))
			_disc(hole, 5.0, h.team[i] if won else Color("4a4043"))

func _pip(q: Rect2, i: int, k: int) -> void:
	var p := h.sim.players[i]
	on_.draw_rect(q.grow(1.5), Color(INK, 0.85))
	on_.draw_rect(q, h.team[i] if k < p.hp else Color("4a4043"))
	if h.hurt[i] > 0 and k >= p.hp and k < p.hp + h.lost[i]: on_.draw_rect(q.grow(6.0 * (1.0 - h.hurt[i])), Color(1.0, 0.93, 0.84, h.hurt[i]))

func face(i: int, at: Vector2, r: float, pips := true) -> void:
	var p := h.sim.players[i]
	var on := p.alive or h.ring != null and p.hp > 0
	var hit: float = h.hurt[i]
	if hit > 0: at.x += sin(hit * 34.0) * 6.0 * hit * hit
	_disc(at, r + 4.0, Color(INK, 0.85))
	Heroes.face(on_, h.view.cast[i], at, r, Color.WHITE.lerp(Color(1.7, 1.35, 1.2), hit) if on else Color(0.34, 0.33, 0.37))
	WeightView.hoop(on_, h.atlas, at, r + 1.0, h.team[i] if on else Color("544b4e"), true)
	if i == h.me and on: WeightView.hoop(on_, h.atlas, at, r + 4.0, Color.WHITE)
	if not on:                                           # выбит: перечёркнут
		var d := r * 0.62
		for w: Array in [[7.0, INK], [3.5, Color("e2502c")]]:
			on_.draw_line(at - Vector2(d, d), at + Vector2(d, d), w[1], w[0], true)
			on_.draw_line(at + Vector2(d, -d), at + Vector2(-d, d), w[1], w[0], true)
		return
	if h.ring != null:
		var part := clampf(1.0 - p.crack / 100.0, 0.0, 1.0)
		WeightView.arc(on_, at, r + 6.0, -PI / 2, -PI / 2 + TAU * part, WeightView.plating(part), 3.0, 24)
	if p.kills > 0:
		var q := at + Vector2(r * 0.80, -r * 0.62)
		_disc(q, 9.0, INK)
		_text(h.bold, q, str(p.kills), 12, EMBER)
	if not pips: return
	var n := int(h.sim.rules.hp)
	for k in n: _pip(Rect2(at.x + (k - (n - 1) / 2.0) * 12.0 - 4.5, at.y + r + 7.0, 9, 4), i, k)

## Кто кого выбил: лицо, чем, лицо. Держится четыре секунды.
func _feed(s: Vector2) -> void:
	var y := 78.0 if h.sim.giant == null else 116.0
	for q: Dictionary in feed:
		var a := minf(1.0, (4.5 - q.t) * 2.5)
		var slide := 46.0 * pow(maxf(0.0, 1.0 - q.t / 0.16), 2)
		var who: String = h.names[q.who]
		var by: String = h.names[q.by] if q.by >= 0 and q.by != q.who else ""
		var w1 := h.bold.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var w2 := h.bold.get_string_size(by, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var x := s.x - 22.0 + slide
		_text(h.bold, Vector2(x, y), who, 14, Color(h.team[q.who].lightened(0.25), a), 2, 6)
		Heroes.face(on_, h.view.cast[q.who], Vector2(x - w1 - 18, y), 12.0, Color(0.62, 0.60, 0.64, a))
		x -= w1 + 50
		if q.how == "giant": _iron(Vector2(x, y), 15.0, a)
		elif q.by >= 0 and not HOW.has(q.how): Heroes.shot(on_, h.view.balls[q.by], Vector2(x, y), 14.0, Color(1, 1, 1, a))
		else: _spr(HOW.get(q.how, WeightView.CORE), Vector2(x, y), 26, 0.0, Color(1, 1, 1, a))
		if by != "":
			x -= 20
			_text(h.bold, Vector2(x, y), by, 14, Color(h.team[q.by].lightened(0.25), a), 2, 6)
			Heroes.face(on_, h.view.cast[q.by], Vector2(x - w2 - 18, y), 12.0, Color(1, 1, 1, a))
		y += 29.0

func _spr(k: int, at: Vector2, size: float, rot := 0.0, col := Color.WHITE) -> void:
	var q := size * 1.95
	on_.draw_set_transform(at, rot)
	on_.draw_texture_rect_region(h.atlas, Rect2(-q / 2, -q / 2, q, q), Rect2((k % 7) * 320, (k / 7) * 320, 320, 320), col)
	on_.draw_set_transform(Vector2.ZERO)

const R := 27.0
## Гнездо действия: дуга показывает, сколько до готовности, точки сверху - усиления, которые его питают.
func _socket(at: Vector2, n: int, ready: bool, part: float, alert: bool, kind: int, p: Weight.Player) -> void:
	if deny[n] > 0.0: WeightView.hoop(on_, h.atlas, at, R + 5.0, Color(BONE, 0.7 * deny[n]), true)
	if alert:                                             # кнопка горит: жми прямо сейчас
		var k := fposmod(Time.get_ticks_msec() / 260.0, 1.0)
		_disc(at, R + 24, Color(EMBER, 0.32))
		WeightView.hoop(on_, h.atlas, at, R + 8 + 24 * k, Color(1.0, 0.93, 0.80, 1.0 - k), true)
	_disc(at, R + 4.0, INK)
	WeightView.hoop(on_, h.atlas, at, R + 1.0, Color(BONE, 0.80) if ready else Color(DIM, 0.25))
	if not ready and part > 0.0 and part < 1.0: WeightView.arc(on_, at, R + 1.0, -PI / 2, -PI / 2 + TAU * part, BONE, 4.0, 30)
	var say: String = KEYS[int(h.gamepad_mode)][n]
	_text(h.bold, at + Vector2(0, R + 15), say, 13, BONE if ready or alert else Color(DIM, 0.6), 0, 6)
	if kind < 0: return
	var forged := p.forge == kind
	var up: int = p.charge if forged else (p.up[kind] if kind < 3 else int(p.shield))
	for k in up:
		var q := at + Vector2.from_angle(-PI / 2 + (k - (up - 1) / 2.0) * 0.36) * (R + 9.0)
		_disc(q, 5.0, INK)
		_disc(q, 3.4, BONE if forged else WeightView.TINT[kind])

## Способность: точки сверху - сколько раз осталось, дуга - перерыв. Первые секунды боя написано, что это.
func _feat(at: Vector2, p: Weight.Player, n: int, on: bool) -> void:      # on - сейчас в деле именно эта
	var key: String = KEYS[int(h.gamepad_mode)][4 + n]
	var sim := h.sim
	var can := Trick.can(sim, p)
	var mine := Trick.again(sim, p)                    # лежит и ждёт второго нажатия
	var live := on and (p.armed > 0 or p.casting > 0 or p.mirror > 0) or not mine.is_empty()
	_socket(at, 4 + n, can or live, 1.0 - p.trick_cd / float(sim.rules.trick_wait) if p.uses > 0 else 0.0, false, -1, p)
	h.view.magic.icon(on_, p.trick, at, R - 1.0, Color.WHITE if can or live else Color(0.42, 0.40, 0.44))
	if on and p.armed > 0:                             # заряжен: сколько ещё ждёт
		WeightView.arc(on_, at, R + 6.0, 0.0, TAU, INK, 7.0, 30)
		WeightView.arc(on_, at, R + 6.0, -PI / 2, -PI / 2 + TAU * p.armed / float(Trick.ARMED), Show.VOLT, 5.0, 30)
	elif not mine.is_empty():
		var whole: int = {Trick.MARK: Trick.MARK_T, Trick.CHARGE: Trick.CHARGE_T, Trick.HATCH: Trick.HATCH_WAIT}[p.trick]
		WeightView.arc(on_, at, R + 6.0, 0.0, TAU, INK, 7.0, 30)
		WeightView.arc(on_, at, R + 6.0, -PI / 2, -PI / 2 + TAU * clampf(1.0 - int(mine.t) / float(whole), 0.0, 1.0), Show.VOLT, 5.0, 30)
		_text(h.bold, at + Vector2(0, -R - 25), key + {Trick.MARK: ": ВЕРНУТЬСЯ", Trick.CHARGE: ": ХЛОПОК", Trick.HATCH: ": ВТОРОЙ"}[p.trick], 14, BONE, 0, 6)
	if mine.is_empty() and (sim.tick < 600 or h.novice): _text(h.bold, at + Vector2(0, -R - 25), Trick.NAMES[p.trick].get_slice(" ", 0) if p.spare >= 0 else Trick.NAMES[p.trick], 13, BONE, 0, 6)

func _shy(n: int) -> float: return sin(deny[n] * 22.0) * 6.0 * deny[n]

func _actions(p: Weight.Player, s: Vector2) -> void:
	var sim := h.sim
	var core := sim.cores[h.me]
	var hold := p.core >= 0
	var y := s.y - 52.0
	var step := 78.0
	var x := s.x / 2 - step * (1.5 if p.trick < 0 else 2.0 if p.spare < 0 else 2.5)
	var dim := Color(0.42, 0.40, 0.44)
	# бросок: в гнезде твоё ядро. Улетело - гнездо пустое и ждёт
	var away := not hold and (core.state == Weight.FLY or core.state == Weight.LIE) and core.by == h.me
	var rest := p.recover if sim.pc else 0
	var can := rest == 0 and (hold or core.state == Weight.HOME or away and core.stuck == 0) and p.tied == 0
	var at := Vector2(x, y)
	var part := 1.0 - p.tied / float(sim.rules.whiff) if p.tied > 0 else 0.0
	_socket(at, 0, can, part, h.urge == 1, Weight.HEAT, p)
	var ball: int = h.view.balls[h.me]
	if p.heated > 0 and not (hold and sim.cores[p.core].heat > sim.rules.steps[1]):      # попал лёгким или обманул: этот замах быстрый
		WeightView.arc(on_, at, R + 8.0, 0.0, TAU, INK, 8.0, 30)
		WeightView.arc(on_, at, R + 8.0, -PI / 2, -PI / 2 + TAU * p.heated / float(sim.rules.heated[0]), BONE, 5.0, 30)
	if hold:
		var heat: float = sim.cores[p.core].heat
		var lv := sim.level(sim.cores[p.core].heat)
		Heroes.shot(on_, ball, at, 22.0, Color.WHITE.lerp(WeightView.hot(lv), 0.45) if lv > 0 else Color.WHITE)
		if sim.rules.block:                            # как у бойца: первое кольцо - сильный удар, второе - смертельный
			var first: float = sim.rules.steps[1]
			var full := clampf(heat / first, 0.0, 1.0)
			var more := clampf((heat - first) / (float(sim.rules.steps[2]) - first), 0.0, 1.0)
			WeightView.arc(on_, at, R + 1.0, -PI / 2, -PI / 2 + TAU * maxf(full, 0.03), WeightView.POWER[1] if full >= 1.0 else BONE, 6.0, 30)
			if more > 0.02:
				WeightView.arc(on_, at, R + 8.0, 0.0, TAU, INK, 8.0, 30)
				WeightView.arc(on_, at, R + 8.0, -PI / 2, -PI / 2 + TAU * more, WeightView.FATAL, 6.0, 30)
			elif p.tired > 0 and p.core == p.id:
				WeightView.arc(on_, at, R + 8.0, 0.0, TAU, INK, 8.0, 30)
				WeightView.arc(on_, at, R + 8.0, -PI / 2, -PI / 2 + TAU * p.tired / float(sim.rules.tire), WeightView.WEARY, 5.0, 30)
		else: for n in 3:
			var a: float = sim.rules.steps[n]
			var b: float = sim.rules.steps[n + 1] if n < 2 else a + 1.0
			var from := -PI / 2 + n * TAU / 3 + 0.08
			var got := clampf((heat - a) / (b - a), 0, 1)
			if got > 0.04: WeightView.arc(on_, at, R + 1.0, from, from + (TAU / 3 - 0.16) * got, WeightView.hot(lv), 6.0, 12)
	else:
		Heroes.shot(on_, ball, at, 22.0, Color(1, 1, 1, 0.22) if away else (Color.WHITE if can else dim))
		if away: _spr(WeightView.CHEVRON, at, 34, PI, BONE if can else dim)
	if int(sim.rules.rim) > 0:                       # обод на ядре: одна пластина, та же, что нарисована вокруг него
		var r := Rect2(at + Vector2(-21, R - 5.0), Vector2(42, 7))
		var got := 1.0 - core.rim / float(sim.rules.rim)
		on_.draw_rect(r.grow(2.5), INK)
		on_.draw_rect(r, Color("4a4143"))
		if got > 0.02: on_.draw_rect(Rect2(r.position, Vector2(r.size.x * got, r.size.y)), WeightView.STEEL if got >= 1.0 else WeightView.SPLINTER)
	# рывок
	at.x += step
	can = sim.can_dash(p)
	var falling := h.ring != null and p.fall > 0
	at.x += _shy(1)
	_socket(at, 1, can, 1.0 - p.dash_cd / float(sim.rules.dash_cd), h.urge == 2 or falling and can and not sim.can_pull(p), Weight.SPEED, p)
	_spr(WeightView.TOOL_RAM if p.forge == Weight.SPEED else WeightView.SPEED, at, 46, 0.0, Color.WHITE if can else dim)
	# блок держат зажатым; во втором режиме это перехват
	at.x += step - _shy(1) + _shy(2)
	can = p.grab_cd == 0 and p.open == 0 and p.fall == 0
	_socket(at, 2, can, 1.0 - p.grab_cd / float(maxi(p.grab_all, 1)), h.urge == 3, Weight.SHIELD, p)
	var cold := Color.WHITE if can else dim
	_spr(WeightView.SHIELD if sim.rules.block else WeightView.GRATE, at, 44, 0.0, cold)
	if sim.rules.block and p.grab > 0: WeightView.hoop(on_, h.atlas, at, R + 1.0, WeightView.STEEL, true)
	if int(sim.rules.guard_max) > 0: _plates(at, p)
	# к ядру
	at.x += step - _shy(2) + _shy(3)
	can = sim.can_pull(p) or p.hook or p.pull > 0
	_socket(at, 3, can, 1.0 - p.pull_cd / float(sim.rules.pull_cd), falling and can, Weight.CHAIN, p)
	_spr(WeightView.LINKS, at, 46, 0.0, Color.WHITE if can else dim)
	for n in 2: if Trick.kind(p, n) >= 0: Trick.peek(p, n, _feat.bind(Vector2(x + step * (4 + n) + _shy(4 + n), y), p, n, p.slot == n))
	var most := int(sim.rules.trick_uses)
	if p.trick >= 0 and most <= 5:                   # заряды общие: одна группа, при двух способностях ровно между ними
		var mid := Vector2(x + step * (4.5 if p.spare >= 0 else 4.0), y)
		if p.spare >= 0: on_.draw_rect(Rect2(mid.x - 12.0, y - 2.5, 24, 5), INK)
		for k in most:
			var q := mid + (Vector2(0, (k - (most - 1) / 2.0) * 14.0) if p.spare >= 0 else Vector2.from_angle(-PI / 2 + (k - (most - 1) / 2.0) * 0.40) * (R + 11.0))
			_disc(q, 6.5, INK)
			_disc(q, 4.6, Show.VOLT if k < p.uses else Color(DIM, 0.45))
	if h.novice: for n in 4: _text(h.bold, Vector2(x + n * step, y - R - 21), (SAYS if sim.rules.block else SAYS_RING)[n], 13, BONE, 0, 6)

## Прочность щита под гнездом: три пластины. Сбитая пустеет и наливается, пока возвращается.
func _plates(at: Vector2, p: Weight.Player) -> void:
	var most := int(h.sim.rules.guard_max)
	for n in most:
		var r := Rect2(at + Vector2((n - most / 2.0) * 15.0 + 1.5, R - 5.0), Vector2(12, 7))
		var got := 1.0 if n < most - p.wear else 1.0 - p.wear_t / float(h.sim.rules.guard_mend) if n == most - p.wear else 0.0
		if p.bare > 0: got = 0.0
		on_.draw_rect(r.grow(2.5), INK)
		on_.draw_rect(r, Color("4a4143"))
		if got > 0.02: on_.draw_rect(Rect2(r.position, Vector2(r.size.x * got, r.size.y)), WeightView.STEEL if got >= 1.0 else WeightView.SPLINTER)

## Прицел для геймпада: у него нет курсора.
func _aim(p: Weight.Player) -> void:
	var lv := h.sim.level(h.sim.cores[p.core].heat) if p.core >= 0 else 0
	var at := h.spot + h.joy_dir * maxf(72.0, h.view.zoom * 1.9)
	on_.draw_texture_rect_region(sights, Rect2(at - Vector2(25, 25), Vector2(50, 50)), Rect2(lv * 128, 0, 128, 128))

func _line(f: Font, y: float, s: Vector2, t: String, size: int, col: Color) -> float:      # строка на мягкой тени; возвращает её высоту
	var most := minf(820.0, s.x - 120.0)
	var box := f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, most, size)
	var w := minf(box.x, most) + 36.0
	on_.draw_rect(Rect2(s.x / 2 - w / 2, y - 6, w, box.y + 12), Color(INK, col.a))
	on_.draw_multiline_string(f, Vector2(s.x / 2 - most / 2, y + f.get_ascent(size)), t, HORIZONTAL_ALIGNMENT_CENTER, most, size, -1, col)
	return box.y

func _words(p: Weight.Player, s: Vector2) -> void:
	if h.lesson_total > 0 and h.active:                    # разминка: что делать сейчас, над кнопками
		var done := h.lesson_done >= h.lesson_total
		var y := s.y - 216.0
		var w := h.lesson_total * 16.0
		for i in h.lesson_total:
			var q := Vector2(s.x / 2 - w / 2 + 8 + i * 16.0, y - 16)
			_disc(q, 5.5, Color(INK, 0.85))
			_disc(q, 3.6, EMBER if i < h.lesson_done else (BONE if i == h.lesson_done else Color("5a4f52")))
		var title := h.lesson_title + ("" if done or h.lesson_progress == "" else "   " + h.lesson_progress)
		y += _line(h.bold, y, s, title, 26, BONE) + 6
		_line(h.font, y, s, h._keys(h.lesson_detail), 19, BONE)
	elif h.hint != "":
		var t := h._keys(h.hint)
		var tall := h.font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, minf(820.0, s.x - 120.0), 18).y
		var named := p.trick >= 0 and (h.sim.tick < 600 or h.novice)      # над гнездом F ещё стоит имя способности
		_line(h.font, s.y - (138.0 if named else 128.0 if h.novice else 104.0) - tall, s, t, 18, BONE)
	if h.word_t > 0:
		var half := h.bold.get_string_size(h.word, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x / 2 + 14
		var at := h.spot - Vector2(0, (h.view.zoom * 1.28 + 14 if h.sim.rules.block else 70.0) + 26 * (0.8 - h.word_t))      # над полоской здоровья
		_text(h.bold, Vector2(clampf(at.x, half, s.x - half), maxf(at.y, 96)), h.word, 27, Color(h.word_col, minf(1, h.word_t * 4)), 0, 8)
	if h.urge > 0 and h.active and p.alive:               # летит ядро: какую клавишу жать, прямо у бойца
		var at := h.spot + Vector2(0, 76)
		if at.y > s.y - 120: at.y = h.spot.y - 104
		_text(h.bold, at, KEYS[int(h.gamepad_mode)][h.urge - 1], 24, BONE, 0, 8)
	if h.big_t > 0:
		var round_ := h.duel_round > 0 and h.big.begins_with("РАУНД ")
		var k := 1.0 + 0.45 * pow(maxf(0.0, 1.0 - (h.big_len - h.big_t) / 0.15), 2)
		if h.big_at == 0.0 or h.big_len - h.big_t < 0.07:      # не закрывать собой бойца: он ищет себя глазами. Первые кадры камера ещё встаёт на место
			var y := s.y * 0.25
			h.big_at = 0.30 if round_ else 0.62 if absf(h.spot.x - s.x / 2) < 320.0 and absf(h.spot.y - y) < 120.0 else 0.25
		on_.draw_set_transform(Vector2(s.x / 2, s.y * h.big_at), 0, Vector2(k, k))
		_text(WeightMenu.BLACK, Vector2.ZERO, h.big.to_upper(), 92 if round_ else 58, Color(BONE, minf(1, h.big_t * 4)), 0, 20 if round_ else 16)
		on_.draw_set_transform(Vector2.ZERO)
		if round_: _line(h.font, s.y * h.big_at + 60, s, h.round_intro, 17, Color(DIM, minf(1, h.big_t * 4)))
		elif h.big_sub != "": _line(h.bold, s.y * h.big_at + 48, s, h.big_sub, 22, Color(BONE, minf(1, h.big_t * 4)))
	if h.camera_notice_t > 0: _text(h.bold, Vector2(s.x / 2, s.y - 128), "Крупный план" if h.view.close_camera else "Вся арена", 22, Color(BONE, minf(1.0, h.camera_notice_t * 4.0)), 0, 8)
