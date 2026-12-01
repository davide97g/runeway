extends Node
## Radice: mondo 3D alla risoluzione vera della finestra (renderer Compatibility, MSAA 2x), interfaccia che si
## adatta (stretch "canvas_items" su 480x270), velo sopra il mondo (spettro vicino, ipervelocità), input
## (tastiera, swipe, gamepad), salvataggio, classifica, prove automatiche e screenshot.

var game: Game
var ui: Ui
var overlay: ColorRect
var overlay_mat: ShaderMaterial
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
	process_priority = -100
	add_to_group("quality")
	get_viewport().size_changed.connect(_res_scale)
	_setup_input()
	Icons.setup(self)
	game = Game.new()
	add_child(game)
	var ol := CanvasLayer.new()
	ol.layer = 1
	add_child(ol)
	overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_mat = ShaderMaterial.new()
	overlay_mat.shader = preload("res://shaders/overlay.gdshader")
	overlay.material = overlay_mat
	ol.add_child(overlay)
	ui = Ui.new()
	ui.game = game
	add_child(ui)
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


## Tetto ai pixel del 3D: su uno schermo Retina il canvas arriva a 7 milioni di pixel e con MSAA la GPU
## non ce la fa (scatti fino a 67 ms nel Chrome di Davide). Il 3D si disegna al massimo a ~2,2 milioni di
## pixel (1920x1080 circa) e si ingrandisce; l'interfaccia resta a piena risoluzione.
const MAX_3D_PX := 2_200_000.0


func _res_scale() -> void:
	var vp := get_viewport()
	var sz := Vector2(vp.get_visible_rect().size) * vp.get_final_transform().get_scale()
	var px := maxf(1.0, sz.x * sz.y)
	var cap := clampf(sqrt(MAX_3D_PX / px), 0.4, 1.0)
	vp.scaling_3d_scale = cap * (1.0 if G.quality == 1 else 0.75)


## Qualità: alta = MSAA 2x, ombre, bagliore, tutta la vita; bassa = niente MSAA né ombre, 3D al 75%,
## meno nuvole, particelle e animaletti.
func apply_quality() -> void:
	var hi := G.quality == 1
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X if hi else Viewport.MSAA_DISABLED
	_res_scale()
	game.world.apply_quality()
	game.track.life = 1.0 if hi else 0.5
	if game.hero.glow:
		game.hero.glow.visible = hi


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
var fps_worst := 0.0


var prof_last := 0
var prof_pending := ""


func _process(delta: float) -> void:
	t_total += delta
	if G.prof:
		# main gira per primo (process_priority): qui si vede il fotogramma prima
		var now := Time.get_ticks_usec()
		var real := (now - prof_last) / 1000.0
		prof_last = now
		var rid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var rcpu := RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
		if prof_pending != "":
			print(prof_pending + " | render cpu dopo %.1f ms" % rcpu)
			prof_pending = ""
		if real > 20.0 and t_total > 1.0:
			prof_pending = ("LENTO %.1f ms (t %.1f, %d m, bioma %d, render cpu %.1f ms, oggetti %d): %s" % [real, t_total, int(game.dist), game.cur_biome, rcpu, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), ", ".join(G.flog)])
		G.flog.clear()
	if G.args.has("fps"):
		fps_worst = maxf(fps_worst, delta)
		fps_t += delta
		if fps_t > 2.0:
			fps_t = 0.0
			var f := Engine.get_frames_per_second()
			if t_total > 6.0:
				fps_min = minf(fps_min, f)
				fps_sum += f
				fps_n += 1
			print("FPS %d (min %d, media %.1f) frame peggiore %.1f ms, lavori in coda %d, bioma %d, %d m" % [f, fps_min, fps_sum / maxf(1.0, fps_n), fps_worst * 1000.0, game.track.jobs.size(), game.cur_biome, int(game.dist)])
			fps_worst = 0.0
	if game.mode == "run":
		ui.update_hud(game, delta)
	overlay_mat.set_shader_parameter("speed_lines", game.speed_lines())
	var vig := 0.0
	if game.mode == "run":
		vig = clampf(1.0 - game.chase_gap / 10.0, 0.0, 0.6)
	overlay_mat.set_shader_parameter("vignette", vig)
	var vs := get_viewport().get_visible_rect().size
	overlay_mat.set_shader_parameter("aspect", vs.x / maxf(1.0, vs.y))
	if test_mode:
		_test_step()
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
	var img := get_viewport().get_texture().get_image()
	# la finestra può avere qualsiasi grandezza: lo screenshot esce sempre a 1920x1080 (o 960x540 * shot-scale)
	var scale := G.arg_f("shot-scale", 2.0)
	if img.get_width() != int(960 * scale):
		img.resize(int(960 * scale), int(540 * scale), Image.INTERPOLATE_LANCZOS)
	save_png(img, shot_path)
	print("screenshot: ", shot_path)


## Foglio dell'eroe (prove dello stile): fotogrammi della corsa da dietro, poi idle, salto, scivolata, planata
## e la skin di fronte. Uso: tools/capture.sh "herosheet=build/eroe.png&mute&fresh" (anche &skin=id, &wraith)
func _hero_sheet(path: String) -> void:
	game.mode = "sheet"
	ui.visible = false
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
	if G.args.has("skins"):
		# tutte le skin di fronte e di tre quarti dietro: &skins
		frames = []
		for sk in G.SKINS:
			frames.append(["idle_front", 0.0, sk.id])
		for k in 5:
			frames.append(["run", k * 1.3, G.SKINS[k + 2].id])
	for f in frames:
		if f.size() > 2:
			hero.build(G.skin_def(f[2]))
		var st: String = f[0]
		var cam_back := true
		if st == "idle_front":
			st = "idle"
			cam_back = false
		var side := st == "run_side"
		if side:
			st = "run"
		if cam_back and not side:
			game.rig.global_position = hp + Vector3(1.6, 2.3, 4.2)
		elif side:
			game.rig.global_position = hp + Vector3(4.4, 1.4, 0.0)
		else:
			game.rig.global_position = hp + Vector3(1.0, 1.6, -4.2)
		game.rig.look_at(hp + Vector3(0, 0.95, 0))
		game.cam.fov = 40.0
		# lascia assestare molle e sfumature
		for i in 40:
			hero.phase = f[1] - (39 - i) * 0.0
			hero.animate(1.0 / 60.0, st, 12.0 if st == "run" else 0.0, 0.0, 0.5)
			if st == "run":
				hero.phase = f[1]
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var crop := img.get_region(Rect2i(w / 2 - h * 3 / 10, h / 10, h * 6 / 10, h * 8 / 10))
		shots.append(crop)
	var cw: int = shots[0].get_width()
	var ch: int = shots[0].get_height()
	var sheet := Image.create(cw * 6, ch * ceili(shots.size() / 6.0), false, Image.FORMAT_RGBA8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, cw, ch), Vector2i((i % 6) * cw, (i / 6) * ch))
	save_png(sheet, path)
	print("foglio eroe: ", path)
	done()
