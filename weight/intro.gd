class_name WeightIntro
extends Control
## Афиша перед боем за очки: лига, арена и кто против тебя. Две секунды, любая кнопка уводит её сразу.

const LONG := 126                     # тиков стоит вместе с уходом
const SLIDE := 16                     # за столько уезжает вверх
var game: Node                        # main.gd: у него идёт отсчёт wait
var ladder: WeightLadder
var names: Array = []
var cast: Array = []
var foe := -1                         # кто из них ждёт реванша
var arena := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_repeat = TEXTURE_REPEAT_ENABLED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventJoypadButton) and e.is_pressed(): game.wait = mini(game.wait, SLIDE)

func _process(_dt: float) -> void:
	if game.wait <= 0 or game.mode != 1: queue_free()
	else: queue_redraw()

func _say(f: Font, at: Vector2, s: String, z: int, col: Color, align := 1, wide := 0.0) -> float:
	while wide > 0.0 and z > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x > wide: z -= 1
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	draw_string(f, at - Vector2([w / 2.0, 0.0, w][align], -z * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, col)
	return w

func _draw() -> void:
	var left: int = game.wait
	var gone := 1.0 - clampf(left / float(SLIDE), 0.0, 1.0)
	draw_set_transform(Vector2(0, -size.y * 1.06 * gone * gone))
	var n := WeightLadder.crest(ladder.rank)
	var pal: Dictionary = WeightPoster.PAPERS[WeightLadder.league(ladder.rank)]
	draw_texture_rect_region(WeightView.sheet("poster/paper"), Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size * 1.5), pal.paper)
	var k := minf(size.x / 1280.0, size.y / 720.0)
	var mid := size / 2.0
	var since := (LONG - left) / 60.0
	var z := 250.0 * k * (1.0 + 0.4 * pow(maxf(0.0, 1.0 - since / 0.18), 2.0))       # герб ложится печатью
	var c := Vector2(mid.x - 400.0 * k, mid.y - 130.0 * k)
	draw_texture_rect_region(WeightView.sheet("poster/crests"), Rect2(c - Vector2.ONE * z / 2.0, Vector2.ONE * z), Rect2(n % 3 * 384 + 1, n / 3 * 384 + 1, 382, 382))
	var x := c.x + 160.0 * k
	var wide := mid.x + 560.0 * k - x
	_say(WeightMenu.DELA, Vector2(x, c.y - 62.0 * k), WeightLadder.ARENAS[arena].to_upper(), int(92 * k), pal.big, 1, wide)
	_say(WeightMenu.DELA, Vector2(x + 3, c.y + 22.0 * k), WeightLadder.title(ladder.rank).to_upper(), int(34 * k), pal.ink, 1, wide)
	_say(WeightMenu.SOFIA, Vector2(x + 3, c.y + 70.0 * k), "Победа +%d, выбитый +%d, помощь +%d" % [WeightLadder.PRIZE[0], WeightLadder.KILL, WeightLadder.HELP], int(26 * k), pal.ink, 1, wide)
	var y := mid.y + 52.0 * k
	draw_rect(Rect2(mid.x - 560.0 * k, y, 1120.0 * k, 3), pal.ink)
	_say(WeightMenu.BLACK, Vector2(mid.x - 560.0 * k, y + 30.0 * k), "ПРОТИВ ТЕБЯ", int(25 * k), pal.ink)
	var cell := 1120.0 * k / cast.size()
	for i in cast.size():
		var q := clampf((since - 0.12 - i * 0.05) / 0.12, 0.0, 1.0)
		if q <= 0.0: continue
		var at := Vector2(mid.x - 560.0 * k + cell * (i + 0.5), y + 134.0 * k)
		var half := minf(cell * 0.46, 74.0 * k) * (1.3 - 0.3 * q)
		if i == foe: draw_circle(at, half + 6.0 * k, pal.mark, true, -1.0, true)
		Heroes.face(self, cast[i], at, half, Color(1, 1, 1, q))
		_say(WeightMenu.BLACK, at + Vector2(0, 98.0 * k), ("Реванш: " if i == foe else "") + str(names[i]), int(23 * k), pal.ink, 0, cell - 8.0)
	_say(WeightMenu.SOFIA, Vector2(mid.x, size.y - 30.0 * k), "Любая кнопка: сразу в бой", int(21 * k), Color(pal.ink, 0.8), 0)
	draw_rect(Rect2(0, size.y, size.x, 10), WeightPoster.INK)
