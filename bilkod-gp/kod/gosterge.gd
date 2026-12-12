class_name Gosterge
extends CanvasLayer
## Yarış ekranı: sıralama kulesi, hız/vites/devir, geçiş gücü, tur süreleri, harita, mesajlar.

var yaris: Yaris
var oyun: Node
var tuval: Control
var _mesaj := ""
var _mesaj_renk := Color.WHITE
var _mesaj_sure := 0.0
var _mesaj_toplam := 1.0
var _zaman := 0.0
var _harita := PackedVector2Array()
var _harita_kutu := Rect2()
var _kutular := {}
var _disarda := 0.0
var giris := 0.0          # 0..1 start öncesi tanıtım yazısı

func _ready() -> void:
	layer = 5
	tuval = Control.new()
	tuval.set_anchors_preset(Control.PRESET_FULL_RECT)
	tuval.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tuval)
	tuval.draw.connect(_ciz)
	visible = false

func gizle() -> void:
	visible = false

func baslat(y: Yaris, o: Node) -> void:
	yaris = y
	oyun = o
	visible = true
	_mesaj_sure = 0.0
	_disarda = 0.0
	# Pist haritası: 220 birimlik kutuya sığdır.
	var p := yaris.pist
	var enaz := Vector2(1e9, 1e9)
	var enfazla := Vector2(-1e9, -1e9)
	for q in p.p:
		enaz = enaz.min(Vector2(q.x, q.z))
		enfazla = enfazla.max(Vector2(q.x, q.z))
	_harita_kutu = Rect2(enaz, enfazla - enaz)
	_harita.clear()
	for i in range(0, p.n, 6):
		_harita.append(_haritaya(p.p[i].x, p.p[i].z))
	_harita.append(_harita[0])

const HARITA_BOY := 230.0

func _haritaya(x: float, z: float) -> Vector2:
	var olcek := HARITA_BOY / maxf(_harita_kutu.size.x, _harita_kutu.size.y)
	var bos := (Vector2(HARITA_BOY, HARITA_BOY) - _harita_kutu.size * olcek) * 0.5
	return bos + (Vector2(x, z) - _harita_kutu.position) * olcek

func mesaj(m: String, renk: Color, sure: float) -> void:
	_mesaj = m
	_mesaj_renk = renk
	_mesaj_sure = sure
	_mesaj_toplam = sure

func guncelle(dt: float) -> void:
	_zaman += dt
	_mesaj_sure = maxf(_mesaj_sure - dt, 0.0)
	if yaris and yaris.oyuncu:
		var f := yaris.oyuncu.f
		if (f.pist_disi or f.carpma > 0.5 or yaris.oyuncu.ters) and absf(f.u) < 12.0 and yaris.durum == Yaris.YARIS:
			_disarda += dt
		elif absf(f.u) > 20.0 and not f.pist_disi:
			_disarda = 0.0
	tuval.queue_redraw()

# ---------------------------------------------------------------- çizim yardımcıları

func _kutu(r: Rect2, renk: Color, yaricap := 10.0, kenar := Color(0, 0, 0, 0), kenar_kalin := 0) -> void:
	var anahtar := "%s|%s|%s|%d" % [renk.to_html(), yaricap, kenar.to_html(), kenar_kalin]
	var sb: StyleBoxFlat = _kutular.get(anahtar)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = renk
		sb.set_corner_radius_all(int(yaricap))
		sb.anti_aliasing = true
		if kenar_kalin > 0:
			sb.border_color = kenar
			sb.set_border_width_all(kenar_kalin)
		_kutular[anahtar] = sb
	tuval.draw_style_box(sb, r)

func _yaz(metin: String, yer: Vector2, boyut: int, renk: Color, yazi: Font = null, hiza := HORIZONTAL_ALIGNMENT_LEFT, gen := -1.0) -> void:
	if yazi == null:
		yazi = Tema.kalin()
	tuval.draw_string(yazi, yer, metin, hiza, gen, boyut, renk)

func _fark_yaz(sn: float) -> String:
	if sn >= 60.0:
		return "+%d:%04.1f" % [int(sn / 60.0), fmod(sn, 60.0)]
	return "+%.3f" % sn if sn < 10.0 else "+%.2f" % sn

# ---------------------------------------------------------------- çizim

func _ciz() -> void:
	if yaris == null:
		return
	var b := tuval.size
	var y := yaris.oyuncu
	_kule()
	if y:
		_sayaclar(b, y)
		_sureler(b, y)
		_sira(b, y)
	_harita_ciz(b)
	_isiklar(b)
	_orta(b, y)

func _kule() -> void:
	var x := 36.0
	var ust := 36.0
	var gen := 286.0
	var satir := 40.0
	var adet := yaris.sirali.size()
	_kutu(Rect2(x, ust, gen, 54.0 + adet * satir + 8.0), Tema.PANEL, 12.0)
	tuval.draw_rect(Rect2(x + 14.0, ust + 14.0, 6.0, 28.0), Tema.KIRMIZI)
	var lider := yaris.sirali[0]
	var tur := clampi(lider.tur + 1, 1, yaris.tur_sayisi)
	_yaz("TUR", Vector2(x + 30.0, ust + 38.0), 22, Tema.SOLUK, Tema.dar())
	_yaz("%d" % tur, Vector2(x + 76.0, ust + 39.0), 28, Tema.ACIK)
	_yaz("/ %d" % yaris.tur_sayisi, Vector2(x + 76.0 + (38.0 if tur >= 10 else 22.0), ust + 38.0), 22, Tema.SOLUK, Tema.dar())
	if yaris.bitis_bayragi:
		_dama(Rect2(x + gen - 62.0, ust + 14.0, 44.0, 28.0))
	for k in adet:
		var s := yaris.sirali[k]
		var sy := ust + 54.0 + k * satir
		var benim := s == yaris.oyuncu
		if benim:
			_kutu(Rect2(x + 6.0, sy + 2.0, gen - 12.0, satir - 4.0), Color(1, 1, 1, 0.16), 6.0)
		_yaz("%d" % (k + 1), Vector2(x + 12.0, sy + 28.0), 22, Tema.ACIK if benim else Tema.SOLUK, Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, 26.0)
		tuval.draw_rect(Rect2(x + 46.0, sy + 8.0, 6.0, satir - 16.0), s.pilot["renk"])
		_yaz(s.pilot["kod"], Vector2(x + 62.0, sy + 28.0), 23, Tema.ACIK)
		var metin := ""
		var renk := Tema.SOLUK
		if k == 0:
			metin = "LİDER" if not s.bitti else "BİTTİ"
		elif yaris.durum == Yaris.HAZIRLIK or yaris.durum == Yaris.ISIKLAR:
			metin = ""
		else:
			metin = _fark_yaz(maxf(s.fark_sn, 0.0))
		if yaris.en_hizli_kim == s:
			tuval.draw_circle(Vector2(x + 134.0, sy + satir * 0.5), 5.0, Tema.MOR)
		_yaz(metin, Vector2(x + 140.0, sy + 27.0), 20, renk, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, gen - 156.0)

func _dama(r: Rect2) -> void:
	var k := r.size.y / 4.0
	for sy in 4:
		for sx in int(r.size.x / k):
			tuval.draw_rect(Rect2(r.position + Vector2(sx * k, sy * k), Vector2(k, k)), Color.WHITE if (sx + sy) % 2 == 0 else Color.BLACK)

func _sayaclar(b: Vector2, y: Yaris.Yarisci) -> void:
	var f := y.f
	var gen := 430.0
	var yuk := 218.0
	var x := b.x - gen - 36.0
	var ust := b.y - yuk - 36.0
	_kutu(Rect2(x, ust, gen, yuk), Tema.PANEL, 14.0)
	# Devir ışıkları
	var oran := clampf((f.devir - f.devir_rolanti) / (f.devir_ust - f.devir_rolanti), 0.0, 1.0)
	const ADET := 15
	var lg := (gen - 44.0) / ADET
	for k in ADET:
		var esik := 0.40 + 0.58 * float(k) / (ADET - 1)
		var renk := Tema.YESIL if k < 5 else (Tema.KIRMIZI if k < 10 else Color("#3d7bff"))
		var yanik := oran >= esik
		if oran > 0.985 and int(_zaman * 14.0) % 2 == 0:
			yanik = false
		_kutu(Rect2(x + 22.0 + k * lg, ust + 18.0, lg - 5.0, 14.0), renk if yanik else Color(1, 1, 1, 0.10), 4.0)
	# Vites
	_kutu(Rect2(x + 22.0, ust + 48.0, 104.0, 118.0), Color(1, 1, 1, 0.07), 10.0)
	var vites := "G" if f.geri and f.u < 0.5 else str(f.vites)
	_yaz(vites, Vector2(x + 22.0, ust + 142.0), 96, Tema.ACIK, Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, 104.0)
	# Hız
	_yaz("%d" % int(round(f.hiz_kmh())), Vector2(x + 132.0, ust + 130.0), 100, Tema.ACIK, Tema.kalin(), HORIZONTAL_ALIGNMENT_RIGHT, 214.0)
	_yaz("KM/S", Vector2(x + 132.0, ust + 162.0), 22, Tema.SOLUK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 210.0)
	# Gaz ve fren
	var cy := ust + 56.0
	var cb := 84.0
	tuval.draw_rect(Rect2(x + 366.0, cy, 14.0, cb), Color(1, 1, 1, 0.10))
	tuval.draw_rect(Rect2(x + 388.0, cy, 14.0, cb), Color(1, 1, 1, 0.10))
	var gaz := f.gaz if not f.geri else 0.0
	tuval.draw_rect(Rect2(x + 366.0, cy + cb * (1.0 - gaz), 14.0, cb * gaz), Tema.YESIL)
	tuval.draw_rect(Rect2(x + 388.0, cy + cb * (1.0 - f.fren), 14.0, cb * f.fren), Tema.KIRMIZI)
	# Geçiş gücü
	var by := ust + yuk - 38.0
	var bg := gen - 44.0 - 150.0
	_yaz("GEÇİŞ GÜCÜ", Vector2(x + 22.0, by + 17.0), 19, Tema.SARI if f.takviye_acik else Tema.SOLUK, Tema.dar())
	_kutu(Rect2(x + 22.0 + 110.0, by, bg, 20.0), Color(1, 1, 1, 0.10), 6.0)
	var dolu := clampf(f.batarya, 0.0, 1.0)
	if dolu > 0.02:
		var br := Tema.SARI if f.takviye_acik else (Color("#35c6ff") if dolu > 0.3 else Color("#ff7a3d"))
		_kutu(Rect2(x + 22.0 + 110.0, by, bg * dolu, 20.0), br, 6.0)
	_yaz("BOŞLUK", Vector2(x + gen - 58.0, by + 16.0), 16, Tema.SOLUK, Tema.dar())
	if f.golge > 0.25 and f.u > 30.0:
		_yaz("RÜZGÂR GÖLGESİ", Vector2(x, ust - 14.0), 20, Color("#35c6ff"), Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, gen)

func _sureler(b: Vector2, y: Yaris.Yarisci) -> void:
	var gen := 300.0
	var x := b.x - gen - 36.0
	var ust := 36.0
	_kutu(Rect2(x, ust, gen, 136.0), Tema.PANEL, 12.0)
	var simdi := yaris.su_anki_tur_suresi(y) if yaris.durum == Yaris.YARIS and not y.bitti else 0.0
	_yaz("TUR SÜRESİ", Vector2(x + 18.0, ust + 30.0), 18, Tema.SOLUK, Tema.dar())
	_yaz(Tema.sure_yaz(simdi) if simdi > 0.0 else "0:00.000", Vector2(x + 18.0, ust + 68.0), 38, Tema.ACIK, Tema.kalin(), HORIZONTAL_ALIGNMENT_RIGHT, gen - 36.0)
	_yaz("SON", Vector2(x + 18.0, ust + 98.0), 18, Tema.SOLUK, Tema.dar())
	var son_renk := Tema.ACIK
	if y.son_tur > 0.0 and y.son_tur <= y.en_iyi + 0.0005:
		son_renk = Tema.MOR if yaris.en_hizli_kim == y else Tema.YESIL
	_yaz(Tema.sure_yaz(y.son_tur), Vector2(x + 18.0, ust + 98.0), 22, son_renk, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, gen - 36.0)
	_yaz("EN İYİ", Vector2(x + 18.0, ust + 124.0), 18, Tema.SOLUK, Tema.dar())
	_yaz(Tema.sure_yaz(y.en_iyi), Vector2(x + 18.0, ust + 124.0), 22, Tema.ACIK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, gen - 36.0)

func _sira(b: Vector2, y: Yaris.Yarisci) -> void:
	var x := 36.0
	var ust := b.y - 150.0 - 36.0
	_kutu(Rect2(x, ust, 286.0, 150.0), Tema.PANEL, 14.0)
	_yaz("P", Vector2(x + 20.0, ust + 104.0), 54, Tema.SOLUK, Tema.kalin())
	_yaz("%d" % y.sira, Vector2(x + 56.0, ust + 108.0), 104, Tema.ACIK)
	_yaz("/ %d" % yaris.sirali.size(), Vector2(x + 56.0 + (124.0 if y.sira >= 10 else 66.0), ust + 106.0), 30, Tema.SOLUK, Tema.dar())
	if yaris.durum == Yaris.YARIS or yaris.durum == Yaris.BITTI:
		if y.sira > 1:
			var on := yaris.sirali[y.sira - 2]
			_yaz("%s  %s" % [on.pilot["kod"], _fark_yaz(maxf(yaris.ondekine_fark(y), 0.0))], Vector2(x + 150.0, ust + 56.0), 20, Tema.SOLUK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 120.0)
		if y.sira < yaris.sirali.size():
			var arka := yaris.sirali[y.sira]
			_yaz("%s  %s" % [arka.pilot["kod"], _fark_yaz(maxf(yaris.ondekine_fark(arka), 0.0)).replace("+", "-")], Vector2(x + 150.0, ust + 84.0), 20, Tema.SOLUK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 120.0)
	_yaz(y.pilot["ad"].to_upper(), Vector2(x + 20.0, ust + 136.0), 17, y.pilot["renk"].lightened(0.25), Tema.dar())

func _harita_ciz(b: Vector2) -> void:
	var kose := Vector2(b.x - HARITA_BOY - 56.0, 190.0)
	_kutu(Rect2(kose - Vector2(14, 14), Vector2(HARITA_BOY + 28.0, HARITA_BOY + 28.0)), Color(0.05, 0.06, 0.09, 0.55), 12.0)
	tuval.draw_set_transform(kose)
	tuval.draw_polyline(_harita, Color(0, 0, 0, 0.6), 9.0, true)
	tuval.draw_polyline(_harita, Color(0.93, 0.94, 0.96), 4.5, true)
	var p0 := _harita[0]
	tuval.draw_rect(Rect2(p0 - Vector2(2, 7), Vector2(4, 14)), Tema.KIRMIZI)
	for k in range(yaris.sirali.size() - 1, -1, -1):
		var s := yaris.sirali[k]
		if s == yaris.oyuncu:
			continue
		var q := _haritaya(s.f.x, s.f.z)
		tuval.draw_circle(q, 6.5, Color(0, 0, 0, 0.8))
		tuval.draw_circle(q, 5.0, s.pilot["renk"])
	if yaris.oyuncu:
		var q := _haritaya(yaris.oyuncu.f.x, yaris.oyuncu.f.z)
		tuval.draw_circle(q, 10.0, Color(0, 0, 0, 0.85))
		tuval.draw_circle(q, 8.0, Color.WHITE)
		tuval.draw_circle(q, 5.0, yaris.oyuncu.pilot["renk"])
	tuval.draw_set_transform(Vector2.ZERO)

func _isiklar(b: Vector2) -> void:
	if yaris.durum != Yaris.ISIKLAR and yaris.durum != Yaris.HAZIRLIK:
		return
	if giris < 0.55:
		return
	var gen := 5 * 84.0 + 28.0
	var x := (b.x - gen) * 0.5
	var ust := 70.0
	_kutu(Rect2(x, ust, gen, 110.0), Color(0.03, 0.03, 0.04, 0.92), 16.0)
	for k in 5:
		var m := Vector2(x + 14.0 + 42.0 + k * 84.0, ust + 55.0)
		var yanik := k < yaris.isik_sayisi
		if yanik:
			tuval.draw_circle(m, 38.0, Color(1.0, 0.1, 0.05, 0.25))
		tuval.draw_circle(m, 30.0, Color("#ff1a12") if yanik else Color("#2b0b0b"))

func _orta(b: Vector2, y: Yaris.Yarisci) -> void:
	# Start öncesi tanıtım
	if yaris.durum == Yaris.HAZIRLIK or (yaris.durum == Yaris.ISIKLAR and giris < 1.0):
		var a := clampf(giris * 4.0, 0.0, 1.0) * clampf((1.0 - giris) * 5.0, 0.0, 1.0)
		if a > 0.01:
			var gen := 760.0
			var x := (b.x - gen) * 0.5
			var ust := b.y - 210.0
			_kutu(Rect2(x, ust, gen, 112.0), Color(0.05, 0.06, 0.09, 0.85 * a), 14.0)
			tuval.draw_rect(Rect2(x + 22.0, ust + 22.0, 8.0, 68.0), Color(Tema.KIRMIZI, a))
			_yaz("İSTANBUL PARK", Vector2(x + 48.0, ust + 58.0), 44, Color(Tema.ACIK, a))
			_yaz("%d TUR  ·  5,3 KM  ·  14 VİRAJ" % yaris.tur_sayisi, Vector2(x + 48.0, ust + 92.0), 24, Color(Tema.SOLUK, a), Tema.dar())
	if _mesaj_sure > 0.0:
		var a := clampf(_mesaj_sure * 3.0, 0.0, 1.0) * clampf((_mesaj_toplam - _mesaj_sure) * 8.0, 0.0, 1.0)
		var boyut := 46
		var gen := Tema.kalin().get_string_size(_mesaj, HORIZONTAL_ALIGNMENT_LEFT, -1, boyut).x + 80.0
		var x := (b.x - gen) * 0.5
		var ust := 214.0
		_kutu(Rect2(x, ust, gen, 74.0), Color(0.05, 0.06, 0.09, 0.85 * a), 12.0)
		_yaz(_mesaj, Vector2(x, ust + 53.0), boyut, Color(_mesaj_renk, a), Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, gen)
	if y == null:
		return
	if y.ters and yaris.durum == Yaris.YARIS and int(_zaman * 3.0) % 2 == 0:
		var gen := 360.0
		_kutu(Rect2((b.x - gen) * 0.5, 310.0, gen, 70.0), Color(0.85, 0.05, 0.0, 0.9), 12.0)
		_yaz("TERS YÖN", Vector2((b.x - gen) * 0.5, 360.0), 44, Color.WHITE, Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, gen)
	elif _disarda > 2.0 and y.surucu == null:
		var gen := 470.0
		_kutu(Rect2((b.x - gen) * 0.5, b.y - 150.0, gen, 56.0), Color(0.05, 0.06, 0.09, 0.85), 12.0)
		_yaz("R  ·  PİSTE GERİ DÖN", Vector2((b.x - gen) * 0.5, b.y - 111.0), 30, Tema.ACIK, Tema.dar(), HORIZONTAL_ALIGNMENT_CENTER, gen)
