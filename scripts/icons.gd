class_name Icons
extends RefCounted
## Icone 16x16 in pixel art disegnate a mano qui (potenziamenti, rune, partenza lanciata).

const MAPS := {
	"magnete": [
		"................",
		"...####..####...",
		"..#oooo##oooo#..",
		"..#oiio##oiio#..",
		"..#oio#..#oio#..",
		"..#oio#..#oio#..",
		"..#oio#..#oio#..",
		"..#oio#..#oio#..",
		"..#oio####oio#..",
		"..#ooi#ii#ioo#..",
		"...#ooiiiioo#...",
		"....#oooooo#....",
		".....######.....",
		"..c..........c..",
		".c.c........c.c.",
		"................",
	],
	"scudo": [
		"................",
		"..############..",
		"..#cccccccccc#..",
		"..#cooooooooc#..",
		"..#co#iiii#oc#..",
		"..#coi#ii#ioc#..",
		"..#coii##iioc#..",
		"..#coii##iioc#..",
		"..#coi#ii#ioc#..",
		"...#co#ii#oc#...",
		"...#cooiiooc#...",
		"....#cooooc#....",
		".....#cooc#.....",
		"......#cc#......",
		".......##.......",
		"................",
	],
	"iper": [
		"................",
		"..##.....##.....",
		"..#c#....#c#....",
		"...#c#....#c#...",
		"....#c#....#c#..",
		".....#c#....#c#.",
		"......#c#....#c#",
		".......#c#....#c",
		".......#c#....#c",
		"......#c#....#c#",
		".....#c#....#c#.",
		"....#c#....#c#..",
		"...#c#....#c#...",
		"..#c#....#c#....",
		"..##.....##.....",
		"................",
	],
	"doppio": [
		"................",
		"................",
		"..##...##.####..",
		"..#c#.#c##cccc#.",
		"...#c#c#.#..#c#.",
		"....#c#.....#c#.",
		"...#c#c#...#c#..",
		"..#c#.#c#.#c#...",
		"..##...##.#c####",
		"..........#cccc#",
		"..........######",
		"....oo.....oo...",
		"...oiio...oiio..",
		"....oo.....oo...",
		"................",
		"................",
	],
	"mantello": [
		"................",
		"......####......",
		".....#cccc#.....",
		".....#cccc#.....",
		"....#oooooo#....",
		"...#oooooooo#...",
		"..#oooiooiooo#..",
		".#ooooiooiiooo#.",
		"#oooooiooioooooo",
		"#ooo#oiooio#ooo#",
		"#oo#.#iooi#.#oo#",
		"#o#..#ioio#..#o#",
		"##...#iooi#...##",
		"......#oo#......",
		".......##.......",
		"................",
	],
	"slancio": [
		"................",
		"......##........",
		"......#c#.......",
		"......#cc#......",
		"##########c#....",
		"#cccccccccccc#..",
		"#ccooooooooocc#.",
		"#ccoiiiiiiiiocc#",
		"#ccoiiiiiiiiocc#",
		"#ccooooooooocc#.",
		"#cccccccccccc#..",
		"##########c#....",
		"......#cc#......",
		"......#c#.......",
		"......##........",
		"................",
	],
}

const COLS := {
	"magnete": ["2c3a4a", "8ec8ff", "e6faff", "fadc82"],
	"scudo": ["3c4a40", "fadc82", "fff4d0", "c8a046"],
	"iper": ["2c4a40", "96f0dc", "e6fff8", "96f0dc"],
	"doppio": ["4a3a28", "ffc86e", "fff0c0", "fadc82"],
	"mantello": ["2c4038", "8fc49a", "e6f0c8", "5d8b85"],
	"slancio": ["2c3a4a", "aae0ff", "f4fbff", "fadc82"],
}

static var _cache := {}


## # = bordo, o = colore, i = luce, c = accento
static func power(id: String) -> ImageTexture:
	if _cache.has(id):
		return _cache[id]
	var rows: Array = MAPS.get(id, MAPS["scudo"])
	var cs: Array = COLS.get(id, COLS["scudo"])
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var ch: String = rows[y][x]
			var c := Color(0, 0, 0, 0)
			match ch:
				"#":
					c = Color(cs[0])
				"o":
					c = Color(cs[1])
				"i":
					c = Color(cs[2])
				"c":
					c = Color(cs[3])
			im.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(im)
	_cache[id] = t
	return t


static func rune() -> ImageTexture:
	if not _cache.has("rune"):
		_cache["rune"] = Track.rune_texture()
	return _cache["rune"]
