class_name PistGorsel
extends Node3D
## Pistin ve çevresinin görüntüsü: asfalt, kerbler, çim, çakıl, bariyerler,
## pit binası, tribünler, start ışıkları, ağaçlar, gökyüzü ve ışık.

var pist: Pist
var isik_lambalari: Array[MeshInstance3D] = []
var _isik_yanik: StandardMaterial3D
var _isik_sonuk: StandardMaterial3D
var gunes: DirectionalLight3D
var ortam: Environment

const DUVAR_BOY := 1.05

## Köşe dizileriyle örgü kurmaya yardımcı.
class Yuzey:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func kose(p: Vector3, n: Vector3, t: Vector2, c: Color) -> int:
		v.append(p)
		nrm.append(n)
		uv.append(t)
		col.append(c)
		return v.size() - 1

	## a-b ön kenar (sol, sağ), c-d arka kenar; yüz yukarıdan/önden saat yönünde görünür.
	func dortgen(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, renk: Color, ua := Vector2.ZERO, ub := Vector2.RIGHT, uc := Vector2.DOWN, ud := Vector2.ONE) -> void:
		var i := v.size()
		v.append_array(PackedVector3Array([a, b, c, d]))
		nrm.append_array(PackedVector3Array([n, n, n, n]))
		uv.append_array(PackedVector2Array([ua, ub, uc, ud]))
		col.append_array(PackedColorArray([renk, renk, renk, renk]))
		# Yüz, verilen normalin baktığı taraftan görünsün (ön yüz saat yönünde).
		if (c - a).cross(b - a).dot(n) >= 0.0:
			idx.append_array(PackedInt32Array([i, i + 1, i + 2, i + 1, i + 3, i + 2]))
		else:
			idx.append_array(PackedInt32Array([i, i + 2, i + 1, i + 1, i + 2, i + 3]))

	func kutu(merkez: Vector3, x: Vector3, y: Vector3, z: Vector3, renk: Color) -> void:
		# x, y, z: yarı eksen vektörleri
		var k := [merkez - x - y - z, merkez + x - y - z, merkez - x + y - z, merkez + x + y - z, merkez - x - y + z, merkez + x - y + z, merkez - x + y + z, merkez + x + y + z]
		var xn := x.normalized()
		var yn := y.normalized()
		var zn := z.normalized()
		dortgen(k[2], k[3], k[6], k[7], yn, renk)          # üst
		dortgen(k[0], k[1], k[2], k[3], -zn, renk)         # arka (-z)
		dortgen(k[5], k[4], k[7], k[6], zn, renk)          # ön (+z)
		dortgen(k[4], k[0], k[6], k[2], -xn, renk)         # sol
		dortgen(k[1], k[5], k[3], k[7], xn, renk)          # sağ

	func bos() -> bool:
		return idx.is_empty()

	func ekle(mesh: ArrayMesh, mat: Material) -> void:
		if bos():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = nrm
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)

func kur(p: Pist) -> void:
	pist = p
	_ortam()
	_zemin_seritleri()
	_duvarlar()
	_start_bolgesi()
	_yapilar()
	_arazi_ve_agaclar()

# ---------------------------------------------------------------- malzemeler

func _doku(ad: String) -> Texture2D:
	return load("res://dogal/%s.res" % ad) as Texture2D

func _gurultu(frekans: float, koyu: float, acik: float, boyut := 512) -> NoiseTexture2D:
	var g := FastNoiseLite.new()
	g.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	g.frequency = frekans
	g.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = boyut
	t.height = boyut
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = g
	var r := Gradient.new()
	r.set_color(0, Color(koyu, koyu, koyu))
	r.set_color(1, Color(acik, acik, acik))
	t.color_ramp = r
	return t

func _mat_asfalt() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _doku("asfalt_renk")
	m.normal_enabled = true
	m.normal_texture = _doku("asfalt_normal")
	m.normal_scale = 0.7
	m.roughness_texture = _doku("asfalt_puruz")
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.22
	# Uzaktan tekrar eden desen görünmesin diye büyük lekeler.
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_albedo = _gurultu(0.012, 0.80, 1.06)
	m.uv2_triplanar = true
	m.uv2_world_triplanar = true
	m.uv2_scale = Vector3.ONE * 0.02
	return m

func _mat_cim() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _doku("cim_renk")
	m.normal_enabled = true
	m.normal_texture = _doku("cim_normal")
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.28
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_albedo = _gurultu(0.01, 0.72, 1.12)
	m.uv2_triplanar = true
	m.uv2_world_triplanar = true
	m.uv2_scale = Vector3.ONE * 0.012
	return m

func _mat_cakil() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#c9b48a")
	m.albedo_texture = _gurultu(0.35, 0.72, 1.0, 256)
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.4
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_albedo = _gurultu(0.02, 0.82, 1.08, 256)
	m.uv2_triplanar = true
	m.uv2_world_triplanar = true
	m.uv2_scale = Vector3.ONE * 0.03
	return m

func _mat_boya(puruz := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = puruz
	return m

# ---------------------------------------------------------------- pist şeritleri

func _yukari(i: int) -> Vector3:
	var t := pist.tg[i]
	return Vector3(-pist.egim[i] * t.x, 1.0, -pist.egim[i] * t.y).normalized()

func _nok(i: int, d: float, yuk := 0.0) -> Vector3:
	var q := pist.p[i]
	var s := pist.sag[i]
	return Vector3(q.x + s.x * d, q.y + yuk, q.z + s.y * d)

## İki yanal sınır arasında, pist boyunca kesintisiz şerit.
## sinir_a/sinir_b: her örnek için merkezden uzaklık. maske: şeridin olduğu örnekler (null = hepsi).
func _serit(y: Yuzey, sinir_a: PackedFloat32Array, sinir_b: PackedFloat32Array, kolon: int, yuk_a: float, yuk_b: float, renk: Callable, maske = null) -> void:
	var n := pist.n
	var taban := y.v.size()
	for satir in n + 1:
		var i := satir % n
		var nrm := _yukari(i)
		for c in kolon + 1:
			var k := float(c) / kolon
			var d := lerpf(sinir_a[i], sinir_b[i], k)
			var r: Color = renk.call(i, d) if renk.is_valid() else Color.WHITE
			y.kose(_nok(i, d, lerpf(yuk_a, yuk_b, k)), nrm, Vector2(d * 0.2, satir * pist.adim * 0.2), r)
	for satir in n:
		if maske != null and not (maske[satir] and maske[(satir + 1) % n]):
			continue
		for c in kolon:
			var a := taban + satir * (kolon + 1) + c
			var b := a + 1
			var e := a + kolon + 1
			var f := e + 1
			# a: bu satır sol, b: bu satır sağ, e: sonraki satır sol, f: sonraki satır sağ
			if sinir_a[satir] <= sinir_b[satir]:
				y.idx.append_array(PackedInt32Array([a, e, b, b, e, f]))
			else:
				y.idx.append_array(PackedInt32Array([a, b, e, b, f, e]))

func _dizi(f: Callable) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(pist.n)
	for i in pist.n:
		d[i] = f.call(i)
	return d

func _zemin_seritleri() -> void:
	var n := pist.n
	var mesh := ArrayMesh.new()
	# Asfalt: yarış çizgisi boyunca lastik izi koyuluğu.
	var asfalt := Yuzey.new()
	var eksi_gen := _dizi(func(i: int) -> float: return -pist.gen[i])
	var arti_gen := _dizi(func(i: int) -> float: return pist.gen[i])
	_serit(asfalt, eksi_gen, arti_gen, 12, 0.0, 0.0, func(i: int, d: float) -> Color:
		var u := d - pist.cizgi[i]
		var iz := exp(-u * u / (2.0 * 1.7 * 1.7))
		var k := 1.22 - 0.42 * iz
		return Color(k, k, k * 1.01))
	asfalt.ekle(mesh, _mat_asfalt())

	# Kerbler: kırmızı-beyaz bloklar, dış kenarı hafif yüksek.
	var kerb := Yuzey.new()
	for i in n:
		var j := (i + 1) % n
		if pist.kerb[i] <= 0.0 or pist.kerb[j] <= 0.0:
			continue
		var renk := Color("#d21f26") if (i / 2) % 2 == 0 else Color("#f1f1ee")
		for taraf: float in [-1.0, 1.0]:
			var ic_i := taraf * pist.gen[i]
			var ic_j := taraf * pist.gen[j]
			var dis_i := taraf * (pist.gen[i] + pist.kerb[i])
			var dis_j := taraf * (pist.gen[j] + pist.kerb[j])
			var a := _nok(i, ic_i, 0.012)
			var b := _nok(i, dis_i, 0.07)
			var c := _nok(j, ic_j, 0.012)
			var d := _nok(j, dis_j, 0.07)
			if taraf > 0.0:
				kerb.dortgen(c, d, a, b, _yukari(i), renk)
			else:
				kerb.dortgen(d, c, b, a, _yukari(i), renk)
	kerb.ekle(mesh, _mat_boya(0.55))

	# Beyaz kenar çizgileri.
	var cizgi := Yuzey.new()
	var beyaz := func(_i: int, _d: float) -> Color: return Color("#eeeeea")
	_serit(cizgi, _dizi(func(i: int) -> float: return -pist.gen[i] + 0.12), _dizi(func(i: int) -> float: return -pist.gen[i] + 0.34), 1, 0.014, 0.014, beyaz)
	_serit(cizgi, _dizi(func(i: int) -> float: return pist.gen[i] - 0.34), _dizi(func(i: int) -> float: return pist.gen[i] - 0.12), 1, 0.014, 0.014, beyaz)
	cizgi.ekle(mesh, _mat_boya(0.5))

	# Çim ve çakıl.
	var cim := Yuzey.new()
	var cakil := Yuzey.new()
	var cim_renk := func(i: int, d: float) -> Color:
		# Biçilmiş çim bantları.
		var bant := 0.88 if (int(floor(absf(d) / 3.0)) + i / 14) % 2 == 0 else 1.0
		return Color(0.78 * bant, 0.95 * bant, 0.62 * bant)
	for taraf: float in [-1.0, 1.0]:
		var dv := pist.duvar_sag if taraf > 0.0 else pist.duvar_sol
		var ck := pist.cakil_sag if taraf > 0.0 else pist.cakil_sol
		var kenar := _dizi(func(i: int) -> float: return taraf * (pist.gen[i] + pist.kerb[i]))
		var cakil_ic := _dizi(func(i: int) -> float: return taraf * (pist.gen[i] + Pist.CAKIL_BAS))
		var cakil_dis := _dizi(func(i: int) -> float: return taraf * (dv[i] - Pist.CAKIL_SON))
		var dis := _dizi(func(i: int) -> float: return taraf * (dv[i] + 0.7))
		var cakil_yok := PackedByteArray()
		cakil_yok.resize(n)
		var cakil_var := PackedByteArray()
		cakil_var.resize(n)
		for i in n:
			# Maske komşu örneğe taşsın ki arada boşluk kalmasın.
			var v := ck[i] and ck[(i + 1) % n] and ck[(i - 1 + n) % n]
			cakil_var[i] = 1 if v else 0
			cakil_yok[i] = 0 if (ck[i] and ck[(i + 1) % n] and ck[(i - 1 + n) % n] and ck[(i + 2) % n] and ck[(i - 2 + n) % n]) else 1
		_serit(cim, kenar, dis, 4, 0.0, 0.0, cim_renk, cakil_yok)
		_serit(cim, kenar, cakil_ic, 1, 0.0, 0.0, cim_renk, cakil_var)
		_serit(cim, cakil_dis, dis, 1, 0.0, 0.0, cim_renk, cakil_var)
		_serit(cakil, cakil_ic, cakil_dis, 3, -0.02, -0.02, Callable(), cakil_var)
		# Koridorun dış kenarından aşağı inen etek (arazi ile arada boşluk görünmesin).
		var etek := Yuzey.new()
		for i in n:
			var j := (i + 1) % n
			var a := _nok(i, taraf * (dv[i] + 0.7))
			var b := _nok(j, taraf * (dv[j] + 0.7))
			var nrm := Vector3(pist.sag[i].x * taraf, 0.0, pist.sag[i].y * taraf)
			if taraf > 0.0:
				etek.dortgen(b, a, b + Vector3.DOWN * 4.0, a + Vector3.DOWN * 4.0, nrm, Color(0.6, 0.75, 0.5))
			else:
				etek.dortgen(a, b, a + Vector3.DOWN * 4.0, b + Vector3.DOWN * 4.0, nrm, Color(0.6, 0.75, 0.5))
		cim.v.append_array(etek.v)
		var kay := cim.nrm.size()
		cim.nrm.append_array(etek.nrm)
		cim.uv.append_array(etek.uv)
		cim.col.append_array(etek.col)
		for e in etek.idx:
			cim.idx.append(e + kay)
	cim.ekle(mesh, _mat_cim())
	cakil.ekle(mesh, _mat_cakil())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Zemin"
	add_child(mi)

# ---------------------------------------------------------------- bariyerler

func _duvarlar() -> void:
	var n := pist.n
	var mesh := ArrayMesh.new()
	var beton := Yuzey.new()
	var tel := Yuzey.new()
	const PALET := ["#f2f2f0", "#f2f2f0", "#1c4fd6", "#f2f2f0", "#f2f2f0", "#e02a2a", "#f2f2f0", "#f2f2f0", "#10b6a6", "#f2f2f0", "#f2f2f0", "#ffb000"]
	for taraf: float in [-1.0, 1.0]:
		var dv := pist.duvar_sag if taraf > 0.0 else pist.duvar_sol
		for i in n:
			var j := (i + 1) % n
			var blok := (i / 6) % PALET.size()
			var renk := Color(PALET[blok])
			var a := _nok(i, taraf * dv[i])
			var b := _nok(j, taraf * dv[j])
			var a2 := _nok(i, taraf * (dv[i] + 0.35))
			var b2 := _nok(j, taraf * (dv[j] + 0.35))
			var yuk := Vector3.UP * DUVAR_BOY
			var ic_n := Vector3(-pist.sag[i].x * taraf, 0.0, -pist.sag[i].y * taraf)
			if taraf > 0.0:
				beton.dortgen(a + yuk, b + yuk, a, b, ic_n, renk)                       # piste bakan yüz
				beton.dortgen(a2 + yuk, b2 + yuk, a + yuk, b + yuk, Vector3.UP, Color("#cfcfca"))  # üst
				beton.dortgen(b2 + yuk, a2 + yuk, b2, a2, -ic_n, Color("#b9b9b4"))      # dış yüz
			else:
				beton.dortgen(b + yuk, a + yuk, b, a, ic_n, renk)
				beton.dortgen(b2 + yuk, a2 + yuk, b + yuk, a + yuk, Vector3.UP, Color("#cfcfca"))
				beton.dortgen(a2 + yuk, b2 + yuk, a2, b2, -ic_n, Color("#b9b9b4"))
			# Pist kenarına yakın duvarların üstünde koruma teli.
			if dv[i] - pist.gen[i] < 9.5:
				var t0 := a2 + yuk
				var t1 := b2 + yuk
				var boy := Vector3.UP * 2.8
				var u0 := float(i % 2) * 0.5
				tel.dortgen(t0 + boy, t1 + boy, t0, t1, ic_n, Color.WHITE, Vector2(u0, 0), Vector2(u0 + 0.5, 0), Vector2(u0, 0.7), Vector2(u0 + 0.5, 0.7))
	beton.ekle(mesh, _mat_boya(0.75))
	var tel_mat := StandardMaterial3D.new()
	tel_mat.albedo_texture = _tel_dokusu()
	tel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tel_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tel_mat.roughness = 0.6
	tel_mat.metallic = 0.3
	tel_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var tel_mesh := ArrayMesh.new()
	tel.ekle(tel_mesh, tel_mat)
	var tmi := MeshInstance3D.new()
	tmi.mesh = tel_mesh
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tmi.name = "Tel"
	add_child(tmi)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "Duvarlar"
	add_child(mi)

func _tel_dokusu() -> ImageTexture:
	const B := 256
	var im := Image.create(B, B, true, Image.FORMAT_RGBA8)
	im.fill(Color(0.62, 0.65, 0.68, 0.05))
	for y in B:
		for x in B:
			if x < 4 or y < 3:
				im.set_pixel(x, y, Color(0.36, 0.38, 0.41, 1.0))
			elif x % 6 == 0 or y % 6 == 0:
				im.set_pixel(x, y, Color(0.58, 0.60, 0.63, 0.75))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

# ---------------------------------------------------------------- start bölgesi

func _start_bolgesi() -> void:
	var mesh := ArrayMesh.new()
	var boya := Yuzey.new()
	var n := pist.n
	# Damalı start/finiş çizgisi (iki sıra kare).
	var g := pist.gen[0]
	var kare := 0.5
	var adet := int(2.0 * g / kare)
	var ileri := Vector3(pist.tg[0].x, 0.0, pist.tg[0].y)
	var saga := Vector3(pist.sag[0].x, 0.0, pist.sag[0].y)
	var merkez := pist.p[0] + Vector3.UP * 0.016
	for sira in 2:
		for k in adet:
			var renk := Color("#f4f4f2") if (k + sira) % 2 == 0 else Color("#101012")
			var o := merkez + saga * (-g + k * kare) + ileri * (sira * kare - kare)
			boya.dortgen(o + ileri * kare, o + ileri * kare + saga * kare, o, o + saga * kare, Vector3.UP, renk)
	# Izgara kutuları.
	for k in 10:
		var s := -(Yaris.IZGARA_BAS + Yaris.IZGARA_ARA * k) + 2.95
		var d := -Yaris.IZGARA_YAN if k % 2 == 0 else Yaris.IZGARA_YAN
		var i := pist.ornek(s)
		var il := Vector3(pist.tg[i].x, 0.0, pist.tg[i].y)
		var sg := Vector3(pist.sag[i].x, 0.0, pist.sag[i].y)
		var o := pist.nokta(s, d, 0.016)
		var w := Color("#f4f4f2")
		boya.dortgen(o + il * 0.14 - sg * 1.25, o + il * 0.14 + sg * 1.25, o - sg * 1.25, o + sg * 1.25, Vector3.UP, w)
		for yan: float in [-1.25, 1.11]:
			boya.dortgen(o + sg * yan, o + sg * (yan + 0.14), o + sg * yan - il * 1.6, o + sg * (yan + 0.14) - il * 1.6, Vector3.UP, w)
	boya.ekle(mesh, _mat_boya(0.5))

	# Start ışıkları köprüsü.
	var demir := Yuzey.new()
	var si := pist.ornek(14.0)
	var q := pist.p[si]
	var il2 := Vector3(pist.tg[si].x, 0.0, pist.tg[si].y)
	var sg2 := Vector3(pist.sag[si].x, 0.0, pist.sag[si].y)
	var sol_d := -(pist.duvar_sol[si] + 1.2)
	var sag_d := pist.duvar_sag[si] + 1.2
	var koyu := Color("#2a2d33")
	const KOPRU_Y := 7.2
	for d: float in [sol_d, sag_d]:
		demir.kutu(q + sg2 * d + Vector3.UP * (KOPRU_Y * 0.5), sg2 * 0.3, Vector3.UP * (KOPRU_Y * 0.5), il2 * 0.3, koyu)
	var orta := (sol_d + sag_d) * 0.5
	demir.kutu(q + sg2 * orta + Vector3.UP * KOPRU_Y, sg2 * ((sag_d - sol_d) * 0.5 + 0.3), Vector3.UP * 0.45, il2 * 0.45, koyu)
	# Işık panosu
	demir.kutu(q + Vector3.UP * (KOPRU_Y - 1.25) - il2 * 0.2, sg2 * 4.2, Vector3.UP * 0.75, il2 * 0.22, Color("#101114"))
	demir.ekle(mesh, _mat_boya(0.45))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "Start"
	add_child(mi)

	_isik_yanik = StandardMaterial3D.new()
	_isik_yanik.albedo_color = Color("#ff1a1a")
	_isik_yanik.emission_enabled = true
	_isik_yanik.emission = Color("#ff2010")
	_isik_yanik.emission_energy_multiplier = 6.0
	_isik_sonuk = StandardMaterial3D.new()
	_isik_sonuk.albedo_color = Color("#2a0606")
	_isik_sonuk.roughness = 0.3
	for k in 5:
		for sira in 2:
			var lamba := MeshInstance3D.new()
			var kure := SphereMesh.new()
			kure.radius = 0.27
			kure.height = 0.54
			kure.radial_segments = 16
			kure.rings = 8
			lamba.mesh = kure
			lamba.material_override = _isik_sonuk
			lamba.position = q + sg2 * ((k - 2) * 1.6) + Vector3.UP * (KOPRU_Y - 0.95 - sira * 0.62) - il2 * 0.46
			lamba.set_meta("sira", k)
			add_child(lamba)
			isik_lambalari.append(lamba)

	# Pist üstü tabela.
	var ti := pist.ornek(165.0)
	var tq := pist.p[ti]
	var tsg := Vector3(pist.sag[ti].x, 0.0, pist.sag[ti].y)
	var til := Vector3(pist.tg[ti].x, 0.0, pist.tg[ti].y)
	var tabela := ArrayMesh.new()
	var ty := Yuzey.new()
	var tsol := -(pist.duvar_sol[ti] + 1.0)
	var tsag := pist.duvar_sag[ti] + 1.0
	for d: float in [tsol, tsag]:
		ty.kutu(tq + tsg * d + Vector3.UP * 4.5, tsg * 0.35, Vector3.UP * 4.5, til * 0.35, Color("#e9e9e6"))
	ty.kutu(tq + tsg * ((tsol + tsag) * 0.5) + Vector3.UP * 8.2, tsg * ((tsag - tsol) * 0.5 + 0.35), Vector3.UP * 1.25, til * 0.5, Color("#0e2a6b"))
	ty.ekle(tabela, _mat_boya(0.5))
	var tmi := MeshInstance3D.new()
	tmi.mesh = tabela
	add_child(tmi)
	for yuz: float in [-1.0, 1.0]:
		var yazi := Label3D.new()
		yazi.text = "BİLKOD GRAND PRIX"
		yazi.font = Tema.kalin()
		yazi.font_size = 220
		yazi.pixel_size = 0.0085
		yazi.modulate = Color.WHITE
		yazi.outline_size = 0
		yazi.position = tq + tsg * ((tsol + tsag) * 0.5) + Vector3.UP * 8.2 - til * (0.52 * yuz)
		yazi.rotation.y = pist.yon_acisi(ti) + (PI if yuz < 0.0 else 0.0)
		yazi.shaded = false
		add_child(yazi)

func isiklari_goster(sayi: int) -> void:
	for l in isik_lambalari:
		l.material_override = _isik_yanik if int(l.get_meta("sira")) < sayi else _isik_sonuk

# ---------------------------------------------------------------- yapılar

func _kalabalik_dokusu() -> ImageTexture:
	const W := 512
	const H := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var im := Image.create(W, H, true, Image.FORMAT_RGB8)
	im.fill(Color("#3a3d44"))
	const RENKLER := ["#d9342b", "#f4f1ea", "#1d57c4", "#f2a516", "#2f2f35", "#e8e2d5", "#c7262c", "#6fb3e8", "#f08a1c", "#17a08f", "#fafafa", "#8a1c1c"]
	for sy in range(0, H, 8):
		for sx in range(0, W, 5):
			if rng.randf() < 0.88:
				var c := Color(RENKLER[rng.randi() % RENKLER.size()]).darkened(rng.randf() * 0.25)
				im.fill_rect(Rect2i(sx + 1, sy + 3, 3, 4), c)
				im.fill_rect(Rect2i(sx + 1, sy + 1, 3, 2), Color("#d8a47f").darkened(rng.randf() * 0.4))
		im.fill_rect(Rect2i(0, sy, W, 1), Color("#22242a"))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _bina_dokusu() -> ImageTexture:
	const W := 256
	const H := 128
	var im := Image.create(W, H, true, Image.FORMAT_RGB8)
	im.fill(Color("#e6e7ea"))
	# Üst kat: cam şeridi; alt kat: garaj kapıları.
	im.fill_rect(Rect2i(0, 14, W, 34), Color("#1b2a3d"))
	for x in range(0, W, 32):
		im.fill_rect(Rect2i(x, 14, 2, 34), Color("#c9ccd2"))
	im.fill_rect(Rect2i(0, 56, W, 4), Color("#d21f26"))
	for x in range(0, W, 64):
		im.fill_rect(Rect2i(x + 6, 70, 52, 58), Color("#23262c"))
		im.fill_rect(Rect2i(x + 6, 70, 52, 3), Color("#8d9198"))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _yapilar() -> void:
	var n := pist.n
	var mesh := ArrayMesh.new()
	var bina := Yuzey.new()
	var duz := Yuzey.new()
	var pit_asfalt := Yuzey.new()
	var kalabalik := Yuzey.new()
	# Pit yolu ve pit binası: start düzlüğünün solunda.
	var i := pist.pit_bas + 6
	while true:
		var j := (i + 6) % n
		var da := -(pist.duvar_sol[i % n] + 0.7)
		var db := -(pist.duvar_sol[j] + 0.7)
		var a := _nok(i % n, da, 0.0)
		var b := _nok(j, db, 0.0)
		var a2 := _nok(i % n, da - 15.0, 0.0)
		var b2 := _nok(j, db - 15.0, 0.0)
		pit_asfalt.dortgen(b2, b, a2, a, Vector3.UP, Color(0.5, 0.5, 0.52))
		# Bina: pit yolunun arkasında.
		var a3 := _nok(i % n, da - 15.0, 0.0)
		var b3 := _nok(j, db - 15.0, 0.0)
		var yuk := Vector3.UP * 9.5
		var nrm := Vector3(pist.sag[i % n].x, 0.0, pist.sag[i % n].y)
		var u0 := float((i - pist.pit_bas) / 6) * 0.75
		bina.dortgen(a3 + yuk, b3 + yuk, a3, b3, nrm, Color.WHITE, Vector2(u0, 0), Vector2(u0 + 0.75, 0), Vector2(u0, 1), Vector2(u0 + 0.75, 1))
		var a4 := _nok(i % n, da - 29.0, 0.0)
		var b4 := _nok(j, db - 29.0, 0.0)
		duz.dortgen(a4 + yuk, b4 + yuk, a3 + yuk, b3 + yuk, Vector3.UP, Color("#d7d9dd"))
		duz.dortgen(b4 + yuk, a4 + yuk, b4 + Vector3.DOWN * 3.0, a4 + Vector3.DOWN * 3.0, -nrm, Color("#c4c6ca"))
		# Çatı saçağı
		duz.dortgen(a3 + yuk + nrm * 3.0 + Vector3.UP * 0.3, b3 + yuk + nrm * 3.0 + Vector3.UP * 0.3, a3 + yuk + Vector3.UP * 0.3, b3 + yuk + Vector3.UP * 0.3, Vector3.UP, Color("#f0f1f3"))
		duz.dortgen(b3 + yuk + nrm * 3.0 + Vector3.UP * 0.3, a3 + yuk + nrm * 3.0 + Vector3.UP * 0.3, b3 + yuk + nrm * 3.0, a3 + yuk + nrm * 3.0, nrm, Color("#d21f26"))
		i += 6
		if i % n > pist.pit_son - 12 and i % n < n / 2:
			break
	for t: Array in tribunler(pist):
		_tribun(kalabalik, duz, t[0], t[1], t[2], t[3])
	var bina_mat := StandardMaterial3D.new()
	bina_mat.albedo_texture = _bina_dokusu()
	bina_mat.roughness = 0.7
	bina.ekle(mesh, bina_mat)
	duz.ekle(mesh, _mat_boya(0.8))
	var pm := _mat_asfalt()
	pit_asfalt.ekle(mesh, pm)
	var km := StandardMaterial3D.new()
	km.albedo_texture = _kalabalik_dokusu()
	km.roughness = 0.9
	km.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	kalabalik.ekle(mesh, km)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "Yapilar"
	add_child(mi)

## Tribünlerin yeri: [başlangıç örneği, uzunluk (örnek), taraf (+1 sağ), çatılı mı].
## Start düzlüğünün sağı ve geniş kaçış alanlı bazı virajların dışı.
static func tribunler(p: Pist) -> Array:
	var liste := [[p.n - 150, 110, 1.0, true]]
	for v in p.virajlar.size():
		if v in [0, 6, 7, 8, 11, 13]:
			var vi := p.virajlar[v]
			var taraf := 1.0 if p.egri[vi] > 0.0 else -1.0      # virajın dışı
			var dv := p.duvar_sag if taraf > 0.0 else p.duvar_sol
			if dv[vi] - p.gen[vi] > 12.0:
				liste.append([vi - 22, 44, taraf, false])
	return liste

## Pist kenarında basamaklı tribün. bas: başlangıç örneği, uzun: örnek sayısı, taraf: +1 sağ.
func _tribun(kalabalik: Yuzey, duz: Yuzey, bas: int, uzun: int, taraf: float, catili: bool) -> void:
	var n := pist.n
	var dv := pist.duvar_sag if taraf > 0.0 else pist.duvar_sol
	const ADIM := 4
	var derin := 16.0 if catili else 11.0
	var yuksek := 10.0 if catili else 6.5
	for k in range(0, uzun, ADIM):
		var i := posmod(bas + k, n)
		var j := posmod(bas + k + ADIM, n)
		var a := _nok(i, taraf * (dv[i] + 4.0), 1.6)
		var b := _nok(j, taraf * (dv[j] + 4.0), 1.6)
		var a2 := _nok(i, taraf * (dv[i] + 4.0 + derin), 1.6 + yuksek)
		var b2 := _nok(j, taraf * (dv[j] + 4.0 + derin), 1.6 + yuksek)
		var ic := Vector3(-pist.sag[i].x * taraf, 0.0, -pist.sag[i].y * taraf)
		var nrm := (ic * yuksek + Vector3.UP * derin).normalized()
		var u0 := float(k) / ADIM * 0.25
		var u1 := u0 + 0.25
		var taban_a := _nok(i, taraf * (dv[i] + 4.0), -2.6)
		var taban_b := _nok(j, taraf * (dv[j] + 4.0), -2.6)
		if taraf > 0.0:
			kalabalik.dortgen(a2, b2, a, b, nrm, Color.WHITE, Vector2(u0, 0), Vector2(u1, 0), Vector2(u0, 1), Vector2(u1, 1))
			duz.dortgen(a, b, taban_a, taban_b, ic, Color("#9da1a8"))
		else:
			kalabalik.dortgen(b2, a2, b, a, nrm, Color.WHITE, Vector2(u1, 0), Vector2(u0, 0), Vector2(u1, 1), Vector2(u0, 1))
			duz.dortgen(b, a, taban_b, taban_a, ic, Color("#9da1a8"))
		# Arka duvar
		var arka_a := Vector3(a2.x, a.y - 2.6, a2.z)
		var arka_b := Vector3(b2.x, b.y - 2.6, b2.z)
		if taraf > 0.0:
			duz.dortgen(b2, a2, arka_b, arka_a, -ic, Color("#7c8088"))
		else:
			duz.dortgen(a2, b2, arka_a, arka_b, -ic, Color("#7c8088"))
		if catili:
			var c0 := a2 + Vector3.UP * 3.2
			var c1 := b2 + Vector3.UP * 3.2
			var c2 := c0 + ic * (derin + 2.0) + Vector3.UP * 1.4
			var c3 := c1 + ic * (derin + 2.0) + Vector3.UP * 1.4
			# Çatı iki yüzlü görünsün diye alt ve üst.
			if taraf > 0.0:
				duz.dortgen(c0, c1, c2, c3, Vector3.UP, Color("#eceef1"))
				duz.dortgen(c1, c0, c3, c2, Vector3.DOWN, Color("#b8bbc1"))
			else:
				duz.dortgen(c1, c0, c3, c2, Vector3.UP, Color("#eceef1"))
				duz.dortgen(c0, c1, c2, c3, Vector3.DOWN, Color("#b8bbc1"))
			if (k / ADIM) % 3 == 0:
				duz.kutu(a2 + Vector3.UP * 1.6, Vector3(0.25, 0, 0), Vector3.UP * 1.6, Vector3(0, 0, 0.25), Color("#5d6168"))

# ---------------------------------------------------------------- arazi ve ağaçlar

func _arazi_ve_agaclar() -> void:
	var veri: Arazi = load("res://veri/arazi.res")
	if veri == null:
		push_warning("arazi.res yok: araclar/arazi_pisir.gd çalıştırılmalı")
		return
	var mi := MeshInstance3D.new()
	mi.mesh = veri.mesh
	mi.material_override = _mat_cim()
	(mi.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Arazi"
	add_child(mi)
	# Ağaçlar: bölge bölge toplu çizim; yakın bölgeler ayrıntılı, uzaklar sade.
	var modeller := {}
	for ad: String in ["fir_sapling_a", "fir_sapling_b", "fir_sapling_c", "pine_sapling_small_a", "pine_sapling_small_b", "pine_sapling_small_c", "island_tree_02"]:
		modeller[ad] = [load("res://dogal/orta_%s.res" % ad), load("res://dogal/uzak_%s.res" % ad)]
	var adlar := modeller.keys()
	var gruplar := {}
	for k in veri.agac_yer.size():
		var yer := veri.agac_yer[k]
		var tur: int = veri.agac_tur[k]
		var anahtar := Vector3i(int(floor(yer.x / 110.0)), int(floor(yer.z / 110.0)), tur)
		if not gruplar.has(anahtar):
			gruplar[anahtar] = []
		gruplar[anahtar].append(k)
	for anahtar: Vector3i in gruplar:
		var liste: Array = gruplar[anahtar]
		var ad: String = adlar[anahtar.z]
		var merkez := Vector3.ZERO
		for k: int in liste:
			merkez += veri.agac_yer[k]
		merkez /= liste.size()
		for kademe in 2:
			var model: Mesh = modeller[ad][kademe]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = model
			mm.instance_count = liste.size()
			var boy_olcek := 1.0 / maxf(model.get_aabb().size.y, 0.1)
			for e in liste.size():
				var k: int = liste[e]
				var o := veri.agac_boy[k] * boy_olcek
				mm.set_instance_transform(e, Transform3D(Basis(Vector3.UP, veri.agac_yon[k]).scaled(Vector3.ONE * o), veri.agac_yer[k] - merkez))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = merkez
			if kademe == 0:
				mmi.visibility_range_end = 170.0
				mmi.visibility_range_end_margin = 10.0
			else:
				mmi.visibility_range_begin = 170.0
				mmi.visibility_range_begin_margin = 10.0
				mmi.visibility_range_end = 1500.0
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)

# ---------------------------------------------------------------- gökyüzü ve ışık

const GOK_KODU := """
shader_type sky;
uniform sampler2D bulut : repeat_enable, filter_linear_mipmap;
uniform vec3 ust : source_color = vec3(0.13, 0.33, 0.70);
uniform vec3 ufuk : source_color = vec3(0.66, 0.79, 0.92);
uniform vec3 zemin : source_color = vec3(0.30, 0.36, 0.30);
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(ufuk, ust, pow(clamp(y, 0.0, 1.0), 0.42));
	if (y < 0.0) {
		c = mix(ufuk, zemin, clamp(-y * 5.0, 0.0, 1.0));
	}
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	if (y > 0.015) {
		vec2 uv = EYEDIR.xz / (y + 0.10);
		float n = texture(bulut, uv * 0.045).r * 0.62 + texture(bulut, uv * 0.13 + vec2(0.37, 0.11)).r * 0.38;
		float k = smoothstep(0.47, 0.72, n) * smoothstep(0.015, 0.20, y);
		vec3 bc = mix(vec3(0.70, 0.74, 0.82), vec3(1.0, 0.99, 0.97), smoothstep(0.50, 0.85, n));
		bc *= 0.92 + 0.25 * pow(s, 3.0);
		c = mix(c, bc, k * 0.88);
	}
	c += vec3(1.0, 0.93, 0.80) * (pow(s, 1400.0) * 12.0 + pow(s, 40.0) * 0.22 + pow(s, 6.0) * 0.06);
	COLOR = c;
}
"""

func _ortam() -> void:
	var gok_mat := ShaderMaterial.new()
	var kod := Shader.new()
	kod.code = GOK_KODU
	gok_mat.shader = kod
	gok_mat.set_shader_parameter("bulut", _gurultu(0.006, 0.0, 1.0, 1024))
	var gok := Sky.new()
	gok.sky_material = gok_mat
	gok.radiance_size = Sky.RADIANCE_SIZE_128
	gok.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	ortam = Environment.new()
	ortam.background_mode = Environment.BG_SKY
	ortam.sky = gok
	ortam.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ortam.ambient_light_energy = 0.95
	ortam.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	ortam.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ortam.tonemap_white = 5.0
	ortam.tonemap_exposure = 1.0
	ortam.fog_enabled = true
	ortam.fog_light_color = Color(0.70, 0.80, 0.92)
	ortam.fog_density = 0.00055
	ortam.fog_sky_affect = 0.0
	ortam.fog_aerial_perspective = 0.5
	ortam.ssao_enabled = true
	ortam.ssao_radius = 1.2
	ortam.ssao_intensity = 1.6
	ortam.glow_enabled = true
	ortam.glow_intensity = 0.5
	ortam.glow_bloom = 0.04
	ortam.glow_hdr_threshold = 1.15
	ortam.adjustment_enabled = true
	ortam.adjustment_contrast = 1.06
	ortam.adjustment_saturation = 1.10
	var we := WorldEnvironment.new()
	we.environment = ortam
	add_child(we)
	gunes = DirectionalLight3D.new()
	gunes.rotation = Vector3(deg_to_rad(-46.0), deg_to_rad(-128.0), 0.0)
	gunes.light_color = Color(1.0, 0.955, 0.88)
	gunes.light_energy = 1.45
	gunes.shadow_enabled = true
	gunes.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	gunes.directional_shadow_max_distance = 260.0
	gunes.directional_shadow_blend_splits = true
	gunes.shadow_bias = 0.04
	gunes.shadow_normal_bias = 1.2
	gunes.light_angular_distance = 0.6
	add_child(gunes)
