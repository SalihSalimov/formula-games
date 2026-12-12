class_name Ses
extends Node
## Bütün sesler açılışta hesapla üretilir (ses dosyası yok): motor, lastik, rüzgâr, zemin, ışık bipleri.

const HIZ := 22050

var acik := true:
	set(v):
		acik = v
		if not v and _calisiyor:
			sustur()
		AudioServer.set_bus_mute(0, not v)

var yaris: Yaris
var arac: Arac
var _dusuk: AudioStreamPlayer
var _yuksek: AudioStreamPlayer
var _lastik: AudioStreamPlayer
var _ruzgar: AudioStreamPlayer
var _zemin: AudioStreamPlayer
var _bip: AudioStreamPlayer
var _vurus: AudioStreamPlayer
var _rakipler: Array = []       # [AudioStreamPlayer3D, Fizik]
var _motor_dusuk: AudioStreamWAV
var _motor_yuksek: AudioStreamWAV
var _bip_kisa: AudioStreamWAV
var _bip_uzun: AudioStreamWAV
var _tik: AudioStreamWAV
var _darbe: AudioStreamWAV
var _calisiyor := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_motor_dusuk = _motor_dalga(40.0, 0.5, 0.0, 3)
	_motor_yuksek = _motor_dalga(80.0, 0.5, 1.0, 7)
	_dusuk = _calar(_motor_dusuk)
	_yuksek = _calar(_motor_yuksek)
	_lastik = _calar(_gurultu_dalga(1.0, "lastik", 11))
	_ruzgar = _calar(_gurultu_dalga(1.0, "ruzgar", 13))
	_zemin = _calar(_gurultu_dalga(1.0, "zemin", 17))
	_bip_kisa = _bip_dalga(520.0, 0.13)
	_bip_uzun = _bip_dalga(1040.0, 0.55)
	_tik = _bip_dalga(880.0, 0.035)
	_darbe = _darbe_dalga()
	_bip = AudioStreamPlayer.new()
	_bip.volume_db = -10.0
	add_child(_bip)
	_vurus = AudioStreamPlayer.new()
	add_child(_vurus)

func _calar(dalga: AudioStreamWAV) -> AudioStreamPlayer:
	var c := AudioStreamPlayer.new()
	c.stream = dalga
	c.volume_db = -80.0
	add_child(c)
	return c

# ---------------------------------------------------------------- dalga üretimi

static func _paketle(veri: PackedFloat32Array, dongu: bool) -> AudioStreamWAV:
	var n := veri.size()
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		b.encode_s16(i * 2, int(clampf(veri[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = HIZ
	w.stereo = false
	w.data = b
	if dongu:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w

static func _tepe(veri: PackedFloat32Array, hedef: float) -> void:
	var en := 0.0001
	for v in veri:
		en = maxf(en, absf(v))
	for i in veri.size():
		veri[i] = veri[i] / en * hedef

## Motor: çevrim frekansının katları; ateşleme katları (6 silindir) baskın. Süre tam çevrim sayısıdır.
static func _motor_dalga(f0: float, sure: float, parlak: float, tohum: int) -> AudioStreamWAV:
	var n := int(HIZ * sure)
	var veri := PackedFloat32Array()
	veri.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum
	for k in range(1, 37):
		var frek := f0 * k
		if frek > HIZ * 0.45:
			break
		var g := 0.05 / sqrt(float(k))
		if k % 6 == 0:
			g = 1.0 / pow(k / 6.0, 1.0 - parlak * 0.35)
		elif k % 3 == 0:
			g = 0.32 / pow(k / 3.0, 0.7)
		var faz := rng.randf() * TAU
		var w := TAU * frek / HIZ
		for i in n:
			veri[i] += g * sin(w * i + faz)
	# Hırıltı: çevrimin çeyreği hızında genlik dalgalanması.
	var wm := TAU * f0 * 0.25 / HIZ
	_tepe(veri, 1.0)
	for i in n:
		var v := veri[i] * (1.0 + 0.14 * sin(wm * i))
		veri[i] = tanh(v * 1.6) / tanh(1.6) * 0.8
	return _paketle(veri, true)

static func _gurultu_dalga(sure: float, tur: String, tohum: int) -> AudioStreamWAV:
	var n := int(HIZ * sure)
	var veri := PackedFloat32Array()
	veri.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum
	var y1 := 0.0
	var y2 := 0.0
	var y3 := 0.0
	var y4 := 0.0
	for i in n:
		var g := rng.randf_range(-1.0, 1.0)
		match tur:
			"ruzgar":
				y1 += 0.07 * (g - y1)
				y2 += 0.07 * (y1 - y2)
				veri[i] = y2
			"zemin":
				y1 += 0.03 * (g - y1)
				y3 += 0.25 * (g - y3)
				veri[i] = y1 * (0.6 + 0.4 * sin(TAU * 17.0 * i / HIZ)) + (g - y3) * 0.04
			_:
				# Lastik çığlığı: iki dar bantlı rezonans (1150 ve 1750 Hz).
				var r := 0.992
				var a := y1
				y1 = g * 0.02 + 2.0 * r * cos(TAU * 1150.0 / HIZ) * y1 - r * r * y2
				y2 = a
				var c := y3
				y3 = g * 0.012 + 2.0 * r * cos(TAU * 1750.0 / HIZ) * y3 - r * r * y4
				y4 = c
				veri[i] = y1 + y3
	# Döngü yeri duyulmasın: son parça başın üstüne eritilir, döngü o parça kadar kısalır.
	var gecis := int(HIZ * 0.08)
	for i in gecis:
		var k := float(i) / gecis
		veri[i] = veri[i] * k + veri[n - gecis + i] * (1.0 - k)
	veri.resize(n - gecis)
	_tepe(veri, 0.8)
	return _paketle(veri, true)

static func _bip_dalga(frek: float, sure: float) -> AudioStreamWAV:
	var n := int(HIZ * sure)
	var veri := PackedFloat32Array()
	veri.resize(n)
	for i in n:
		var t := float(i) / n
		var zarf := minf(t * 40.0, 1.0) * minf((1.0 - t) * 12.0, 1.0)
		veri[i] = (sin(TAU * frek * i / HIZ) + 0.25 * sin(TAU * frek * 2.0 * i / HIZ)) * 0.6 * zarf
	return _paketle(veri, false)

static func _darbe_dalga() -> AudioStreamWAV:
	var n := int(HIZ * 0.35)
	var veri := PackedFloat32Array()
	veri.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var y := 0.0
	for i in n:
		var t := float(i) / HIZ
		y += 0.18 * (rng.randf_range(-1.0, 1.0) - y)
		veri[i] = (y * 1.6 + sin(TAU * 70.0 * t) * 0.7) * exp(-t * 16.0)
	_tepe(veri, 0.9)
	return _paketle(veri, false)

# ---------------------------------------------------------------- oyun içi

func baslat(y: Yaris, a: Arac) -> void:
	yaris = y
	arac = a
	_rakipler.clear()
	_calisiyor = false

## Rakip araca uzaklığa göre duyulan motor sesi ekler.
func rakip_ekle(a: Arac) -> void:
	var c := AudioStreamPlayer3D.new()
	c.stream = _motor_yuksek
	c.unit_size = 7.0
	c.max_distance = 160.0
	c.volume_db = -7.0
	c.attenuation_filter_cutoff_hz = 9000.0
	a.add_child(c)
	_rakipler.append([c, a.f])

func sustur() -> void:
	_calisiyor = false
	for c: AudioStreamPlayer in [_dusuk, _yuksek, _lastik, _ruzgar, _zemin]:
		c.stop()
	for r: Array in _rakipler:
		if is_instance_valid(r[0]):
			(r[0] as AudioStreamPlayer3D).stop()

func isik(sayi: int) -> void:
	if not acik:
		return
	_bip.stream = _bip_uzun if sayi == 0 else _bip_kisa
	_bip.play()

func tik() -> void:
	if not acik:
		return
	_bip.stream = _tik
	_bip.play()

func darbe(siddet: float) -> void:
	if not acik:
		return
	_vurus.stream = _darbe
	_vurus.volume_db = linear_to_db(clampf(siddet / 14.0, 0.15, 1.0)) - 4.0
	_vurus.play()

static func _db(x: float) -> float:
	return linear_to_db(maxf(x, 0.0001))

func guncelle(_dt: float, _kamera: Camera3D) -> void:
	if not acik:
		return
	if arac == null or not is_instance_valid(arac) or yaris == null:
		return
	if not _calisiyor:
		_calisiyor = true
		for c: AudioStreamPlayer in [_dusuk, _yuksek, _lastik, _ruzgar, _zemin]:
			c.play()
		for r: Array in _rakipler:
			if is_instance_valid(r[0]):
				(r[0] as AudioStreamPlayer3D).play()
	var f := arac.f
	var yuk := 0.5 + 0.5 * f.gaz
	if f.vites_bekleme > 0.0:
		yuk *= 0.55
	var gecis := smoothstep(5200.0, 9200.0, f.devir)
	_dusuk.pitch_scale = clampf(f.devir / 4800.0, 0.5, 3.2)
	_yuksek.pitch_scale = clampf(f.devir / 9600.0, 0.3, 2.2)
	_dusuk.volume_db = _db(0.42 * yuk * (1.0 - gecis * 0.85))
	_yuksek.volume_db = _db(0.40 * yuk * (0.12 + gecis * 0.88))
	var hiz := absf(f.u)
	_ruzgar.volume_db = _db(0.30 * pow(clampf(hiz / 95.0, 0.0, 1.0), 2.0))
	_ruzgar.pitch_scale = 0.7 + hiz / 160.0
	_lastik.volume_db = _db(0.22 * f.kayma if not f.pist_disi else 0.0)
	_lastik.pitch_scale = 0.9 + 0.2 * f.kayma
	var zemin := 0.0
	if f.pist_disi:
		zemin = 0.5 * clampf(hiz / 30.0, 0.0, 1.0)
	elif f.kerbde:
		zemin = 0.35 * clampf(hiz / 40.0, 0.0, 1.0)
	_zemin.volume_db = _db(zemin)
	_zemin.pitch_scale = 0.8 + hiz / 90.0 if f.kerbde and not f.pist_disi else 0.7 + hiz / 200.0
	for r: Array in _rakipler:
		if is_instance_valid(r[0]):
			var rf: Fizik = r[1]
			(r[0] as AudioStreamPlayer3D).pitch_scale = clampf(rf.devir / 9600.0, 0.3, 2.2)
