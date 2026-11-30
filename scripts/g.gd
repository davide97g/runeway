extends Node
## Stato globale: parametri da riga di comando / URL, salvataggio (user://), skin, potenziamenti. Autoload "G".

const SAVE_PATH := "user://runeway.save"

# --- Parametri ---------------------------------------------------------------------------------------------
var args := {}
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
# cloak/trim/tunic/legs/boots/wood/crystal/trail/flower, crown = tipo di accessorio in testa
const SKINS := [
	{"id": "apprendista", "name": "Apprendista", "cost": 0, "desc": "Il mantello verde acqua di chi parte per la prima volta.",
		"cloak": Color("5d8b85"), "trim": Color("bacb81"), "tunic": Color("7a9e8f"), "legs": Color("4f6a64"),
		"boots": Color("7b5a40"), "wood": Color("8a6646"), "crystal": Color("8ec8ff"), "trail": Color("aee0ff"),
		"flower": Color("7890eb"), "crown": "fiori", "hair": Color("7a5440"), "scarf": Color("f59ab8")},
	{"id": "ramingo", "name": "Ramingo d'autunno", "cost": 600, "desc": "Foglie rosse e ambra, passo leggero.",
		"cloak": Color("b0623a"), "trim": Color("f0c878"), "tunic": Color("7a5a3c"), "legs": Color("5a4a38"),
		"boots": Color("6a4430"), "wood": Color("6e4a30"), "crystal": Color("ffc86e"), "trail": Color("ffd890"),
		"flower": Color("e6783c"), "crown": "foglie", "hair": Color("6a3a28")},
	{"id": "stelle", "name": "Mago delle stelle", "cost": 1200, "desc": "Cucito con la notte, ricamato di costellazioni.",
		"cloak": Color("343a68"), "trim": Color("faf0c8"), "tunic": Color("5c60a0"), "legs": Color("2a2c40"),
		"boots": Color("46405a"), "wood": Color("5a5070"), "crystal": Color("e6f0ff"), "trail": Color("c8c0ff"),
		"flower": Color("faf2d7"), "crown": "stelle", "hair": Color("2a2c3c")},
	{"id": "brina", "name": "Custode della brina", "cost": 2000, "desc": "Ghiaccio che non si scioglie mai.",
		"cloak": Color("c4e2f0"), "trim": Color("ffffff"), "tunic": Color("97ced3"), "legs": Color("6e8ca0"),
		"boots": Color("8a9cb0"), "wood": Color("b8c8d8"), "crystal": Color("aaf0ff"), "trail": Color("e6faff"),
		"flower": Color("dff4ff"), "crown": "ghiaccio", "hair": Color("e0eef4")},
	{"id": "druido", "name": "Druido del rovo", "cost": 3000, "desc": "Corona di fiori rossi, il bosco lo segue.",
		"cloak": Color("5a6e3c"), "trim": Color("dc6464"), "tunic": Color("839c71"), "legs": Color("3c4a30"),
		"boots": Color("5a4030"), "wood": Color("5a3e28"), "crystal": Color("96f0dc"), "trail": Color("ff9a9a"),
		"flower": Color("dc5a5a"), "crown": "fiori", "hair": Color("4a3020")},
	{"id": "volpe", "name": "Cappuccio di volpe", "cost": 4500, "desc": "Orecchie a punta e coda di fiamma.",
		"cloak": Color("e6783c"), "trim": Color("fff4e0"), "tunic": Color("d68c50"), "legs": Color("5a4038"),
		"boots": Color("3c3028"), "wood": Color("7a5034"), "crystal": Color("fff0a0"), "trail": Color("ffb070"),
		"flower": Color("fff4e0"), "crown": "volpe", "hair": Color("8a4a28")},
	{"id": "oro", "name": "Cavaliere d'oro", "cost": 7000, "desc": "L'armatura del mago che ha visto tutte le rovine.",
		"cloak": Color("f4f0e6"), "trim": Color("c8a046"), "tunic": Color("faDC82"), "legs": Color("a08850"),
		"boots": Color("c8a046"), "wood": Color("c8a046"), "crystal": Color("fadc82"), "trail": Color("ffe8a0"),
		"flower": Color("faDC82"), "crown": "corona", "hair": Color("6a5030")},
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	load_save()
	bot = args.has("bot")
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
