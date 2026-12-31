extends SceneTree
## Туториал: в каждом уроке случается всё, что обещают подписи, и урок повторяется одинаково.
var bad := 0
func ok(name_: String, good: bool, got: Variant = "") -> void:
	print("  %s %s%s" % ["да " if good else "НЕТ", name_, "" if good else "  <- %s" % str(got)])
	if not good: bad += 1

func _initialize() -> void:
	var c := WeightSchool.new()
	root.add_child(c)
	await process_frame
	for l: Dictionary in c.all():
		for arena in 5:
			c.arena = arena
			c.show_(l)
			c.set_physics_process(false)
			var lit := {}
			var went := []
			for lap in 2:
				var log_ := ""
				for t in int(l.span) - 1:
					c._physics_process(0.0)
					for n in l.keys.size(): if c.pressed[n]: lit[l.keys[n]] = true
					for e: Dictionary in c.sim.events: log_ += "%d%s " % [c.tick, e.e]
				if lap == 0:
					ok("%s, арена %d: дошёл до последней подписи" % [l.name, arena], c.stage == l.marks.size() - 1, c.caption())
					ok("%s, арена %d: горели все кнопки" % [l.name, arena], lit.size() == l.keys.size(), lit.keys())
				went.append(log_)
				c._physics_process(0.0)
			ok("%s, арена %d: второй круг как первый" % [l.name, arena], went[0] == went[1])
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	c.glass.free()
	quit(mini(bad, 1))
