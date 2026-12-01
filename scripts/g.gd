extends Node
## Stato globale: parametri da riga di comando / URL, salvataggio (user://), skin, potenziamenti. Autoload "G".

const SAVE_PATH := "user://runeway.save"

# --- Parametri ---------------------------------------------------------------------------------------------
var args := {}
var prof := false        # ?prof: registro dei tempi per fotogramma (main stampa i fotogrammi lenti)
var flog: Array = []     # [cosa, microsecondi] del fotogramma in corso


## Annota un evento del fotogramma (solo con ?prof).
func ev(what: String) -> void:
	if prof:
		flog.append(what)


## Annota quanto è costata una cosa in questo fotogramma (solo con ?prof).
func note(what: String, usec: int) -> void:
	if prof and usec > 300:
		flog.append("%s %.1fms" % [what, usec / 1000.0])
var bot := false
var fast := false
var muted := false

# --- Salvataggio --------------------------------------------------------------------------------------------
var bank := 0            # rune da spendere
var best_score := 0
var best_dist := 0
var total_runs := 0
var skin := "apprendista"
var owned_skins: Array = ["apprendista"]
var upgrades := {}       # id -> livello 0..5
var headstarts := 0      # partenze lanciate in tasca
var music_vol := 0.7
var sfx_vol := 0.8
var quality := 1         # 0 bassa, 1 alta
var nick := ""
var anim_step := 0     # 0 animazione fluida, 1 pose a 12 fps (la posizione resta fluida)

# --- Biomi --------------------------------------------------------------------------------------------------
const BIOMES := ["valle", "montagna", "caverna", "ponti"]
const BIOME_NAMES := ["La Valle delle Rovine", "Il Sentiero dei Venti", "La Caverna dei Cristalli", "I Ponti Sospesi"]

# --- Potenziamenti (raccolti sul sentiero) ------------------------------------------------------------------
# dur = durata base, per livello si aggiunge step secondi
const POWERS := {
	"magnete": {"name": "Calamita", "dur": 8.0, "step": 2.0, "col": Color(0.55, 0.85, 1.0)},
	"scudo": {"name": "Invincibilità", "dur": 7.0, "step": 1.5, "col": Color(0.98, 0.9, 0.55)},
	"iper": {"name": "Ipervelocità", "dur": 4.0, "step": 1.0, "col": Color(0.6, 1.0, 0.85)},
	"doppio": {"name": "Rune x2", "dur": 12.0, "step": 3.0, "col": Color(1.0, 0.8, 0.45)},
	"mantello": {"name": "Mantello del vento", "dur": 10.0, "step": 2.0, "col": Color(0.75, 0.95, 0.7)},
}
const POWER_ORDER := ["magnete", "scudo", "iper", "doppio", "mantello"]
const UPGRADE_COST := [150, 400, 900, 1800, 3500]
const HEADSTART_COST := 300

# --- Skin ---------------------------------------------------------------------------------------------------
# Cubetti di vinile: top/bot = sfumatura del corpo, foot = piedini, gem = cristallo in testa (c'è in tutte),
# trail = scia, acc = accessorio (foglia, cappello, ghiaccio, germoglio, volpe, cavaliere)
const SKINS := [
	{"id": "apprendista", "name": "Apprendista", "cost": 0, "desc": "Il cristallo in testa di chi parte per la prima volta.",
		"top": Color("ffd23f"), "bot": Color("ff9a2e"), "foot": Color("f08020"), "gem": Color("c9b5ff"),
		"trail": Color("aee0ff"), "acc": ""},
	{"id": "ramingo", "name": "Ramingo d'autunno", "cost": 600, "desc": "Foglie rosse e ambra, passo leggero.",
		"top": Color("f4a860"), "bot": Color("c4622e"), "foot": Color("a84e22"), "gem": Color("ffc86e"),
		"trail": Color("ffd890"), "acc": "foglia"},
	{"id": "stelle", "name": "Mago delle stelle", "cost": 1200, "desc": "Cucito con la notte, ricamato di costellazioni.",
		"top": Color("a294ff"), "bot": Color("5f4fd0"), "foot": Color("4a3cb0"), "gem": Color("e6f0ff"),
		"trail": Color("c8c0ff"), "acc": "cappello"},
	{"id": "brina", "name": "Custode della brina", "cost": 2000, "desc": "Ghiaccio che non si scioglie mai.",
		"top": Color("b4dcff"), "bot": Color("5e96ee"), "foot": Color("4a7ad8"), "gem": Color("aaf0ff"),
		"trail": Color("e6faff"), "acc": "ghiaccio"},
	{"id": "druido", "name": "Druido del rovo", "cost": 3000, "desc": "Corona di fiori rossi, il bosco lo segue.",
		"top": Color("b8e24e"), "bot": Color("5fa83a"), "foot": Color("4a8a2c"), "gem": Color("96f0dc"),
		"trail": Color("ff9a9a"), "acc": "germoglio"},
	{"id": "volpe", "name": "Cappuccio di volpe", "cost": 4500, "desc": "Orecchie a punta e coda di fiamma.",
		"top": Color("ffa24a"), "bot": Color("ec6a28"), "foot": Color("c85020"), "gem": Color("fff0a0"),
		"trail": Color("ffb070"), "acc": "volpe"},
	{"id": "oro", "name": "Cavaliere d'oro", "cost": 7000, "desc": "L'armatura del mago che ha visto tutte le rovine.",
		"top": Color("fff6e2"), "bot": Color("e8cfa0"), "foot": Color("c8a046"), "gem": Color("fadc82"),
		"trail": Color("ffe8a0"), "acc": "cavaliere"},
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	load_save()
	bot = args.has("bot")
	prof = args.has("prof")
	fast = args.has("fast")
	muted = args.has("mute")
	if args.has("skin"):
		skin = str(args["skin"])
	if args.has("quality"):
		quality = int(args["quality"])
	if args.has("anim"):
		anim_step = int(args["anim"])
	if args.has("bank"):
		bank = int(args["bank"])


func _parse_args() -> void:
	var list := OS.get_cmdline_user_args()
	for a in list:
		var s := str(a).trim_prefix("--")
		var kv := s.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else true
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("location.search", true)
		if q is String and q.length() > 1:
			for part in q.substr(1).split("&"):
				var kv: PackedStringArray = part.split("=", true, 1)
				if kv[0] != "":
					args[kv[0]] = kv[1].uri_decode() if kv.size() > 1 else true


func arg_f(key: String, def: float) -> float:
	return float(args[key]) if args.has(key) else def


func skin_def(id: String = "") -> Dictionary:
	if id == "":
		id = skin
	for s in SKINS:
		if s["id"] == id:
			return s
	return SKINS[0]


func power_duration(id: String) -> float:
	var p: Dictionary = POWERS[id]
	return p["dur"] + p["step"] * int(upgrades.get(id, 0))


func load_save() -> void:
	if args.has("fresh"):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return
	bank = int(d.get("bank", 0))
	best_score = int(d.get("best_score", 0))
	best_dist = int(d.get("best_dist", 0))
	total_runs = int(d.get("runs", 0))
	skin = str(d.get("skin", "apprendista"))
	owned_skins = d.get("owned", ["apprendista"])
	upgrades = d.get("upgrades", {})
	headstarts = int(d.get("headstarts", 0))
	music_vol = float(d.get("music", 0.7))
	sfx_vol = float(d.get("sfx", 0.8))
	quality = int(d.get("quality", 1))
	nick = str(d.get("nick", ""))
	muted = bool(d.get("muted", false))
	anim_step = int(d.get("anim_step", 0))
	if not owned_skins.has("apprendista"):
		owned_skins.append("apprendista")


func save() -> void:
	if args.has("fresh") or bot:
		return
	var d := {"bank": bank, "best_score": best_score, "best_dist": best_dist, "runs": total_runs, "skin": skin,
		"owned": owned_skins, "upgrades": upgrades, "headstarts": headstarts, "music": music_vol, "sfx": sfx_vol,
		"quality": quality, "nick": nick, "muted": muted, "anim_step": anim_step}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


## 1384 -> "1.384"
func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out
