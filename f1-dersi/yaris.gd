extends CanvasLayer
## Yarış: beş kırmızı ışık sırayla yanar, hepsi söndüğünde yarış başlar.
## Sıralamayı gösterir, tur bitince sonucu yazar. R yarışı baştan başlatır.

const BITIS := 1.0      # yarışın uzunluğu: 1.0 tam tur (5,3 km), 0.25 çeyrek tur (kısa sprint)
enum { ISIKLAR, YARIS, BITTI }

var oyun: Node3D
var durum := ISIKLAR
var _zaman := 0.0
var _sonme := 6.0
var _yaris_suresi := 0.0
var _isiklar: Array[Panel] = []
var _kutu: HBoxContainer
var _sira: Label
var _sonuc: Label

func _ready() -> void:
	_kutu = HBoxContainer.new()
	_kutu.add_theme_constant_override("separation", 18)
	add_child(_kutu)
	for i in 5:
		var isik := Panel.new()
		isik.custom_minimum_size = Vector2(58, 58)
		_kutu.add_child(isik)
		_isiklar.append(isik)
	_kutu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_kutu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_kutu.position.y = 130
	_sira = _yazi(54, Control.PRESET_TOP_RIGHT, Vector2(-34, 14))
	_sira.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sonuc = _yazi(64, Control.PRESET_CENTER, Vector2.ZERO)
	_sonuc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sonuc.grow_vertical = Control.GROW_DIRECTION_BOTH
	_sonuc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if oyun.pist and BITIS < 1.0:
		_bitis_kapisi()
	oyun.yeniden_basladi.connect(_basla)
	_basla()

func _hedef() -> float:
	return oyun.pist.lap_length * BITIS if oyun.pist else 0.0

# Sprint bitişine damalı çizgi ve tabela kurar.
func _bitis_kapisi() -> void:
	var p: Node3D = oyun.pist
	var i := 0
	while p.station[i] < _hedef():
		i += 1
	var w: float = p.widths[i]
	for parca: Array in [[-w - 1.0, 3.6, Vector3(0.5, 7.2, 0.8)], [w + 1.0, 3.6, Vector3(0.5, 7.2, 0.8)], [0.0, 7.0, Vector3(w * 2.0 + 2.5, 1.7, 0.8)]]:
		var kutu := MeshInstance3D.new()
		var sekil := BoxMesh.new()
		sekil.size = parca[2]
		var renk := StandardMaterial3D.new()
		renk.albedo_color = Color("#212d35")
		sekil.material = renk
		kutu.mesh = sekil
		kutu.transform = p._pose(i, parca[0], parca[1])
		p.add_child(kutu)
	for k in int(w * 2.0):
		var kare := MeshInstance3D.new()
		var sekil := BoxMesh.new()
		sekil.size = Vector3(1.0, 0.03, 0.7)
		var renk := StandardMaterial3D.new()
		renk.albedo_color = Color("#15171c") if k % 2 else Color("#e4e1d7")
		sekil.material = renk
		kare.mesh = sekil
		kare.transform = p._pose(i, -w + 0.5 + k, 0.02)
		p.add_child(kare)
	var yazi := Label3D.new()
	yazi.text = "BİTİŞ"
	yazi.font_size = 52
	yazi.pixel_size = 0.023
	yazi.double_sided = true
	var yer: Transform3D = p._pose(i, 0.0, 7.05)
	yer.origin -= yer.basis.z * 0.48
	yer.basis = yer.basis.rotated(Vector3.UP, PI)
	yazi.transform = yer
	p.add_child(yazi)

func _yazi(boyut: int, kose: int, kayma: Vector2) -> Label:
	var y := Label.new()
	y.add_theme_font_size_override("font_size", boyut)
	y.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.9))
	y.add_theme_constant_override("outline_size", 10)
	add_child(y)
	y.set_anchors_and_offsets_preset(kose)
	y.position += kayma
	return y

func suruyor() -> bool:
	return durum == YARIS

func _basla() -> void:
	durum = ISIKLAR
	oyun.kilit = true
	_zaman = 0.0
	_sonme = 5.0 + randf_range(0.7, 1.6)
	_yaris_suresi = 0.0
	_sonuc.text = ""
	_kutu.visible = true
	_boya(0)

func _boya(yanan: int) -> void:
	for i in _isiklar.size():
		var stil := StyleBoxFlat.new()
		stil.set_corner_radius_all(29)
		stil.bg_color = Color("#ff2a1f") if i < yanan else Color(0.08, 0.09, 0.11, 0.85)
		stil.set_border_width_all(4)
		stil.border_color = Color(0.02, 0.02, 0.03)
		_isiklar[i].add_theme_stylebox_override("panel", stil)

func _process(delta: float) -> void:
	var a: VehicleBody3D = oyun.arac
	if a == null:
		return
	_sira.text = "P%d / %d" % [oyun.sira(a), oyun.araclar.size()] if oyun.araclar.size() > 1 else ""
	match durum:
		ISIKLAR:
			_zaman += delta
			_boya(clampi(int(_zaman), 0, 5))
			if _zaman >= _sonme:
				_boya(0)
				oyun.kilit = false
				durum = YARIS
		YARIS:
			_yaris_suresi += delta
			if _yaris_suresi > 1.5:
				_kutu.visible = false
			var t: RefCounted = oyun.takip(a)
			if t and t.mesafe >= _hedef():
				durum = BITTI
				var sure := "%d:%04.1f" % [int(_yaris_suresi) / 60, fmod(_yaris_suresi, 60.0)]
				if oyun.araclar.size() > 1:
					_sonuc.text = "YARIŞ BİTTİ\nP%d  ·  %s" % [oyun.sira(a), sure]
				else:
					_sonuc.text = "BİTTİ\n%s" % sure
