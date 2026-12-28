class_name Studio
extends RefCounted
## Общий свет для арены, гардероба и портретов.

static var _ink := {}

## Контур, ставится вторым проходом. back - насколько он отодвинут вглубь:
## так остаётся только внешний силуэт, без грязи на внутренних деталях.
static func ink(hero := false, back := 0.0, boxy := false) -> ShaderMaterial:
	var key := [hero, back, boxy]
	if not _ink.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://game/shaders/outline.gdshader")
		m.set_shader_parameter("lift", 0.42 if hero else -back)
		if hero:
			m.set_shader_parameter("flat_z", 0.05)
		if boxy:                             # у плиты бока видны ребром: рисуем оболочку с обеих сторон
			var sh := Shader.new()
			sh.code = m.shader.code.replace("cull_front", "cull_disabled")
			m.shader = sh
			m.set_shader_parameter("boxy", 1.0)
		_ink[key] = m
	return _ink[key]

static func light(parent: Node, sky: Color, shadows := true) -> DirectionalLight3D:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dcdcff")
	env.ambient_light_energy = 0.36
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-64, -100, 0)
	sun.light_color = Color("fff6e4")
	sun.light_energy = 0.84
	sun.shadow_enabled = shadows
	sun.shadow_opacity = 1.0
	sun.shadow_blur = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	parent.add_child(sun)
	return sun
