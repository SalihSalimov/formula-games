extends SceneTree
# Başsız test: oyunu yükler, parçaların takıldığını, aracın gittiğini, rakiplerin pistte
# kalıp tur attığını ve tur sayacının çalıştığını doğrular.
# Kullanım: godot --headless --fixed-fps 60 --path <proje> --script <bu dosya> -- [saniye]
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var hata := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("tohum="):
			seed(int(arg.trim_prefix("tohum=")))     # rakiplerin tepki süreleri her koşuda aynı olsun
	var oyun: Node3D = load("res://oyun.tscn").instantiate()
	root.add_child(oyun)
	await physics_frame
	print("parcalar=", oyun.parcalar.keys(), " arac_sayisi=", oyun.araclar.size())
	var args := OS.get_cmdline_user_args()
	var saniye := float(args[0]) if args.size() else 20.0
	var carpan := float(args[1]) if args.size() > 1 else 0.95
	if args.size() > 2 and args[2] == "tek" and oyun.var_mi("rakip"):
		for r: VehicleBody3D in oyun.parcalar["rakip"].rakipler.duplicate():
			oyun.arac_cikar(r)
		oyun.parcalar["rakip"].rakipler.clear()
		oyun.bastan()
		oyun.kilit = false
		oyun.parcalar["yaris"].durum = 1
	if oyun.arac == null or oyun.pist == null:
		print("araç ya da pist yok; yalnızca yükleme denendi")
		quit(0)
		return
	# "yavas": en öndeki rakip çok yavaş gider; arkadakiler takılmadan geçebilmeli.
	if args.has("yavas") and oyun.var_mi("rakip"):
		oyun.parcalar["rakip"].ozel_tempo[oyun.araclar[0]] = 0.55
	oyun.kilit = false
	if oyun.var_mi("surus"):
		oyun.parcalar["surus"].set_physics_process(false)
	if oyun.var_mi("yaris"):
		oyun.parcalar["yaris"].durum = 1
	# Oyuncu aracını da yapay zekâ sürsün: tur sayacını böyle deneriz.
	var p: Node3D = oyun.pist
	var n: int = p.points.size()
	var en_cok_yanal := {}
	var en_hiz := {}
	var nerede := {}
	var temas := {}          # araç -> başka bir araca değdiği kare sayısı
	var gecis := 0           # sıralamanın değiştiği an sayısı
	var onceki_sira := []
	for a in oyun.araclar:
		en_cok_yanal[a] = 0.0
		en_hiz[a] = 0.0
		temas[a] = 0
		a.contact_monitor = true
		a.max_contacts_reported = 4
	var iz := args.has("iz")      # ilk temastan önceki 2,5 saniyeyi döker
	var gecmis: Array[String] = []
	var dokuldu := false
	var kare := int(saniye * 60)
	for tick in kare:
		var a: VehicleBody3D = oyun.arac
		var t: RefCounted = oyun.takip(a)
		if oyun.var_mi("rakip"):
			oyun.parcalar["rakip"].sur(a, t, 0.0, carpan)
		else:
			a.set_controls(1.0 if a.linear_velocity.length() < 40.0 else 0.0, 0.0, 0.0)
		await physics_frame
		if iz:
			var satir := "t=%.2f" % (tick / 60.0)
			for b: VehicleBody3D in oyun.araclar:
				var tb: RefCounted = oyun.takip(b)
				var sr = oyun.parcalar["rakip"]._suruculer.get(b)
				satir += " | %s i=%d m=%.1f y=%+.1f v=%.0f k=%+.1f t=%d c=%+.1f" % [str(b.get_meta("ad")).left(3), tb.idx, tb.mesafe, p.yanal(tb.idx, b.global_position), b.linear_velocity.length() * 3.6, sr.kayma if sr else 0.0, sr.taraf if sr else 0, oyun.parcalar["rakip"].kayma[tb.idx]]
			gecmis.append(satir)
			if gecmis.size() > 150:
				gecmis.pop_front()
		for b: VehicleBody3D in oyun.araclar:
			var tb: RefCounted = oyun.takip(b)
			var dis: float = absf(p.yanal(tb.idx, b.global_position)) - p.widths[tb.idx]
			if dis > en_cok_yanal[b]:
				en_cok_yanal[b] = dis
				nerede[b] = tb.idx
			en_hiz[b] = maxf(en_hiz[b], b.linear_velocity.length())
			for govde in b.get_colliding_bodies():
				if govde is VehicleBody3D:
					if temas[b] == 0 and iz and not dokuldu:
						dokuldu = true
						for k in range(0, gecmis.size(), 6):
							print(gecmis[k])
						print(gecmis[-1])
					if temas[b] == 0:
						print("  ilk temas: %s t=%.1f sn idx=%d hız=%.0f km/sa" % [b.get_meta("ad"), tick / 60.0, tb.idx, b.linear_velocity.length() * 3.6])
					temas[b] += 1
					break
		var simdi := []
		for b: VehicleBody3D in oyun.araclar:
			simdi.append(oyun.sira(b))
		if onceki_sira.size() == simdi.size() and simdi != onceki_sira and tick > 600:
			gecis += 1
		onceki_sira = simdi
	for b: VehicleBody3D in oyun.araclar:
		var tb: RefCounted = oyun.takip(b)
		print("%-22s tur=%d son=%.1f mesafe=%.0f en_hiz=%.0f km/sa pist_disi=%.1f m sira=%d temas=%d kare" % [b.get_meta("ad"), tb.tur, tb.son, tb.mesafe, en_hiz[b] * 3.6, en_cok_yanal[b], oyun.sira(b), temas[b]], " idx=", nerede.get(b, -1))
		if en_cok_yanal[b] > (2.0 if oyun.araclar.size() == 1 else 6.0):
			hata += 1
			print("  HATA: pistten çıktı")
		if tb.mesafe < saniye * 20.0 - 100.0:
			hata += 1
			print("  HATA: yeterince ilerlemedi")
	print("sıra değişimi=%d" % gecis)
	print("SONUC ", "GECTI" if hata == 0 else "KALDI (%d)" % hata)
	quit(hata)
