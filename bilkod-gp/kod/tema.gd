class_name Tema
extends RefCounted
## Ortak yazı tipleri ve renkler.
static var _kalin: Font
static var _normal: Font
static var _dar: Font

const KIRMIZI := Color("#e10600")
const KOYU := Color("#0d0f14")
const PANEL := Color(0.05, 0.06, 0.09, 0.82)
const ACIK := Color("#f3f4f6")
const SOLUK := Color("#9aa3b2")
const MOR := Color("#b44dff")
const YESIL := Color("#22d36b")
const SARI := Color("#ffd21f")

static func _sistem(adlar: Array, agirlik: int, italik := false) -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(adlar)
	f.font_weight = agirlik
	f.font_italic = italik
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.multichannel_signed_distance_field = false
	return f

static func kalin() -> Font:
	if _kalin == null:
		_kalin = _sistem(["Avenir Next", "Helvetica Neue", "Arial"], 800)
	return _kalin

static func normal() -> Font:
	if _normal == null:
		_normal = _sistem(["Avenir Next", "Helvetica Neue", "Arial"], 500)
	return _normal

static func dar() -> Font:
	if _dar == null:
		_dar = _sistem(["Avenir Next Condensed", "DIN Condensed", "Helvetica Neue", "Arial"], 700)
	return _dar

static func sure_yaz(sn: float) -> String:
	if sn <= 0.0:
		return "-:--.---"
	var dk := int(sn / 60.0)
	return "%d:%06.3f" % [dk, sn - dk * 60.0]
