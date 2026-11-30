class_name Props
extends RefCounted
## Oggetti giocattolo condivisi (mesh costruite una volta e riusate): runa, i cinque potenziamenti e lo slancio,
## pulcino, ranocchia, uccellino, ali di farfalla, nuvola, isola sospesa, albero a lecca-lecca.
## Le mesh non hanno materiale: lo mette chi le usa (material_override), così la stessa forma va bene nel mondo,
## nelle icone e negli effetti.

const RUNE_T := Color("9fe8ff")
const RUNE_B := Color("3fa8ff")


## Runa: piastrella tonda azzurra con la stellina bianca (come nel concept della valle).
static func rune() -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("rune")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.box(Transform3D.IDENTITY, Vector3(0.44, 0.44, 0.12), 0.13, RUNE_T, RUNE_B, null, 12, 7)
		for k in [-1, 1]:
			mg.ball(Kit.xf(Vector3(0, 0, k * 0.065), Vector3.ZERO, Vector3(0.09, 0.15, 0.035)), Color.WHITE, Color("dff6ff"), null, 10, 6)
			mg.ball(Kit.xf(Vector3(0, 0, k * 0.065), Vector3.ZERO, Vector3(0.15, 0.09, 0.035)), Color.WHITE, Color("dff6ff"), null, 10, 6)
		_pfmg = Kit.store("rune", mg)
	return _pfmg


## Materiale delle rune nel mondo: girano e saltellano nello shader (MultiMesh, niente CPU), fanno un po' di luce.
static func rune_mat() -> ShaderMaterial:
	return Kit.m({"rough": 0.2, "rim": 0.3, "glow": 0.55, "spin": 2.2, "bob": 0.08, "fade": false})


## Potenziamenti (04-oggetti): calamita, scudo nella bolla, ala, moneta x2, mantellino; slancio = doppia freccia.
static func power(id: String) -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("pw_" + id)
	if _pfmg == null:
		var mg := Kit.Merge.new()
		match id:
			"magnete":
				var rt := Color("ff6a6a")
				var rb := Color("d83a4a")
				for k in [-1, 1]:
					mg.box(Kit.xf(Vector3(k * 0.2, 0.08, 0)), Vector3(0.2, 0.36, 0.2), 0.08, rt, rb, null)
					mg.box(Kit.xf(Vector3(k * 0.2, 0.32, 0)), Vector3(0.21, 0.14, 0.21), 0.07, Color("ffffff"), Color("e8e0f0"), null)
				for i in 5:
					var a := PI + PI * (i + 0.5) / 5.0
					mg.box(Kit.xf(Vector3(cos(a) * 0.2, sin(a) * 0.2 - 0.06, 0), Vector3(0, 0, a + PI * 0.5)), Vector3(0.15, 0.2, 0.2), 0.08, rt, rb, null)
			"scudo":
				var st := Color("cfe8ff")
				var sb := Color("7ab0ff")
				mg.box(Kit.xf(Vector3(0, 0.08, 0)), Vector3(0.5, 0.36, 0.12), 0.1, st, sb, null)
				mg.box(Kit.xf(Vector3(0, -0.1, 0), Vector3(0, 0, PI * 0.25)), Vector3(0.34, 0.34, 0.11), 0.08, st, sb, null)
				for k in [-1, 1]:
					mg.box(Kit.xf(Vector3(k * 0.07, 0.12, 0.07)), Vector3(0.08, 0.14, 0.03), 0.03, Color("5fd0ff"), Color("3fa8ff"), null)
				mg.box(Kit.xf(Vector3(0, -0.03, 0.07)), Vector3(0.2, 0.05, 0.03), 0.02, Color("5fd0ff"), Color("3fa8ff"), null)
			"iper":
				# ala gialla, tre piume a ventaglio
				for i in 3:
					var a := 0.5 - i * 0.45
					mg.ball(Kit.xf(Vector3(0.05 - i * 0.04, 0.05 - i * 0.08, 0), Vector3(0, 0, a), Vector3(0.36 - i * 0.05, 0.12, 0.08)), Color("ffe66a"), Color("ffb42a"), null)
				mg.ball(Kit.xf(Vector3(-0.2, -0.02, 0), Vector3.ZERO, Vector3(0.14, 0.14, 0.1)), Color("ffe66a"), Color("ffb42a"), null)
			"doppio":
				# moneta d'oro con due rune incise
				mg.ball(Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.36, 0.36, 0.09)), Color("ffe680"), Color("f0b030"), null, 20, 10)
				mg.add(Kit.s_torus(0.14, 24, 6), Kit.xf(Vector3.ZERO, Vector3(PI * 0.5, 0, 0), Vector3(0.33, 0.33, 0.33)), Color("fff0a0"), Color("e8a020"), null)
				for k in [-1, 1]:
					mg.box(Kit.xf(Vector3(k * 0.09, 0.03, 0.07)), Vector3(0.06, 0.16, 0.03), 0.025, Color("f0b030"), Color("d89020"), null)
					mg.box(Kit.xf(Vector3(k * 0.09, -0.08, 0.07)), Vector3(0.12, 0.04, 0.03), 0.018, Color("f0b030"), Color("d89020"), null)
			"mantello":
				# mantellino verde col fermaglio d'oro
				mg.box(Kit.xf(Vector3(0, -0.05, 0), Vector3(-0.25, 0, 0)), Vector3(0.48, 0.5, 0.08), 0.06, Color("9ef0c8"), Color("3fbf8a"), null)
				for k in [-1, 1]:
					mg.box(Kit.xf(Vector3(k * 0.2, -0.08, 0.06), Vector3(-0.25, k * 0.5, 0)), Vector3(0.14, 0.46, 0.07), 0.05, Color("8ee8bc"), Color("36b07c"), null)
				mg.add(Kit.s_torus(0.3, 16, 6), Kit.xf(Vector3(0, 0.2, 0.04), Vector3(0.3, 0, 0), Vector3(0.16, 0.16, 0.12)), Color("9ef0c8"), Color("3fbf8a"), null)
				mg.ball(Kit.xf(Vector3(0.12, 0.17, -0.07), Vector3.ZERO, Vector3(0.06, 0.06, 0.04)), Color("ffe08a"), Color("e8a83a"), null)
			"slancio":
				for k in 2:
					for s in [-1, 1]:
						mg.box(Kit.xf(Vector3(-0.08 + k * 0.2, s * 0.09, 0), Vector3(0, 0, s * 0.75)), Vector3(0.28, 0.1, 0.12), 0.05, Color("ffb35c"), Color("ff7a3a"), null)
		_pfmg = Kit.store("pw_" + id, mg)
	return _pfmg


static func power_mat() -> ShaderMaterial:
	return Kit.m({"rough": 0.3, "rim": 0.4, "glow": 0.22, "spin": 1.5, "bob": 0.12, "fade": false})


## Pulcino giallo (saltella sui muretti).
static func chick() -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("chick")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.ball(Kit.xf(Vector3(0, 0.16, 0), Vector3.ZERO, Vector3(0.16, 0.152, 0.168)), Color("fff07a"), Color("ffc93a"), null)
		mg.ball(Kit.xf(Vector3(0, 0.18, -0.17), Vector3.ZERO, Vector3(0.04, 0.024, 0.056)), Color("ff9a3a"), Color("e8741a"), null)
		for k in [-1, 1]:
			mg.ball(Kit.xf(Vector3(k * 0.06, 0.22, -0.13), Vector3.ZERO, Vector3.ONE * 0.022), Color("2a1a12"), Color("2a1a12"), null, 6, 4)
			mg.ball(Kit.xf(Vector3(k * 0.15, 0.15, 0.02), Vector3(0, 0, k * 0.5), Vector3(0.03, 0.08, 0.06)), Color("ffe66a"), Color("ffc23a"), null, 8, 5)
		_pfmg = Kit.store("chick", mg)
	return _pfmg


## Ranocchia verde (sulle ninfee e sui bordi).
static func frog() -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("frog")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.ball(Kit.xf(Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(0.2, 0.13, 0.17)), Color("9be65a"), Color("4aa82c"), null)
		mg.ball(Kit.xf(Vector3(0, 0.07, -0.05), Vector3.ZERO, Vector3(0.16, 0.06, 0.13)), Color("fff4c8"), Color("e8e0a0"), null)
		for k in [-1, 1]:
			mg.ball(Kit.xf(Vector3(k * 0.1, 0.24, -0.08), Vector3.ZERO, Vector3.ONE * 0.06), Color("9be65a"), Color("5aba3a"), null, 8, 5)
			mg.ball(Kit.xf(Vector3(k * 0.1, 0.26, -0.13), Vector3.ZERO, Vector3.ONE * 0.03), Color("2a1a12"), Color("2a1a12"), null, 6, 4)
			mg.ball(Kit.xf(Vector3(k * 0.15, 0.04, 0.08), Vector3.ZERO, Vector3(0.07, 0.04, 0.1)), Color("7fd04a"), Color("4aa82c"), null, 8, 5)
		_pfmg = Kit.store("frog", mg)
	return _pfmg


## Corpo di uccellino (le ali sono a parte, sbattono).
static func bird_body() -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("bird")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.ball(Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.16, 0.15, 0.24)), Color("8fd0ff"), Color("4a8ae0"), null)
		mg.ball(Kit.xf(Vector3(0, -0.02, -0.06), Vector3.ZERO, Vector3(0.11, 0.1, 0.14)), Color("fff4e0"), Color("ffe0c0"), null)
		mg.ball(Kit.xf(Vector3(0, 0.02, -0.25), Vector3.ZERO, Vector3(0.04, 0.03, 0.06)), Color("ffb03a"), Color("e8801a"), null, 8, 5)
		for k in [-1, 1]:
			mg.ball(Kit.xf(Vector3(k * 0.08, 0.06, -0.17), Vector3.ZERO, Vector3.ONE * 0.022), Color("2a1a12"), Color("2a1a12"), null, 6, 4)
		mg.box(Kit.xf(Vector3(0, 0.03, 0.24), Vector3(0.3, 0, 0)), Vector3(0.14, 0.04, 0.14), 0.02, Color("6ab0ff"), Color("3a7ad0"), null, 8, 3)
		_pfmg = Kit.store("bird", mg)
	return _pfmg


static func bird_wing() -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("bird_wing")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.ball(Kit.xf(Vector3(0.14, 0, 0), Vector3.ZERO, Vector3(0.16, 0.03, 0.1)), Color("b8e4ff"), Color("5a9aef"), null, 10, 5)
		_pfmg = Kit.store("bird_wing", mg)
	return _pfmg


static func butterfly_wing(c: Color) -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("bw" + c.to_html())
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.ball(Kit.xf(Vector3(0.1, 0, -0.03), Vector3.ZERO, Vector3(0.11, 0.016, 0.09)), c, c.darkened(0.2), null, 10, 5)
		mg.ball(Kit.xf(Vector3(0.08, 0, 0.07), Vector3.ZERO, Vector3(0.07, 0.014, 0.06)), c.lightened(0.2), c.darkened(0.1), null, 8, 4)
		_pfmg = Kit.store("bw" + c.to_html(), mg)
	return _pfmg


static func butterfly_body() -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("bbody")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.box(Kit.xf(Vector3.ZERO, Vector3(PI * 0.5, 0, 0)), Vector3(0.05, 0.18, 0.05), 0.025, Color("5a3a2a"), Color("3a2418"), null, 8, 5)
		_pfmg = Kit.store("bbody", mg)
	return _pfmg


## Nuvola soffice: cinque palle (variante 0..3).
static func cloud(v: int) -> ArrayMesh:
	var _pfmg: ArrayMesh = Kit.cached("cloud%d" % v)
	if _pfmg == null:
		var mg := Kit.Merge.new()
		var r := RandomNumberGenerator.new()
		r.seed = 91 + v
		for k in 5:
			var s := r.randf_range(0.45, 0.8)
			mg.ball(Kit.xf(Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 0.4), r.randf_range(-0.5, 0.5)), Vector3.ZERO, Vector3(s, s * 0.75, s)), Color("ffffff"), Color("f1d6e6"), null, 12, 7)
		_pfmg = Kit.store("cloud%d" % v, mg)
	return _pfmg


static func cloud_mat() -> ShaderMaterial:
	return Kit.m({"rough": 0.95, "rim": 0.22, "emit": Color("fff4f0"), "energy": 0.25, "fade": false})
