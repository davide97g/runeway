class_name World
extends Node3D
## Ambiente: panorama lontano (cilindro attorno alla camera), piano sotto il sentiero (chiome, nubi, lago),
## nebbia, luce e colori per bioma con dissolvenza, polline / lucciole nell'aria.

const PANOS := ["res://assets/pano/forest.png", "res://assets/pano/mountain.png", "res://assets/pano/cave.png", "res://assets/pano/sky.png"]

# per bioma: nebbia, vicino, lontano, massimo, ambiente, ombra, piano (y, c1, c2, c3, texture), raggio luce, aria
const LOOK := [
	{"fog": Color(0.84, 0.91, 0.88), "near": 35.0, "far": 230.0, "max": 0.8, "amb": Color(1.0, 1.0, 0.98),
		"shadow": Color(0.66, 0.76, 0.74), "floor_y": -26.0, "f1": Color("9cb57a"), "f2": Color("7e9c78"), "f3": Color("c4d39a"),
		"ftex": 0.75, "light": 3.0, "air": Color("ffe680"), "sun": Vector3(0.45, 0.8, 0.35)},
	{"fog": Color(0.9, 0.94, 0.95), "near": 30.0, "far": 210.0, "max": 0.85, "amb": Color(1.04, 1.02, 0.98),
		"shadow": Color(0.7, 0.76, 0.8), "floor_y": -30.0, "f1": Color("eef2f0"), "f2": Color("d6e4ea"), "f3": Color("fff8ea"),
		"ftex": 0.0, "light": 3.0, "air": Color("ffffff"), "sun": Vector3(-0.4, 0.75, 0.5)},
	{"fog": Color(0.42, 0.76, 0.78), "near": 22.0, "far": 170.0, "max": 0.6, "amb": Color(1.0, 1.04, 1.04),
		"shadow": Color(0.55, 0.62, 0.8), "floor_y": -1.4, "f1": Color("3fbfbd"), "f2": Color("2a8f99"), "f3": Color("b4f5ea"),
		"ftex": 0.0, "light": 7.0, "air": Color("b4ffe6"), "sun": Vector3(0.2, 0.9, -0.3)},
	{"fog": Color(0.87, 0.93, 0.97), "near": 40.0, "far": 260.0, "max": 0.8, "amb": Color(1.04, 1.03, 1.0),
		"shadow": Color(0.7, 0.78, 0.84), "floor_y": -58.0, "f1": Color("f4f6ee"), "f2": Color("d8e6ee"), "f3": Color("fffaee"),
		"ftex": 0.0, "light": 3.0, "air": Color("ffffff"), "sun": Vector3(0.3, 0.8, 0.5)},
]

var pano: MeshInstance3D
var pano_mat: ShaderMaterial
var floor_mi: MeshInstance3D
var floor_mat: ShaderMaterial
var env: Environment
var air: CPUParticles3D
var cur := 0
var target := 0
var blend := 1.0
var tops := []
var look := {}


func _ready() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	add_child(we)
	# panorama
	pano = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 480.0
	cm.bottom_radius = 480.0
	cm.height = 520.0
	cm.radial_segments = 48
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	pano.mesh = cm
	pano_mat = ShaderMaterial.new()
	pano_mat.shader = preload("res://shaders/pano.gdshader")
	pano_mat.set_shader_parameter("reps", 3.0)
	pano.material_override = pano_mat
	pano.extra_cull_margin = 16384.0
	add_child(pano)
	for p in PANOS:
		var im: Image = (load(p) as Texture2D).get_image()
		var acc := Color(0, 0, 0)
		for x in range(0, im.get_width(), 8):
			acc += im.get_pixel(x, 1)
		acc /= float(im.get_width() / 8)
		tops.append(acc)
	# piano sotto
	floor_mi = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	floor_mi.mesh = pm
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/floor.gdshader")
	floor_mat.set_shader_parameter("tex", load("res://assets/tex/leaves.png"))
	floor_mi.material_override = floor_mat
	floor_mi.extra_cull_margin = 16384.0
	add_child(floor_mi)
	# aria: polline al sole, lucciole in caverna
	air = CPUParticles3D.new()
	air.amount = 90
	air.lifetime = 4.0
	air.local_coords = false
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	air.emission_box_extents = Vector3(18, 6, 18)
	air.gravity = Vector3(0, 0.05, 0)
	air.initial_velocity_min = 0.1
	air.initial_velocity_max = 0.5
	air.direction = Vector3(0.3, 0.2, 0.1)
	air.spread = 180.0
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.13)
	air.mesh = q
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0))
	sc.add_point(Vector2(0.2, 1))
	sc.add_point(Vector2(0.8, 1))
	sc.add_point(Vector2(1, 0))
	air.scale_amount_curve = sc
	air.material_override = Mats.color(Color("f4f0c8"), 1.0)
	add_child(air)
	set_biome(0, true)


func set_biome(b: int, instant := false) -> void:
	if b == target and not instant:
		return
	cur = target if not instant else b
	target = b
	blend = 1.0 if instant else 0.0
	pano_mat.set_shader_parameter("pano_a", load(PANOS[cur]))
	pano_mat.set_shader_parameter("pano_b", load(PANOS[target]))
	pano_mat.set_shader_parameter("top_a", tops[cur])
	pano_mat.set_shader_parameter("top_b", tops[target])
	_apply()


func _lerp_look() -> Dictionary:
	var a: Dictionary = LOOK[cur]
	var b: Dictionary = LOOK[target]
	var t := smoothstep(0.0, 1.0, blend)
	var out := {}
	for k in a:
		var va = a[k]
		var vb = b[k]
		if va is Color:
			out[k] = (va as Color).lerp(vb, t)
		elif va is float:
			out[k] = lerpf(va, vb, t)
		elif va is Vector3:
			out[k] = (va as Vector3).lerp(vb, t)
		else:
			out[k] = vb if t > 0.5 else va
	return out


func _apply() -> void:
	look = _lerp_look()
	var t := smoothstep(0.0, 1.0, blend)
	pano_mat.set_shader_parameter("mixv", t)
	RenderingServer.global_shader_parameter_set("fog_color", look.fog)
	RenderingServer.global_shader_parameter_set("fog_near", look.near)
	RenderingServer.global_shader_parameter_set("fog_far", look.far)
	RenderingServer.global_shader_parameter_set("fog_max", look.max)
	RenderingServer.global_shader_parameter_set("ambient", look.amb)
	RenderingServer.global_shader_parameter_set("shadow_col", look.shadow)
	RenderingServer.global_shader_parameter_set("sun_dir", look.sun)
	RenderingServer.global_shader_parameter_set("light_rad", look.light)
	env.background_color = (tops[cur] as Color).lerp(tops[target], t)
	floor_mat.set_shader_parameter("c1", look.f1)
	floor_mat.set_shader_parameter("c2", look.f2)
	floor_mat.set_shader_parameter("c3", look.f3)
	floor_mat.set_shader_parameter("use_tex", look.ftex)
	floor_mat.set_shader_parameter("speed", 0.5 if target != 2 else 1.0)
	floor_mat.set_shader_parameter("deep", Color(0.1, 0.32, 0.42, 1.0) if target == 2 and blend > 0.5 or cur == 2 and blend < 0.5 else Color(0, 0, 0, 0))
	floor_mat.set_shader_parameter("shimmer", 0.9 if (target == 2 or target == 1 or target == 3) else 0.3)
	(air.material_override as ShaderMaterial).set_shader_parameter("tint", look.air)


func follow(cam: Camera3D, ground_y: float, delta: float) -> void:
	if blend < 1.0:
		blend = minf(1.0, blend + delta / 2.5)
		_apply()
	var cp := cam.global_position
	pano.global_position = Vector3(cp.x, cp.y + 52.0, cp.z)
	floor_mi.global_position = Vector3(cp.x, ground_y + float(look.floor_y), cp.z)
	floor_mat.set_shader_parameter("center", Vector2(cp.x, cp.z))
	air.global_position = cam.global_position + (-cam.global_basis.z) * 14.0
