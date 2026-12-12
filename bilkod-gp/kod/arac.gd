class_name Arac
extends Node3D
## Bir aracın görüntüsü: modeli taşır, tekerlekleri döndürür, fizik durumunu ekrana yansıtır.

var f: Fizik
var pilot: Dictionary
var oyuncu := false
var govde: Node3D
var _yakin: Node3D
var _uzak: Node3D
var _dir: Array[Node3D] = []
var _teker: Array[Node3D] = []
var _simit: Node3D
var _kafa: Node3D
var _kafa_merkez := Vector3(0.0, 0.69, -0.34)     # modele göre kask merkezi
var _teker_r := 0.35
var _toz: GPUParticles3D
var _duman: GPUParticles3D
# Fizik adımları arasında yumuşak geçiş için önceki durum.
var _o_x := 0.0
var _o_z := 0.0
var _o_y := 0.0
var _o_yon := 0.0
var _o_teker := 0.0
var _yatis := 0.0
var _yunus := 0.0

static var _sahneler := {}

static func sahne(model: String, ayrinti: String) -> PackedScene:
	var yol := "res://modeller/%s%s.glb" % [model, ayrinti]
	if not _sahneler.has(yol):
		_sahneler[yol] = load(yol)
	return _sahneler[yol]

func kur(fizik: Fizik, bilgi: Dictionary, oyuncu_mu: bool) -> void:
	f = fizik
	pilot = bilgi
	oyuncu = oyuncu_mu
	govde = Node3D.new()
	add_child(govde)
	_teker_r = 0.33 if bilgi.get("klasik", false) else 0.35
	_yakin = sahne(bilgi["model"], "" if oyuncu else "_LOD1").instantiate()
	govde.add_child(_yakin)
	_bagla(_yakin)
	# Gölgeyi hep sade model düşürür: ayrıntılı model gölge geçişlerinde tekrar tekrar çizilmez.
	_golge_kipi(_yakin, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_uzak = sahne(bilgi["model"], "_LOD2").instantiate()
	govde.add_child(_uzak)
	_bagla(_uzak)
	_golge_kipi(_uzak, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_toz = _parcacik(Color(0.62, 0.52, 0.36, 0.55), 2.4, 1.1)
	_duman = _parcacik(Color(0.92, 0.92, 0.94, 0.38), 1.6, 0.8)
	kaydet()
	goster(1.0, Vector3.ZERO)

func _bagla(model: Node3D) -> void:
	for ad: String in ["Steer_FL", "Steer_FR"]:
		var d := model.find_child(ad, true, false) as Node3D
		if d:
			_dir.append(d)
	for ad: String in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
		var t := model.find_child(ad, true, false) as Node3D
		if t:
			_teker.append(t)
	if model == _yakin:
		_simit = model.find_child("SteeringWheel", true, false) as Node3D
		_kafa = model.find_child("DriverHead", true, false) as Node3D
		if _kafa:
			var kutu := _kapsam(_kafa, Transform3D())
			if kutu.size.y > 0.05:
				_kafa_merkez = _ust_donusum(_kafa.get_parent(), model) * kutu.get_center()

func _golge_kipi(dugum: Node, kip: int) -> void:
	if dugum is GeometryInstance3D:
		(dugum as GeometryInstance3D).cast_shadow = kip
	for c in dugum.get_children():
		_golge_kipi(c, kip)

func _parcacik(renk: Color, boyut: float, omur: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 1, 0.6)
	m.spread = 28.0
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 5.0
	m.gravity = Vector3(0, 0.6, 0)
	m.damping_min = 1.5
	m.damping_max = 2.5
	m.scale_min = 0.5
	m.scale_max = 1.0
	var egri := Curve.new()
	egri.add_point(Vector2(0.0, 0.35))
	egri.add_point(Vector2(1.0, 1.0))
	var et := CurveTexture.new()
	et.curve = egri
	m.scale_curve = et
	var gr := Gradient.new()
	gr.set_color(0, renk)
	gr.set_color(1, Color(renk.r, renk.g, renk.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	m.color_ramp = gt
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.85, 0.05, 0.2)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(boyut, boyut)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.albedo_texture = _puf()
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = qm
	p.draw_pass_1 = q
	p.amount = 48
	p.lifetime = omur
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0, 0.25, 1.9)
	govde.add_child(p)
	return p

static var _puf_doku: GradientTexture2D
static func _puf() -> GradientTexture2D:
	if _puf_doku == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_puf_doku = GradientTexture2D.new()
		_puf_doku.gradient = g
		_puf_doku.fill = GradientTexture2D.FILL_RADIAL
		_puf_doku.fill_from = Vector2(0.5, 0.5)
		_puf_doku.fill_to = Vector2(1.0, 0.5)
		_puf_doku.width = 64
		_puf_doku.height = 64
	return _puf_doku

## Fizik adımından önce çağrılır.
func kaydet() -> void:
	_o_x = f.x
	_o_z = f.z
	_o_y = f.y
	_o_yon = f.yon
	_o_teker = f.teker_acisi

## alfa: son iki fizik durumu arasında 0..1. kamera_yeri: ayrıntı düzeyi seçimi için.
func goster(alfa: float, kamera_yeri: Vector3) -> void:
	var x := lerpf(_o_x, f.x, alfa)
	var z := lerpf(_o_z, f.z, alfa)
	var y := lerpf(_o_y, f.y, alfa)
	var yon := lerp_angle(_o_yon, f.yon, alfa)
	position = Vector3(x, y, z)
	_yunus = lerpf(_yunus, atan(f.egim_boy) + clampf(f.ax, -60.0, 20.0) * 0.00045, 0.25)
	_yatis = lerpf(_yatis, -clampf(f.ay, -50.0, 50.0) * 0.00045, 0.25)
	var titre := 0.0
	if f.kerbde and absf(f.u) > 8.0:
		titre = sin(Time.get_ticks_msec() * 0.09) * 0.004
	rotation = Vector3(_yunus + titre, yon, _yatis)
	# Model, ağırlık merkezinin 14 cm önünde (iki aksın ortası).
	govde.position = Vector3(0, 0, -(f.on_aks - f.aks_arasi() * 0.5))
	var donus := -lerpf(_o_teker, f.teker_acisi, alfa) / _teker_r
	for t in _teker:
		t.rotation.x = donus
	for d in _dir:
		d.rotation.y = f.dir_aci
	if _simit:
		_simit.rotation.z = f.dir_aci * 3.5
	if not oyuncu:
		# Uzaktaki rakip sade modelle çizilir; yakındayken sade model yalnızca gölge düşürür.
		var uzak_mi := position.distance_squared_to(kamera_yeri) > 55.0 * 55.0
		if _yakin.visible == uzak_mi:
			_yakin.visible = not uzak_mi
			_golge_kipi(_uzak, GeometryInstance3D.SHADOW_CASTING_SETTING_ON if uzak_mi else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_toz.emitting = f.pist_disi and absf(f.u) > 6.0
	_duman.emitting = f.kayma > 0.55 and not f.pist_disi

func kafa_goster(acik: bool) -> void:
	if _kafa:
		_kafa.visible = acik

func kafa_yeri() -> Vector3:
	return _yakin.global_transform * _kafa_merkez

## Düğümün ve çocuklarının, düğümün üst düğümüne göre kapladığı kutu.
static func _kapsam(d: Node3D, ust: Transform3D) -> AABB:
	var t := ust * d.transform
	var kutu := AABB()
	var ilk := true
	if d is MeshInstance3D:
		kutu = t * (d as MeshInstance3D).get_aabb()
		ilk = false
	for c in d.get_children():
		if c is Node3D:
			var ck := _kapsam(c as Node3D, t)
			if ck.size.length() > 0.0:
				kutu = ck if ilk else kutu.merge(ck)
				ilk = false
	return kutu

## d düğümünün, kok düğümüne göre dönüşümü.
static func _ust_donusum(d: Node, kok: Node) -> Transform3D:
	var t := Transform3D()
	while d != null and d != kok:
		if d is Node3D:
			t = (d as Node3D).transform * t
		d = d.get_parent()
	return t
