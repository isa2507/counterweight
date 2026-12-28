class_name Studio
extends RefCounted
## Общий свет для арены, гардероба и портретов.

static func light(parent: Node, sky: Color, shadows := true) -> DirectionalLight3D:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9c4ff")
	env.ambient_light_energy = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, -36, 0)
	sun.light_color = Color("ffeccb")
	sun.light_energy = 0.66
	sun.shadow_enabled = shadows
	sun.shadow_opacity = 0.85
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	parent.add_child(sun)
	return sun
