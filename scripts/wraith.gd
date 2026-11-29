class_name Wraith
extends Node3D
## Lo Spettro dei Rovi: un cappuccio vuoto di stracci color crepuscolo, occhi di luce fredda e braccia di rovi.
## Fluttua dietro al giocatore; si avvicina quando inciampi. Avanti = -Z locale.

var cloak_mat: ShaderMaterial
var arms: Array = []
var t := 0.0
var mist: CPUParticles3D
var eyes: Array = []
var reach := 0.0  # 0 riposo, 1 artigli tesi


func _ready() -> void:
	var dark := Color("464060")
	var darker := Color("2c2a3c")
	# corpo: veste lunga a brandelli (stoffa) + cappuccio
	var body := MeshInstance3D.new()
	body.mesh = _robe_mesh()
	cloak_mat = ShaderMaterial.new()
	cloak_mat.shader = Mats.CLOTH
	cloak_mat.set_shader_parameter("tex", _robe_tex(dark, darker))
	cloak_mat.set_shader_parameter("back_dir", Vector3(0, 0.1, 0.9))
	cloak_mat.set_shader_parameter("flutter", 1.6)
	cloak_mat.set_shader_parameter("freq", 6.0)
	body.material_override = cloak_mat
	body.position = Vector3(0, 2.2, 0)
	add_child(body)
	var hood := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.85
	sm.radial_segments = 8
	sm.rings = 4
	hood.mesh = sm
	hood.material_override = Mats.color(dark)
	hood.position = Vector3(0, 2.35, 0.05)
	add_child(hood)
	var face := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.27
	sm2.height = 0.6
	sm2.radial_segments = 8
	sm2.rings = 4
	face.mesh = sm2
	face.material_override = Mats.color(Color("1e1e2a"))
	face.position = Vector3(0, 2.3, -0.14)
	add_child(face)
	for k in [-1, 1]:
		var e := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.07)
		e.mesh = q
		e.material_override = Mats.color(Color("96f0dc"), 1.0)
		e.position = Vector3(k * 0.1, 2.33, -0.42)
		e.rotation.y = PI
		add_child(e)
		eyes.append(e)
		var g := MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(0.5, 0.5)
		g.mesh = q2
		g.material_override = Mats.glow(Color(0.5, 0.95, 0.85), 0.7, 0, 0.3)
		g.position = Vector3(k * 0.1, 2.33, -0.45)
		add_child(g)
	# braccia di rovi con spine
	var bramble := Mats.color(Color("3c4a30"))
	var thorn := Mats.color(Color("6a7a4a"))
	for k in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(k * 0.4, 1.95, -0.05)
		add_child(arm)
		var mb := MB.new()
		var pts := [Vector3.ZERO, Vector3(k * 0.25, -0.2, -0.35), Vector3(k * 0.2, -0.25, -0.8), Vector3(k * 0.1, -0.15, -1.15)]
		for i in pts.size() - 1:
			mb.cyl(bramble, pts[i], pts[i + 1], 0.07 - i * 0.015, 5)
			var mid: Vector3 = (pts[i] + pts[i + 1]) * 0.5
			mb.cone(thorn, mid, mid + Vector3(k * 0.12, 0.08, 0.0), 0.03, 3)
			mb.cone(thorn, mid, mid + Vector3(0, -0.12, -0.05), 0.03, 3)
		# artigli
		for c in 3:
			var tip: Vector3 = pts[-1]
			mb.cone(thorn, tip, tip + Vector3(k * 0.08 * (c - 1), -0.08, -0.22), 0.035, 3)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit()
		arm.add_child(mi)
		arms.append(arm)
	# foschia che lascia dietro
	mist = CPUParticles3D.new()
	mist.amount = 26
	mist.lifetime = 1.2
	mist.local_coords = false
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(0.4, 0.5, 0.3)
	mist.gravity = Vector3(0, 0.3, 0)
	mist.initial_velocity_min = 0.0
	mist.initial_velocity_max = 0.3
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 2.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	mist.scale_amount_curve = curve
	var pm := QuadMesh.new()
	pm.size = Vector2(0.25, 0.25)
	mist.mesh = pm
	mist.material_override = Mats.color(Color("5c5878"))
	mist.position = Vector3(0, 0.9, 0.2)
	add_child(mist)


func _robe_mesh() -> ArrayMesh:
	# cono aperto di stoffa: 10 spicchi, 6 anelli, dall'alto (spalle) al basso (stracci)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ns := 10
	var nr := 6
	var rows := []
	for j in nr + 1:
		var v := float(j) / nr
		var row := []
		for i in ns + 1:
			var u := float(i) / ns
			var a := u * TAU
			var r := lerpf(0.32, 0.7, v)
			row.append([Vector3(sin(a) * r, -v * 2.0, cos(a) * r), Vector2(u, v), Vector3(sin(a), 0.3, cos(a)).normalized()])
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
			var c := a if (x / 3 + y / 4) % 2 == 0 else a.darkened(0.12)
			if x % 4 == 0:
				c = b
			var cut := int(absf(sin(x * 2.3) * 7.0))
			if y >= 24 - cut:
				c = Color(0, 0, 0, 0)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


func _process(delta: float) -> void:
	t += delta
	for i in arms.size():
		var arm: Node3D = arms[i]
		var k := -1.0 if i == 0 else 1.0
		arm.rotation.x = lerpf(0.5, -0.5, reach) + sin(t * 5.0 + i) * 0.15
		arm.rotation.y = k * (0.3 - reach * 0.35)
	position.y += 0.0
	for e in eyes:
		(e as Node3D).scale = Vector3.ONE * (1.0 if fmod(t, 3.1) > 0.12 else 0.2)
