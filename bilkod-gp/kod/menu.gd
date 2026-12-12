class_name Menu
extends CanvasLayer
## Ana menü, duraklatma ve sonuç ekranı. Ok tuşları ya da fareyle kullanılır.

enum { KAPALI, ANA, DURAK, SONUC }

var oyun: Node
var acik := false
var ekran := KAPALI
var secili := 0
var tuval: Control
var _alanlar: Array = []        # [Rect2, satır, yön] fare için
var _kutular := {}
var _sonuc: Yaris
var _zaman := 0.0

const TURLAR := [3, 5, 8]
const ZORLUKLAR := ["Kolay", "Orta", "Zor"]
const IZGARALAR := ["En önde", "Ortada", "En arkada"]

func _ready() -> void:
	layer = 10
	tuval = Control.new()
	tuval.set_anchors_preset(Control.PRESET_FULL_RECT)
	tuval.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tuval)
	tuval.draw.connect(_ciz)
	visible = false

func _process(delta: float) -> void:
	if acik:
		_zaman += delta
		tuval.queue_redraw()

func ac() -> void:
	ekran = ANA
	secili = 6
	_goster()

func durak_ac() -> void:
	ekran = DURAK
	secili = 0
	_goster()

func sonuc_ac(y: Yaris) -> void:
	_sonuc = y
	ekran = SONUC
	secili = 0
	_goster()

func _goster() -> void:
	acik = true
	visible = true
	_zaman = 0.0
	tuval.queue_redraw()

func kapat() -> void:
	acik = false
	visible = false
	ekran = KAPALI

func _satir_sayisi() -> int:
	match ekran:
		ANA:
			return 8
		DURAK:
			return 3
		SONUC:
			return 2
	return 0

func _input(e: InputEvent) -> void:
	if not acik:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for a: Array in _alanlar:
			if (a[0] as Rect2).has_point(tuval.get_local_mouse_position()):
				secili = a[1]
				if a[2] == 0:
					_onay()
				else:
					_degistir(a[2])
				get_viewport().set_input_as_handled()
				return
	if e is InputEventMouseMotion:
		for a: Array in _alanlar:
			if (a[0] as Rect2).has_point(tuval.get_local_mouse_position()) and a[2] == 0:
				secili = a[1]
		return
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion):
		return
	if e.is_echo() and not (e.is_action("sol") or e.is_action("sag")):
		return
	var yakala := true
	if e.is_action_pressed("gaz", true):
		secili = posmod(secili - 1, _satir_sayisi())
	elif e.is_action_pressed("fren", true):
		secili = posmod(secili + 1, _satir_sayisi())
	elif e.is_action_pressed("sol", true):
		_degistir(-1)
	elif e.is_action_pressed("sag", true):
		_degistir(1)
	elif e.is_action_pressed("onay") or (e is InputEventKey and e.pressed and e.physical_keycode == KEY_SPACE):
		_onay()
	elif e.is_action_pressed("durak"):
		if ekran == DURAK:
			oyun.duraklat(false)
		elif ekran == SONUC:
			oyun.menuye_don()
	else:
		yakala = false
	if yakala:
		get_viewport().set_input_as_handled()

func _degistir(yon: int) -> void:
	if ekran != ANA:
		return
	var a: Dictionary = oyun.ayar
	match secili:
		0:
			a["pilot"] = posmod(int(a["pilot"]) + yon, Pilotlar.LISTE.size())
			oyun.vitrin_goster(a["pilot"])
		1:
			a["tur"] = TURLAR[posmod(TURLAR.find(int(a["tur"])) + yon, TURLAR.size())]
		2:
			a["zorluk"] = posmod(int(a["zorluk"]) + yon, 3)
		3:
			a["izgara"] = posmod(int(a["izgara"]) + yon, 3)
		4:
			a["cizgi"] = not a["cizgi"]
		5:
			a["ses"] = not a["ses"]
			oyun.ses.acik = a["ses"]
	oyun.ses.tik()

func _onay() -> void:
	match ekran:
		ANA:
			if secili == 6:
				oyun.yarisi_baslat()
			elif secili == 7:
				oyun.ayar_kaydet()
				get_tree().quit()
			else:
				_degistir(1)
		DURAK:
			if secili == 0:
				oyun.duraklat(false)
			elif secili == 1:
				oyun.yarisi_baslat()
			else:
				oyun.menuye_don()
		SONUC:
			if secili == 0:
				oyun.yarisi_baslat()
			else:
				oyun.menuye_don()

# ---------------------------------------------------------------- çizim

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

func _ciz() -> void:
	_alanlar.clear()
	match ekran:
		ANA:
			_ana()
		DURAK:
			_durak()
		SONUC:
			_sonuc_ciz()

func _ok(merkez: Vector2, yon: float, renk: Color) -> void:
	var b := 9.0
	tuval.draw_colored_polygon(PackedVector2Array([merkez + Vector2(-b * 0.6 * yon, -b), merkez + Vector2(b * 0.7 * yon, 0), merkez + Vector2(-b * 0.6 * yon, b)]), renk)

## Seçenek satırı: başlık solda, değer sağda oklarla.
func _secenek(no: int, r: Rect2, baslik: String, deger: String, deger_renk := Tema.ACIK) -> void:
	var sec := secili == no
	_kutu(r, Color(1, 1, 1, 0.13) if sec else Color(1, 1, 1, 0.05), 10.0, Tema.KIRMIZI if sec else Color(0, 0, 0, 0), 2 if sec else 0)
	_yaz(baslik, r.position + Vector2(20.0, r.size.y * 0.5 + 8.0), 22, Tema.SOLUK, Tema.dar())
	var dx := r.position.x + r.size.x - 300.0
	_ok(Vector2(dx + 16.0, r.position.y + r.size.y * 0.5), -1.0, Tema.ACIK if sec else Tema.SOLUK)
	_ok(Vector2(dx + 284.0, r.position.y + r.size.y * 0.5), 1.0, Tema.ACIK if sec else Tema.SOLUK)
	_yaz(deger, Vector2(dx + 30.0, r.position.y + r.size.y * 0.5 + 9.0), 25, deger_renk, Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, 240.0)
	_alanlar.append([Rect2(dx, r.position.y, 60.0, r.size.y), no, -1])
	_alanlar.append([Rect2(dx + 240.0, r.position.y, 60.0, r.size.y), no, 1])

func _dugme(no: int, r: Rect2, metin: String, ana := false) -> void:
	var sec := secili == no
	var renk := Color(1, 1, 1, 0.07)
	if ana:
		renk = Tema.KIRMIZI if sec else Tema.KIRMIZI.darkened(0.35)
	elif sec:
		renk = Color(1, 1, 1, 0.18)
	_kutu(r, renk, 10.0, Color.WHITE if sec else Color(0, 0, 0, 0), 2 if sec else 0)
	_yaz(metin, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + (11.0 if ana else 9.0)), 30 if ana else 24, Color.WHITE if (sec or ana) else Tema.SOLUK, Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_alanlar.append([r, no, 0])

func _ana() -> void:
	var b := tuval.size
	var a: Dictionary = oyun.ayar
	var p: Dictionary = Pilotlar.LISTE[a["pilot"]]
	var x := 70.0
	var gen := 620.0
	# Sol tarafta koyu geçiş: yazılar okunur, araç sağda görünür.
	tuval.draw_rect(Rect2(0, 0, gen + 150.0, b.y), Color(0.04, 0.05, 0.07, 0.80))
	for k in 24:
		tuval.draw_rect(Rect2(gen + 150.0 + k * 10.0, 0, 10.0, b.y), Color(0.04, 0.05, 0.07, 0.80 * (1.0 - (k + 1) / 25.0)))
	var ust := maxf((b.y - 940.0) * 0.5, 30.0)
	tuval.draw_rect(Rect2(x, ust + 10.0, 12.0, 96.0), Tema.KIRMIZI)
	_yaz("BİLKOD GP", Vector2(x + 32.0, ust + 78.0), 88, Tema.ACIK)
	_yaz("İSTANBUL PARK  ·  5,3 KM  ·  8 ARAÇ", Vector2(x + 34.0, ust + 112.0), 24, Tema.SOLUK, Tema.dar())
	# Pilot kartı
	var ky := ust + 150.0
	var sec := secili == 0
	_kutu(Rect2(x, ky, gen, 172.0), Color(1, 1, 1, 0.13) if sec else Color(1, 1, 1, 0.05), 12.0, Tema.KIRMIZI if sec else Color(0, 0, 0, 0), 2 if sec else 0)
	tuval.draw_rect(Rect2(x + 20.0, ky + 22.0, 8.0, 128.0), p["renk"])
	_yaz("PİLOT VE ARAÇ", Vector2(x + 44.0, ky + 40.0), 20, Tema.SOLUK, Tema.dar())
	_yaz(p["ad"], Vector2(x + 44.0, ky + 88.0), 40, Tema.ACIK)
	_yaz("%s  ·  %s" % [p["takim"], p["arac"]], Vector2(x + 44.0, ky + 122.0), 24, (p["renk"] as Color).lightened(0.3), Tema.dar())
	_yaz("2008 şampiyonluk aracı: daha hafif, daha az güçlü" if p.get("klasik", false) else "2026 aracı: 965 beygir, geçiş gücü bataryası", Vector2(x + 44.0, ky + 150.0), 18, Tema.SOLUK, Tema.normal())
	_yaz("%d" % p["no"], Vector2(x + gen - 150.0, ky + 62.0), 54, Color(1, 1, 1, 0.22), Tema.kalin(), HORIZONTAL_ALIGNMENT_RIGHT, 130.0)
	_ok(Vector2(x + gen - 74.0, ky + 118.0), -1.0, Tema.ACIK if sec else Tema.SOLUK)
	_ok(Vector2(x + gen - 30.0, ky + 118.0), 1.0, Tema.ACIK if sec else Tema.SOLUK)
	_alanlar.append([Rect2(x + gen - 100.0, ky, 50.0, 172.0), 0, -1])
	_alanlar.append([Rect2(x + gen - 50.0, ky, 50.0, 172.0), 0, 1])
	for k in Pilotlar.LISTE.size():
		var nokta := Vector2(x + 44.0 + k * 20.0, ky + 190.0)
		tuval.draw_circle(nokta, 5.0, (Pilotlar.LISTE[k]["renk"] as Color) if k == a["pilot"] else Color(1, 1, 1, 0.22))
	var sy := ky + 214.0
	var sb := 58.0
	var ara := 66.0
	_secenek(1, Rect2(x, sy, gen, sb), "TUR SAYISI", "%d tur" % a["tur"])
	_secenek(2, Rect2(x, sy + ara, gen, sb), "RAKİPLER", ZORLUKLAR[a["zorluk"]], [Tema.YESIL, Tema.SARI, Color("#ff6b5e")][a["zorluk"]])
	_secenek(3, Rect2(x, sy + ara * 2, gen, sb), "START YERİ", IZGARALAR[a["izgara"]])
	_secenek(4, Rect2(x, sy + ara * 3, gen, sb), "YARIŞ ÇİZGİSİ YARDIMI", "Açık" if a["cizgi"] else "Kapalı")
	_secenek(5, Rect2(x, sy + ara * 4, gen, sb), "SES", "Açık" if a["ses"] else "Kapalı")
	_dugme(6, Rect2(x, sy + ara * 5 + 10.0, gen, 82.0), "YARIŞA BAŞLA", true)
	_dugme(7, Rect2(x, sy + ara * 5 + 104.0, gen, 50.0), "ÇIKIŞ")
	var rekor: float = oyun.en_iyi_tur()
	var alt := sy + ara * 5 + 190.0
	if rekor > 0.0:
		_yaz("EN İYİ TURUN   " + Tema.sure_yaz(rekor), Vector2(x, alt), 22, Tema.MOR.lightened(0.25), Tema.dar())
		alt += 34.0
	_tuslar(Vector2(x, minf(alt + 6.0, b.y - 108.0)), gen)
	_yaz("↑ ↓ seç   ← → değiştir   ENTER başlat", Vector2(b.x - 560.0, b.y - 40.0), 20, Color(1, 1, 1, 0.75), Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 520.0)

func _tuslar(yer: Vector2, gen: float) -> void:
	var liste := [["W A S D / OKLAR", "sür"], ["BOŞLUK", "geçiş gücü"], ["C", "kamera"], ["R", "piste dön"], ["ESC", "duraklat"], ["F", "tam ekran"]]
	var x := yer.x
	var y := yer.y
	for t: Array in liste:
		var tg := Tema.dar().get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20.0
		var ag := Tema.normal().get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 22.0
		if x + tg + ag > yer.x + gen:
			x = yer.x
			y += 40.0
		_kutu(Rect2(x, y, tg, 30.0), Color(1, 1, 1, 0.12), 6.0)
		_yaz(t[0], Vector2(x + 10.0, y + 22.0), 18, Tema.ACIK, Tema.dar())
		_yaz(t[1], Vector2(x + tg + 8.0, y + 22.0), 18, Tema.SOLUK, Tema.normal())
		x += tg + ag

func _durak() -> void:
	var b := tuval.size
	tuval.draw_rect(Rect2(Vector2.ZERO, b), Color(0.03, 0.04, 0.06, 0.72))
	var gen := 520.0
	var x := (b.x - gen) * 0.5
	var ust := (b.y - 420.0) * 0.5
	_kutu(Rect2(x - 40.0, ust - 40.0, gen + 80.0, 500.0), Color(0.06, 0.07, 0.10, 0.96), 18.0)
	tuval.draw_rect(Rect2(x, ust, 10.0, 60.0), Tema.KIRMIZI)
	_yaz("DURAKLATILDI", Vector2(x + 28.0, ust + 50.0), 52, Tema.ACIK)
	_dugme(0, Rect2(x, ust + 100.0, gen, 76.0), "DEVAM ET", true)
	_dugme(1, Rect2(x, ust + 192.0, gen, 60.0), "YENİDEN BAŞLA")
	_dugme(2, Rect2(x, ust + 264.0, gen, 60.0), "ANA MENÜ")
	_tuslar(Vector2(x, ust + 350.0), gen)

func _sonuc_ciz() -> void:
	var b := tuval.size
	var y := _sonuc
	tuval.draw_rect(Rect2(Vector2.ZERO, b), Color(0.03, 0.04, 0.06, 0.78))
	var gen := 980.0
	var x := (b.x - gen) * 0.5
	var adet := y.sirali.size()
	var yuk := 150.0 + adet * 50.0 + 150.0
	var ust := maxf((b.y - yuk) * 0.5, 20.0)
	_kutu(Rect2(x - 40.0, ust - 30.0, gen + 80.0, yuk + 50.0), Color(0.06, 0.07, 0.10, 0.97), 18.0)
	tuval.draw_rect(Rect2(x, ust, 10.0, 64.0), Tema.KIRMIZI)
	var ben := y.oyuncu
	var baslik := "YARIŞ SONUCU"
	if ben:
		baslik = "KAZANDIN!" if ben.sira == 1 else ("PODYUM  ·  P%d" % ben.sira if ben.sira <= 3 else "YARIŞ BİTTİ  ·  P%d" % ben.sira)
	_yaz(baslik, Vector2(x + 28.0, ust + 52.0), 54, Tema.SARI if (ben and ben.sira == 1) else Tema.ACIK)
	_yaz("İSTANBUL PARK  ·  %d TUR" % y.tur_sayisi, Vector2(x, ust + 46.0), 24, Tema.SOLUK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, gen)
	var ty := ust + 96.0
	_yaz("SIRA", Vector2(x + 8.0, ty + 22.0), 18, Tema.SOLUK, Tema.dar())
	_yaz("PİLOT", Vector2(x + 110.0, ty + 22.0), 18, Tema.SOLUK, Tema.dar())
	_yaz("TAKIM", Vector2(x + 430.0, ty + 22.0), 18, Tema.SOLUK, Tema.dar())
	_yaz("FARK", Vector2(x + 620.0, ty + 22.0), 18, Tema.SOLUK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 150.0)
	_yaz("EN İYİ TUR", Vector2(x + 800.0, ty + 22.0), 18, Tema.SOLUK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 170.0)
	ty += 34.0
	for k in adet:
		var s := y.sirali[k]
		var sy := ty + k * 50.0
		if s == ben:
			_kutu(Rect2(x, sy, gen, 46.0), Color(1, 1, 1, 0.14), 8.0)
		elif k % 2 == 0:
			_kutu(Rect2(x, sy, gen, 46.0), Color(1, 1, 1, 0.04), 8.0)
		_yaz("%d" % (k + 1), Vector2(x + 8.0, sy + 33.0), 28, [Tema.SARI, Color("#cfd4dc"), Color("#d08a4a")][k] if k < 3 else Tema.SOLUK, Tema.kalin(), HORIZONTAL_ALIGNMENT_CENTER, 50.0)
		tuval.draw_rect(Rect2(x + 84.0, sy + 9.0, 7.0, 28.0), s.pilot["renk"])
		_yaz(s.pilot["ad"] + ("   (SEN)" if s == ben else ""), Vector2(x + 110.0, sy + 32.0), 25, Tema.ACIK, Tema.kalin() if s == ben else Tema.normal())
		_yaz(s.pilot["takim"], Vector2(x + 430.0, sy + 32.0), 22, Tema.SOLUK, Tema.dar())
		var fark := ""
		if k == 0:
			fark = Tema.sure_yaz(s.bitis) if s.bitti else "-"
		elif s.bitti:
			fark = "+%.3f" % (s.bitis - y.sirali[0].bitis)
		else:
			fark = "+%.1f" % maxf(s.fark_sn, 0.0)
		_yaz(fark, Vector2(x + 620.0, sy + 32.0), 23, Tema.ACIK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 150.0)
		_yaz(Tema.sure_yaz(s.en_iyi), Vector2(x + 800.0, sy + 32.0), 23, Tema.MOR.lightened(0.2) if y.en_hizli_kim == s else Tema.ACIK, Tema.dar(), HORIZONTAL_ALIGNMENT_RIGHT, 170.0)
	var dy := ty + adet * 50.0 + 26.0
	_dugme(0, Rect2(x, dy, gen * 0.5 - 10.0, 76.0), "TEKRAR YARIŞ", true)
	_dugme(1, Rect2(x + gen * 0.5 + 10.0, dy, gen * 0.5 - 10.0, 76.0), "ANA MENÜ")
