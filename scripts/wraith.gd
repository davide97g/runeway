class_name Wraith
extends Node3D
## Lo Spettro dei Rovi (dal prototipo runeway-toy): cubetto viola più grosso, denti storti color crema che
## masticano, occhi cattivi, corna di rovo che tremano, braccine che si agitano. Galleggia dietro all'eroe e si
## avvicina quando inciampi: allora allunga le braccine e mastica più forte (reach). La faccia guarda la camera.

const BODY := Vector3(1.05, 0.95, 0.85)
const SIZE := 1.2

var toy: Node3D
var root: Node3D
var jaw: Node3D
var horns: Array[Node3D] = []
var arm_l: Node3D
var arm_r: Node3D
var feet: Array[Node3D] = []
var eyes: Array[Node3D] = []
var shadow: MeshInstance3D
var mist: CPUParticles3D
var t := 0.0
var reach := 0.0   # 0 riposo, 1 braccine tese e morsi
var sq := Kit.Spring.new(160.0, 9.0)
var lunge := Kit.Spring.new(80.0, 9.0)


func _ready() -> void:
	var top := Color("d14be0")
	var bot := Color("7a2bb3")
	var plast := Kit.mat(0.5, 0.22, Color.BLACK, 0.0, 0.0, 0.0, false)
	toy = Node3D.new()
	toy.scale = Vector3.ONE * SIZE
	add_child(toy)
	root = Node3D.new()
	toy.add_child(root)
	Kit.put(root, Kit.rbox(BODY, 0.26, top, bot), Vector3(0, BODY.y * 0.5, 0), plast)
	var face := BODY.z * 0.5 + 0.005
	# occhi a fessura, inclinati: cattivi
	for k in [-1, 1]:
		var e := Kit.put(root, Kit.rbox(Vector3(0.22, 0.16, 0.04), 0.05, Color("bff6ff"), Color("7fd8ea")), Vector3(k * 0.22, BODY.y * 0.66, face), Kit.mat(0.3, 0.00, Color("9ff0ff"), 0.35, 0.0, 0.0, false))
		e.rotation.z = k * 0.28
		eyes.append(e)
	# denti: barra crema con i dentoni storti
	jaw = Node3D.new()
	jaw.position = Vector3(0, BODY.y * 0.36, face + 0.01)
	root.add_child(jaw)
	var cream := Kit.mat(0.45, 0.10, Color.BLACK, 0.0, 0.0, 0.0, false)
	Kit.put(jaw, Kit.rbox(Vector3(0.66, 0.1, 0.06), 0.04, Color("fff6e0"), Color("eadcc0")), Vector3.ZERO, cream)
	for i in 4:
		var x := -0.24 + i * 0.16
		var h := 0.12 + 0.05 * (i % 2)
		var tooth := Kit.put(jaw, Kit.rbox(Vector3(0.1, h, 0.06), 0.03, Color("fff6e0"), Color("eadcc0")), Vector3(x, 0.05 + h * 0.5 * (1 if i % 2 == 0 else -1), 0), cream)
		tooth.rotation.z = (i - 1.5) * 0.12
	# corna di rovo con le spine e una fogliolina
	var thorn := Kit.single(Kit.s_cone(8, 4, 0.9), Color("ff7ac8"), Color("b03a8a"))
	for k in [-1, 1]:
		var hp := Node3D.new()
		hp.position = Vector3(k * 0.3, BODY.y - 0.02, 0)
		root.add_child(hp)
		for j in 4:
			Kit.put(hp, Kit.ball(0.07 - j * 0.012, Color("8e2c7a"), Color("5a1f55")), Vector3(k * j * 0.06, j * 0.08, -j * 0.02), plast)
			if j == 1 or j == 2:
				Kit.put(hp, thorn, Vector3(k * j * 0.06, j * 0.08 + 0.04, -j * 0.02 + 0.03), plast, Vector3(0.6, 0, -k * 0.4)).scale = Vector3(0.025, 0.07, 0.025)
		Kit.put(hp, Kit.ball(0.04, Color("ff7ac8"), Color("d14b9a"), Vector3(1.6, 0.5, 1.0)), Vector3(k * 0.1, 0.1, 0.06), plast).rotation.z = k * 0.6
		horns.append(hp)
	arm_l = Node3D.new()
	arm_l.position = Vector3(-BODY.x * 0.5 - 0.04, BODY.y * 0.5, 0)
	root.add_child(arm_l)
	Kit.put(arm_l, Kit.capsule(0.1, 0.32, top, bot), Vector3(0, -0.1, 0), plast)
	arm_r = Node3D.new()
	arm_r.position = Vector3(BODY.x * 0.5 + 0.04, BODY.y * 0.5, 0)
	root.add_child(arm_r)
	Kit.put(arm_r, Kit.capsule(0.1, 0.32, top, bot), Vector3(0, -0.1, 0), plast)
	for k in [-1, 1]:
		var f := Node3D.new()
		f.position = Vector3(k * 0.26, 0.0, 0)
		root.add_child(f)
		Kit.put(f, Kit.ball(0.13, top, bot, Vector3(1.0, 0.8, 1.1)), Vector3(0, 0.0, 0), plast)
		feet.append(f)
	shadow = Kit.blob(toy, 1.6, 0.35)
	# foglioline e petali viola che si stacca di dosso mentre insegue
	mist = Kit.puffs(Kit.ball(0.05, Color("ff8ad8"), Color("b04ab8"), Vector3(1.0, 0.3, 0.7)), Kit.mat(0.5, 0.2, Color.BLACK, 0.0, 0.0, 0.0, false), 10, 1.0)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = 0.4
	mist.gravity = Vector3(0, -0.8, 0)
	mist.initial_velocity_max = 0.6
	mist.angular_velocity_min = -200
	mist.angular_velocity_max = 200
	mist.particle_flag_rotate_y = true
	mist.scale_amount_curve = Kit.pop_curve()
	mist.position = Vector3(0, 0.9, 0)
	add_child(mist)
	mist.emitting = true


## Morso (inciampo dell'eroe, presa).
func chomp() -> void:
	sq.kick(5.0)
	lunge.kick(6.0)


func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	var speed := 1.0 + reach * 0.8
	# galleggia, mastica, si agita
	root.position.y = 0.25 + sin(t * 3.0) * 0.08
	root.position.z = -lunge.step(reach * 0.15, dt)
	var k := sq.step(sin(t * 7.0 * speed) * 0.04, dt)
	root.scale = Vector3(1.0 - k * 0.5, 1.0 + k, 1.0 - k * 0.5)
	root.rotation.z = sin(t * 2.3) * 0.08
	root.rotation.x = 0.1 + sin(t * 1.7) * 0.05 - reach * 0.12
	jaw.position.y = BODY.y * 0.36 + absf(sin(t * 9.0 * speed)) * (0.05 + reach * 0.03)
	var al := lerpf(-0.6, -1.5, reach)
	arm_l.rotation = Vector3(sin(t * 8.0 * speed) * 1.2 * (1.0 - reach * 0.6) + al, 0, -0.5 + sin(t * 5.0) * 0.3)
	arm_r.rotation = Vector3(-sin(t * 8.0 * speed) * 1.2 * (1.0 - reach * 0.6) + al, 0, 0.5 - sin(t * 5.0) * 0.3)
	for i in horns.size():
		horns[i].rotation.z = sin(t * 11.0 + i * 2.0) * 0.12
	for i in feet.size():
		feet[i].position.z = sin(t * 9.0 + i * PI) * 0.12
		feet[i].position.y = maxf(0.0, cos(t * 9.0 + i * PI)) * 0.08
	for e in eyes:
		e.scale.y = 1.0 if fmod(t, 3.3) > 0.12 else 0.2
	shadow.position.y = 0.02 - root.position.y
	var sh := clampf(1.2 - root.position.y * 0.3, 0.5, 1.0)
	shadow.scale = Vector3(sh, 1, sh)
