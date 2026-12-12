extends SceneTree
## Ekransız yarış denemesi: yapay zekâ sürücüleri tur atar, süreler ve temaslar ölçülür.
## godot --headless --path . -s testler/test_yaris.gd -- [tohum] [zorluk] [tur]
const DT := 1.0 / 60.0

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var tohum := int(arg[0]) if arg.size() > 0 else 1
	var zorluk := int(arg[1]) if arg.size() > 1 else 2
	var tur := int(arg[2]) if arg.size() > 2 else 2
	var pist: Pist = load("res://veri/istanbul.res")
	var kalan := 0

	# 1) Tek araç, boş pist
	var y := Yaris.new()
	y.kur(pist, [Pilotlar.LISTE[0]], -1, 2, zorluk, tohum)
	var s0: Surucu = y.yarisanlar[0].surucu
	print("tahmini tur: %.2f sn" % s0.tur_tahmini())
	y.isiklari_baslat()
	var en_tasma := -99.0
	var duvar := 0
	var en_hiz := 0.0
	var t := 0.0
	while y.durum != Yaris.BITTI and t < 400.0:
		y.adim(DT)
		t += DT
		var f: Fizik = y.yarisanlar[0].f
		en_tasma = maxf(en_tasma, absf(f.pd) - pist.gen[f.pi])
		en_hiz = maxf(en_hiz, f.hiz_kmh())
		if f.carpma > 0.0:
			duvar += 1
	var a := y.yarisanlar[0]
	print("tek araç: turlar %s, en hızlı %.0f km/sa, pist dışına en çok %.2f m, duvar teması %d" % [str(a.turlar), en_hiz, en_tasma, duvar])
	if a.turlar.size() < 2 or a.turlar[1] < 78.0 or a.turlar[1] > 100.0 or duvar > 0 or en_tasma > 0.3:
		kalan += 1
		print("  KALDI: tek araç turu")

	# 2) Sekiz araçlık yarış
	y = Yaris.new()
	y.kur(pist, Pilotlar.LISTE, -1, tur, zorluk, tohum)
	var temas := [0]
	var sert := [0]
	y.carpisma.connect(func(siddet: float, _o: bool, _a: Yaris.Yarisci, _b: Yaris.Yarisci) -> void:
		temas[0] += 1
		if siddet > 5.0:
			sert[0] += 1)
	y.isiklari_baslat()
	t = 0.0
	duvar = 0
	var geri_konan := 0
	var gecisler := 0
	var onceki_sira := {}
	while y.durum != Yaris.BITTI and t < 200.0 * tur + 60.0:
		y.adim(DT)
		t += DT
		for k in y.yarisanlar:
			if k.f.carpma > 0.0 and k.f.carpma < 100.0:
				pass
			if k.takili > 3.4:
				geri_konan += 1
			if y.durum == Yaris.YARIS and onceki_sira.has(k.no) and onceki_sira[k.no] != k.sira and y.zaman > 15.0:
				gecisler += 1
			onceki_sira[k.no] = k.sira
	print("yarış (tohum %d, zorluk %d): süre %.1f sn, temas %d (sert %d), piste geri konan %d, sıra değişimi %d" % [tohum, zorluk, t, temas[0], sert[0], geri_konan, gecisler / 2])
	for k in y.sirali:
		print("  %d. %s  en iyi %.2f  bitiş %.2f  fark %.2f  %s" % [k.sira, k.pilot["kod"], k.en_iyi, k.bitis, k.fark_sn, "" if k.bitti else "BİTİRMEDİ"])
		if not k.bitti:
			kalan += 1
	if sert[0] > 2 or geri_konan > 0:
		kalan += 1
		print("  KALDI: sert temas ya da takılan araç")
	print("SONUÇ: %s" % ("GEÇTİ" if kalan == 0 else "KALDI (%d)" % kalan))
	quit(1 if kalan > 0 else 0)
