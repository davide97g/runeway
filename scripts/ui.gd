class_name Ui
extends CanvasLayer
## Interfaccia a 480x270: HUD (rune, metri, poteri), titolo, guardaroba, bottega, opzioni, pausa, fine corsa.

signal play_pressed
signal resume_pressed
signal menu_pressed
signal retry_pressed
signal shop_view(on: bool)
signal skin_preview(id: String)
signal pause_pressed
signal headstart_pressed

const F8 := preload("res://assets/fonts/PixelOperator8.ttf")
const F16 := preload("res://assets/fonts/PixelOperator.ttf")
const CREAM := Color("faf2d7")
const INK := Color("2c3a3c")
const PANEL := Color(0.33, 0.47, 0.47, 0.88)
const PANEL_D := Color(0.22, 0.32, 0.33, 0.92)
const GOLD := Color("fadc82")

var theme_ui: Theme
var hud: Control
var rune_lbl: Label
var dist_lbl: Label
var rune_icon: TextureRect
var power_box: VBoxContainer
var power_rows := {}
var toast_lbl: Label
var toast_t := 0.0
var biome_lbl: Label
var biome_t := 0.0
var head_btn: Button
var pause_btn: Button
var screens := {}
var current := ""
var over_lbls := {}
var rank_lbl: Label
var bank_lbl: Label
var best_lbl: Label
var skin_list: VBoxContainer
var skin_info: Label
var skin_btn: Button
var sel_skin := ""
var shop_rows := {}
var game: Game


func _ready() -> void:
	layer = 5
	_make_theme()
	# interfaccia disegnata a 480x270 e raddoppiata (pixel uguali a quelli del mondo)
	var root := Control.new()
	root.size = Vector2(480, 270)
	root.scale = Vector2(2, 2)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_ui
	add_child(root)
	_build_hud(root)
	_build_title(root)
	_build_wardrobe(root)
	_build_shop(root)
	_build_options(root)
	_build_pause(root)
	_build_over(root)
	show_screen("title")


# ---------------------------------------------------------------------------------------------------------
# Tema

func _box(c: Color, border := CREAM, bw := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	sb.anti_aliasing = false
	return sb


func _make_theme() -> void:
	theme_ui = Theme.new()
	theme_ui.default_font = F8
	theme_ui.default_font_size = 8
	theme_ui.set_color("font_color", "Label", CREAM)
	theme_ui.set_color("font_outline_color", "Label", INK)
	theme_ui.set_constant("outline_size", "Label", 0)
	theme_ui.set_stylebox("normal", "Button", _box(PANEL))
	theme_ui.set_stylebox("hover", "Button", _box(Color(0.42, 0.58, 0.56, 0.95)))
	theme_ui.set_stylebox("pressed", "Button", _box(PANEL_D, GOLD))
	theme_ui.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), GOLD))
	theme_ui.set_stylebox("disabled", "Button", _box(Color(0.3, 0.36, 0.36, 0.7), Color(0.7, 0.72, 0.68)))
	theme_ui.set_color("font_color", "Button", CREAM)
	theme_ui.set_color("font_hover_color", "Button", Color.WHITE)
	theme_ui.set_color("font_focus_color", "Button", Color.WHITE)
	theme_ui.set_color("font_pressed_color", "Button", GOLD)
	theme_ui.set_color("font_disabled_color", "Button", Color(0.8, 0.8, 0.75))
	theme_ui.set_stylebox("panel", "PanelContainer", _box(PANEL_D))
	theme_ui.set_stylebox("normal", "LineEdit", _box(Color(0.15, 0.22, 0.23, 0.95)))
	theme_ui.set_stylebox("focus", "LineEdit", _box(Color(0.15, 0.22, 0.23, 0.95), GOLD))
	theme_ui.set_color("font_color", "LineEdit", CREAM)
	var grab := StyleBoxFlat.new()
	grab.bg_color = CREAM
	theme_ui.set_stylebox("slider", "HSlider", _box(Color(0.15, 0.22, 0.23), CREAM))
	theme_ui.set_stylebox("grabber_area", "HSlider", _box(Color("8fc4b4"), CREAM))
	theme_ui.set_stylebox("grabber_area_highlight", "HSlider", _box(Color("aee0d0"), CREAM))
	var gi := Image.create(6, 10, false, Image.FORMAT_RGBA8)
	gi.fill(CREAM)
	theme_ui.set_icon("grabber", "HSlider", ImageTexture.create_from_image(gi))
	theme_ui.set_icon("grabber_highlight", "HSlider", ImageTexture.create_from_image(gi))


func _label(text: String, big := false, col := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	if big:
		l.add_theme_font_override("font", F16)
		l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, cb: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	if big:
		b.add_theme_font_override("font", F16)
		b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func():
		Sfx.play("ui", 0.6)
		cb.call())
	b.focus_mode = Control.FOCUS_ALL
	return b


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	return p


func _screen(root: Control, name: String) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	root.add_child(c)
	screens[name] = c
	return c


func show_screen(name: String) -> void:
	current = name
	for k in screens:
		(screens[k] as Control).visible = (k == name)
	hud.visible = name == "hud" or name == "pause"
	match name:
		"title":
			_refresh_title()
		"wardrobe":
			_refresh_wardrobe()
		"shop":
			_refresh_shop()
	shop_view.emit(name == "wardrobe")
	# primo bottone a fuoco per tastiera e gamepad
	var s: Control = screens.get(name)
	if s:
		var b := _first_button(s)
		if b:
			b.call_deferred("grab_focus")


func _first_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).visible and not (c as Button).disabled:
			return c
		var r := _first_button(c)
		if r:
			return r
	return null


# ---------------------------------------------------------------------------------------------------------
# HUD

func _build_hud(root: Control) -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	var lp := _panel(hud)
	lp.position = Vector2(6, 5)
	lp.add_theme_stylebox_override("panel", _box(PANEL, CREAM))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	lp.add_child(hb)
	rune_icon = TextureRect.new()
	rune_icon.texture = Icons.rune()
	rune_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	hb.add_child(rune_icon)
	rune_lbl = _label("x 000", true)
	hb.add_child(rune_lbl)
	var rp := _panel(hud)
	rp.add_theme_stylebox_override("panel", _box(PANEL, CREAM))
	rp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rp.position = Vector2(-6, 5)
	rp.offset_right = -6
	rp.offset_left = -96
	dist_lbl = _label("0 m", true)
	dist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rp.add_child(dist_lbl)
	pause_btn = _button("II", func(): pause_pressed.emit())
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -120
	pause_btn.offset_right = -102
	pause_btn.offset_top = 6
	pause_btn.offset_bottom = 24
	pause_btn.focus_mode = Control.FOCUS_NONE
	hud.add_child(pause_btn)
	power_box = VBoxContainer.new()
	power_box.position = Vector2(6, 30)
	power_box.add_theme_constant_override("separation", 2)
	hud.add_child(power_box)
	toast_lbl = _label("", true)
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.offset_left = -200
	toast_lbl.offset_right = 200
	toast_lbl.offset_top = 52
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_constant_override("outline_size", 4)
	hud.add_child(toast_lbl)
	biome_lbl = _label("", true, CREAM)
	biome_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	biome_lbl.offset_left = -200
	biome_lbl.offset_right = 200
	biome_lbl.offset_top = 32
	biome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	biome_lbl.add_theme_constant_override("outline_size", 4)
	hud.add_child(biome_lbl)
	head_btn = _button("Slancio!  [E]", func(): headstart_pressed.emit(), true)
	head_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	head_btn.offset_left = -60
	head_btn.offset_right = 60
	head_btn.offset_top = -40
	head_btn.offset_bottom = -18
	head_btn.icon = Icons.power("slancio")
	head_btn.focus_mode = Control.FOCUS_NONE
	head_btn.visible = false
	hud.add_child(head_btn)


func toast(text: String, t := 1.6) -> void:
	toast_lbl.text = text
	toast_t = t


func biome_title(b: int) -> void:
	biome_lbl.text = G.BIOME_NAMES[b]
	biome_t = 2.8


func update_hud(g: Game, delta: float) -> void:
	var dbl := g.powers.has("doppio")
	rune_lbl.text = "x %03d" % g.runes
	rune_lbl.add_theme_color_override("font_color", GOLD if dbl else CREAM)
	dist_lbl.text = "%s m" % G.fmt(int(g.dist))
	head_btn.visible = g.headstart_offer > 0.0 and G.headstarts > 0
	if head_btn.visible:
		head_btn.text = "Slancio! x%d [E]" % G.headstarts
	# poteri attivi con la barra del tempo
	for id in G.POWER_ORDER:
		var on: bool = g.powers.has(id)
		if on and not power_rows.has(id):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 3)
			var ic := TextureRect.new()
			ic.texture = Icons.power(id)
			row.add_child(ic)
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(46, 6)
			bar.show_percentage = false
			bar.max_value = 1.0
			var fg := StyleBoxFlat.new()
			fg.bg_color = G.POWERS[id].col
			var bg := StyleBoxFlat.new()
			bg.bg_color = Color(0.15, 0.22, 0.23, 0.85)
			bg.border_color = CREAM
			bg.set_border_width_all(1)
			bar.add_theme_stylebox_override("fill", fg)
			bar.add_theme_stylebox_override("background", bg)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(bar)
			power_box.add_child(row)
			power_rows[id] = {"row": row, "bar": bar, "max": maxf(0.1, g.powers[id])}
		elif not on and power_rows.has(id):
			power_rows[id].row.queue_free()
			power_rows.erase(id)
		if on:
			var pr: Dictionary = power_rows[id]
			pr.max = maxf(pr.max, g.powers[id])
			(pr.bar as ProgressBar).value = g.powers[id] / pr.max
			(pr.row as Control).modulate.a = 0.4 if g.powers[id] < 1.5 and fmod(g.run_time, 0.25) < 0.12 else 1.0
	if toast_t > 0.0:
		toast_t -= delta
		toast_lbl.modulate.a = clampf(toast_t * 2.0, 0.0, 1.0)
	else:
		toast_lbl.text = ""
	if biome_t > 0.0:
		biome_t -= delta
		biome_lbl.modulate.a = clampf(biome_t, 0.0, 1.0)
	else:
		biome_lbl.text = ""


func clear_powers() -> void:
	for id in power_rows:
		power_rows[id].row.queue_free()
	power_rows.clear()


# ---------------------------------------------------------------------------------------------------------
# Titolo

func _build_title(root: Control) -> void:
	var c := _screen(root, "title")
	var logo := Label.new()
	logo.text = "RUNEWAY"
	logo.add_theme_font_override("font", F16)
	logo.add_theme_font_size_override("font_size", 48)
	logo.add_theme_color_override("font_color", CREAM)
	logo.add_theme_color_override("font_outline_color", Color("3d5a5a"))
	logo.add_theme_constant_override("outline_size", 8)
	logo.add_theme_color_override("font_shadow_color", Color(0.2, 0.3, 0.35, 0.6))
	logo.add_theme_constant_override("shadow_offset_y", 3)
	logo.position = Vector2(18, 14)
	c.add_child(logo)
	var sub := _label("la corsa delle rune", false, Color("e6f0c8"))
	sub.position = Vector2(22, 62)
	sub.add_theme_constant_override("outline_size", 2)
	c.add_child(sub)
	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 92)
	vb.custom_minimum_size = Vector2(118, 0)
	vb.add_theme_constant_override("separation", 5)
	c.add_child(vb)
	vb.add_child(_button("Gioca", func(): play_pressed.emit(), true))
	vb.add_child(_button("Guardaroba", func(): show_screen("wardrobe")))
	vb.add_child(_button("Bottega", func(): show_screen("shop")))
	vb.add_child(_button("Opzioni", func(): show_screen("options")))
	bank_lbl = _label("", false, GOLD)
	bank_lbl.position = Vector2(20, 196)
	bank_lbl.add_theme_constant_override("outline_size", 2)
	c.add_child(bank_lbl)
	best_lbl = _label("", false)
	best_lbl.position = Vector2(20, 208)
	best_lbl.add_theme_constant_override("outline_size", 2)
	c.add_child(best_lbl)
	var help := _label("Frecce/WASD: curve e corsie · Spazio salta · Giù scivola · P pausa · M audio", false, Color("e6f0e8"))
	help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_left = -230
	help.offset_right = 230
	help.offset_top = -16
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_constant_override("outline_size", 2)
	c.add_child(help)
	var credit := _label("Videogiochi della mia infanzia", false, Color("e6f0e8"))
	credit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	credit.offset_left = -220
	credit.offset_right = -8
	credit.offset_top = 6
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credit.add_theme_constant_override("outline_size", 2)
	c.add_child(credit)


## Copertina: solo logo e sottotitolo sopra il titolo vivo.
func cover_mode() -> void:
	show_screen("title")
	var c: Control = screens["title"]
	for n in c.get_children():
		if n is Label and (n as Label).text == "RUNEWAY":
			(n as Label).position = Vector2(240 - 98, 10)
			continue
		if n is Label and (n as Label).text == "la corsa delle rune":
			(n as Label).position = Vector2(240 - 44, 60)
			continue
		(n as CanvasItem).visible = false


func _refresh_title() -> void:
	bank_lbl.text = "Rune: %s" % G.fmt(G.bank)
	best_lbl.text = "Record: %s punti · %s m" % [G.fmt(G.best_score), G.fmt(G.best_dist)] if G.best_score > 0 else ""


# ---------------------------------------------------------------------------------------------------------
# Guardaroba (skin)

func _build_wardrobe(root: Control) -> void:
	var c := _screen(root, "wardrobe")
	var p := _panel(c)
	p.position = Vector2(8, 8)
	p.custom_minimum_size = Vector2(180, 254)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	p.add_child(vb)
	vb.add_child(_label("Guardaroba", true, GOLD))
	skin_list = VBoxContainer.new()
	skin_list.add_theme_constant_override("separation", 2)
	vb.add_child(skin_list)
	for s in G.SKINS:
		var b = _button(s.name, func(): _pick_skin(s.id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("id", s.id)
		b.focus_entered.connect(func(): _pick_skin(s.id))
		skin_list.add_child(b)
	skin_info = _label("", false)
	skin_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skin_info.custom_minimum_size = Vector2(168, 30)
	vb.add_child(skin_info)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	skin_btn = _button("Indossa", _skin_action)
	hb.add_child(skin_btn)
	hb.add_child(_button("Indietro", func():
		skin_preview.emit(G.skin)
		show_screen("title")))


func _refresh_wardrobe() -> void:
	if sel_skin == "":
		sel_skin = G.skin
	for b in skin_list.get_children():
		var id: String = b.get_meta("id")
		var s := G.skin_def(id)
		var own := G.owned_skins.has(id)
		(b as Button).text = ("> " if id == G.skin else "  ") + s.name + ("" if own else "  (%s)" % G.fmt(s.cost))
	_pick_skin(sel_skin)


func _pick_skin(id: String) -> void:
	sel_skin = id
	var s := G.skin_def(id)
	var own := G.owned_skins.has(id)
	skin_info.text = "%s\nRune: %s" % [s.desc, G.fmt(G.bank)]
	if own:
		skin_btn.text = "Indossato" if id == G.skin else "Indossa"
		skin_btn.disabled = id == G.skin
	else:
		skin_btn.text = "Compra (%s)" % G.fmt(s.cost)
		skin_btn.disabled = G.bank < s.cost
	skin_preview.emit(id)


func _skin_action() -> void:
	var s := G.skin_def(sel_skin)
	if not G.owned_skins.has(sel_skin):
		if G.bank < s.cost:
			Sfx.play("no")
			return
		G.bank -= s.cost
		G.owned_skins.append(sel_skin)
		Sfx.play("buy")
	G.skin = sel_skin
	G.save()
	_refresh_wardrobe()


# ---------------------------------------------------------------------------------------------------------
# Bottega (potenziamenti)

func _build_shop(root: Control) -> void:
	var c := _screen(root, "shop")
	var p := _panel(c)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(90, 11)  # centrato (coordinate 480x270)
	p.custom_minimum_size = Vector2(300, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	var hb0 := HBoxContainer.new()
	vb.add_child(hb0)
	hb0.add_child(_label("Bottega", true, GOLD))
	var bank := _label("", false, GOLD)
	bank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb0.add_child(bank)
	shop_rows["bank"] = bank
	for id in G.POWER_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		var ic := TextureRect.new()
		ic.texture = Icons.power(id)
		row.add_child(ic)
		var info := _label("", false)
		info.custom_minimum_size = Vector2(170, 0)
		row.add_child(info)
		var b := _button("", func(): _buy_upgrade(id))
		b.custom_minimum_size = Vector2(88, 0)
		row.add_child(b)
		vb.add_child(row)
		shop_rows[id] = {"info": info, "btn": b}
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
	var ic2 := TextureRect.new()
	ic2.texture = Icons.power("slancio")
	row2.add_child(ic2)
	var info2 := _label("", false)
	info2.custom_minimum_size = Vector2(170, 0)
	row2.add_child(info2)
	var b2 := _button("", _buy_headstart)
	b2.custom_minimum_size = Vector2(88, 0)
	row2.add_child(b2)
	vb.add_child(row2)
	shop_rows["slancio"] = {"info": info2, "btn": b2}
	var note := _label("I potenziamenti si trovano sul sentiero: qui li fai durare di più.", false, Color("d8e6d8"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(280, 0)
	vb.add_child(note)
	vb.add_child(_button("Indietro", func(): show_screen("title")))


func _pips(n: int) -> String:
	var s := ""
	for i in 5:
		s += "#" if i < n else "-"
	return s


func _refresh_shop() -> void:
	(shop_rows["bank"] as Label).text = "Rune: %s" % G.fmt(G.bank)
	for id in G.POWER_ORDER:
		var lv := int(G.upgrades.get(id, 0))
		var r: Dictionary = shop_rows[id]
		(r.info as Label).text = "%s  %s\n%d s" % [G.POWERS[id].name, _pips(lv), int(G.power_duration(id))]
		var b: Button = r.btn
		if lv >= 5:
			b.text = "Al massimo"
			b.disabled = true
		else:
			b.text = "Migliora %s" % G.fmt(G.UPGRADE_COST[lv])
			b.disabled = G.bank < G.UPGRADE_COST[lv]
	var r2: Dictionary = shop_rows["slancio"]
	(r2.info as Label).text = "Slancio iniziale  x%d\nparti in ipervelocità" % G.headstarts
	(r2.btn as Button).text = "Compra %s" % G.fmt(G.HEADSTART_COST)
	(r2.btn as Button).disabled = G.bank < G.HEADSTART_COST


func _buy_upgrade(id: String) -> void:
	var lv := int(G.upgrades.get(id, 0))
	if lv >= 5 or G.bank < G.UPGRADE_COST[lv]:
		Sfx.play("no")
		return
	G.bank -= G.UPGRADE_COST[lv]
	G.upgrades[id] = lv + 1
	G.save()
	Sfx.play("buy")
	_refresh_shop()


func _buy_headstart() -> void:
	if G.bank < G.HEADSTART_COST:
		Sfx.play("no")
		return
	G.bank -= G.HEADSTART_COST
	G.headstarts += 1
	G.save()
	Sfx.play("buy")
	_refresh_shop()


# ---------------------------------------------------------------------------------------------------------
# Opzioni

func _build_options(root: Control) -> void:
	var c := _screen(root, "options")
	var p := _panel(c)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(120, 19)  # centrato (coordinate 480x270)
	p.custom_minimum_size = Vector2(240, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	p.add_child(vb)
	vb.add_child(_label("Opzioni", true, GOLD))
	vb.add_child(_label("Musica"))
	var ms := HSlider.new()
	ms.max_value = 1.0
	ms.step = 0.05
	ms.value = G.music_vol
	ms.value_changed.connect(func(v):
		G.music_vol = v
		G.save())
	vb.add_child(ms)
	vb.add_child(_label("Effetti"))
	var ss := HSlider.new()
	ss.max_value = 1.0
	ss.step = 0.05
	ss.value = G.sfx_vol
	ss.value_changed.connect(func(v):
		G.sfx_vol = v
		G.save()
		Sfx.play("rune", 0.6))
	vb.add_child(ss)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var q := _button("", Callable())
	q.text = "Qualità: alta" if G.quality == 1 else "Qualità: bassa"
	q.pressed.connect(func():
		G.quality = 1 - G.quality
		q.text = "Qualità: alta" if G.quality == 1 else "Qualità: bassa"
		G.save()
		get_tree().call_group("quality", "apply_quality"))
	hb.add_child(q)
	var a := _button("", Callable())
	a.text = "Audio: no" if G.muted else "Audio: sì"
	a.pressed.connect(func():
		G.muted = not G.muted
		a.text = "Audio: no" if G.muted else "Audio: sì"
		Sfx.apply_volume()
		G.save())
	hb.add_child(a)
	var an := _button("", Callable())
	an.text = "Animazione: fluida" if G.anim_step == 0 else "Animazione: a passi"
	an.pressed.connect(func():
		G.anim_step = 1 - G.anim_step
		an.text = "Animazione: fluida" if G.anim_step == 0 else "Animazione: a passi"
		G.save())
	vb.add_child(an)
	vb.add_child(_label("Nick per la classifica (facoltativo)"))
	var le := LineEdit.new()
	le.text = G.nick
	le.max_length = 16
	le.placeholder_text = "anonimo"
	le.text_submitted.connect(func(t):
		G.nick = t.strip_edges()
		G.save()
		Scores.set_nick(G.nick)
		le.release_focus())
	le.focus_exited.connect(func():
		if le.text.strip_edges() != G.nick:
			G.nick = le.text.strip_edges()
			G.save()
			Scores.set_nick(G.nick))
	vb.add_child(le)
	vb.add_child(_button("Indietro", func(): show_screen("title")))


# ---------------------------------------------------------------------------------------------------------
# Pausa e fine corsa

func _build_pause(root: Control) -> void:
	var c := _screen(root, "pause")
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.2, 0.22, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(dim)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.position = Vector2(180, 95)  # centrato (coordinate 480x270)
	vb.custom_minimum_size = Vector2(120, 0)
	vb.add_theme_constant_override("separation", 5)
	c.add_child(vb)
	var t := _label("In pausa", true, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	vb.add_child(_button("Riprendi", func(): resume_pressed.emit(), true))
	vb.add_child(_button("Menu", func(): menu_pressed.emit()))


func _build_over(root: Control) -> void:
	var c := _screen(root, "over")
	var p := _panel(c)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(130, 39)  # centrato (coordinate 480x270)
	p.custom_minimum_size = Vector2(220, 192)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	p.add_child(vb)
	var title := _label("", true, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	over_lbls["title"] = title
	for k in ["Distanza", "Rune", "Punteggio", "Record"]:
		var hb := HBoxContainer.new()
		var a := _label(k)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(a)
		var b := _label("", k == "Punteggio")
		hb.add_child(b)
		vb.add_child(hb)
		over_lbls[k] = b
	rank_lbl = _label("", false, Color("e6f0c8"))
	rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(rank_lbl)
	var hb2 := HBoxContainer.new()
	hb2.alignment = BoxContainer.ALIGNMENT_CENTER
	hb2.add_theme_constant_override("separation", 6)
	vb.add_child(hb2)
	hb2.add_child(_button("Riprova", func(): retry_pressed.emit(), true))
	hb2.add_child(_button("Menu", func(): menu_pressed.emit()))


func show_over(r: Dictionary, new_record: bool) -> void:
	var titles := {"fall": "Sei caduto!", "crash": "Che botta!", "caught": "Lo Spettro ti ha preso!"}
	(over_lbls["title"] as Label).text = titles.get(r.kind, "Fine corsa")
	(over_lbls["Distanza"] as Label).text = "%s m" % G.fmt(r.dist)
	(over_lbls["Rune"] as Label).text = G.fmt(r.runes)
	(over_lbls["Punteggio"] as Label).text = G.fmt(r.score)
	(over_lbls["Record"] as Label).text = ("Nuovo! " if new_record else "") + G.fmt(G.best_score)
	rank_lbl.text = "Rune da spendere: %s" % G.fmt(G.bank)
	show_screen("over")


func on_rank(rank: int) -> void:
	if rank > 0:
		rank_lbl.text = "In classifica: %d°  ·  Rune: %s" % [rank, G.fmt(G.bank)]
