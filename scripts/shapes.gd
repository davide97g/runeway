class_name Shapes
extends RefCounted
## Forme morbide per i personaggi: cappuccio che ricade sulle spalle, tubi affusolati e curvi (punta del
## cappuccio, rovi dello spettro). Normali lisce, abbastanza segmenti da restare tondi anche in pixel art.


## Cappuccio: sfera di raggio r, con la parte dietro e ai lati che scende e si allarga verso le spalle
## (drape), e un po' schiacciata dietro (meno "palla"). Centro della testa all'origine.
static func hood(r: float, drape: float, widen: float, segs := 22, rings := 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings + 1:
		var v := float(j) / rings
		var lat := PI * 0.5 - v * PI
		for i in segs + 1:
			var u := float(i) / segs
			var lon := u * TAU + PI  # la cucitura della mesh davanti (coperta dal viso), non dietro
			var d := Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
			var p := d * r
			# dietro (z>0) e in basso: la stoffa ricade verso le spalle e si allarga
			var back := clampf(d.z * 0.8 + 0.45, 0.0, 1.0)
			var low := smoothstep(0.15, -0.95, d.y)
			p.y -= drape * low * back
			p.x *= 1.0 + widen * low * back
			p.z += drape * 0.25 * low * back
			# un po' più piatto dietro in alto (forma di cappuccio, non di palla)
			p.z -= r * 0.08 * clampf(d.z, 0.0, 1.0) * clampf(d.y + 0.2, 0.0, 1.0)
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	for j in rings:
		for i in segs:
			var a := j * (segs + 1) + i
			var b := a + 1
			var c := a + segs + 2
			var e := a + segs + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(a)
			st.add_index(c)
			st.add_index(e)
	st.generate_normals()
	return st.commit()


## Tubo affusolato lungo una curva (punti), raggi dal primo all'ultimo; chiuso in punta.
static func tube(pts: Array, r0: float, r1: float, sides := 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var rows := 0
	for k in n:
		var p: Vector3 = pts[k]
		var t: Vector3 = ((pts[mini(k + 1, n - 1)] as Vector3) - (pts[maxi(k - 1, 0)] as Vector3)).normalized()
		var side := t.cross(Vector3.UP)
		if side.length() < 0.1:
			side = t.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(t).normalized()
		var rr := lerpf(r0, r1, float(k) / (n - 1))
		for i in sides + 1:
			var a := TAU * i / sides
			st.set_uv(Vector2(float(i) / sides, float(k) / (n - 1)))
			st.add_vertex(p + (side * cos(a) + up * sin(a)) * rr)
		rows += 1
	for k in rows - 1:
		for i in sides:
			var a := k * (sides + 1) + i
			var b := a + 1
			var c := a + sides + 2
			var e := a + sides + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(a)
			st.add_index(c)
			st.add_index(e)
	st.generate_normals()
	return st.commit()


## Curva che parte in direzione dir0 e piega verso dir1 (punta del cappuccio, viticci).
static func bend(start: Vector3, dir0: Vector3, dir1: Vector3, length: float, steps := 7) -> Array:
	var pts := []
	var p := start
	pts.append(p)
	for k in steps:
		var f := float(k + 1) / steps
		var d := dir0.lerp(dir1, f * f).normalized()
		p += d * (length / steps)
		pts.append(p)
	return pts
