class_name Ui
extends CanvasLayer
## Interfaccia disegnata su 480x270 e ingrandita dallo stretch "canvas_items" (testo nitido a ogni misura):
## HUD (rune, metri, poteri), titolo, guardaroba, bottega, opzioni, pausa, fine corsa.
## Stile giocattolo: font tondo e grosso (Lilita One), pannelli color panna con gli angoli molto tondi, bottoni
## arancio "a caramella" con il bordo sotto più scuro.

signal play_pressed
signal resume_pressed
signal menu_pressed
signal retry_pressed
signal shop_view(on: bool)
signal skin_preview(id: String)
signal pause_pressed
signal headstart_pressed

const FONT := preload("res://assets/fonts/LilitaOne-Regular.ttf")
const CREAM := Color("fffaf2")
const INK := Color("5a2a5e")       # prugna: testo sui pannelli e contorno del testo sul mondo
const PANEL := Color(1.0, 0.965, 0.93, 0.96)
const PANEL_EDGE := Color("ffd0e0")
const BTN := Color("ff9a4a")
const BTN_EDGE := Color("d8622a")
const GOLD := Color("ffb52e")
const PINK := Color("ff6fae")
const SMALL := 9
const NORMAL := 11
const BIG := 16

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
	# coordinate su 480x270 (la finestra le ingrandisce); con l'aspetto "expand" il lato lungo cresce
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	_warm_fonts(root)
	show_screen("title")


# ---------------------------------------------------------------------------------------------------------
# Tema

func _box(bg: Color, border := Color(0, 0, 0, 0), bw := 0, r := 9, bottom := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw + bottom
	sb.set_corner_radius_all(r)
	sb.corner_detail = 10
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3 + bottom
	sb.anti_aliasing = true
	return sb


func _btn_box(bg: Color, edge: Color, down := false) -> StyleBoxFlat:
	var sb := _box(bg, edge, 0, 10, 1 if down else 3)
	if down:
		sb.content_margin_top = 5
	return sb


func _panel_box() -> StyleBoxFlat:
	var sb := _box(PANEL, PANEL_EDGE, 2, 16)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.35, 0.08, 0.3, 0.22)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _dot(r: int, fill: Color, edge: Color) -> ImageTexture:
	# pallino liscio (grabber dei cursori), disegnato con l'antialiasing
	var n := r * 2
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf(r - d, 0.0, 1.0)
			var c := fill if d < r - 2.5 else edge
			c.a *= a
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)


func _make_theme() -> void:
	theme_ui = Theme.new()
	theme_ui.default_font = FONT
	theme_ui.default_font_size = NORMAL
	theme_ui.set_color("font_color", "Label", INK)
	theme_ui.set_color("font_outline_color", "Label", INK)
	theme_ui.set_constant("outline_size", "Label", 0)
	theme_ui.set_stylebox("normal", "Button", _btn_box(BTN, BTN_EDGE))
	theme_ui.set_stylebox("hover", "Button", _btn_box(BTN.lightened(0.12), BTN_EDGE))
	theme_ui.set_stylebox("pressed", "Button", _btn_box(BTN.darkened(0.06), BTN_EDGE, true))
	var focus := _box(Color(0, 0, 0, 0), Color.WHITE, 2, 12)
	focus.draw_center = false
	focus.set_expand_margin_all(2)
	theme_ui.set_stylebox("focus", "Button", focus)
	theme_ui.set_stylebox("disabled", "Button", _btn_box(Color("ead6da"), Color("c8a8b4")))
	theme_ui.set_color("font_color", "Button", CREAM)
	theme_ui.set_color("font_hover_color", "Button", Color.WHITE)
	theme_ui.set_color("font_focus_color", "Button", Color.WHITE)
	theme_ui.set_color("font_pressed_color", "Button", Color("fff0c0"))
	theme_ui.set_color("font_disabled_color", "Button", Color("a88a98"))
	theme_ui.set_color("font_outline_color", "Button", Color(0.55, 0.22, 0.12, 0.85))
	theme_ui.set_constant("outline_size", "Button", 3)
	theme_ui.set_constant("icon_max_width", "Button", 16)
	theme_ui.set_stylebox("panel", "PanelContainer", _panel_box())
	var le := _box(Color.WHITE, PANEL_EDGE, 2, 9)
	theme_ui.set_stylebox("normal", "LineEdit", le)
	theme_ui.set_stylebox("focus", "LineEdit", _box(Color.WHITE, BTN, 2, 9))
	theme_ui.set_color("font_color", "LineEdit", INK)
	theme_ui.set_color("font_placeholder_color", "LineEdit", Color(0.35, 0.16, 0.37, 0.45))
	var track := _box(Color("f6dce6"), Color(0, 0, 0, 0), 0, 5)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	theme_ui.set_stylebox("slider", "HSlider", track)
	theme_ui.set_stylebox("grabber_area", "HSlider", _box(BTN, Color(0, 0, 0, 0), 0, 5))
	theme_ui.set_stylebox("grabber_area_highlight", "HSlider", _box(BTN.lightened(0.12), Color(0, 0, 0, 0), 0, 5))
	theme_ui.set_icon("grabber", "HSlider", _dot(9, Color.WHITE, BTN_EDGE))
	theme_ui.set_icon("grabber_highlight", "HSlider", _dot(9, Color("fff4e8"), BTN_EDGE))


## Testo: sui pannelli in prugna; sul mondo (out = true) bianco panna col contorno prugna.
func _label(text: String, big := false, col := INK, out := false) -> Label:
	var l := Label.new()
	l.text = text
	if big:
		l.add_theme_font_size_override("font_size", BIG)
	l.add_theme_color_override("font_color", col)
	if out:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 5 if big else 4)
	return l


func _button(text: String, cb: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	if big:
		b.add_theme_font_size_override("font_size", BIG)
		b.add_theme_stylebox_override("normal", _btn_box(PINK, Color("d8478a")))
		b.add_theme_stylebox_override("hover", _btn_box(PINK.lightened(0.12), Color("d8478a")))
		b.add_theme_stylebox_override("pressed", _btn_box(PINK.darkened(0.06), Color("d8478a"), true))
		b.add_theme_color_override("font_outline_color", Color(0.5, 0.12, 0.3, 0.85))
	b.pressed.connect(func():
		Sfx.play("ui", 0.6)
		cb.call())
	b.focus_mode = Control.FOCUS_ALL
	return b


func _icon_rect(tex: Texture2D, size := 18.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	return r


## Contenitore a tutto schermo che tiene al centro quello che ci metti (con qualsiasi proporzione della finestra).
func _center(parent: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	return cc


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
	if name == "wardrobe":
		# a fuoco la skin indossata, non la prima della lista (il fuoco la mostra sull'eroe)
		for b in skin_list.get_children():
			if b.get_meta("id") == G.skin:
				(b as Button).call_deferred("grab_focus")
		s = null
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
	lp.add_theme_stylebox_override("panel", _hud_box())
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	lp.add_child(hb)
	rune_icon = _icon_rect(Icons.rune(), 20)
	hb.add_child(rune_icon)
	rune_lbl = _label("x 000", true, CREAM, true)
	hb.add_child(rune_lbl)
	var rp := _panel(hud)
	rp.add_theme_stylebox_override("panel", _hud_box())
	rp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rp.position = Vector2(-6, 5)
	rp.offset_right = -6
	rp.offset_left = -96
	dist_lbl = _label("0 m", true, CREAM, true)
	dist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rp.add_child(dist_lbl)
	pause_btn = _button("II", func(): pause_pressed.emit())
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -124
	pause_btn.offset_right = -102
	pause_btn.offset_top = 5
	pause_btn.offset_bottom = 27
	pause_btn.focus_mode = Control.FOCUS_NONE
	hud.add_child(pause_btn)
	power_box = VBoxContainer.new()
	power_box.position = Vector2(6, 30)
	power_box.add_theme_constant_override("separation", 2)
	hud.add_child(power_box)
	for id in G.POWER_ORDER:
		_power_row(id)
	toast_lbl = _label("", true, CREAM, true)
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.offset_left = -200
	toast_lbl.offset_right = 200
	toast_lbl.offset_top = 52
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(toast_lbl)
	biome_lbl = _label("", true, Color("fff0c8"), true)
	biome_lbl.add_theme_font_size_override("font_size", 20)
	biome_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	biome_lbl.offset_left = -200
	biome_lbl.offset_right = 200
	biome_lbl.offset_top = 32
	biome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(biome_lbl)
	head_btn = _button("Slancio!  [E]", func(): headstart_pressed.emit(), true)
	head_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	head_btn.offset_left = -72
	head_btn.offset_right = 72
	head_btn.offset_top = -44
	head_btn.offset_bottom = -16
	head_btn.icon = Icons.power("slancio")
	head_btn.focus_mode = Control.FOCUS_NONE
	head_btn.visible = false
	hud.add_child(head_btn)


## Pannellino traslucido dietro i numeri dell'HUD.
func _hud_box() -> StyleBoxFlat:
	var sb := _box(Color(0.35, 0.1, 0.38, 0.32), Color(1, 1, 1, 0.5), 2, 12)
	sb.content_margin_left = 8
	sb.content_margin_right = 9
	return sb


func toast(text: String, t := 1.6) -> void:
	toast_lbl.text = text
	toast_t = t


func biome_title(b: int) -> void:
	biome_lbl.text = G.BIOME_NAMES[b]
	biome_t = 2.8


func update_hud(g: Game, delta: float) -> void:
	var dbl := g.powers.has("doppio")
	rune_lbl.text = "x %03d" % g.runes
	rune_lbl.add_theme_color_override("font_color", Color("ffd84a") if dbl else CREAM)
	dist_lbl.text = "%s m" % G.fmt(int(g.dist))
	head_btn.visible = g.headstart_offer > 0.0 and G.headstarts > 0
	if head_btn.visible:
		head_btn.text = "Slancio! x%d [E]" % G.headstarts
	# poteri attivi con la barra del tempo (righe fatte all'inizio: qui si accendono e si spengono)
	for id in G.POWER_ORDER:
		var on: bool = g.powers.has(id)
		var pr: Dictionary = power_rows[id]
		if on and not pr.on:
			pr.on = true
			pr.max = maxf(0.1, g.powers[id])
			(pr.row as Control).visible = true
		elif not on and pr.on:
			pr.on = false
			(pr.row as Control).visible = false
		if on:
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
		power_rows[id].on = false
		(power_rows[id].row as Control).visible = false


func _power_row(id: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(_icon_rect(Icons.power(id), 20))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(50, 8)
	bar.show_percentage = false
	bar.max_value = 1.0
	var fg := _box(G.POWERS[id].col, Color(0, 0, 0, 0), 0, 4)
	fg.content_margin_top = 0
	fg.content_margin_bottom = 0
	var bg := _box(Color(0.35, 0.1, 0.38, 0.55), Color(1, 1, 1, 0.8), 1, 5)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	bar.add_theme_stylebox_override("fill", fg)
	bar.add_theme_stylebox_override("background", bg)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.visible = false
	power_box.add_child(row)
	power_rows[id] = {"row": row, "bar": bar, "max": 1.0, "on": false}


## Il font si rasterizza alla prima volta che serve una misura (o un contorno): tutte le lettere, a tutte le
## misure usate, si disegnano quasi trasparenti nei primi fotogrammi, così i titoli dei biomi e i messaggi dei
## poteri non fanno scatti a metà corsa.
func _warm_fonts(root: Control) -> void:
	var chars := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzàèéìòùÀÈ0123456789!?.,:;·'’()[]x+-/●○%°"
	var box := VBoxContainer.new()
	box.modulate.a = 0.02
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	for sz in [SMALL, 10, NORMAL, BIG, 20, 50]:
		for ol in [0, 3, 4, 5, 12]:
			var l := Label.new()
			l.text = chars
			l.add_theme_font_size_override("font_size", sz)
			l.add_theme_constant_override("outline_size", ol)
			box.add_child(l)
	get_tree().create_timer(1.5).timeout.connect(box.queue_free)


# ---------------------------------------------------------------------------------------------------------
# Titolo

func _build_title(root: Control) -> void:
	var c := _screen(root, "title")
	var logo := Label.new()
	logo.text = "RUNEWAY"
	logo.add_theme_font_size_override("font_size", 50)
	logo.add_theme_color_override("font_color", Color("fff3c4"))
	logo.add_theme_color_override("font_outline_color", INK)
	logo.add_theme_constant_override("outline_size", 12)
	logo.add_theme_color_override("font_shadow_color", Color(0.35, 0.08, 0.3, 0.45))
	logo.add_theme_constant_override("shadow_offset_y", 4)
	logo.add_theme_constant_override("shadow_outline_size", 12)
	logo.position = Vector2(16, 8)
	c.add_child(logo)
	var sub := _label("la corsa delle rune", false, Color("ffe0f0"), true)
	sub.position = Vector2(24, 66)
	c.add_child(sub)
	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 94)
	vb.custom_minimum_size = Vector2(124, 0)
	vb.add_theme_constant_override("separation", 6)
	c.add_child(vb)
	vb.add_child(_button("Gioca", func(): play_pressed.emit(), true))
	vb.add_child(_button("Guardaroba", func(): show_screen("wardrobe")))
	vb.add_child(_button("Bottega", func(): show_screen("shop")))
	vb.add_child(_button("Opzioni", func(): show_screen("options")))
	bank_lbl = _label("", false, Color("ffd84a"), true)
	bank_lbl.position = Vector2(20, 218)
	c.add_child(bank_lbl)
	best_lbl = _label("", false, CREAM, true)
	best_lbl.position = Vector2(20, 232)
	c.add_child(best_lbl)
	var help := _label("Frecce/WASD: curve e corsie · Spazio salta · Giù scivola · P pausa · M audio", false, CREAM, true)
	help.add_theme_font_size_override("font_size", SMALL)
	help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_left = -230
	help.offset_right = 230
	help.offset_top = -17
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(help)
	var credit := _label("Videogiochi della mia infanzia", false, CREAM, true)
	credit.add_theme_font_size_override("font_size", SMALL)
	credit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	credit.offset_left = -220
	credit.offset_right = -8
	credit.offset_top = 6
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(credit)


## Copertina: solo logo e sottotitolo sopra il titolo vivo.
func cover_mode() -> void:
	show_screen("title")
	var c: Control = screens["title"]
	for n in c.get_children():
		if n is Label and ((n as Label).text == "RUNEWAY" or (n as Label).text == "la corsa delle rune"):
			var l := n as Label
			var y := 6.0 if l.text == "RUNEWAY" else 66.0
			l.set_anchors_preset(Control.PRESET_CENTER_TOP)
			l.offset_left = -200
			l.offset_right = 200
			l.offset_top = y
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	p.custom_minimum_size = Vector2(186, 254)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	p.add_child(vb)
	vb.add_child(_label("Guardaroba", true, PINK))
	skin_list = VBoxContainer.new()
	skin_list.add_theme_constant_override("separation", 3)
	vb.add_child(skin_list)
	for s in G.SKINS:
		var b = _button(s.name, func(): _pick_skin(s.id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 10)
		var sn := _btn_box(BTN, BTN_EDGE)
		sn.content_margin_top = 1
		sn.content_margin_bottom = 3
		b.add_theme_stylebox_override("normal", sn)
		var sh := _btn_box(BTN.lightened(0.12), BTN_EDGE)
		sh.content_margin_top = 1
		sh.content_margin_bottom = 3
		b.add_theme_stylebox_override("hover", sh)
		b.set_meta("id", s.id)
		b.focus_entered.connect(func(): _pick_skin(s.id))
		skin_list.add_child(b)
	skin_info = _label("", false)
	skin_info.add_theme_font_size_override("font_size", SMALL)
	skin_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skin_info.custom_minimum_size = Vector2(160, 30)
	vb.add_child(skin_info)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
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
	var p := _panel(_center(c))
	p.custom_minimum_size = Vector2(310, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	var hb0 := HBoxContainer.new()
	vb.add_child(hb0)
	hb0.add_child(_label("Bottega", true, PINK))
	var bank := _label("", false, Color("e07a1a"))
	bank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb0.add_child(bank)
	shop_rows["bank"] = bank
	for id in G.POWER_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.add_child(_icon_rect(Icons.power(id), 24))
		var info := _label("", false)
		info.add_theme_font_size_override("font_size", 10)
		info.add_theme_constant_override("line_spacing", -2)
		info.custom_minimum_size = Vector2(170, 0)
		row.add_child(info)
		var b := _button("", func(): _buy_upgrade(id))
		b.custom_minimum_size = Vector2(88, 0)
		row.add_child(b)
		vb.add_child(row)
		shop_rows[id] = {"info": info, "btn": b}
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
	row2.add_child(_icon_rect(Icons.power("slancio"), 24))
	var info2 := _label("", false)
	info2.add_theme_font_size_override("font_size", 10)
	info2.add_theme_constant_override("line_spacing", -2)
	info2.custom_minimum_size = Vector2(170, 0)
	row2.add_child(info2)
	var b2 := _button("", _buy_headstart)
	b2.custom_minimum_size = Vector2(88, 0)
	row2.add_child(b2)
	vb.add_child(row2)
	shop_rows["slancio"] = {"info": info2, "btn": b2}
	var note := _label("I potenziamenti si trovano sul sentiero: qui li fai durare di più.", false, Color(0.35, 0.16, 0.37, 0.75))
	note.add_theme_font_size_override("font_size", SMALL)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(280, 0)
	vb.add_child(note)
	vb.add_child(_button("Indietro", func(): show_screen("title")))


func _pips(n: int) -> String:
	var s := ""
	for i in 5:
		s += "●" if i < n else "○"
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
	var p := _panel(_center(c))
	p.custom_minimum_size = Vector2(250, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	vb.add_child(_label("Opzioni", true, PINK))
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
	hb.add_theme_constant_override("separation", 5)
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
	dim.color = Color(0.3, 0.08, 0.32, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(dim)
	var pp := _panel(_center(c))
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(130, 0)
	vb.add_theme_constant_override("separation", 6)
	pp.add_child(vb)
	var t := _label("In pausa", true, PINK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	vb.add_child(_button("Riprendi", func(): resume_pressed.emit(), true))
	vb.add_child(_button("Menu", func(): menu_pressed.emit()))


func _build_over(root: Control) -> void:
	var c := _screen(root, "over")
	var p := _panel(_center(c))
	p.custom_minimum_size = Vector2(230, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	p.add_child(vb)
	var title := _label("", true, PINK)
	title.add_theme_font_size_override("font_size", 20)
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
	rank_lbl = _label("", false, Color("e07a1a"))
	rank_lbl.add_theme_font_size_override("font_size", 10)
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
