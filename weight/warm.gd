class_name WeightWarm
extends Node2D
## Первые кадры, пока ещё висит экран загрузки: рисует по точке каждым способом, каким рисует бой.
## Видеокарта собирает под каждый способ свою программу и забирает рисунки; если отложить до боя, первый удар даёт заминку.

const FRAMES := 6
var pics: Array[Texture2D] = []
var left := FRAMES

static func over(host: Node, list: Array[Texture2D]) -> void:
	for add in 2:
		var n := WeightWarm.new()
		n.pics = list
		n.z_index = 100
		if add:
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			n.material = m
		host.add_child(n)

func _process(_dt: float) -> void:
	left -= 1
	queue_redraw()
	if left < 0: queue_free()

func _draw() -> void:
	var dim := Color(1, 1, 1, 0.01)
	var a := PackedVector2Array([Vector2(1, 1), Vector2(3, 1), Vector2(3, 3), Vector2(1, 3)])
	for t in pics:
		draw_texture_rect_region(t, Rect2(1, 1, 2, 2), Rect2(Vector2.ZERO, t.get_size()), dim)
		draw_texture_rect(t, Rect2(1, 1, 2, 2), false, dim)
	draw_rect(Rect2(1, 1, 2, 2), dim)
	draw_rect(Rect2(1, 1, 3, 3), dim, false, 1.0)
	draw_line(Vector2(1, 1), Vector2(4, 3), dim, 2.0)
	draw_line(Vector2(1, 1), Vector2(4, 3), dim)
	draw_polyline(a, dim, 1.0)
	draw_colored_polygon(a, dim)
	draw_primitive(a, PackedColorArray([dim, dim, dim, dim]), PackedVector2Array())
	draw_circle(Vector2(2, 2), 1.0, dim)
	draw_set_transform(Vector2(2, 2), 0.7, Vector2(0.5, 0.5))
	if not pics.is_empty(): draw_texture_rect_region(pics[0], Rect2(-1, -1, 2, 2), Rect2(5, 5, 310, 310), dim)
