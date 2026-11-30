class_name Track
extends Node3D
## Il sentiero: rettilinei tra due curve a 90°, generati davanti al giocatore e buttati dietro.
## Direzioni solo nord / est / ovest (mai indietro): il sentiero non si sovrappone mai a se stesso.
## Coordinate del sentiero: segmento + s (metri dall'inizio) + x (laterale, corsie a -2, 0, 2).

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

# materiali per bioma
var M := {}


func setup(seed_v: int, first_biome: int) -> void:
	rng.seed = seed_v
	biome = first_biome
	start_biome = first_biome
	_make_mats()
	for c in get_children():
		c.queue_free()
	segs.clear()
	gen_d = 0.0
	biome_acc = 0.0
	heading = 0
	next_power_d = 260.0
	_add_seg(Vector3.ZERO, 0, 90.0, true)
	ensure(0.0)


func _make_mats() -> void:
	if not M.is_empty():
		return
	var t := "res://assets/tex/"
	M.stone = Mats.world(t + "stone.png")
	M.stone_warm = Mats.world(t + "stone.png", Vector2.ONE, Color(1.06, 1.03, 0.95))
	M.wall = Mats.world(t + "wall.png")
	M.wall_dark = Mats.world(t + "wall.png", Vector2.ONE, Color(0.8, 0.86, 0.9))
	M.cliff = Mats.world(t + "cliff.png")
	M.cliff_dark = Mats.world(t + "cliff.png", Vector2.ONE, Color(0.5, 0.66, 0.72))
	M.cave = Mats.world(t + "cave.png")
	M.planks = Mats.world(t + "planks.png", Vector2.ONE, Color(1.25, 1.18, 1.05))
	M.wood = Mats.world(t + "planks.png", Vector2(0.5, 0.5), Color(1.05, 0.95, 0.85))
	M.leaves = Mats.world(t + "leaves.png")
	M.rope = Mats.color(Color("c8b48a"))
	M.moss = Mats.world(t + "leaves.png", Vector2(2, 2), Color(0.95, 1.05, 0.85))
	M.crystal = Mats.color(Color("96f0dc"), 0.8)
	M.bark = Mats.color(Color("7b5a40"))
	M.grass = Mats.world(t + "leaves.png", Vector2(0.7, 0.7), Color(1.0, 1.08, 0.9))
	M.banner = Mats.color(Color("f4ead2"))
	M.lantern = Mats.color(Color("fadc82"), 1.0)
	M.vine = Mats.color(Color("4f9a3e"))
	M.flag2 = Mats.color(Color("9cc47a"))
	M.ceiling = Mats.color(Color("2f4f5c"))
	M.stal = Mats.color(Color("3d6470"))
	M.leaf = Mats.color(Color("7fcf5a"))
	M.crate = Mats.world(t + "planks.png", Vector2(3, 3), Color(1.25, 1.1, 0.95))
	M.iron = Mats.color(Color("5a5a6a"))
	M.crate_edge = Mats.color(Color("6e4a30"))
	M.cry = [Mats.color(Color("ff9ad0"), 0.85), Mats.color(Color("8ec8ff"), 0.85), Mats.color(Color("b49aff"), 0.85), Mats.color(Color("96f0dc"), 0.85)]


# ---------------------------------------------------------------------------------------------------------
# Generazione

func ensure(player_d: float) -> int:
	var removed := 0
	while gen_d < player_d + AHEAD:
		var last: Dictionary = segs[-1]
		var turn: int = last.turn
		var h = _turned(last.h, turn)
		var o: Vector3 = last.o + last.d * last.len
		o.y = last.y1
		_add_seg(o, h, rng.randf_range(55.0, 115.0), false)
	# butta i segmenti finiti da un pezzo (ne tiene almeno 3 dietro per lo spettro)
	while segs.size() > 4 and segs[1].d0 + segs[1].len < player_d - BEHIND:
		var s: Dictionary = segs.pop_front()
		removed += 1
		if is_instance_valid(s.node):
			s.node.queue_free()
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
# Costruzione delle mesh

func _build(seg: Dictionary) -> void:
	var mb := MB.new()
	var b: int = seg.biome
	match b:
		0:
			_build_forest(seg, mb)
		1:
			_build_mountain(seg, mb)
		2:
			_build_cave(seg, mb)
		3:
			_build_bridge(seg, mb)
	_build_pad(seg, mb)
	if seg.new_biome or seg.first:
		_build_gate(seg, mb)
	_build_obstacles(seg, mb)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	mi.extra_cull_margin = 2.0
	seg.node.add_child(mi)
	_build_runes(seg)
	_build_pickups(seg)
	_build_cards(seg)


## Intervalli di sentiero pieno (senza buchi); i "narrow" lasciano una sola corsia.
func _solid_spans(seg: Dictionary, from: float, to: float) -> Array:
	var cuts := []
	for o in seg.obs:
		if o.type == "gap" or o.type == "narrow":
			cuts.append(o)
	cuts.sort_custom(func(a, c): return a.s0 < c.s0)
	var spans := []
	var cur := from
	for o in cuts:
		if o.s0 > cur:
			spans.append([cur, o.s0, 7])
		if o.type == "narrow":
			spans.append([o.s0, o.s1, o.lanes])
		cur = o.s1
	if cur < to:
		spans.append([cur, to, 7])
	return spans


## Lastra del sentiero tra s0 e s1 (segue scale e avvallamenti a passi).
func _deck(seg: Dictionary, mb: MB, mat: Material, side: Material, s0: float, s1: float, thick: float, lanes := 7, xw := W) -> void:
	var s := s0
	var side_faces = 2 | 16 | 32 if seg.kind == "flat" else 2 | 4 | 8 | 16 | 32
	while s < s1 - 0.01:
		var step := s1 - s
		if seg.kind == "sag":
			step = 3.0
		elif seg.kind == "stairs":
			if s < seg.stair0 - 0.01:
				step = seg.stair0 - s
			elif s < seg.stair1 - 0.01:
				step = 1.0
		var e := minf(s + step, s1)
		var ym := ground_y(seg, (s + e) * 0.5)
		var len_ := e - s
		if lanes == 7:
			var c: Vector3 = seg.o + seg.d * ((s + e) * 0.5)
			c.y = ym - thick * 0.5
			mb.obox(mat, c, seg.d, seg.r, Vector3(xw, thick, len_ + 0.02), Color.WHITE, 1)
			mb.obox(side, c, seg.d, seg.r, Vector3(xw, thick, len_ + 0.02), Color(0.92, 0.95, 0.95), side_faces)
		else:
			for li in 3:
				if lanes & (1 << li):
					var c2: Vector3 = seg.o + seg.d * ((s + e) * 0.5) + seg.r * LANES[li]
					c2.y = ym - thick * 0.5
					mb.obox(mat, c2, seg.d, seg.r, Vector3(2.0, thick, len_ + 0.02), Color.WHITE)
		s = e


func _build_pad(seg: Dictionary, mb: MB) -> void:
	# piazzola della curva alla fine del segmento
	var c: Vector3 = seg.o + seg.d * seg.len
	c.y = seg.y1
	var b: int = seg.biome
	var top: Material = [M.stone, M.stone_warm, M.cave, M.grass][b]
	var side: Material = [M.wall, M.cliff, M.wall_dark, M.cliff][b]
	var th := 2.0 if b != 3 else 3.0
	mb.obox(top, c + Vector3(0, -th * 0.5, 0), seg.d, seg.r, Vector3(PAD * 2, th, PAD * 2), Color.WHITE, 1)
	mb.obox(side, c + Vector3(0, -th * 0.5, 0), seg.d, seg.r, Vector3(PAD * 2, th, PAD * 2), Color(0.92, 0.95, 0.95), 2 | 4 | 8 | 16 | 32)
	if b == 3:
		# isoletta: zolla di roccia sotto
		mb.cone(M.cliff, c + Vector3(0, -th, 0), c + Vector3(0, -th - 9.0, 0), PAD * 1.3, 6)
	# pilastri agli angoli esterni (lato opposto alla curva)
	var out: Vector3 = seg.r * -seg.turn
	for k in [-1, 1]:
		var p: Vector3 = c + seg.d * (PAD - 0.4) + out * (k * (PAD - 0.4))
		mb.obox(side, p + Vector3(0, 0.6, 0), seg.d, seg.r, Vector3(0.8, 1.2, 0.8))
	# muretto dietro (il bordo davanti alla corsa) solo a metà: dà l'idea del muro di curva
	var back: Vector3 = c + seg.d * (PAD - 0.4)
	if b != 3:
		mb.obox(side, back + Vector3(0, 0.35, 0), seg.d, seg.r, Vector3(PAD * 2 - 1.6, 0.7, 0.6))
	else:
		mb.cyl(M.rope, back + seg.r * -PAD + Vector3(0, 0.8, 0), back + seg.r * PAD + Vector3(0, 0.8, 0), 0.05, 4)


func _build_gate(seg: Dictionary, mb: MB) -> void:
	# portale all'ingresso di un bioma
	var b: int = seg.biome
	var s = PAD + 2.0 if not seg.first else 20.0
	var p := pos(seg, s, 0.0)
	var mat: Material = [M.wall, M.cliff, M.cliff_dark, M.wall][b]
	var hgt := 6.5 if b != 2 else 8.0
	for k in [-1, 1]:
		mb.obox(mat, p + seg.r * (k * 3.9) + Vector3(0, hgt * 0.5 - 1.0, 0), seg.d, seg.r, Vector3(1.4, hgt + 2.0, 1.6))
	mb.obox(mat, p + Vector3(0, hgt + 0.2, 0), seg.d, seg.r, Vector3(9.2, 1.4, 1.8))
	if b == 2:
		# la bocca della caverna: roccia sopra e ai lati
		mb.obox(M.cliff_dark, p + Vector3(0, hgt + 4.0, -0.0) + seg.d * 3.0, seg.d, seg.r, Vector3(40, 7, 8))
		for k in [-1, 1]:
			mb.obox(M.cliff_dark, p + seg.r * (k * 13.0) + Vector3(0, 2.0, 0) + seg.d * 3.0, seg.d, seg.r, Vector3(18, 16, 8))
	mb.obox(M.moss, p + Vector3(0, hgt + 0.95, 0), seg.d, seg.r, Vector3(9.4, 0.2, 2.0), Color.WHITE, 1)


func _parapet(seg: Dictionary, mb: MB, side_x: float, s0: float, s1: float, mat: Material, cap: Material) -> void:
	var s := s0
	while s < s1 - 1.0:
		var e := minf(s + 2.6, s1)
		var ym := ground_y(seg, (s + e) * 0.5)
		var pc: Vector3 = seg.o + seg.d * ((s + e) * 0.5) + seg.r * side_x
		pc.y = ym + 0.4
		mb.obox(mat, pc, seg.d, seg.r, Vector3(0.7, 0.9 + (0.0 if rng.randf() < 0.8 else -0.4), e - s - 0.1))
		if rng.randf() < 0.5:
			mb.obox(cap, pc + Vector3(0, 0.47, 0), seg.d, seg.r, Vector3(0.76, 0.08, e - s - 0.1), Color.WHITE, 1)
		s = e
		# pilastro ogni tanto
		if rng.randf() < 0.22:
			var pp: Vector3 = seg.o + seg.d * s + seg.r * side_x
			pp.y = ground_y(seg, s) + 0.85
			mb.obox(mat, pp, seg.d, seg.r, Vector3(1.0, 1.7, 1.0))
			mb.obox(mat, pp + Vector3(0, 0.95, 0), seg.d, seg.r, Vector3(1.15, 0.25, 1.15))


func _gaps_in(seg: Dictionary, s: float, margin := 1.0) -> bool:
	for o in seg.obs:
		if (o.type == "gap" or o.type == "narrow") and s > o.s0 - margin and s < o.s1 + margin:
			return true
	return false


func _build_forest(seg: Dictionary, mb: MB) -> void:
	var s0: float = PAD if not seg.first else -10.0
	var s1: float = seg.len - PAD
	for sp in _solid_spans(seg, s0, s1):
		_deck(seg, mb, M.stone, M.wall, sp[0], sp[1], 2.4, sp[2])
		if sp[2] == 7:
			for side in [-1, 1]:
				_parapet(seg, mb, side * (W * 0.5 + 0.35), sp[0] + 0.5, sp[1] - 0.5, M.wall, M.moss)
	# piloni dell'antica strada rialzata
	var s := s0 + 6.0
	while s < s1:
		if not _gaps_in(seg, s, 2.0):
			var p := pos(seg, s, 0.0, -2.4)
			mb.obox(M.wall, p + Vector3(0, -6.0, 0), seg.d, seg.r, Vector3(W * 0.7, 12.0, 2.4), Color(0.85, 0.9, 0.9), 4 | 8 | 16 | 32)
		s += 14.0


func _build_mountain(seg: Dictionary, mb: MB) -> void:
	var s0: float = PAD if not seg.first else -10.0
	var s1: float = seg.len - PAD
	# la parete di roccia sta dal lato della prossima curva? no: dal lato opposto al vuoto, alternato
	var wall_side = -1.0 if seg.h != 2 else 1.0
	for sp in _solid_spans(seg, s0, s1):
		_deck(seg, mb, M.stone_warm, M.cliff, sp[0], sp[1], 3.0, sp[2])
		if sp[2] == 7:
			_parapet(seg, mb, -wall_side * (W * 0.5 + 0.35), sp[0] + 0.5, sp[1] - 0.5, M.wall, M.moss)
	# parete di roccia alta a tratti
	var s := s0
	while s < s1:
		var e := minf(s + rng.randf_range(6.0, 12.0), s1)
		var hgt := rng.randf_range(9.0, 22.0)
		var c := pos(seg, (s + e) * 0.5, wall_side * (W * 0.5 + 2.2), hgt * 0.5 - 3.0)
		mb.obox(M.cliff, c, seg.d, seg.r, Vector3(3.6 + rng.randf() * 2.0, hgt, e - s + 0.3))
		if rng.randf() < 0.4:
			mb.obox(M.moss, c + Vector3(0, hgt * 0.5, 0), seg.d, seg.r, Vector3(4.0, 0.4, e - s), Color.WHITE, 1)
		s = e
	# massi caduti ai piedi della parete
	for k in int(seg.len / 25.0):
		var rs := rng.randf_range(s0 + 4, s1 - 4)
		if _gaps_in(seg, rs, 2.0):
			continue
		var c2 := pos(seg, rs, wall_side * (W * 0.5 + 0.1), 0.4)
		mb.obox(M.cliff, c2, seg.d.rotated(Vector3.UP, rng.randf()), seg.r.rotated(Vector3.UP, rng.randf()), Vector3(1.2, 0.9, 1.1))
	# pali con stendardi sul lato del vuoto
	s = s0 + 8.0
	while s < s1 - 4.0:
		if not _gaps_in(seg, s, 1.5):
			var base := pos(seg, s, -wall_side * (W * 0.5 + 0.35), 0.8)
			mb.cyl(M.bark, base, base + Vector3(0, 4.2, 0), 0.12, 5)
			mb.obox(M.banner, base + Vector3(0, 3.9, 0), seg.d, seg.r, Vector3(0.3, 0.25, 0.3))
			if not seg.has("flags"):
				seg.flags = []
			seg.flags.append(base + Vector3(0, 3.9, 0))
		s += rng.randf_range(16.0, 26.0)
	# il fianco di montagna sotto il sentiero
	var mid: Vector3 = pos(seg, seg.len * 0.5, wall_side * 1.0, -10.0)
	mb.obox(M.cliff, mid, seg.d, seg.r, Vector3(W * 0.8, 14.0, seg.len - PAD * 2 - 0.5), Color(0.85, 0.9, 0.95), 16 | 32)


func _build_cave(seg: Dictionary, mb: MB) -> void:
	var s0: float = PAD if not seg.first else -10.0
	var s1: float = seg.len - PAD
	for sp in _solid_spans(seg, s0, s1):
		_deck(seg, mb, M.cave, M.wall_dark, sp[0], sp[1], 1.6, sp[2])
	# pilastrini con le rune ai bordi
	var s := s0 + 2.0
	while s < s1 - 1.0:
		if not _gaps_in(seg, s, 1.0):
			for side in [-1, 1]:
				var p := pos(seg, s, side * (W * 0.5 + 0.3), 0.55)
				mb.obox(M.wall_dark, p, seg.d, seg.r, Vector3(0.7, 1.1, 0.7))
		s += 5.0
	# parete sinistra con le nicchie (le statue sono quinte) e soffitto con stalattiti
	var lx := -(W * 0.5 + 7.0)
	s = s0
	while s < s1:
		var e := minf(s + 9.0, s1)
		var c := pos(seg, (s + e) * 0.5, lx - 2.0, 6.0)
		mb.obox(M.cliff_dark, c, seg.d, seg.r, Vector3(4.0, 20.0, e - s + 0.2))
		# arco della nicchia
		mb.obox(M.wall_dark, pos(seg, s, lx + 0.2, 4.5), seg.d, seg.r, Vector3(1.4, 11.0, 1.2))
		s = e
	# soffitto largo (il bordo resta nella nebbia) e tante stalattiti
	var cy := 14.0
	var cc := pos(seg, (s0 + s1) * 0.5, 10.0, cy)
	mb.obox(M.ceiling, cc, seg.d, seg.r, Vector3(110.0, 2.0, s1 - s0 + 0.2), Color.WHITE, 2)
	for k in int((s1 - s0) / 1.6):
		var rs := rng.randf_range(s0, s1)
		var rx := rng.randf_range(-22.0, 30.0)
		var top := pos(seg, rs, rx, cy - 1.0)
		var ln := rng.randf_range(2.0, 7.5) * (0.6 if absf(rx) < 4.0 else 1.0)
		mb.cone(M.stal, top, top + Vector3(0, -ln, 0), rng.randf_range(0.5, 1.6), 6)
	# scogli bassi nel lago a destra (sopra ci vanno i cristalli dipinti)
	for k in int(seg.len / 22.0):
		var rs2 := rng.randf_range(s0, s1)
		var p2 := pos(seg, rs2, rng.randf_range(10.0, 30.0), -4.9)
		mb.obox(M.cave, p2, seg.d.rotated(Vector3.UP, rng.randf()), seg.r.rotated(Vector3.UP, rng.randf()), Vector3(rng.randf_range(3.0, 6.0), 1.0, rng.randf_range(3.0, 6.0)))
	# arcate dell'antico ponte sul lago, lontano a destra (come nel concept)
	var sa := s0
	while sa < s1:
		var pa := pos(seg, sa, 46.0, -5.0)
		mb.obox(M.wall_dark, pa + Vector3(0, 6.0, 0), seg.d, seg.r, Vector3(3.0, 12.0, 2.5))
		var pb := pos(seg, minf(sa + 12.0, s1), 46.0, -5.0)
		mb.obox(M.wall_dark, (pa + pb) * 0.5 + Vector3(0, 12.5, 0), seg.d, seg.r, Vector3(3.0, 2.0, 12.0))
		sa += 12.0


func _build_bridge(seg: Dictionary, mb: MB) -> void:
	var s0: float = PAD if not seg.first else -10.0
	var s1: float = seg.len - PAD
	for sp in _solid_spans(seg, s0, s1):
		_deck(seg, mb, M.planks, M.wood, sp[0], sp[1], 0.25, sp[2])
	# travi sotto le assi e corrimano di corda tra pali
	var s := s0
	var prev := {}
	while s <= s1 + 0.01:
		for side in [-1, 1]:
			var base := pos(seg, s, side * (W * 0.5 + 0.15), 0.0)
			mb.obox(M.wood, base + Vector3(0, 0.55, 0), seg.d, seg.r, Vector3(0.28, 1.3, 0.28))
			if prev.has(side):
				var a: Vector3 = prev[side]
				mb.cyl(M.rope, a + Vector3(0, 1.0, 0), base + Vector3(0, 1.0, 0), 0.06, 4)
				mb.cyl(M.rope, a + Vector3(0, 0.55, 0), base + Vector3(0, 0.55, 0), 0.04, 4)
				mb.cyl(M.rope, a + Vector3(0, -0.15, 0), base + Vector3(0, -0.15, 0), 0.05, 4)
			prev[side] = base
		s += 4.0
	# ancoraggi grossi all'inizio e alla fine
	for ss in [s0, s1]:
		for side in [-1, 1]:
			var p := pos(seg, ss, side * (W * 0.5 + 0.4), 0.0)
			mb.obox(M.wood, p + Vector3(0, 0.7, 0), seg.d, seg.r, Vector3(0.6, 2.2, 0.6))
			mb.obox(M.moss, p + Vector3(0, 1.85, 0), seg.d, seg.r, Vector3(0.66, 0.12, 0.66), Color.WHITE, 1)


## Tende di viti che pendono da una trave (da x0 a x1 sul lato destro del segmento), con foglioline.
func _vines(seg: Dictionary, mb: MB, p: Vector3, x0: float, x1: float, top: float, bottom: float, n: int) -> void:
	for k in n:
		var fx := lerpf(x0, x1, (k + 0.5) / n)
		var b := bottom + (0.15 if k % 3 == 1 else 0.0) + rng.randf_range(-0.05, 0.1)
		var a: Vector3 = p + seg.r * fx + Vector3(0, top, 0)
		var e: Vector3 = p + seg.r * (fx + rng.randf_range(-0.1, 0.1)) + Vector3(0, b, 0)
		mb.cyl(M.vine, a, e, 0.035, 4)
		for j in 3:
			var q := a.lerp(e, (j + 0.6) / 3.0)
			mb.cone(M.leaf, q, q + seg.d * 0.12 + seg.r * (0.12 if j % 2 else -0.12) + Vector3(0, -0.08, 0), 0.07, 3)


func _crate(seg: Dictionary, mb: MB, p: Vector3, size: float, rot: float) -> void:
	var d: Vector3 = seg.d.rotated(Vector3.UP, rot)
	var r: Vector3 = seg.r.rotated(Vector3.UP, rot)
	var c := p + Vector3(0, size * 0.5, 0)
	# corpo leggermente rientrato + coperchio smussato: niente cubo pieno
	mb.obox(M.crate, c, d, r, Vector3(size * 0.94, size * 0.94, size * 0.94))
	mb.obox(M.crate, c + Vector3(0, size * 0.47, 0), d, r, Vector3(size * 0.86, 0.08, size * 0.86))
	# assi orizzontali: righe scure sulle quattro facce
	for j in 3:
		var y := -size * 0.47 + size * 0.94 * (j + 1) / 4.0
		mb.obox(M.crate_edge, c + Vector3(0, y, 0), d, r, Vector3(size * 0.96, 0.03, size * 0.96), Color.WHITE, 4 | 8 | 16 | 32)
	# montanti e staffe di ferro agli angoli
	for k in [-1, 1]:
		for j in [-1, 1]:
			var e: Vector3 = c + r * (k * size * 0.47) + d * (j * size * 0.47)
			mb.obox(M.crate_edge, e, d, r, Vector3(0.12, size * 0.98, 0.12))
			for yy in [-1, 1]:
				mb.obox(M.iron, e + Vector3(0, yy * size * 0.4, 0), d, r, Vector3(0.16, 0.12, 0.16))
	# viti che la avvolgono, con foglioline
	var vy := c + Vector3(0, size * 0.12, 0)
	mb.obox(M.vine, vy, d, r, Vector3(size + 0.04, 0.06, size + 0.04), Color.WHITE, 4 | 8 | 16 | 32)
	mb.obox(M.vine, c + r * (size * 0.2), d, r, Vector3(0.06, size + 0.04, size + 0.04), Color.WHITE, 1 | 4 | 8)
	for k in 6:
		var a3 := TAU * k / 6.0
		var q := vy + (r * cos(a3) + d * sin(a3)) * size * 0.52
		mb.cone(M.leaf, q, q + Vector3(0, 0.1, 0) + (r * cos(a3) + d * sin(a3)) * 0.12, 0.07, 3)


func _build_obstacles(seg: Dictionary, mb: MB) -> void:
	var b: int = seg.biome
	for o in seg.obs:
		var sm: float = (o.s0 + o.s1) * 0.5
		match o.type:
			"hurdle":
				var p := pos(seg, sm, 0.0)
				match b:
					0:
						mb.obox(M.wall, p + Vector3(0, 0.38, 0), seg.d, seg.r, Vector3(W, 0.76, 0.7))
						mb.obox(M.moss, p + Vector3(0, 0.78, 0), seg.d, seg.r, Vector3(W, 0.06, 0.74), Color.WHITE, 1)
					1:
						mb.cyl(M.bark, p + seg.r * -3.4 + Vector3(0, 0.4, 0), p + seg.r * 3.4 + Vector3(0, 0.45, 0), 0.38, 8)
						_card(seg, "ferns", sm, 2.4, 0.3, 1.2)
					2:
						mb.cyl(M.wall_dark, p + seg.r * -3.4 + Vector3(0, 0.38, 0), p + seg.r * 3.4 + Vector3(0, 0.38, 0), 0.38, 8)
					3:
						# tronco muschioso caduto di traverso sul ponte
						mb.cyl(M.bark, p + seg.r * -3.5 + Vector3(0, 0.36, 0), p + seg.r * 3.5 + Vector3(0, 0.4, 0), 0.36, 10)
						mb.obox(M.moss, p + Vector3(0, 0.72, 0), seg.d, seg.r, Vector3(4.0, 0.08, 0.4), Color.WHITE, 1)
						_card(seg, "flowers", sm, -1.4, 0.6, 0.8)
						_card(seg, "ferns", sm, 2.2, 0.5, 0.9)
			"arch":
				var p := pos(seg, sm, 0.0)
				match b:
					0:
						for k in [-1, 1]:
							mb.obox(M.wall, p + seg.r * (k * 3.4) + Vector3(0, 1.5, 0), seg.d, seg.r, Vector3(0.9, 3.0, 0.9))
						mb.obox(M.wall, p + Vector3(0, 2.6, 0), seg.d, seg.r, Vector3(7.6, 0.9, 0.9))
						_vines(seg, mb, p, -2.9, 2.9, 2.15, 1.2, 14)
						mb.obox(M.moss, p + Vector3(0, 3.1, 0), seg.d, seg.r, Vector3(7.8, 0.25, 1.0))
						_card(seg, "flowers", sm, -3.0, 3.1, 1.0)
						_card(seg, "flowers", sm, 2.6, 3.1, 0.9)
					1:
						for k in [-1, 1]:
							mb.cyl(M.bark, p + seg.r * (k * 3.4), p + seg.r * (k * 3.4) + Vector3(0, 2.6, 0), 0.12, 5)
						mb.cyl(M.rope, p + seg.r * -3.4 + Vector3(0, 2.0, 0), p + seg.r * 3.4 + Vector3(0, 2.0, 0), 0.06, 4)
						for k in 7:
							var fx := -3.0 + k
							var fp: Vector3 = p + seg.r * fx + Vector3(0, 1.6, 0)
							mb.obox(M.banner if k % 2 == 0 else M.flag2, fp, seg.d, seg.r, Vector3(0.6, 0.8, 0.06))
					2:
						for k in 9:
							var fx2 := -3.2 + k * 0.8
							var top: Vector3 = p + seg.r * fx2 + Vector3(0, 5.0, 0)
							mb.cone(M.cliff_dark, top, p + seg.r * fx2 + Vector3(0, 1.2 + (k % 3) * 0.15, 0), 0.55, 5)
						mb.obox(M.cliff_dark, p + Vector3(0, 5.4, 0), seg.d, seg.r, Vector3(8.0, 1.2, 1.6))
					3:
						for k in [-1, 1]:
							mb.obox(M.wood, p + seg.r * (k * 3.3) + Vector3(0, 1.4, 0), seg.d, seg.r, Vector3(0.35, 2.8, 0.35))
						# arco di rovi: trave con la tenda di viti
						mb.cyl(M.bark, p + seg.r * -3.6 + Vector3(0, 2.0, 0), p + seg.r * 3.6 + Vector3(0, 2.0, 0), 0.25, 8)
						_vines(seg, mb, p, -3.0, 3.0, 1.9, 1.2, 13)
						_card(seg, "flowers", sm, 3.3, 2.1, 0.8)
			"block":
				for li in 3:
					if not (o.lanes & (1 << li)):
						continue
					var p := pos(seg, sm, LANES[li])
					match b:
						0:
							mb.obox(M.wall, p + Vector3(0, 0.5, 0), seg.d.rotated(Vector3.UP, 0.15), seg.r.rotated(Vector3.UP, 0.15), Vector3(1.4, 1.0, 1.1))
							mb.obox(M.wall, p + Vector3(0.3, 1.2, 0.1), seg.d.rotated(Vector3.UP, -0.3), seg.r.rotated(Vector3.UP, -0.3), Vector3(0.8, 0.5, 0.7))
							mb.obox(M.moss, p + Vector3(0, 1.02, 0), seg.d, seg.r, Vector3(1.3, 0.06, 1.0), Color.WHITE, 1)
						1:
							mb.obox(M.cliff, p + Vector3(0, 0.6, 0), seg.d.rotated(Vector3.UP, 0.5), seg.r.rotated(Vector3.UP, 0.5), Vector3(1.4, 1.2, 1.3))
							mb.obox(M.cliff, p + Vector3(0.2, 1.3, 0), seg.d.rotated(Vector3.UP, 0.1), seg.r.rotated(Vector3.UP, 0.1), Vector3(0.9, 0.6, 0.9))
						2:
							var cm: Material = M.cry[rng.randi() % 4]
							for k in 5:
								var a := k * 1.3
								var tip := p + Vector3(cos(a) * 0.55, 1.7 - k * 0.22, sin(a) * 0.55)
								mb.cone(cm if k % 2 == 0 else M.cry[(k + li) % 4], p + Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2), tip, 0.32, 5)
						3:
							_crate(seg, mb, p, 1.0, 0.15)
							if rng.randf() < 0.5:
								_crate(seg, mb, p + Vector3(0, 1.0, 0), 0.6, -0.4)
							_card(seg, "flowers", sm, LANES[li] + 0.4, 0.95, 0.6)
	# anelli runici
	for rs in seg.rings:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 4.3
		tm.outer_radius = 4.7
		tm.rings = 24
		tm.ring_segments = 4
		ring.mesh = tm
		ring.material_override = Mats.color(Color("fadc82"), 1.0)
		seg.node.add_child(ring)
		var p := pos(seg, rs, 0.0, 2.2)
		ring.transform = Transform3D(Basis.looking_at(seg.d), p) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		var g := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(11, 11)
		g.mesh = q
		g.material_override = Mats.glow(Color(0.98, 0.86, 0.5), 0.55, 1, 0.3)
		seg.node.add_child(g)
		g.transform = Transform3D(Basis.looking_at(seg.d), p)


# ---------------------------------------------------------------------------------------------------------
# Rune (MultiMesh per segmento) e potenziamenti

static var rune_mesh: QuadMesh
static var rune_mat: ShaderMaterial


static func rune_texture() -> ImageTexture:
	# rombo con la spirale, 16x16, come nel concept
	var rows := [
		".......##.......",
		"......#oo#......",
		".....#oiio#.....",
		"....#oi##io#....",
		"...#oi#oo#io#...",
		"..#oi#o##o#io#..",
		".#oi#o#ii#o#io#.",
		"#oi#o#i##i#o#io#",
		"#oi#o#i##i#o#io#",
		".#oi#o#ii#o#io#.",
		"..#oi#o##o#io#..",
		"...#oi#oo#io#...",
		"....#oi##io#....",
		".....#oiio#.....",
		"......#oo#......",
		".......##.......",
	]
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var ch: String = rows[y][x]
			var c := Color(0, 0, 0, 0)
			match ch:
				"#":
					c = Color("e6faff")
				"o":
					c = Color("8ec8ff")
				"i":
					c = Color("aae0ff")
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


func _rune_assets() -> void:
	if rune_mesh != null:
		return
	rune_mesh = QuadMesh.new()
	rune_mesh.size = Vector2(0.8, 0.8)
	rune_mat = ShaderMaterial.new()
	rune_mat.shader = Mats.CARD
	rune_mat.set_shader_parameter("tex", rune_texture())
	rune_mat.set_shader_parameter("emission", 1.0)
	rune_mat.set_shader_parameter("bob", 0.12)
	rune_mat.set_shader_parameter("fog_mul", 0.6)


func _build_runes(seg: Dictionary) -> void:
	if seg.runes.is_empty():
		return
	_rune_assets()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rune_mesh
	mm.instance_count = seg.runes.size()
	for i in seg.runes.size():
		var r: Dictionary = seg.runes[i]
		r.p = pos(seg, r.s, r.x, r.y)
		mm.set_instance_transform(i, Transform3D(Basis(), r.p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = rune_mat
	mi.extra_cull_margin = 3.0
	seg.node.add_child(mi)
	seg.mm = mm


func hide_rune(seg: Dictionary, i: int) -> void:
	if seg.has("mm"):
		seg.mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -999, 0)))


func move_rune(seg: Dictionary, i: int, p: Vector3) -> void:
	if seg.has("mm"):
		seg.mm.set_instance_transform(i, Transform3D(Basis(), p))


static var power_tex := {}


static func power_icon(id: String) -> ImageTexture:
	if power_tex.has(id):
		return power_tex[id]
	var t := Icons.power(id)
	power_tex[id] = t
	return t


func _build_pickups(seg: Dictionary) -> void:
	for p in seg.pickups:
		var n := Node3D.new()
		seg.node.add_child(n)
		n.position = pos(seg, p.s, p.x, p.y)
		var orb := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.2, 2.2)
		orb.mesh = q
		orb.material_override = Mats.glow((G.POWERS[p.type].col as Color), 0.9, 0, 0.4)
		n.add_child(orb)
		var ic := MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(1.1, 1.1)
		ic.mesh = q2
		var m := ShaderMaterial.new()
		m.shader = Mats.CARD
		m.set_shader_parameter("tex", power_icon(p.type))
		m.set_shader_parameter("emission", 1.0)
		m.set_shader_parameter("bob", 0.2)
		m.set_shader_parameter("fog_mul", 0.5)
		ic.material_override = m
		n.add_child(ic)
		p.node = n
		# il bagliore guarda sempre la camera: lo gira il gioco
		orb.set_meta("face", true)


# ---------------------------------------------------------------------------------------------------------
# Quinte dipinte e paesaggio

func _card(seg: Dictionary, name: String, s: float, x: float, y: float, h: float, bob := 0.0, sway := 0.0, fog := 1.0, em := 0.0) -> void:
	var c := Mats.card_node("res://assets/cards/%s.png" % name, h, bob, sway, fog, em)
	seg.node.add_child(c)
	var p: Vector3 = seg.o + seg.d * s + seg.r * x
	p.y = ground_y(seg, clampf(s, 0.0, seg.len)) + y
	c.position = (p * 16.0).round() / 16.0  # sulla griglia di 1/16 m: niente tremolio tra i cartoncini


## Bagliore additivo: fascio di luce (verticale, guarda il sentiero) o pozza di luce a terra.
func _glow(seg: Dictionary, s: float, x: float, y: float, size: Vector2, col: Color, power: float, shape: int, ground := false) -> void:
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	if ground:
		q.orientation = PlaneMesh.FACE_Y
	g.mesh = q
	g.material_override = Mats.glow(col, power, shape, 0.0 if shape == 3 else 0.15)
	seg.node.add_child(g)
	var p: Vector3 = seg.o + seg.d * s + seg.r * x
	p.y = ground_y(seg, clampf(s, 0.0, seg.len)) + y
	if ground:
		g.position = p
	else:
		g.transform = Transform3D(Basis.looking_at(seg.d) * Basis(Vector3.FORWARD, 0.35), p + Vector3(0, size.y * 0.5, 0))


## Fogliame fitto ai bordi del sentiero.
func _edge_foliage(seg: Dictionary, y_in: float, kinds: Array, every: float, both := true) -> void:
	var L: float = seg.len
	var s := PAD + rng.randf_range(0.0, every)
	if seg.first:
		s = 24.0
	while s < L - PAD:
		if not _gaps_in(seg, s, 1.5):
			for side in ([-1, 1] if both else [1]):
				if rng.randf() < 0.75:
					var k: String = kinds[rng.randi() % kinds.size()]
					var h: float = {"ferns": 1.0, "flowers": 0.8, "bush": 1.0, "mushrooms": 0.9, "crystals": 1.1}[k] * rng.randf_range(0.8, 1.3)
					_card(seg, k, s + rng.randf_range(-1.0, 1.0), side * (W * 0.5 + rng.randf_range(0.25, 0.7)), y_in, h, 0.0, 0.08, 1.0, 0.4 if k == "crystals" or k == "mushrooms" else 0.0)
		s += every * rng.randf_range(0.6, 1.4)


func _waterfall(seg: Dictionary, s: float, x: float, top: float, h: float, w: float) -> void:
	# falesia con cascata che guarda il sentiero
	var face: Vector3 = -seg.r * signf(x)
	var base: Vector3 = seg.o + seg.d * s + seg.r * x
	base.y = seg.o.y + top
	var cl := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w * 2.6, h, 10.0)
	cl.mesh = bm
	cl.material_override = Mats.world("res://assets/tex/cliff.png", Vector2(w * 2.6 / 6.0, h / 6.0))
	seg.node.add_child(cl)
	cl.transform = Transform3D(Basis.looking_at(-face), base + Vector3(0, -h * 0.5, 0) - face * 5.0)
	var cap := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(w * 2.8, 1.2, 10.6)
	cap.mesh = bm2
	cap.material_override = Mats.world("res://assets/tex/leaves.png", Vector2(3, 2))
	seg.node.add_child(cap)
	cap.transform = Transform3D(Basis.looking_at(-face), base + Vector3(0, 0.4, 0) - face * 5.0)
	var wf := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	wf.mesh = q
	wf.material_override = Mats.waterfall()
	seg.node.add_child(wf)
	wf.transform = Transform3D(Basis.looking_at(-face), base + Vector3(0, -h * 0.5, 0) + face * 0.15)


func _build_cards(seg: Dictionary) -> void:
	var b: int = seg.biome
	var L: float = seg.len
	var n := int(L / 10.0)
	match b:
		0:
			for k in n:
				var s := rng.randf_range(30.0 if seg.first else 20.0, L - 20.0)
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				if s < 45.0 and side == seg.avoid:
					side = -side
				# alberi vicini sotto la strada rialzata, chiome all'altezza del sentiero
				_card(seg, "tree", s, side * rng.randf_range(7.0, 16.0), rng.randf_range(-13.0, -7.0), rng.randf_range(15.0, 20.0), 0.0, 0.25)
			_edge_foliage(seg, 0.85, ["ferns", "flowers", "bush", "flowers"], 3.5)
			for k in int(L / 30.0):
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				_glow(seg, rng.randf_range(0, L), side * rng.randf_range(4.0, 9.0), -1.0, Vector2(2.2, 14.0), Color(1.0, 0.95, 0.75), 0.35, 3)
			for k in 2:
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				_card(seg, "ruin", rng.randf_range(0, L), side * rng.randf_range(55.0, 110.0), rng.randf_range(-30.0, -15.0), rng.randf_range(45.0, 70.0))
			if rng.randf() < 0.8:
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				_card(seg, "island", rng.randf_range(0, L), side * rng.randf_range(40.0, 90.0), rng.randf_range(25.0, 45.0), rng.randf_range(12.0, 20.0), 1.5)
			if rng.randf() < 0.7:
				var side2: float = -seg.avoid if seg.avoid != 0.0 else (-1.0 if rng.randf() < 0.5 else 1.0)
				_waterfall(seg, rng.randf_range(10, L - 10), side2 * rng.randf_range(26.0, 40.0), rng.randf_range(-2.0, 6.0), 40.0, 5.0)
		1:
			var wall_side = -1.0 if seg.h != 2 else 1.0
			_edge_foliage(seg, 0.0, ["ferns", "flowers"], 4.5)
			for k in int(L / 18.0):
				var s := rng.randf_range(0, L)
				_card(seg, "pine", s, wall_side * rng.randf_range(10.0, 14.0), rng.randf_range(18.0, 24.0), rng.randf_range(5.0, 7.0), 0.0, 0.2)
			for k in 3:
				_card(seg, "spire", rng.randf_range(0, L), -wall_side * rng.randf_range(35.0, 120.0), rng.randf_range(-40.0, -25.0), rng.randf_range(45.0, 75.0))
			if rng.randf() < 0.5:
				_card(seg, "pine", rng.randf_range(0, L), -wall_side * rng.randf_range(16.0, 26.0), rng.randf_range(-8.0, -4.0), 6.0, 0.0, 0.2)
			if rng.randf() < 0.6:
				_card(seg, "island", rng.randf_range(0, L), -wall_side * rng.randf_range(50.0, 100.0), rng.randf_range(10.0, 30.0), 18.0, 1.2)
		2:
			var s := PAD + 4.0
			while s < L - PAD:
				_card(seg, "statue", s, -(W * 0.5 + 6.4), -0.2, 9.0, 0.0, 0.0, 0.8)
				s += 9.0
			for k in int(L / 9.0):
				var s2 := rng.randf_range(0, L)
				var side := -1.0 if rng.randf() < 0.6 else 1.0
				if rng.randf() < 0.5:
					_card(seg, "crystals", s2, side * rng.randf_range(4.2, 7.0), -0.3 if side < 0 else -1.6, rng.randf_range(1.6, 3.2), 0.0, 0.0, 0.7, 0.6)
				else:
					_card(seg, "mushrooms", s2, side * rng.randf_range(4.0, 6.5), -0.2 if side < 0 else -1.5, rng.randf_range(1.2, 2.4), 0.0, 0.0, 0.7, 0.5)
			_edge_foliage(seg, 0.0, ["mushrooms", "ferns", "crystals", "flowers"], 3.0)
			var cols := [Color("ff9ad0"), Color("8ec8ff"), Color("b49aff"), Color("96f0dc")]
			var mbc := MB.new()
			for k in int(L / 7.0):
				var s3 := rng.randf_range(PAD, L - PAD)
				var side3 := -1.0 if rng.randf() < 0.55 else 1.0
				var x3 := side3 * rng.randf_range(4.6, 6.5)
				var ci := rng.randi() % 4
				var base3: Vector3 = seg.o + seg.d * s3 + seg.r * x3
				base3.y = ground_y(seg, s3) + (0.0 if side3 < 0 else -1.3)
				for j in rng.randi_range(3, 6):
					var a3 := rng.randf() * TAU
					var hh := rng.randf_range(0.6, 2.0)
					mbc.cone(M.cry[(ci + (1 if j % 3 == 2 else 0)) % 4], base3 + Vector3(cos(a3), 0, sin(a3)) * 0.25, base3 + Vector3(cos(a3) * 0.6, hh, sin(a3) * 0.6), rng.randf_range(0.15, 0.32), 5)
				_glow(seg, s3, x3, (0.05 if side3 < 0 else -1.25), Vector2(4.0, 4.0), cols[ci], 0.45, 0, true)
				_glow(seg, s3, x3, (1.0 if side3 < 0 else -0.3), Vector2(2.0, 2.4), cols[ci], 0.35, 0)
			var mci := MeshInstance3D.new()
			mci.mesh = mbc.commit()
			seg.node.add_child(mci)
			# lago: ninfee, cristalli sugli scogli con il loro riflesso, pozze di luce calda
			for k in int(L / 6.0):
				_card(seg, "lilypads", rng.randf_range(0, L), rng.randf_range(4.5, 22.0), -1.35, rng.randf_range(0.5, 1.0))
			for k in int(L / 14.0):
				var s4 := rng.randf_range(0, L)
				var x4 := rng.randf_range(10.0, 30.0)
				var h4 := rng.randf_range(2.5, 5.0)
				_card(seg, "crystals", s4, x4, -1.4, h4, 0.0, 0.0, 0.9, 0.6)
				var refl := Mats.card_node("res://assets/cards/crystals.png", h4, 0.0, 0.0, 1.0, 0.2)
				refl.scale = Vector3(1, -0.7, 1)
				(refl.material_override as ShaderMaterial).set_shader_parameter("tint", Color(0.55, 0.85, 0.9))
				seg.node.add_child(refl)
				refl.position = pos(seg, s4, x4, -1.45)
			for k in int(L / 25.0):
				_glow(seg, rng.randf_range(0, L), rng.randf_range(-3.0, 3.0), 0.03, Vector2(5.0, 5.0), Color(1.0, 0.86, 0.6), 0.3, 0, true)
			for k in int(L / 20.0):
				_glow(seg, rng.randf_range(0, L), rng.randf_range(-6.0, 12.0), -1.0, Vector2(3.0, 16.0), Color(0.75, 1.0, 0.95), 0.3, 3)
		3:
			for k in 3:
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				_card(seg, "bigisland", rng.randf_range(0, L), side * rng.randf_range(45.0, 120.0), rng.randf_range(-25.0, 25.0), rng.randf_range(35.0, 60.0), 2.0)
			for k in 4:
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				_card(seg, "island", rng.randf_range(0, L), side * rng.randf_range(18.0, 70.0), rng.randf_range(-18.0, 15.0), rng.randf_range(8.0, 16.0), 1.5)
			for k in 4:
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				_card(seg, "island", rng.randf_range(0, L), side * rng.randf_range(10.0, 26.0), rng.randf_range(-14.0, -4.0), rng.randf_range(5.0, 9.0), 1.0)
			# l'isola della piazzola: alberelli, felci e fiori sopra
			_card(seg, "bush", L - 1.0, PAD - 0.5, 0.0, 1.2)
			_card(seg, "ferns", L + 1.5, PAD - 0.6, 0.0, 1.0)
			_card(seg, "flowers", L - 2.0, -PAD + 0.5, 0.0, 0.8)
			_card(seg, "tree", L + 1.5, -PAD + 0.8, -0.2, 6.0, 0.0, 0.2)
	if seg.has("flags"):
		for fp in seg.flags:
			var f := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(0.6, 2.4)
			pm.subdivide_depth = 6
			pm.orientation = PlaneMesh.FACE_Z
			pm.center_offset = Vector3(0, -1.2, 0)
			f.mesh = pm
			var m := ShaderMaterial.new()
			m.shader = Mats.CLOTH
			m.set_shader_parameter("tex", Mats.flat_tex(Color("f4ead2") if rng.randf() < 0.6 else Color("bacb81")))
			m.set_shader_parameter("flutter", 1.4)
			m.set_shader_parameter("freq", 4.0)
			m.set_shader_parameter("back_dir", Vector3(0, 0, 2.5))
			f.material_override = m
			seg.node.add_child(f)
			# il nastro pende dal palo e il vento lo spinge verso il vuoto
			f.transform = Transform3D(Basis.looking_at(seg.r * (1.0 if seg.h == 2 else -1.0)) * Basis(Vector3.UP, PI), fp)
