extends Node3D
## BilKod GP: ana sahne. Dünyayı kurar, menüyü ve yarışı yönetir.

const DT := 1.0 / 60.0
enum { MENU, GIRIS, YARIS, DURAK, SONUC }

var pist: Pist
var gorsel: PistGorsel
var yaris: Yaris
var araclar: Array[Arac] = []
var oyuncu_araci: Arac
var kamera: Kamera
var gosterge: Gosterge
var menu: Menu
var ses: Ses
var durum := MENU
var ayar := {"pilot": 4, "tur": 3, "zorluk": 1, "izgara": 2, "ses": true, "cizgi": true}
var birikim := 0.0
var giris_zamani := 0.0
var sonuc_zamani := 0.0
var girdi := Girdi.new()
var cizgi: CizgiYardim
var _cizgi_surucu: Surucu
var _robot: Surucu
var _olcum_t := 0.0
var _olcum_kare := 0
var _olcum_enuzun := 0.0
var _tus_listesi: Array = []
var _tus_zamani := 0.0
var _odak := true
var arg := {}
var _goruntu_sayac := 0.0
var _vitrin: Arac
var _vitrin_fizik: Fizik

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		arg[p[0]] = p[1] if p.size() > 1 else "1"
	_tuslar()
	_ayar_yukle()
	var t0 := Time.get_ticks_msec()
	pist = load("res://veri/istanbul.res")
	gorsel = PistGorsel.new()
	add_child(gorsel)
	gorsel.kur(pist)
	kamera = Kamera.new()
	add_child(kamera)
	kamera.make_current()
	gosterge = Gosterge.new()
	add_child(gosterge)
	menu = Menu.new()
	add_child(menu)
	menu.oyun = self
	ses = Ses.new()
	add_child(ses)
	ses.acik = ayar["ses"] and not arg.has("sessiz")
	get_window().focus_entered.connect(func() -> void: _odak = true)
	get_window().focus_exited.connect(func() -> void: _odak = false)
	print("dünya kuruldu: %d ms" % (Time.get_ticks_msec() - t0))
	cizgi = CizgiYardim.new()
	add_child(cizgi)
	cizgi.kur(pist)
	get_window().size_changed.connect(_olcek_ayarla)
	_olcek_ayarla()
	if arg.has("pilot"):
		ayar["pilot"] = Pilotlar.bul(arg["pilot"])
	if arg.has("tur"):
		ayar["tur"] = int(arg["tur"])
	if arg.has("zorluk"):
		ayar["zorluk"] = int(arg["zorluk"])
	if arg.has("izgara"):
		ayar["izgara"] = int(arg["izgara"])
	if arg.has("yaris"):
		yarisi_baslat()
	else:
		menuye_don()
	print("hazır: %d ms" % (Time.get_ticks_msec() - t0))

## Büyük ekranlarda üç boyutlu görüntü daha az pikselle çizilip büyütülür (fanlar boşuna dönmesin).
func _olcek_ayarla() -> void:
	var b := get_window().size
	var oran := clampf(sqrt(2.3e6 / maxf(float(b.x * b.y), 1.0)), 0.5, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if oran < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = oran

func _tuslar() -> void:
	var harita := {
		"gaz": [KEY_W, KEY_UP], "fren": [KEY_S, KEY_DOWN], "sol": [KEY_A, KEY_LEFT], "sag": [KEY_D, KEY_RIGHT],
		"takviye": [KEY_SPACE, KEY_SHIFT], "kamera": [KEY_C], "sifirla": [KEY_R], "durak": [KEY_ESCAPE, KEY_P],
		"tamekran": [KEY_F], "onay": [KEY_ENTER, KEY_KP_ENTER], "geri_bak": [KEY_B],
	}
	for ad: String in harita:
		if not InputMap.has_action(ad):
			InputMap.add_action(ad, 0.2)
		for tus: int in harita[ad]:
			var e := InputEventKey.new()
			e.physical_keycode = tus
			InputMap.action_add_event(ad, e)
	# Oyun kolu
	var kol := {"gaz": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "fren": [JOY_AXIS_TRIGGER_LEFT, 1.0], "sol": [JOY_AXIS_LEFT_X, -1.0], "sag": [JOY_AXIS_LEFT_X, 1.0]}
	for ad: String in kol:
		var e := InputEventJoypadMotion.new()
		e.axis = kol[ad][0]
		e.axis_value = kol[ad][1]
		InputMap.action_add_event(ad, e)
	var dugme := {"takviye": JOY_BUTTON_A, "kamera": JOY_BUTTON_Y, "sifirla": JOY_BUTTON_BACK, "durak": JOY_BUTTON_START, "onay": JOY_BUTTON_A}
	for ad: String in dugme:
		var e := InputEventJoypadButton.new()
		e.button_index = dugme[ad]
		InputMap.action_add_event(ad, e)

const AYAR_YOLU := "user://ayar.cfg"

func _ayar_yukle() -> void:
	var c := ConfigFile.new()
	if c.load(AYAR_YOLU) == OK:
		for k: String in ayar:
			ayar[k] = c.get_value("oyun", k, ayar[k])
	ayar["pilot"] = clampi(int(ayar["pilot"]), 0, Pilotlar.LISTE.size() - 1)

func ayar_kaydet() -> void:
	var c := ConfigFile.new()
	for k: String in ayar:
		c.set_value("oyun", k, ayar[k])
	c.save(AYAR_YOLU)

func en_iyi_tur() -> float:
	var c := ConfigFile.new()
	if c.load(AYAR_YOLU) == OK:
		return c.get_value("rekor", "tur", 0.0)
	return 0.0

func _rekor_yaz(sn: float) -> void:
	var c := ConfigFile.new()
	c.load(AYAR_YOLU)
	c.set_value("rekor", "tur", sn)
	c.save(AYAR_YOLU)

# ---------------------------------------------------------------- akış

func _araclari_sil() -> void:
	for a in araclar:
		a.queue_free()
	araclar.clear()
	oyuncu_araci = null
	if _vitrin:
		_vitrin.queue_free()
		_vitrin = null

func menuye_don() -> void:
	_araclari_sil()
	yaris = null
	cizgi.temizle()
	_robot = null
	durum = MENU
	gosterge.gizle()
	menu.ac()
	vitrin_goster(ayar["pilot"])
	gorsel.isiklari_goster(0)
	ses.sustur()
	get_tree().paused = false

## Menüde seçili aracı start ızgarasında gösterir.
func vitrin_goster(pilot_no: int) -> void:
	if _vitrin:
		_vitrin.queue_free()
	var bilgi: Dictionary = Pilotlar.LISTE[pilot_no]
	_vitrin_fizik = Fizik.new()
	_vitrin_fizik.kur(pist)
	Pilotlar.arac_ayari(_vitrin_fizik, bilgi)
	_vitrin_fizik.yerlestir(-Yaris.IZGARA_BAS, -Yaris.IZGARA_YAN)
	_vitrin = Arac.new()
	add_child(_vitrin)
	_vitrin.kur(_vitrin_fizik, bilgi, true)
	kamera.hedef = _vitrin
	kamera.mod = Kamera.VITRIN

func yarisi_baslat() -> void:
	_araclari_sil()
	menu.kapat()
	ayar_kaydet()
	# Izgara: rakipler güç sırasıyla, oyuncu seçtiği yerde.
	var oyuncu_pilot: Dictionary = Pilotlar.LISTE[ayar["pilot"]]
	var sira: Array = []
	for p: Dictionary in Pilotlar.LISTE:
		if p != oyuncu_pilot:
			sira.append(p)
	var yer: int = [0, sira.size() / 2, sira.size()][ayar["izgara"]]
	var oto := arg.has("oto")
	sira.insert(yer, oyuncu_pilot)
	yaris = Yaris.new()
	yaris.kur(pist, sira, yer, ayar["tur"], ayar["zorluk"], int(arg.get("tohum", str(randi() % 100000))))
	yaris.oyuncu.f.denge = 3.0
	if oto:
		# Gösteri: oyuncunun aracını da yapay zekâ sürer.
		yaris.oyuncuyu_devret()
		yaris.oyuncu.surucu.tempo = 0.99
	_cizgi_surucu = Surucu.new()
	_cizgi_surucu.kur(yaris.oyuncu.f, pist)
	_robot = null
	if arg.has("robot"):
		# Geliştirme: tuşlara basan robot (klavyeyle sürülebilirlik denemesi).
		_robot = Surucu.new()
		_robot.kur(yaris.oyuncu.f, pist)
		_robot.tempo = float(arg["robot"]) if float(arg["robot"]) > 0.2 else 0.95
		var hepsi: Array[Fizik] = []
		for y in yaris.yarisanlar:
			hepsi.append(y.f)
		_robot.digerleri = hepsi
	yaris.isik.connect(_isik)
	yaris.tur_bitti.connect(_tur_bitti)
	yaris.yaris_bitti.connect(_yaris_bitti)
	yaris.carpisma.connect(_carpisma)
	for y in yaris.yarisanlar:
		var a := Arac.new()
		add_child(a)
		a.kur(y.f, y.pilot, y.no == yer)
		araclar.append(a)
		if y.no == yer:
			oyuncu_araci = a
	kamera.hedef = oyuncu_araci
	kamera.mod = Kamera.START
	kamera.start_ilerleme = 0.0
	oyuncu_araci.kafa_goster(true)
	gorsel.isiklari_goster(0)
	gosterge.baslat(yaris, self)
	gosterge.giris = 0.0
	ses.baslat(yaris, oyuncu_araci)
	for a in araclar:
		if a != oyuncu_araci:
			ses.rakip_ekle(a)
	girdi.sifirla()
	cizgi.temizle()
	durum = GIRIS
	giris_zamani = 0.0
	birikim = 0.0
	if arg.has("ileri"):
		# Geliştirme: yarışı ekrana gelmeden ileri sar.
		yaris.isiklari_baslat()
		var adim_sayisi := int(float(arg["ileri"]) / DT)
		for _k in adim_sayisi:
			_oyuncu_girdisi(DT)
			yaris.adim(DT)
		durum = YARIS
		kamera.mod = int(arg.get("kamera", "0"))
		for a in araclar:
			a.kaydet()
			a.goster(1.0, Vector3.ZERO)
		oyuncu_araci.kafa_goster(kamera.mod != Kamera.KOKPIT)
		kamera.sifirla()

func _isik(sayi: int) -> void:
	gorsel.isiklari_goster(sayi)
	ses.isik(sayi)
	if sayi == 0:
		gosterge.mesaj("GİT GİT GİT!", Tema.YESIL, 1.6)

func _tur_bitti(y: Yaris.Yarisci) -> void:
	if y != yaris.oyuncu:
		return
	if yaris.en_hizli_kim == y and y.son_tur == yaris.en_hizli_tur:
		gosterge.mesaj("EN HIZLI TUR  " + Tema.sure_yaz(y.son_tur), Tema.MOR, 3.0)
	elif not y.bitti:
		gosterge.mesaj("TUR  " + Tema.sure_yaz(y.son_tur), Tema.ACIK, 2.5)
	if not arg.has("oto"):
		var rekor := en_iyi_tur()
		if rekor <= 0.0 or y.son_tur < rekor:
			_rekor_yaz(y.son_tur)
	if y.tur == yaris.tur_sayisi - 1 and not y.bitti:
		gosterge.mesaj("SON TUR", Tema.SARI, 2.5)

func _yaris_bitti() -> void:
	durum = SONUC
	sonuc_zamani = 0.0
	gosterge.mesaj("DAMALI BAYRAK", Tema.ACIK, 2.5)

func _carpisma(siddet: float, oyuncu_mu: bool, _a: Yaris.Yarisci, _b: Yaris.Yarisci) -> void:
	if oyuncu_mu:
		kamera.sars(siddet / 12.0)
		ses.darbe(siddet)

func duraklat(ac: bool) -> void:
	if durum == YARIS and ac:
		durum = DURAK
		menu.durak_ac()
		ses.sustur()
	elif durum == DURAK and not ac:
		durum = YARIS
		menu.kapat()

# ---------------------------------------------------------------- her kare

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("tamekran"):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	if durum == YARIS or durum == GIRIS:
		if e.is_action_pressed("kamera") and durum == YARIS:
			kamera.sonraki()
			gosterge.mesaj("KAMERA: " + Kamera.ADLAR[kamera.mod].to_upper(), Tema.SOLUK, 1.2)
		if e.is_action_pressed("sifirla") and durum == YARIS and yaris.oyuncu and not arg.has("oto"):
			yaris.piste_koy(yaris.oyuncu)
			kamera.sifirla()
		if e.is_action_pressed("durak"):
			duraklat(true)
	elif durum == DURAK:
		if e.is_action_pressed("durak"):
			duraklat(false)

func _guc() -> void:
	# Fanlar boşuna dönmesin: menüde 30, arka planda 5 kare.
	var hedef := 60
	if not _odak and not arg.has("goruntu") and not arg.has("olcum"):
		hedef = 5
	elif durum == MENU or durum == DURAK:
		hedef = 30
	if Engine.max_fps != hedef:
		Engine.max_fps = hedef

func _process(delta: float) -> void:
	_guc()
	if not _odak and durum == YARIS and not arg.has("goruntu") and not arg.has("olcum") and not arg.has("oto"):
		duraklat(true)
	match durum:
		MENU:
			kamera.guncelle(delta)
		GIRIS:
			giris_zamani += delta
			kamera.start_ilerleme = clampf(giris_zamani / 5.0, 0.0, 1.0)
			gosterge.giris = kamera.start_ilerleme
			if giris_zamani > 2.0 and yaris.durum == Yaris.HAZIRLIK:
				yaris.isiklari_baslat()
			_benzet(delta)
			if yaris.durum == Yaris.YARIS:
				durum = YARIS
				gosterge.giris = 1.0
				if kamera.mod == Kamera.START:
					kamera.mod = Kamera.TAKIP
					kamera.sifirla()
			kamera.guncelle(delta)
		YARIS, SONUC:
			_benzet(delta)
			kamera.guncelle(delta)
			if durum == SONUC:
				sonuc_zamani += delta
				if sonuc_zamani > 4.0 and not menu.acik:
					menu.sonuc_ac(yaris)
					gosterge.gizle()
		DURAK:
			pass
	if yaris and durum != DURAK:
		gosterge.guncelle(delta)
		ses.guncelle(delta, kamera)
	_gelistirme(delta)

func _benzet(delta: float) -> void:
	birikim = minf(birikim + delta, DT * 4.0)
	while birikim >= DT:
		for a in araclar:
			a.kaydet()
		_oyuncu_girdisi(DT)
		yaris.adim(DT)
		birikim -= DT
	var alfa := birikim / DT
	var ky := kamera.global_position
	for a in araclar:
		a.goster(alfa, ky)
	if ayar["cizgi"] and yaris.oyuncu and yaris.oyuncu.surucu == null and yaris.durum == Yaris.YARIS:
		cizgi.guncelle(yaris.oyuncu.f, _cizgi_surucu.profil)
	else:
		cizgi.temizle()

func _oyuncu_girdisi(dt: float) -> void:
	var y := yaris.oyuncu
	if y == null or y.surucu != null:
		return
	var f := y.f
	var gaz := Input.get_action_strength("gaz")
	var fren := Input.get_action_strength("fren")
	var istek := Input.get_action_strength("sol") - Input.get_action_strength("sag")
	var takviye := Input.is_action_pressed("takviye")
	if _robot:
		_robot.surdur(dt)
		var simdi := girdi.dir * f.azami_dir(f.u)
		istek = 1.0 if f.dir_hedef > simdi + 0.004 else (-1.0 if f.dir_hedef < simdi - 0.004 else 0.0)
		gaz = 1.0 if f.gaz > 0.5 else 0.0
		fren = 1.0 if f.fren > 0.3 else 0.0
		takviye = f.takviye
	girdi.uygula(f, gaz, fren, istek, takviye, dt, yaris.durum == Yaris.YARIS)

# ---------------------------------------------------------------- geliştirme bayrakları

func _gelistirme(delta: float) -> void:
	if arg.has("olcum"):
		_olcum_t += delta
		_olcum_kare += 1
		_olcum_enuzun = maxf(_olcum_enuzun, delta)
		if _olcum_t >= 2.0:
			var cizim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var ucgen := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var ek := ""
			if yaris and yaris.oyuncu:
				ek = ", oyuncu %.0f km/s vites %d sıra %d kamera %d" % [yaris.oyuncu.f.hiz_kmh(), yaris.oyuncu.f.vites, yaris.oyuncu.sira, kamera.mod]
			print("ölçüm: %.1f kare/sn, en uzun kare %.1f ms, çizim %d, üçgen %d, durum %d%s" % [_olcum_kare / _olcum_t, _olcum_enuzun * 1000.0, cizim, ucgen, durum, ek])
			_olcum_t = 0.0
			_olcum_kare = 0
			_olcum_enuzun = 0.0
	if arg.has("tuslar"):
		# Geliştirme: zamanlı sahte tuş basışları. Örnek: --tuslar=1:Enter,12:+W,30:-W,31:Escape
		if _tus_listesi.is_empty() and _tus_zamani == 0.0:
			for parca: String in String(arg["tuslar"]).split(","):
				var iki := parca.split(":")
				_tus_listesi.append([float(iki[0]), iki[1]])
		_tus_zamani += delta
		while not _tus_listesi.is_empty() and _tus_zamani >= _tus_listesi[0][0]:
			var ad: String = _tus_listesi.pop_front()[1]
			var kip := 0
			if ad.begins_with("+"):
				kip = 1
			elif ad.begins_with("-"):
				kip = -1
			var kod := OS.find_keycode_from_string(ad.trim_prefix("+").trim_prefix("-"))
			for basili: bool in ([true, false] if kip == 0 else [kip > 0]):
				var e := InputEventKey.new()
				e.keycode = kod
				e.physical_keycode = kod
				e.pressed = basili
				Input.parse_input_event(e)
			print("tuş: ", ad, " @", snappedf(_tus_zamani, 0.1))
	if arg.has("sonuc") and durum == YARIS and yaris:
		# Geliştirme: yarışı bitene kadar ileri sar.
		for _k in 60 * 900:
			_oyuncu_girdisi(DT)
			yaris.adim(DT)
			if yaris.durum == Yaris.BITTI:
				break
		sonuc_zamani = 3.9
	if arg.has("durakla") and durum == YARIS:
		duraklat(true)
	if arg.has("goruntu"):
		_goruntu_sayac += delta
		if _goruntu_sayac >= float(arg.get("sure", "2")):
			RenderingServer.force_draw(true)
			var resim := get_viewport().get_texture().get_image()
			resim.save_png(arg["goruntu"])
			print("görüntü: ", arg["goruntu"], " ", resim.get_size())
			get_tree().quit()
