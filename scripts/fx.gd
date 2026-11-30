class_name Fx
extends RefCounted
## Effetti giocattolo: bolla iridescente (scudo, potenziamenti), cascata che scorre, lago turchese, scintille,
## spruzzi, palline che esplodono. Materiali condivisi.

const BUBBLE := preload("res://shaders/bubble.gdshader")
const WATERFALL := preload("res://shaders/waterfall.gdshader")
const WATER := preload("res://shaders/water.gdshader")
static var _cache := {}


static func bubble_mat(col: Color) -> ShaderMaterial:
	var k := "b" + col.to_html()
	if not _cache.has(k):
		var m := ShaderMaterial.new()
		m.shader = BUBBLE
		m.set_shader_parameter("tint", col)
		_cache[k] = m
	return _cache[k]


static func waterfall_mat() -> ShaderMaterial:
	if not _cache.has("wf"):
		var m := ShaderMaterial.new()
		m.shader = WATERFALL
		_cache["wf"] = m
	return _cache["wf"]


static func water_mat() -> ShaderMaterial:
	if not _cache.has("water"):
		var m := ShaderMaterial.new()
		m.shader = WATER
		_cache["water"] = m
	return _cache["water"]


## Materiale di plastica che brilla di un colore (particelle).
static func glow_mat(col: Color, energy := 1.2) -> ShaderMaterial:
	return Kit.m({"rough": 0.3, "rim": 0.1, "albedo": col, "emit": col, "energy": energy, "fade": false})


## Scintille che salgono piano attorno a un oggetto (potenziamenti). Si accendono dopo add_child (emitting).
static func sparkles(col: Color, n: int) -> CPUParticles3D:
	var p := Kit.puffs(Kit.ball(0.05, Color.WHITE, Color.WHITE, Vector3.ONE, 6, 4), glow_mat(col.lightened(0.3), 1.6), n, 1.2)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_max = 0.2
	p.scale_amount_curve = Kit.pop_curve()
	p.local_coords = true
	return p


## Spruzzi in fondo alla cascata.
static func splash() -> CPUParticles3D:
	var p := Kit.puffs(Kit.ball(0.12, Color.WHITE, Color("d8f4ff"), Vector3.ONE, 6, 4), Props.cloud_mat(), 10, 0.9)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 0.2, 0.4)
	p.direction = Vector3(0, 1, 0)
	p.spread = 40.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -7, 0)
	p.scale_amount_curve = Kit.pop_curve()
	return p
