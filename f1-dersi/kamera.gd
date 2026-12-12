extends Node
## Kamera: aracı yarış yayınlarındaki gibi arkadan izler.
## Hız arttıkça geri çekilir ve görüş açısı genişler; virajda araç kadrajın içinde döner;
## frende araca yaklaşır, gazda uzaklaşır. Start ışıklarında aracın önünden arkasına süzülür.
## C tuşu sırayla: kokpit görüşü → tepe kamerası (pilotun başının üstü) → yine takip.

enum { TAKIP, KOKPIT, TEPE }

const DONUS_HIZI := 4.5       # takip kamerası aracın dönüşüne ne kadar çabuk yetişir (küçüldükçe araç kadrajda daha çok döner)
const ACILIS_SURESI := 3.6    # start ışıklarındaki süzülmenin süresi (sn)

var oyun: Node3D
var gorus := TAKIP
var kokpit := false           # kokpit görüşünde mi
var _kask: Node3D
var _izlenen: VehicleBody3D
var _yon := Vector3.BACK      # yumuşatılmış gidiş yönü (araçta ileri +Z)
var _yukseklik := 0.0         # yumuşatılmış araç yüksekliği
var _ivme := 0.0              # yumuşatılmış ileri ivme (m/sn²)
var _onceki_hiz := 0.0
var _bas := 0.0               # kokpitte başın viraja dönüşü (radyan)
var _acilis := -1.0           # start süzülmesinde geçen süre; -1: süzülme yok
var _taraf := 1.0             # süzülme aracın hangi yanından başlar

func _ready() -> void:
	oyun.yeniden_basladi.connect(_yerles)
	_yerles()

func _yerles() -> void:
	var a: VehicleBody3D = oyun.arac
	if a == null:
		return
	_yon = a.global_basis.z.normalized()
	_yukseklik = a.global_position.y
	_ivme = 0.0
	_onceki_hiz = 0.0
	_bas = 0.0
	_acilis = 0.0
	_taraf = 1.0
	var t: RefCounted = oyun.takip(a)
	if oyun.pist and t and oyun.pist.yanal(t.idx, a.global_position) > 0.0:
		_taraf = -1.0
	oyun.kamera.global_position = a.global_position - _yon * 5.3 + Vector3.UP * 2.0

## Görüşü seçer: TAKIP, KOKPIT ya da TEPE.
func gorus_sec(yeni: int) -> void:
	gorus = yeni
	kokpit = gorus == KOKPIT
	var kam: Camera3D = oyun.kamera
	kam.near = 0.025 if gorus == KOKPIT else (0.05 if gorus == TEPE else 0.1)
	kam.fov = 72.0 if gorus == KOKPIT else (80.0 if gorus == TEPE else 60.0)
	if _kask:
		_kask.visible = not kokpit

func gorus_degistir(kokpitten: bool) -> void:
	gorus_sec(KOKPIT if kokpitten else TAKIP)

func _physics_process(delta: float) -> void:
	var a: VehicleBody3D = oyun.arac
	if a == null:
		return
	var ileri_hiz := a.linear_velocity.dot(a.global_basis.z)
	var anlik := clampf((ileri_hiz - _onceki_hiz) / delta, -30.0, 20.0)
	_onceki_hiz = ileri_hiz
	_ivme = lerpf(_ivme, anlik, 1.0 - exp(-delta * 4.0))

func _process(delta: float) -> void:
	var a: VehicleBody3D = oyun.arac
	var kam: Camera3D = oyun.kamera
	if a == null:
		return
	if a != _izlenen:
		_izlenen = a
		_kask = a.find_child("DriverHead", true, false)
		_yon = a.global_basis.z.normalized()
		_yukseklik = a.global_position.y
		gorus_sec(gorus)
	# Aracın ekranda çizildiği yer (fizik adımları arasında yumuşatılmış).
	var govde := a.get_global_transform_interpolated()
	var hiz := a.linear_velocity.length()
	var oran := clampf(hiz / 80.0, 0.0, 1.0)
	match gorus:
		KOKPIT:
			var goz := Vector3(0, 0.715, 0.23) if a.get_meta("ad", "").contains("2008") else Vector3(0, 0.755, 0.27)
			# Pilot viraja girerken başını viraja çevirir.
			var donus := clampf(a.angular_velocity.dot(govde.basis.y) * 0.22, -0.2, 0.2)
			_bas = lerpf(_bas, donus, 1.0 - exp(-delta * 5.0))
			kam.global_position = govde * goz
			kam.look_at(kam.global_position + govde.basis * Vector3(sin(_bas) * 9.0, -1.1, cos(_bas) * 9.0), govde.basis.y)
			kam.fov = lerpf(kam.fov, lerpf(70.0, 78.0, oran), 1.0 - exp(-delta * 4.0))
		TEPE:
			kam.global_position = govde * Vector3(0, 1.14, -0.42)
			kam.look_at(govde * Vector3(0, 0.25, 14.0), govde.basis.y)
			kam.fov = lerpf(kam.fov, lerpf(76.0, 86.0, oran), 1.0 - exp(-delta * 4.0))
		_:
			_takip(a, govde, hiz, oran, delta)

func _takip(a: VehicleBody3D, govde: Transform3D, hiz: float, oran: float, delta: float) -> void:
	var kam: Camera3D = oyun.kamera
	var ileri := govde.basis.z.normalized()
	# Kameranın baktığı yön aracın burnunu gecikmeyle izler; araç kayarsa gidiş yönüne döner.
	var hedef := ileri
	if a.linear_velocity.dot(ileri) > 6.0:
		hedef = ileri.lerp(a.linear_velocity / hiz, 0.45).normalized()
	if _yon.dot(hedef) < -0.9:
		_yon = hedef
	else:
		_yon = _yon.slerp(hedef, 1.0 - exp(-delta * DONUS_HIZI)).normalized()
	_yukseklik = lerpf(_yukseklik, govde.origin.y, 1.0 - exp(-delta * 14.0))
	var merkez := Vector3(govde.origin.x, _yukseklik, govde.origin.z)
	var uzak := lerpf(5.3, 5.9, oran) + clampf(_ivme * 0.035, -0.75, 0.6)
	var yuk := lerpf(2.0, 1.7, oran)
	var konum := merkez - _yon * uzak + Vector3.UP * yuk
	var bakis := merkez + ileri * lerpf(2.5, 5.0, oran) + Vector3.UP * 0.65
	var aci := lerpf(60.0, 72.0, smoothstep(0.0, 1.0, oran)) + clampf(_ivme * 0.12, -1.5, 2.5)
	if _acilis >= 0.0:
		# Start süzülmesi: ışıklar yanarken kamera aracın ön çaprazından arkasına döner.
		_acilis = _acilis + delta if oyun.kilit else -1.0
		var k := smoothstep(0.0, 1.0, _acilis / ACILIS_SURESI)
		if _acilis < 0.0 or k >= 1.0:
			_acilis = -1.0
		else:
			var donme := lerpf(deg_to_rad(122.0), 0.0, k)
			var yan := govde.basis.x.normalized() * _taraf
			konum = merkez + (-ileri * cos(donme) + yan * sin(donme)) * lerpf(5.8, uzak, k) + Vector3.UP * lerpf(0.8, yuk, k)
			bakis = merkez + ileri * lerpf(0.4, 2.5, k) + Vector3.UP * lerpf(0.45, 0.65, k)
			aci = lerpf(36.0, aci, k)
			kam.fov = aci
	# Kamera yere gömülmesin.
	var isin := PhysicsRayQueryParameters3D.create(konum + Vector3.UP * 4.0, konum - Vector3.UP * 3.0)
	var haric: Array[RID] = []
	for arac: VehicleBody3D in oyun.araclar:
		haric.append(arac.get_rid())
	isin.exclude = haric
	var zemin := a.get_world_3d().direct_space_state.intersect_ray(isin)
	if zemin:
		konum.y = maxf(konum.y, zemin.position.y + 0.55)
	kam.global_position = konum
	kam.look_at(bakis)
	kam.fov = lerpf(kam.fov, aci, 1.0 - exp(-delta * 6.0))

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		gorus_sec((gorus + 1) % 3)
