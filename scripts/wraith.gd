class_name Wraith
extends Node3D
## Lo Spettro dei Rovi, in versione chibi: un fantasmino tondo color crepuscolo con il cappuccio, due occhioni
## di luce menta, manine di rovo con le foglioline e una coda di stoffa che ondeggia. Fluttua dietro all'eroe e
## si avvicina quando inciampi. Stesso strato di rendering dell'eroe. Avanti = -Z locale.

const TOON := preload("res://shaders/toon.gdshader")

var cloak_mat: ShaderMaterial
var arms: Array = []
var t := 0.0
var mist: CPUParticles3D
var eyes: Array = []
var reach := 0.0  # 0 riposo, 1 manine tese
var body: Node3D


func _toon(c: Color, em := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("shade", Color(0.6, 0.55, 0.85))
	m.set_shader_parameter("emission", em)
	m.set_shader_parameter("rim", 0.5)
	return m


func _ball(parent: Node3D, r: float, p: Vector3, c: Color, sc := Vector3.ONE, segs := 18, em := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(6, segs / 2)
	mi.mesh = sm
	mi.material_override = _toon(c, em)
	mi.position = p
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _ready() -> void:
	var dark := Color("5a4f86")
	var light := Color("7d6fb0")
	body = Node3D.new()
	body.scale = Vector3.ONE * 0.62
	add_child(body)
	# coda di stoffa a brandelli tondi
	var tail := MeshInstance3D.new()
	tail.mesh = _robe_mesh()
	cloak_mat = ShaderMaterial.new()
	cloak_mat.shader = Mats.CLOTH
	cloak_mat.set_shader_parameter("tex", _robe_tex(dark, light))
	cloak_mat.set_shader_parameter("back_dir", Vector3(0, 0.2, 0.8))
	cloak_mat.set_shader_parameter("flutter", 1.4)
	cloak_mat.set_shader_parameter("freq", 5.0)
	tail.material_override = cloak_mat
	tail.position = Vector3(0, 1.15, 0.0)
	body.add_child(tail)
	# testa-cappuccio grande e tonda
	_ball(body, 0.52, Vector3(0, 1.45, 0.05), dark, Vector3(1.0, 0.95, 1.0), 22)
	_ball(body, 0.18, Vector3(0, 1.98, 0.32), dark, Vector3(0.9, 0.9, 1.4), 12)  # punta del cappuccio
	_ball(body, 0.4, Vector3(0, 1.4, -0.18), Color("221c36"), Vector3(1.0, 0.9, 0.7), 20)  # buio del viso
	for k in [-1, 1]:
		var e := Node3D.new()
		e.position = Vector3(k * 0.15, 1.45, -0.44)
		body.add_child(e)
		_ball(e, 0.085, Vector3.ZERO, Color("9df5dd"), Vector3(0.8, 1.15, 0.4), 12, 1.0)
		_ball(e, 0.026, Vector3(k * -0.025, 0.04, -0.03), Color.WHITE, Vector3.ONE, 8, 1.0)
		eyes.append(e)
		var g := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.5, 0.5)
		g.mesh = q
		g.material_override = Mats.glow(Color(0.5, 0.95, 0.85), 0.45, 0, 0.3)
		g.position = Vector3(k * 0.15, 1.45, -0.5)
		g.set_meta("world", true)
		body.add_child(g)
	# corona di rovi con foglioline
	for k in 6:
		var a := TAU * k / 6.0
		_ball(body, 0.07, Vector3(cos(a) * 0.42, 1.82 + sin(a * 2.0) * 0.03, sin(a) * 0.4 + 0.05), Color("4f6b3a"), Vector3(1.3, 0.6, 0.9), 8)
		if k % 2 == 0:
			_ball(body, 0.045, Vector3(cos(a) * 0.45, 1.88, sin(a) * 0.43 + 0.05), Color("8fcf6a"), Vector3(1.5, 0.5, 0.9), 8)
	# manine di rovo
	for k in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(k * 0.42, 1.12, -0.05)
		body.add_child(arm)
		for i in 3:
			_ball(arm, 0.07 - i * 0.01, Vector3(k * 0.05 * i, -0.04 * i, -0.13 * i), Color("4f6b3a"), Vector3.ONE, 10)
		_ball(arm, 0.08, Vector3(k * 0.1, -0.1, -0.38), Color("5a7a42"), Vector3(1.0, 0.8, 1.0), 10)
		for c in 3:
			_ball(arm, 0.025, Vector3(k * 0.1 + (c - 1) * 0.05, -0.15, -0.45), Color("a8c48a"), Vector3(0.8, 0.8, 1.6), 6)
		_ball(arm, 0.035, Vector3(k * 0.03, 0.03, -0.12), Color("8fcf6a"), Vector3(1.6, 0.5, 1.0), 8)
		arms.append(arm)
	# foschia viola che lascia dietro
	mist = CPUParticles3D.new()
	mist.amount = 12
	mist.lifetime = 1.0
	mist.local_coords = false
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = 0.35
	mist.gravity = Vector3(0, 0.4, 0)
	mist.initial_velocity_max = 0.3
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 2.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	mist.scale_amount_curve = curve
	var pm := SphereMesh.new()
	pm.radius = 0.035
	pm.height = 0.07
	pm.radial_segments = 6
	pm.rings = 3
	mist.mesh = pm
	mist.material_override = _toon(Color("8a7cc0"))
	mist.position = Vector3(0, 0.6, 0.2)
	add_child(mist)
	_set_layer(self)


func _set_layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1 if n.has_meta("world") else 1 << (Hero.LAYER - 1)
	for c in n.get_children():
		_set_layer(c)


func _robe_mesh() -> ArrayMesh:
	# campana di stoffa sotto la testa: si stringe in basso come la coda di un fantasmino
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ns := 14
	var nr := 6
	var rows := []
	for j in nr + 1:
		var v := float(j) / nr
		var row := []
		for i in ns + 1:
			var u := float(i) / ns
			var a := u * TAU
			var r := lerpf(0.42, 0.5, sin(v * PI * 0.6)) * (1.0 - v * 0.35)
			row.append([Vector3(sin(a) * r, -v * 0.95, cos(a) * r + v * 0.15), Vector2(u, v), Vector3(sin(a), 0.2, cos(a)).normalized()])
		rows.append(row)
	for j in nr:
		for i in ns:
			for p in [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j][i], rows[j + 1][i + 1], rows[j + 1][i]]:
				st.set_normal(p[2])
				st.set_uv(p[1])
				st.add_vertex(p[0])
	return st.commit()


func _robe_tex(a: Color, b: Color) -> Texture2D:
	var im := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 32:
			var c := a
			if sin(x * 0.8) > 0.6:
				c = b
			var cut := int((sin(x * 0.785) * 0.5 + 0.5) * 6.0)
			if y >= 24 - cut:
				c = Color(0, 0, 0, 0)
			elif y >= 23 - cut:
				c = a.darkened(0.25)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


func _process(delta: float) -> void:
	t += delta
	body.position.y = sin(t * 3.0) * 0.06
	body.scale = Vector3(1.0 + sin(t * 6.0) * 0.03, 1.0 - sin(t * 6.0) * 0.03, 1.0) * 0.62
	for i in arms.size():
		var arm: Node3D = arms[i]
		var k := -1.0 if i == 0 else 1.0
		arm.rotation.x = lerpf(0.4, -0.6, reach) + sin(t * 6.0 + i * 1.7) * 0.25
		arm.rotation.y = k * (0.2 - reach * 0.3)
	for e in eyes:
		(e as Node3D).scale.y = 1.0 if fmod(t, 3.3) > 0.12 else 0.15
