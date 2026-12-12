extends Node3D
## Oyunun merkezi. Klasördeki parçaları bulur ve sırayla sahneye takar.
## Bir parça yoksa oyun onsuz çalışır: pist yoksa boş dünya, kamera yoksa sabit bakış.

const PARCA_SIRASI := ["pist", "garaj", "surus", "kamera", "gosterge", "rakip", "yaris", "ses"]

signal yeniden_basladi

var parcalar := {}
var pist: Node3D                 # pist parçası
var arac: VehicleBody3D          # oyuncunun aracı
var araclar: Array[VehicleBody3D] = []   # ızgara sırasıyla pistteki bütün araçlar
var takipler := {}               # araç -> tur takibi
var kilit := false               # true iken araçlar yerinde bekler (start ışıkları)
var ayar := ConfigFile.new()

@onready var kamera: Camera3D = $Kamera
var _aci := 0.0
var _zemin: MeshInstance3D
var _yazi: Label

func _ready() -> void:
	Engine.max_fps = 60
	_pencereyi_ayarla()
	ayar.load("res://ayar.cfg")
	for ad: String in PARCA_SIRASI:
		var yol := "res://%s.gd" % ad
		if not FileAccess.file_exists(yol):
			continue
		var parca: Node = (load(yol) as GDScript).new()
		parca.name = ad
		parca.set("oyun", self)
		parcalar[ad] = parca
		add_child(parca)
	if pist == null:
		_bos_dunya()

## Pencere ekranın büyük bölümünü kaplar; yüksek çözünürlüklü (Retina) ekranda da küçük kalmaz.
func _pencereyi_ayarla() -> void:
	var pencere := get_window()
	if DisplayServer.get_name() == "headless" or pencere.mode != Window.MODE_WINDOWED:
		return
	var ekran := DisplayServer.screen_get_usable_rect(pencere.current_screen)
	if ekran.size.x < 640:
		return
	var boy := mini(int(ekran.size.x * 0.86 * 9.0 / 16.0), int(ekran.size.y * 0.88))
	var boyut := Vector2i(int(boy * 16.0 / 9.0), boy)
	pencere.size = boyut
	pencere.position = ekran.position + (ekran.size - boyut) / 2

func var_mi(ad: String) -> bool:
	return parcalar.has(ad)

func _bos_dunya() -> void:
	_zemin = MeshInstance3D.new()
	var duzlem := PlaneMesh.new()
	duzlem.size = Vector2(400, 400)
	var renk := StandardMaterial3D.new()
	renk.albedo_color = Color("#3d4a2c")
	renk.roughness = 1.0
	duzlem.material = renk
	_zemin.mesh = duzlem
	add_child(_zemin)
	var katman := CanvasLayer.new()
	_yazi = Label.new()
	_yazi.text = "Boş dünya"
	_yazi.add_theme_font_size_override("font_size", 44)
	_yazi.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_yazi.grow_horizontal = Control.GROW_DIRECTION_BOTH
	katman.add_child(_yazi)
	add_child(katman)

## Bütün araçları ızgaraya geri koyar.
func bastan() -> void:
	for i in araclar.size():
		var a := araclar[i]
		a.reset_at(pist.izgara(i) if pist else Transform3D(Basis.IDENTITY, Vector3(i * 4.0, 0.4, 0)))
		if pist:
			takipler[a] = pist.yeni_takip(a.global_position)
	yeniden_basladi.emit()

func arac_ekle(a: VehicleBody3D, oyuncu := false) -> void:
	add_child(a)
	if oyuncu:
		arac = a
		araclar.append(a)
	else:
		# Rakipler öne, oyuncu en arkaya dizilir.
		araclar.insert(maxi(araclar.size() - 1, 0) if arac else araclar.size(), a)

func arac_cikar(a: VehicleBody3D) -> void:
	araclar.erase(a)
	takipler.erase(a)
	remove_child(a)
	a.queue_free()

func takip(a: VehicleBody3D) -> RefCounted:
	return takipler.get(a)

func sira(a: VehicleBody3D) -> int:
	var benim: RefCounted = takipler.get(a)
	if benim == null:
		return 1
	var yer := 1
	for diger: VehicleBody3D in araclar:
		var t: RefCounted = takipler.get(diger)
		if diger != a and t and t.mesafe > benim.mesafe:
			yer += 1
	return yer

func _physics_process(delta: float) -> void:
	if pist == null:
		return
	for a: VehicleBody3D in araclar:
		var t: RefCounted = takipler.get(a)
		if t:
			pist.takip_guncelle(a, t, delta)
		if a.position.y < pist.floor_limit:
			a.reset_at(pist.izgara(araclar.find(a)))
			takipler[a] = pist.yeni_takip(a.global_position)

func _process(delta: float) -> void:
	if var_mi("kamera") or (pist and arac == null):
		return
	# Kamera parçası yokken sahnenin çevresinde yavaşça dönen sabit bakış.
	_aci += delta * 0.18
	var odak := Vector3.ZERO
	var uzaklik := 30.0
	var yukseklik := 9.0
	if pist:
		odak = pist.izgara(maxi(araclar.find(arac), 0)).origin
		uzaklik = 8.5
		yukseklik = 2.4
	kamera.global_position = odak + Vector3(cos(_aci) * uzaklik, yukseklik, sin(_aci) * uzaklik)
	kamera.look_at(odak + Vector3.UP * 0.6)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_F:
				var pencere := get_window()
				pencere.mode = Window.MODE_WINDOWED if pencere.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _notification(what: int) -> void:
	# Pencere arkadayken bilgisayarı yormamak için kare hızı düşer.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Engine.max_fps = 10
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Engine.max_fps = 60
