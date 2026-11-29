extends Node
## Radice: mondo 3D a 480x270 (stretch "viewport", ingrandito a pixel netti), post-processo con la tavolozza,
## interfaccia, input (tastiera, swipe, gamepad), salvataggio, classifica, prove automatiche e screenshot.

var game: Game
var ui: Ui
var post: ColorRect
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
	game = Game.new()
	add_child(game)
	var pl := CanvasLayer.new()
	pl.layer = 1
	add_child(pl)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = preload("res://shaders/post.gdshader")
	var pal: Texture2D = load("res://assets/palette.png")
	post_mat.set_shader_parameter("palette", pal)
	post_mat.set_shader_parameter("pal_size", pal.get_width())
	post.material = post_mat
	pl.add_child(post)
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
	if G.args.has("ui"):
		ui.show_screen(str(G.args["ui"]))
	elif G.bot or G.args.has("start") or test_mode:
		_play()


func apply_quality() -> void:
	post_mat.set_shader_parameter("dither", 0.045 if G.quality == 1 else 0.0)
	post_mat.set_shader_parameter("strength", 1.0 if G.quality == 1 else 0.0)
	post.visible = G.quality == 1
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


func _process(delta: float) -> void:
	t_total += delta
	if game.mode == "run":
		ui.update_hud(game, delta)
	post_mat.set_shader_parameter("speed_lines", game.speed_lines())
	var vig := 0.0
	if game.mode == "run":
		vig = clampf(1.0 - game.chase_gap / 10.0, 0.0, 0.6)
	post_mat.set_shader_parameter("vignette", vig)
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
				get_tree().quit(0)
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
	var scale := int(G.arg_f("shot-scale", 4.0))
	img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(shot_path.get_base_dir())
	img.save_png(shot_path)
	print("screenshot: ", shot_path)
