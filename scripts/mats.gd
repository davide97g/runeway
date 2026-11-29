class_name Mats
extends RefCounted
## Materiali e mesh di base. Tutto unshaded: luce, nebbia e bagliore li fanno gli shader (veloce sul web).

const WORLD := preload("res://shaders/world.gdshader")
const CARD := preload("res://shaders/card.gdshader")
const CLOTH := preload("res://shaders/cloth.gdshader")
const WATER := preload("res://shaders/water.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")

static var _cache := {}
static var _tex := {}


static func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]


## Texture tinta unita (per i pezzi del personaggio senza disegno).
static func flat_tex(c: Color) -> Texture2D:
	var key := "flat" + c.to_html()
	if not _tex.has(key):
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(c)
		_tex[key] = ImageTexture.create_from_image(im)
	return _tex[key]


static func world(path: String, uv := Vector2.ONE, tint := Color.WHITE, key := "") -> ShaderMaterial:
	var k := "w:%s:%s:%s:%s" % [path, uv, tint.to_html(), key]
	if _cache.has(k):
		return _cache[k]
	var m := ShaderMaterial.new()
	m.shader = WORLD
	m.set_shader_parameter("tex", tex(path) if path.begins_with("res://") else flat_tex(Color(path)))
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("tint", tint)
	_cache[k] = m
	return m


static func color(c: Color, emission := 0.0) -> ShaderMaterial:
	var k := "c:%s:%s" % [c.to_html(), emission]
	if _cache.has(k):
		return _cache[k]
	var m := ShaderMaterial.new()
	m.shader = WORLD
	m.set_shader_parameter("tex", flat_tex(Color.WHITE))
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("emission", emission)
	_cache[k] = m
	return m


static func card(path: String, bob := 0.0, sway := 0.0, fog_mul := 1.0, emission := 0.0) -> ShaderMaterial:
	var k := "card:%s:%s:%s:%s:%s" % [path, bob, sway, fog_mul, emission]
	if _cache.has(k):
		return _cache[k]
	var m := ShaderMaterial.new()
	m.shader = CARD
	m.set_shader_parameter("tex", tex(path))
	m.set_shader_parameter("bob", bob)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("fog_mul", fog_mul)
	m.set_shader_parameter("emission", emission)
	_cache[k] = m
	return m


static func glow(c: Color, power := 1.0, shape := 0, pulse := 0.0) -> ShaderMaterial:
	var k := "g:%s:%s:%s:%s" % [c.to_html(), power, shape, pulse]
	if _cache.has(k):
		return _cache[k]
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("pulse", pulse)
	_cache[k] = m
	return m


static func waterfall() -> ShaderMaterial:
	if _cache.has("waterfall"):
		return _cache["waterfall"]
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("speed", 1.2)
	_cache["waterfall"] = m
	return m


## Quinta: un quad con la base a terra, altezza in metri, larghezza dalla proporzione della texture.
static func card_node(path: String, height: float, bob := 0.0, sway := 0.0, fog_mul := 1.0, emission := 0.0) -> MeshInstance3D:
	var t := tex(path)
	var q := QuadMesh.new()
	var w := height * float(t.get_width()) / float(t.get_height())
	q.size = Vector2(w, height)
	q.center_offset = Vector3(0, height * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = card(path, bob, sway, fog_mul, emission)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	return mi


static func box(size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	return mi
