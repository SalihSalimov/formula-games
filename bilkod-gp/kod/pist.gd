class_name Pist
extends Resource
## Pistin sayısal hali: merkez çizgisi eşit aralıklı örneklerle tutulur.
## Araçların pistteki yerini (kaçıncı metre, merkezden ne kadar yanda) bu sınıf söyler.
## Dosya araclar/pist_pisir.gd ile ham veriden bir kez üretilir (veri/istanbul.res).

enum { ASFALT, KERB, CIM, CAKIL }

@export var ad := ""
@export var n := 0
@export var uzunluk := 0.0
@export var adim := 2.0
@export var p := PackedVector3Array()        ## merkez çizgisi
@export var tg := PackedVector2Array()       ## gidiş yönü (x, z)
@export var sag := PackedVector2Array()      ## gidiş yönünün sağı (x, z)
@export var gen := PackedFloat32Array()      ## yarı genişlik
@export var egri := PackedFloat32Array()     ## eğrilik (1/m), sola dönüş artı
@export var egim := PackedFloat32Array()     ## dy/ds
@export var kerb := PackedFloat32Array()     ## kerb genişliği (0 = yok)
@export var duvar_sol := PackedFloat32Array() ## merkezden sol duvara uzaklık
@export var duvar_sag := PackedFloat32Array()
@export var cakil_sol := PackedByteArray()   ## kaçış alanı çakıl mı
@export var cakil_sag := PackedByteArray()
@export var cizgi := PackedFloat32Array()    ## yarış çizgisi: merkezden sağa uzaklık
@export var cizgi_egri := PackedFloat32Array()
@export var cizgi_adim := PackedFloat32Array() ## yarış çizgisi üstünde iki örnek arası yol
@export var virajlar := PackedInt32Array()   ## viraj tepe noktalarının örnek numarası
@export var pit_bas := 0                     ## pit duvarı başlangıç örneği
@export var pit_son := 0

const CAKIL_BAS := 4.0    # pist kenarından çakıla kadar çim/asfalt şerit
const CAKIL_SON := 1.2    # duvardan önce bırakılan şerit

func sar(i: int) -> int:
	return posmod(i, n)

## (x, z) noktasına en yakın örnek. ipucu < 0 ise bütün pist taranır.
func yakin(x: float, z: float, ipucu: int) -> int:
	var i := ipucu
	if i < 0:
		var en := INF
		for k in range(0, n, 4):
			var dx := p[k].x - x
			var dz := p[k].z - z
			var u := dx * dx + dz * dz
			if u < en:
				en = u
				i = k
	for _k in 200:
		var q := p[i]
		var t := tg[i]
		var boyuna := (x - q.x) * t.x + (z - q.z) * t.y
		if boyuna > adim * 0.5:
			i = i + 1 if i + 1 < n else 0
		elif boyuna < -adim * 0.5:
			i = i - 1 if i > 0 else n - 1
		else:
			break
	return i

## Dönen değer: (örnek numarası, örnekten ileri uzaklık, merkezden sağa uzaklık)
func konum(x: float, z: float, ipucu: int) -> Vector3:
	var i := yakin(x, z, ipucu)
	var q := p[i]
	var t := tg[i]
	var s := sag[i]
	var dx := x - q.x
	var dz := z - q.z
	return Vector3(i, dx * t.x + dz * t.y, dx * s.x + dz * s.y)

func yukseklik(i: int, boyuna: float) -> float:
	return p[i].y + egim[i] * boyuna

## Pist boyunca s metre, merkezden d metre sağdaki nokta.
func nokta(s: float, d: float, yukari := 0.0) -> Vector3:
	var f := fposmod(s, uzunluk) / adim
	var i := int(f) % n
	var j := (i + 1) % n
	var k := f - floorf(f)
	var q := p[i].lerp(p[j], k)
	var sg := sag[i].lerp(sag[j], k)
	return Vector3(q.x + sg.x * d, q.y + yukari, q.z + sg.y * d)

func ornek(s: float) -> int:
	return int(fposmod(s, uzunluk) / adim) % n

func yon_acisi(i: int) -> float:
	# Godot'da rotation.y = açı iken ileri yön (-sin, -cos) olur.
	return atan2(-tg[i].x, -tg[i].y)

## Merkezden d kadar yandaki zeminin türü.
func zemin(i: int, d: float) -> int:
	var a := absf(d)
	var g := gen[i]
	if a <= g:
		return ASFALT
	if a <= g + kerb[i]:
		return KERB
	var c := cakil_sag[i] if d > 0.0 else cakil_sol[i]
	if c:
		var dv := duvar_sag[i] if d > 0.0 else duvar_sol[i]
		if a > g + CAKIL_BAS and a < dv - CAKIL_SON:
			return CAKIL
	return CIM

## İki pist konumu arasındaki işaretli yol farkı (b - a), yarım turdan kısa olan yönde.
func fark(s_a: float, s_b: float) -> float:
	var f := fposmod(s_b - s_a, uzunluk)
	if f > uzunluk * 0.5:
		f -= uzunluk
	return f

func cizgi_noktasi(i: int, ek := 0.0) -> Vector2:
	var q := p[i]
	var s := sag[i]
	var d := cizgi[i] + ek
	return Vector2(q.x + s.x * d, q.z + s.y * d)
