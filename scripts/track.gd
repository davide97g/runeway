class_name Track
extends Node3D
## Il sentiero: rettilinei tra due curve a 90°, generati davanti al giocatore e buttati dietro.
## Direzioni solo nord / est / ovest (mai indietro): il sentiero non si sovrappone mai a se stesso.
## Coordinate del sentiero: segmento + s (metri dall'inizio) + x (laterale, corsie a -2, 0, 2).
##
## Mondo giocattolo: ogni segmento si costruisce a pezzi, un po' per fotogramma (coda di lavori con un tempo
## massimo), così non ci sono scatti. Le parti ferme di un pezzo diventano una mesh sola (Kit.Merge); le cose vive
## (pulcini, rane, isole che galleggiano, anelli) sono nodi leggeri animati da _life, solo vicino al giocatore.
## La generazione (ostacoli, rune, potenziamenti) usa solo rng: le decorazioni hanno un generatore loro per pezzo.

const W := 6.0           # larghezza del sentiero
const PAD := 3.5         # mezzo lato della piazzola di curva
const LANES := [-2.0, 0.0, 2.0]
const BIOME_LEN := 560.0
const AHEAD := 260.0
const BEHIND := 90.0
const DIRS := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]  # nord, est, ovest

var segs: Array = []      # Dictionary
var rng := RandomNumberGenerator.new()
var biome := 0
var biome_acc := 0.0
var gen_d := 0.0          # distanza totale generata
var heading := 0
var next_power_d := 260.0
var start_biome := 0
var easy_until := 260.0
var pickups_enabled := true
var seed_v := 0


func setup(sd: int, first_biome: int) -> void:
	seed_v = sd
	rng.seed = sd
	biome = first_biome
	start_biome = first_biome
	for c in get_children():
		c.queue_free()
	segs.clear()
	jobs.clear()
	gen_d = 0.0
	biome_acc = 0.0
	heading = 0
	next_power_d = 260.0
	_add_seg(Vector3.ZERO, 0, 90.0, true)
	ensure(0.0)
	# all'inizio il sentiero vicino c'è subito tutto (titolo e partenza), il resto arriva a pezzi
	flush(70)


# ---------------------------------------------------------------------------------------------------------
# Generazione

func ensure(player_d: float) -> int:
	var t1 := Time.get_ticks_usec()
	var removed := 0
	while gen_d < player_d + AHEAD:
		var last: Dictionary = segs[-1]
		var turn: int = last.turn
		var h = _turned(last.h, turn)
		var o: Vector3 = last.o + last.d * last.len
		o.y = last.y1
		_add_seg(o, h, rng.randf_range(55.0, 115.0), false)
		G.ev("nuovo segmento")
	# butta i segmenti finiti da un pezzo (ne tiene almeno 3 dietro per lo spettro)
	while segs.size() > 4 and segs[1].d0 + segs[1].len < player_d - BEHIND:
		var s: Dictionary = segs.pop_front()
		removed += 1
		G.ev("segmento via")
		if is_instance_valid(s.node):
			s.node.queue_free()
	G.note("ensure", Time.get_ticks_usec() - t1)
	return removed


func _turned(h: int, turn: int) -> int:
	# turn: -1 sinistra, +1 destra
	if h == 0:
		return 2 if turn < 0 else 1
	return 0


func _pick_turn(h: int) -> int:
	if h == 1:
		return -1  # da est si torna a nord girando a sinistra
	if h == 2:
		return 1
	return -1 if rng.randf() < 0.5 else 1


func _add_seg(o: Vector3, h: int, length: float, first: bool) -> void:
	var seg := {}
	seg.o = o
	seg.h = h
	seg.d = DIRS[h]
	seg.r = (DIRS[h] as Vector3).cross(Vector3.UP)
	seg.len = snappedf(length, 1.0)
	seg.turn = _pick_turn(h)
	seg.d0 = gen_d
	seg.first = first
	# lato verso cui proseguiva il segmento prima della curva: lì niente quinte grandi vicino all'inizio
	seg.avoid = 0.0 if first else -float(segs[-1].turn)
	# bioma: si cambia alla curva quando il bioma è durato abbastanza
	seg.new_biome = false
	if not first and biome_acc >= BIOME_LEN:
		biome = (biome + 1) % 4
		biome_acc = 0.0
		seg.new_biome = true
	seg.biome = biome
	biome_acc += seg.len
	# profilo in altezza
	seg.kind = "flat"
	seg.y1 = o.y
	seg.stair0 = 0.0
	seg.stair1 = 0.0
	seg.sag = 0.0
	if biome == 1 and not first and seg.len > 70 and rng.randf() < 0.75:
		seg.kind = "stairs"
		var up = 1.0 if o.y < 6.0 else -1.0
		if o.y > -2.0 and rng.randf() < 0.35:
			up = -up
		seg.stair0 = rng.randf_range(18.0, seg.len - 40.0)
		seg.stair1 = seg.stair0 + 12.0
		seg.y1 = o.y + up * 4.0
	elif biome == 3 and not first:
		seg.kind = "sag"
		seg.sag = clampf(seg.len * 0.028, 1.0, 2.8)
	seg.obs = []
	seg.runes = []
	seg.pickups = []
	seg.rings = []
	segs.append(seg)
	_populate(seg)
	gen_d += seg.len
	var node := Node3D.new()
	node.name = "seg%d" % segs.size()
	add_child(node)
	seg.node = node
	seg.vseed = hash([seed_v, segs.size(), seg.d0])
	_build(seg)


## Velocità prevista a una certa distanza (la stessa che usa il gioco).
static func speed_at(d: float) -> float:
	return 10.0 + 11.0 * (1.0 - exp(-d / 2600.0))


func ground_y(seg: Dictionary, s: float) -> float:
	match seg.kind:
		"stairs":
			if s <= seg.stair0:
				return seg.o.y
			if s >= seg.stair1:
				return seg.y1
			return lerpf(seg.o.y, seg.y1, (s - seg.stair0) / (seg.stair1 - seg.stair0))
		"sag":
			var t = clampf((s - PAD) / (seg.len - 2.0 * PAD), 0.0, 1.0)
			return seg.o.y - seg.sag * sin(PI * t)
	return seg.o.y


func pos(seg: Dictionary, s: float, x: float, y := 0.0) -> Vector3:
	var p: Vector3 = seg.o + seg.d * s + seg.r * x
	p.y = ground_y(seg, s) + y
	return p


func seg_at(d: float) -> int:
	for i in range(segs.size() - 1, -1, -1):
		if segs[i].d0 <= d:
			return i
	return 0


func _populate(seg: Dictionary) -> void:
	var b: int = seg.biome
	var s: float = 40.0 if seg.first else PAD + 18.0
	var end: float = seg.len - 18.0
	var d0: float = seg.d0
	var easy := d0 < easy_until
	var types := ["gap", "hurdle", "arch", "block", "block"]
	if b == 3:
		types = ["gap", "gap", "narrow", "arch", "hurdle", "block"]
	elif b == 2:
		types = ["arch", "arch", "gap", "hurdle", "block", "block"]
	elif b == 1:
		types = ["gap", "hurdle", "arch", "block", "block"]
	var last_rune_lane := 1
	while s < end:
		var v := speed_at(d0 + s)
		var space := maxf(16.0, v * (1.6 if easy else 1.15))
		# niente ostacoli sulle scale
		if seg.kind == "stairs" and s > seg.stair0 - 8.0 and s < seg.stair1 + 6.0:
			s = seg.stair1 + 6.0
			continue
		var t: String = types[rng.randi() % types.size()]
		if easy and (t == "narrow" or t == "arch") and rng.randf() < 0.5:
			t = "block"
		var o := {"type": t, "s0": s, "s1": s + 0.6, "lanes": 7, "hit": false, "node": null}
		match t:
			"gap":
				o.s1 = s + rng.randf_range(3.0, 4.6)
			"narrow":
				o.s1 = s + rng.randf_range(7.0, 11.0)
				o.lanes = [1, 2, 4][rng.randi() % 3]
			"arch":
				o.s1 = s + 0.8
			"hurdle":
				o.s1 = s + 0.7
			"block":
				o.s1 = s + 1.2
				var m = [1, 2, 4, 3, 6, 5][rng.randi() % (3 if easy else 6)]
				o.lanes = m
		seg.obs.append(o)
		# rune: archi sopra salti/ostacoli bassi, file nelle corsie libere
		if t == "gap" or t == "hurdle":
			var lane: int = rng.randi() % 3
			var mid: float = (o.s0 + o.s1) * 0.5
			for k in 5:
				var f := (k - 2) / 2.0
				seg.runes.append({"s": mid + f * 3.2, "x": LANES[lane], "y": 1.0 + 1.1 * (1.0 - f * f), "taken": false})
		elif t == "block" or t == "narrow":
			var free := []
			for li in 3:
				var bit := 1 << li
				if (t == "block" and not (o.lanes & bit)) or (t == "narrow" and (o.lanes & bit)):
					free.append(li)
			if not free.is_empty():
				var lane: int = free[rng.randi() % free.size()]
				for k in 6:
					seg.runes.append({"s": o.s0 - 6.0 + k * 2.4, "x": LANES[lane], "y": 0.8, "taken": false})
		# fila di rune tra un ostacolo e l'altro
		var gap_s: float = s + space * 0.5
		if rng.randf() < 0.7 and gap_s + 8 < end:
			var lane2: int = clampi(last_rune_lane + rng.randi_range(-1, 1), 0, 2)
			last_rune_lane = lane2
			for k in 5:
				var rs: float = o.s1 + 4.0 + k * 2.4
				if rs < s + space - 3.0:
					seg.runes.append({"s": rs, "x": LANES[lane2], "y": 0.8, "taken": false})
		# potenziamenti
		if pickups_enabled and d0 + s > next_power_d and t != "gap" and t != "narrow":
			var lane3 := 1
			if t == "block":
				for li in 3:
					if not (o.lanes & (1 << li)):
						lane3 = li
			var ptype: String = G.POWER_ORDER[rng.randi() % G.POWER_ORDER.size()]
			seg.pickups.append({"s": o.s1 + space * 0.45, "x": LANES[lane3], "y": 1.0, "type": ptype, "taken": false, "node": null})
			next_power_d = d0 + s + rng.randf_range(380.0, 560.0)
		s += space * rng.randf_range(1.0, 1.5)
	# anello runico all'inizio di alcuni ponti
	if b == 3 and rng.randf() < 0.7:
		var rs2 := PAD + 10.0
		seg.rings.append(rs2)
		for k in 8:
			var a := TAU * k / 8.0
			seg.runes.append({"s": rs2, "x": cos(a) * 1.6, "y": 1.6 + sin(a) * 1.0, "taken": false})


# ---------------------------------------------------------------------------------------------------------
# Costruzione a pezzi (coda di lavori) e vita

const CHUNK := 12.0
const BUDGET_USEC := 3000

# colori per bioma (03-mondi): valle, montagna, caverna, ponti
const P := [
	{"tile": Color("d29ab4"), "tile_b": Color("8a4f72"), "slab": Color("a87494"), "slab_b": Color("6a4664"),
		"wall": Color("bd8ea6"), "wall_b": Color("74506b"), "moss": Color("a6d23a"), "moss_b": Color("5f9a2c"),
		"bark": Color("c98a4e"), "bark_b": Color("8a5430"), "drip": Color("a6d23a"), "drip_b": Color("6fa82c"),
		"crate": Color("ffb547"), "crate_b": Color("e07a2a"), "rock": Color("a87896"), "rock_b": Color("5e3a5a")},
	{"tile": Color("c8a4d8"), "tile_b": Color("7a5a9e"), "slab": Color("9a7ab4"), "slab_b": Color("553a78"),
		"wall": Color("a07aa8"), "wall_b": Color("4e3460"), "moss": Color("ffffff"), "moss_b": Color("d8e0ff"),
		"bark": Color("c0643a"), "bark_b": Color("7a321c"), "drip": Color("ffffff"), "drip_b": Color("dce6ff"),
		"crate": Color("b46ae8"), "crate_b": Color("6a2ab0"), "rock": Color("9c7094"), "rock_b": Color("4a2c52")},
	{"tile": Color("9c80c4"), "tile_b": Color("5a3e88"), "slab": Color("6c5098"), "slab_b": Color("362660"),
		"wall": Color("5e4a88"), "wall_b": Color("2a1e48"), "moss": Color("ff8ad8"), "moss_b": Color("c04aa0"),
		"bark": Color("b07450"), "bark_b": Color("6a3a28"), "drip": Color("ff8ad8"), "drip_b": Color("c04aa0"),
		"crate": Color("7ab8f4"), "crate_b": Color("3a74c0"), "rock": Color("8670b0"), "rock_b": Color("3e2e64")},
	{"tile": Color("de9058"), "tile_b": Color("9a5028"), "slab": Color("b06a3c"), "slab_b": Color("70381c"),
		"wall": Color("b06a3c"), "wall_b": Color("6a3a1e"), "moss": Color("a6d23a"), "moss_b": Color("5f9a2c"),
		"bark": Color("c88048"), "bark_b": Color("8a4a26"), "drip": Color("ffd84a"), "drip_b": Color("e8a82a"),
		"crate": Color("ff6a5a"), "crate_b": Color("c83a3a"), "rock": Color("c48aa0"), "rock_b": Color("6e4058")},
]
const TREE_PAL := [[Color("ff8a5c"), Color("e8503a")], [Color("ffcf4a"), Color("f39a1e")], [Color("ff9ac8"), Color("e0589a")], [Color("ffb35c"), Color("f07a2a")]]
const CRY_PAL := [[Color("ffc0f0"), Color("e05ad0")], [Color("c0e8ff"), Color("4aa0ff")], [Color("e0c8ff"), Color("9a5aff")], [Color("fff0a0"), Color("ffb030")], [Color("b8fff0"), Color("30d0c0")]]
const FLAG_PAL := [Color("a040e8"), Color("ff4a8a"), Color("ff8a2a"), Color("20c0b0"), Color("ffcc2a")]

var jobs: Array = []        # Callable
var player_d := 0.0         # lo aggiorna il gioco: la vita si anima solo vicino a lui
var life := 1.0             # densità della vita (1 alta, 0.5 bassa qualità)
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	_run_jobs(BUDGET_USEC if jobs.size() < 30 else BUDGET_USEC * 2)
	var t1 := Time.get_ticks_usec()
	_life()
	G.note("vita", Time.get_ticks_usec() - t1)


func _run_jobs(budget: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not jobs.is_empty() and Time.get_ticks_usec() - t0 < budget:
		var j: Callable = jobs.pop_front()
		var t1 := Time.get_ticks_usec()
		j.call()
		G.note("lavoro " + j.get_method(), Time.get_ticks_usec() - t1)


## Esegue subito i lavori in coda (al massimo n; -1 tutti).
func flush(n := -1) -> void:
	while not jobs.is_empty() and n != 0:
		var j: Callable = jobs.pop_front()
		j.call()
		n -= 1


func _build(seg: Dictionary) -> void:
	seg.wob = []
	for r in seg.runes:
		r.p = pos(seg, r.s, r.x, r.y)
	jobs.append(_job_core.bind(seg))
	var s0: float = -40.0 if seg.first else PAD
	var s := s0
	var k := 0
	while s < seg.len - PAD - 0.01:
		var e := minf(s + CHUNK, seg.len - PAD)
		jobs.append(_job_chunk.bind(seg, s, e, k))
		s = e
		k += 1
	jobs.append(_job_far.bind(seg))


func _vr(seg: Dictionary, k: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seg.vseed, k])
	return r


## Base del segmento: X a destra, Y su, Z indietro (avanti = -Z come per i personaggi).
func _B(seg: Dictionary) -> Basis:
	return Basis(seg.r, Vector3.UP, -seg.d)


func _T(seg: Dictionary, s: float, x: float, y: float, rot := Vector3.ZERO, sc := Vector3.ONE) -> Transform3D:
	return Transform3D(_B(seg) * Basis.from_euler(rot) * Basis.from_scale(sc), pos(seg, s, x, y))


func _tint(c: Color, k: int) -> Color:
	match k % 4:
		0:
			return c
		1:
			return c.lightened(0.05)
		2:
			return c.darkened(0.05)
	return c.lightened(0.09)


func _hf(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


func _wob(seg: Dictionary, n: Node3D, kind: String, amp: float, freq: float, ph := -1.0) -> void:
	if ph < 0.0:
		ph = randf() * TAU
	seg.wob.append({"n": n, "k": kind, "a": amp, "f": freq, "ph": ph, "base": n.position, "rot": n.rotation, "sc": n.scale})


func _node(seg: Dictionary, mesh: Mesh, x: Transform3D, mt: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mt
	mi.transform = x
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seg.node.add_child(mi)
	return mi


## Vita: isole che galleggiano, pulcini e rane che saltano, nuvole che vanno, anelli che girano.
func _life() -> void:
	for seg in segs:
		if seg.d0 > player_d + 150.0 or seg.d0 + seg.len < player_d - 30.0:
			continue
		for w in seg.wob:
			if not is_instance_valid(w.n):
				continue
			var n: Node3D = w.n
			var ph: float = t * w.f + w.ph
			match w.k:
				"bob":
					n.position = w.base + Vector3(0, sin(ph) * w.a, 0)
					n.rotation.y = w.rot.y + sin(ph * 0.3) * 0.1
				"hop":
					var hop: float = absf(sin(ph)) * w.a
					n.position = w.base + Vector3(0, hop, 0)
					var k2 := 0.12 if hop < 0.02 else -0.05
					n.scale = w.sc * Vector3(1.0 + k2, 1.0 - k2, 1.0 + k2)
					n.rotation.y = w.rot.y + floor(ph / PI) * 0.9
				"spin":
					n.rotation.y = w.rot.y + ph
				"drift":
					n.position = w.base + Vector3(sin(ph) * w.a, sin(ph * 1.7) * w.a * 0.1, cos(ph * 0.8) * w.a * 0.5)
				"squash":
					var k3: float = sin(ph) * w.a
					n.scale = w.sc * Vector3(1.0 - k3, 1.0 + k3 * 2.0, 1.0 - k3)


# ---------------------------------------------------------------------------------------------------------
# Lavori

func _alive(seg: Dictionary) -> bool:
	return is_instance_valid(seg.node) and seg.node.is_inside_tree()


## Ostacoli, piazzola, portale, anelli, rune e potenziamenti: quello che serve al gioco.
func _job_core(seg: Dictionary) -> void:
	if not _alive(seg):
		return
	var mg := Kit.Merge.new()
	_build_pad(seg, mg)
	if seg.new_biome or seg.first:
		_build_gate(seg, mg)
	_build_obstacles(seg, mg)
	mg.commit(seg.node)
	_build_rings(seg)
	_build_runes(seg)
	_build_pickups(seg)


## Un pezzo di 12 m: piano del sentiero, bordi, vita vicina.
func _job_chunk(seg: Dictionary, s0: float, s1: float, k: int) -> void:
	if not _alive(seg):
		return
	var vr := _vr(seg, k)
	var mg := Kit.Merge.new()
	for sp in _spans(seg, s0, s1):
		if seg.biome == 3:
			_planks(seg, mg, sp[0], sp[1], sp[2])
		else:
			_tiles(seg, mg, sp[0], sp[1], sp[2])
	match seg.biome:
		0:
			_dress_valley(seg, mg, s0, s1, vr)
		1:
			_dress_mountain(seg, mg, s0, s1, vr)
		2:
			_dress_cave(seg, mg, s0, s1, vr)
		3:
			_dress_bridge(seg, mg, s0, s1, vr)
	mg.commit(seg.node)


## Paesaggio lontano del segmento (isole, rovine, cascate, montagne, arcate).
func _job_far(seg: Dictionary) -> void:
	if not _alive(seg):
		return
	var vr := _vr(seg, 999)
	var mg := Kit.Merge.new()
	var mf := Kit.Merge.new()
	match seg.biome:
		0:
			_far_valley(seg, mg, mf, vr)
		1:
			_far_mountain(seg, mg, mf, vr)
		2:
			_far_cave(seg, mg, mf, vr)
		3:
			_far_bridge(seg, mg, mf, vr)
	mg.commit(seg.node)
	mf.commit(seg.node, false)


# ---------------------------------------------------------------------------------------------------------
# Piano del sentiero

## Intervalli pieni tra a e b (senza buchi); i "narrow" lasciano solo le corsie in lanes.
func _spans(seg: Dictionary, a: float, b: float) -> Array:
	var cuts := []
	for o in seg.obs:
		if o.type == "gap" or o.type == "narrow":
			cuts.append(o)
	cuts.sort_custom(func(x, y): return x.s0 < y.s0)
	var spans := []
	var cur := a
	for o in cuts:
		if o.s1 <= cur:
			continue
		if o.s0 >= b:
			break
		if o.s0 > cur:
			spans.append([cur, o.s0, 7])
		if o.type == "narrow":
			spans.append([maxf(o.s0, cur), minf(o.s1, b), o.lanes])
		cur = o.s1
	if cur < b:
		spans.append([cur, b, 7])
	return spans


## Righe di lastre (lunghe tl, allineate su tutto il segmento; sulle scale un gradino a riga).
func _rows(seg: Dictionary, a: float, b: float, tl: float) -> Array:
	var out := []
	var s := a
	while s < b - 0.05:
		var e: float
		if seg.kind == "stairs" and s >= seg.stair0 - 0.001 and s < seg.stair1 - 0.001:
			e = seg.stair0 + floorf(s - seg.stair0 + 1.0001)
		else:
			e = (floorf(s / tl + 0.0001) + 1.0) * tl
			if seg.kind == "stairs" and s < seg.stair0 - 0.001 and e > seg.stair0:
				e = seg.stair0
		e = minf(e, b)
		out.append([s, e])
		s = e
	return out


## Lastre di pietra sfalsate su un lastrone (valle, montagna, caverna).
func _tiles(seg: Dictionary, mg: Kit.Merge, a: float, b: float, lanes: int) -> void:
	var p: Dictionary = P[seg.biome]
	var dm := Kit.wm("deck")
	var thick: float = [1.6, 2.2, 1.2][seg.biome]
	var flat: bool = seg.kind == "flat"
	var tl := 1.5
	for rw in _rows(seg, a, b, tl):
		var rs: float = rw[0]
		var re: float = rw[1]
		var ln := re - rs
		if ln < 0.2:
			continue
		var mid := (rs + re) * 0.5
		var ri := int(floorf(rs / tl + 0.01))
		var tiles: Array
		if lanes == 7:
			tiles = [[-2.0, 1.92], [0.0, 1.92], [2.0, 1.92]] if ri % 2 == 0 else [[-2.52, 0.94], [-1.0, 1.92], [1.0, 1.92], [2.52, 0.94]]
		else:
			tiles = []
			for li in 3:
				if lanes & (1 << li):
					tiles.append([LANES[li], 1.92])
		for i in tiles.size():
			var tx: float = tiles[i][0]
			var tw: float = tiles[i][1]
			var j := _hf(ri + seg.d0, i)
			var top := _tint(p.tile, int(j * 4.0))
			mg.box(_T(seg, mid, tx, -0.2 + (j - 0.5) * 0.03, Vector3(0, (j - 0.5) * 0.02, 0)), Vector3(tw, 0.4, ln - 0.08), 0.12, top, p.tile_b, dm, 8, 5)
		if not flat:
			_slab(seg, mg, mid, ln + 0.02, lanes, thick, p)
	if flat:
		_slab(seg, mg, (a + b) * 0.5, b - a, lanes, thick, p)


func _slab(seg: Dictionary, mg: Kit.Merge, mid: float, ln: float, lanes: int, thick: float, p: Dictionary) -> void:
	var dm := Kit.wm("deck")
	if lanes == 7:
		mg.box(_T(seg, mid, 0.0, -0.36 - thick * 0.5), Vector3(W + 0.3, thick, ln), 0.3, p.slab, p.slab_b, dm, 10, 5)
	else:
		for li in 3:
			if lanes & (1 << li):
				mg.box(_T(seg, mid, LANES[li], -0.36 - thick * 0.5), Vector3(2.0, thick, ln), 0.25, p.slab, p.slab_b, dm, 10, 5)


## Assi di legno di traverso con i chiodini, travi sotto (ponti); seguono l'avvallamento del ponte.
func _planks(seg: Dictionary, mg: Kit.Merge, a: float, b: float, lanes: int) -> void:
	var p: Dictionary = P[3]
	var dm := Kit.wm("deck")
	var pm := Kit.wm("plastic")
	var tl := 0.95
	for rw in _rows(seg, a, b, tl):
		var rs: float = rw[0]
		var re: float = rw[1]
		var ln := re - rs
		if ln < 0.3:
			continue
		var mid := (rs + re) * 0.5
		var slope := atan((ground_y(seg, re) - ground_y(seg, rs)) / ln)
		var ri := int(floorf(rs / tl + 0.01))
		var j := _hf(ri + seg.d0, 3.0)
		var top := _tint(p.tile, int(j * 4.0))
		var bot := _tint(p.tile_b, int(j * 4.0))
		var xs := [[0.0, W + 0.2]] if lanes == 7 else []
		if lanes != 7:
			for li in 3:
				if lanes & (1 << li):
					xs.append([LANES[li], 1.9])
		for xw in xs:
			mg.box(_T(seg, mid, xw[0], -0.12, Vector3(slope, (j - 0.5) * 0.03, 0)), Vector3(xw[1], 0.24, ln - 0.1), 0.08, top, bot, dm, 8, 5)
			for k in [-1, 1]:
				mg.ball(_T(seg, mid, xw[0] + k * (xw[1] * 0.5 - 0.25), 0.0, Vector3.ZERO, Vector3(0.05, 0.03, 0.05)), Color("ffd36a"), Color("d89a2a"), pm, 6, 3)
		if ri % 4 == 0:
			mg.stick(pos(seg, mid, -W * 0.5 - 0.1, -0.38), pos(seg, mid, W * 0.5 + 0.1, -0.38), 0.13, p.wall, p.wall_b, dm, 6)
	# travi lunghe sotto le assi
	if lanes == 7:
		for k in [-1, 1]:
			var s := a
			while s < b - 0.1:
				var e := minf(s + 3.0, b)
				mg.stick(pos(seg, s, k * 2.3, -0.42), pos(seg, e, k * 2.3, -0.42), 0.12, p.wall_b.lightened(0.1), p.wall_b, dm, 6)
				s = e


# ---------------------------------------------------------------------------------------------------------
# Piazzola della curva, portale del bioma

func _build_pad(seg: Dictionary, mg: Kit.Merge) -> void:
	var b: int = seg.biome
	var p: Dictionary = P[b]
	var c: Vector3 = seg.o + seg.d * seg.len
	c.y = seg.y1
	var B := _B(seg)
	var dm := Kit.wm("deck")
	var mm := Kit.wm("matte")
	var out: Vector3 = seg.r * -seg.turn
	if b == 3:
		# isoletta sospesa: prato, zolla di roccia sotto, assi sopra
		mg.box(Transform3D(B, c + Vector3(0, -0.55, 0)), Vector3(PAD * 2 + 0.6, 1.1, PAD * 2 + 0.6), 0.45, p.moss, p.moss_b, dm, 12, 7)
		mg.ball(Transform3D(B * Basis.from_scale(Vector3(PAD * 1.2, 5.5, PAD * 1.15)), c + Vector3(0, -5.9, 0)), p.rock, p.rock_b, mm, 14, 8)
		for i in 8:
			var a := TAU * i / 8.0 + 0.3
			mg.ball(Transform3D(B * Basis.from_scale(Vector3(0.5, 0.28, 0.5)), c + Vector3(cos(a) * (PAD + 0.1), -0.05, sin(a) * (PAD + 0.1))), p.moss, p.moss_b, mm, 10, 5)
		for i in 6:
			var xx := -PAD + 0.6 + i * (PAD * 2 - 1.2) / 5.0
			var cc: Vector3 = c + seg.r * xx
			mg.box(Transform3D(B * Basis.from_euler(Vector3(0, 1.5708, 0)), cc + Vector3(0, 0.04, 0)), Vector3(PAD * 2 - 0.4, 0.14, 1.0), 0.06, _tint(p.tile, i), p.tile_b, dm, 8, 3)
		var back: Vector3 = c + seg.d * (PAD - 0.4)
		for k in [-1, 1]:
			var pp: Vector3 = back + seg.r * (k * (PAD - 0.4))
			mg.box(Transform3D(B, pp + Vector3(0, 0.7, 0)), Vector3(0.3, 1.5, 0.3), 0.12, p.wall, p.wall_b, mm, 8, 5)
		_rope(mg, back + seg.r * -(PAD - 0.4) + Vector3(0, 1.2, 0), back + seg.r * (PAD - 0.4) + Vector3(0, 1.2, 0), 0.25)
		return
	var th: float = [2.0, 2.4, 1.6][b]
	mg.box(Transform3D(B, c + Vector3(0, -0.36 - th * 0.5, 0)), Vector3(PAD * 2 + 0.3, th, PAD * 2 + 0.3), 0.35, p.slab, p.slab_b, dm, 10, 5)
	for i in 4:
		for j in 4:
			var tc: Vector3 = c + seg.r * (-PAD + 0.875 + i * 1.75) + seg.d * (-PAD + 0.875 + j * 1.75)
			mg.box(Transform3D(B, tc + Vector3(0, -0.2, 0)), Vector3(1.68, 0.4, 1.68), 0.12, _tint(p.tile, i * 3 + j), p.tile_b, dm, 8, 5)
	# pilastri agli angoli esterni e muretto davanti alla corsa (dà l'idea del muro di curva)
	for k in [-1, 1]:
		var pp: Vector3 = c + seg.d * (PAD - 0.4) + out * (k * (PAD - 0.4))
		mg.box(Transform3D(B, pp + Vector3(0, 0.55, 0)), Vector3(0.9, 1.3, 0.9), 0.22, p.wall, p.wall_b, mm, 10, 5)
		mg.ball(Transform3D(B * Basis.from_scale(Vector3(0.5, 0.18, 0.5)), pp + Vector3(0, 1.22, 0)), p.moss, p.moss_b, mm, 10, 5)
	var back2: Vector3 = c + seg.d * (PAD - 0.4)
	var n := 3
	for i in n:
		var xx := -PAD + 0.8 + (i + 0.5) * (PAD * 2 - 1.6) / n
		mg.box(Transform3D(B, back2 + seg.r * xx + Vector3(0, 0.32, 0)), Vector3((PAD * 2 - 1.6) / n - 0.08, 0.7 - i % 2 * 0.1, 0.62), 0.18, _tint(p.wall, i), p.wall_b, mm, 10, 5)


func _build_gate(seg: Dictionary, mg: Kit.Merge) -> void:
	var b: int = seg.biome
	var p: Dictionary = P[b]
	var s: float = PAD + 2.0 if not seg.first else 20.0
	var mm := Kit.wm("matte")
	var hgt := 6.5 if b != 2 else 7.5
	for k in [-1, 1]:
		var y := -1.0
		var i := 0
		while y < hgt - 0.5:
			var bh := 1.2 + _hf(i, k) * 0.3
			mg.box(_T(seg, s, k * 3.95 + (_hf(i, k + 3) - 0.5) * 0.1, y + bh * 0.5, Vector3(0, (_hf(i, k) - 0.5) * 0.1, 0)), Vector3(1.4, bh - 0.06, 1.5), 0.25, _tint(p.wall, i), p.wall_b, mm, 10, 5)
			y += bh
			i += 1
	mg.box(_T(seg, s, 0.0, hgt + 0.2), Vector3(9.4, 1.3, 1.8), 0.4, p.wall.lightened(0.05), p.wall_b, mm, 12, 7)
	mg.ball(_T(seg, s, -1.5, hgt + 0.85, Vector3.ZERO, Vector3(2.4, 0.5, 1.1)), p.moss, p.moss_b, mm, 12, 6)
	mg.ball(_T(seg, s, 2.4, hgt + 0.8, Vector3.ZERO, Vector3(1.4, 0.4, 1.0)), p.moss, p.moss_b, mm, 12, 6)
	# sopra il portale: la runa del bioma che brilla
	mg.box(_T(seg, s, 0.0, hgt + 0.2, Vector3(0, 0, PI * 0.25)), Vector3(0.8, 0.8, 1.86), 0.2, Color("ffe08a"), Color("f0a83a"), Kit.wm("glow"), 10, 5)
	if b == 2:
		# la bocca della caverna: roccia sopra e ai lati
		var cave := Kit.wm("far")
		mg.box(_T(seg, s + 3.0, 0.0, hgt + 4.5), Vector3(40, 7, 8), 2.5, p.wall, p.wall_b, cave, 12, 7)
		for k in [-1, 1]:
			mg.box(_T(seg, s + 3.0, k * 13.0, 3.0), Vector3(18, 18, 8), 2.5, p.wall, p.wall_b, cave, 12, 7)


# ---------------------------------------------------------------------------------------------------------
# Ostacoli (stessa geometria di gioco di prima, modelli giocattolo)

## Tronco tondo con le facce ad anelli, muschio (neve, gelatina rosa, miele) che cola, due piedini.
func _log(seg: Dictionary, mg: Kit.Merge, s: float, p: Dictionary) -> void:
	var mm := Kit.wm("plastic")
	mg.box(_T(seg, s, 0.0, 0.38), Vector3(6.6, 0.76, 0.76), 0.38, p.bark, p.bark_b, mm, 16, 9)
	for k in [-1, 1]:
		mg.ball(_T(seg, s, k * 3.28, 0.38, Vector3.ZERO, Vector3(0.08, 0.34, 0.34)), Color("f6d08a"), Color("e0a85a"), mm, 14, 7)
		mg.add(Kit.s_torus(0.12, 18, 5), _T(seg, s, k * 3.34, 0.38, Vector3(0, 0, PI * 0.5), Vector3(0.2, 0.2, 0.2)), Color("c8884a"), Color("a86a3a"), mm)
		mg.ball(_T(seg, s, k * 2.3, 0.08, Vector3.ZERO, Vector3(0.28, 0.16, 0.3)), p.bark_b, p.bark_b.darkened(0.2), mm, 10, 5)
	for i in 4:
		var x := -2.3 + i * 1.5 + (_hf(s, i) - 0.5) * 0.6
		mg.ball(_T(seg, s, x, 0.72, Vector3.ZERO, Vector3(0.55, 0.14, 0.4)), p.drip, p.drip_b, mm, 12, 6)
		mg.ball(_T(seg, s, x + 0.15, 0.55, Vector3.ZERO, Vector3(0.12, 0.2, 0.12)), p.drip, p.drip_b, mm, 8, 5)


## Cassa arrotondata con le assi a croce e i borchie agli angoli (04-oggetti).
func _crate(seg: Dictionary, mg: Kit.Merge, s: float, x: float, size: float, ct: Color, cb: Color, yaw := 0.0, y0 := 0.0) -> void:
	var mm := Kit.wm("plastic")
	var B := _B(seg) * Basis(Vector3.UP, yaw)
	var c := pos(seg, s, x, y0 + size * 0.5)
	mg.box(Transform3D(B, c), Vector3.ONE * size, size * 0.16, ct, cb, mm, 12, 7)
	for f in [-1, 1]:
		for k in [-1, 1]:
			mg.box(Transform3D(B * Basis(Vector3.BACK, k * 0.78), c + B.z * f * size * 0.5), Vector3(size * 0.95, size * 0.13, 0.08), 0.04, cb.lightened(0.08), cb.darkened(0.1), mm, 8, 3)
	for k in 4:
		var cx := (k % 2 - 0.5) * size * 0.84
		var cy := (int(k / 2) - 0.5) * size * 0.84
		for f in [-1, 1]:
			mg.ball(Transform3D(B * Basis.from_scale(Vector3.ONE * size * 0.065), c + B.x * cx + B.y * cy + B.z * f * size * 0.5), Color("ffe08a"), Color("e0a83a"), mm, 8, 4)


## Masso: due-tre blocchi tondi accostati (04-oggetti).
func _boulder(seg: Dictionary, mg: Kit.Merge, s: float, x: float, p: Dictionary, snow: bool) -> void:
	var mm := Kit.wm("matte")
	var j := _hf(s, x)
	mg.box(_T(seg, s, x - 0.15, 0.55, Vector3(0.1, 0.5 + j, 0.08)), Vector3(1.3, 1.1, 1.15), 0.42, p.rock, p.rock_b, mm, 10, 7)
	mg.box(_T(seg, s, x + 0.35, 0.4, Vector3(-0.1, j * 2.0, -0.12)), Vector3(0.9, 0.8, 0.95), 0.32, _tint(p.rock, 1), p.rock_b, mm, 10, 7)
	if snow:
		mg.ball(_T(seg, s, x - 0.15, 1.08, Vector3.ZERO, Vector3(0.62, 0.16, 0.56)), Color("ffffff"), Color("dfe8ff"), mm, 10, 5)
	else:
		mg.ball(_T(seg, s, x - 0.3, 1.06, Vector3.ZERO, Vector3(0.45, 0.12, 0.4)), p.moss, p.moss_b, mm, 10, 5)


## Ciuffo di cristalli lucidi che brillano (caverna), anche come decorazione.
func _crystals(mg: Kit.Merge, x: Transform3D, ci: int, n: int, size: float, vr: RandomNumberGenerator) -> void:
	var gm := Kit.wm("glow")
	for k in n:
		var c: Array = CRY_PAL[(ci + (1 if k % 3 == 2 else 0)) % CRY_PAL.size()]
		var a := TAU * k / n + vr.randf() * 0.5
		var r := 0.0 if k == 0 else 0.3 * size
		var h := size * (1.6 if k == 0 else vr.randf_range(0.7, 1.2))
		var w := size * (0.32 if k == 0 else vr.randf_range(0.18, 0.26))
		var tilt := Vector3(sin(a) * 0.35, vr.randf() * TAU, -cos(a) * 0.35) if k > 0 else Vector3(0, vr.randf(), 0)
		mg.add(Kit.s_gem(6), x * Kit.xf(Vector3(cos(a) * r, 0, sin(a) * r), tilt, Vector3(w, h, w)), c[0], c[1], gm)


func _build_obstacles(seg: Dictionary, mg: Kit.Merge) -> void:
	var b: int = seg.biome
	var p: Dictionary = P[b]
	var mm := Kit.wm("matte")
	var pm := Kit.wm("plastic")
	var vr := _vr(seg, 500)
	for o in seg.obs:
		var sm: float = (o.s0 + o.s1) * 0.5
		match o.type:
			"hurdle":
				_log(seg, mg, sm, p)
			"arch":
				match b:
					0:
						# pilastri di pietra, trave col muschio e la tenda di viti che ondeggia
						for k in [-1, 1]:
							for i in 3:
								mg.box(_T(seg, sm, k * 3.4, 0.5 + i * 0.95), Vector3(0.9 - i * 0.06, 0.9, 0.9 - i * 0.06), 0.22, _tint(p.wall, i + k), p.wall_b, mm, 10, 5)
						mg.box(_T(seg, sm, 0.0, 2.75), Vector3(7.6, 0.8, 0.95), 0.35, p.wall, p.wall_b, mm, 12, 7)
						mg.ball(_T(seg, sm, -1.2, 3.12, Vector3.ZERO, Vector3(2.6, 0.32, 0.6)), p.moss, p.moss_b, mm, 12, 6)
						_vine_curtain(seg, mg, sm, 2.4, 1.25, 13, Color("ff8fc0"), vr)
					1:
						# corda tesa con gli stendardi (scivoli sotto)
						for k in [-1, 1]:
							mg.box(_T(seg, sm, k * 3.4, 1.35), Vector3(0.26, 2.9, 0.26), 0.12, p.bark, p.bark_b, pm, 8, 5)
							mg.ball(_T(seg, sm, k * 3.4, 2.85, Vector3.ZERO, Vector3.ONE * 0.2), Color("ffd84a"), Color("e8a82a"), pm, 8, 5)
						_rope(mg, pos(seg, sm, -3.4, 2.45), pos(seg, sm, 3.4, 2.45), 0.3)
						for k in 7:
							var fx := -2.85 + k * 0.95
							var c: Color = FLAG_PAL[k % FLAG_PAL.size()]
							_pennant(seg, mg, sm, fx, 2.28 + absf(fx) * 0.04, 0.85, c, vr.randf() * TAU)
					2:
						# fila di stalattiti che scendono fino a 1,25 m
						mg.box(_T(seg, sm, 0.0, 5.6), Vector3(8.4, 1.4, 1.8), 0.6, p.wall, p.wall_b, mm, 12, 7)
						for k in 9:
							var fx2 := -3.2 + k * 0.8
							var low := 1.25 + (k % 3) * 0.12
							var top := 5.2
							mg.add(Kit.s_cone(10, 5, 0.9), _T(seg, sm, fx2, top, Vector3(PI, 0, 0), Vector3(0.42, top - low, 0.42)), Color("c8a8f0"), Color("6a5aa8"), mm)
							mg.ball(_T(seg, sm, fx2, low + 0.12, Vector3.ZERO, Vector3.ONE * 0.09), Color("c8ffff"), Color("7ae0ff"), Kit.wm("glow"), 8, 4)
					3:
						# arco di rovi: pali, trave tonda, viti con le foglie arancio
						for k in [-1, 1]:
							mg.box(_T(seg, sm, k * 3.35, 1.3), Vector3(0.34, 2.9, 0.34), 0.14, p.wall, p.wall_b, pm, 8, 5)
						mg.box(_T(seg, sm, 0.0, 2.35), Vector3(7.4, 0.5, 0.5), 0.25, p.bark, p.bark_b, pm, 12, 7)
						_vine_curtain(seg, mg, sm, 2.15, 1.25, 13, Color("ffa04a"), vr)
			"block":
				for li in 3:
					if not (o.lanes & (1 << li)):
						continue
					var x: float = LANES[li]
					var j := _hf(sm + li, seg.d0)
					match b:
						0:
							if j < 0.6:
								_crate(seg, mg, sm, x, 1.3, p.crate, p.crate_b, (j - 0.3) * 0.3)
							else:
								_boulder(seg, mg, sm, x, p, false)
						1:
							if j < 0.5:
								_crate(seg, mg, sm, x, 1.3, p.crate, p.crate_b, (j - 0.25) * 0.4)
							else:
								_boulder(seg, mg, sm, x, p, true)
						2:
							if j < 0.7:
								_crystals(mg, _T(seg, sm, x, 0.0), int(j * 10.0) % CRY_PAL.size(), 5, 0.95, vr)
								mg.ball(_T(seg, sm, x, 0.02, Vector3.ZERO, Vector3(0.8, 0.15, 0.8)), p.rock, p.rock_b, mm, 10, 5)
							else:
								_crate(seg, mg, sm, x, 1.3, p.crate, p.crate_b, 0.1)
						3:
							_crate(seg, mg, sm, x, 1.15, p.crate, p.crate_b, (j - 0.5) * 0.3)
							if j < 0.5:
								_crate(seg, mg, sm, x, 0.66, Color("ffb547"), Color("e07a2a"), -0.4, 1.15)
			"gap":
				# bordi rotti del buco: lastre storte e sassolini che cadono nel vuoto
				if b != 3:
					for k in 3:
						var x2 := -2.0 + k * 2.0
						mg.box(_T(seg, o.s0 + 0.25, x2 + (_hf(o.s0, k) - 0.5), -0.28, Vector3(0.25, 0.2, 0.15 * (k - 1))), Vector3(0.9, 0.3, 0.6), 0.1, _tint(p.tile, k), p.tile_b, mm, 8, 3)
				else:
					# assi spezzate che penzolano dalla corda
					for k in [-1, 1]:
						mg.box(_T(seg, o.s0 + 0.4, k * 2.2, -0.6, Vector3(0.9, 0, k * 0.3)), Vector3(1.4, 0.2, 0.8), 0.06, p.tile, p.tile_b, mm, 8, 3)
	# muschio, neve e fiori sui bordi dei buchi si vedono meglio se la gente ci passa vicino: niente altro qui


## Tenda di viti che pende da una trave: palline in fila che ondeggiano sempre di più verso il basso, fiori.
func _vine_curtain(seg: Dictionary, mg: Kit.Merge, s: float, top: float, bottom: float, n: int, flower: Color, vr: RandomNumberGenerator) -> void:
	var sw := Kit.wm("matte")
	var p: Dictionary = P[0]
	for k in n:
		var vx := -2.85 + k * 5.7 / (n - 1)
		var low := bottom + (0.12 if k % 3 == 1 else 0.0) + vr.randf_range(-0.03, 0.08)
		var steps := 5
		var ph := vr.randf() * TAU
		for j in steps:
			var y := top - (top - low) * j / (steps - 1)
			var a := 0.012 + j * 0.022
			mg.ball(_T(seg, s, vx, y, Vector3.ZERO, Vector3(0.13, 0.15, 0.13)), p.moss, p.moss_b, sw, 8, 5, a, ph)
			if j % 2 == 1:
				mg.ball(_T(seg, s, vx + (0.1 if j % 4 == 1 else -0.1), y, Vector3(0, 0, 0.5), Vector3(0.09, 0.04, 0.06)), Color("c8f05a"), Color("7ab83a"), sw, 6, 3, a, ph)
		if vr.randf() < 0.4:
			mg.ball(_T(seg, s, vx, low - 0.02, Vector3.ZERO, Vector3(0.08, 0.06, 0.08)), flower, flower.darkened(0.2), sw, 8, 4, 0.12, ph)


## Bandierina a punta che sventola appesa alla corda.
func _pennant(seg: Dictionary, mg: Kit.Merge, s: float, x: float, top: float, h: float, c: Color, ph: float) -> void:
	var fm := Kit.wm("flag")
	mg.box(_T(seg, s, x, top - h * 0.35, Vector3.ZERO), Vector3(0.5, h * 0.7, 0.05), 0.03, c, c.darkened(0.15), fm, 6, 3, 0.03, ph)
	mg.box(_T(seg, s, x, top - h * 0.78, Vector3(0, 0, PI * 0.25)), Vector3(0.34, 0.34, 0.05), 0.03, c.darkened(0.08), c.darkened(0.18), fm, 6, 3, 0.07, ph)
	mg.ball(_T(seg, s, x, top, Vector3.ZERO, Vector3(0.07, 0.07, 0.07)), Color("fff4d0"), Color("e8c88a"), Kit.wm("plastic"), 6, 3)


## Corda che pende un po' tra due punti (4 tratti).
func _rope(mg: Kit.Merge, a: Vector3, b: Vector3, sag: float) -> void:
	var pm := Kit.wm("plastic")
	var prev := a
	for i in 4:
		var u := (i + 1) / 4.0
		var q := a.lerp(b, u) + Vector3(0, -sag * 4.0 * u * (1.0 - u), 0)
		mg.stick(prev, q, 0.05, Color("f0c070"), Color("c08a3a"), pm, 6)
		prev = q


# ---------------------------------------------------------------------------------------------------------
# Rune, potenziamenti, anelli

func _build_runes(seg: Dictionary) -> void:
	if seg.runes.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props.rune()
	mm.instance_count = seg.runes.size()
	var B := _B(seg) * Basis.from_scale(Vector3.ONE * 1.25)
	for i in seg.runes.size():
		var r: Dictionary = seg.runes[i]
		mm.set_instance_transform(i, Transform3D(B, r.p) if not r.taken else Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -999, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Props.rune_mat()
	mi.extra_cull_margin = 3.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seg.node.add_child(mi)
	seg.mm = mm
	seg.rune_b = B


func hide_rune(seg: Dictionary, i: int) -> void:
	if seg.has("mm"):
		seg.mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -999, 0)))


func move_rune(seg: Dictionary, i: int, p: Vector3) -> void:
	if seg.has("mm"):
		seg.mm.set_instance_transform(i, Transform3D(seg.rune_b, p))


func _build_pickups(seg: Dictionary) -> void:
	for p in seg.pickups:
		var n := Node3D.new()
		seg.node.add_child(n)
		n.position = pos(seg, p.s, p.x, p.y)
		var col: Color = G.POWERS[p.type].col
		var ic := MeshInstance3D.new()
		ic.mesh = Props.power(p.type)
		ic.material_override = Props.power_mat()
		ic.scale = Vector3.ONE * 1.7
		n.add_child(ic)
		# bolla trasparente attorno (lo scudo ci vive dentro), alone a terra, scintille
		var bub := MeshInstance3D.new()
		bub.mesh = Kit.ball(0.75, Color.WHITE, Color.WHITE, Vector3.ONE, 16, 10)
		bub.material_override = Fx.bubble_mat(col)
		bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(bub)
		var ring := MeshInstance3D.new()
		ring.mesh = Kit.single(Kit.s_torus(0.08, 24, 4), col.lightened(0.4), col)
		ring.material_override = Kit.m({"rough": 0.3, "rim": 0.2, "glow": 0.8, "fade": false})
		ring.position = Vector3(0, -p.y + 0.06, 0)
		ring.scale = Vector3(0.8, 0.5, 0.8)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(ring)
		_wob(seg, ring, "spin", 0.0, 1.4)
		var sp := Fx.sparkles(col, 6)
		n.add_child(sp)
		sp.emitting = true
		p.node = n


func _build_rings(seg: Dictionary) -> void:
	for rs in seg.rings:
		var holder := Node3D.new()
		holder.transform = Transform3D(_B(seg) * Basis(Vector3.RIGHT, PI * 0.5), pos(seg, rs, 0.0, 2.2))
		seg.node.add_child(holder)
		var ring := MeshInstance3D.new()
		var _pfmg: ArrayMesh = Kit.cached("runering")
		if _pfmg == null:
			var mg := Kit.Merge.new()
			mg.add(Kit.s_torus(0.05, 40, 6), Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 4.5), Color("ffe680"), Color("f0a020"), null)
			for k in 8:
				var a := TAU * k / 8.0
				mg.ball(Kit.xf(Vector3(cos(a), 0, sin(a)) * 4.5, Vector3.ZERO, Vector3.ONE * 0.32), Color("fff6c0"), Color("ffc040"), null, 10, 6)
			_pfmg = Kit.store("runering", mg)
		ring.mesh = _pfmg
		ring.material_override = Kit.m({"rough": 0.25, "rim": 0.35, "glow": 0.5})
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ring)
		_wob(seg, ring, "spin", 0.0, 0.6)


# ---------------------------------------------------------------------------------------------------------
# Decorazioni vicine (un pezzo di 12 m alla volta)

## Lato per una cosa grande: lontano dall'inizio dove arrivava il segmento prima, e alla fine non sul lato
## della curva (finirebbe davanti al nuovo tratto).
func _side_for(seg: Dictionary, s: float, vr: RandomNumberGenerator) -> float:
	var side := -1.0 if vr.randf() < 0.5 else 1.0
	if s < 45.0 and side == seg.avoid:
		side = -side
	if s > seg.len - 22.0 and side == float(seg.turn):
		side = -side
	return side


func _tree(mg: Kit.Merge, x: Transform3D, sz: float, vr: RandomNumberGenerator) -> void:
	var mm := Kit.wm("matte")
	mg.box(x * Kit.xf(Vector3(0, 0.8 * sz, 0)), Vector3(0.36, 1.6, 0.36) * sz, 0.18 * sz, Color("b0703e"), Color("7c4826"), mm, 8, 5)
	mg.box(x * Kit.xf(Vector3(0.25 * sz, 1.05 * sz, 0), Vector3(0, 0, -0.8)), Vector3(0.16, 0.6, 0.16) * sz, 0.08 * sz, Color("b0703e"), Color("8c5430"), mm, 6, 3)
	var ph := vr.randf() * TAU
	if vr.randf() < 0.25:
		# lecca-lecca: disco a spirale rosa e crema
		var cm := Kit.wm("plastic")
		mg.ball(x * Kit.xf(Vector3(0, 2.1 * sz, 0), Vector3.ZERO, Vector3(0.95, 0.95, 0.3) * sz), Color("ff9ac8"), Color("e0589a"), cm, 16, 8, 0.05 * sz, ph)
		for k in 2:
			mg.add(Kit.s_torus(0.12, 20, 5), x * Kit.xf(Vector3(0, 2.1 * sz, 0.18 * sz), Vector3(PI * 0.5, 0, 0), Vector3.ONE * (0.32 + k * 0.32) * sz), Color("fff4e0"), Color("ffd8c0"), cm, 0.05 * sz, ph)
		return
	var col: Array = TREE_PAL[vr.randi() % TREE_PAL.size()]
	for k in 3:
		var r := sz * vr.randf_range(0.55, 0.8)
		mg.ball(x * Kit.xf(Vector3(vr.randf_range(-0.45, 0.45) * sz, (1.7 + vr.randf_range(-0.1, 0.45)) * sz, vr.randf_range(-0.3, 0.3) * sz), Vector3.ZERO, Vector3.ONE * r), col[0], col[1], mm, 14, 8, 0.07 * sz, ph)


func _flower(mg: Kit.Merge, x: Transform3D, vr: RandomNumberGenerator) -> void:
	var mm := Kit.wm("matte")
	var ph := vr.randf() * TAU
	mg.box(x * Kit.xf(Vector3(0, 0.15, 0)), Vector3(0.06, 0.3, 0.06), 0.03, Color("a6d23a"), Color("5f9a2c"), mm, 6, 3, 0.02, ph)
	var cols := [Color("ff8fc0"), Color("fff07a"), Color("9fd8ff"), Color("ffffff"), Color("ffa04a")]
	var pc: Color = cols[vr.randi() % cols.size()]
	for k in 5:
		var a := TAU * k / 5.0
		mg.ball(x * Kit.xf(Vector3(cos(a) * 0.07, 0.32, sin(a) * 0.07), Vector3.ZERO, Vector3(0.06, 0.03, 0.06)), pc, pc.darkened(0.15), mm, 8, 4, 0.06, ph)
	mg.ball(x * Kit.xf(Vector3(0, 0.34, 0), Vector3.ZERO, Vector3.ONE * 0.045), Color("ffd24a"), Color("f39a1e"), mm, 8, 4, 0.06, ph)


func _critter(seg: Dictionary, mesh: Mesh, x: Transform3D, amp: float, freq: float) -> void:
	var n := _node(seg, mesh, x, Kit.m({"rough": 0.5, "rim": 0.2}))
	_wob(seg, n, "hop", amp, freq)


func _dress_valley(seg: Dictionary, mg: Kit.Merge, s0: float, s1: float, vr: RandomNumberGenerator) -> void:
	var p: Dictionary = P[0]
	var mm := Kit.wm("matte")
	# muretti ai lati, con muschio, fiori, caramelle di pietra e qualche pulcino
	for sp in _spans(seg, s0, s1):
		if sp[2] != 7:
			continue
		for side in [-1.0, 1.0]:
			var s: float = sp[0] + 0.1
			while s < sp[1] - 0.4:
				var ln := minf(vr.randf_range(1.3, 1.9), sp[1] - s)
				var h := vr.randf_range(0.55, 0.8)
				var mid := s + ln * 0.5
				mg.box(_T(seg, mid, side * (W * 0.5 + 0.45), h * 0.5 - 0.1, Vector3(0, vr.randf_range(-0.03, 0.03), 0)), Vector3(0.9, h, ln - 0.06), 0.16, _tint(p.wall, vr.randi()), p.wall_b, mm, 10, 5)
				if vr.randf() < 0.45:
					mg.ball(_T(seg, mid + vr.randf_range(-0.3, 0.3), side * (W * 0.5 + 0.45), h - 0.08, Vector3.ZERO, Vector3(0.42, 0.15, 0.5)), p.moss, p.moss_b, mm, 10, 5, 0.01, vr.randf() * 6.0)
				if vr.randf() < 0.3 * life:
					_flower(mg, _T(seg, mid, side * (W * 0.5 + 0.45 + vr.randf_range(-0.2, 0.2)), h - 0.1), vr)
				if vr.randf() < 0.22:
					var cc: Color = [Color("ffb04a"), Color("ff7aa8"), Color("ffd84a")][vr.randi() % 3]
					mg.box(_T(seg, mid, side * (W * 0.5 - 0.15), 0.12, Vector3(0, vr.randf() * 3.0, 0)), Vector3(0.24, 0.24, 0.24), 0.06, cc, cc.darkened(0.15), Kit.wm("plastic"), 6, 3)
				if vr.randf() < 0.07 * life and not seg.first:
					_critter(seg, Props.chick(), _T(seg, mid, side * (W * 0.5 + 0.45), h - 0.1, Vector3(0, PI * 0.5 * side, 0)), 0.12, vr.randf_range(2.0, 3.0))
				s += ln
	# piloni dell'antica strada rialzata
	var k := ceili(s0 / 14.0)
	while k * 14.0 < s1:
		var s := k * 14.0
		if not _gaps_in(seg, s, 2.0):
			mg.box(_T(seg, s, 0.0, -9.5), Vector3(W * 0.7, 15.0, 2.4), 0.5, p.slab.darkened(0.05), p.slab_b.darkened(0.2), mm, 10, 5)
			mg.ball(_T(seg, s, 0.0, -2.2, Vector3.ZERO, Vector3(W * 0.36, 0.3, 1.3)), p.moss, p.moss_b, mm, 10, 5)
		k += 1
	# alberi su isolette accanto alla strada
	if vr.randf() < 0.85:
		var s := vr.randf_range(s0, s1)
		var side := _side_for(seg, s, vr)
		var base := _T(seg, s, side * vr.randf_range(6.5, 9.5), vr.randf_range(-1.6, -0.6))
		mg.box(base * Kit.xf(Vector3(0, -0.5, 0)), Vector3(3.2, 1.0, 3.2), 0.35, p.moss, p.moss_b, mm, 10, 5)
		mg.ball(base * Kit.xf(Vector3(0, -1.5, 0), Vector3.ZERO, Vector3(1.4, 1.8, 1.4)), p.rock, p.rock_b, mm, 12, 7)
		_tree(mg, base * Kit.xf(Vector3(vr.randf_range(-0.4, 0.4), 0, vr.randf_range(-0.4, 0.4))), vr.randf_range(1.1, 1.6), vr)
		if vr.randf() < 0.6:
			_flower(mg, base * Kit.xf(Vector3(1.0, 0, 0.8)), vr)
			_flower(mg, base * Kit.xf(Vector3(-0.9, 0, -0.6)), vr)


func _dress_mountain(seg: Dictionary, mg: Kit.Merge, s0: float, s1: float, vr: RandomNumberGenerator) -> void:
	var p: Dictionary = P[1]
	var mm := Kit.wm("matte")
	var wall_side := -1.0 if seg.h != 2 else 1.0
	var void_side := -wall_side
	for sp in _spans(seg, s0, s1):
		if sp[2] != 7:
			continue
		# sul lato del vuoto: rocce col cappuccio di neve
		var s: float = sp[0] + 0.3
		while s < sp[1] - 0.5:
			var ln := vr.randf_range(1.0, 1.6)
			var h := vr.randf_range(0.6, 1.1)
			var mid := s + ln * 0.5
			if vr.randf() < 0.8:
				mg.box(_T(seg, mid, void_side * (W * 0.5 + 0.4), h * 0.5 - 0.15, Vector3(0, vr.randf_range(-0.2, 0.2), 0)), Vector3(0.85, h, ln * 0.85), 0.3, _tint(p.rock, vr.randi()), p.rock_b, mm, 10, 5)
				mg.ball(_T(seg, mid, void_side * (W * 0.5 + 0.4), h - 0.12, Vector3.ZERO, Vector3(0.48, 0.17, ln * 0.48)), Color("ffffff"), Color("dfe8ff"), mm, 10, 5)
			s += ln + vr.randf_range(0.2, 0.9)
	# parete di roccia a blocchi tondi, neve in cima, qualche pino
	var s := s0
	while s < s1:
		var e := minf(s + vr.randf_range(4.0, 8.0), s1)
		var hgt := vr.randf_range(3.5, 10.0)
		var w := vr.randf_range(3.0, 4.5)
		var mid := (s + e) * 0.5
		var wx: float = wall_side * (W * 0.5 + 1.6 + w * 0.5 + vr.randf_range(0.0, 1.4))
		mg.box(_T(seg, mid, wx, hgt * 0.5 - 2.0, Vector3(0, vr.randf_range(-0.1, 0.1), 0)), Vector3(w, hgt, e - s + 0.4), 1.1, _tint(p.rock, vr.randi()), p.rock_b, mm, 10, 7)
		mg.box(_T(seg, mid, wx, hgt - 1.9), Vector3(w + 0.2, 0.55, e - s + 0.5), 0.27, Color("ffffff"), Color("e4ecff"), mm, 10, 5)
		if vr.randf() < 0.4:
			mg.box(_T(seg, mid + vr.randf_range(-1.0, 1.0), wx + wall_side * 1.2, hgt + 1.2, Vector3(0, vr.randf(), 0)), Vector3(2.2, 2.6, 2.4), 0.8, _tint(p.rock, vr.randi()), p.rock_b, mm, 10, 7)
		if vr.randf() < 0.35 * life:
			_pine(mg, _T(seg, mid, wx, hgt - 1.7), vr.randf_range(0.8, 1.3), vr)
		if vr.randf() < 0.5:
			_boulder(seg, mg, mid, wall_side * (W * 0.5 + 0.9), p, true)
		s = e
	# pali con le bandierine sul lato del vuoto
	var k := ceili(s0 / 18.0)
	while k * 18.0 < s1:
		var ps := k * 18.0 + 2.0
		if not _gaps_in(seg, ps, 1.5) and not _gaps_in(seg, ps + 9.0, 1.5) and ps + 9.0 < seg.len - PAD:
			var x := void_side * (W * 0.5 + 0.5)
			for q in [ps, ps + 9.0]:
				mg.box(_T(seg, q, x, 1.7), Vector3(0.22, 3.6, 0.22), 0.1, p.bark, p.bark_b, Kit.wm("plastic"), 8, 5)
				mg.ball(_T(seg, q, x, 3.55, Vector3.ZERO, Vector3.ONE * 0.18), Color("ffd84a"), Color("e8a82a"), Kit.wm("plastic"), 8, 4)
			_rope(mg, pos(seg, ps, x, 3.3), pos(seg, ps + 9.0, x, 3.3), 0.6)
			for i in 6:
				var u := (i + 0.5) / 6.0
				var yy := 3.3 - 0.6 * 4.0 * u * (1.0 - u)
				_pennant(seg, mg, ps + 9.0 * u, x, yy - 0.05, 0.8, FLAG_PAL[(i + k) % FLAG_PAL.size()], vr.randf() * TAU)
		k += 1
	# il fianco della montagna sotto il sentiero
	var a := maxf(s0, PAD)
	if s1 > a:
		mg.box(_T(seg, (a + s1) * 0.5, wall_side * 1.0, -10.5), Vector3(W * 0.85, 15.0, s1 - a + 0.3), 1.2, p.slab.darkened(0.05), p.slab_b.darkened(0.25), mm, 10, 5)


func _pine(mg: Kit.Merge, x: Transform3D, sz: float, vr: RandomNumberGenerator) -> void:
	var mm := Kit.wm("matte")
	var ph := vr.randf() * TAU
	mg.box(x * Kit.xf(Vector3(0, 0.4 * sz, 0)), Vector3(0.3, 0.8, 0.3) * sz, 0.12 * sz, Color("a8643a"), Color("6a3a1e"), mm, 6, 3)
	for i in 3:
		var y := (0.6 + i * 0.75) * sz
		var r := (1.1 - i * 0.28) * sz
		mg.add(Kit.s_cone(10, 4, 0.8), x * Kit.xf(Vector3(0, y, 0), Vector3.ZERO, Vector3(r, 1.0 * sz, r)), Color("5fc070"), Color("2a7a5a"), mm, 0.02 * (i + 1) * sz, ph)
		mg.add(Kit.s_cone(10, 3, 0.8), x * Kit.xf(Vector3(0, y + 0.55 * sz, 0), Vector3.ZERO, Vector3(r * 0.45, 0.45 * sz, r * 0.45)), Color("ffffff"), Color("e8f0ff"), mm, 0.02 * (i + 1) * sz, ph)


func _dress_cave(seg: Dictionary, mg: Kit.Merge, s0: float, s1: float, vr: RandomNumberGenerator) -> void:
	var p: Dictionary = P[2]
	var mm := Kit.wm("matte")
	var gm := Kit.wm("glow")
	# pilastrini con la runa accesa ai bordi
	var k := ceili(s0 / 5.0)
	while k * 5.0 < s1:
		var s := k * 5.0
		if not _gaps_in(seg, s, 1.0):
			for side in [-1.0, 1.0]:
				mg.box(_T(seg, s, side * (W * 0.5 + 0.35), 0.5), Vector3(0.6, 1.2, 0.6), 0.18, p.wall.lightened(0.1), p.wall_b, mm, 8, 5)
				mg.box(_T(seg, s, side * (W * 0.5 + 0.04), 0.65), Vector3(0.04, 0.32, 0.22), 0.02, Color("b8fff8"), Color("40e0d0"), gm, 6, 3)
		k += 1
	# parete a sinistra con le nicchie e le statue dei cavalieri
	var lx := -(W * 0.5 + 8.5)
	k = ceili(s0 / 9.0)
	while k * 9.0 < s1:
		var s := k * 9.0
		mg.box(_T(seg, s + 4.5, lx - 1.5, 6.0), Vector3(4.0, 18.0, 9.2), 1.2, _tint(p.wall, k), p.wall_b, mm, 10, 5)
		mg.box(_T(seg, s, lx + 1.0, 4.5), Vector3(1.4, 11.0, 1.4), 0.45, p.wall.lightened(0.08), p.wall_b, mm, 8, 5)
		_statue(seg, mg, s + 4.5, -(W * 0.5 + 6.2), vr)
		k += 1
	# soffitto e stalattiti (qualcuna con la punta che brilla)
	var cy := 13.0
	mg.box(_T(seg, (s0 + s1) * 0.5, 6.0, cy + 1.0), Vector3(60.0, 2.0, s1 - s0 + 0.3), 1.0, p.wall_b, p.wall_b.darkened(0.3), Kit.wm("far"), 6, 3)
	for i in int((s1 - s0) / 1.8):
		var rs := vr.randf_range(s0, s1)
		var rx := vr.randf_range(-16.0, 24.0)
		var ln := vr.randf_range(2.0, 6.5) * (0.5 if absf(rx) < 4.5 else 1.0)
		var rr := vr.randf_range(0.5, 1.3)
		mg.add(Kit.s_cone(10, 5, 0.9), _T(seg, rs, rx, cy, Vector3(PI, vr.randf(), 0), Vector3(rr, ln, rr)), Color("b8a0e0"), Color("5a4a90"), mm)
		if vr.randf() < 0.3:
			mg.ball(_T(seg, rs, rx, cy - ln + 0.1, Vector3.ZERO, Vector3.ONE * rr * 0.18), Color("e0ffff"), Color("7ae0ff"), gm, 8, 4)
	# cristalli accesi ai bordi e sugli scogli del lago, ninfee con i fiori di loto, rane
	for i in int((s1 - s0) / 6.0):
		var rs := vr.randf_range(s0, s1)
		if _gaps_in(seg, rs, 1.0):
			continue
		var side := -1.0 if vr.randf() < 0.45 else 1.0
		var x := side * vr.randf_range(4.2, 6.0)
		var y := -0.3 if side < 0 else -1.45
		if side > 0:
			mg.box(_T(seg, rs, x, y - 0.2, Vector3(0, vr.randf() * 3.0, 0)), Vector3(1.6, 0.6, 1.4), 0.4, p.rock, p.rock_b, mm, 10, 5)
		_crystals(mg, _T(seg, rs, x, y + 0.05), vr.randi() % CRY_PAL.size(), vr.randi_range(3, 5), vr.randf_range(0.6, 1.1), vr)
	for i in int((s1 - s0) / 3.0 * life):
		var rs := vr.randf_range(s0, s1)
		var x := vr.randf_range(4.8, 20.0)
		var sc := vr.randf_range(0.5, 1.0)
		var ph := vr.randf() * TAU
		var pad := _T(seg, rs, x, -1.38, Vector3(0, vr.randf() * TAU, 0))
		mg.ball(pad * Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 0.08, 0.9) * sc), Color("9be65a"), Color("4aa82c"), mm, 14, 5, 0.015, ph)
		if vr.randf() < 0.3:
			for j in 6:
				var a := TAU * j / 6.0
				mg.ball(pad * Kit.xf(Vector3(cos(a) * 0.14, 0.14, sin(a) * 0.14) * sc, Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5), Vector3(0.1, 0.16, 0.06) * sc), Color("ffd0ec"), Color("ff7ac0"), mm, 8, 4, 0.015, ph)
			mg.ball(pad * Kit.xf(Vector3(0, 0.12, 0) * sc, Vector3.ZERO, Vector3.ONE * 0.06 * sc), Color("fff07a"), Color("ffc23a"), gm, 8, 4, 0.015, ph)
		elif vr.randf() < 0.12:
			_critter(seg, Props.frog(), pad * Kit.xf(Vector3(0, 0.04, 0)), 0.25, vr.randf_range(1.2, 2.2))


func _statue(seg: Dictionary, mg: Kit.Merge, s: float, x: float, vr: RandomNumberGenerator) -> void:
	# cavaliere di pietra giocattolo che guarda il sentiero (03-mondi), sul piedistallo
	var st := Color("c4bcd8")
	var sb := Color("7a7098")
	var mm := Kit.wm("matte")
	var f := _T(seg, s, x, -0.3, Vector3(0, -PI * 0.5, 0))
	mg.box(f * Kit.xf(Vector3(0, 0.6, 0)), Vector3(2.0, 1.2, 1.8), 0.3, Color("8a74b0"), Color("4a3a70"), mm, 10, 5)
	mg.box(f * Kit.xf(Vector3(0, 2.4, 0)), Vector3(1.4, 2.0, 1.1), 0.4, st, sb, mm, 10, 7)
	mg.box(f * Kit.xf(Vector3(0, 4.0, 0)), Vector3(1.3, 1.2, 1.15), 0.4, st.lightened(0.05), sb, mm, 10, 7)
	for k in 3:
		mg.box(f * Kit.xf(Vector3(-0.3 + k * 0.3, 4.05, -0.58)), Vector3(0.12, 0.42, 0.06), 0.05, Color("4a3a6a"), Color("2a1e48"), mm, 6, 3)
	mg.ball(f * Kit.xf(Vector3(0, 4.75, 0), Vector3.ZERO, Vector3(0.18, 0.3, 0.18)), Color("ff8ad8"), Color("c04aa0"), mm, 8, 5)
	# spada alzata e scudo
	mg.box(f * Kit.xf(Vector3(0.95, 3.2, -0.2), Vector3(0, 0, -0.15)), Vector3(0.18, 2.4, 0.08), 0.06, Color("e8e4f4"), Color("a8a0c8"), mm, 6, 5)
	mg.box(f * Kit.xf(Vector3(0.9, 2.1, -0.2)), Vector3(0.6, 0.12, 0.14), 0.05, st, sb, mm, 6, 3)
	mg.box(f * Kit.xf(Vector3(-0.85, 2.4, -0.4), Vector3(0, 0.3, 0)), Vector3(0.9, 1.1, 0.16), 0.2, st.lightened(0.08), sb, mm, 8, 5)
	mg.box(f * Kit.xf(Vector3(-0.88, 2.45, -0.5), Vector3(0, 0.3, PI * 0.25)), Vector3(0.3, 0.3, 0.06), 0.05, Color("ffe08a"), Color("e0a83a"), Kit.wm("glow"), 6, 3)


func _dress_bridge(seg: Dictionary, mg: Kit.Merge, s0: float, s1: float, vr: RandomNumberGenerator) -> void:
	var p: Dictionary = P[3]
	var pm := Kit.wm("plastic")
	# pali ogni 4 m con le corde tra uno e l'altro (anche sopra i buchi: il ponte è rotto, non le corde)
	var k := ceili(s0 / 4.0)
	while k * 4.0 < s1 + 0.01:
		var s := k * 4.0
		var prev := s - 4.0
		for side in [-1.0, 1.0]:
			var x: float = side * (W * 0.5 + 0.15)
			if not _gaps_in(seg, s, 0.3):
				mg.box(_T(seg, s, x, 0.45), Vector3(0.3, 1.5, 0.3), 0.12, p.wall, p.wall_b, pm, 8, 5)
				mg.ball(_T(seg, s, x, 1.25, Vector3.ZERO, Vector3(0.2, 0.14, 0.2)), p.wall.lightened(0.1), p.wall_b, pm, 8, 4)
				mg.add(Kit.s_torus(0.3, 12, 5), _T(seg, s, x, 1.08, Vector3.ZERO, Vector3(0.2, 0.25, 0.2)), Color("f0c070"), Color("c08a3a"), pm)
			if prev >= PAD - 0.01 or seg.first:
				_rope(mg, pos(seg, prev, x, 1.08), pos(seg, s, x, 1.08), 0.18)
				_rope(mg, pos(seg, prev, x, 0.5), pos(seg, s, x, 0.5), 0.1)
		k += 1
	# ogni tanto un fiore o un ciuffo di muschio sulle assi ai bordi, uccellini posati sulle corde
	for i in int((s1 - s0) / 7.0):
		var rs := vr.randf_range(s0, s1)
		if _gaps_in(seg, rs, 1.0):
			continue
		var side := -1.0 if vr.randf() < 0.5 else 1.0
		mg.ball(_T(seg, rs, side * (W * 0.5 - 0.3), 0.02, Vector3.ZERO, Vector3(0.4, 0.12, 0.35)), p.moss, p.moss_b, Kit.wm("matte"), 10, 5)
		if vr.randf() < 0.5:
			_flower(mg, _T(seg, rs, side * (W * 0.5 - 0.3), 0.05), vr)
		elif vr.randf() < 0.35 * life:
			_critter(seg, Props.bird_body(), _T(seg, rs, side * (W * 0.5 + 0.15), 1.25, Vector3(0, side * PI * 0.5, 0), Vector3.ONE * 0.9), 0.1, vr.randf_range(1.5, 2.5))


func _gaps_in(seg: Dictionary, s: float, margin := 1.0) -> bool:
	for o in seg.obs:
		if (o.type == "gap" or o.type == "narrow") and s > o.s0 - margin and s < o.s1 + margin:
			return true
	return false


# ---------------------------------------------------------------------------------------------------------
# Paesaggio lontano

## Isola sospesa che galleggia (nodo con la mesh in comune): prato, zolla di roccia, albero o rovina.
func _island(seg: Dictionary, x: Transform3D, sz: float, v: int, vr: RandomNumberGenerator) -> void:
	var p: Dictionary = P[0]
	var _pfmg: ArrayMesh = Kit.cached("island%d" % v)
	if _pfmg == null:
		var mg := Kit.Merge.new()
		var r := RandomNumberGenerator.new()
		r.seed = 300 + v
		var mm: Material = null
		mg.box(Kit.xf(Vector3.ZERO), Vector3(2.4, 0.7, 2.2), 0.3, p.moss, p.moss_b, mm, 10, 5)
		mg.ball(Kit.xf(Vector3(0, -0.95, 0), Vector3.ZERO, Vector3(0.95, 1.25, 0.85)), p.rock, p.rock_b, mm, 12, 7)
		mg.ball(Kit.xf(Vector3(0.5, -1.6, 0.2), Vector3.ZERO, Vector3(0.35, 0.6, 0.35)), p.rock, p.rock_b, mm, 8, 5)
		if v % 2 == 0:
			_tree(mg, Kit.xf(Vector3(0, 0.3, 0)), 0.8, r)
		else:
			for i in 3:
				mg.box(Kit.xf(Vector3(0.3, 0.6 + i * 0.55, 0), Vector3(0, r.randf() * 0.2, 0)), Vector3(0.9, 0.5, 0.9), 0.15, _tint(p.wall, i), p.wall_b, mm, 8, 5)
			mg.box(Kit.xf(Vector3(0.3, 1.75, 0.46)), Vector3(0.36, 0.36, 0.06), 0.08, Color("ffcf7a"), Color("ff9a4a"), mm, 6, 3)
		if v >= 2:
			# cascatella che cade dal bordo
			mg.box(Kit.xf(Vector3(-1.1, -1.4, 0.3)), Vector3(0.3, 2.6, 0.12), 0.06, Color("e8faff"), Color("7ad8ff"), mm, 6, 5)
			mg.ball(Kit.xf(Vector3(-1.1, -0.05, 0.3), Vector3.ZERO, Vector3(0.3, 0.12, 0.2)), Color("ffffff"), Color("c8f0ff"), mm, 8, 4)
		_pfmg = Kit.store("island%d" % v, mg)
	var mesh := _pfmg
	var n := _node(seg, mesh, x * Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3.ONE * sz), Kit.m({"rough": 0.65, "rim": 0.17, "uv_sway": true}), false)
	_wob(seg, n, "bob", vr.randf_range(0.25, 0.6) * sqrt(sz), vr.randf_range(0.4, 0.8))


func _cloud(seg: Dictionary, p: Vector3, sz: float, vr: RandomNumberGenerator) -> void:
	var n := _node(seg, Props.cloud(vr.randi() % 4), Transform3D(Basis.from_euler(Vector3(0, vr.randf() * TAU, 0)) * Basis.from_scale(Vector3.ONE * sz), p), Props.cloud_mat(), false)
	_wob(seg, n, "drift", vr.randf_range(0.6, 1.5), vr.randf_range(0.08, 0.15))


## Cascata: falesia a blocchi tondi, acqua che scorre (shader), schiuma che si gonfia, spruzzi.
func _waterfall(seg: Dictionary, mg: Kit.Merge, s: float, x: float, top: float, h: float, w: float, p: Dictionary) -> void:
	var face: Vector3 = -seg.r * signf(x)
	var base: Vector3 = seg.o + seg.d * s + seg.r * x
	base.y = seg.o.y + top
	var B := Basis.looking_at(-face)
	var mm := Kit.wm("far")
	var yb := 0.0
	var ib := 0
	while yb < h + 2.0:
		var bh := 3.2 + _hf(ib, s) * 1.6
		var bw := w * 3.0 + _hf(s, ib) * 1.6
		mg.box(Transform3D(B, base + Vector3(0, -yb - bh * 0.5 + 0.3, 0) - face * 3.0 + B.x * (_hf(ib, x) - 0.5) * 0.8), Vector3(bw, bh, 5.6), 1.2, _tint(p.rock, ib), p.rock_b, mm, 10, 7)
		yb += bh - 0.2
		ib += 1
	mg.box(Transform3D(B, base + Vector3(0, 0.45, 0) - face * 3.0), Vector3(w * 3.4, 1.0, 6.0), 0.48, p.moss, p.moss_b, mm, 10, 5)
	for k in [-1, 1]:
		mg.ball(Transform3D(B * Basis.from_scale(Vector3(0.9, 0.45, 0.7)), base + Vector3(0, 0.9, 0) - face * 0.6 + B.x * k * w * 1.1), p.moss, p.moss_b, mm, 10, 5)
	var wf := MeshInstance3D.new()
	wf.mesh = Kit.rbox(Vector3(w, h, 0.4), 0.2, Color.WHITE, Color.WHITE, 8, 5)
	wf.material_override = Fx.waterfall_mat()
	wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf.transform = Transform3D(B, base + Vector3(0, -h * 0.5 + 0.2, 0) + face * 0.05)
	seg.node.add_child(wf)
	# schiuma in fondo: palle bianche che si gonfiano
	for i in 5:
		var fp := base + Vector3(0, -h + 0.4, 0) + face * 0.6 + B.x * (i - 2) * w * 0.3
		var foam := _node(seg, Kit.ball(1.0, Color.WHITE, Color("d8f4ff"), Vector3.ONE, 12, 7), Transform3D(Basis.from_scale(Vector3.ONE * (0.9 + (i % 2) * 0.4)), fp), Props.cloud_mat(), false)
		_wob(seg, foam, "squash", 0.08, 3.0 + i * 0.7)
	if life > 0.6:
		var sp := Fx.splash()
		sp.position = base + Vector3(0, -h + 0.5, 0) + face * 0.5
		seg.node.add_child(sp)
		sp.emitting = true


func _ruin(seg: Dictionary, mg: Kit.Merge, x: Transform3D, vr: RandomNumberGenerator) -> void:
	var p: Dictionary = P[0]
	var mm := Kit.wm("far")
	mg.box(x * Kit.xf(Vector3(0, -0.6, 0)), Vector3(5.0, 1.2, 4.0), 0.3, p.moss, p.moss_b, mm, 10, 5)
	mg.ball(x * Kit.xf(Vector3(0, -2.3, 0), Vector3.ZERO, Vector3(2.5, 2.5, 2.1)), p.rock, p.rock_b, mm, 12, 7)
	var h := vr.randf_range(3.0, 5.0)
	for k in [-1, 1]:
		var yy := 0.0
		var i := 0
		while yy < h:
			var bh := vr.randf_range(0.6, 0.9)
			mg.box(x * Kit.xf(Vector3(k * 1.4 + vr.randf_range(-0.05, 0.05), yy + bh * 0.5, 0)), Vector3(1.0, bh - 0.05, 1.0), 0.14, _tint(p.wall, i), p.wall_b, mm, 8, 5)
			yy += bh
			i += 1
	mg.box(x * Kit.xf(Vector3(0, h + 0.3, 0)), Vector3(3.9, 0.7, 1.1), 0.2, p.wall, p.wall_b, mm, 10, 5)
	mg.ball(x * Kit.xf(Vector3(-0.6, h + 0.68, 0), Vector3.ZERO, Vector3(1.0, 0.25, 0.6)), p.moss, p.moss_b, mm, 10, 5)
	mg.box(x * Kit.xf(Vector3(1.4, h - 0.6, 0.52)), Vector3(0.5, 0.5, 0.1), 0.1, Color("ffcf7a"), Color("ff9a4a"), Kit.wm("glow"), 6, 3)


func _far_valley(seg: Dictionary, mg: Kit.Merge, mf: Kit.Merge, vr: RandomNumberGenerator) -> void:
	var L: float = seg.len
	for k in 2:
		if vr.randf() < 0.7:
			var s := vr.randf_range(0, L)
			var side := _side_for(seg, s, vr)
			_ruin(seg, mf, _T(seg, s, side * vr.randf_range(12.0, 22.0), vr.randf_range(-3.0, 0.5), Vector3(0, vr.randf_range(-0.4, 0.4), 0)), vr)
	for k in 3:
		var s := vr.randf_range(0, L)
		var side := -1.0 if vr.randf() < 0.5 else 1.0
		_island(seg, _T(seg, s, side * vr.randf_range(18.0, 55.0), vr.randf_range(-2.0, 12.0), Vector3(0, vr.randf() * TAU, 0)), vr.randf_range(1.6, 3.6), vr.randi() % 4, vr)
	for k in 3:
		var s := vr.randf_range(0, L)
		var side := -1.0 if vr.randf() < 0.5 else 1.0
		_cloud(seg, pos(seg, s, side * vr.randf_range(10.0, 45.0), vr.randf_range(-8.0, -4.0)), vr.randf_range(2.0, 4.0), vr)
	if vr.randf() < 0.5:
		var s := vr.randf_range(0, L)
		var side := -1.0 if vr.randf() < 0.5 else 1.0
		_cloud(seg, pos(seg, s, side * vr.randf_range(20.0, 50.0), vr.randf_range(10.0, 18.0)), vr.randf_range(2.5, 4.5), vr)
	if vr.randf() < 0.7:
		var side2: float = -seg.avoid if seg.avoid != 0.0 else (-1.0 if vr.randf() < 0.5 else 1.0)
		_waterfall(seg, mf, vr.randf_range(12, L - 12), side2 * vr.randf_range(20.0, 28.0), vr.randf_range(2.0, 6.0), 18.0, 2.6, P[0])


func _far_mountain(seg: Dictionary, mg: Kit.Merge, mf: Kit.Merge, vr: RandomNumberGenerator) -> void:
	var L: float = seg.len
	var wall_side := -1.0 if seg.h != 2 else 1.0
	var mm := Kit.wm("far")
	# montagne innevate lontane, sopra il mare di nubi
	for k in 2:
		var s := vr.randf_range(0, L)
		var x := -wall_side * vr.randf_range(60.0, 140.0)
		var hh := vr.randf_range(30.0, 55.0)
		var r := hh * vr.randf_range(0.55, 0.75)
		var base := pos(seg, s, x, -22.0)
		mf.add(Kit.s_cone(14, 6, 0.75), Transform3D(Basis.from_scale(Vector3(r, hh, r)), base), Color("a888d8"), Color("5e4498"), mm)
		mf.add(Kit.s_cone(14, 4, 0.75), Transform3D(Basis.from_scale(Vector3(r * 0.42, hh * 0.42, r * 0.42)), base + Vector3(0, hh * 0.585, 0)), Color("ffffff"), Color("e8eeff"), mm)
	for k in 2:
		var s := vr.randf_range(0, L)
		_island(seg, _T(seg, s, -wall_side * vr.randf_range(20.0, 60.0), vr.randf_range(-4.0, 10.0), Vector3(0, vr.randf() * TAU, 0)), vr.randf_range(1.5, 3.0), vr.randi() % 4, vr)
	for k in 3:
		var s := vr.randf_range(0, L)
		_cloud(seg, pos(seg, s, -wall_side * vr.randf_range(9.0, 40.0), vr.randf_range(-7.0, -3.0)), vr.randf_range(2.5, 4.5), vr)


func _far_cave(seg: Dictionary, mg: Kit.Merge, mf: Kit.Merge, vr: RandomNumberGenerator) -> void:
	var L: float = seg.len
	var p: Dictionary = P[2]
	var mm := Kit.wm("far")
	# arcate dell'antico ponte sul lago, lontano a destra
	var sa := 0.0
	while sa < L:
		var pa := pos(seg, sa, 42.0, -6.0)
		mf.box(Transform3D(_B(seg), pa + Vector3(0, 6.0, 0)), Vector3(3.0, 12.0, 2.5), 0.6, p.wall.lightened(0.1), p.wall_b, mm, 8, 5)
		mf.box(Transform3D(_B(seg), pos(seg, sa + 6.0, 42.0, -6.0) + Vector3(0, 12.5, 0)), Vector3(3.0, 2.0, 12.0), 0.6, p.wall.lightened(0.1), p.wall_b, mm, 8, 5)
		mf.box(Transform3D(_B(seg), pos(seg, sa + 6.0, 42.0, -6.0) + Vector3(0, 10.8, 0)), Vector3(2.2, 1.2, 1.2), 0.3, Color("fff0a0"), Color("ffb030"), Kit.wm("glow"), 6, 3)
		sa += 12.0
	# guglie di cristallo nel lago
	for k in int(L / 18.0):
		var s := vr.randf_range(0, L)
		var x := vr.randf_range(10.0, 28.0)
		mf.box(_T(seg, s, x, -1.8), Vector3(3.0, 1.0, 2.6), 0.5, p.rock, p.rock_b, mm, 10, 5)
		_crystals(mf, _T(seg, s, x, -1.4), vr.randi() % CRY_PAL.size(), 5, vr.randf_range(1.4, 2.6), vr)


func _far_bridge(seg: Dictionary, mg: Kit.Merge, mf: Kit.Merge, vr: RandomNumberGenerator) -> void:
	var L: float = seg.len
	for k in 4:
		var s := vr.randf_range(0, L)
		var side := _side_for(seg, s, vr)
		_island(seg, _T(seg, s, side * vr.randf_range(12.0, 30.0), vr.randf_range(-8.0, 2.0), Vector3(0, vr.randf() * TAU, 0)), vr.randf_range(1.2, 2.4), vr.randi() % 4, vr)
	for k in 3:
		var s := vr.randf_range(0, L)
		var side := -1.0 if vr.randf() < 0.5 else 1.0
		_island(seg, _T(seg, s, side * vr.randf_range(35.0, 90.0), vr.randf_range(-15.0, 15.0), Vector3(0, vr.randf() * TAU, 0)), vr.randf_range(3.0, 6.0), vr.randi() % 4, vr)
	for k in 4:
		var s := vr.randf_range(0, L)
		var side := -1.0 if vr.randf() < 0.5 else 1.0
		_cloud(seg, pos(seg, s, side * vr.randf_range(8.0, 50.0), vr.randf_range(-12.0, -5.0)), vr.randf_range(2.5, 5.0), vr)
	# medaglioni runici d'oro appesi ai pali, come nel concept
	if vr.randf() < 0.6:
		var s := vr.randf_range(PAD + 8.0, L - PAD - 8.0)
		var side := _side_for(seg, s, vr)
		var x := side * (W * 0.5 + 2.4)
		mg.box(_T(seg, s, x, 1.6), Vector3(0.3, 4.6, 0.3), 0.12, P[3].wall, P[3].wall_b, Kit.wm("plastic"), 8, 5)
		var holder := Node3D.new()
		holder.transform = _T(seg, s, x, 3.2, Vector3(PI * 0.5, 0, 0))
		seg.node.add_child(holder)
		var med := MeshInstance3D.new()
		var _pfm2: ArrayMesh = Kit.cached("medal")
		if _pfm2 == null:
			var m2 := Kit.Merge.new()
			m2.ball(Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3(0.75, 0.12, 0.75)), Color("ffe680"), Color("f0b030"), null, 20, 8)
			m2.add(Kit.s_torus(0.14, 24, 6), Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.72), Color("fff0a0"), Color("e8a020"), null)
			for k2 in 4:
				var a := TAU * k2 / 4.0
				m2.ball(Kit.xf(Vector3(cos(a), 0.1, sin(a)) * 0.24, Vector3.ZERO, Vector3(0.14, 0.05, 0.14)), Color("fff8d0"), Color("ffd060"), null, 8, 4)
			_pfm2 = Kit.store("medal", m2)
		med.mesh = _pfm2
		med.material_override = Kit.m({"rough": 0.25, "rim": 0.35, "glow": 0.35})
		holder.add_child(med)
		_wob(seg, med, "spin", 0.0, 0.8)
