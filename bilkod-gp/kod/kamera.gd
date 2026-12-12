class_name Kamera
extends Camera3D
## Yarış kamerası. C tuşu sırayla değiştirir: takip, uzak takip, burun, kokpit.

enum { TAKIP, UZAK, BURUN, KOKPIT, VITRIN, START, SERBEST }
const ADLAR := ["Takip", "Uzak takip", "Üst kamera", "Kokpit"]

var hedef: Arac
var mod := TAKIP
var _yon := Vector3.FORWARD
var _yuk := 0.0
var _sarsinti := 0.0
var _zaman := 0.0
var vitrin_acisi := 0.6
var start_ilerleme := 0.0     # 0..1 start öncesi süzülme

func _ready() -> void:
	near = 0.12
	far = 4000.0
	fov = 62.0

func sifirla() -> void:
	if hedef == null:
		return
	_yon = -hedef.global_transform.basis.z
	_yon.y = 0.0
	_yon = _yon.normalized()
	_yuk = hedef.global_position.y

func sonraki() -> void:
	mod = (mod + 1) % 4
	if hedef:
		hedef.kafa_goster(mod != KOKPIT)

func sars(siddet: float) -> void:
	_sarsinti = maxf(_sarsinti, clampf(siddet, 0.0, 1.0))

func guncelle(dt: float) -> void:
	if hedef == null:
		return
	_zaman += dt
	var f := hedef.f
	var T := hedef.global_transform
	var hiz := absf(f.u)
	var ileri := -T.basis.z
	var duz_ileri := Vector3(ileri.x, 0.0, ileri.z).normalized()
	match mod:
		TAKIP, UZAK:
			# Kamera aracın gittiği yöne bakar; araç kayınca kadrajda döner.
			var hv := f.dunya_hizi()
			var gidis := duz_ileri
			if hiz > 6.0:
				gidis = duz_ileri.lerp(Vector3(hv.x, 0.0, hv.y).normalized(), 0.45).normalized()
			if f.u < -1.0:
				gidis = duz_ileri
			_yon = _yon.lerp(gidis, 1.0 - exp(-dt * 5.5)).normalized()
			_yuk = lerpf(_yuk, T.origin.y, 1.0 - exp(-dt * 9.0))
			var uzaklik := (5.3 if mod == TAKIP else 8.2) + hiz * 0.011
			var yukseklik := 1.55 if mod == TAKIP else 2.6
			var yer := Vector3(T.origin.x, _yuk, T.origin.z) - _yon * uzaklik + Vector3.UP * yukseklik
			global_position = yer
			look_at(Vector3(T.origin.x, _yuk, T.origin.z) + _yon * 7.0 + Vector3.UP * 0.75, Vector3.UP)
			fov = lerpf(fov, lerpf(60.0, 76.0, clampf(hiz / 92.0, 0.0, 1.0)) + (3.0 if f.takviye_acik else 0.0), 1.0 - exp(-dt * 4.0))
		BURUN:
			global_transform = T * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-3.0)), Vector3(0.0, 1.02, 0.18))
			fov = lerpf(fov, lerpf(70.0, 84.0, clampf(hiz / 92.0, 0.0, 1.0)), 1.0 - exp(-dt * 4.0))
		KOKPIT:
			var goz := hedef.kafa_yeri()
			global_transform = Transform3D(T.basis * Basis(Vector3.RIGHT, deg_to_rad(-1.0)), goz + T.basis.y * 0.07 - T.basis.z * 0.06)
			fov = lerpf(fov, lerpf(72.0, 86.0, clampf(hiz / 92.0, 0.0, 1.0)), 1.0 - exp(-dt * 4.0))
		VITRIN:
			vitrin_acisi += dt * 0.16
			var merkez := T.origin + Vector3.UP * 0.55
			var r := 7.4
			global_position = merkez + Vector3(sin(vitrin_acisi) * r, 1.25 + sin(vitrin_acisi * 0.5) * 0.35, cos(vitrin_acisi) * r)
			look_at(merkez, Vector3.UP)
			# Araç ekranın sağ yarısında dursun (solda menü var).
			global_position -= global_transform.basis.x * 2.1
			fov = 42.0
		START:
			# Izgaranın önünden oyuncunun arkasına süzülme.
			var k := smoothstep(0.0, 1.0, start_ilerleme)
			var son := T.origin - duz_ileri * 5.6 + Vector3.UP * 1.6
			var bas := T.origin + duz_ileri * 46.0 + T.basis.x * 9.0 + Vector3.UP * 7.5
			var orta := T.origin + T.basis.x * 13.0 + Vector3.UP * 4.0 + duz_ileri * 6.0
			var a := bas.lerp(orta, k)
			var b := orta.lerp(son, k)
			global_position = a.lerp(b, k)
			var bak_son := T.origin + duz_ileri * 7.0 + Vector3.UP * 0.75
			look_at(T.origin.lerp(bak_son, k * k) + Vector3.UP * 0.6 * (1.0 - k), Vector3.UP)
			fov = lerpf(46.0, 60.0, k)
			_yon = duz_ileri
			_yuk = T.origin.y
	# Sarsıntı: darbe, kerb ve yüksek hız.
	_sarsinti = maxf(_sarsinti - dt * 2.5, 0.0)
	var titre := _sarsinti * 0.05
	if mod <= KOKPIT:
		titre += clampf((hiz - 55.0) / 40.0, 0.0, 1.0) * 0.006
		if f.kerbde and hiz > 8.0:
			titre += 0.012
		if f.pist_disi and hiz > 5.0:
			titre += 0.02
	if titre > 0.0:
		h_offset = sin(_zaman * 71.0) * titre
		v_offset = cos(_zaman * 93.0) * titre
	else:
		h_offset = 0.0
		v_offset = 0.0
