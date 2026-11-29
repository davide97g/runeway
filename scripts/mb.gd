class_name MB
extends RefCounted
## Costruttore di mesh: una superficie per materiale, UV in metri (le texture si ripetono ogni `tile` metri).

var surfaces := {}  # Material -> SurfaceTool
var tile := 3.0


func _st(mat: Material) -> SurfaceTool:
	if not surfaces.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[mat] = st
	return surfaces[mat]


func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2, col := Color.WHITE, nn := Vector3.ZERO) -> void:
	# il materiale del mondo non scarta le facce: l'ordine dei vertici conta solo per la normale
	var st := _st(mat)
	var n := nn if nn != Vector3.ZERO else (b - a).cross(d - a).normalized()
	if n == Vector3.ZERO:
		n = Vector3.UP
	for p in [[a, uva], [b, uvb], [c, uvc], [a, uva], [c, uvc], [d, uvd]]:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(p[1])
		st.add_vertex(p[0])


## Parallelepipedo orientato: centro, assi (già scalati a metà lato).
func box(mat: Material, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, col := Color.WHITE, faces := 63) -> void:
	var lx := ax.length() * 2.0 / tile
	var ly := ay.length() * 2.0 / tile
	var lz := az.length() * 2.0 / tile
	var o := Vector2(fposmod(c.x + c.z, tile) / tile, fposmod(c.y, tile) / tile)
	var f := [
		[ay, ax, az, lx, lz, 1],    # sopra
		[-ay, ax, -az, lx, lz, 2],  # sotto
		[az, ax, -ay, lx, ly, 4],   # davanti (+z)
		[-az, -ax, -ay, lx, ly, 8], # dietro
		[ax, -az, -ay, lz, ly, 16], # destra
		[-ax, az, -ay, lz, ly, 32], # sinistra
	]
	for e in f:
		if not (faces & int(e[5])):
			continue
		var n: Vector3 = e[0]
		var u: Vector3 = e[1]
		var v: Vector3 = e[2]
		var cc := c + n
		var uu: float = e[3]
		var vv: float = e[4]
		quad(mat, cc - u - v, cc + u - v, cc + u + v, cc - u + v,
			o + Vector2(0, 0), o + Vector2(uu, 0), o + Vector2(uu, vv), o + Vector2(0, vv), col, n.normalized())


## Box allineato agli assi locali di una base (dir avanti, right, up).
func obox(mat: Material, center: Vector3, fwd: Vector3, right: Vector3, size: Vector3, col := Color.WHITE, faces := 63) -> void:
	box(mat, center, right * size.x * 0.5, Vector3.UP * size.y * 0.5, -fwd * size.z * 0.5, col, faces)


## Cilindro (corde, pali, tronchi): da a a b.
func cyl(mat: Material, a: Vector3, b: Vector3, r: float, sides := 6, col := Color.WHITE) -> void:
	var ax := (b - a)
	var l := ax.length()
	if l < 0.001:
		return
	var dn := ax / l
	var t := dn.cross(Vector3.UP)
	if t.length() < 0.1:
		t = dn.cross(Vector3.RIGHT)
	t = t.normalized()
	var bt := dn.cross(t).normalized()
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var o0 := (t * cos(a0) + bt * sin(a0)) * r
		var o1 := (t * cos(a1) + bt * sin(a1)) * r
		var u0 := float(i) / sides
		var u1 := float(i + 1) / sides
		quad(mat, a + o0, a + o1, b + o1, b + o0, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, l / tile), Vector2(u0, l / tile), col, (o0 + o1).normalized())


## Cono (stalattiti, cristalli, picchi): base centrata in a, punta in b.
func cone(mat: Material, a: Vector3, b: Vector3, r: float, sides := 5, col := Color.WHITE) -> void:
	var ax := b - a
	var dn := ax.normalized()
	var t := dn.cross(Vector3.UP)
	if t.length() < 0.1:
		t = dn.cross(Vector3.RIGHT)
	t = t.normalized()
	var bt := dn.cross(t).normalized()
	var st := _st(mat)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := a + (t * cos(a0) + bt * sin(a0)) * r
		var p1 := a + (t * cos(a1) + bt * sin(a1)) * r
		var n := ((p0 + p1) * 0.5 - a).normalized()
		for p in [[p0, Vector2(0, 1)], [p1, Vector2(0.4, 1)], [b, Vector2(0.2, 0)]]:
			st.set_normal(n)
			st.set_color(col)
			st.set_uv(p[1] * Vector2(r * 2.0, ax.length()) / tile)
			st.add_vertex(p[0])


func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat in surfaces:
		var st: SurfaceTool = surfaces[mat]
		st.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, mat)
	return m


func is_empty() -> bool:
	return surfaces.is_empty()
