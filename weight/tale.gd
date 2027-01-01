class_name WeightTale
extends WeightIntro
## Лист перед залом кампании: Литейщик говорит в трубу. Первый раз стоит дольше; любая кнопка уводит его сразу.

const FIRST := 480                    # тиков: впервые открытый спуск, там ещё и вступление
const NEXT := 300
var room := 0
var fresh := false                    # самый первый спуск: сверху рассказано, где ты
var voice := ""

func _process(_dt: float) -> void:
	if game.wait <= 0 or game.mode != 5: queue_free()
	else: queue_redraw()

func _block(s: String, at: Vector2, wide: float, z: int, col: Color) -> void:
	draw_multiline_string(WeightMenu.SOFIA, at, s, HORIZONTAL_ALIGNMENT_LEFT, wide, z, 5, col)

func _draw() -> void:
	var left: int = game.wait
	var gone := 1.0 - clampf(left / float(SLIDE), 0.0, 1.0)
	draw_set_transform(Vector2(0, -size.y * 1.06 * gone * gone))
	var pal: Dictionary = WeightPoster.PAPERS[WeightPoster.NIGHT]
	draw_texture_rect_region(WeightView.sheet("poster/paper"), Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size * 1.5), pal.paper)
	var k := minf(size.x / 1280.0, size.y / 720.0)
	var mid := size / 2.0
	var x := mid.x - 180.0 * k
	var wide := 740.0 * k
	Heroes.face(self, Heroes.LADLE, Vector2(mid.x - 390.0 * k, mid.y), 185.0 * k)
	var y := mid.y - 130.0 * k
	if fresh:
		_say(WeightMenu.DELA, Vector2(x, mid.y - 270.0 * k), WeightLore.TITLE, int(44 * k), pal.big, 1, wide)
		_block(WeightLore.OPENING, Vector2(x, mid.y - 214.0 * k), wide, int(25 * k), pal.ink)
		y = mid.y - 40.0 * k
	_say(WeightMenu.BLACK, Vector2(x, y), "ЗАЛ %d ИЗ %d" % [room + 1, Descent.ROOMS.size()], int(24 * k), pal.ink)
	_say(WeightMenu.DELA, Vector2(x, y + 52.0 * k), Descent.ROOMS[room].name.to_upper(), int(56 * k), pal.big, 1, wide)
	_block("«%s»" % voice, Vector2(x, y + 122.0 * k), wide, int(30 * k), pal.ink)
	draw_rect(Rect2(x, y + 204.0 * k, wide, 2), pal.ink)
	_say(WeightMenu.SOFIA, Vector2(x, y + 232.0 * k), Descent.ROOMS[room].say, int(24 * k), pal.ink, 1, wide)
	_say(WeightMenu.SOFIA, Vector2(mid.x, size.y - 30.0 * k), "Любая кнопка: сразу в бой", int(21 * k), Color(pal.ink, 0.8), 0)
	draw_rect(Rect2(0, size.y, size.x, 10), WeightPoster.INK)
