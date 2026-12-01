class_name World
extends Node3D
## Ambiente giocattolo (valori del prototipo runeway-toy): cielo a sfumatura, nebbia, sole caldo con le ombre
## morbide, luce di riempimento lilla, bagliore, colori più saturi. Per bioma cambiano cielo, nebbia, luce e quello
## che c'è sotto (mare di nuvole o lago turchese), con la stessa dissolvenza di prima.
## Vita attorno alla camera: aria (petali, neve, lucciole, foglie), farfalle, uccellini in volo.

# per bioma: cielo (alto, orizzonte, sotto), nebbia, sole, riempimento, ambiente, bagliore, piano, aria
const LOOK := [
	{"top": Color("6f8cff"), "hor": Color("ffc0b4"), "gnd": Color("f0a8bc"), "fog": Color("ffbcb8"), "dens": 0.0032,
		"sun": Color("ffe8cc"), "sun_e": 1.7, "fill": Color("c9b8ff"), "fill_e": 0.3, "amb": 0.24, "glow": 0.55,
		"floor_y": -14.0, "cloud": Color("fff4fa"), "lake": 0.0, "air": 0, "exp": 0.84},
	{"top": Color("5a84ff"), "hor": Color("ffcfb8"), "gnd": Color("e0b8e0"), "fog": Color("f4c8d8"), "dens": 0.0026,
		"sun": Color("ffd8a8"), "sun_e": 1.85, "fill": Color("a898ff"), "fill_e": 0.32, "amb": 0.22, "glow": 0.5,
		"floor_y": -18.0, "cloud": Color("fbe8f4"), "lake": 0.0, "air": 1, "exp": 0.8},
	{"top": Color("1e1240"), "hor": Color("4a2c74"), "gnd": Color("2a1a50"), "fog": Color("3e2868"), "dens": 0.02,
		"sun": Color("d8c4ff"), "sun_e": 0.85, "fill": Color("60e0d0"), "fill_e": 0.45, "amb": 0.55, "glow": 0.9,
		"floor_y": -1.42, "cloud": Color("8a70c0"), "lake": 1.0, "air": 2, "exp": 1.0},
	{"top": Color("5c9cff"), "hor": Color("ffd4b8"), "gnd": Color("f4c0c4"), "fog": Color("ffccc0"), "dens": 0.003,
		"sun": Color("ffe8cc"), "sun_e": 1.7, "fill": Color("c9b8ff"), "fill_e": 0.3, "amb": 0.24, "glow": 0.55,
		"floor_y": -30.0, "cloud": Color("fff4f0"), "lake": 0.0, "air": 3, "exp": 0.84},
]
const CLOUD_CELL := 48.0
const CLOUD_N := 7

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var clouds: MultiMeshInstance3D
var cloud_mat: ShaderMaterial
var lake: MeshInstance3D
var air: CPUParticles3D
var air_kind := -1
var airs: Array = []
var cur := 0
var target := 0
var blend := 1.0
var look := {}
var t := 0.0
var butterflies: Array = []
var birds: Array = []
var ground_y := 0.0
var warm: Node3D       # shader speciali disegnati nei primi fotogrammi: niente scatto quando compaiono
var warm_n := 8


func _ready() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 0.0
	sky_mat.sky_curve = 0.12
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.45
	env.adjustment_contrast = 1.2
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.shadow_enabled = not G.args.has("noshadow")
	sun.shadow_blur = 2.5
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 2.6
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -150, 0)
	add_child(fill)
	# mare di nuvole: un motivo che si ripete ogni CLOUD_CELL metri, spostato a scatti di una cella (invisibile)
	cloud_mat = Kit.m({"rough": 0.95, "rim": 0.22, "glow": 0.25, "fade": false, "albedo": Color.WHITE, "tag": "sea"})
	clouds = MultiMeshInstance3D.new()
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.material_override = cloud_mat
	clouds.extra_cull_margin = 400.0
	add_child(clouds)
	_cloud_sea(CLOUD_N)
	# lago della caverna
	lake = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(500, 500)
	lake.mesh = pm
	lake.material_override = Fx.water_mat()
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lake.extra_cull_margin = 400.0
	add_child(lake)
	# aria e animaletti
	for k in 4:
		airs.append(_make_air(k))
	air = airs[0]
	warm = Node3D.new()
	add_child(warm)
	var q := Kit.ball(0.5, Color.WHITE, Color.WHITE, Vector3.ONE, 6, 4)
	for m in [Fx.water_mat(), Fx.waterfall_mat(), Fx.bubble_mat(Color.WHITE), Fx.glow_mat(Color("d8ff8a"), 2.2), Props.cloud_mat()]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.scale = Vector3.ONE * 0.02
		warm.add_child(mi)
	for i in 9:
		_butterfly(i)
	for i in 6:
		_bird(i)
	set_biome(0, true)


func _cloud_sea(n: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.ball(1.0, Color.WHITE, Color("e8d6ee"), Vector3.ONE, 12, 7)
	var per := 4
	mm.instance_count = n * n * per
	var i := 0
	for gx in n:
		for gz in n:
			for k in per:
				var p := Vector3((gx - n * 0.5) * CLOUD_CELL, 0, (gz - n * 0.5) * CLOUD_CELL)
				# lo stesso motivo in ogni cella: così lo scatto di una cella non si vede
				r.seed = 7 + k
				p += Vector3(r.randf_range(0, CLOUD_CELL), r.randf_range(-2.0, 1.5), r.randf_range(0, CLOUD_CELL))
				var s := r.randf_range(7.0, 13.0)
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s * 0.5, s)), p))
				i += 1
	clouds.multimesh = mm


func _butterfly(i: int) -> void:
	var b := Node3D.new()
	add_child(b)
	var cols := [Color("ff8fc0"), Color("9fd8ff"), Color("fff07a"), Color("c9a0ff")]
	var c: Color = cols[i % cols.size()]
	var wings: Array[Node3D] = []
	var mt := Kit.m({"rough": 0.5, "rim": 0.2, "fade": false})
	for k in [-1, 1]:
		var w := Node3D.new()
		w.rotation.y = 0.0 if k > 0 else PI
		b.add_child(w)
		Kit.put(w, Props.butterfly_wing(c), Vector3.ZERO, mt, Vector3.ZERO, false)
		wings.append(w)
	Kit.put(b, Props.butterfly_body(), Vector3.ZERO, mt, Vector3.ZERO, false)
	b.visible = false
	butterflies.append({"n": b, "wings": wings, "ph": randf() * TAU, "a": Vector3.ZERO, "w": randf_range(0.7, 1.3), "on": false})


func _bird(i: int) -> void:
	var b := Node3D.new()
	add_child(b)
	var mt := Kit.m({"rough": 0.5, "rim": 0.2, "fade": false})
	Kit.put(b, Props.bird_body(), Vector3.ZERO, mt, Vector3.ZERO, false)
	var wings: Array[Node3D] = []
	for k in [-1, 1]:
		var w := Node3D.new()
		w.position = Vector3(k * 0.1, 0.05, 0)
		w.rotation.y = 0.0 if k > 0 else PI
		b.add_child(w)
		Kit.put(w, Props.bird_wing(), Vector3.ZERO, mt, Vector3.ZERO, false)
		wings.append(w)
	b.scale = Vector3.ONE * 1.4
	b.visible = false
	birds.append({"n": b, "wings": wings, "ph": randf() * TAU, "p": Vector3.ZERO, "v": Vector3.ZERO, "on": false, "life": 0.0})


func set_biome(b: int, instant := false) -> void:
	if b == target and not instant:
		return
	cur = target if not instant else b
	target = b
	blend = 1.0 if instant else 0.0
	_apply()


func _lerp_look() -> Dictionary:
	var a: Dictionary = LOOK[cur]
	var b: Dictionary = LOOK[target]
	var k := smoothstep(0.0, 1.0, blend)
	var out := {}
	for key in a:
		var va = a[key]
		var vb = b[key]
		if va is Color:
			out[key] = (va as Color).lerp(vb, k)
		elif va is float:
			out[key] = lerpf(va, vb, k)
		else:
			out[key] = vb if k > 0.5 else va
	return out


func _apply() -> void:
	look = _lerp_look()
	sky_mat.sky_top_color = look.top
	sky_mat.sky_horizon_color = look.hor
	sky_mat.ground_horizon_color = look.hor
	sky_mat.ground_bottom_color = look.gnd
	env.fog_light_color = look.fog
	env.fog_density = look.dens
	env.ambient_light_energy = look.amb
	env.glow_intensity = look.glow
	env.tonemap_exposure = look.exp
	sun.light_color = look.sun
	sun.light_energy = look.sun_e
	fill.light_color = look.fill
	fill.light_energy = look.fill_e
	cloud_mat.set_shader_parameter("albedo", look.cloud)
	# lago e mare di nuvole sempre disegnati (comparire la prima volta costava ~100 ms): quello che non serve
	# va giù, sotto la nebbia
	if int(look.air) != air_kind:
		_set_air(int(look.air))


## Aria del bioma: petali rosa (valle), neve (montagna), lucciole (caverna), foglie (ponti).
func _set_air(k: int) -> void:
	air_kind = k
	for i in airs.size():
		(airs[i] as CPUParticles3D).emitting = i == k or warm_n > 0
	air = airs[k]


## Le quattro arie esistono sempre (cambiare mesh e materiale a metà corsa faceva uno scatto).
func _make_air(k: int) -> CPUParticles3D:
	var a := CPUParticles3D.new()
	a.local_coords = false
	a.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	a.emission_box_extents = Vector3(16, 5, 16)
	a.scale_amount_curve = Kit.pop_curve()
	match k:
		0:
			a.mesh = Kit.ball(0.05, Color("ffc0d8"), Color("ff8fb8"), Vector3(1.0, 0.25, 0.7))
			a.material_override = Kit.m({"rough": 0.5, "rim": 0.15, "fade": false})
			a.amount = 60
			a.lifetime = 6.0
			a.direction = Vector3(0.3, -1, 0.2)
			a.spread = 25.0
			a.initial_velocity_min = 0.4
			a.initial_velocity_max = 0.9
			a.gravity = Vector3(0.2, -0.25, 0)
		1:
			a.mesh = Kit.ball(0.05, Color.WHITE, Color("e0e8ff"), Vector3.ONE, 6, 4)
			a.material_override = Kit.m({"rough": 0.9, "rim": 0.1, "glow": 0.3, "fade": false})
			a.amount = 90
			a.lifetime = 5.0
			a.direction = Vector3(1, -0.6, 0.3)
			a.spread = 20.0
			a.initial_velocity_min = 0.8
			a.initial_velocity_max = 1.8
			a.gravity = Vector3(0.4, -0.5, 0)
		2:
			a.mesh = Kit.ball(0.045, Color.WHITE, Color.WHITE, Vector3.ONE, 6, 4)
			a.material_override = Fx.glow_mat(Color("d8ff8a"), 2.2)
			a.amount = 50
			a.lifetime = 5.0
			a.direction = Vector3(0, 1, 0)
			a.spread = 180.0
			a.initial_velocity_min = 0.1
			a.initial_velocity_max = 0.45
			a.gravity = Vector3(0, 0.03, 0)
		3:
			a.mesh = Kit.ball(0.07, Color("b8e86a"), Color("6ab83a"), Vector3(1.0, 0.2, 0.6))
			a.material_override = Kit.m({"rough": 0.5, "rim": 0.15, "fade": false})
			a.amount = 40
			a.lifetime = 6.0
			a.direction = Vector3(-0.4, -1, 0.2)
			a.spread = 30.0
			a.initial_velocity_min = 0.4
			a.initial_velocity_max = 1.0
			a.gravity = Vector3(-0.3, -0.3, 0)
	a.angular_velocity_min = -180
	a.angular_velocity_max = 180
	a.particle_flag_rotate_y = true
	add_child(a)
	a.emitting = true
	return a


func apply_quality() -> void:
	sun.shadow_enabled = G.quality == 1
	env.glow_enabled = G.quality == 1
	_cloud_sea(CLOUD_N if G.quality == 1 else 5)
	var dens := 1.0 if G.quality == 1 else 0.4
	var base := [60, 90, 50, 40]
	for k in airs.size():
		(airs[k] as CPUParticles3D).amount = maxi(8, int(base[k] * dens))
	_set_air(air_kind)


func follow(cam: Node3D, gy: float, delta: float) -> void:
	var t1 := Time.get_ticks_usec()
	_follow(cam, gy, delta)
	G.note("mondo", Time.get_ticks_usec() - t1)


func _follow(cam: Node3D, gy: float, delta: float) -> void:
	t += delta
	ground_y = gy
	if blend < 1.0:
		blend = minf(1.0, blend + delta / 2.5)
		_apply()
	var cp := cam.global_position
	if warm_n > 0:
		warm_n -= 1
		warm.global_position = cp - cam.global_basis.z * 2.0
		if warm_n == 0:
			warm.queue_free()
			_set_air(air_kind)
	var fy: float = gy + float(look.floor_y)
	var drift := fmod(t * 0.6, CLOUD_CELL)
	var in_lake: bool = look.lake > 0.5
	clouds.global_position = Vector3(snappedf(cp.x, CLOUD_CELL) + drift, (fy - 2.0) if not in_lake else gy - 260.0, snappedf(cp.z, CLOUD_CELL))
	lake.global_position = Vector3(snappedf(cp.x, 10.0), gy - 1.42 if in_lake else gy - 240.0, snappedf(cp.z, 10.0))
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	for k in airs.size():
		(airs[k] as CPUParticles3D).global_position = cp + fwd * 12.0 + Vector3(0, 2.0 if k != 2 else -0.5, 0)
	_critters(cp, fwd, delta)


## Farfalle (valle, ponti) e uccellini (montagna, ponti) attorno a dove guarda la camera.
func _critters(cp: Vector3, fwd: Vector3, delta: float) -> void:
	var side := fwd.cross(Vector3.UP)
	var bf_on := target == 0 or target == 3
	var n_bf := butterflies.size() if G.quality == 1 else 4
	for i in butterflies.size():
		var b: Dictionary = butterflies[i]
		var n: Node3D = b.n
		var want: bool = bf_on and i < n_bf
		var rel: Vector3 = b.a - cp
		if want and (not b.on or rel.dot(fwd) < -4.0 or rel.length() > 70.0):
			b.a = cp + fwd * randf_range(14.0, 45.0) + side * (randf_range(3.0, 6.5) * (-1.0 if randf() < 0.5 else 1.0))
			b.a.y = ground_y + randf_range(0.8, 2.2)
			b.on = true
		if not want:
			b.on = false
		n.visible = b.on
		if not b.on:
			continue
		var ph: float = t * b.w + b.ph
		n.global_position = b.a + side * sin(ph * 0.7) * 1.6 + fwd * sin(ph * 0.5) * 1.5 + Vector3(0, sin(ph * 1.3) * 0.6 + sin(ph * 3.1) * 0.15, 0)
		n.rotation.y = atan2(-fwd.x, -fwd.z) + sin(ph * 0.7) * 1.2
		var flap := sin(t * 22.0 + b.ph) * 0.9
		(b.wings[0] as Node3D).rotation.z = flap
		(b.wings[1] as Node3D).rotation.z = flap
	var bd_on := target == 1 or target == 3
	for b in birds:
		var n: Node3D = b.n
		b.life -= delta
		if bd_on and (not b.on or b.life <= 0.0):
			# entra da un lato, attraversa davanti alla camera in alto
			var s := -1.0 if randf() < 0.5 else 1.0
			b.p = cp + fwd * randf_range(20.0, 50.0) + side * s * randf_range(25.0, 35.0)
			b.p.y = ground_y + randf_range(5.0, 12.0)
			b.v = (-side * s + fwd * randf_range(-0.3, 0.3)).normalized() * randf_range(5.0, 7.0)
			b.life = randf_range(8.0, 12.0)
			b.on = true
		if not bd_on:
			b.on = false
		n.visible = b.on
		if not b.on:
			continue
		b.p += b.v * delta
		var ph: float = t * 3.0 + b.ph
		n.global_position = b.p + Vector3(0, sin(ph * 0.5) * 0.6, 0)
		n.rotation.y = atan2(-b.v.x, -b.v.z)
		var flap := sin(t * 14.0 + b.ph) * 0.8 if fmod(ph, 4.0) < 2.6 else 0.15
		(b.wings[0] as Node3D).rotation.z = flap
		(b.wings[1] as Node3D).rotation.z = flap
