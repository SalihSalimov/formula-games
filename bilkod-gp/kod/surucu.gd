class_name Surucu
extends RefCounted
## Yapay zekâ sürücüsü: yarış çizgisini izler, viraja göre fren yapar,
## öndeki aracı boş taraftan geçer, yanındaki araca yer bırakır.

var f: Fizik
var pist: Pist
var profil := PackedFloat32Array()   # yarış çizgisinde her örnek için hedef hız
var tempo := 1.0                     # hedef hız çarpanı (hata payı)
var yan_ek := 0.0                    # yarış çizgisinden şu anki sapma (sağa artı)
var yan_hedef := 0.0
var tepki := 0.0                     # start ışıklarına tepki gecikmesi
var digerleri: Array[Fizik] = []
var takip := false                   # öndeki araca takıldı mı (gösterge için)
var sikisma := 0.0                   # takılı kalınan süre
var rng := RandomNumberGenerator.new()

const V_UST := 98.0

func kur(fizik: Fizik, p: Pist) -> void:
	f = fizik
	pist = p
	profil_hesapla()
	cizgiye_gore_sifirla()

## Araç yeni bir yere konduğunda: önce düz gider, çizgiye yavaşça yanaşır.
func cizgiye_gore_sifirla() -> void:
	if f.pi >= 0:
		yan_ek = f.pd - pist.cizgi[f.pi]

## Yarış çizgisinin eğriliğinden hız profili: virajda tutuş sınırı,
## sonra geriye doğru fren mesafesi, ileriye doğru hızlanma.
func profil_hesapla() -> void:
	var n := pist.n
	profil.resize(n)
	var mu_e := f.mu * f.tutus * 0.93
	var c := 0.5 * Fizik.HAVA * f.cla / f.kutle
	var cd := 0.5 * Fizik.HAVA * f.cda / f.kutle
	for i in n:
		var k := absf(pist.cizgi_egri[i])
		var payda := k - mu_e * c
		var v := V_UST
		if payda > 1e-5:
			v = minf(sqrt(mu_e * Fizik.G / payda), V_UST)
		profil[i] = v
	for _tur in 2:
		for i in range(n - 1, -1, -1):
			var vn := profil[(i + 1) % n]
			var k := absf(pist.cizgi_egri[i])
			var a_top := mu_e * (Fizik.G + c * vn * vn)
			var a_yan := minf(vn * vn * k, a_top)
			var a_fren := minf(sqrt(maxf(a_top * a_top - a_yan * a_yan, 0.0)) * 0.86, f.fren_g * Fizik.G * 0.9) + cd * vn * vn
			a_fren += Fizik.G * pist.egim[i]
			profil[i] = minf(profil[i], sqrt(vn * vn + 2.0 * maxf(a_fren, 1.0) * pist.cizgi_adim[i]))
	for _tur in 2:
		for i in n:
			var vp := profil[i]
			var k := absf(pist.cizgi_egri[i])
			var a_top := mu_e * (Fizik.G + c * vp * vp)
			var a_yan := minf(vp * vp * k, a_top)
			var cekis := minf(f.guc / (f.kutle * maxf(vp, 7.0)), a_top * 0.55)
			var a := minf(cekis, sqrt(maxf(a_top * a_top - a_yan * a_yan, 0.0))) - cd * vp * vp - Fizik.G * pist.egim[i]
			var j := (i + 1) % n
			profil[j] = minf(profil[j], sqrt(maxf(vp * vp + 2.0 * a * pist.cizgi_adim[i], 1.0)))

## Kusursuz sürüşle bir turun süresi (tahmin).
func tur_tahmini() -> float:
	var t := 0.0
	for i in pist.n:
		t += pist.cizgi_adim[i] / maxf(profil[i], 1.0)
	return t

func surdur(dt: float) -> void:
	var n := pist.n
	var hiz := maxf(f.u, 4.0)
	_trafik(dt, hiz)
	var ileri := 8.0 + hiz * 0.17
	var ih := (f.pi + int(ileri / pist.adim) + 1) % n
	var sinir := maxf(pist.gen[ih] - 1.15, 0.5)
	var d_hedef := clampf(pist.cizgi[ih] + yan_ek, -sinir, sinir)
	var q := pist.p[ih]
	var sg := pist.sag[ih]
	var dx := q.x + sg.x * d_hedef - f.x
	var dz := q.z + sg.y * d_hedef - f.z
	var sn := sin(f.yon)
	var cs := cos(f.yon)
	var b_ileri := -sn * dx - cs * dz
	var b_sol := -cs * dx + sn * dz
	var kavis := 2.0 * b_sol / maxf(b_ileri * b_ileri + b_sol * b_sol, 1.0)
	if b_ileri < 0.0:
		kavis = signf(b_sol) * 0.2     # hedef arkada kaldı: sert dön
	# İleri besleme: istenen yan ivme için gereken lastik kayma açıları.
	var boy := f.aks_arasi()
	var kanat := 0.5 * Fizik.HAVA * f.cla * hiz * hiz
	var fz_on := f.kutle * Fizik.G * f.arka_aks / boy + kanat * f.aero_on
	var fz_arka := f.kutle * Fizik.G * f.on_aks / boy + kanat * (1.0 - f.aero_on)
	var ay := hiz * hiz * kavis
	var pay_on := clampf(f.kutle * ay * f.arka_aks / boy / (f.mu * f.tutus * f.zemin_on * fz_on), -0.985, 0.985)
	var pay_arka := clampf(f.kutle * ay * f.on_aks / boy / (f.mu * f.tutus * f.zemin_arka * 1.05 * fz_arka), -0.985, 0.985)
	var aci_on := tan(asin(pay_on) / Fizik.LASTIK_C) / Fizik.LASTIK_B
	var aci_arka := tan(asin(pay_arka) / Fizik.LASTIK_C) / Fizik.LASTIK_B
	var azami := f.azami_dir(hiz)
	f.dir_hedef = clampf(boy * kavis + aci_on - aci_arka, -azami, azami)

	# Hız
	var hedef := minf(profil[f.pi], profil[(f.pi + 2) % n]) * tempo
	if _hiz_siniri < hedef:
		hedef = _hiz_siniri
	# Çizgiden uzaktayken virajı temkinli al.
	var sapma := absf(f.pd - pist.cizgi[f.pi])
	if sapma > 1.5 and absf(pist.cizgi_egri[ih]) > 0.006:
		hedef *= clampf(1.0 - (sapma - 1.5) * 0.025, 0.86, 1.0)
	if f.pist_disi:
		hedef = minf(hedef, 28.0)
	if takip_yakin:
		hedef *= 0.985       # kalabalıkta biraz pay bırak
	if tepki > 0.0:
		tepki -= dt
		f.gaz = 0.0
		f.fren = 0.0
		return
	var hata := hedef - f.u
	if hata > 0.0:
		f.gaz = clampf(hata * 0.8, 0.0, 1.0)
		f.fren = 0.0
	elif hata < -0.4:
		f.gaz = 0.0
		f.fren = clampf(-hata * (0.7 if takip else 0.30), 0.0, 1.0)
	else:
		f.gaz = 0.0
		f.fren = 0.0
	# Düzlükte öndekine yakınsa geçiş gücünü kullan.
	f.takviye = takip_yakin and absf(pist.cizgi_egri[f.pi]) < 0.002 and f.batarya > 0.3
	f.geri = false

var _hiz_siniri := 1e6
var takip_yakin := false

func _trafik(dt: float, hiz: float) -> void:
	_hiz_siniri = 1e6
	takip = false
	takip_yakin = false
	var n := pist.n
	var s := f.s_konum()
	var ih := (f.pi + int((8.0 + hiz * 0.17) / pist.adim) + 1) % n
	var g := maxf(pist.gen[ih] - 1.15, 0.5)
	var d_alt := -g                 # hedefin yanal sınırları (pist kenarları + yandaki araçlar)
	var d_ust := g
	var acil := false
	var on: Fizik = null
	var on_ds := 1e6
	var gorus := 8.0 + hiz * 0.9
	var c := 0.5 * Fizik.HAVA * f.cla / f.kutle
	var a_guvenli := f.mu * f.tutus * (Fizik.G + c * hiz * hiz) * 0.5
	# Fren bölgesinde ve virajda yeni geçişe kalkışma.
	var bak := int(80.0 / pist.adim)
	var viraj_yakin := absf(pist.cizgi_egri[f.pi]) > 0.005 or profil[(f.pi + bak) % n] < hiz - 3.0 or profil[(f.pi + bak / 2) % n] < hiz - 3.0
	for o in digerleri:
		if o == f:
			continue
		var ds := pist.fark(s, o.s_konum())
		if ds > gorus or ds < -6.0:
			continue
		if ds > 0.0 and ds < 60.0:
			takip_yakin = true
		var dd := o.pd - f.pd
		if absf(ds) < 5.6:
			# Yan yana: araya 2,7 m koy; sıkıştıysam ve gerideysem gazı kes.
			if dd > 0.0:
				d_ust = minf(d_ust, o.pd - 2.7)
			else:
				d_alt = maxf(d_alt, o.pd + 2.7)
			acil = true
			if absf(dd) < 2.25 and ds > 0.3:
				_hiz_siniri = minf(_hiz_siniri, o.u - 2.0)
		elif ds > 0.0:
			if absf(dd) < 2.6:
				if ds < on_ds:
					on = o
					on_ds = ds
			elif ds < 10.0:
				# Çaprazımdaki aracın önüne kırma.
				if dd > 0.0:
					d_ust = minf(d_ust, o.pd - 2.6)
				else:
					d_alt = maxf(d_alt, o.pd + 2.6)
	if on != null:
		var kapanma := hiz - on.u
		var bosluk := on_ds - 6.2
		var taraf := 0.0
		if not viraj_yakin and kapanma > -1.0 and on_ds < 14.0 + maxf(kapanma, 0.0) * 1.5 + hiz * 0.15:
			# Geçmek için boş tarafı seç; seçtikten sonra fikir değiştirme.
			var bos_sag := g - (on.pd + 2.9)
			var bos_sol := (on.pd - 2.9) + g
			if _gecis_tarafi != 0.0 and (bos_sag if _gecis_tarafi > 0.0 else bos_sol) > 0.0:
				taraf = _gecis_tarafi
			elif bos_sag > 0.0 or bos_sol > 0.0:
				var sag_maliyet := absf(on.pd + 2.9 - f.pd) if bos_sag > 0.0 else 1e6
				var sol_maliyet := absf(on.pd - 2.9 - f.pd) if bos_sol > 0.0 else 1e6
				taraf = 1.0 if sag_maliyet < sol_maliyet else -1.0
		_gecis_tarafi = taraf
		if taraf > 0.0:
			d_alt = maxf(d_alt, on.pd + 2.9)
		elif taraf < 0.0:
			d_ust = minf(d_ust, on.pd - 2.9)
		# Öndeki araç yolumdayken: gerekirse onun hızına inebileceğim kadar hızlı git.
		_hiz_siniri = minf(_hiz_siniri, on.u + sqrt(2.0 * a_guvenli * maxf(bosluk - 2.0, 0.0)) - (1.5 if bosluk < 2.0 else 0.0))
		takip = true
	else:
		_gecis_tarafi = 0.0
	if d_alt > d_ust:
		var orta := (d_alt + d_ust) * 0.5
		d_alt = orta
		d_ust = orta
	var d_ist := clampf(clampf(pist.cizgi[ih], d_alt, d_ust), -g, g)
	yan_hedef = d_ist - pist.cizgi[ih]
	yan_ek = move_toward(yan_ek, yan_hedef, (6.0 if acil else clampf(hiz * 0.10, 0.8, 4.0)) * dt)

var _gecis_tarafi := 0.0
