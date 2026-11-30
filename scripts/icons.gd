class_name Icons
extends RefCounted
## Icone dell'interfaccia (potenziamenti, runa, slancio): gli stessi giocattoli 3D del sentiero, fotografati una
## volta sola in piccole SubViewport trasparenti (aggiornate una volta). Stesso stile del mondo, niente pixel.

static var _holder: Node
static var _tex := {}


static func setup(parent: Node) -> void:
	_holder = Node.new()
	_holder.name = "Icons"
	parent.add_child(_holder)


static func power(id: String) -> Texture2D:
	return _icon(id, Props.power(id), 1.6 if id != "doppio" else 1.75, Vector3(0.25, -0.45, 0.0), id == "scudo")


static func rune() -> Texture2D:
	return _icon("rune", Props.rune(), 2.2, Vector3(0.15, -0.35, 0.0), false)


static func _icon(key: String, mesh: Mesh, zoom: float, rot: Vector3, bubble: bool) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 96)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_holder.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe0ec")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0dc")
	sun.light_energy = 1.5
	sun.rotation_degrees = Vector3(-40, 30, 0)
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("c9b8ff")
	fill.light_energy = 0.4
	fill.rotation_degrees = Vector3(-15, -150, 0)
	vp.add_child(fill)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Kit.m({"rough": 0.35, "rim": 0.35, "glow": 0.12, "fade": false})
	mi.rotation = rot
	mi.scale = Vector3.ONE * zoom
	vp.add_child(mi)
	if bubble:
		var b := MeshInstance3D.new()
		b.mesh = Kit.ball(0.43, Color.WHITE, Color.WHITE, Vector3.ONE, 20, 12)
		b.material_override = Fx.bubble_mat(Color(0.75, 0.85, 1.0))
		vp.add_child(b)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	cam.position = Vector3(0, 0, 3)
	vp.add_child(cam)
	cam.current = true
	var tex := vp.get_texture()
	_tex[key] = tex
	return tex
