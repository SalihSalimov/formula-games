extends SceneTree
## Klavyeyle sürülebilirlik: yapay sürücünün isteklerini aç-kapa tuşlara çevirip
## oyuncunun girdi yolundan (Girdi) geçirir. Kullanım: -- <gecikme_sn> <tur>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var gecikme := float(a[0]) if a.size() > 0 else 0.0
	var tur_hedef := int(a[1]) if a.size() > 1 else 2
	var pist: Pist = load("res://veri/istanbul.res")
	var f := Fizik.new()
	f.kur(pist)
	f.yerlestir(-5.0, 0.0)
	var s := Surucu.new()
	s.kur(f, pist)
	s.tempo = float(a[2]) if a.size() > 2 else 0.97
	f.denge = float(a[3]) if a.size() > 3 else 1.0
	var g := Girdi.new()
	var dt := 1.0 / 60.0
	var kuyruk: Array = []
	var t := 0.0
	var ilerleme := -5.0
	var tur := 0
	var tur_basi := 0.0
	var disari := 0.0
	var darbe := 0
	var azami_kayma := 0.0
	var en_hizli := 0.0
	while tur < tur_hedef and t < 400.0:
		s.surdur(dt)
		var hedef_dir := f.dir_hedef
		var simdi := g.dir * f.azami_dir(f.u)
		var istek := 0.0
		if hedef_dir > simdi + 0.004:
			istek = 1.0
		elif hedef_dir < simdi - 0.004:
			istek = -1.0
		var tuslar := [1.0 if f.gaz > 0.5 else 0.0, 1.0 if f.fren > 0.3 else 0.0, istek]
		kuyruk.append(tuslar)
		var kullan: Array = kuyruk[0]
		if kuyruk.size() > int(gecikme / dt):
			kullan = kuyruk.pop_front()
		# Direksiyon gecikmenin üçte biriyle, gaz ve fren tam gecikmeyle gelir.
		var dir_tus: float = istek if kuyruk.is_empty() else kuyruk[maxi(kuyruk.size() - 1 - int(gecikme / dt / 3.0), 0)][2]
		g.uygula(f, kullan[0], kullan[1], dir_tus, false, dt, true)
		var once := f.s_konum()
		f.adim(dt)
		ilerleme += pist.fark(once, f.s_konum())
		t += dt
		if f.pist_disi:
			disari += dt
		if f.carpma > 1.0:
			darbe += 1
		azami_kayma = maxf(azami_kayma, absf(atan2(f.v, maxf(absf(f.u), 5.0))))
		en_hizli = maxf(en_hizli, f.hiz_kmh())
		if int(floor(ilerleme / pist.uzunluk)) > tur and ilerleme > 0.0:
			tur += 1
			print("tur %d: %.2f sn" % [tur, t - tur_basi])
			tur_basi = t
	print("gecikme %.2f sn | pist dışı %.1f sn | duvar darbesi %d | en büyük kayma %.1f° | en hızlı %.0f km/s | toplam %.1f sn" % [gecikme, disari, darbe, rad_to_deg(azami_kayma), en_hizli, t])
	quit()
