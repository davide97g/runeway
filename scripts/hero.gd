class_name Hero
extends Node3D
## L'apprendista: cubetto di vinile con la sfumatura della skin, cristallo in testa (in tutte le skin, niente
## cappuccio), occhi incavati, braccine e piedini a salsicciotto, un accessorio piccolo per skin (foglia, cappello
## di stelle, corona di ghiaccio, germoglio, orecchie e coda di volpe, elmo e pennacchio). Dal prototipo
## runeway-toy. Tutto animato a molle: falcata, braccia che pompano, rimbalzo e schiacciamento, cristallo e
## accessorio che ritardano, ciglia, salto con anticipo e atterraggio morbido con lo sbuffo di polvere,
## scivolata, planata col mantellino del vento, inciampo, caduta, presa. Avanti = -Z locale.

const BODY := Vector3(0.78, 0.74, 0.62)
const SIZE := 1.35   # scala del giocattolo (circa 1,5 m con il cristallo)

var skin: Dictionary
var toy: Node3D        # scala del giocattolo
var root: Node3D       # rimbalzo e schiacciamento
var body: Node3D       # inclinazione
var cap: Node3D        # perno a molla del cristallo
var crystal: Node3D
var acc: Node3D        # perno a molla dell'accessorio
var tail: Node3D
var cape: Node3D       # mantellino del vento (potenziamento)
var eyes: Array[Node3D] = []
var arm_l: Node3D
var arm_r: Node3D
var foot_l: Node3D
var foot_r: Node3D
var shadow: MeshInstance3D
var dust: CPUParticles3D
var puff: CPUParticles3D
var glow: OmniLight3D

var state := "idle"    # run, jump, slide, fall, stumble, idle, caught, glide
var t_state := 0.0
var phase := 0.0
var t := 0.0
var blink := 2.0
var air := 0.0         # altezza da terra (la mette il gioco)
var cape_on := false   # mantello del vento attivo (lo mette il gioco)
var lean := 0.0
var vy := 0.0
var last_y := 0.0
var step_acc := 0.0

var sq := Kit.Spring.new(260.0, 14.0)     # schiacciamento (+ allunga, - schiaccia)
var tilt := Kit.Spring.new(90.0, 11.0)
var roll := Kit.Spring.new(110.0, 10.0)
var yaw := Kit.Spring.new(60.0, 9.0)
var cap_lag := Kit.Spring.new(70.0, 6.0)
var cap_side := Kit.Spring.new(60.0, 5.0)
var cry_lag := Kit.Spring.new(50.0, 4.0)
var acc_lag := Kit.Spring.new(45.0, 4.0)
var arms_up := Kit.Spring.new(140.0, 14.0)
var tuck_k := Kit.Spring.new(180.0, 16.0)
var cape_k := Kit.Spring.new(90.0, 8.0)
var cape_flap := Kit.Spring.new(60.0, 5.0)


func _ready() -> void:
	if skin.is_empty():
		build(G.skin_def())


func build(s: Dictionary) -> void:
	skin = s
	for c in get_children():
		remove_child(c)
		c.queue_free()
	eyes.clear()
	tail = null
	var top: Color = s.top
	var bot: Color = s.bot
	var plast := Kit.mat(0.5, 0.20, Color.BLACK, 0.0, 0.0, 0.0, false)
	toy = Node3D.new()
	toy.scale = Vector3.ONE * SIZE
	add_child(toy)
	root = Node3D.new()
	toy.add_child(root)
	body = Node3D.new()
	body.position.y = 0.2
	root.add_child(body)
	# corpo
	Kit.put(body, Kit.rbox(BODY, 0.2, top, bot), Vector3(0, BODY.y * 0.5, 0), plast)
	# occhi incavati: pannelli un filo più scuri, appena fuori dalla faccia davanti (-z)
	var sock_t := bot.darkened(0.06)
	var sock_b := bot.darkened(0.14)
	if s.acc == "cavaliere":
		sock_t = Color("d8b86a")
		sock_b = Color("b8954a")
	for k in [-1, 1]:
		var e := Node3D.new()
		e.position = Vector3(k * 0.17, BODY.y * 0.46, -BODY.z * 0.5 + 0.005)
		body.add_child(e)
		Kit.put(e, Kit.rbox(Vector3(0.17, 0.22, 0.04), 0.06, sock_t, sock_b), Vector3.ZERO, Kit.mat(0.6, 0.00, Color.BLACK, 0.0, 0.0, 0.0, false))
		Kit.put(e, Kit.rbox(Vector3(0.1, 0.13, 0.03), 0.045, Color("4a2a1a"), Color("2e1a12")), Vector3(0, -0.01, -0.012), Kit.mat(0.3, 0.00, Color.BLACK, 0.0, 0.0, 0.0, false))
		Kit.put(e, Kit.ball(0.022, Color.WHITE, Color.WHITE), Vector3(0.022, 0.035, -0.03), Kit.mat(0.2, 0.00, Color.WHITE, 0.6, 0.0, 0.0, false), Vector3.ZERO, false)
		eyes.append(e)
	# boccuccia
	Kit.put(body, Kit.rbox(Vector3(0.08, 0.05, 0.03), 0.02, Color("c4452a"), Color("a33520")), Vector3(0, BODY.y * 0.27, -BODY.z * 0.5 - 0.005), Kit.mat(0.4, 0.00, Color.BLACK, 0.0, 0.0, 0.0, false))
	# perno a molla in cima alla testa: porta il cristallo
	cap = Node3D.new()
	cap.position = Vector3(0, BODY.y, 0)
	body.add_child(cap)
	crystal = Node3D.new()
	crystal.position = Vector3(0, -0.01, 0)
	cap.add_child(crystal)
	var gem: Color = s.gem
	Kit.put(crystal, Kit.rbox(Vector3(0.16, 0.06, 0.16), 0.03, Color("f6c34a"), Color("d99a2a")), Vector3(0, 0.0, 0), plast)
	var gm := Kit.put(crystal, Kit.ball(0.1, gem.lerp(Color.WHITE, 0.75), gem.lerp(Color("8a6aff"), 0.25), Vector3(0.8, 1.5, 0.8), 6, 4), Vector3(0, 0.14, 0), Kit.mat(0.15, 0.22, gem, 1.2, 0.0, 0.0, false))
	gm.rotation.y = 0.4
	# il cristallo fa un po' di luce attorno (si vede soprattutto in caverna)
	glow = OmniLight3D.new()
	glow.light_color = gem.lerp(Color.WHITE, 0.3)
	glow.light_energy = 0.7
	glow.omni_range = 3.2
	glow.position = Vector3(0, 0.25, 0)
	# illumina solo l'eroe (strato 2): toccare per la prima volta un tipo di oggetto nuovo costava una
	# compilazione di shader sul web (scatti da 110-185 ms a metà corsa)
	glow.light_cull_mask = 2
	glow.visible = G.quality == 1 and not G.args.has("noglow")
	crystal.add_child(glow)
	# braccine e piedini
	arm_l = _limb(body, Vector3(-BODY.x * 0.5 - 0.02, BODY.y * 0.48, 0), 0.075, 0.24, top, bot)
	arm_r = _limb(body, Vector3(BODY.x * 0.5 + 0.02, BODY.y * 0.48, 0), 0.075, 0.24, top, bot)
	foot_l = _limb(root, Vector3(-0.17, 0.2, 0), 0.09, 0.22, bot, s.foot)
	foot_r = _limb(root, Vector3(0.17, 0.2, 0), 0.09, 0.22, bot, s.foot)
	acc = Node3D.new()
	acc.position = Vector3(0, BODY.y, 0)
	body.add_child(acc)
	_accessory(s, plast)
	# mantellino del vento: compare col potenziamento e sbatte in planata
	cape = Node3D.new()
	cape.position = Vector3(0, BODY.y * 0.86, BODY.z * 0.5 + 0.02)
	body.add_child(cape)
	Kit.put(cape, Kit.rbox(Vector3(0.7, 0.62, 0.06), 0.05, Color("8ef0c0"), Color("3fbf8a")), Vector3(0, -0.3, 0.02), Kit.mat(0.6, 0.2, Color.BLACK, 0.0, 0.0, 0.0, false))
	Kit.put(cape, Kit.ball(0.06, Color("ffe08a"), Color("e8a83a")), Vector3(0, 0.0, -0.01), plast)
	cape.scale = Vector3.ONE * 0.001
	cape.visible = false
	shadow = Kit.blob(toy, 1.1, 0.4)
	shadow.position.y = 0.02
	# sbuffi di polvere ai piedi (corsa) e sbuffo ad anello all'atterraggio
	var dm := Kit.ball(0.07, Color("fff1e6"), Color("f0d6cc"))
	var dmat := Kit.mat(0.9, 0.00, Color.BLACK, 0.0, 0.0, 0.0, false)
	dust = Kit.puffs(dm, dmat, 16, 0.5)
	dust.direction = Vector3(0, 1, 1)
	dust.spread = 35.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 1.4
	dust.gravity = Vector3(0, -1.0, 0)
	dust.scale_amount_curve = Kit.pop_curve()
	dust.position = Vector3(0, 0.05, 0.25)
	add_child(dust)
	puff = Kit.puffs(dm, dmat, 10, 0.45)
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.direction = Vector3(0, 0.15, 1)
	puff.spread = 180.0
	puff.flatness = 0.85
	puff.initial_velocity_min = 1.6
	puff.initial_velocity_max = 2.6
	puff.damping_min = 3.0
	puff.damping_max = 4.0
	puff.scale_amount_min = 1.2
	puff.scale_amount_max = 2.0
	puff.scale_amount_curve = Kit.pop_curve()
	puff.position = Vector3(0, 0.08, 0)
	add_child(puff)
	_layer(self)


## Tutto l'eroe anche sullo strato 2, l'unico che la luce del cristallo illumina.
func _layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers |= 2
	for c in n.get_children():
		_layer(c)


func _limb(parent: Node3D, p: Vector3, r: float, h: float, top: Color, bot: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = p
	parent.add_child(pivot)
	Kit.put(pivot, Kit.capsule(r, h, top, bot), Vector3(0, -h * 0.5 + r, 0), Kit.mat(0.5, 0.17, Color.BLACK, 0.0, 0.0, 0.0, false))
	return pivot


## Un accessorio piccolo per skin, sopra o attorno alla testa; il cristallo resta sempre.
func _accessory(s: Dictionary, plast: Material) -> void:
	var gloss := Kit.mat(0.25, 0.3, Color.BLACK, 0.0, 0.0, 0.0, false)
	match s.acc:
		"foglia":
			# foglia d'acero rossa appoggiata di lato, col picciolo
			var lf := Node3D.new()
			lf.position = Vector3(-0.2, 0.06, 0.04)
			lf.rotation = Vector3(0.5, 0.3, 0.75)
			lf.scale = Vector3.ONE * 1.5
			acc.add_child(lf)
			var lt := Color("ff5a2a")
			var lb := Color("c8281a")
			for k in 5:
				var a := -PI * 0.5 + (k - 2) * 0.62
				var len := 0.13 if k % 4 == 0 else 0.17
				Kit.put(lf, Kit.ball(0.07, lt, lb, Vector3(0.75, 0.22, 1.7)), Vector3(cos(a), 0, sin(a)) * len * 0.75, plast, Vector3(0, -a + PI * 0.5, 0))
			Kit.put(lf, Kit.ball(0.07, lt, lb, Vector3(1.3, 0.3, 1.3)), Vector3(0, 0.005, -0.02), plast)
			Kit.put(lf, Kit.capsule(0.015, 0.14, Color("a8562a"), Color("7a3a1a")), Vector3(0, 0.0, 0.1), plast, Vector3(PI * 0.5, 0, 0))
		"cappello":
			# cappello a punta blu notte con la stella, inclinato; il cristallo sta in punta
			var h := Node3D.new()
			h.position = Vector3(0.0, 0.0, 0.0)
			h.rotation = Vector3(0.18, 0, -0.12)
			acc.add_child(h)
			Kit.put(h, Kit.ball(0.36, Color("4a4ab0"), Color("2a2a78"), Vector3(1.0, 0.12, 0.9)), Vector3(0, 0.03, 0), plast)
			var cone := Kit.single(Kit.s_cone(14, 7, 0.8), Color("5a5ad0"), Color("2e2e86"))
			var cn := Kit.put(h, cone, Vector3(0, 0.04, 0), plast)
			cn.scale = Vector3(0.22, 0.46, 0.2)
			var star := Node3D.new()
			star.position = Vector3(0, 0.17, -0.17)
			star.rotation.x = 0.35
			h.add_child(star)
			for k in 5:
				var a := TAU * k / 5.0 - PI * 0.5
				Kit.put(star, Kit.ball(0.03, Color("fff07a"), Color("ffc23a"), Vector3(0.7, 1.9, 0.5)), Vector3(cos(a), -sin(a), 0) * 0.035, Kit.mat(0.3, 0.2, Color("ffd24a"), 0.5, 0.0, 0.0, false), Vector3(0, 0, -a - PI * 0.5), false)
			for k in 3:
				Kit.put(h, Kit.ball(0.018, Color("fff07a"), Color("ffc23a")), Vector3(0.12 - k * 0.11, 0.06 + k * 0.1, -0.12 + k * 0.03), Kit.mat(0.3, 0.2, Color("ffd24a"), 0.5, 0.0, 0.0, false), Vector3.ZERO, false)
			cap.position = Vector3(0.06, BODY.y + 0.46, 0.09)
		"ghiaccio":
			# corona di punte di ghiaccio attorno al cristallo
			Kit.put(acc, Kit.single(Kit.s_torus(0.22, 20, 6), Color("ffffff"), Color("cfe6ff")), Vector3(0, 0.02, 0), gloss).scale = Vector3(0.3, 0.3, 0.26)
			var ice := Kit.single(Kit.s_gem(6), Color("f4fdff"), Color("9fd8ff"))
			var im := Kit.mat(0.15, 0.35, Color("b8ecff"), 0.35, 0.0, 0.0, false)
			for k in 7:
				var a := TAU * k / 7.0 + 0.2
				var hh := 0.16 if k % 2 == 0 else 0.25
				var g := Kit.put(acc, ice, Vector3(cos(a) * 0.29, 0.0, sin(a) * 0.25), im)
				g.scale = Vector3(0.05, hh, 0.05)
				g.rotation = Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25)
		"germoglio":
			# germoglio con due foglie e un bocciolo rosso, gonnellina di foglie
			var sp := Node3D.new()
			sp.position = Vector3(0.12, 0.0, 0.1)
			acc.add_child(sp)
			var green := Kit.mat(0.45, 0.2, Color.BLACK, 0.0, 0.0, 0.0, false)
			Kit.put(sp, Kit.capsule(0.018, 0.2, Color("7fcf4a"), Color("4a9a2c")), Vector3(0, 0.08, 0), green)
			for k in [-1, 1]:
				Kit.put(sp, Kit.ball(0.06, Color("9be65a"), Color("4aa82c"), Vector3(1.6, 0.35, 0.8)), Vector3(k * 0.07, 0.17, 0), green, Vector3(0, 0, k * 0.5))
			Kit.put(sp, Kit.ball(0.04, Color("ff6a6a"), Color("d83a4a")), Vector3(0, 0.2, 0), plast)
			for k in 9:
				var a := TAU * k / 9.0
				Kit.put(body, Kit.ball(0.08, Color("7fd04a"), Color("3f8a2a"), Vector3(1.2, 0.5, 0.6)), Vector3(cos(a) * BODY.x * 0.52, 0.06, sin(a) * BODY.z * 0.55), green, Vector3(0, -a + PI * 0.5, 0.5))
		"volpe":
			# orecchie a punta con l'interno crema, musetto e coda di fiamma
			var ear := Kit.single(Kit.s_cone(10, 5, 0.9), Color("ffa24a"), Color("e8642a"))
			var inner := Kit.single(Kit.s_cone(10, 5, 0.9), Color("fff4e0"), Color("ffd8b0"))
			for k in [-1, 1]:
				var e := Node3D.new()
				e.position = Vector3(k * 0.24, -0.02, 0.0)
				e.rotation = Vector3(0, 0, -k * 0.28)
				acc.add_child(e)
				Kit.put(e, ear, Vector3.ZERO, plast).scale = Vector3(0.13, 0.27, 0.09)
				Kit.put(e, inner, Vector3(0, 0.02, -0.04), plast).scale = Vector3(0.08, 0.19, 0.05)
			Kit.put(body, Kit.rbox(Vector3(0.44, 0.16, 0.04), 0.07, Color("fff4e0"), Color("ffe0c0")), Vector3(0, BODY.y * 0.24, -BODY.z * 0.5 - 0.002), Kit.mat(0.5, 0.0, Color.BLACK, 0.0, 0.0, 0.0, false))
			tail = Node3D.new()
			tail.position = Vector3(0, 0.12, BODY.z * 0.5)
			body.add_child(tail)
			for k in 4:
				var c := Color("ffa24a") if k < 3 else Color("fff4e0")
				Kit.put(tail, Kit.ball(0.09 + k * 0.012 - (0.04 if k == 3 else 0.0), c, c.darkened(0.15)), Vector3(0, 0.03 + k * 0.07, 0.08 + k * 0.08), plast)
		"cavaliere":
			# elmo dorato con la visiera e il pennacchio, spallacci
			var gold := Kit.mat(0.3, 0.3, Color.BLACK, 0.0, 0.0, 0.0, false)
			Kit.put(acc, Kit.rbox(Vector3(BODY.x + 0.05, 0.22, BODY.z + 0.05), 0.12, Color("ffe08a"), Color("d8a83a")), Vector3(0, -0.08, 0), gold)
			Kit.put(acc, Kit.rbox(Vector3(BODY.x - 0.08, 0.06, 0.05), 0.025, Color("ffd060"), Color("c8902a")), Vector3(0, -0.2, -BODY.z * 0.5 - 0.02), gold)
			var plume := Node3D.new()
			plume.position = Vector3(0.12, 0.03, 0.12)
			acc.add_child(plume)
			for k in 6:
				var a := k * 0.3
				Kit.put(plume, Kit.ball(0.075 - k * 0.006, Color("ffd84a"), Color("ff9a2a"), Vector3(1.0, 1.0, 1.3)), Vector3(0, 0.06 + sin(a) * 0.16, (1.0 - cos(a)) * 0.34), plast)
			tail = plume
			for ar in [-1, 1]:
				Kit.put(body, Kit.ball(0.11, Color("ffe08a"), Color("d8a83a"), Vector3(1.0, 0.7, 1.0)), Vector3(ar * (BODY.x * 0.5 + 0.02), BODY.y * 0.62, 0), gold)
			cap.position = Vector3(-0.14, BODY.y + 0.03, -0.06)


## Trigger visivi chiamati dal gioco.
func takeoff() -> void:
	sq.kick(-6.0)   # anticipo: si schiaccia e poi scatta
	arms_up.kick(8.0)


func landed() -> void:
	sq.kick(-9.0)
	tilt.kick(2.5)
	puff.restart()


func bump() -> void:
	tilt.kick(-9.0)
	roll.kick(6.0 if randf() < 0.5 else -6.0)
	sq.kick(-6.0)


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


func _pose(dt: float, st: String, speed: float, turn_lean: float, _air_t: float) -> void:
	if dt <= 0.0:
		return
	if st != state:
		if st == "slide":
			sq.kick(-5.0)
			puff.restart()
		elif st == "fall":
			arms_up.kick(10.0)
		elif st == "caught":
			sq.kick(-8.0)
		state = st
		t_state = 0.0
	t_state += dt
	t += dt
	var gy := global_position.y
	vy = lerpf(vy, (gy - last_y) / dt, minf(1.0, dt * 20.0))
	last_y = gy
	lean = lerpf(lean, clampf(turn_lean, -1.5, 1.5), 1.0 - exp(-10.0 * dt))
	var running := st == "run" or st == "stumble"
	phase += dt * (speed * 1.25 + 4.0) if running else dt * 3.0
	var s := sin(phase)
	var c := cos(phase)
	# corpo: rimbalzo a ogni passo, schiacciamento all'appoggio, busto avanti, dondolio laterale
	var bob := absf(s) * 0.09 if running else 0.0
	var sq_target := 0.0
	var tilt_target := -0.16
	var roll_extra := s * 0.07 if running else 0.0
	var yaw_target := s * 0.08 if running else 0.0
	var spin := 0.0
	match st:
		"run":
			sq_target = -cos(phase * 2.0) * 0.05
		"stumble":
			sq_target = -cos(phase * 2.0) * 0.05
			tilt_target = -0.16 - 0.55 * sin(clampf(t_state / 0.5, 0.0, 1.0) * PI)
		"jump":
			sq_target = clampf(vy * 0.03, -0.12, 0.18)
			tilt_target = -0.05
		"glide":
			sq_target = 0.06 + sin(t * 3.0) * 0.03
			tilt_target = -0.32
			roll_extra = sin(t * 2.4) * 0.14
			bob = sin(t * 3.0) * 0.04
		"slide":
			sq_target = -0.42
			tilt_target = 0.35
		"idle":
			sq_target = sin(t * 2.2) * 0.035          # respiro
			tilt_target = 0.0
			yaw_target = sin(t * 0.55) * 0.3 + sin(t * 1.3) * 0.06   # si guarda intorno
			roll_extra = sin(t * 0.9) * 0.05
			bob = maxf(0.0, sin(t * 1.1)) * 0.02
		"fall":
			sq_target = 0.12
			tilt_target = 0.0
			spin = t_state * 4.5
		"caught":
			sq_target = -0.22
			tilt_target = 0.25
			roll_extra = sin(t * 38.0) * 0.05          # trema
	root.position.y = bob
	var k := sq.step(sq_target, dt)
	root.scale = Vector3(1.0 - k * 0.55, 1.0 + k, 1.0 - k * 0.55)
	root.rotation.x = spin
	body.rotation.x = tilt.step(tilt_target, dt)
	body.rotation.z = roll.step(-lean * 0.32 + roll_extra, dt)
	body.rotation.y = yaw.step(yaw_target, dt)
	# braccia: pompano opposte ai piedi; in salto si alzano, in scivolata vanno indietro, in planata si aprono
	var up := arms_up.step(1.0 if st in ["jump", "fall", "caught"] else 0.0, dt)
	var swing := s * 1.1 if running else 0.0
	arm_l.rotation = Vector3(swing - up * 2.4, 0, -0.25 - up * 0.6)
	arm_r.rotation = Vector3(-swing - up * 2.4, 0, 0.25 + up * 0.6)
	match st:
		"slide":
			arm_l.rotation = Vector3(1.2, 0, -0.9)
			arm_r.rotation = Vector3(1.2, 0, 0.9)
		"glide":
			var fl := sin(t * 9.0) * 0.18
			arm_l.rotation = Vector3(-0.3, 0, -1.45 + fl)
			arm_r.rotation = Vector3(-0.3, 0, 1.45 - fl)
		"idle":
			arm_l.rotation = Vector3(sin(t * 1.3) * 0.12, 0, -0.22 - sin(t * 2.2) * 0.05)
			arm_r.rotation = Vector3(-sin(t * 1.3) * 0.12, 0, 0.22 + sin(t * 2.2) * 0.05)
		"fall":
			arm_l.rotation = Vector3(-2.6 + sin(t * 18.0) * 0.5, 0, -0.8)
			arm_r.rotation = Vector3(-2.6 + sin(t * 18.0 + 1.0) * 0.5, 0, 0.8)
		"caught":
			arm_l.rotation = Vector3(-2.2 + sin(t * 30.0) * 0.1, 0, -0.2)
			arm_r.rotation = Vector3(-2.2 - sin(t * 30.0) * 0.1, 0, 0.2)
	# piedi: falcata (avanti/indietro e su), raccolti in aria, a penzoloni in planata
	var tuck := tuck_k.step(0.0 if running or st == "idle" else 1.0, dt)
	var fz := -s * 0.2 if running else 0.0
	var fy := 0.0
	if running:
		fy = maxf(0.0, c) * 0.14
	foot_l.position.z = lerpf(fz, -0.08, tuck)
	foot_r.position.z = lerpf(-fz, -0.08, tuck)
	foot_l.position.y = 0.2 + lerpf(fy, 0.08, tuck)
	foot_r.position.y = 0.2 + lerpf(maxf(0.0, -c) * 0.14 if running else 0.0, 0.08, tuck)
	foot_l.rotation.x = lerpf(-s * 0.6 if running else 0.0, -0.9, tuck)
	foot_r.rotation.x = lerpf(s * 0.6 if running else 0.0, -0.9, tuck)
	if st == "glide" or st == "fall":
		foot_l.rotation.x = sin(t * 7.0) * 0.5
		foot_r.rotation.x = -sin(t * 7.0) * 0.5
	# cristallo e accessorio in ritardo (molle)
	cap.rotation.x = cap_lag.step(0.12 + (bob * 1.2 if running else 0.0) - vy * 0.02, dt)
	cap.rotation.z = cap_side.step(lean * 0.25 + roll_extra * 0.5, dt)
	crystal.rotation.x = cry_lag.step(cap.rotation.x * 1.6, dt)
	crystal.rotation.y += dt * 1.4
	acc.rotation.x = acc_lag.step((bob * 0.8 if running else 0.0) - vy * 0.012, dt) * 0.6
	acc.rotation.z = cap.rotation.z * 0.4
	if tail:
		var wag := sin(t * (9.0 if running else 2.5)) * (0.45 if running else 0.25)
		tail.rotation.y = wag
		tail.rotation.x = -0.15 + acc_lag.x * 1.5 + (sin(phase * 2.0) * 0.12 if running else 0.0)
	# mantellino del vento
	var cape_s := cape_k.step(1.0 if cape_on else 0.0, dt)
	cape.visible = cape_s > 0.02
	cape.scale = Vector3.ONE * maxf(0.001, cape_s)
	if cape.visible:
		var flap := 0.25 + clampf(speed * 0.04, 0.0, 0.7)
		if st == "glide":
			flap = 1.1 + sin(t * 14.0) * 0.25
		cape.rotation.x = cape_flap.step(flap, dt) + sin(t * 11.0) * 0.06
	# ciglia
	blink -= dt
	var eye_s := 1.0
	if blink < 0.11:
		eye_s = 0.12
		if blink < 0.0:
			blink = randf_range(1.8, 4.2)
	if st == "caught" or st == "fall":
		eye_s = 0.3
	for e in eyes:
		e.scale.y = lerpf(e.scale.y, eye_s, minf(1.0, dt * 30.0))
	# ombra: si stringe e sbiadisce quando sale
	shadow.position.y = 0.02 - air / SIZE
	var sh := clampf(1.0 - air * 0.25, 0.35, 1.0)
	shadow.scale = Vector3(sh, 1, sh)
	shadow.visible = st != "fall"
	dust.emitting = running and air < 0.01


func crystal_pos() -> Vector3:
	return crystal.global_position
