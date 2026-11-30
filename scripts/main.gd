extends Node
## Radice: mondo 3D a 480x270 (stretch "viewport", ingrandito a pixel netti), post-processo con la tavolozza,
## interfaccia, input (tastiera, swipe, gamepad), salvataggio, classifica, prove automatiche e screenshot.

var game: Game
var ui: Ui
var screen_vp: SubViewport
var world_vp: SubViewport
var chars_vp: SubViewport
var chars_cam: Camera3D
var chars_mat: ShaderMaterial
var post: TextureRect
var wraith_vp: SubViewport
var wraith_cam: Camera3D
var chars_rect: TextureRect
var wraith_rect: TextureRect
var stable := true
var world_shift := Vector2.ZERO
var hero_canvas := Vector2.ZERO
var strip_started := false
const VW := 480
const VH := 270
const MARGIN := 2   # pixel in più per lato: lo spostamento sub-pixel non scopre mai il bordo
var post_mat: ShaderMaterial
var paused := false
var touch_start := Vector2.ZERO
var touch_on := false
var touch_used := false
var shot_path := ""
var shot_at := -1.0
var shot_taken := false
var quit_after := -1.0
var t_total := 0.0
var bot_runs := 0
var bot_results: Array = []
var test_mode := false
var test_powers := []


func _ready() -> void:
	add_to_group("quality")
	_setup_input()
	# Tre strati a 480x270 (+ margine), ingranditi x2 a pixel netti e composti nel canvas 960x540:
	#  - mondo: camera agganciata ai pixel sui movimenti laterali/verticali, il resto (sub-pixel) sposta l'immagine;
	#  - eroe e spettro: camere fisse rispetto al personaggio (la forma cambia solo con l'animazione), lo strato
	#    va dove il personaggio sta davvero sullo schermo, con lo spostamento sub-pixel.
	var pal: Texture2D = load("res://assets/palette.png")
	# tutta l'immagine finale (strati + interfaccia) vive in screen_vp, 960x540: la finestra la mostra soltanto.
	# Così le catture (screenshot, strisce, fogli) leggono screen_vp e funzionano anche a finestra nascosta.
	var box := SubViewportContainer.new()
	box.size = Vector2(960, 540)
	add_child(box)
	screen_vp = SubViewport.new()
	screen_vp.size = Vector2i(960, 540)
	screen_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen_vp.handle_input_locally = false
	box.add_child(screen_vp)
	world_vp = _vp(false)
	game = Game.new()
	world_vp.add_child(game)
	game.cam.cull_mask = 0xFFFFF & ~(1 << (Hero.LAYER - 1)) & ~(1 << (Wraith.LAYER - 1))
	chars_vp = _vp(true)
	chars_cam = _layer_cam(chars_vp, Hero.LAYER)
	wraith_vp = _vp(true)
	wraith_cam = _layer_cam(wraith_vp, Wraith.LAYER)
	post_mat = ShaderMaterial.new()
	post_mat.shader = preload("res://shaders/post.gdshader")
	post_mat.set_shader_parameter("palette", pal)
	post_mat.set_shader_parameter("pal_size", pal.get_width())
	post = _rect(world_vp, post_mat)
	chars_mat = ShaderMaterial.new()
	chars_mat.shader = preload("res://shaders/chars.gdshader")
	chars_mat.set_shader_parameter("palette", pal)
	chars_mat.set_shader_parameter("pal_size", pal.get_width())
	chars_rect = _rect(chars_vp, chars_mat)
	wraith_rect = _rect(wraith_vp, chars_mat)
	stable = not G.args.has("nostable")
	ui = Ui.new()
	ui.game = game
	screen_vp.add_child(ui)
	ui.play_pressed.connect(_play)
	ui.retry_pressed.connect(_play)
	ui.menu_pressed.connect(_menu)
	ui.resume_pressed.connect(_resume)
	ui.pause_pressed.connect(_pause)
	ui.headstart_pressed.connect(game.use_headstart)
	ui.shop_view.connect(func(on): game.mode = "shop" if on else ("title" if game.mode == "shop" else game.mode))
	ui.skin_preview.connect(func(id): game.hero.build(G.skin_def(id)))
	game.over.connect(_on_over)
	game.biome_changed.connect(func(b): ui.biome_title(b))
	game.power_started.connect(func(id): ui.toast(G.POWERS[id].name + "!", 1.4))
	game.toast.connect(func(t): ui.toast(t))
	apply_quality()
	Sfx.music_for(4)
	if G.nick == "" and OS.has_feature("web"):
		G.nick = Scores.stored_nick()
	# parametri per prove e screenshot
	shot_path = str(G.args.get("shot", ""))
	shot_at = G.arg_f("shot-at", -1.0)
	quit_after = G.arg_f("quit-after", -1.0)
	test_mode = G.args.has("test")
	bot_runs = int(G.arg_f("runs", 1))
	if G.fast:
		Engine.time_scale = G.arg_f("speed", 4.0)
		Engine.physics_ticks_per_second = 60
		Engine.max_physics_steps_per_frame = 16
	if G.args.has("herosheet"):
		_hero_sheet.call_deferred(str(G.args["herosheet"]))
		return
	if G.args.has("cover"):
		ui.cover_mode()
	elif G.args.has("ui"):
		ui.show_screen(str(G.args["ui"]))
	elif G.bot or G.args.has("start") or test_mode:
		_play()


## Salva un'immagine. Sul web (Chrome senza finestra) la manda al server delle catture, che la scrive nel
## progetto: niente finestre sullo schermo di nessuno. Il percorso è relativo alla cartella del progetto.
func save_png(img: Image, rel: String) -> void:
	if OS.has_feature("web"):
		var b64 := Marshalls.raw_to_base64(img.save_png_to_buffer())
		JavaScriptBridge.eval("""fetch('/save?path=%s', {method: 'POST', body: Uint8Array.from(atob('%s'), c => c.charCodeAt(0))})""" % [rel.uri_encode(), b64], true)
		return
	var abs_path := rel if rel.is_absolute_path() else ProjectSettings.globalize_path("res://" + rel)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	img.save_png(abs_path)


func done() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("fetch('/done', {method: 'POST'})", true)
	else:
		get_tree().quit(0)


func _vp(transparent: bool) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(VW + MARGIN * 2, VH + MARGIN * 2)
	v.transparent_bg = transparent
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	return v


func _layer_cam(v: SubViewport, layer: int) -> Camera3D:
	var c := Camera3D.new()
	c.cull_mask = 1 << (layer - 1)
	v.add_child(c)
	c.current = true
	return c


func _rect(v: SubViewport, mat: Material) -> TextureRect:
	var r := TextureRect.new()
	r.texture = v.get_texture()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(v.size) * 2.0
	r.position = Vector2(-MARGIN, -MARGIN) * 2.0
	r.material = mat
	screen_vp.add_child(r)
	return r


## Camera vera dalla camera di base (game.rig): traslazioni laterali e verticali agganciate al pixel alla
## distanza dell'eroe, rotazione morbida. Poi gli strati dei personaggi, ognuno con la sua camera fissa.
func _compose() -> void:
	var base: Transform3D = game.rig.global_transform
	var cam := game.cam
	cam.global_transform = base
	var fov := cam.fov
	var hero_a := game.hero.global_position + Vector3(0, 0.7, 0)
	var wr_a := game.wraith.global_position + Vector3(0, 0.9, 0)
	# posizioni sullo schermo con la camera di base (pixel della viewport del mondo, margine compreso)
	var sh := cam.unproject_position(hero_a)
	var sw := cam.unproject_position(wr_a)
	world_shift = Vector2.ZERO
	if stable:
		var depth := maxf(1.0, (hero_a - base.origin).dot(-base.basis.z))
		var px := 2.0 * depth * tan(deg_to_rad(fov) * 0.5) / float(VH + MARGIN * 2)
		var r := base.basis.x
		var u := base.basis.y
		var a := base.origin.dot(r)
		var b := base.origin.dot(u)
		var da := roundf(a / px) * px - a
		var db := roundf(b / px) * px - b
		var snapped := base
		snapped.origin += r * da + u * db
		cam.global_transform = snapped
		world_shift = Vector2(da / px, -db / px)
	post.position = (Vector2(-MARGIN, -MARGIN) + world_shift) * 2.0
	hero_canvas = (Vector2(-MARGIN, -MARGIN) + sh) * 2.0
	var locked := stable and game.mode in ["run", "dead"]
	for layer in [[chars_cam, chars_rect, game.hero, hero_a, sh], [wraith_cam, wraith_rect, game.wraith, wr_a, sw]]:
		var lc: Camera3D = layer[0]
		var rect: TextureRect = layer[1]
		var who: Node3D = layer[2]
		lc.fov = fov
		lc.near = cam.near
		lc.far = cam.far
		if not locked:
			lc.global_transform = cam.global_transform
			rect.position = post.position
			continue
		# camera fissa rispetto al personaggio, girata come la camera del gioco (solo imbardata)
		var frame := Transform3D(Basis(Vector3.UP, game.cam_yaw), who.global_position)
		var t: Transform3D
		if who == game.hero:
			var eye: Vector3 = frame * Vector3(0.0, 1.95, 3.5)
			t = Transform3D(Basis(), eye).looking_at(frame * Vector3(0.0, 0.45, -9.0), Vector3.UP)
		else:
			# lo spettro: posizione relativa vera a passi di 10 cm, stessa rotazione della camera
			var rel: Vector3 = ((frame.affine_inverse() * base.origin) * 10.0).round() / 10.0
			t = Transform3D(base.basis, frame * rel)
		lc.global_transform = t
		var p0 := lc.unproject_position(layer[3])
		var sp: Vector2 = layer[4]
		rect.position = (Vector2(-MARGIN, -MARGIN) + sp - p0) * 2.0


func apply_quality() -> void:
	post_mat.set_shader_parameter("dither", 0.032 if G.quality == 1 else 0.0)
	post_mat.set_shader_parameter("strength", 1.0 if G.quality == 1 else 0.0)
	game.world.air.amount = 60 if G.quality == 1 else 20


func _setup_input() -> void:
	var keys := {
		"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "jump": [KEY_UP, KEY_W, KEY_SPACE],
		"slide": [KEY_DOWN, KEY_S], "pause": [KEY_P, KEY_ESCAPE], "mute": [KEY_M], "use": [KEY_E],
	}
	var pads := {
		"left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT], "jump": [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP],
		"slide": [JOY_BUTTON_B, JOY_BUTTON_DPAD_DOWN], "pause": [JOY_BUTTON_START], "mute": [], "use": [JOY_BUTTON_Y],
	}
	for act in keys:
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		for k in keys[act]:
			var ke := InputEventKey.new()
			ke.physical_keycode = k
			InputMap.action_add_event(act, ke)
		for jbi in pads[act]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = jbi
			InputMap.action_add_event(act, jb)
	for a in [["left", JOY_AXIS_LEFT_X, -1.0], ["right", JOY_AXIS_LEFT_X, 1.0], ["jump", JOY_AXIS_LEFT_Y, -1.0], ["slide", JOY_AXIS_LEFT_Y, 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[1]
		jm.axis_value = a[2]
		InputMap.action_add_event(a[0], jm)
		InputMap.action_set_deadzone(a[0], 0.55)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("mute"):
		G.muted = not G.muted
		Sfx.apply_volume()
		G.save()
		ui.toast("Audio spento" if G.muted else "Audio acceso", 1.0)
		return
	if e.is_action_pressed("pause"):
		if paused:
			_resume()
		elif game.mode == "run" and game.alive:
			_pause()
		elif ui.current in ["wardrobe", "shop", "options"]:
			ui.skin_preview.emit(G.skin)
			ui.show_screen("title")
		return
	if game.mode == "run" and not paused and game.alive:
		if e.is_action_pressed("left"):
			game.act_left()
		elif e.is_action_pressed("right"):
			game.act_right()
		elif e.is_action_pressed("jump"):
			game.act_jump()
		elif e.is_action_pressed("slide"):
			game.act_slide()
		elif e.is_action_pressed("use"):
			game.use_headstart()
	# swipe
	if e is InputEventScreenTouch:
		if e.pressed:
			touch_start = e.position
			touch_on = true
			touch_used = false
		else:
			touch_on = false
	elif e is InputEventScreenDrag and touch_on and not touch_used:
		var d: Vector2 = e.position - touch_start
		var th := 24.0 * (get_viewport().get_visible_rect().size.x / 480.0) / maxf(1.0, get_window().content_scale_factor)
		if d.length() > 14.0:
			touch_used = true
			if absf(d.x) > absf(d.y):
				if d.x < 0:
					game.act_left()
				else:
					game.act_right()
			elif d.y < 0:
				game.act_jump()
			else:
				game.act_slide()


func _play() -> void:
	paused = false
	get_tree().paused = false
	game.reset(int(G.arg_f("biome", 0)) % 4)
	ui.clear_powers()
	ui.show_screen("hud")
	game.start_run()
	ui.biome_title(game.cur_biome)
	if G.args.has("power"):
		game._start_power(str(G.args["power"]), 60.0)
	G.total_runs += 1


func _pause() -> void:
	if game.mode != "run" or not game.alive:
		return
	paused = true
	game.process_mode = Node.PROCESS_MODE_DISABLED
	ui.show_screen("pause")


func _resume() -> void:
	paused = false
	game.process_mode = Node.PROCESS_MODE_INHERIT
	ui.show_screen("hud")


func _menu() -> void:
	paused = false
	game.process_mode = Node.PROCESS_MODE_INHERIT
	game.reset(0)
	game.mode = "title"
	ui.show_screen("title")
	Sfx.music_for(4)


func _on_over(r: Dictionary) -> void:
	G.bank += r.runes
	var rec: bool = r.score > G.best_score
	if rec:
		G.best_score = r.score
	G.best_dist = maxi(G.best_dist, r.dist)
	G.save()
	Sfx.play("over", 0.8)
	Scores.submit(r.score, r.dist, r.runes, ui)
	if G.bot:
		bot_results.append(r)
		print("CORSA %d: %d m, %d rune, punteggio %d, fine: %s, biomi visti: %d, %s" % [bot_results.size(), r.dist, r.runes, r.score, r.kind, r.biomes, r.stats])
		if bot_results.size() < bot_runs:
			# skin diversa a ogni corsa: prova anche il guardaroba
			G.skin = G.SKINS[bot_results.size() % G.SKINS.size()].id
			_play()
			return
		_bot_report()
		return
	ui.show_over(r, rec)


func _bot_report() -> void:
	var tot := 0
	var biomes := 0
	for r in bot_results:
		tot += r.dist
		biomes = maxi(biomes, r.biomes)
	print("BOT: %d corse, %d m in totale, biomi visti al massimo: %d" % [bot_results.size(), tot, biomes])
	if not shot_path.is_empty() and not shot_taken:
		_shot()
	get_tree().quit(0)


var fps_t := 0.0
var fps_min := 999.0
var fps_sum := 0.0
var fps_n := 0


func _process(delta: float) -> void:
	t_total += delta
	if G.args.has("fps"):
		fps_t += delta
		if fps_t > 2.0:
			fps_t = 0.0
			var f := Engine.get_frames_per_second()
			if t_total > 6.0:
				fps_min = minf(fps_min, f)
				fps_sum += f
				fps_n += 1
			print("FPS %d (min %d, media %.1f) bioma %d, %d m" % [f, fps_min, fps_sum / maxf(1.0, fps_n), game.cur_biome, int(game.dist)])
	_compose()
	if game.mode == "run":
		ui.update_hud(game, delta)
	post_mat.set_shader_parameter("speed_lines", game.speed_lines())
	var vig := 0.0
	if game.mode == "run":
		vig = clampf(1.0 - game.chase_gap / 10.0, 0.0, 0.6)
	post_mat.set_shader_parameter("vignette", vig)
	if test_mode:
		_test_step()
	if G.args.has("strip") and not strip_started and game.mode == "run" and game.run_time >= G.arg_f("strip-at", 1.5):
		strip_started = true
		_strip.call_deferred()
	if G.args.has("stumble") and game.mode == "run" and game.run_time > shot_at - 2.2 and not G.args.has("_stumbled"):
		G.args["_stumbled"] = true
		game.force_stumble()
	if G.args.has("debug") and game.mode == "run" and Engine.get_process_frames() % 30 == 0:
		print("t=%.1f gap=%.1f hero=%s wraith=%s cam=%s" % [game.run_time, game.chase_gap, game.hero.position, game.wraith.position, game.cam.global_position])
	if shot_at >= 0.0 and not shot_taken and not shot_path.is_empty():
		var tt := game.run_time if game.mode == "run" else t_total
		if tt >= shot_at:
			_shot()
			if quit_after < 0.0:
				done()
	if quit_after >= 0.0 and t_total >= quit_after:
		if G.bot and game.mode == "run":
			# fine prova a tempo: chiudi con il riassunto
			bot_results.append({"dist": int(game.dist), "runes": game.runes, "score": game.score(), "kind": "tempo", "biomes": game.biomes_seen.size(), "stats": game.stats})
			print("CORSA %d (a tempo): %d m, %d rune, biomi visti: %d, %s" % [bot_results.size(), int(game.dist), game.runes, game.biomes_seen.size(), game.stats])
			_bot_report()
		get_tree().quit(0)


## Prova dei poteri: ne accende uno ogni 6 s di corsa (dopo i primi 4).
func _test_step() -> void:
	if game.mode != "run" or not game.alive:
		return
	var k := int((game.run_time - 4.0) / 6.0)
	if game.run_time > 4.0 and k < G.POWER_ORDER.size() and not test_powers.has(k):
		test_powers.append(k)
		var id: String = G.POWER_ORDER[k]
		game._start_power(id, 4.0)
		print("PROVA potere: %s a %d m" % [id, int(game.dist)])


func _shot() -> void:
	shot_taken = true
	var img := screen_vp.get_texture().get_image()
	# la finestra può avere qualsiasi grandezza: lo screenshot esce sempre a 1920x1080 (o 960x540 * shot-scale)
	var scale := G.arg_f("shot-scale", 2.0)
	img.resize(int(960 * scale), int(540 * scale), Image.INTERPOLATE_NEAREST)
	save_png(img, shot_path)
	print("screenshot: ", shot_path)


## Foglio dell'eroe (prove dello stile): fotogrammi della corsa da dietro, poi idle, salto, scivolata, planata
## e la skin di fronte. Uso: tools/capture.sh "herosheet=build/eroe.png&mute&fresh" (anche &skin=id, &wraith)
func _hero_sheet(path: String) -> void:
	game.mode = "sheet"
	game.wraith.visible = false
	var hero := game.hero
	var hp := hero.global_position
	if G.args.has("wraith"):
		hero.visible = false
		game.wraith.visible = true
		game.wraith.global_position = hp
		game.wraith.rotation = Vector3.ZERO
		hp += Vector3(0, 0.3, 0)
	var shots := []
	var frames := [["run", 0.0], ["run", 1.05], ["run", 2.1], ["run", 3.15], ["run", 4.2], ["run", 5.25],
		["idle", 0.0], ["jump", 0.0], ["slide", 0.0], ["glide", 0.0], ["idle_front", 0.0], ["run_side", 0.0]]
	for f in frames:
		var st: String = f[0]
		var cam_back := true
		if st == "idle_front":
			st = "idle"
			cam_back = false
		var side := st == "run_side"
		if side:
			st = "run"
		if cam_back and not side:
			game.rig.global_position = hp + Vector3(1.0, 1.5, 2.6)
		elif side:
			game.rig.global_position = hp + Vector3(2.8, 1.0, 0.0)
		else:
			game.rig.global_position = hp + Vector3(0.6, 1.1, -2.6)
		game.rig.look_at(hp + Vector3(0, 0.75, 0))
		game.cam.fov = 40.0
		# lascia assestare molle e sfumature
		for i in 40:
			hero.phase = f[1] - (39 - i) * 0.0
			hero.animate(1.0 / 60.0, st, 12.0 if st == "run" else 0.0, 0.0, 0.5)
			if st == "run":
				hero.phase = f[1]
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := screen_vp.get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var crop := img.get_region(Rect2i(w / 2 - h * 3 / 10, h / 10, h * 6 / 10, h * 8 / 10))
		shots.append(crop)
	var cw: int = shots[0].get_width()
	var ch: int = shots[0].get_height()
	var sheet := Image.create(cw * 6, ch * 2, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, cw, ch), Vector2i((i % 6) * cw, (i / 6) * ch))
	save_png(sheet, path)
	print("foglio eroe: ", path)
	done()


## Fotogrammi consecutivi per controllare la stabilità dei pixel: ritaglio fisso attorno all'eroe e attorno al
## bordo di un muretto. Uso: --start --strip=nome --strip-action=lane|jump|run [--strip-frames=30] [--nostable]
## Uscita: build/strips/<nome>/eroe_NN.png e muro_NN.png (tools/strips.py ne fa GIF e strisce).
func _strip() -> void:
	var name := str(G.args["strip"])
	var act := str(G.args.get("strip-action", "run"))
	var n := int(G.arg_f("strip-frames", 30))
	var dir := "build/strips/%s" % name
	var hc := hero_canvas
	var hero_box := Rect2i(int(hc.x) - 150, int(hc.y) - 170, 300, 260)
	var wall_box := Rect2i(int(hc.x) - 330, int(hc.y) - 90, 180, 180)  # muretto a sinistra, alla distanza dell'eroe
	match act:
		"lane":
			game.act_right()
		"jump":
			game.act_jump()
	for i in n:
		await RenderingServer.frame_post_draw
		var img := screen_vp.get_texture().get_image()
		var k := img.get_width() / 960.0  # la finestra vera: i ritagli restano a risoluzione piena
		var sc := func(r: Rect2i) -> Rect2i: return Rect2i(Vector2i(Vector2(r.position) * k), Vector2i(Vector2(r.size) * k))
		save_png(img.get_region(sc.call(hero_box)), "%s/scena_%02d.png" % [dir, i])
		# solo lo strato dell'eroe, messo dove lo vede il giocatore
		var hl := chars_vp.get_texture().get_image()
		hl.resize(hl.get_width() * 2, hl.get_height() * 2, Image.INTERPOLATE_NEAREST)
		var canvas := Image.create(960, 540, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(1, 1, 1, 1))
		canvas.blend_rect(hl, Rect2i(Vector2i.ZERO, hl.get_size()), Vector2i(chars_rect.position.round()))
		save_png(canvas.get_region(hero_box), "%s/eroe_%02d.png" % [dir, i])
		if i % 6 == 0:
			print("shift mondo ", world_shift, " eroe ", chars_rect.position)
		save_png(img.get_region(sc.call(wall_box)), "%s/muro_%02d.png" % [dir, i])
	print("strip: ", dir)
	done()
