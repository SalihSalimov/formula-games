extends SceneTree
## Sürüş fiziğinin sayısal testleri. godot --headless --path . -s testler/test_fizik.gd
var gecen := 0
var kalan := 0
const DT := 1.0 / 60.0

func bekle(ad: String, kosul: bool, deger: String = "") -> void:
	if kosul:
		gecen += 1
		print("  GEÇTİ  %s  %s" % [ad, deger])
	else:
		kalan += 1
		print("  KALDI  %s  %s" % [ad, deger])

func yeni(pist: Pist, s := 5.0) -> Fizik:
	var f := Fizik.new()
	f.kur(pist)
	f.yerlestir(s, 0.0)
	return f

func _init() -> void:
	var pist: Pist = load("res://veri/istanbul.res")
	bekle("pist yüklendi", pist != null and pist.n > 2000, "n=%d" % pist.n)
	var kapali := (pist.p[0] - pist.p[pist.n - 1]).length()
	bekle("pist kapalı", kapali < 2.5, "%.2f m" % kapali)
	var dar := true
	var cizgi_ic := true
	for i in pist.n:
		if pist.duvar_sol[i] < pist.gen[i] + 1.1 or pist.duvar_sag[i] < pist.gen[i] + 1.1:
			dar = false
		if absf(pist.cizgi[i]) > pist.gen[i] - 1.0:
			cizgi_ic = false
	bekle("duvarlar pistin dışında", dar)
	bekle("yarış çizgisi pistin içinde", cizgi_ic)
	var k := pist.konum(pist.p[700].x + pist.sag[700].x * 3.0, pist.p[700].z + pist.sag[700].y * 3.0, -1)
	bekle("konum bulma", int(k.x) == 700 and absf(k.z - 3.0) < 0.05, str(k))

	# Yerinde durma
	var f := yeni(pist)
	for i in 120:
		f.adim(DT)
	bekle("gaz yokken yerinde durur", absf(f.u) < 0.3 and absf(f.v) < 0.05, "u=%.3f" % f.u)

	# Kalkış: 0-100 ve 0-200 (start düzlüğü)
	f = yeni(pist)
	f.gaz = 1.0
	var t := 0.0
	var t100 := -1.0
	var t200 := -1.0
	var d5 := 0.0
	var v5 := 0.0
	var yon0 := f.yon
	while t < 12.0:
		f.egim_boy = 0.0
		for a in 4:
			f._alt_adim(DT / 4.0)
		f._vites(DT)
		t += DT
		if t < 5.0:
			d5 = f.yon - yon0
			v5 = f.v
		if t100 < 0.0 and f.hiz_kmh() >= 100.0:
			t100 = t
		if t200 < 0.0 and f.hiz_kmh() >= 200.0:
			t200 = t
	bekle("0-100 km/sa 2,2-3,2 sn", t100 > 2.2 and t100 < 3.2, "%.2f sn" % t100)
	bekle("0-200 km/sa 4,2-6,0 sn", t200 > 4.2 and t200 < 6.0, "%.2f sn" % t200)
	bekle("düz giderken yana kaymaz", absf(d5) < 0.001 and absf(v5) < 0.02, "sapma=%.4f rad" % d5)

	# Son hız: düz bir doğruda (pistten bağımsız) ölçmek için eğimi ve zemini sabitleyen sahte durum
	f = yeni(pist)
	f.gaz = 1.0
	f.u = 80.0
	var son := 0.0
	for i in 60 * 25:
		f.egim_boy = 0.0
		f._alt_adim(DT / 4.0); f._alt_adim(DT / 4.0); f._alt_adim(DT / 4.0); f._alt_adim(DT / 4.0)
		f._vites(DT)
		son = f.hiz_kmh()
	bekle("son hız 320-350 km/sa", son > 320.0 and son < 350.0, "%.0f km/sa" % son)

	# Fren: 300 -> 100
	f.gaz = 0.0
	f.u = 300.0 / 3.6
	f.fren = 1.0
	var yol := 0.0
	var sure := 0.0
	var en_g := 0.0
	while f.hiz_kmh() > 100.0 and sure < 10.0:
		f.egim_boy = 0.0
		for a in 4:
			f._alt_adim(DT / 4.0)
		yol += f.u * DT
		sure += DT
		en_g = maxf(en_g, -f.ax / 9.81)
	bekle("300->100 fren 70-115 m", yol > 70.0 and yol < 115.0, "%.0f m, %.2f sn, en çok %.1f g" % [yol, sure, en_g])
	while absf(f.u) > 0.01 and sure < 20.0:
		for a in 4:
			f._alt_adim(DT / 4.0)
		sure += DT
	bekle("fren aracı durdurur, geri itmez", absf(f.u) < 0.01, "u=%.3f" % f.u)

	# Sabit hızda viraj: tam direksiyonla yan ivme
	for kmh: float in [100.0, 200.0, 280.0]:
		f = yeni(pist)
		f.u = kmh / 3.6
		var en := 0.0
		var donus := 0.0
		for i in 60 * 4:
			f.dir_hedef = f.azami_dir(f.u)
			f.dir_aci = move_toward(f.dir_aci, f.dir_hedef, Fizik.DIR_HIZ * DT)
			f.egim_boy = 0.0
			# hızı sabit tut
			f.gaz = 0.0
			for a in 4:
				f._alt_adim(DT / 4.0)
			f.u = kmh / 3.6
			en = maxf(en, absf(f.ay) / 9.81)
			donus = f.r
		var beklenen := f.yanal_kapasite(f.u) / 9.81
		bekle("%d km/sa viraj tutuşu" % kmh, en > beklenen * 0.8 and en < beklenen * 1.08 and absf(f.v) < f.u * 0.25, "%.2f g (kapasite %.2f g), kayma açısı %.1f°" % [en, beklenen, rad_to_deg(atan2(f.v, f.u))])

	# Ani direksiyon: araç spin atmaz (kayma açısı sınırlı kalır)
	f = yeni(pist)
	f.u = 220.0 / 3.6
	var en_kayma := 0.0
	for i in 60 * 5:
		var yon := 1.0 if (i / 45) % 2 == 0 else -1.0
		f.dir_hedef = f.azami_dir(f.u) * yon
		f.dir_aci = move_toward(f.dir_aci, f.dir_hedef, Fizik.DIR_HIZ * DT)
		f.gaz = 1.0
		for a in 4:
			f._alt_adim(DT / 4.0)
		en_kayma = maxf(en_kayma, absf(rad_to_deg(atan2(f.v, maxf(f.u, 1.0)))))
	bekle("slalomda spin atmaz", en_kayma < 12.0 and f.u > 30.0, "en büyük kayma açısı %.1f°" % en_kayma)

	# Viraj içinde tam gaz ve tam fren: araç dengesini korur
	f = yeni(pist)
	f.u = 120.0 / 3.6
	en_kayma = 0.0
	for i in 60 * 4:
		f.dir_hedef = f.azami_dir(f.u)
		f.dir_aci = move_toward(f.dir_aci, f.dir_hedef, Fizik.DIR_HIZ * DT)
		f.gaz = 1.0 if i < 120 else 0.0
		f.fren = 0.0 if i < 120 else 1.0
		for a in 4:
			f._alt_adim(DT / 4.0)
		en_kayma = maxf(en_kayma, absf(rad_to_deg(atan2(f.v, maxf(f.u, 3.0)))))
		if i == 119:
			print("    gaz evresi sonu: kayma %.1f°, hız %.0f" % [en_kayma, f.hiz_kmh()])
	bekle("virajda tam gaz/tam fren dengeli", en_kayma < 14.0, "en büyük kayma açısı %.1f°" % en_kayma)

	# Duvar: araç duvarı geçemez
	f = yeni(pist, 600.0)
	f.gaz = 1.0
	var en_d := 0.0
	for i in 60 * 8:
		f.dir_hedef = -0.2 if i < 60 else 0.0
		f.adim(DT)
		en_d = maxf(en_d, absf(f.pd) - maxf(pist.duvar_sag[f.pi], pist.duvar_sol[f.pi]))
	bekle("duvar aracı durdurur", en_d < 0.05, "taşma %.2f m" % en_d)

	# Geri vites
	f = yeni(pist)
	f.geri = true
	f.gaz = 1.0
	for i in 120:
		f.adim(DT)
	bekle("geri vites çalışır", f.u < -3.0 and f.u > -12.0, "u=%.1f" % f.u)

	print("\nSONUÇ: %d geçti, %d kaldı" % [gecen, kalan])
	quit(1 if kalan > 0 else 0)
