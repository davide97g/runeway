class_name Game
extends Node3D
## La corsa: avanti da solo, curve a 90°, corsie, salto, scivolata, rune, potenziamenti, lo spettro alle spalle.

signal over(result: Dictionary)
signal biome_changed(b: int)
signal power_started(id: String)
signal toast(text: String)

const GRAV := 30.0
const JUMP_V := 9.6
const SLIDE_T := 0.8
const LANE_SPEED := 15.0
const CHASE_FAR := 26.0
const CHASE_NEAR := 1.2
const STUMBLE_WINDOW := 8.0

var track: Track
var world: World
var hero: Hero
var wraith: Wraith
var cam: Camera3D
var rig: Node3D            # camera "di base", morbida: main ne ricava la camera vera agganciata ai pixel

var mode := "title"   # title, shop, run, dead
var seg_i := 0
var s := 0.0
var x := 0.0
var lane := 1
var y := 0.0
var vy := 0.0
var air := false
var air_t := 0.0
var slide_t := 0.0
var speed := 10.0
var dist := 0.0
var runes := 0
var alive := true
var pending_turn := 0
var stumble_t := 0.0
var slow_t := 0.0
var chase_gap := 3.0
var powers := {}
var jumps_left := 1
var cam_yaw := 0.0
var hero_yaw := 0.0
var dead_t := 0.0
var death_kind := ""
var run_time := 0.0
var cur_biome := 0
var fall_pos := Vector3.ZERO
var fall_v := Vector3.ZERO
var cam_fov := 60.0
var shake := 0.0
var turn_lean := 0.0
var grace := 0.0
var headstart_offer := 0.0
var stats := {}
var biomes_seen := {}
var title_t := 0.0
var jump_buf := 0.0
var slide_buf := 0.0
var flying: Array = []  # rune attirate dalla calamita: [seg, idx, pos]

# effetti
var trail: CPUParticles3D
var aura: MeshInstance3D
var bubble: MeshInstance3D
var wind: CPUParticles3D
var burst: CPUParticles3D
var sparkle: CPUParticles3D
var pops: Array = []
var look_y := 0.0
var warm_fx := 0

# bot
var bot := false
var bot_pressed_turn := -1


func _ready() -> void:
	world = World.new()
	add_child(world)
	track = Track.new()
	add_child(track)
	hero = Hero.new()
	add_child(hero)
	wraith = Wraith.new()
	add_child(wraith)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.2
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	rig = Node3D.new()
	add_child(rig)
	_make_fx()
	bot = G.bot
	var first_biome := int(G.arg_f("biome", 0)) % 4
	reset(first_biome)
	mode = "title"


func _make_fx() -> void:
	var dot := Kit.ball(0.07, Color.WHITE, Color(0.86, 0.86, 0.92), Vector3.ONE, 8, 5)
	# scia: palline del colore della skin o del potere
	trail = Kit.puffs(dot, Fx.glow_mat(Color.WHITE, 0.6), 40, 0.6)
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.3
	trail.gravity = Vector3(0, 0.4, 0)
	trail.initial_velocity_max = 0.3
	trail.scale_amount_min = 0.6
	trail.scale_amount_max = 1.3
	trail.scale_amount_curve = Kit.pop_curve()
	add_child(trail)
	# calamita: anello azzurro a terra che gira, con le palline in orbita
	aura = MeshInstance3D.new()
	var _pfmg: ArrayMesh = Kit.cached("aura")
	if _pfmg == null:
		var mg := Kit.Merge.new()
		mg.add(Kit.s_torus(0.04, 40, 4), Kit.xf(Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 2.1), Color("c8f0ff"), Color("5ab8ff"), null)
		for k in 6:
			var a := TAU * k / 6.0
			mg.ball(Kit.xf(Vector3(cos(a), 0.15, sin(a)) * 2.1, Vector3.ZERO, Vector3.ONE * 0.13), Color("ffffff"), Color("8ad8ff"), null, 8, 5)
		_pfmg = Kit.store("aura", mg)
	aura.mesh = _pfmg
	aura.material_override = Kit.m({"rough": 0.3, "rim": 0.2, "glow": 0.9, "fade": false})
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.visible = false
	add_child(aura)
	# invincibilità: bolla di sapone dorata
	bubble = MeshInstance3D.new()
	bubble.mesh = Kit.ball(1.25, Color.WHITE, Color.WHITE, Vector3.ONE, 24, 14)
	bubble.material_override = Fx.bubble_mat(Color(0.98, 0.9, 0.55))
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.visible = false
	add_child(bubble)
	# ipervelocità: righe di vento che arrivano addosso
	wind = Kit.puffs(Kit.capsule(0.025, 1.2, Color.WHITE, Color(0.9, 1.0, 0.97)), Fx.glow_mat(Color(0.92, 1.0, 0.97), 0.8), 50, 0.35)
	wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind.emission_box_extents = Vector3(5, 3, 1)
	wind.gravity = Vector3.ZERO
	wind.particle_flag_align_y = true
	add_child(wind)
	# esplosione di palline colorate (potere preso, ostacolo rotto, inciampo)
	burst = Kit.puffs(Kit.ball(0.1, Color.WHITE, Color(0.86, 0.86, 0.92), Vector3.ONE, 8, 5), Fx.glow_mat(Color.WHITE), 24, 0.6)
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.5
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 6.0
	burst.gravity = Vector3(0, -6, 0)
	burst.scale_amount_curve = Kit.pop_curve()
	add_child(burst)
	# runa presa: scintille azzurre e la runa che si gonfia e sparisce (pop)
	sparkle = Kit.puffs(Kit.ball(0.06, Color("e6fbff"), Color("8fdcff"), Vector3.ONE, 6, 4), Fx.glow_mat(Color("9fe6ff"), 2.0), 14, 0.5)
	sparkle.one_shot = true
	sparkle.explosiveness = 1.0
	sparkle.spread = 180.0
	sparkle.initial_velocity_min = 2.0
	sparkle.initial_velocity_max = 3.5
	sparkle.gravity = Vector3(0, -4, 0)
	add_child(sparkle)
	# aura, bolla, scia, vento e scintille si vedono per qualche fotogramma all'avvio (dietro la camera del
	# titolo nulla si nota): così il primo potere preso non fa scatti
	for n in [aura, bubble]:
		n.visible = true
	warm_fx = 10
	var pop_mat := Kit.m({"rough": 0.2, "rim": 0.3, "glow": 0.9, "fade": false})
	for i in 6:
		var pm := MeshInstance3D.new()
		pm.mesh = Props.rune()
		pm.material_override = pop_mat
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pm.visible = false
		add_child(pm)
		pops.append({"n": pm, "t": 1.0})


func _pop_rune(p: Vector3) -> void:
	var best: Dictionary = pops[0]
	for q in pops:
		if q.t > best.t:
			best = q
	best.t = 0.0
	var n: MeshInstance3D = best.n
	n.global_position = p
	n.rotation = Vector3(0, cam_yaw, 0)
	n.visible = true
	sparkle.global_position = p
	sparkle.restart()
	sparkle.emitting = true


func _pops(delta: float) -> void:
	for q in pops:
		if q.t >= 1.0:
			continue
		q.t += delta / 0.22
		var n: MeshInstance3D = q.n
		n.scale = Vector3.ONE * (1.25 + q.t * 1.6) * (1.0 - q.t * q.t * 0.8)
		n.position.y += delta * 3.0
		n.rotation.y += delta * 12.0
		if q.t >= 1.0:
			n.visible = false


func reset(first_biome := 0) -> void:
	var sd := int(G.arg_f("seed", randi() % 100000))
	track.setup(sd, first_biome)
	cur_biome = first_biome
	world.set_biome(first_biome, true)
	seg_i = 0
	s = 2.0
	x = 0.0
	lane = 1
	y = 0.0
	vy = 0.0
	air = false
	slide_t = 0.0
	dist = 0.0
	runes = 0
	alive = true
	pending_turn = 0
	stumble_t = 0.0
	slow_t = 0.0
	chase_gap = 3.5
	powers = {}
	jumps_left = 1
	cam_yaw = 0.0
	hero_yaw = 0.0
	dead_t = 0.0
	run_time = 0.0
	grace = 0.0
	flying.clear()
	stats = {"jumps": 0, "slides": 0, "turns": 0, "stumbles": 0, "powers": 0, "lanes": 0}
	biomes_seen = {first_biome: true}
	hero.build(G.skin_def())
	hero.rotation = Vector3.ZERO
	hero.position = track.pos(track.segs[0], s, x)
	wraith.visible = false
	_place_camera_title(0.0, true)


func start_run() -> void:
	mode = "run"
	alive = true
	headstart_offer = 4.0 if G.headstarts > 0 else 0.0
	chase_gap = 3.0
	stumble_t = 2.2   # l'inseguitore parte vicino e poi resta indietro
	wraith.visible = true
	Sfx.music_for(cur_biome)


# ---------------------------------------------------------------------------------------------------------
# Input

func act_left() -> void:
	_side(-1)


func act_right() -> void:
	_side(1)


func _side(dir: int) -> void:
	if mode != "run" or not alive or powers.has("iper"):
		return
	var seg: Dictionary = track.segs[seg_i]
	var rem: float = seg.len - s
	if dir == seg.turn and rem < 15.0 + speed * 0.25 and rem > -Track.PAD:
		pending_turn = dir
		return
	var nl := clampi(lane + dir, 0, 2)
	if nl != lane:
		lane = nl
		stats.lanes += 1
		Sfx.play("swish", 0.5)


func act_jump() -> void:
	if mode != "run" or not alive:
		return
	jump_buf = 0.18


func act_slide() -> void:
	if mode != "run" or not alive:
		return
	slide_buf = 0.18


func use_headstart() -> void:
	if mode == "run" and headstart_offer > 0.0 and G.headstarts > 0:
		G.headstarts -= 1
		G.save()
		headstart_offer = 0.0
		_start_power("iper", 5.0)
		toast.emit("Slancio!")


func _try_jump() -> void:
	if not air or (powers.has("mantello") and jumps_left > 0):
		if air:
			jumps_left -= 1
		else:
			jumps_left = 1
		air = true
		air_t = 0.0
		vy = JUMP_V
		slide_t = 0.0
		stats.jumps += 1
		hero.takeoff()
		Sfx.play("jump", 0.7)
		jump_buf = 0.0


func _try_slide() -> void:
	if air:
		vy = minf(vy, -14.0)  # giù in picchiata, poi scivola
		slide_t = SLIDE_T
	else:
		slide_t = SLIDE_T
	stats.slides += 1
	Sfx.play("slide", 0.6)
	slide_buf = 0.0


# ---------------------------------------------------------------------------------------------------------
# Ciclo

func _physics_process(delta: float) -> void:
	var t1 := Time.get_ticks_usec()
	_phys(delta)
	G.note("fisica", Time.get_ticks_usec() - t1)


func _phys(delta: float) -> void:
	match mode:
		"title", "shop":
			title_t += delta
			hero.animate(delta, "idle", 0.0, 0.0, 0.0)
			_place_camera_title(delta, false)
			world.follow(rig, hero.global_position.y, delta)
		"run":
			if alive:
				_step(delta)
			else:
				_dead_step(delta)
			world.follow(rig, track.ground_y(track.segs[seg_i], clampf(s, 0.0, track.segs[seg_i].len)), delta)
	_pops(delta)
	if warm_fx > 0:
		warm_fx -= 1
		var wp := rig.global_position - rig.global_basis.z * 3.0
		aura.global_position = wp
		bubble.global_position = wp
		for c in G.POWER_ORDER:
			Fx.glow_mat(G.POWERS[c].col, 0.6)
			Fx.glow_mat(G.POWERS[c].col, 0.8)
		if warm_fx == 9:
			for c in G.POWER_ORDER:
				_burst(wp, G.POWERS[c].col)
			trail.emitting = true
			trail.global_position = wp
			wind.emitting = true
		if warm_fx == 0:
			aura.visible = false
			bubble.visible = false
			trail.emitting = false
			wind.emitting = false
	cam.global_transform = rig.global_transform


func _place_camera_title(delta: float, instant: bool) -> void:
	var seg: Dictionary = track.segs[0]
	var hp := track.pos(seg, s, 0.0)
	hero.position = hp
	hero.rotation.y = 0.0
	var close := mode == "shop"
	var a := 0.12 * sin(title_t * 0.2)
	# la camera sta davanti all'eroe (lato -Z) e guarda a +X di lui: l'eroe finisce a destra, il menu a sinistra
	var target: Vector3
	var look: Vector3
	if G.args.has("cover"):
		target = hp + Vector3(0.9, 1.3, -4.4)
		look = hp + Vector3(0.0, 1.45, 0.0)
	elif close:
		target = hp + Vector3(0.9 + a, 1.1, -3.6)
		look = hp + Vector3(1.05, 0.85, 0.0)
	else:
		target = hp + Vector3(1.9 + a * 4.0, 1.35, -6.0)
		look = hp + Vector3(2.6, 1.55, 0.0)
	track.player_d = s
	if instant:
		rig.global_position = target
	else:
		rig.global_position = rig.global_position.lerp(target, minf(1.0, delta * 3.0))
	rig.look_at(look)
	cam.fov = 55.0


func _step(delta: float) -> void:
	run_time += delta
	var seg: Dictionary = track.segs[seg_i]
	if bot:
		_bot_think(seg)
	jump_buf = maxf(0.0, jump_buf - delta)
	slide_buf = maxf(0.0, slide_buf - delta)
	if jump_buf > 0.0:
		_try_jump()
	if slide_buf > 0.0 and not powers.has("iper"):
		_try_slide()
	if headstart_offer > 0.0:
		headstart_offer -= delta
	# poteri
	for id in powers.keys():
		powers[id] -= delta
		if powers[id] <= 0.0:
			powers.erase(id)
			Sfx.play("power_end", 0.6)
			if id == "iper":
				grace = 1.2
				y = maxf(y, 0.0)
	grace = maxf(0.0, grace - delta)
	# velocità
	var v := Track.speed_at(dist)
	if powers.has("iper"):
		v *= 2.3
	if slow_t > 0.0:
		slow_t -= delta
		v *= 0.75
	speed = lerpf(speed, v, minf(1.0, delta * 4.0))
	if G.args.has("freeze"):
		speed = 0.0  # solo per le prove di stabilità: si corre sul posto
	s += speed * delta
	dist += speed * delta
	seg_i -= track.ensure(path_d())
	track.player_d = path_d()
	# curve
	if powers.has("iper") and s >= seg.len - 1.5:
		pending_turn = seg.turn
	if pending_turn != 0 and s >= seg.len - 1.2:
		if pending_turn == seg.turn:
			_do_turn()
			seg = track.segs[seg_i]
		pending_turn = 0
	if s > seg.len + Track.PAD - 0.3:
		_die("fall")
		return
	# corsia
	var tx: float = Track.LANES[lane]
	if powers.has("iper"):
		tx = _bot_safe_lane_x(seg)
	x = move_toward(x, tx, LANE_SPEED * delta)
	# salto e terreno
	var hole := _over_hole(seg, s, x)
	var protected := powers.has("scudo") or powers.has("iper") or grace > 0.0
	if powers.has("iper"):
		# vola basso sopra tutto
		y = lerpf(y, 0.9, minf(1.0, delta * 6.0))
		air = false
		vy = 0.0
	elif air:
		air_t += delta
		var g := GRAV
		if powers.has("mantello") and vy < 0.0 and slide_t <= 0.0:
			g = 9.0
			vy = maxf(vy, -4.5)
		vy -= g * delta
		y += vy * delta
		if y <= 0.0:
			if hole and not protected:
				if y < -0.6:
					_die("fall")
					return
			else:
				y = 0.0
				air = false
				vy = 0.0
				hero.landed()
				G.ev("atterra")
				Sfx.play("land", 0.35)
	else:
		if hole and not protected:
			air = true
			vy = 0.0
			air_t = 0.0
		y = 0.0 if not powers.has("iper") else y
	if slide_t > 0.0:
		slide_t -= delta
	# ostacoli
	for o in seg.obs:
		if o.hit or s < o.s0 - 0.35 or s > o.s1 + 0.35:
			continue
		match o.type:
			"hurdle":
				if y < 0.6:
					_hit(o, true)
			"arch":
				if slide_t <= 0.0 or y > 0.35:
					_hit(o, true)
			"block":
				for li in 3:
					if (o.lanes & (1 << li)) and absf(x - Track.LANES[li]) < 1.15 and y < 1.0:
						_hit(o, false)
						break
		if not alive:
			return
	# rune e potenziamenti
	_collect(seg, delta)
	if seg_i + 1 < track.segs.size():
		_collect(track.segs[seg_i + 1], delta)
	# lo spettro
	stumble_t = maxf(0.0, stumble_t - delta)
	var gap_target := CHASE_NEAR if stumble_t > 0.0 else CHASE_FAR
	chase_gap = move_toward(chase_gap, gap_target, delta * (6.0 if gap_target > chase_gap else 14.0))
	_place_wraith(delta)
	# bioma
	if seg.biome != cur_biome:
		cur_biome = seg.biome
		world.set_biome(cur_biome)
		biomes_seen[cur_biome] = true
		biome_changed.emit(cur_biome)
		# la musica parte un attimo dopo la curva (avviarla costa ~10 ms sul web: non nello stesso fotogramma)
		var b := cur_biome
		get_tree().create_timer(0.3).timeout.connect(func():
			if cur_biome == b and mode == "run":
				var t2 := Time.get_ticks_usec()
				Sfx.music_for(b)
				G.note("music_for", Time.get_ticks_usec() - t2))
	# posa
	var st := "run"
	if air:
		st = "glide" if powers.has("mantello") and vy < 0.0 else "jump"
	elif slide_t > 0.0:
		st = "slide"
	elif slow_t > 0.0:
		st = "stumble"
	turn_lean = lerpf(turn_lean, (tx - x) * 0.3, minf(1.0, delta * 8.0))
	hero.air = y
	hero.cape_on = powers.has("mantello")
	hero.animate(delta, st, speed, turn_lean, air_t)
	var p: Vector3 = track.pos(seg, clampf(s, -Track.PAD, seg.len + Track.PAD), x, y)
	p.y = _ground_at(seg, s) + y
	hero.position = p
	var yaw: float = atan2(-seg.d.x, -seg.d.z)
	hero_yaw = lerp_angle(hero_yaw, yaw, minf(1.0, delta * 14.0))
	hero.rotation.y = hero_yaw
	_effects(delta, p)
	_camera(delta, seg, p)


func path_d() -> float:
	return track.segs[seg_i].d0 + s


func _ground_at(seg: Dictionary, ss: float) -> float:
	if ss > seg.len - Track.PAD:
		return seg.y1
	if ss < Track.PAD and seg_i > 0:
		return seg.o.y
	return track.ground_y(seg, ss)


func _over_hole(seg: Dictionary, ss: float, xx: float) -> bool:
	if absf(xx) > Track.W * 0.5 + 0.2:
		return true
	if ss > seg.len + Track.PAD - 0.3:
		return true
	for o in seg.obs:
		if o.type == "gap" and ss > o.s0 + 0.35 and ss < o.s1 - 0.35:
			return true
		if o.type == "narrow" and ss > o.s0 + 0.35 and ss < o.s1 - 0.35:
			var ok := false
			for li in 3:
				if (o.lanes & (1 << li)) and absf(xx - Track.LANES[li]) < 1.2:
					ok = true
			if not ok:
				return true
	return false


func _do_turn() -> void:
	var seg: Dictionary = track.segs[seg_i]
	var p: Vector3 = seg.o + seg.d * s + seg.r * x
	seg_i += 1
	var nseg: Dictionary = track.segs[seg_i]
	var rel: Vector3 = p - nseg.o
	s = rel.dot(nseg.d)
	x = rel.dot(nseg.r)
	# nella nuova direzione si riparte dalla corsia più vicina
	var best := 1
	for li in 3:
		if absf(Track.LANES[li] - x) < absf(Track.LANES[best] - x):
			best = li
	lane = best
	stats.turns += 1
	G.ev("curva")
	Sfx.play("turn", 0.6)
	turn_lean = float(seg.turn) * 2.0


func _hit(o: Dictionary, deadly: bool) -> void:
	o.hit = true
	var protected := powers.has("scudo") or powers.has("iper") or grace > 0.0
	if protected:
		_burst(hero.position + Vector3(0, 1, 0), Color(0.98, 0.9, 0.55))
		Sfx.play("smash", 0.7)
		shake = 0.25
		return
	if deadly:
		if bot:
			print("urto: %s s0=%.1f s=%.1f y=%.2f slide=%.2f air=%s lane=%d x=%.2f v=%.1f" % [o.type, o.s0, s, y, slide_t, air, lane, x, speed])
		_die("crash")
		return
	# inciampo: lo spettro si avvicina; il secondo inciampo ravvicinato ti fa prendere
	stats.stumbles += 1
	hero.bump()
	wraith.chomp()
	shake = 0.35
	Sfx.play("stumble", 0.8)
	_burst(hero.position + Vector3(0, 0.6, 0), Color("c8c0a8"))
	if stumble_t > 0.0 and run_time > 3.0:
		_die("caught")
		return
	stumble_t = STUMBLE_WINDOW
	slow_t = 0.5
	toast.emit("Lo Spettro si avvicina!")


## Per prove e screenshot: un inciampo finto (lo spettro si avvicina).
func force_stumble() -> void:
	stumble_t = STUMBLE_WINDOW
	slow_t = 0.5
	stats.stumbles += 1
	Sfx.play("stumble", 0.8)


func _die(kind: String) -> void:
	alive = false
	death_kind = kind
	dead_t = 0.0
	fall_pos = hero.position
	var seg: Dictionary = track.segs[seg_i]
	fall_v = seg.d * speed * 0.6
	trail.emitting = false
	wind.emitting = false
	hero.cape_on = false
	if kind != "fall":
		wraith.chomp()
	Sfx.play({"fall": "fall", "crash": "crash", "caught": "caught"}[kind], 0.9)
	shake = 0.5 if kind != "fall" else 0.1


func _dead_step(delta: float) -> void:
	dead_t += delta
	var seg: Dictionary = track.segs[seg_i]
	match death_kind:
		"fall":
			fall_v.y -= GRAV * 0.6 * delta
			fall_pos += fall_v * delta
			hero.position = fall_pos
			hero.animate(delta, "fall", 4.0, 0.0, 1.0)
		"crash", "caught":
			hero.animate(delta, "caught", 0.0, 0.0, 0.0)
			chase_gap = move_toward(chase_gap, 1.2, delta * 8.0)
			wraith.reach = minf(1.0, wraith.reach + delta * 2.0)
			_place_wraith(delta)
	# camera ferma che guarda
	rig.look_at(hero.position + Vector3(0, 0.8, 0))
	_shake(delta)
	if dead_t > 1.6 and mode == "run":
		mode = "dead"
		_finish()


func _finish() -> void:
	var r := {"dist": int(dist), "runes": runes, "score": score(), "time": run_time, "kind": death_kind,
		"biomes": biomes_seen.size(), "stats": stats.duplicate()}
	over.emit(r)


func score() -> int:
	return int(dist) + runes * 10


func _collect(seg: Dictionary, delta: float) -> void:
	var magnet := powers.has("magnete")
	var hp := track.pos(track.segs[seg_i], s, x, y + 0.9)
	for i in seg.runes.size():
		var r: Dictionary = seg.runes[i]
		if r.taken:
			continue
		var ds: float = r.s - s if is_same(seg, track.segs[seg_i]) else r.s + (track.segs[seg_i].len - s)
		if r.get("fly", false):
			r.p = (r.p as Vector3).move_toward(hp, delta * (30.0 + speed))
			track.move_rune(seg, i, r.p)
			if (r.p as Vector3).distance_to(hp) < 0.8:
				_take_rune(seg, i)
			continue
		if magnet and ds > -1.0 and ds < 20.0:
			r.fly = true
			continue
		if not is_same(seg, track.segs[seg_i]):
			continue
		if absf(ds) < 0.9 and absf(r.x - x) < 1.0 and absf(r.y - (y + 0.8)) < 1.25:
			_take_rune(seg, i)
	if not is_same(seg, track.segs[seg_i]):
		return
	for p in seg.pickups:
		if p.taken:
			continue
		if absf(p.s - s) < 1.2 and absf(p.x - x) < 1.3 and y < 2.2:
			p.taken = true
			if is_instance_valid(p.node):
				p.node.queue_free()
			_start_power(p.type, G.power_duration(p.type))


func _take_rune(seg: Dictionary, i: int) -> void:
	var r: Dictionary = seg.runes[i]
	r.taken = true
	_pop_rune(r.p)
	track.hide_rune(seg, i)
	runes += 2 if powers.has("doppio") else 1
	Sfx.play("rune", 0.5)


func _start_power(id: String, dur: float) -> void:
	G.ev("potere " + id)
	powers[id] = dur
	stats.powers += 1
	Sfx.play("power_" + id, 0.9)
	power_started.emit(id)
	_burst(hero.position + Vector3(0, 1, 0), G.POWERS[id].col)
	if id == "mantello":
		jumps_left = 1


func _burst(p: Vector3, c: Color) -> void:
	G.ev("burst")
	burst.global_position = p
	burst.material_override = Fx.glow_mat(c, 0.8)
	burst.restart()
	burst.emitting = true


func _effects(delta: float, p: Vector3) -> void:
	# scia: colore della skin, o del potere attivo
	var any := not powers.is_empty()
	trail.emitting = any or speed > 15.0
	trail.global_position = p + Vector3(0, 0.9, 0)
	var tc: Color = hero.skin.trail
	if any:
		tc = G.POWERS[powers.keys()[-1]].col
	trail.material_override = Fx.glow_mat(tc, 0.6)
	aura.visible = powers.has("magnete")
	if aura.visible:
		aura.global_position = p + Vector3(0, 0.05, 0)
		aura.rotation.y += delta * 2.0
		var k := 1.0 + 0.15 * sin(run_time * 8.0)
		aura.scale = Vector3(k, 1, k)
	bubble.visible = powers.has("scudo") or (grace > 0.0 and fmod(run_time, 0.2) < 0.1)
	if bubble.visible:
		bubble.global_position = p + Vector3(0, 0.95 if slide_t <= 0.0 else 0.55, 0)
		var wob := 1.0 + sin(run_time * 9.0) * 0.03
		bubble.scale = Vector3(wob, 2.0 - wob, wob)
	wind.emitting = powers.has("iper")
	if wind.emitting:
		wind.global_position = cam.global_position - cam.global_basis.z * 3.0
		wind.global_basis = cam.global_basis
		wind.gravity = cam.global_basis.z * 160.0


func speed_lines() -> float:
	if mode != "run":
		return 0.0
	return 1.0 if powers.has("iper") else clampf((speed - 17.0) / 10.0, 0.0, 0.35)


func _camera(delta: float, seg: Dictionary, p: Vector3) -> void:
	# come nel prototipo: dietro e sopra, morbida; alle curve gira con la sua velocità
	var yaw: float = atan2(-seg.d.x, -seg.d.z)
	cam_yaw = lerp_angle(cam_yaw, yaw, minf(1.0, delta * 5.0))
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var base: Vector3 = track.pos(seg, clampf(s, -Track.PAD, seg.len + Track.PAD), x * 0.6, 0.0)
	base.y = lerpf(base.y, p.y, 0.35)
	var want := base - fwd * 4.7 + Vector3(0, 2.35, 0)
	# di lato e avanti segue svelta, in altezza più piano (salti, scale)
	var cur := rig.global_position
	var k := minf(1.0, delta * (9.0 + speed * 0.6))
	var ky := minf(1.0, delta * 5.0)
	if cur.distance_to(want) > 30.0:
		cur = want
		look_y = base.y + 1.05
	rig.global_position = Vector3(lerpf(cur.x, want.x, k), lerpf(cur.y, want.y, ky), lerpf(cur.z, want.z, k))
	look_y = lerpf(look_y, base.y + 1.05, ky)
	rig.look_at(Vector3(base.x, look_y, base.z) + fwd * 8.0)
	var fov_t := 60.0 + (9.0 if powers.has("iper") else 0.0) + clampf((speed - 10.0) * 0.4, 0.0, 5.0)
	cam.fov = lerpf(cam.fov, fov_t, minf(1.0, delta * 4.0))
	_shake(delta)


func _shake(delta: float) -> void:
	if shake > 0.0:
		shake = maxf(0.0, shake - delta)
		rig.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.4


func _place_wraith(delta: float) -> void:
	var d := path_d() - chase_gap
	var i := track.seg_at(d)
	var sg: Dictionary = track.segs[i]
	var ss = clampf(d - sg.d0, -Track.PAD, sg.len + Track.PAD)
	# di lato e un po' più basso quando è vicino: si vede alle spalle senza coprire l'eroe
	var side := -1.0 if x > 0.5 else 1.0
	var near := clampf(1.0 - (chase_gap - CHASE_NEAR) / 6.0, 0.0, 1.0) if alive else 0.3
	var p := track.pos(sg, ss, x + side * 1.6 * near, -0.1 * near)
	wraith.position = wraith.position.lerp(p, minf(1.0, delta * 10.0)) if wraith.position.distance_to(p) < 6.0 else p
	wraith.rotation.y = lerp_angle(wraith.rotation.y, atan2(-sg.d.x, -sg.d.z), minf(1.0, delta * 6.0))
	wraith.visible = chase_gap < CHASE_FAR - 1.0 or not alive
	if alive:
		wraith.reach = lerpf(wraith.reach, 1.0 if chase_gap < 4.0 else 0.0, minf(1.0, delta * 3.0))


# ---------------------------------------------------------------------------------------------------------
# Bot: guarda avanti e preme i tasti come farebbe una persona attenta

func _bot_lane_free(seg: Dictionary, li: int, from: float, to: float) -> bool:
	for o in seg.obs:
		if o.s1 < from or o.s0 > to:
			continue
		if o.type == "block" and (o.lanes & (1 << li)):
			return false
		if o.type == "narrow" and not (o.lanes & (1 << li)):
			return false
	return true


func _bot_safe_lane_x(seg: Dictionary) -> float:
	return Track.LANES[lane]


func _bot_think(seg: Dictionary) -> void:
	var rem: float = seg.len - s
	if headstart_offer > 0.0 and G.headstarts > 0:
		use_headstart()
	# curva
	if rem < 9.0 and pending_turn == 0:
		_side(seg.turn)
	var look := 9.0 + speed * 0.9
	# corsia: evita blocchi e buchi parziali, poi segui rune e potenziamenti
	if not _bot_lane_free(seg, lane, s, s + look):
		var best := -1
		var bd := 99
		for li in 3:
			if _bot_lane_free(seg, li, s, s + look) and absi(li - lane) < bd:
				best = li
				bd = absi(li - lane)
		if best >= 0 and best != lane:
			_side(signi(best - lane))
	else:
		var want := -1
		for p in seg.pickups:
			if not p.taken and p.s > s and p.s - s < look * 1.4:
				want = Track.LANES.find(p.x)
		if want < 0:
			for r in seg.runes:
				if not r.taken and r.s > s + 2.0 and r.s - s < look and r.y < 1.5 and Track.LANES.has(r.x):
					want = Track.LANES.find(r.x)
					break
		if want >= 0 and want != lane and _bot_lane_free(seg, want, s, s + look) and _bot_lane_free(seg, lane + signi(want - lane), s, s + look):
			_side(signi(want - lane))
	# salto / scivolata
	for o in seg.obs:
		var d: float = o.s0 - s
		if d < -0.2 or d > 14.0:
			continue
		match o.type:
			"gap":
				if d < 1.2 + speed * 0.03 and (not air or y < 0.4):
					act_jump()
			"narrow":
				if not (o.lanes & (1 << lane)) and d < 1.2 and not air:
					act_jump()
			"hurdle":
				if d < 0.6 + speed * 0.12 and (not air or y < 0.4):
					act_jump()
			"arch":
				if d < speed * 0.3 and slide_t < 0.25:
					act_slide()
