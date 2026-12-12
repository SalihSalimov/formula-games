extends SceneTree
# Klavye yolunu dener: W gaz, A direksiyon, S fren, C kamera, 8 pilot, R baştan. Tuşlar gerçek girdi olarak verilir.
func _initialize() -> void:
	call_deferred("run")

func tus(kod: Key, basili: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = kod
	e.keycode = kod
	e.pressed = basili
	Input.parse_input_event(e)

func bekle(kare: int) -> void:
	for i in kare:
		await physics_frame

func run() -> void:
	var hata := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("tohum="):
			seed(int(arg.trim_prefix("tohum=")))     # ışıkların sönme anı her koşuda aynı olsun
	var oyun: Node3D = load("res://oyun.tscn").instantiate()
	root.add_child(oyun)
	await bekle(30)
	# Işıklar sönene kadar araç kıpırdamamalı.
	tus(KEY_W, true)
	await bekle(120)
	var kilitli_hiz: float = oyun.arac.linear_velocity.length()
	print("ışıklar yanarken hız=%.1f kilit=%s" % [kilitli_hiz, oyun.kilit])
	if oyun.var_mi("yaris") and kilitli_hiz > 1.0:
		hata += 1; print("  HATA: ışıklar sönmeden araç gitti")
	await bekle(60 * 6)
	print("ışıklar söndü mü: kilit=", oyun.kilit)
	await bekle(100)
	var hiz: float = oyun.arac.linear_velocity.length()
	print("W ile ışıklardan sonra hız=%.0f km/sa" % (hiz * 3.6))
	if hiz < 15.0:
		hata += 1; print("  HATA: gaz çalışmıyor")
	tus(KEY_W, false)
	var z0: Vector3 = oyun.arac.global_basis.z
	tus(KEY_A, true)
	var carpisma := 0      # A basılıyken başka bir araca değdiği kare sayısı
	oyun.arac.contact_monitor = true
	oyun.arac.max_contacts_reported = 4
	for k in 50:
		await physics_frame
		for govde in oyun.arac.get_colliding_bodies():
			if govde is VehicleBody3D:
				carpisma += 1
				break
	tus(KEY_A, false)
	if carpisma > 0:
		print("  (A basılıyken bir rakibe değdi: %d kare; sonraki dönüş ölçümü buna göre okunmalı)" % carpisma)
	var z1: Vector3 = oyun.arac.global_basis.z
	# Yukarıdan bakınca saat yönünün tersi (sola) dönüş artı çıkar.
	var donus: float = Vector2(z0.z, z0.x).angle_to(Vector2(z1.z, z1.x))
	print("A ile dönüş=%.2f rad (artı = sola), açısal hız y=%.2f" % [donus, oyun.arac.angular_velocity.y])
	if donus < 0.03:
		hata += 1; print("  HATA: A sola döndürmüyor")
	var z2: Vector3 = oyun.arac.global_basis.z
	tus(KEY_D, true)
	for k in 80:
		await physics_frame
		if OS.get_cmdline_user_args().has("iz") and k % 8 == 0:
			var a: VehicleBody3D = oyun.arac
			var tk: RefCounted = oyun.takip(a)
			var teker := 0
			for w in ["FL", "FR", "RL", "RR"]:
				teker += int((a.get_node(w) as VehicleWheel3D).is_in_contact())
			print("  D %2d: hız=%3.0f km/sa pist kenarına göre=%+.1f m (artı = dışarıda) dönüş hızı=%+.2f teker=%d temas=%d" % [k, a.linear_velocity.length() * 3.6, absf(oyun.pist.yanal(tk.idx, a.global_position)) - oyun.pist.widths[tk.idx], a.angular_velocity.y, teker, a.get_colliding_bodies().size()])
	tus(KEY_D, false)
	var z3: Vector3 = oyun.arac.global_basis.z
	var donus2: float = Vector2(z2.z, z2.x).angle_to(Vector2(z3.z, z3.x))
	print("D ile dönüş=%.2f rad (eksi = sağa)" % donus2)
	if donus2 > -0.03 and carpisma == 0:     # rakibe çarpıp spin attıysa bu ölçüm direksiyonu göstermez
		hata += 1; print("  HATA: D sağa döndürmüyor")
	tus(KEY_S, true)
	await bekle(200)
	tus(KEY_S, false)
	print("S ile fren sonrası hız=%.1f" % oyun.arac.linear_velocity.length())
	if oyun.arac.linear_velocity.length() > 3.0:
		hata += 1; print("  HATA: fren çalışmıyor")
	if oyun.var_mi("kamera"):
		tus(KEY_C, true); await bekle(3); tus(KEY_C, false)
		print("C sonrası kokpit=", oyun.parcalar["kamera"].kokpit)
		if not oyun.parcalar["kamera"].kokpit:
			hata += 1; print("  HATA: kamera değişmedi")
	tus(KEY_R, true); await bekle(3); tus(KEY_R, false)
	await bekle(10)
	print("R sonrası kilit=", oyun.kilit, " hız=%.1f" % oyun.arac.linear_velocity.length())
	tus(KEY_8, true); await bekle(3); tus(KEY_8, false)
	await bekle(20)
	print("8 sonrası pilot=", oyun.arac.get_meta("ad"), " araç sayısı=", oyun.araclar.size())
	if not str(oyun.arac.get_meta("ad")).begins_with("Verstappen"):
		hata += 1; print("  HATA: pilot değişmedi")
	print("SONUC ", "GECTI" if hata == 0 else "KALDI (%d)" % hata)
	quit(hata)
