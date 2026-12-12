class_name Yaris
extends RefCounted
## Yarışın kuralları: ızgara, start ışıkları, tur sayımı, sıralama, bitiş.
## Görüntüden bağımsızdır; testler bunu ekransız çalıştırır.

signal isik(sayi: int)            ## yanan ışık sayısı (0 = söndü, yarış başladı)
signal tur_bitti(y: Yarisci)
signal yaris_bitti()
signal carpisma(siddet: float, oyuncu: bool, a: Yarisci, b: Yarisci)

enum { HAZIRLIK, ISIKLAR, YARIS, BITTI }

class Yarisci:
	var no := 0
	var pilot: Dictionary
	var f: Fizik
	var surucu: Surucu
	var oyuncu := false
	var ilerleme := 0.0          # start çizgisinden beri gidilen yol (ızgarada eksi)
	var tur := 0                 # tamamlanan tur
	var tur_basi := 0.0
	var son_tur := 0.0
	var en_iyi := 0.0
	var turlar: Array[float] = []
	var bitti := false
	var bitis := 0.0
	var sira := 0
	var fark_sn := 0.0           # lidere fark (sn)
	var gecis := PackedFloat32Array()   # kontrol noktalarından geçiş zamanları
	var ters := false
	var takili := 0.0

var pist: Pist
var yarisanlar: Array[Yarisci] = []
var sirali: Array[Yarisci] = []
var oyuncu: Yarisci
var tur_sayisi := 3
var zaman := 0.0                 # start ışıkları söndüğünden beri
var durum := HAZIRLIK
var isik_sayisi := 0
var en_hizli_tur := 0.0
var en_hizli_kim: Yarisci
var rng := RandomNumberGenerator.new()
var _isik_zamani := 0.0
var _sonme := 0.0
var bitis_bayragi := false

const KONTROL := 50.0            # kontrol noktası aralığı (m)
const IZGARA_BAS := 5.0
const IZGARA_ARA := 8.0
const IZGARA_YAN := 2.9
const ZORLUK := [
	{"tutus": 0.84, "guc": 0.90, "tempo": 0.985},
	{"tutus": 0.91, "guc": 0.96, "tempo": 0.992},
	{"tutus": 0.975, "guc": 1.0, "tempo": 0.998},
]

## pilotlar: Pilotlar.LISTE öğeleri, ızgara sırasıyla. oyuncu_sira: oyuncunun ızgaradaki yeri (-1 = oyuncu yok).
func kur(p: Pist, pilotlar: Array, oyuncu_sira: int, turlar: int, zorluk: int, tohum := 1) -> void:
	pist = p
	tur_sayisi = turlar
	rng.seed = tohum
	yarisanlar.clear()
	var z: Dictionary = ZORLUK[zorluk]
	for k in pilotlar.size():
		var y := Yarisci.new()
		y.no = k
		y.pilot = pilotlar[k]
		y.f = Fizik.new()
		y.f.kur(pist)
		Pilotlar.arac_ayari(y.f, y.pilot)
		y.oyuncu = k == oyuncu_sira
		var s := -(IZGARA_BAS + IZGARA_ARA * k)
		var d := -IZGARA_YAN if k % 2 == 0 else IZGARA_YAN
		y.f.yerlestir(s, d)
		y.f.tutuluyor = true
		y.ilerleme = s
		if not y.oyuncu:
			y.f.tutus = z["tutus"] * (1.0 + float(y.pilot.get("beceri", 0.0)) + rng.randf_range(-0.006, 0.006))
			y.f.guc *= z["guc"]
			y.surucu = Surucu.new()
			y.surucu.rng.seed = tohum * 31 + k
			y.surucu.kur(y.f, pist)
			y.surucu.tempo = z["tempo"]
		else:
			oyuncu = y
		y.gecis.resize(int(pist.uzunluk * (turlar + 1) / KONTROL) + 8)
		y.gecis.fill(-1.0)
		yarisanlar.append(y)
	var hepsi: Array[Fizik] = []
	for y in yarisanlar:
		hepsi.append(y.f)
	for y in yarisanlar:
		if y.surucu:
			y.surucu.digerleri = hepsi
	sirali = yarisanlar.duplicate()
	durum = HAZIRLIK
	zaman = 0.0
	isik_sayisi = 0
	bitis_bayragi = false
	en_hizli_tur = 0.0
	en_hizli_kim = null
	_sirala()

func isiklari_baslat() -> void:
	durum = ISIKLAR
	_isik_zamani = 0.0
	isik_sayisi = 0
	_sonme = 5.0 + rng.randf_range(0.7, 1.9)

## Oyuncu yarışı bitirince aracını yapay zekâ devralır.
func oyuncuyu_devret() -> void:
	if oyuncu and oyuncu.surucu == null:
		var s := Surucu.new()
		s.kur(oyuncu.f, pist)
		s.tempo = 0.8
		var hepsi: Array[Fizik] = []
		for y in yarisanlar:
			hepsi.append(y.f)
		s.digerleri = hepsi
		oyuncu.surucu = s

func adim(dt: float) -> void:
	match durum:
		ISIKLAR:
			_isik_zamani += dt
			var yanan := mini(int(_isik_zamani), 5)
			if _isik_zamani >= _sonme:
				isik_sayisi = 0
				durum = YARIS
				zaman = 0.0
				for y in yarisanlar:
					y.f.tutuluyor = false
					y.tur_basi = 0.0
					if y.surucu:
						y.surucu.tepki = rng.randf_range(0.16, 0.42)
				isik.emit(0)
			elif yanan != isik_sayisi:
				isik_sayisi = yanan
				isik.emit(yanan)
		YARIS, BITTI:
			zaman += dt
	for y in yarisanlar:
		if y.surucu:
			if y.bitti:
				y.surucu.tempo = 0.55
			y.surucu.surdur(dt)
	for y in yarisanlar:
		var onceki := y.f.s_konum()
		y.f.adim(dt)
		var fark := pist.fark(onceki, y.f.s_konum())
		_ilerlet(y, fark, dt)
	var m := yarisanlar.size()
	# Rüzgâr gölgesi: öndeki aracın 45 metre içinde ve aynı hizadaysan hava direncin azalır.
	for a in m:
		var fa := yarisanlar[a].f
		var en := 0.0
		var sa := fa.s_konum()
		for b in m:
			if a == b:
				continue
			var fb := yarisanlar[b].f
			var ds := pist.fark(sa, fb.s_konum())
			if ds > 4.0 and ds < 45.0 and absf(fb.pd - fa.pd) < 1.6:
				en = maxf(en, 1.0 - (ds - 4.0) / 41.0)
		fa.golge = lerpf(fa.golge, en, 0.08)
	for a in m:
		for b in range(a + 1, m):
			var siddet := Fizik.carpis(yarisanlar[a].f, yarisanlar[b].f)
			if siddet > 0.5:
				carpisma.emit(siddet, yarisanlar[a].oyuncu or yarisanlar[b].oyuncu, yarisanlar[a], yarisanlar[b])
	if durum == YARIS or durum == BITTI:
		_sirala()

func _ilerlet(y: Yarisci, fark: float, dt: float) -> void:
	var onceki := y.ilerleme
	y.ilerleme += fark
	y.ters = fark < -0.02 and y.f.u > 2.0
	if durum != YARIS and durum != BITTI:
		return
	# Takılan yapay zekâ aracı piste geri konur.
	if y.surucu and not y.bitti:
		if absf(y.f.u) < 1.5 and y.surucu.tepki <= 0.0:
			y.takili += dt
			if y.takili > 3.5:
				piste_koy(y)
		else:
			y.takili = 0.0
	if y.ilerleme <= onceki:
		return
	var kn := int(floor(y.ilerleme / KONTROL))
	if kn >= 0 and kn < y.gecis.size() and y.gecis[kn] < 0.0 and int(floor(onceki / KONTROL)) < kn:
		y.gecis[kn] = zaman
	var yeni_tur := int(floor(y.ilerleme / pist.uzunluk))
	if y.ilerleme >= 0.0 and yeni_tur > y.tur and not y.bitti:
		# Çizgiyi geçtiği anı kare içinde ara değerle bul.
		var asim := y.ilerleme - yeni_tur * pist.uzunluk
		var an := zaman - (asim / maxf(fark, 0.01)) * dt
		y.tur = yeni_tur
		y.son_tur = an - y.tur_basi
		y.tur_basi = an
		y.turlar.append(y.son_tur)
		if y.en_iyi <= 0.0 or y.son_tur < y.en_iyi:
			y.en_iyi = y.son_tur
		if en_hizli_tur <= 0.0 or y.son_tur < en_hizli_tur:
			en_hizli_tur = y.son_tur
			en_hizli_kim = y
		if y.tur >= tur_sayisi or bitis_bayragi:
			y.bitti = true
			y.bitis = an
			bitis_bayragi = true
			if y.oyuncu:
				durum = BITTI
				oyuncuyu_devret()
				tur_bitti.emit(y)
				yaris_bitti.emit()
				return
			if oyuncu == null and _hepsi_bitti():
				durum = BITTI
				yaris_bitti.emit()
		tur_bitti.emit(y)

func _hepsi_bitti() -> bool:
	for y in yarisanlar:
		if not y.bitti:
			return false
	return true

func piste_koy(y: Yarisci) -> void:
	var s := y.f.s_konum()
	var d := clampf(y.f.pd, -(pist.gen[y.f.pi] - 2.0), pist.gen[y.f.pi] - 2.0)
	# Başka aracın üstüne konmasın.
	for o in yarisanlar:
		if o != y and absf(pist.fark(s, o.f.s_konum())) < 7.0 and absf(o.f.pd - d) < 2.4:
			d = clampf(o.f.pd + (2.6 if o.f.pd < 0.0 else -2.6), -(pist.gen[y.f.pi] - 1.5), pist.gen[y.f.pi] - 1.5)
	var vites_oncesi := y.f.batarya
	y.f.yerlestir(s, d)
	y.f.batarya = vites_oncesi
	if y.surucu:
		y.surucu.cizgiye_gore_sifirla()
	y.takili = 0.0

func _sirala() -> void:
	sirali.sort_custom(func(a: Yarisci, b: Yarisci) -> bool:
		if a.bitti and b.bitti:
			return a.bitis < b.bitis
		if a.bitti != b.bitti:
			return a.bitti
		return a.ilerleme > b.ilerleme)
	var lider := sirali[0]
	for k in sirali.size():
		var y := sirali[k]
		y.sira = k + 1
		if k == 0:
			y.fark_sn = 0.0
		elif y.bitti and lider.bitti:
			y.fark_sn = y.bitis - lider.bitis
		else:
			# Lider aynı kontrol noktasından ne zaman geçmişti?
			var kn := int(floor(y.ilerleme / KONTROL))
			if kn >= 0 and kn < lider.gecis.size() and lider.gecis[kn] >= 0.0 and y.gecis[kn] >= 0.0:
				y.fark_sn = y.gecis[kn] - lider.gecis[kn]
			else:
				y.fark_sn = (lider.ilerleme - y.ilerleme) / maxf(lider.f.u, 30.0)

## Öndeki araca fark (sn); lider için 0.
func ondekine_fark(y: Yarisci) -> float:
	if y.sira <= 1:
		return 0.0
	return y.fark_sn - sirali[y.sira - 2].fark_sn

func su_anki_tur_suresi(y: Yarisci) -> float:
	return zaman - y.tur_basi
