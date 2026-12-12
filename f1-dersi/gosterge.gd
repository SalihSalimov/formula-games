extends CanvasLayer
## Gösterge: hız, tur süresi, pilot adı ve yaklaşan viraj için fren uyarısı.

var oyun: Node3D
var _hiz: Label
var _birim: Label
var _pilot: Label
var _tur: Label
var _gecmis: Label
var _uyari: Label
var _tuslar: Label

func _ready() -> void:
	_pilot = _yazi(28, Control.PRESET_TOP_LEFT, Vector2(28, 18))
	_tur = _yazi(46, Control.PRESET_CENTER_TOP, Vector2(0, 14))
	_gecmis = _yazi(20, Control.PRESET_CENTER_TOP, Vector2(0, 72))
	_gecmis.modulate = Color(1, 1, 1, 0.8)
	_hiz = _yazi(96, Control.PRESET_BOTTOM_RIGHT, Vector2(-36, -52))
	_birim = _yazi(22, Control.PRESET_BOTTOM_RIGHT, Vector2(-40, -22))
	_birim.text = "km/sa"
	_uyari = _yazi(27, Control.PRESET_CENTER_BOTTOM, Vector2(0, -120))
	_uyari.add_theme_color_override("font_color", Color(1, 0.76, 0.31))
	_tuslar = _yazi(16, Control.PRESET_BOTTOM_LEFT, Vector2(28, -20))
	_tuslar.modulate = Color(1, 1, 1, 0.7)
	_tuslar.text = "W gaz · S fren · A D direksiyon · C kamera · R baştan · 1-8 pilot · F tam ekran"

func _yazi(boyut: int, kose: int, kayma: Vector2) -> Label:
	var y := Label.new()
	y.add_theme_font_size_override("font_size", boyut)
	y.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.9))
	y.add_theme_constant_override("outline_size", maxi(4, boyut / 6))
	add_child(y)
	y.set_anchors_and_offsets_preset(kose)
	y.grow_horizontal = Control.GROW_DIRECTION_BOTH if kose in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM] else (Control.GROW_DIRECTION_BEGIN if kose == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END)
	y.grow_vertical = Control.GROW_DIRECTION_BEGIN if kose in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM] else Control.GROW_DIRECTION_END
	y.position += kayma
	return y

static func sure_yaz(sn: float) -> String:
	return "%d:%04.1f" % [int(sn) / 60, fmod(sn, 60.0)]

func _process(_delta: float) -> void:
	var a: VehicleBody3D = oyun.arac
	visible = a != null
	if a == null:
		return
	var hiz := a.linear_velocity.length()
	_hiz.text = "%d" % roundi(hiz * 3.6)
	_pilot.text = "%s\nİstanbul Park" % a.get_meta("ad", "")
	var t: RefCounted = oyun.takip(a)
	if t == null:
		_tur.text = ""
		_gecmis.text = ""
		_uyari.text = ""
		return
	_tur.text = sure_yaz(t.sure)
	_gecmis.text = "Son %s  ·  En iyi %s" % [sure_yaz(t.son), sure_yaz(t.en_iyi)] if t.en_iyi > 0.0 else ""
	_uyari.text = oyun.pist.fren_uyarisi(t.idx, a.global_position, a.global_basis.z, hiz)
