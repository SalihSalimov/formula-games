extends Node3D
## İstanbul Park. Pist verisinden (orta çizgi, genişlik, yükseklik) yolu, bariyerleri,
## pit binasını ve tribünü kurar. Araçların pistteki yerini ve turlarını da buradan takip ederiz.

const VERI := preload("pist_verisi.json")

var oyun: Node3D
var points := PackedVector3Array()
var widths := PackedFloat32Array()
var right := PackedVector3Array()
var corners: Array
var station := PackedFloat32Array()      # her noktanın start çizgisine uzaklığı (m)
var apex_limits := PackedFloat32Array()  # her virajın önerilen hızı (m/sn)
var hiz_siniri := PackedFloat32Array()   # her nokta için güvenli hız (m/sn)
var lap_length := 0.0
var start_pose: Transform3D
var floor_limit := 0.0
enum { BOYA, ASFALT, CAKIL, CIM }         # yüzey türleri: her birinin kendi dokusu var
var yuzeyler: Array = []                 # tür -> [köşeler, yüzey yönleri, renkler]
var faces := PackedVector3Array()
var boxes: Array[Transform3D] = []
var box_colors := PackedColorArray()

## Bir aracın pistteki durumu: hangi noktada, kaçıncı turda, tur süresi kaç.
class Takip:
	var idx := 0
	var gecis := 0          # start çizgisinden ileri yönde geçiş sayısı
	var isaret := 0         # bu turda geçilen ara kontrol noktası (0-3)
	var tur := 0            # tamamlanan tur
	var sure := 0.0         # içinde bulunulan turun süresi
	var son := 0.0
	var en_iyi := 0.0
	var mesafe := 0.0       # yarıştaki toplam ilerleme (m)
	var saat_calisiyor := false

func _ready() -> void:
	var data: Dictionary = VERI.data
	corners = data["corners"]
	for row: Array in data["points"]:
		points.append(Vector3(row[0], row[1], row[2]))
		widths.append(row[3])
		floor_limit = minf(floor_limit, row[1] - 5.0)
	for i in points.size():
		var t := points[(i + 1) % points.size()] - points[posmod(i - 1, points.size())]
		right.append(Vector3(-t.z, 0, t.x).normalized())
	_hiz_profili()
	start_pose = izgara(0)
	_build_track()
	_build_paddock()
	_finish_boxes()
	_build_trees()
	if oyun:
		oyun.pist = self

var _tur_mesafesi := 0.0

func _process(delta: float) -> void:
	# Pistte henüz araç yokken kamera pistin üstünde helikopter turu atar.
	if oyun == null or oyun.arac != null or oyun.var_mi("kamera"):
		return
	_tur_mesafesi = fmod(_tur_mesafesi + delta * 55.0, lap_length)
	var n := points.size()
	var i := int(_tur_mesafesi / lap_length * n) % n
	var kesir := _tur_mesafesi / lap_length * n - floorf(_tur_mesafesi / lap_length * n)
	var yer := points[i].lerp(points[(i + 1) % n], kesir)
	var ileri := points[(i + 22) % n]
	var kam: Camera3D = oyun.kamera
	var hedef := yer + Vector3.UP * 16.0 - (ileri - yer).normalized() * 14.0
	kam.global_position = hedef if kam.global_position.distance_to(hedef) > 80.0 else kam.global_position.lerp(hedef, 1.0 - exp(-delta * 3.0))
	kam.look_at(ileri + Vector3.UP * 1.0)

func _pose(i: int, lateral: float, height: float) -> Transform3D:
	i = posmod(i, points.size())
	# Araçta ileri yön yerel +Z eksenidir.
	var fwd := (points[(i + 1) % points.size()] - points[i]).normalized()
	var basis := Basis.looking_at(-fwd, Vector3.UP)
	return Transform3D(basis, points[i] + right[i] * lateral + Vector3.UP * height)

## Izgaradaki n. yer (0 en önde). Araçlar çapraz dizilir.
func izgara(n: int) -> Transform3D:
	return _pose(-6 - n * 2, -2.6 if n % 2 == 0 else 2.6, 0.15)

func en_yakin(konum: Vector3, ipucu: int) -> int:
	var en_iyi := INF
	var sonuc := ipucu
	var ilk := ipucu - 16
	var son := ipucu + 17
	if points[posmod(ipucu, points.size())].distance_squared_to(konum) > 10000.0:
		ilk = 0
		son = points.size()
	for aday in range(ilk, son):
		var i := posmod(aday, points.size())
		var d := points[i].distance_squared_to(konum)
		if d < en_iyi:
			en_iyi = d
			sonuc = i
	return sonuc

func yanal(i: int, konum: Vector3) -> float:
	return (konum - points[i]).dot(right[i])

func tutus(i: int, konum: Vector3) -> float:
	var kayma := absf(yanal(i, konum))
	return lerpf(1.0, 0.56, smoothstep(widths[i], widths[i] + 2.0, kayma))

func yeni_takip(konum: Vector3) -> Takip:
	var t := Takip.new()
	t.idx = en_yakin(konum, 0)
	t.mesafe = station[t.idx] - lap_length
	return t

func takip_guncelle(arac: VehicleBody3D, t: Takip, delta: float) -> void:
	var n := points.size()
	var onceki := t.idx
	t.idx = en_yakin(arac.global_position, t.idx)
	arac.set_surface_grip(tutus(t.idx, arac.global_position))
	if t.saat_calisiyor:
		t.sure += delta
	for k in [1, 2, 3]:
		var kapi: int = k * n / 4
		if t.isaret == k - 1 and onceki < kapi and t.idx >= kapi and t.idx < kapi + 40:
			t.isaret = k
	if onceki > n - 40 and t.idx < 40:
		t.gecis += 1
		if not t.saat_calisiyor:
			t.saat_calisiyor = true
			t.sure = 0.0
		elif t.isaret >= 3:
			t.tur += 1
			t.son = t.sure
			t.en_iyi = t.son if t.en_iyi == 0.0 else minf(t.en_iyi, t.son)
			t.sure = 0.0
		t.isaret = 0
	elif onceki < 40 and t.idx > n - 40:
		t.gecis -= 1
	t.mesafe = (t.gecis - 1) * lap_length + station[t.idx]

func _point(i: int, lateral: float, height: float = 0.0) -> Vector3:
	return points[i]+right[i]*lateral+Vector3.UP*height

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,yuzey := BOYA) -> void:
	var normal := (c-a).cross(b-a).normalized()
	var hedef: Array = yuzeyler[yuzey]
	for point in [a,b,c,c,b,d]:
		hedef[0].append(point)
		hedef[1].append(normal)
		hedef[2].append(color.srgb_to_linear())

func _strip(i: int,j: int,l0: float,r0: float,l1: float,r1: float,h: float,color: Color,yuzey := BOYA) -> void:
	_quad(_point(i,l0,h),_point(j,l1,h),_point(i,r0,h),_point(j,r1,h),color,yuzey)

## Tekrarlayan gürültü dokusu: yüzeye pütür ve renk oynaması verir.
func _doku(frekans: float,koyu: float,acik: float,kabartma := false) -> NoiseTexture2D:
	var gurultu := FastNoiseLite.new()
	gurultu.frequency=frekans
	gurultu.fractal_octaves=4
	var doku := NoiseTexture2D.new()
	doku.width=512
	doku.height=512
	doku.seamless=true
	doku.generate_mipmaps=true
	doku.noise=gurultu
	if kabartma:
		doku.as_normal_map=true
		doku.bump_strength=acik
	else:
		var renk := Gradient.new()
		renk.set_color(0,Color(koyu,koyu,koyu))
		renk.set_color(1,Color(acik,acik,acik))
		doku.color_ramp=renk
	return doku

## dogal/ klasöründeki hazır bir dokuyu açar (yoksa null). Dosyalar oyun açılırken okunur.
func _hazir_doku(ad: String, normal := false) -> Texture2D:
	# Önce önceden sıkıştırılmış hali (araclar/doku_hazirla.gd yapar); yoksa resim dosyası.
	var hazir := "res://dogal/" + ad.get_basename() + ".res"
	if FileAccess.file_exists(hazir):
		return load(hazir) as Texture2D
	var yol := ProjectSettings.globalize_path("res://dogal/" + ad)
	if not FileAccess.file_exists(yol):
		return null
	var resim := Image.load_from_file(yol)
	if resim == null:
		return null
	resim.generate_mipmaps(normal)
	return ImageTexture.create_from_image(resim)

## Bir yüzey türünün malzemesi. Dokular dünya konumuna göre döşenir (yakından pütür, uzaktan lekeler).
func _malzeme(yuzey: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.96
	if yuzey==BOYA:
		mat.roughness=.7
		return mat
	var hazir := _hazir_malzeme(yuzey, mat)
	if hazir:
		return hazir
	var ince: Array = {ASFALT:[.3,.72,1.0,.3],CAKIL:[.22,.7,1.08,.5],CIM:[.09,.66,1.1,.22]}[yuzey]
	mat.albedo_texture=_doku(ince[0],ince[1],ince[2])
	mat.uv1_triplanar=true
	mat.uv1_world_triplanar=true
	mat.uv1_scale=Vector3.ONE*ince[3]
	mat.detail_enabled=true
	mat.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	mat.detail_albedo=_doku(.012,.8,1.06)
	mat.uv2_triplanar=true
	mat.uv2_world_triplanar=true
	mat.uv2_scale=Vector3.ONE*.03
	if yuzey==ASFALT:
		mat.roughness=.86
		mat.normal_enabled=true
		mat.normal_texture=_doku(.3,0.0,2.5,true)
		mat.normal_scale=.45
	return mat

## Asfalt (Poly Haven "Asphalt Track") ve çim (Terrain3D ground037) için gerçek fotoğraf dokuları.
## Dosyalar yoksa null döner ve eski, koddan üretilen dokular kullanılır.
func _hazir_malzeme(yuzey: int, mat: StandardMaterial3D) -> StandardMaterial3D:
	if yuzey==ASFALT:
		var renk := _hazir_doku("asfalt_renk.jpg")
		if renk == null:
			return null
		mat.albedo_texture=renk
		mat.normal_enabled=true
		mat.normal_texture=_hazir_doku("asfalt_normal.jpg", true)
		mat.normal_scale=.8
		mat.roughness=1.0
		mat.roughness_texture=_hazir_doku("asfalt_puruz.jpg")
		mat.uv1_scale=Vector3.ONE*.25        # doku 4 m'de bir tekrarlar
	elif yuzey==CIM:
		var renk := _hazir_doku("cim_renk.png")
		if renk == null:
			return null
		mat.albedo_texture=renk
		mat.normal_enabled=true
		mat.normal_texture=_hazir_doku("cim_normal.png", true)
		mat.roughness=1.0
		mat.roughness_texture=mat.normal_texture
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		mat.uv1_scale=Vector3.ONE*.3
	else:
		return null
	mat.uv1_triplanar=true
	mat.uv1_world_triplanar=true
	# Uzaktan bakınca tekrar eden desen görünmesin: büyük, yumuşak lekeler üstüne biner.
	mat.detail_enabled=true
	mat.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	mat.detail_albedo=_doku(.012,.82,1.08)
	mat.uv2_triplanar=true
	mat.uv2_world_triplanar=true
	mat.uv2_scale=Vector3.ONE*.03
	return mat

func _build_track() -> void:
	var hazir := FileAccess.file_exists(ProjectSettings.globalize_path("res://dogal/asfalt_renk.jpg"))
	# Hazır dokular kendi rengini taşır; köşe rengi yalnızca biçilmiş çim bantlarını verir.
	var asphalt := Color("#ffffff") if hazir else Color("#4d4f53")
	var grass := Color("#e6ecd8") if hazir else Color("#66763f")
	var floor_y := floor_limit-2.4
	for tur in 4:
		yuzeyler.append([PackedVector3Array(),PackedVector3Array(),PackedColorArray()])
	var gravel := Color("#a09886")
	var ivory := Color("#e4e1d7")
	var red := Color("#a83834")
	for i in points.size():
		var j := (i+1)%points.size()
		var w := widths[i]
		var w1 := widths[j]
		var out0 := w+14.0
		var out1 := w1+14.0
		_strip(i,j,-w,w,-w1,w1,0.0,asphalt,ASFALT)
		# Çim biçilmiş gibi açık-koyu bantlar halinde.
		var cim := grass.lightened(.05) if (i/4)%2==0 else grass.darkened(.06)
		# Continuous collision includes runoff and both soft shoulders. Use the
		# same triangle diagonal as the visible surface through grade changes.
		for side in [[-out0,-w,-out1,-w1],[-w,w,-w1,w1],[w,out0,w1,out1]]:
			var a := _point(i,side[0])
			var b := _point(j,side[2])
			var c := _point(i,side[1])
			var d := _point(j,side[3])
			faces.append_array(PackedVector3Array([a,b,c,c,b,d]))
		for side: float in [-1,1]:
			_strip(i,j,side*w-.09,side*w+.09,side*w1-.09,side*w1+.09,.012,ivory)
			_strip(i,j,side*(w+4.0)-4,side*(w+4.0)+4,side*(w1+4.0)-4,side*(w1+4.0)+4,-.012,gravel,CAKIL)
			_strip(i,j,side*(w+24)-16,side*(w+24)+16,side*(w1+24)-16,side*(w1+24)+16,-.025,cim,CIM)
			# Çimin dış kenarından ovaya inen yamaç: pist havada asılı bir şerit gibi durmasın.
			var ic0 := _point(i,side*(w+40),-.025)
			var ic1 := _point(j,side*(w1+40),-.025)
			var dis0 := _point(i,side*(w+190))
			var dis1 := _point(j,side*(w1+190))
			dis0.y=floor_y
			dis1.y=floor_y
			if side<0:
				_quad(dis0,dis1,ic0,ic1,grass,CIM)
			else:
				_quad(ic0,ic1,dis0,dis1,grass,CIM)
			var bend := right[posmod(i-4,points.size())].cross(right[(i+4)%points.size()]).y
			if absf(bend)>.043 and bend*side<0.0:
				var stripe := red if i%2 else ivory
				_strip(i,j,side*(w+.53)-.53,side*(w+.53)+.53,side*(w1+.53)-.53,side*(w1+.53)+.53,.025,stripe)
			var wall_start := _point(i,side*(w+14))
			var wall_end := _point(j,side*(w1+14))
			var wall_h := Vector3.UP*.89
			faces.append_array(PackedVector3Array([wall_start,wall_start+wall_h,wall_end,wall_end,wall_start+wall_h,wall_end+wall_h]))
			if i%3==0:
				_box(i,side*(w+14),.46,Vector3(.32,.85,13.93),Color("#9a9fa1"))
	for i in 20:
		var offset := (i-9.5)*.95
		var square := Color("#15171c") if i%2 else ivory
		_box(0,offset,.018,Vector3(.95,.025,.65),square)
	var mesh := ArrayMesh.new()
	var cim_malzemesi: StandardMaterial3D
	for tur in yuzeyler.size():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=yuzeyler[tur][0]
		arrays[Mesh.ARRAY_NORMAL]=yuzeyler[tur][1]
		arrays[Mesh.ARRAY_COLOR]=yuzeyler[tur][2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat := _malzeme(tur)
		mesh.surface_set_material(tur,mat)
		if tur==CIM:
			cim_malzemesi=mat
	var visual := MeshInstance3D.new()
	visual.mesh=mesh
	add_child(visual)
	var body := StaticBody3D.new()
	body.name="Asphalt"
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision=true
	var collider := CollisionShape3D.new()
	collider.shape=shape
	body.add_child(collider)
	add_child(body)
	yuzeyler.clear()
	faces.clear()
	# A continuous low field carries the horizon beyond the sculpted road shoulders.
	var field := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size=Vector2(6000,6000)
	var earth: StandardMaterial3D = cim_malzemesi.duplicate()
	earth.vertex_color_use_as_albedo=false
	earth.albedo_color=grass
	plane.material=earth
	field.mesh=plane
	field.position.y=floor_limit-2.0
	add_child(field)

func _box(i: int,lateral: float,h: float,size: Vector3,color: Color) -> void:
	var pose := _pose(i,lateral,h)
	pose.basis=pose.basis.scaled_local(size)
	boxes.append(pose)
	box_colors.append(color.srgb_to_linear())

func _build_paddock() -> void:
	var cream := Color("#cec8bc")
	var windows := Color("#476b79")
	for i in range(-36,57,3):
		_box(i,-40,4,Vector3(16,8,13.78),cream)
		_box(i,-31.91,2.1,Vector3(.26,3.5,10.8),Color("#39434b"))
		_box(i,-31.83,6.1,Vector3(.28,2.0,13.3),windows)
		_box(i,-40,8.2,Vector3(17.3,.45,13.85),cream)
	for i in range(-24,44,4):
		for row in 13:
			_box(i,25+row*.92,.35+row*.47,Vector3(1,.7,18.55),Color("#b14345") if row%4==0 else Color("#566980"))
		_box(i,31,9.8,Vector3(18,.38,18.65),cream)
		_box(i,38,4.8,Vector3(.32,9.6,.32),windows)
	for i in [-36,56]:
		for floor_index in 7:
			_cylinder(i,1.4+floor_index*3,8,8,2.8,windows)
			_cylinder(i,2.86+floor_index*3,8.65,8.65,.39,cream)
		_cylinder(i,23.15,9.1,.1,4.6,Color("#53636d"))
	for side in [-12,12]:
		_box(0,side,3.7,Vector3(.5,7.4,.8),Color("#444c54"))
	_box(0,0,7.1,Vector3(24.5,1.7,.8),Color("#212d35"))
	_label(0,0,7.15,"İSTANBUL PARK",.023)
	for i in corners.size():
		var index := int(corners[i])-13
		_box(index,18,1.2,Vector3(.16,2.4,.17),windows)
		_box(index,18,2.55,Vector3(3.4,1.2,.18),Color("#242b34"))
		_label(index,18,2.55,"T%d"%(i+1),.015)

func _label(i: int,lateral: float,h: float,text: String,pixel_size: float) -> void:
	var label := Label3D.new()
	label.text=text
	label.font_size=52
	label.pixel_size=pixel_size
	label.outline_size=1
	label.double_sided=true
	var pose := _pose(i,lateral,h)
	pose.origin-=pose.basis.z*.48
	pose.basis=pose.basis.rotated(Vector3.UP,PI)
	label.transform=pose
	add_child(label)

func _cylinder(i: int,h: float,bottom: float,top: float,height: float,color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments=24
	mesh.rings=1
	mesh.bottom_radius=bottom
	mesh.top_radius=top
	mesh.height=height
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mesh.material=mat
	node.mesh=mesh
	node.position=_pose(i,-43,h).origin
	add_child(node)

## Bir hazır şekli (silindir, küre) verilen yere taşıyıp ağaç şekline ekler.
func _sekil_ekle(hedef: Array,sekil: PrimitiveMesh,yer: Transform3D,renk: Color) -> void:
	var d := sekil.get_mesh_arrays()
	var bas: int = hedef[0].size()
	for v: Vector3 in d[Mesh.ARRAY_VERTEX]:
		hedef[0].append(yer*v)
		hedef[2].append(renk)
	for yon: Vector3 in d[Mesh.ARRAY_NORMAL]:
		hedef[1].append(yon)
	for k: int in d[Mesh.ARRAY_INDEX]:
		hedef[3].append(bas+k)

func _agac_sekli(cam: bool) -> ArrayMesh:
	var d := [PackedVector3Array(),PackedVector3Array(),PackedColorArray(),PackedInt32Array()]
	var govde := CylinderMesh.new()
	govde.top_radius=.16
	govde.bottom_radius=.26
	govde.height=3.0
	govde.radial_segments=6
	govde.rings=1
	_sekil_ekle(d,govde,Transform3D(Basis.IDENTITY,Vector3(0,1.5,0)),Color(.5,.33,.25))
	if cam:
		for kat: Array in [[1.75,5.2,4.2],[1.25,3.6,6.4]]:
			var koni := CylinderMesh.new()
			koni.top_radius=0.0
			koni.bottom_radius=kat[0]
			koni.height=kat[1]
			koni.radial_segments=8
			koni.rings=1
			_sekil_ekle(d,koni,Transform3D(Basis.IDENTITY,Vector3(0,kat[2],0)),Color.WHITE)
	else:
		for top: Array in [[2.1,Vector3(0,4.1,0)],[1.45,Vector3(1.0,5.0,.5)],[1.3,Vector3(-.9,3.5,-.7)]]:
			var kure := SphereMesh.new()
			kure.radius=top[0]
			kure.height=top[0]*1.75
			kure.radial_segments=8
			kure.rings=4
			_sekil_ekle(d,kure,Transform3D(Basis.IDENTITY,top[1]),Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=d[0]
	arrays[Mesh.ARRAY_NORMAL]=d[1]
	arrays[Mesh.ARRAY_COLOR]=d[2]
	arrays[Mesh.ARRAY_INDEX]=d[3]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=1.0
	mesh.surface_set_material(0,mat)
	return mesh

## dogal/ klasöründeki hazır ağaç modelleri: [çam ve ladinler, yapraklılar]. Yoksa boş.
## Her ağacın yakın hali agac_, orta hali orta_, uzak hali uzak_, gölgesi golge_ dosyasındadır.
func _hazir_agaclar() -> Array:
	var turler := [[], []]
	var klasor := ProjectSettings.globalize_path("res://dogal")
	if not DirAccess.dir_exists_absolute(klasor):
		return turler
	for dosya in DirAccess.get_files_at(klasor):
		if dosya.begins_with("agac_") and dosya.ends_with(".res"):
			var mesh := load("res://dogal/" + dosya) as Mesh
			if mesh == null:
				continue
			for kademe in ["orta", "uzak", "golge"]:
				var yol := "res://dogal/" + dosya.replace("agac_", kademe + "_")
				mesh.set_meta(kademe, load(yol) if FileAccess.file_exists(yol) else mesh)
			turler[1 if dosya.contains("island") else 0].append(mesh)
	return turler

## Bariyerlerin dışındaki çimlere ağaç diker: yarısı çam, yarısı yapraklı.
func _build_trees() -> void:
	var hazir := _hazir_agaclar()
	if hazir[0].size() and hazir[1].size():
		_hazir_agaclari_dik(hazir)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed=26
	var n := points.size()
	var yerler := [[],[]]
	var renkler := [[],[]]
	for deneme in 900:
		var i := rng.randi()%n
		var side := -1.0 if rng.randf()<.5 else 1.0
		var yer := _point(i,side*(widths[i]+rng.randf_range(18.0,38.0)),-.3)
		var boy := rng.randf_range(.8,1.55)
		var tur := 0 if rng.randf()<.5 else 1
		var renk := Color.from_hsv(rng.randf_range(.23,.31),rng.randf_range(.45,.62),rng.randf_range(.3,.46))
		if i<66 or i>n-44:
			continue    # start düzlüğünde pit binası ve tribün var
		var bos := true
		for k in range(0,n,3):
			var fark := points[k]-yer
			if fark.x*fark.x+fark.z*fark.z<pow(widths[k]+16.5,2.0):
				bos=false
				break
		if bos:
			yerler[tur].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(boy,boy*rng.randf_range(.9,1.25),boy)),yer))
			renkler[tur].append(renk.srgb_to_linear())
	for tur in 2:
		var batch := MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=_agac_sekli(tur==0)
		batch.instance_count=yerler[tur].size()
		for k in yerler[tur].size():
			batch.set_instance_transform(k,yerler[tur][k])
			batch.set_instance_color(k,renkler[tur][k])
		var agaclar := MultiMeshInstance3D.new()
		agaclar.multimesh=batch
		add_child(agaclar)

## Hazır ağaç modellerini (Poly Haven) pist boyunca diker. Ağaçlar pist üzerinde bölge bölge toplanır;
## her bölge uzaklığa göre yakın, orta ya da uzak halini çizer; çok uzaktaki bölgeler hiç çizilmez.
func _hazir_agaclari_dik(turler: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=26
	var n := points.size()
	const BOLGE := 12                       # bir bölge yaklaşık 55 m pist
	var bolgeler := {}                       # [bölge, model] -> dönüşümler
	for deneme in 1400:
		var i := rng.randi()%n
		var side := -1.0 if rng.randf()<.5 else 1.0
		var yer := _point(i,side*(widths[i]+rng.randf_range(19.0,60.0)),-.35)
		var tur := 0 if rng.randf()<.82 else 1
		var modeller: Array = turler[tur]
		var model: Mesh = modeller[rng.randi()%modeller.size()]
		var boy := rng.randf_range(7.0,12.0) if tur==0 else rng.randf_range(8.0,11.0)
		var olcek := boy/maxf(model.get_aabb().size.y,.1)
		var donus := rng.randf()*TAU
		if i<66 or i>n-44:
			continue    # start düzlüğünde pit binası ve tribün var
		var bos := true
		for k in range(0,n,3):
			var fark := points[k]-yer
			if fark.x*fark.x+fark.z*fark.z<pow(widths[k]+17.0,2.0):
				bos=false
				break
		if bos:
			var anahtar := Vector2i(i/BOLGE, modeller.find(model)+tur*100)
			if not bolgeler.has(anahtar):
				bolgeler[anahtar]=[model,[]]
			bolgeler[anahtar][1].append(Transform3D(Basis(Vector3.UP,donus).scaled(Vector3.ONE*olcek),yer))
	for anahtar: Vector2i in bolgeler:
		var model: Mesh = bolgeler[anahtar][0]
		var yerler: Array = bolgeler[anahtar][1]
		# Bölge uzaklaştıkça aynı ağaçların daha sade hali çizilir; en sade hal (golge_) hem çok uzakta
		# çizilir hem de gölgeyi düşürür.
		for kademe in [[model, 0.0, 90.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
				[model.get_meta("orta"), 90.0, 260.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
				[model.get_meta("uzak"), 260.0, 600.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
				[model.get_meta("golge"), 600.0, 1200.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
				[model.get_meta("golge"), 0.0, 260.0, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]]:
			var batch := MultiMesh.new()
			batch.transform_format=MultiMesh.TRANSFORM_3D
			batch.mesh=kademe[0]
			batch.instance_count=yerler.size()
			for k in yerler.size():
				batch.set_instance_transform(k,yerler[k])
			var agaclar := MultiMeshInstance3D.new()
			agaclar.multimesh=batch
			agaclar.cast_shadow=kademe[3]
			agaclar.visibility_range_begin=kademe[1]
			agaclar.visibility_range_end=kademe[2]
			agaclar.visibility_range_begin_margin=10.0 if kademe[1]>0.0 else 0.0
			agaclar.visibility_range_end_margin=10.0
			add_child(agaclar)

func _finish_boxes() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	var box := BoxMesh.new()
	box.material=mat
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=box
	batch.instance_count=boxes.size()
	for i in boxes.size():
		batch.set_instance_transform(i,boxes[i])
		batch.set_instance_color(i,box_colors[i])
	var scenery := MultiMeshInstance3D.new()
	scenery.multimesh=batch
	add_child(scenery)

func _hiz_profili() -> void:
	var n := points.size()
	for i in n:
		station.append(lap_length)
		lap_length += points[i].distance_to(points[(i + 1) % n])
	for apex: int in corners:
		var yaricap := 300.0
		for kayma in range(-6, 7):
			yaricap = minf(yaricap, _yaricap(posmod(apex + kayma, n)))
		# Virajın kaldırdığı hız: lastik tutuşu (2 g) ve kanatların hızla artan bastırması birlikte.
		var egrilik := 1.0 / yaricap - 2.0 * 3.0 / 780.0
		apex_limits.append(clampf(sqrt(2.0 * 9.8 / maxf(egrilik, 0.0005)), 15.0, 90.0))
	# Her nokta için: virajın kaldırdığı hız, sonra geriye doğru fren mesafesi.
	for i in n:
		hiz_siniri.append(clampf(sqrt(_yaricap(i) * 13.5), 15.0, 95.0))
	for tekrar in 2:
		for geri in n:
			var i := n - 1 - geri
			var j := (i + 1) % n
			var aralik := points[i].distance_to(points[j])
			hiz_siniri[i] = minf(hiz_siniri[i], sqrt(hiz_siniri[j] * hiz_siniri[j] + 2.0 * 11.0 * aralik))

func _yaricap(i: int) -> float:
	var n := points.size()
	var a := points[i] - points[posmod(i - 4, n)]
	var b := points[(i + 4) % n] - points[i]
	a.y = 0
	b.y = 0
	return (a.length() + b.length()) * 0.5 / maxf(a.angle_to(b), 0.01)

## Yaklaşan viraj için fren uyarısı. Uyarı yoksa boş metin döner.
func fren_uyarisi(i: int, konum: Vector3, yon: Vector3, hiz: float) -> String:
	var n := points.size()
	var teget := (points[(i + 1) % n] - points[posmod(i - 1, n)]).normalized()
	if yon.dot(teget) < 0.35 or absf(yanal(i, konum)) > widths[i] + 1.5 or hiz < 6.0:
		return ""
	var simdi := station[i] + (konum - points[i]).dot(teget)
	var en_yakin_mesafe := INF
	var uyari := ""
	for j in corners.size():
		var mesafe := fposmod(station[corners[j]] - simdi, lap_length)
		var hedef := apex_limits[j]
		var fren := maxf(0, (hiz * hiz - hedef * hedef) / (2.0 * (16.0 + 0.003 * (hiz * hiz + hedef * hedef) * 0.5)))
		if fren > 0 and mesafe <= fren + hiz * 0.8 and mesafe < en_yakin_mesafe:
			en_yakin_mesafe = mesafe
			uyari = "FREN  ·  Viraj %d    %d m    Hedef %d km/sa" % [j + 1, roundi(mesafe), roundi(hedef * 3.6)]
	return uyari
