class_name Kit
extends RefCounted
## Mattoncini del mondo giocattolo (dal prototipo runeway-toy): cubo arrotondato (una sfera "stirata": angoli tondi
## perfetti, normali lisce), sfere, capsule, coni morbidi, gemme a facce, anelli, tutti con la sfumatura di colore
## nei vertici; materiali di plastica (shaders/toy.gdshader), ombra morbida a terra, molla smorzata.
##
## Per il mondo le parti non diventano un nodo ciascuna: Kit.Merge le unisce in una mesh sola per materiale
## (pochi draw call anche con centinaia di pezzi). Le forme sono "sciolte" in triangoli una volta sola e poi
## trasformate con le operazioni native sugli array (veloce anche in GDScript). Il fogliame ondeggia nello shader:
## nelle mesh unite UV.x è l'ampiezza dell'ondeggiamento e UV.y la fase.

const SHADER := preload("res://shaders/toy.gdshader")
static var _meshes := {}
static var _mats := {}
static var _shapes := {}
static var _cols := {}
static var _prefabs := {}
static var _blob: Texture2D


# ---------------------------------------------------------------------------------------------------------
# Mesh singole (personaggi): come nel prototipo

## Cubo arrotondato di misura size e raggio degli spigoli r. top/bottom: colore in alto e in basso.
static func rbox(size: Vector3, r: float, top := Color.WHITE, bottom := Color(0.86, 0.86, 0.86), segs := 20, rings := 13) -> ArrayMesh:
	var key := "b%s|%.3f|%s|%s|%d" % [size, r, top.to_html(), bottom.to_html(), segs]
	if _meshes.has(key):
		return _meshes[key]
	var m := single(s_box(size, r, segs, rings), top, bottom)
	_meshes[key] = m
	return m


## Sfera (anche schiacciata con scale) con sfumatura.
static func ball(radius: float, top := Color.WHITE, bottom := Color(0.86, 0.86, 0.86), scale := Vector3.ONE, segs := 20, rings := 12) -> ArrayMesh:
	var key := "s%.3f|%s|%s|%s|%d" % [radius, top.to_html(), bottom.to_html(), scale, segs]
	if _meshes.has(key):
		return _meshes[key]
	var mg := Merge.new()
	mg.add(s_ball(segs, rings), Transform3D(Basis.from_scale(scale * radius), Vector3.ZERO), top, bottom, null)
	var m := mg.mesh()
	_meshes[key] = m
	return m


## Capsula verticale (braccia e piedi a salsicciotto): alta h, raggio r, centrata.
static func capsule(r: float, h: float, top := Color.WHITE, bottom := Color(0.86, 0.86, 0.86)) -> ArrayMesh:
	return rbox(Vector3(r * 2.0, maxf(h, r * 2.0), r * 2.0), r, top, bottom, 16, 11)


## Una forma sola come mesh (materiale dal nodo).
static func single(sh: Shape, top: Color, bottom: Color) -> ArrayMesh:
	var mg := Merge.new()
	mg.add(sh, Transform3D.IDENTITY, top, bottom, null)
	return mg.mesh()


# ---------------------------------------------------------------------------------------------------------
# Forme sciolte in triangoli (posizioni, normali, altezza 0..1 per la sfumatura)

class Shape:
	var key := ""
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var t := PackedFloat32Array()


static func _sgn(v: float) -> float:
	return 1.0 if v > 0.0 else -1.0


## Da griglia (segs+1) x (rings+1) a triangoli.
static func _grid(key: String, v: PackedVector3Array, n: PackedVector3Array, t: PackedFloat32Array, segs: int, rings: int) -> Shape:
	var sh := Shape.new()
	sh.key = key
	for j in rings:
		for i in segs:
			var a := j * (segs + 1) + i
			var b := a + 1
			var c := a + segs + 2
			var d := a + segs + 1
			for k in [a, b, c, a, c, d]:
				sh.pos.append(v[k])
				sh.nrm.append(n[k])
				sh.t.append(t[k])
	return sh


## Cubo arrotondato, centrato. segs pari e rings dispari: nessun vertice cade su un asse, così le facce piatte
## nascono dai quad a cavallo degli assi (niente pieghe).
static func s_box(size: Vector3, r: float, segs := 10, rings := 7) -> Shape:
	var key := "b%.2f,%.2f,%.2f|%.3f|%d|%d" % [size.x, size.y, size.z, r, segs, rings]
	if _shapes.has(key):
		return _shapes[key]
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.5)
	var inner := size * 0.5 - Vector3(r, r, r)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	for j in rings + 1:
		var th := PI * j / rings
		for i in segs + 1:
			var ph := TAU * (i + 0.5) / segs
			var nn := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var p := nn * r + Vector3(_sgn(nn.x) * inner.x, _sgn(nn.y) * inner.y, _sgn(nn.z) * inner.z)
			if j == 0 or j == rings:
				p = Vector3(0, p.y, 0)  # i poli al centro della faccia: il ventaglio la copre tutta
			v.append(p)
			n.append(nn)
			t.append(smoothstep(0.0, 1.0, clampf((p.y + size.y * 0.5) / size.y, 0.0, 1.0)))
	var sh := _grid(key, v, n, t, segs, rings)
	_shapes[key] = sh
	return sh


## Sfera di raggio 1 (si scala con la trasformazione).
static func s_ball(segs := 12, rings := 8) -> Shape:
	var key := "s%d|%d" % [segs, rings]
	if _shapes.has(key):
		return _shapes[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	for j in rings + 1:
		var th := PI * j / rings
		for i in segs + 1:
			var ph := TAU * i / segs
			var nn := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			v.append(nn)
			n.append(nn)
			t.append((nn.y + 1.0) * 0.5)
	var sh := _grid(key, v, n, t, segs, rings)
	_shapes[key] = sh
	return sh


## Cono morbido: base di raggio 1 a y=0, punta tonda a y=1 (stalattiti, cappelli, orecchie, pini).
static func s_cone(segs := 10, rings := 6, bulge := 0.85) -> Shape:
	var key := "c%d|%d|%.2f" % [segs, rings, bulge]
	if _shapes.has(key):
		return _shapes[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	# profilo: fondo chiuso (j=0 al centro della base), fianco che si stringe, punta arrotondata (j=rings).
	# Le righe vanno dall'alto in basso, come nella sfera: così i triangoli guardano fuori.
	for j in range(rings, -1, -1):
		var u := float(j) / rings
		var y: float
		var rr: float
		if j == 0:
			y = 0.0
			rr = 0.0
		else:
			var k := (u - 1.0 / rings) / (1.0 - 1.0 / rings)
			y = k
			rr = pow(1.0 - k, bulge) * 1.0
			if j == rings:
				rr = 0.0
		for i in segs + 1:
			var ph := TAU * i / segs
			var dir := Vector3(cos(ph), 0, sin(ph))
			v.append(dir * rr + Vector3(0, y, 0))
			var nn := (dir + Vector3(0, 0.55, 0)).normalized()
			if j == 0:
				nn = Vector3.DOWN
			elif j == rings:
				nn = Vector3.UP
			n.append(nn)
			t.append(y)
	var sh := _grid(key, v, n, t, segs, rings)
	_shapes[key] = sh
	return sh


## Gemma a facce (cristalli): prisma a sides lati con la punta, base a y=0, altezza 1, raggio 1.
static func s_gem(sides := 6, shoulder := 0.68) -> Shape:
	var key := "g%d|%.2f" % [sides, shoulder]
	if _shapes.has(key):
		return _shapes[key]
	var sh := Shape.new()
	sh.key = key
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := p0 * 0.82
		var b1 := p1 * 0.82
		var s0 := p0 + Vector3(0, shoulder, 0)
		var s1 := p1 + Vector3(0, shoulder, 0)
		var tip := Vector3(0, 1, 0)
		# fianco
		var nf := (p0 + p1).normalized()
		for q in [[b0, 0.0], [s1, shoulder], [b1, 0.0], [b0, 0.0], [s0, shoulder], [s1, shoulder]]:
			sh.pos.append(q[0])
			sh.nrm.append(nf)
			sh.t.append(q[1])
		# punta
		var nt := (s1 - s0).cross(tip - s0).normalized()
		if nt.y < 0.0:
			nt = -nt
		for q in [[s0, shoulder], [tip, 1.0], [s1, shoulder]]:
			sh.pos.append(q[0])
			sh.nrm.append(nt)
			sh.t.append(q[1])
	_shapes[key] = sh
	return sh


## Anello (toro) di raggio 1 attorno all'asse Y, spessore ratio.
static func s_torus(ratio := 0.12, segs := 24, rings := 8) -> Shape:
	var key := "t%.3f|%d|%d" % [ratio, segs, rings]
	if _shapes.has(key):
		return _shapes[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	for j in rings + 1:
		var b := -TAU * j / rings  # verso "sud" come nella sfera: triangoli verso fuori
		for i in segs + 1:
			var a := TAU * i / segs
			var c := Vector3(cos(a), 0, sin(a))
			var nn := c * cos(b) + Vector3(0, sin(b), 0)
			v.append(c + nn * ratio)
			n.append(nn)
			t.append((sin(b) + 1.0) * 0.5)
	var sh := _grid(key, v, n, t, segs, rings)
	_shapes[key] = sh
	return sh


static func _colors(sh: Shape, top: Color, bot: Color) -> PackedColorArray:
	var key := "%s|%d|%d" % [sh.key, top.to_rgba32(), bot.to_rgba32()]
	var c = _cols.get(key)
	if c != null:
		return c
	if _cols.size() > 6000:
		_cols.clear()
	var out := PackedColorArray()
	out.resize(sh.t.size())
	for i in sh.t.size():
		out[i] = bot.lerp(top, sh.t[i])
	_cols[key] = out
	return out


## Trasformazione comoda: posizione, rotazione (euleriana), scala locale.
static func xf(p: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(sc), p)


## Trasformazione da a verso b (asse Y lungo il segmento), per corde, tronchi e bastoni.
static func xf_line(a: Vector3, b: Vector3) -> Transform3D:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), (a + b) * 0.5)


# ---------------------------------------------------------------------------------------------------------
# Unione di tante parti in una mesh (una superficie per materiale)

class Part:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()


class Merge:
	var parts := {}    # Material (o null) -> Part
	var order: Array = []

	func add(sh: Shape, x: Transform3D, top: Color, bot: Color, mat: Material, sway := 0.0, ph := 0.0) -> void:
		var p: Part = parts.get(mat)
		if p == null:
			p = Part.new()
			parts[mat] = p
			order.append(mat)
		p.pos.append_array(x * sh.pos)
		p.nrm.append_array(Transform3D(x.basis.inverse().transposed(), Vector3.ZERO) * sh.nrm)
		p.col.append_array(Kit._colors(sh, top, bot))
		var uv := PackedVector2Array()
		uv.resize(sh.pos.size())
		uv.fill(Vector2(sway, ph))
		p.uv.append_array(uv)

	## Cubo arrotondato (centro, misura, raggio) già orientato da x.
	func box(x: Transform3D, size: Vector3, r: float, top: Color, bot: Color, mat: Material, segs := 10, rings := 7, sway := 0.0, ph := 0.0) -> void:
		add(Kit.s_box(size, r, segs, rings), x, top, bot, mat, sway, ph)

	func ball(x: Transform3D, top: Color, bot: Color, mat: Material, segs := 12, rings := 8, sway := 0.0, ph := 0.0) -> void:
		add(Kit.s_ball(segs, rings), x, top, bot, mat, sway, ph)

	## Bastone/corda/tronco da a a b, raggio r.
	func stick(a: Vector3, b: Vector3, r: float, top: Color, bot: Color, mat: Material, segs := 8) -> void:
		var l := a.distance_to(b)
		add(Kit.s_box(Vector3(r * 2.0, maxf(l + r * 2.0, r * 2.0), r * 2.0), r, segs, 5), Kit.xf_line(a, b), top, bot, mat)

	func is_empty() -> bool:
		return parts.is_empty()

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		for mat in order:
			var p: Part = parts[mat]
			if p.pos.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = p.pos
			arr[Mesh.ARRAY_NORMAL] = p.nrm
			arr[Mesh.ARRAY_COLOR] = p.col
			arr[Mesh.ARRAY_TEX_UV] = p.uv
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if mat:
				m.surface_set_material(m.get_surface_count() - 1, mat)
		return m

	func commit(parent: Node3D, shadow := true) -> MeshInstance3D:
		if parts.is_empty():
			return null
		var mi := MeshInstance3D.new()
		mi.mesh = mesh()
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		parent.add_child(mi)
		return mi


## Mesh costruite una volta sola e poi riusate da tutte le istanze (pulcini, alberi, isole, rune...):
## var m := Kit.cached("nome"); se è null si costruisce con un Merge e si conserva con Kit.store("nome", mg).
static func cached(key: String) -> ArrayMesh:
	return _prefabs.get(key)


static func store(key: String, mg: Merge) -> ArrayMesh:
	var m := mg.mesh()
	_prefabs[key] = m
	return m


# ---------------------------------------------------------------------------------------------------------
# Materiali

## Materiale di plastica (condiviso per combinazione di parametri).
static func mat(rough := 0.55, rim := 0.35, emit := Color.BLACK, energy := 0.0, sway := 0.0, sway_base := 0.0, fade := true) -> ShaderMaterial:
	return m({"rough": rough, "rim": rim, "emit": emit, "energy": energy, "sway": sway, "sway_base": sway_base, "fade": fade})


## Materiale con parametri a nome: rough, rim, emit, energy, glow (il colore dei vertici fa luce), sway,
## sway_base, sway_speed, uv_sway (mesh unite), spin + bob (rune), fade (sparisce vicino alla camera), albedo.
static func m(p: Dictionary) -> ShaderMaterial:
	var key := str(p)
	if _mats.has(key):
		return _mats[key]
	var mm := ShaderMaterial.new()
	mm.shader = SHADER
	mm.set_shader_parameter("roughness", p.get("rough", 0.55))
	mm.set_shader_parameter("rim", p.get("rim", 0.2))
	mm.set_shader_parameter("emission", p.get("emit", Color.BLACK))
	mm.set_shader_parameter("emission_energy", p.get("energy", 0.0))
	mm.set_shader_parameter("vertex_glow", p.get("glow", 0.0))
	mm.set_shader_parameter("sway", p.get("sway", 0.0))
	mm.set_shader_parameter("sway_base", p.get("sway_base", 0.0))
	mm.set_shader_parameter("sway_speed", p.get("sway_speed", 1.6))
	mm.set_shader_parameter("uv_sway", p.get("uv_sway", false))
	mm.set_shader_parameter("spin", p.get("spin", 0.0))
	mm.set_shader_parameter("bob", p.get("bob", 0.0))
	mm.set_shader_parameter("albedo", p.get("albedo", Color.WHITE))
	if p.get("fade", true):
		mm.set_shader_parameter("fade_near", 1.8)
		mm.set_shader_parameter("fade_far", 5.0)
	_mats[key] = mm
	return mm


## Materiali del mondo (mesh unite): opaco, plastica, lucido, luminoso, fogliame che ondeggia, bandiere.
static func wm(kind: String) -> ShaderMaterial:
	match kind:
		"deck":
			return m({"rough": 0.72, "rim": 0.10, "fade": false})
		"matte":
			return m({"rough": 0.7, "rim": 0.12, "uv_sway": true})
		"plastic":
			return m({"rough": 0.55, "rim": 0.18, "uv_sway": true})
		"gloss":
			return m({"rough": 0.22, "rim": 0.32, "uv_sway": true})
		"glow":
			return m({"rough": 0.2, "rim": 0.3, "glow": 0.9})
		"soft":
			return m({"rough": 0.95, "rim": 0.22, "glow": 0.18, "uv_sway": true})
		"flag":
			return m({"rough": 0.6, "rim": 0.15, "uv_sway": true, "sway_speed": 5.0})
		"far":
			return m({"rough": 0.75, "rim": 0.12, "uv_sway": true, "fade": false})
	return m({})


# ---------------------------------------------------------------------------------------------------------
# Nodi

## Nodo con mesh e materiale, aggiunto a parent in posizione p.
static func put(parent: Node3D, mesh: Mesh, p: Vector3, mt: Material = null, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mt:
		mi.material_override = mt
	elif mesh.get_surface_count() > 0 and mesh.surface_get_material(0) == null:
		mi.material_override = mat()
	mi.position = p
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Ombra morbida a terra (macchia radiale), per il contatto di personaggi e oggetti.
static func blob(parent: Node3D, size: float, alpha := 0.35) -> MeshInstance3D:
	if not _blob:
		var g := Gradient.new()
		g.set_color(0, Color(0.25, 0.1, 0.2, 1.0))
		g.set_color(1, Color(0.25, 0.1, 0.2, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 64
		gt.height = 64
		_blob = gt
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.orientation = PlaneMesh.FACE_Y
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_texture = _blob
	mt.albedo_color = Color(1, 1, 1, alpha)
	mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Particelle "giocattolo" (palline di plastica): mesh, colore, quantità; il resto lo imposta chi chiama.
static func puffs(mesh: Mesh, mt: Material, amount: int, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.material_override = mt
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	return p


## Curva su-giù per la grandezza delle particelle (nasce piccola, si gonfia, sparisce).
static func pop_curve() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	return curve


## Molla smorzata (secondo ordine) per movimenti morbidi: x insegue target con un po' di rimbalzo.
## A passi piccoli: stabile anche a tempo accelerato (prove senza finestra).
class Spring:
	var x := 0.0
	var v := 0.0
	var k := 120.0
	var d := 12.0

	func _init(stiff := 120.0, damp := 12.0, start := 0.0) -> void:
		k = stiff
		d = damp
		x = start

	func step(target: float, dt: float) -> float:
		var n := maxi(1, ceili(dt / 0.01))
		var h := dt / n
		for i in n:
			v += ((target - x) * k - v * d) * h
			x += v * h
		return x

	func kick(dv: float) -> void:
		v += dv
