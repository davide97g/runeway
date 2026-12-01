extends Node
## Suoni sintetizzati all'avvio (brevi) + musica per bioma (assets/audio, generata da tools/music.py). Autoload "Sfx".

const RATE := 22050
const MUSIC := ["res://assets/audio/valle.ogg", "res://assets/audio/montagna.ogg", "res://assets/audio/caverna.ogg",
	"res://assets/audio/ponti.ogg", "res://assets/audio/titolo.ogg"]

var sounds := {}
var players: Array = []
var next := 0
var last_play := {}
var mus: Array = []      # un lettore per brano: partono tutti insieme in silenzio, si cambia solo il volume
var mus_on := false
var mus_track := -1
var mus_prev := -1
var fade := 1.0
var streams := {}        # musica caricata una volta all'avvio: caricarla al cambio di bioma costava ~65 ms


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_make_sounds()
	for path in MUSIC:
		var m := AudioStreamPlayer.new()
		m.volume_db = -80.0
		add_child(m)
		mus.append(m)
		if ResourceLoader.exists(path):
			var st: AudioStream = load(path)
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
			streams[path] = st
			m.stream = st
	# sul web i suoni sono "campioni" registrati al primo play (la musica si decodifica tutta: ~60 ms):
	# si registra tutto qui, all'avvio, non a metà corsa
	if OS.has_feature("web"):
		for st in streams.values() + sounds.values():
			if not AudioServer.is_stream_registered_as_sample(st):
				AudioServer.register_stream_as_sample(st)
	apply_volume()


func apply_volume() -> void:
	AudioServer.set_bus_mute(0, G.muted)


func _music_db(k: float) -> float:
	return linear_to_db(maxf(0.0001, G.music_vol * k * 0.55))


## Musica del bioma (4 = titolo). Sul web avviare un brano costava 30-75 ms a metà corsa: i brani partono tutti
## alla prima chiamata (sul titolo) e da lì si sfumano soltanto i volumi.
func music_for(idx: int) -> void:
	if idx == mus_track or not streams.has(MUSIC[idx]):
		return
	if not mus_on:
		mus_on = true
		for m in mus:
			if (m as AudioStreamPlayer).stream:
				(m as AudioStreamPlayer).play()
	mus_prev = mus_track
	mus_track = idx
	fade = 0.0


func _process(delta: float) -> void:
	if fade < 1.0:
		fade = minf(1.0, fade + delta / 2.0)
	for i in mus.size():
		var k := 0.0
		if i == mus_track:
			k = fade
		elif i == mus_prev:
			k = 1.0 - fade
		(mus[i] as AudioStreamPlayer).volume_db = _music_db(k) if k > 0.0 else -80.0


func play(name: String, vol := 1.0) -> void:
	if G.muted or not sounds.has(name) or G.fast:
		return
	var now := Time.get_ticks_msec()
	if now - int(last_play.get(name, 0)) < 45:
		return
	last_play[name] = now
	var p: AudioStreamPlayer = players[next]
	next = (next + 1) % players.size()
	p.stream = sounds[name]
	p.volume_db = linear_to_db(clampf(vol * G.sfx_vol, 0.001, 1.0)) - 4.0
	p.pitch_scale = 1.0 if name != "rune" else randf_range(0.97, 1.08)
	p.play()


func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


## Nota pizzicata (arpa / liuto): somma di armoniche con decadimento.
func _pluck(f: float, dur: float, vol := 0.4, bright := 0.5) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var e := exp(-t * 5.0) * minf(1.0, t * 400.0)
		var v := sin(TAU * f * t) + bright * 0.5 * sin(TAU * f * 2.0 * t) * exp(-t * 8.0) + bright * 0.25 * sin(TAU * f * 3.0 * t) * exp(-t * 12.0)
		out[i] = v * e * vol
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, at: float) -> PackedFloat32Array:
	var off := int(at * RATE)
	if a.size() < off + b.size():
		a.resize(off + b.size())
	for i in b.size():
		a[off + i] += b[i]
	return a


func _noise(dur: float, vol: float, lp := 0.2, env_k := 8.0, rise := 0.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var a := clampf(lp + rise * t, 0.01, 1.0)
		y += (randf_range(-1, 1) - y) * a
		var e := exp(-t * env_k) * minf(1.0, t * 200.0)
		out[i] = y * e * vol
	return out


func _sweep(f0: float, f1: float, dur: float, vol: float, kind := "sin") -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f0, f1, t / dur)
		ph += f / RATE
		var v := sin(ph * TAU)
		if kind == "tri":
			v = 4.0 * absf(fmod(ph, 1.0) - 0.5) - 1.0
		var e := minf(1.0, t * 300.0) * minf(1.0, (dur - t) * 30.0)
		out[i] = v * e * vol
	return out


func _make_sounds() -> void:
	# runa: due note di campanella (quinta)
	var r := _pluck(1318.5, 0.25, 0.3, 0.9)
	_mix(r, _pluck(1975.5, 0.3, 0.22, 0.6), 0.05)
	sounds["rune"] = _wav(r)
	sounds["jump"] = _wav(_mix(_sweep(300, 620, 0.16, 0.25, "tri"), _noise(0.15, 0.15, 0.3, 14.0), 0.0))
	sounds["land"] = _wav(_noise(0.12, 0.3, 0.08, 25.0))
	sounds["slide"] = _wav(_noise(0.45, 0.25, 0.05, 4.0, 0.2))
	sounds["swish"] = _wav(_noise(0.14, 0.18, 0.15, 16.0, 1.5))
	sounds["turn"] = _wav(_mix(_noise(0.2, 0.2, 0.1, 10.0, 1.0), _sweep(500, 380, 0.1, 0.08, "tri"), 0.0))
	sounds["stumble"] = _wav(_mix(_noise(0.3, 0.5, 0.06, 9.0), _sweep(180, 90, 0.25, 0.3, "tri"), 0.0))
	sounds["smash"] = _wav(_mix(_noise(0.35, 0.45, 0.25, 8.0), _pluck(880, 0.4, 0.2, 0.8), 0.0))
	sounds["crash"] = _wav(_mix(_noise(0.6, 0.6, 0.05, 5.0), _sweep(140, 50, 0.5, 0.4, "tri"), 0.0))
	sounds["fall"] = _wav(_mix(_sweep(700, 120, 1.1, 0.22, "tri"), _noise(1.0, 0.15, 0.03, 2.0), 0.0))
	var c := _sweep(110, 70, 1.0, 0.25, "tri")
	_mix(c, _noise(1.0, 0.35, 0.02, 2.5), 0.0)
	_mix(c, _pluck(233.1, 1.0, 0.25, 0.3), 0.2)
	sounds["caught"] = _wav(c)
	# potenziamenti: arpeggi diversi
	var arps := {
		"magnete": [523.3, 659.3, 784.0, 1046.5],
		"scudo": [392.0, 523.3, 659.3, 784.0, 1046.5],
		"iper": [440.0, 554.4, 659.3, 880.0, 1108.7, 1318.5],
		"doppio": [659.3, 830.6, 987.8, 1318.5],
		"mantello": [349.2, 440.0, 523.3, 698.5],
	}
	for id in arps:
		var a := PackedFloat32Array()
		var notes: Array = arps[id]
		for i in notes.size():
			_mix(a, _pluck(notes[i], 0.5, 0.25, 0.7), i * 0.055)
		if id == "iper":
			_mix(a, _noise(0.6, 0.25, 0.1, 3.0, 1.2), 0.0)
		if id == "mantello":
			_mix(a, _noise(0.7, 0.18, 0.05, 2.5, 0.5), 0.0)
		sounds["power_" + id] = _wav(a)
	var pe := PackedFloat32Array()
	for i in 3:
		_mix(pe, _pluck([784.0, 659.3, 523.3][i], 0.35, 0.18, 0.5), i * 0.07)
	sounds["power_end"] = _wav(pe)
	sounds["ui"] = _wav(_pluck(880.0, 0.12, 0.2, 0.4))
	var buy := PackedFloat32Array()
	for i in 4:
		_mix(buy, _pluck([523.3, 659.3, 784.0, 1046.5][i], 0.4, 0.22, 0.8), i * 0.07)
	sounds["buy"] = _wav(buy)
	sounds["no"] = _wav(_sweep(220, 180, 0.2, 0.2, "tri"))
	var ov := PackedFloat32Array()
	for i in 4:
		_mix(ov, _pluck([392.0, 349.2, 311.1, 293.7][i], 0.9, 0.22, 0.4), i * 0.16)
	sounds["over"] = _wav(ov)
