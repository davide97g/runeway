class_name Scores
extends RefCounted
## Classifica della serie (come torre-hype/src/scores.ts e il-feudo): solo sul web, a ogni fine corsa.
## Stesso id segreto "vg-player" in localStorage degli altri giochi (in classifica compare il nick); punteggio = più alto è meglio.

const GAME := "runeway"
static var _cb: JavaScriptObject
static var _target: Object


## Punteggio = metri + 10 per runa. floor = metri, combo = rune.
static func score_for(r: Dictionary) -> int:
	return int(r.get("score", 0))


## Nick facoltativo (come germoglio): salvato in "vg-player", condiviso da tutti i giochi della serie.
static func set_nick(nick: String) -> void:
	if not OS.has_feature("web"):
		return
	var js := """
(function(){
  var h = location.hostname;
  var API = h === 'videogiochi.davideghiotto.it' ? '/api' : (h === 'localhost' ? 'http://localhost:8790/api' : 'https://videogiochi.davideghiotto.it/api');
  var p = null;
  try { p = JSON.parse(localStorage.getItem('vg-player') || 'null'); } catch (e) {}
  if (!p || typeof p.id !== 'string') {
    var id = (crypto.randomUUID ? crypto.randomUUID() : String(Date.now()) + Math.random().toString(16).slice(2));
    p = { id: id, nick: null };
  }
  var n = %s.replace(/\\s+/g, ' ').trim().slice(0, 16) || null;
  p.nick = n;
  try { localStorage.setItem('vg-player', JSON.stringify(p)); } catch (e) {}
  fetch(API + '/players/' + p.id, { method: 'PUT', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ nick: n }) }).catch(function(){});
})();
""" % JSON.stringify(nick)
	JavaScriptBridge.eval(js, true)


## Nick salvato nel browser (se il giocatore l'ha già scelto in un altro gioco della serie).
static func stored_nick() -> String:
	if not OS.has_feature("web"):
		return ""
	var v = JavaScriptBridge.eval("(function(){try{var p=JSON.parse(localStorage.getItem('vg-player')||'null');return p&&p.nick?p.nick:'';}catch(e){return '';}})()", true)
	return str(v) if v != null else ""


static func submit(score: int, secs: int, combo: int, target: Object) -> void:
	if not OS.has_feature("web"):
		return
	_target = target
	_cb = JavaScriptBridge.create_callback(_on_rank)
	var win := JavaScriptBridge.get_interface("window")
	win.__runewayRank = _cb
	var js := """
(function(){
  var GAME = '%s';
  var h = location.hostname;
  var API = h === 'videogiochi.davideghiotto.it' ? '/api' : (h === 'localhost' ? 'http://localhost:8790/api' : 'https://videogiochi.davideghiotto.it/api');
  var p = null;
  try { p = JSON.parse(localStorage.getItem('vg-player') || 'null'); } catch (e) {}
  if (!p || typeof p.id !== 'string') {
    var id = (crypto.randomUUID ? crypto.randomUUID() : String(Date.now()) + Math.random().toString(16).slice(2));
    p = { id: id, nick: null };
    try { localStorage.setItem('vg-player', JSON.stringify(p)); } catch (e) {}
  }
  fetch(API + '/scores', { method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ player: p.id, game: GAME, nick: p.nick || null, score: %d, floor: %d, combo: %d }) })
    .then(function(r){ return r.ok ? r.json() : null; })
    .then(function(j){ if (j && window.__runewayRank) window.__runewayRank(j.rank || 0); })
    .catch(function(){});
})();
""" % [GAME, score, secs, combo]
	JavaScriptBridge.eval(js, true)


static func _on_rank(args: Array) -> void:
	if _target != null and is_instance_valid(_target) and args.size() > 0:
		_target.on_rank(int(args[0]))
