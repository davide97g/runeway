class_name Hero
extends Node3D
## L'apprendista mago in versione chibi: testa grande e tonda (circa 2/5 dell'altezza), corpo piccolo e morbido,
## arti corti, occhioni con il riflesso, guance rosa. Tutto fatto di sfere e capsule lisce con lo shader a tre toni;
## il contorno colorato lo disegna il compositing 2D (strato dei personaggi a 960x540).
## Animazione procedurale con molle: corsa con schiacciamento e allungamento, testa che rimbalza in ritardo,
## punta del cappuccio e corona che oscillano, salto con anticipo e atterraggio morbido, scivolata, respiro e
## battito di ciglia da fermo. Avanti = -Z locale.

const TOON := preload("res://shaders/toon.gdshader")
const LAYER := 2   # strato di rendering dei personaggi

var skin: Dictionary
var root: Node3D        # radice della posa (squash & stretch)
var body: Node3D
var head: Node3D
var hood_tip: Node3D
var crown: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var staff: Node3D
var crystal: Node3D
var cloak: MeshInstance3D
var cloak_mat: ShaderMaterial
var eyes: Array = []
var tail: Node3D
var sparkle: CPUParticles3D
var scarf: Array = []     # due nastri della sciarpa
var satchel: Node3D
var swing := Vector2.ZERO  # molla di sciarpa e borsa
var swing_v := Vector2.ZERO

var state := "idle"
var t_state := 0.0
var phase := 0.0
var t := 0.0
var blink_t := 2.0
var squash := 0.0       # >0 schiacciato, <0 allungato (molla)
var squash_v := 0.0
var head_lag := Vector2.ZERO   # oscillazione della testa (molla)
var head_lag_v := Vector2.ZERO
var tip := Vector2.ZERO        # punta del cappuccio / corona
var tip_v := Vector2.ZERO
var pose := {}                 # valori correnti, sfumati verso il bersaglio
var last_root_y := 0.0
var lean := 0.0


func _ready() -> void:
	if skin.is_empty():
		build(G.skin_def())


func _toon(c: Color, em := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", c)
	# ombra fredda e un po' satura, come nel riferimento; marroni e arancio con ombra calda
	var sh := Color(0.62, 0.66, 0.9)
	if c.s > 0.3 and c.h > 0.03 and c.h < 0.17:
		sh = Color(0.8, 0.6, 0.62)
	m.set_shader_parameter("shade", sh)
	m.set_shader_parameter("emission", em)
	return m


func _pivot(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n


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


func _caps(parent: Node3D, r: float, h: float, p: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(h, r * 2.0)
	cm.radial_segments = 14
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = _toon(c)
	mi.position = p
	parent.add_child(mi)
	return mi


func build(s: Dictionary) -> void:
	skin = s
	for c in get_children():
		remove_child(c)
		c.queue_free()
	eyes.clear()
	scarf.clear()
	pose.clear()
	root = _pivot(self, Vector3.ZERO)
	# gambe corte con stivaletti tondi
	leg_l = _pivot(root, Vector3(-0.1, 0.36, 0))
	leg_r = _pivot(root, Vector3(0.1, 0.36, 0))
	for lg in [leg_l, leg_r]:
		_caps(lg, 0.075, 0.26, Vector3(0, -0.13, 0), s.legs)
		_ball(lg, 0.105, Vector3(0, -0.29, -0.03), s.boots, Vector3(1.0, 0.72, 1.35))
		_ball(lg, 0.08, Vector3(0, -0.2, 0.0), s.boots.lightened(0.12), Vector3(1.15, 0.45, 1.15))
	# corpo morbido (tunica) con cintura e borsa
	body = _pivot(root, Vector3(0, 0.36, 0))
	_ball(body, 0.21, Vector3(0, 0.2, 0), s.tunic, Vector3(1.0, 1.12, 0.9))
	_ball(body, 0.2, Vector3(0, 0.1, 0), s.boots.darkened(0.15), Vector3(1.08, 0.18, 0.98))
	satchel = _pivot(body, Vector3(-0.25, 0.2, 0.12))
	_ball(satchel, 0.1, Vector3(-0.04, -0.12, 0.03), Color("9a6a44"), Vector3(0.75, 0.95, 1.15))
	_ball(satchel, 0.07, Vector3(-0.05, -0.07, 0.03), Color("b5835a"), Vector3(0.8, 0.45, 1.2))
	_ball(satchel, 0.02, Vector3(-0.12, -0.08, -0.03), Color("ffe680"), Vector3.ONE, 8, 0.4)
	var strap := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.2
	tm.outer_radius = 0.235
	tm.rings = 18
	tm.ring_segments = 6
	strap.mesh = tm
	strap.material_override = _toon(Color("7b5236"))
	strap.position = Vector3(0, 0.22, 0)
	strap.rotation = Vector3(0, 0, 0.9)
	strap.scale = Vector3(1, 1, 0.92)
	body.add_child(strap)
	# mantellina sulle spalle e fermaglio
	_ball(body, 0.24, Vector3(0, 0.36, 0.02), s.cloak, Vector3(1.0, 0.5, 0.95))
	_ball(body, 0.045, Vector3(0, 0.33, -0.21), s.crystal, Vector3.ONE, 10, 0.6)
	# braccia corte
	arm_l = _pivot(body, Vector3(-0.22, 0.33, 0))
	arm_r = _pivot(body, Vector3(0.22, 0.33, 0))
	for ar in [arm_l, arm_r]:
		_caps(ar, 0.06, 0.24, Vector3(0, -0.1, 0), s.cloak)
		_ball(ar, 0.06, Vector3(0, -0.23, 0), Color("ffdcc0"))
	# testa grande
	head = _pivot(body, Vector3(0, 0.46, 0))
	var face_c := Color("ffdcc0")
	# cappuccio di stoffa: avvolge la testa e ricade su spalle e mantello
	var hood := MeshInstance3D.new()
	hood.mesh = Shapes.hood(0.3, 0.2, 0.42)
	var hm := _toon(s.cloak.lightened(0.04))
	hood.material_override = hm
	hood.position = Vector3(0, 0.27, 0.06)
	head.add_child(hood)
	# luce morbida in alto sul cappuccio (niente cucitura scura: sembrava una serratura)
	var hl := _ball(head, 0.12, Vector3(-0.06, 0.47, 0.17), s.cloak.lightened(0.14), Vector3(1.6, 0.35, 1.0), 14)
	hl.rotation.x = -0.6
	# ciuffi di capelli che spuntano ai lati
	for k in [-1, 1]:
		_ball(head, 0.07, Vector3(k * 0.24, 0.13, -0.1), s.hair, Vector3(0.7, 1.2, 0.8), 10)
	var face := _ball(head, 0.268, Vector3(0, 0.24, -0.045), face_c, Vector3.ONE, 22)        # viso
	(face.material_override as ShaderMaterial).set_shader_parameter("rim", 0.0)
	_ball(head, 0.21, Vector3(0, 0.42, -0.11), s.hair, Vector3(1.15, 0.42, 0.8), 16)        # frangia
	_ball(head, 0.07, Vector3(-0.14, 0.33, -0.2), s.hair, Vector3(0.9, 0.9, 0.7), 10)
	_ball(head, 0.07, Vector3(0.12, 0.34, -0.21), s.hair, Vector3(0.9, 0.9, 0.7), 10)
	# bordo del cappuccio attorno al viso
	var rim := MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.22
	rt.outer_radius = 0.285
	rt.rings = 24
	rt.ring_segments = 8
	rim.mesh = rt
	rim.material_override = _toon(s.cloak.darkened(0.05))
	rim.position = Vector3(0, 0.25, -0.12)
	rim.rotation.x = PI * 0.5
	rim.scale = Vector3(1.0, 0.6, 1.08)
	head.add_child(rim)
	# occhioni con il riflesso, guance rosa
	for k in [-1, 1]:
		var e := _pivot(head, Vector3(k * 0.095, 0.22, -0.283))
		_ball(e, 0.048, Vector3.ZERO, Color("2a2f45"), Vector3(0.85, 1.25, 0.45), 12)
		_ball(e, 0.017, Vector3(k * -0.012, 0.022, -0.02), Color.WHITE, Vector3.ONE, 8, 1.0)
		_ball(e, 0.009, Vector3(k * 0.012, -0.02, -0.02), Color("bfe0ff"), Vector3.ONE, 6, 1.0)
		eyes.append(e)
		_ball(head, 0.045, Vector3(k * 0.165, 0.13, -0.24), Color("ff9fb2"), Vector3(1.2, 0.6, 0.4), 10, 0.3)
	_ball(head, 0.012, Vector3(0, 0.12, -0.31), Color("e08a8a"), Vector3(1.6, 0.8, 0.6), 8)  # boccuccia
	# punta del cappuccio che ciondola
	# pieghe e cucitura dietro: il cappuccio non è una palla
	for k in [-1, 1]:
		var fold := _ball(head, 0.045, Vector3(k * 0.16, 0.12, 0.27), s.cloak.darkened(0.1), Vector3(0.45, 2.6, 0.5), 10)
		fold.rotation.z = k * 0.45
	# spalle larghe sotto il cappuccio
	_ball(body, 0.2, Vector3(0, 0.4, 0.04), s.cloak.lightened(0.06), Vector3(1.6, 0.45, 1.15), 16)
	# punta morbida che ricade indietro e ciondola (tubo affusolato curvo)
	hood_tip = _pivot(head, Vector3(0, 0.5, 0.2))
	var tipm := MeshInstance3D.new()
	# la punta ricade di lato (non a metà schiena), col pompon in fondo
	var tip_pts := Shapes.bend(Vector3.ZERO, Vector3(0.2, 0.6, 1).normalized(), Vector3(0.75, -0.55, 0.3).normalized(), 0.34)
	tipm.mesh = Shapes.tube(tip_pts, 0.1, 0.025)
	tipm.material_override = _toon(s.cloak)
	hood_tip.add_child(tipm)
	_ball(hood_tip, 0.045, tip_pts[-1], s.trim, Vector3.ONE, 10)  # pompon
	# corona
	crown = _pivot(head, Vector3(0, 0.4, 0.05))
	_accessory(s)
	# bastone corto con il cristallo
	staff = _pivot(arm_r, Vector3(0, -0.23, 0))
	var st := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.028
	cy.bottom_radius = 0.034
	cy.height = 1.0
	cy.radial_segments = 8
	cy.rings = 1
	st.mesh = cy
	st.material_override = _toon(s.wood)
	st.position = Vector3(0, 0.2, 0)
	staff.add_child(st)
	_ball(staff, 0.05, Vector3(0, 0.7, 0), s.wood, Vector3(1.2, 1.0, 1.2), 10)
	_ball(staff, 0.03, Vector3(0.05, 0.66, 0), Color("7fc46a"), Vector3(1.4, 0.6, 1.0), 8)
	crystal = _pivot(staff, Vector3(0, 0.86, 0))
	var cm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.3
	sm.radial_segments = 6
	sm.rings = 3
	cm.mesh = sm
	cm.material_override = _toon(s.crystal, 0.75)
	crystal.add_child(cm)
	var gq := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45)
	gq.mesh = q
	gq.material_override = Mats.glow(s.crystal, 0.5, 0, 0.25)
	gq.set_meta("world", true)  # i bagliori additivi vanno nello strato del mondo
	crystal.add_child(gq)
	sparkle = CPUParticles3D.new()
	sparkle.amount = 8
	sparkle.lifetime = 0.8
	sparkle.local_coords = false
	sparkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkle.emission_sphere_radius = 0.12
	sparkle.gravity = Vector3(0, 0.5, 0)
	sparkle.initial_velocity_max = 0.3
	var pm := QuadMesh.new()
	pm.size = Vector2(0.05, 0.05)
	sparkle.mesh = pm
	sparkle.material_override = _toon(s.trail, 1.0)
	crystal.add_child(sparkle)
	# mantello di stoffa
	cloak = MeshInstance3D.new()
	cloak.mesh = _cloak_mesh()
	cloak_mat = ShaderMaterial.new()
	cloak_mat.shader = Mats.CLOTH
	cloak_mat.set_shader_parameter("tex", _cloak_tex(s))
	cloak_mat.set_shader_parameter("back_dir", Vector3(0, 0.2, 1.0))
	cloak_mat.set_shader_parameter("freq", 8.0)
	cloak_mat.set_shader_parameter("lining", s.trim.lerp(Color("fff6e8"), 0.5))
	cloak.material_override = cloak_mat
	cloak.position = Vector3(0, 0.4, 0.13)
	body.add_child(cloak)
	cloak.visible = false  # niente mantello: corre libero (v. VERSIONI)
	tail = null
	if s.crown == "volpe":
		tail = _pivot(body, Vector3(0, 0.08, 0.18))
		_ball(tail, 0.12, Vector3(0, 0.02, 0.14), s.cloak, Vector3(0.9, 0.9, 1.7))
		_ball(tail, 0.075, Vector3(0, 0.04, 0.33), s.trim, Vector3(1, 1, 1.2))
	if s.id == "oro":
		for k in [-1, 1]:
			_ball(body, 0.1, Vector3(k * 0.22, 0.38, 0), s.trim, Vector3(1.1, 0.7, 1.1))
	_set_layer(self)


func _set_layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1 if n.has_meta("world") else 1 << (LAYER - 1)
	for c in n.get_children():
		_set_layer(c)


func _flower(parent: Node3D, p: Vector3, c: Color, centre: Color, size := 1.0) -> void:
	var f := _pivot(parent, p)
	# la corolla guarda in fuori (e un po' in su): da dietro si vedono i petali
	var out := Vector3(p.x, 0.0, p.z).normalized()
	if out.length() > 0.1:
		var up := (out + Vector3(0, 0.8, 0)).normalized()
		var side := up.cross(Vector3(0, 1, 0)).normalized()
		f.basis = Basis(side, up, side.cross(up)).orthonormalized()
	for k in 5:
		var a := TAU * k / 5.0
		_ball(f, 0.032 * size, Vector3(cos(a) * 0.035, 0.0, sin(a) * 0.035) * size, c, Vector3(1, 0.6, 1), 8)
	_ball(f, 0.022 * size, Vector3(0, 0.012, 0), centre, Vector3.ONE, 8, 0.3)


func _accessory(s: Dictionary) -> void:
	match s.crown:
		"fiori":
			var cols: Array = [s.flower, Color("ffaac8"), Color("fff6e8"), s.flower, Color("ffe680"), Color("ffaac8"), Color("fff6e8"), s.flower]
			for k in 8:
				var a := TAU * k / 8.0 + 0.2
				var p := Vector3(cos(a) * 0.27, sin(a * 3.0) * 0.015 + 0.01, sin(a) * 0.27 * 0.95)
				_ball(crown, 0.05, p + Vector3(0.0, -0.035, 0.0), Color("6fbf5a"), Vector3(1.6, 0.5, 1.0), 8)
				_flower(crown, p, cols[k], Color("ffd060") if cols[k] != Color("ffe680") else Color("ff9a60"), 2.0 if k % 2 == 0 else 1.6)
				var a2 := a + TAU / 16.0
				_ball(crown, 0.022, Vector3(cos(a2) * 0.28, 0.03, sin(a2) * 0.27), Color("fff6e8") if k % 2 else Color("ffe680"), Vector3.ONE, 6, 0.3)
		"foglie":
			for k in 8:
				var a := TAU * k / 8.0
				_ball(crown, 0.06, Vector3(cos(a) * 0.24, 0.0, sin(a) * 0.22), s.flower if k % 2 == 0 else Color("e8b04a"), Vector3(1.4, 0.45, 0.8), 8)
		"stelle":
			_ring(s.trim, 0.25)
			for k in 5:
				var a := TAU * k / 5.0
				_ball(crown, 0.04, Vector3(cos(a) * 0.25, 0.04, sin(a) * 0.23), s.flower, Vector3(1, 1, 0.5), 6, 0.9)
		"ghiaccio":
			_ring(s.trim, 0.25)
			for k in 7:
				var a := TAU * k / 7.0
				var sp := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.035
				cm.height = 0.12 + (k % 2) * 0.07
				cm.radial_segments = 6
				sp.mesh = cm
				sp.material_override = _toon(s.crystal, 0.5)
				sp.position = Vector3(cos(a) * 0.24, 0.06, sin(a) * 0.22)
				crown.add_child(sp)
		"volpe":
			for k in [-1, 1]:
				var ear := _pivot(crown, Vector3(k * 0.15, -0.02, 0.02))
				ear.rotation.z = -k * 0.35
				var cm := MeshInstance3D.new()
				var c2 := CylinderMesh.new()
				c2.top_radius = 0.01
				c2.bottom_radius = 0.1
				c2.height = 0.22
				c2.radial_segments = 10
				cm.mesh = c2
				cm.material_override = _toon(s.cloak)
				cm.position = Vector3(0, 0.1, 0)
				ear.add_child(cm)
				_ball(ear, 0.05, Vector3(0, 0.07, -0.05), s.trim, Vector3(1, 1.3, 0.4), 8)
		"corona":
			_ring(s.trim, 0.25)
			for k in 6:
				var a := TAU * k / 6.0
				_ball(crown, 0.035, Vector3(cos(a) * 0.25, 0.06, sin(a) * 0.23), s.trim, Vector3(0.8, 1.6, 0.8), 8)
				if k % 2 == 0:
					_ball(crown, 0.022, Vector3(cos(a) * 0.255, 0.01, sin(a) * 0.235), Color("ff7a8a"), Vector3.ONE, 6, 0.5)


func _ring(c: Color, r: float) -> void:
	var t2 := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.02
	tm.outer_radius = r + 0.02
	tm.rings = 20
	tm.ring_segments = 6
	t2.mesh = tm
	t2.material_override = _toon(c)
	t2.scale = Vector3(1, 1, 0.92)
	crown.add_child(t2)


func _hood_tex(s: Dictionary) -> Texture2D:
	# 32x16: motivo leggero di foglioline più chiare/scure sul cappuccio (moltiplica il colore)
	var im := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 32:
			var v := 1.0
			if (x + y * 2) % 9 == 0 and y % 4 == 1:
				v = 0.86
			if (x * 3 + y) % 13 == 0 and y % 5 == 3:
				v = 0.92
			im.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(im)


func _cloak_mesh() -> ArrayMesh:
	# mantello: stretto alle spalle, largo e tondo in basso, curvo attorno al corpo
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 8
	var ny := 8
	var verts := []
	for j in ny + 1:
		var v := float(j) / ny
		var row := []
		for i in nx + 1:
			var u := float(i) / nx
			var a := (u - 0.5) * lerpf(2.6, 3.5, v)
			var r := lerpf(0.23, 0.42, v)
			var x := sin(a) * r
			var z := cos(a) * r * 0.75 - 0.08
			var y := -v * 0.44
			row.append([Vector3(x, y, z), Vector2(u, v), Vector3(sin(a), 0, cos(a))])
		verts.append(row)
	for j in ny:
		for i in nx:
			for p in [verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j][i], verts[j + 1][i + 1], verts[j + 1][i]]:
				st.set_normal(p[2])
				st.set_uv(p[1])
				st.add_vertex(p[0])
	return st.commit()


func _cloak_tex(s: Dictionary) -> Texture2D:
	# 32x32: tre toni del mantello, ricamo di foglioline vicino all'orlo, orlo tondeggiante
	var w := 32
	var h := 32
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base: Color = s.cloak
	for y in h:
		for x in w:
			var c := base
			# tre toni: pieghe scure, tinta, luce sulle creste
			var fold := sin(x * 0.55 + 0.6 + y * 0.05) * 0.5 + 0.5
			if fold < 0.25:
				c = base.darkened(0.16)
			elif fold > 0.82:
				c = base.lightened(0.12)
			if y > h - 9 and y < h - 5 and (x % 4 == 1 or (x + y) % 4 == 0):
				c = s.trim
			if y > 6 and y < h - 11 and ((x * 7 + y * 5) % 41 == 0):
				c = s.trim.lerp(base, 0.4)
			var cut := int((sin(x * 0.4) * 0.5 + 0.5) * 2.0 + (1 if x % 8 == 4 else 0))
			if y >= h - cut:
				c = Color(0, 0, 0, 0)
			elif y >= h - cut - 1:
				c = base.darkened(0.2)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


## Trigger visivi chiamati dal gioco.
func takeoff() -> void:
	squash_v -= 9.0


func landed() -> void:
	squash_v += 11.0


func bump() -> void:
	squash_v += 7.0
	head_lag_v.x += 6.0


func _spring(x: float, v: float, target: float, k: float, damp: float, dt: float) -> Vector2:
	# semi-implicito a passi piccoli: stabile anche a tempo accelerato (prove senza finestra)
	var n := maxi(1, ceili(dt / 0.008))
	var h := dt / n
	for i in n:
		v += ((target - x) * k - v * damp) * h
		x += v * h
	return Vector2(x, v)


func _p(key: String, target: float, rate: float, dt: float) -> float:
	var cur: float = pose.get(key, target)
	cur = lerpf(cur, target, 1.0 - exp(-rate * dt))
	pose[key] = cur
	return cur


var step_acc := 0.0


## Posa del frame. st: run, jump, slide, fall, stumble, idle, caught, glide.
## Con G.anim_step = 1 le pose cambiano a 12 fps (come un'animazione disegnata); la posizione resta fluida.
func animate(delta: float, st: String, speed: float, turn_lean: float, air_t: float) -> void:
	if G.anim_step == 0:
		_pose(delta, st, speed, turn_lean, air_t)
		return
	step_acc += delta
	if step_acc >= 1.0 / 12.0 or st != state:
		_pose(step_acc, st, speed, turn_lean, air_t)
		step_acc = 0.0


func _pose(delta: float, st: String, speed: float, turn_lean: float, air_t: float) -> void:
	if st != state:
		state = st
		t_state = 0.0
	t_state += delta
	t += delta
	var run := st == "run" or st == "stumble"
	phase += delta * (speed * 0.95 + 3.0) if run else delta * 2.0
	var p := phase
	var by := 0.0          # sollevamento del corpo
	var tilt := 0.0        # inclinazione avanti (-) / indietro (+)
	var ll := 0.0
	var lr := 0.0
	var al := 0.0
	var ar := 0.6
	var az := 0.25
	var head_t := 0.0
	var flutter := clampf(speed / 10.0, 0.3, 2.2)
	var lift := 0.0
	var stretch_t := 0.0
	var roll_extra := 0.0
	var spin := 0.0
	var twist := 0.0
	match st:
		"run":
			# corsa vera: falcata lunga, braccia che pompano opposte alle gambe, busto avanti che ruota
			ll = sin(p) * 1.25
			lr = -sin(p) * 1.25
			al = -sin(p) * 1.35
			ar = sin(p) * 1.35
			az = 0.12
			by = absf(sin(p)) * 0.1
			tilt = -0.38
			twist = sin(p) * 0.28
			stretch_t = -cos(p * 2.0) * 0.08
			head_t = 0.22
		"idle":
			ar = 0.35 + sin(t * 1.3) * 0.03
			al = 0.08 + sin(t * 1.3 + 0.5) * 0.04
			az = 0.18
			stretch_t = sin(t * 2.2) * 0.025
			head_t = sin(t * 0.7) * 0.05
			roll_extra = sin(t * 0.5) * 0.04
			flutter = 0.3
		"jump", "glide":
			var k := clampf(air_t * 4.0, 0.0, 1.0)
			ll = 1.3 * k
			lr = 0.5 * k
			al = -2.2 * k
			ar = 1.6
			az = 0.5
			tilt = -0.1
			lift = 1.0
			head_t = -0.1
			if st == "glide":
				al = -2.8
				ar = 2.6
				az = 1.2
				lift = -0.3
				flutter = 2.6
				ll = 0.4
				lr = -0.2
		"slide":
			by = -0.12
			tilt = 0.95
			ll = 1.5
			lr = 1.3
			al = -0.9
			ar = 1.5
			az = 0.7
			head_t = -0.75
			lift = 0.4
		"stumble":
			var k2 := sin(clampf(t_state / 0.5, 0.0, 1.0) * PI)
			ll = sin(p) * 0.7
			lr = -sin(p) * 0.7
			tilt = -0.25 - 0.7 * k2
			al = -2.2 * k2
			ar = 2.0 * k2
			az = 0.8 * k2
			head_t = 0.4 * k2
		"fall":
			al = -2.8 + sin(t * 18.0) * 0.4
			ar = 2.8 + sin(t * 18.0 + 1.0) * 0.4
			az = 1.0
			ll = 0.6 + sin(t * 14.0) * 0.5
			lr = -0.4 - sin(t * 14.0) * 0.5
			lift = 1.6
			flutter = 2.6
			spin = t_state * 2.2
		"caught":
			by = -0.05
			tilt = 0.4
			ll = 1.2
			lr = 1.0
			al = -1.2
			ar = 1.4
			az = 0.9
			head_t = -0.3
			flutter = 0.4
	# battito di ciglia
	blink_t -= delta
	var eye_s := 1.0
	if blink_t < 0.12:
		eye_s = 0.15
		if blink_t < 0.0:
			blink_t = randf_range(1.8, 4.0)
	if st == "caught" or st == "fall":
		eye_s = 0.25
	for e in eyes:
		(e as Node3D).scale.y = lerpf((e as Node3D).scale.y, eye_s, minf(1.0, delta * 30.0))
	# molle: schiacciamento, testa, punta del cappuccio
	var sq := _spring(squash, squash_v, stretch_t, 180.0, 14.0, delta)
	squash = sq.x
	squash_v = sq.y
	var vy := (global_position.y - last_root_y) / maxf(delta, 0.001)
	last_root_y = global_position.y
	var hx := _spring(head_lag.x, head_lag_v.x, head_t, 120.0, 11.0, delta)
	head_lag.x = hx.x
	head_lag_v.x = hx.y
	var tx := _spring(tip.x, tip_v.x, -clampf(speed * 0.05, 0.0, 1.0) * 0.5 + by * 3.0, 45.0, 4.0, delta)
	tip.x = tx.x
	tip_v.x = tx.y - clampf(vy, -20.0, 20.0) * delta * 3.0
	var ty := _spring(tip.y, tip_v.y, -turn_lean * 0.5, 50.0, 5.0, delta)
	tip.y = ty.x
	tip_v.y = ty.y
	# applica, sfumando verso la posa
	var rate := 14.0
	lean = lerpf(lean, turn_lean, 1.0 - exp(-10.0 * delta))
	root.position.y = _p("by", by, rate, delta)
	var sqk := clampf(squash, -0.25, 0.3)
	root.scale = Vector3(1.0 + sqk * 0.6, 1.0 - sqk, 1.0 + sqk * 0.6)
	body.rotation.x = _p("tilt", tilt, rate, delta)
	body.rotation.z = -lean * 0.3 + _p("roll", roll_extra, 4.0, delta)
	body.rotation.y = _p("twist", twist, rate * 1.4, delta)
	root.rotation.x = spin
	leg_l.rotation.x = _p("ll", ll, rate * 1.4, delta)
	leg_r.rotation.x = _p("lr", lr, rate * 1.4, delta)
	arm_l.rotation.x = _p("al", al, rate * (1.6 if run else 1.0), delta)
	arm_r.rotation.x = _p("ar", ar, rate * (1.6 if run else 1.0), delta)
	arm_l.rotation.z = -_p("az", az, rate, delta)
	arm_r.rotation.z = _p("az2", az * 0.7, rate, delta)
	staff.rotation.x = -arm_r.rotation.x - 0.25 if run else _p("staff", -0.35, rate, delta)
	head.rotation.x = -body.rotation.x * 0.55 + head_lag.x
	head.rotation.z = lean * 0.15
	head.rotation.y = -body.rotation.y * 0.8  # lo sguardo resta sulla strada
	hood_tip.rotation.x = tip.x
	hood_tip.rotation.y = tip.y
	hood_tip.rotation.z = sin(t * 5.0) * 0.15 if run else 0.0
	crown.rotation.x = tip.x * 0.08
	crown.rotation.z = tip.y * 0.1
	var sw := _spring(swing.x, swing_v.x, 0.35 + clampf(speed * 0.06, 0.0, 1.1) + lift * 0.4, 70.0, 6.0, delta)
	swing.x = sw.x
	swing_v.x = sw.y + (cos(p * 2.0) * 0.6 if run else 0.0) - clampf(vy, -20.0, 20.0) * delta * 2.0
	var sw2 := _spring(swing.y, swing_v.y, -lean * 0.6, 50.0, 5.0, delta)
	swing.y = sw2.x
	swing_v.y = sw2.y
	satchel.rotation.x = -swing.x * 0.35
	satchel.position.y = 0.2 + (absf(sin(p)) * 0.025 if run else 0.0)
	if tail:
		tail.rotation.y = sin(t * 7.0) * 0.5 if run else sin(t * 2.0) * 0.3
		tail.rotation.x = -0.4 + sin(p * 2.0) * 0.15
	cloak_mat.set_shader_parameter("flutter", _p("fl", flutter, 6.0, delta))
	cloak_mat.set_shader_parameter("lift", _p("lift", lift, 8.0, delta))


func crystal_pos() -> Vector3:
	return crystal.global_position
