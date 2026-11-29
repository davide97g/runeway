class_name Hero
extends Node3D
## L'apprendista mago: modello 3D fatto di pezzi (texture in pixel, contorno a guscio rovesciato),
## mantello che sventola (shader di stoffa), bastone con il cristallo che brilla. Animazioni nel codice.
## Avanti = -Z locale.

const OUTLINE := preload("res://shaders/outline.gdshader")

var skin: Dictionary
var hips: Node3D
var torso: Node3D
var head: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var staff: Node3D
var crystal: Node3D
var cloak: MeshInstance3D
var cloak_mat: ShaderMaterial
var acc: Node3D          # accessori della skin
var tail: Node3D
var phase := 0.0
var state := "run"
var t_state := 0.0
var lean := 0.0
var sparkle: CPUParticles3D
var glow_q: MeshInstance3D
var outline_mat: ShaderMaterial
var spin := 0.0


func _ready() -> void:
	build(G.skin_def())


func build(s: Dictionary) -> void:
	skin = s
	for c in get_children():
		c.queue_free()
	outline_mat = ShaderMaterial.new()
	outline_mat.shader = OUTLINE
	var body := Node3D.new()
	body.name = "body"
	add_child(body)
	hips = _pivot(body, Vector3(0, 0.82, 0))
	# gambe
	leg_l = _pivot(hips, Vector3(-0.1, 0, 0))
	leg_r = _pivot(hips, Vector3(0.1, 0, 0))
	for lg in [leg_l, leg_r]:
		_part(lg, Vector3(0.16, 0.42, 0.18), Vector3(0, -0.2, 0), s.legs)
		var kn := _pivot(lg, Vector3(0, -0.4, 0))
		_part(kn, Vector3(0.15, 0.3, 0.16), Vector3(0, -0.15, 0), s.legs)
		_part(kn, Vector3(0.18, 0.16, 0.27), Vector3(0, -0.33, -0.04), s.boots)
		_part(kn, Vector3(0.19, 0.05, 0.19), Vector3(0, -0.2, 0.0), s.boots.lightened(0.15))
		if lg == leg_l:
			knee_l = kn
		else:
			knee_r = kn
	# busto
	torso = _pivot(hips, Vector3(0, 0, 0))
	_part(torso, Vector3(0.42, 0.56, 0.26), Vector3(0, 0.28, 0), s.tunic, true)
	_part(torso, Vector3(0.44, 0.07, 0.28), Vector3(0, 0.05, 0), s.boots.darkened(0.1))
	_part(torso, Vector3(0.48, 0.16, 0.3), Vector3(0, 0.52, 0.0), s.cloak)  # spalle del mantello
	for k in [-1, 1]:
		var flap = _part(torso, Vector3(0.1, 0.62, 0.05), Vector3(k * 0.235, 0.2, -0.12), s.cloak, true)
		flap.rotation.z = k * 0.08
		_part(torso, Vector3(0.03, 0.6, 0.055), Vector3(k * 0.19, 0.2, -0.12), s.trim)
	_sphere(torso, 0.04, Vector3(0, 0.5, -0.15), s.crystal)  # fermaglio
	# borsa a tracolla
	_part(torso, Vector3(0.08, 0.2, 0.22), Vector3(-0.25, 0.04, 0.02), Color("7b5a40"), true)
	var strap := _part(torso, Vector3(0.05, 0.7, 0.29), Vector3(0.0, 0.3, 0.0), Color("6a4a34"))
	strap.rotation.z = 0.75
	# testa con cappuccio
	head = _pivot(torso, Vector3(0, 0.62, 0))
	var hood = _sphere(head, 0.215, Vector3(0, 0.19, 0.08), s.cloak, true)
	hood.scale = Vector3(1.0, 1.05, 1.0)
	_sphere(head, 0.155, Vector3(0, 0.15, -0.06), Color("f0d2b4"))
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.21
	tm.rings = 10
	tm.ring_segments = 4
	rim.mesh = tm
	rim.material_override = _mat(s.cloak.darkened(0.08))
	rim.position = Vector3(0, 0.17, -0.1)
	rim.rotation.x = PI * 0.5
	rim.scale = Vector3(1.0, 1.0, 1.15)
	head.add_child(rim)
	_part(head, Vector3(0.3, 0.08, 0.1), Vector3(0, 0.27, -0.13), s.hair)  # frangia
	for k in [-1, 1]:
		_part(head, Vector3(0.035, 0.05, 0.02), Vector3(k * 0.06, 0.15, -0.205), Color("2c3a3c"))
	var hood_tip = _part(head, Vector3(0.16, 0.16, 0.2), Vector3(0, 0.12, 0.2), s.cloak)
	hood_tip.rotation.x = 0.5
	acc = _pivot(head, Vector3(0, 0.33, 0.02))
	_accessory(s)
	# braccia
	arm_l = _pivot(torso, Vector3(-0.27, 0.5, 0))
	arm_r = _pivot(torso, Vector3(0.27, 0.5, 0))
	for ar in [arm_l, arm_r]:
		_part(ar, Vector3(0.13, 0.3, 0.13), Vector3(0, -0.14, 0), s.cloak)
		var el := _pivot(ar, Vector3(0, -0.28, 0))
		_part(el, Vector3(0.11, 0.26, 0.11), Vector3(0, -0.13, 0), s.tunic)
		_sphere(el, 0.065, Vector3(0, -0.28, 0), Color("f0d2b4"))
		if ar == arm_l:
			elbow_l = el
		else:
			elbow_r = el
	# bastone in mano destra
	staff = _pivot(elbow_r, Vector3(0, -0.28, 0))
	var wood = Mats.world("res://assets/tex/planks.png", Vector2(0.15, 0.6), s.wood * Color(1.6, 1.6, 1.6))
	var st := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.035
	cy.bottom_radius = 0.045
	cy.height = 1.5
	cy.radial_segments = 5
	cy.rings = 1
	st.mesh = cy
	st.material_override = wood
	st.position = Vector3(0, 0.35, 0)
	_outline(st, 0.018)
	staff.add_child(st)
	# rametti in cima
	var tw = _part(staff, Vector3(0.04, 0.22, 0.04), Vector3(0.06, 1.02, 0), s.wood)
	tw.rotation.z = -0.5
	crystal = _pivot(staff, Vector3(0, 1.2, 0))
	var cm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.34
	sm.radial_segments = 4
	sm.rings = 2
	cm.mesh = sm
	cm.material_override = Mats.color(s.crystal, 0.85)
	crystal.add_child(cm)
	glow_q = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	glow_q.mesh = q
	glow_q.material_override = Mats.glow(s.crystal, 0.55, 0, 0.25)
	crystal.add_child(glow_q)
	sparkle = CPUParticles3D.new()
	sparkle.amount = 10
	sparkle.lifetime = 0.7
	sparkle.local_coords = false
	sparkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkle.emission_sphere_radius = 0.15
	sparkle.gravity = Vector3(0, 0.6, 0)
	sparkle.initial_velocity_min = 0.1
	sparkle.initial_velocity_max = 0.4
	sparkle.scale_amount_min = 0.5
	sparkle.scale_amount_max = 1.0
	var pm := QuadMesh.new()
	pm.size = Vector2(0.07, 0.07)
	sparkle.mesh = pm
	sparkle.material_override = Mats.color(s.trail, 1.0)
	crystal.add_child(sparkle)
	# mantello
	cloak = MeshInstance3D.new()
	cloak.mesh = _cloak_mesh()
	cloak_mat = ShaderMaterial.new()
	cloak_mat.shader = Mats.CLOTH
	cloak_mat.set_shader_parameter("tex", _cloak_tex(s))
	cloak_mat.set_shader_parameter("back_dir", Vector3(0, 0.15, 1.0))
	cloak_mat.set_shader_parameter("freq", 9.0)
	cloak.material_override = cloak_mat
	cloak.position = Vector3(0, 0.56, 0.15)
	torso.add_child(cloak)
	tail = null
	if s.crown == "volpe":
		tail = _pivot(hips, Vector3(0, 0.0, 0.2))
		var t1 = _sphere(tail, 0.13, Vector3(0, -0.05, 0.18), s.cloak, true)
		t1.scale = Vector3(1, 1, 2.0)
		_sphere(tail, 0.09, Vector3(0, -0.08, 0.42), s.trim)
	if s.id == "oro":
		for k in [-1, 1]:
			var pa = _part(torso, Vector3(0.18, 0.1, 0.24), Vector3(k * 0.26, 0.6, 0), s.trim, true)
			pa.rotation.z = -k * 0.3


func _pivot(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n


func _pix_tex(c: Color) -> Texture2D:
	var im := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			var k := ((x * 7 + y * 13) % 5)
			im.set_pixel(x, y, c.darkened(0.08) if k == 0 else (c.lightened(0.05) if k == 3 else c))
	return ImageTexture.create_from_image(im)


func _mat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Mats.WORLD
	m.set_shader_parameter("tex", _pix_tex(c))
	m.set_shader_parameter("uv_scale", Vector2(1, 1))
	return m


func _outline(mi: MeshInstance3D, w := 0.025) -> void:
	var o := outline_mat.duplicate() as ShaderMaterial
	o.set_shader_parameter("width", w)
	var m: ShaderMaterial = mi.material_override
	if m:
		m = m.duplicate()
		m.next_pass = o
		mi.material_override = m


func _part(parent: Node3D, size: Vector3, p: Vector3, c: Color, outline := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(c)
	mi.position = p
	if outline or size.length() > 0.3:
		_outline(mi)
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, p: Vector3, c: Color, outline := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = _mat(c)
	mi.position = p
	if outline:
		_outline(mi)
	parent.add_child(mi)
	return mi


func _accessory(s: Dictionary) -> void:
	match s.crown:
		"fiori":
			for k in 9:
				var a := TAU * k / 9.0
				var p := Vector3(cos(a) * 0.19, 0.0 + sin(a * 2.0) * 0.015, sin(a) * 0.19)
				var f = _sphere(acc, 0.055, p, s.flower if k % 3 != 1 else s.flower.lightened(0.3))
				if k % 2 == 0:
					_part(acc, Vector3(0.06, 0.03, 0.08), p + Vector3(0, -0.04, 0.03), Color("8fb46a"))
		"foglie":
			for k in 8:
				var a := TAU * k / 8.0
				var lf = _part(acc, Vector3(0.09, 0.03, 0.13), Vector3(cos(a) * 0.19, 0.0, sin(a) * 0.19), s.flower if k % 2 == 0 else Color("d6a050"))
				lf.rotation = Vector3(0.3, -a, 0.4)
		"stelle":
			_ring(s.trim, 0.2)
			for k in 5:
				var a := TAU * k / 5.0
				var st = _sphere(acc, 0.04, Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2), s.flower)
				st.material_override = Mats.color(s.flower, 0.9)
		"ghiaccio":
			_ring(s.trim, 0.2)
			for k in 7:
				var a := TAU * k / 7.0
				var sp := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.04
				cm.height = 0.14 + (k % 2) * 0.08
				cm.radial_segments = 4
				sp.mesh = cm
				sp.material_override = Mats.color(s.crystal, 0.6)
				sp.position = Vector3(cos(a) * 0.19, 0.07, sin(a) * 0.19)
				acc.add_child(sp)
		"volpe":
			for k in [-1, 1]:
				var ear := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.08
				cm.height = 0.2
				cm.radial_segments = 4
				ear.mesh = cm
				ear.material_override = _mat(s.cloak)
				_outline(ear, 0.015)
				ear.position = Vector3(k * 0.12, 0.02, 0.03)
				ear.rotation.z = -k * 0.25
				acc.add_child(ear)
		"corona":
			_ring(s.trim, 0.21)
			for k in 6:
				var a := TAU * k / 6.0
				var pt = _part(acc, Vector3(0.05, 0.1, 0.05), Vector3(cos(a) * 0.21, 0.06, sin(a) * 0.21), s.trim)
				pt.rotation.y = -a


func _ring(c: Color, r: float) -> void:
	var t := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.025
	tm.outer_radius = r + 0.02
	tm.rings = 12
	tm.ring_segments = 4
	t.mesh = tm
	t.material_override = _mat(c)
	acc.add_child(t)


func _cloak_mesh() -> ArrayMesh:
	# griglia 6x8: in alto stretta (spalle), in basso larga, curva attorno al corpo
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 6
	var ny := 8
	var verts := []
	for j in ny + 1:
		var v := float(j) / ny
		var row := []
		for i in nx + 1:
			var u := float(i) / nx
			var half := lerpf(0.24, 0.36, v)
			var x := (u - 0.5) * 2.0 * half
			var z := 0.06 * cos((u - 0.5) * PI) + v * 0.06
			var y := -v * 0.95
			row.append([Vector3(x, y, z), Vector2(u, v)])
		verts.append(row)
	for j in ny:
		for i in nx:
			var a: Array = verts[j][i]
			var b: Array = verts[j][i + 1]
			var c: Array = verts[j + 1][i + 1]
			var d: Array = verts[j + 1][i]
			for p in [a, b, c, a, c, d]:
				st.set_normal(Vector3(0, 0, 1))
				st.set_uv(p[1])
				st.add_vertex(p[0])
	return st.commit()


func _cloak_tex(s: Dictionary) -> Texture2D:
	# 24x32: tinta del mantello, ricamo di foglioline, orlo frastagliato (trasparente)
	var w := 24
	var h := 32
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base: Color = s.cloak
	for y in h:
		for x in w:
			var c := base
			if (x + y * 3) % 7 == 0:
				c = base.darkened(0.08)
			if x < 2 or x > w - 3:
				c = base.darkened(0.15)
			# pieghe verticali
			if x % 6 == 3 and y > 6:
				c = base.darkened(0.12)
			# ricamo vicino all'orlo
			if y > h - 9 and y < h - 4 and ((x + y) % 4 == 0 or (x - y) % 5 == 0):
				c = s.trim
			# foglioline sparse
			if y > 8 and y < h - 10 and ((x * 5 + y * 3) % 23 == 0):
				c = s.trim.darkened(0.1)
			# orlo frastagliato
			var cut := int(abs(sin(x * 1.7)) * 3.0)
			if y >= h - cut:
				c = Color(0, 0, 0, 0)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


## Posa del frame. st: run, jump, slide, fall, stumble, idle, caught, glide, turn
func animate(delta: float, st: String, speed: float, turn_lean: float, air_t: float) -> void:
	if st != state:
		state = st
		t_state = 0.0
	t_state += delta
	phase += delta * (speed * 0.75 + 2.0)
	lean = lerpf(lean, turn_lean, minf(1.0, delta * 10.0))
	var body: Node3D = hips.get_parent()
	var p := phase
	var bob := 0.0
	var hy := 0.82
	var tx := -0.25
	var ll := 0.0
	var lr := 0.0
	var kl := 0.0
	var kr := 0.0
	var al := 0.0
	var ar := 0.0
	var el := -0.3
	var er := -0.6
	var flutter := clampf(speed / 10.0, 0.4, 2.0)
	var lift := 0.0
	var roll := lean * 0.35
	var spin_t := 0.0
	match st:
		"run", "turn":
			ll = sin(p) * 0.9
			lr = -sin(p) * 0.9
			kl = maxf(0.0, -cos(p)) * 1.3 + 0.2
			kr = maxf(0.0, cos(p)) * 1.3 + 0.2
			al = -sin(p) * 0.8
			ar = sin(p) * 0.35 + 0.4
			el = -0.6
			er = -0.9
			bob = absf(sin(p)) * 0.07
			tx = -0.3
		"idle":
			ll = 0.05
			lr = -0.05
			al = 0.05 + sin(t_state * 1.5) * 0.03
			ar = 0.25
			er = -0.4
			bob = sin(t_state * 2.0) * 0.012
			tx = 0.0
			flutter = 0.35
		"jump", "glide":
			var k := clampf(air_t * 3.0, 0.0, 1.0)
			ll = 1.0 * k
			lr = -0.3 * k
			kl = 1.3 * k
			kr = 1.0 * k
			al = -1.6 * k
			ar = 0.6 + 0.9 * k
			el = -0.4
			er = -1.2
			tx = -0.15
			lift = 1.0 if st == "jump" else 0.6
			if st == "glide":
				al = -2.6
				ar = 2.0
				lift = -0.4
				flutter = 2.6
		"slide":
			hy = 0.36
			tx = 0.95
			ll = 1.35
			lr = 1.1
			kl = 0.2
			kr = 0.6
			al = -0.6
			ar = 0.9
			er = -0.4
			lift = 0.3
		"stumble":
			var k2 := sin(clampf(t_state / 0.5, 0.0, 1.0) * PI)
			tx = -0.3 - 0.7 * k2
			ll = sin(p) * 0.6
			lr = -sin(p) * 0.6
			kl = 0.8
			kr = 0.6
			al = -1.8 * k2
			ar = 1.4 * k2
			bob = -0.15 * k2
		"fall":
			al = -2.8
			ar = -2.5
			ll = 0.6 + sin(t_state * 14.0) * 0.4
			lr = -0.4 - sin(t_state * 14.0) * 0.4
			kl = 0.8
			kr = 0.6
			tx = 0.4
			lift = 1.5
			flutter = 2.5
			spin_t = t_state * 2.5
		"caught":
			tx = -0.9
			hy = 0.55
			ll = 1.4
			lr = 1.2
			kl = 1.6
			kr = 1.5
			al = -1.0
			ar = -0.8
			flutter = 0.3
	var f := minf(1.0, delta * 16.0)
	body.position.y = lerpf(body.position.y, bob, f)
	hips.position.y = lerpf(hips.position.y, hy, f)
	torso.rotation.x = lerp_angle(torso.rotation.x, tx, f)
	leg_l.rotation.x = lerp_angle(leg_l.rotation.x, ll, f)
	leg_r.rotation.x = lerp_angle(leg_r.rotation.x, lr, f)
	knee_l.rotation.x = lerp_angle(knee_l.rotation.x, -kl, f)
	knee_r.rotation.x = lerp_angle(knee_r.rotation.x, -kr, f)
	arm_l.rotation.x = lerp_angle(arm_l.rotation.x, al, f)
	arm_r.rotation.x = lerp_angle(arm_r.rotation.x, ar, f)
	elbow_l.rotation.x = lerp_angle(elbow_l.rotation.x, el, f)
	elbow_r.rotation.x = lerp_angle(elbow_r.rotation.x, er, f)
	arm_l.rotation.z = lerp_angle(arm_l.rotation.z, -0.15 if st != "glide" else -1.2, f)
	arm_r.rotation.z = lerp_angle(arm_r.rotation.z, 0.12 if st != "glide" else 1.2, f)
	staff.rotation.x = lerp_angle(staff.rotation.x, -0.9 if st in ["run", "turn", "stumble"] else -0.3, f)
	body.rotation.z = lerp_angle(body.rotation.z, -roll, f)
	body.rotation.x = spin_t
	head.rotation.x = -torso.rotation.x * 0.6
	if tail:
		tail.rotation.y = sin(phase * 0.5) * 0.4
		tail.rotation.x = -0.3 + sin(phase) * 0.1
	cloak_mat.set_shader_parameter("flutter", flutter)
	cloak_mat.set_shader_parameter("lift", lift)


func crystal_pos() -> Vector3:
	return crystal.global_position
