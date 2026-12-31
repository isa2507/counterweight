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
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var names := {}
	for l: Dictionary in WeightLessons.all():
		ok("%s: имя и ключ не повторяются" % l.name, not names.has(l.id) and not names.has(l.name))
		names[l.id] = true
		names[l.name] = true
		if only.size() == 2 and l.part % int(only[1]) != int(only[0]): continue
		for arena in 5:
			c.arena = arena
			c.show_(l)
			c.set_physics_process(false)
			var lit := {}
			var went := []
			for lap in 2:
				var log_ := ""
				for take: Dictionary in l.takes:
					for t in int(take.span) - 1:
						c.advance()
						for n in l.keys.size(): if c.pressed[n]: lit[l.keys[n]] = true
						for e: Dictionary in c.sim.events: log_ += "%d%s " % [c.tick, e.e]
					if lap == 0: ok("%s, арена %d: дошёл до последней подписи" % [l.name, arena], c.stage == take.marks.size() - 1, "%s, тик %d" % [c.caption(), c.tick])
					c.advance()
				if lap == 0: ok("%s, арена %d: горели все кнопки" % [l.name, arena], lit.size() == l.keys.size(), lit.keys())
				went.append(log_)
			ok("%s, арена %d: второй круг как первый" % [l.name, arena], went[0] == went[1])
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	c.glass.free()
	quit(mini(bad, 1))
