class_name PixelIcons
extends RefCounted
## Coloured pixel icons for the SHOP (0.40.27, owner picked look B): cash, tokens, gems and the small marks on reward
## tiles. Each icon is rows of letters, one letter per pixel, coloured by PALETTE ("." = see-through). `texture()`
## bakes one at a whole-number scale (no blur); show it in a TextureRect (`rect()`), never scaled by the UI.

const PALETTE := {
	"k": Color("000000"), "G": Color("3f9a3a"), "g": Color("6cc25a"), "L": Color("a8e07f"), "D": Color("24601f"),
	"P": Color("6b3fb0"), "p": Color("9b6fe0"), "W": Color("e8dcff"), "V": Color("3e2470"),
	"T": Color("2f8f86"), "t": Color("5fd0c0"), "w": Color("d8fff6"), "d": Color("1c5852"),
	"S": Color("9aa3ad"), "O": Color("f4c430"), "R": Color("d33b2c"),
}
const ICONS := {
	"cash": [
		"..kkkkkkkkkkk...",
		".kGgggggggggGk..",
		".kgLLgDDDgLLgk..",
		"kkkkkkkkkkkkkk..",
		"kGgggggggggggGk.",
		"kgLLggDDDggLLgk.",
		"kgLggDgggDggLgk.",
		"kgggDgLLLgDgggk.",
		"kgLggDgggDggLgk.",
		"kgLLggDDDggLLgk.",
		"kGgggggggggggGk.",
		"kkkkkkkkkkkkkkk."],
	"token": [
		"....kkkkkk....",
		"..kkttttttkk..",
		".kttwwttttttk.",
		".ktwttddddttk.",
		"ktttdtttttdttk",
		"kttdttwwttdttk",
		"kttdtwttwtdttk",
		"kttdttwwttdttk",
		"ktttdtttttdttk",
		".kttTddddTttk.",
		".kTttttttttTk.",
		"..kkTTTTTTkk..",
		"....kkkkkk...."],
	"gem": [
		"...kkkkkkkk...",
		"..kWWpppppPk..",
		".kWWppWppPPPk.",
		"kkkkkkkkkkkkkk",
		"kWpppWWpppPPVk",
		".kWpppWpppPVk.",
		"..kWppWppPVk..",
		"...kWpWpPVk...",
		"....kWpPVk....",
		".....kpVk.....",
		"......kk......"],
	"lock": [
		"..kkkkk..",
		".kSkkkSk.",
		".kSk.kSk.",
		"kkkkkkkkk",
		"kOOOOOOOk",
		"kOOOkOOOk",
		"kOOOkOOOk",
		"kOOOOOOOk",
		"kkkkkkkkk"],
	"gun": [
		"..............k.",
		".kkkkkkkkkkkkkkk",
		"kRRRkSSSSSSSSSSk",
		"kRRRkSSSSSkkkkk.",
		"kRRRkkSSSk......",
		"kRkk.kRkSSk.....",
		"kk..kRRkkSSk....",
		"....kRk..kkk....",
		"....kkk........."],
	"paw": [
		"....kk.kk....",
		"...kRRkRRk...",
		".kkkRRkRRkkk.",
		"kRRkRRkRRkRRk",
		"kRRkkkkkkkRRk",
		".kkkRRRRRkkk.",
		"..kRRRRRRRk..",
		"..kRRRRRRRk..",
		"..kRRRkRRRk..",
		"...kkk.kkk..."],
	"shirt": [
		"..kkk.kkk..",
		".kRRkkkRRk.",
		"kRRRRRRRRRk",
		"kRRRRRRRRRk",
		"kkkRRRRRkkk",
		"..kRRRRRk..",
		"..kRRRRRk..",
		"..kRRRRRk..",
		"..kkkkkkk.."],
	"check": [
		"......kk",
		".....kLk",
		"kk..kLk.",
		"kLkkLk..",
		".kLLk...",
		"..kk...."],
	"star": [
		"....kk....",
		"...kOOk...",
		"kkkkOOkkkk",
		"kOOOOOOOOk",
		".kOOOOOOk.",
		"..kOOOOk..",
		".kOOkkOOk.",
		"kOkk..kkOk",
		"kk......kk"],
	"crate": [
		"kkkkkkkkkkkk",
		"kSSSSSSSSSSk",
		"kSkkkkkkkkSk",
		"kSkSSSSSSkSk",
		"kSkkkkkkkkSk",
		"kSSSSSSSSSSk",
		"kSkkkkkkkkSk",
		"kSkSSSSSSkSk",
		"kSkkkkkkkkSk",
		"kSSSSSSSSSSk",
		"kkkkkkkkkkkk"],
}

static var _cache := {}


## The icon `id` at `scale` screen pixels per icon pixel.
static func texture(id: String, scale := 3) -> ImageTexture:
	var key := "%s@%d" % [id, scale]
	if not _cache.has(key):
		var rows: Array = ICONS[id]
		var image := Image.create_empty(str(rows[0]).length() * scale, rows.size() * scale, false, Image.FORMAT_RGBA8)
		for y in rows.size():
			var row := str(rows[y])
			for x in row.length():
				if PALETTE.has(row[x]):
					image.fill_rect(Rect2i(x * scale, y * scale, scale, scale), PALETTE[row[x]])
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## A TextureRect showing the icon at its own size.
static func rect(id: String, scale := 3) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture(id, scale)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


## The icon for a pass reward ({"tokens"}, {"gems"}, {"money"} or a skin).
static func for_reward(reward: Dictionary) -> String:
	if reward.has("own"):
		return "shirt"
	if reward.has("money"):
		return "cash"
	return "gem" if reward.has("gems") else "token"
