class_name Fizik
extends RefCounted
## Bir aracın sürüş fiziği. Araç pist yüzeyinde iki boyutta hareket eder
## (ileri hız, yana kayma, dönme); yükseklik pistten okunur. Bu yüzden araç zıplamaz.
## Lastikler kayma açısına göre yan kuvvet üretir, hız arttıkça kanatlar aracı yere bastırır.

const G := 9.81
const HAVA := 1.2
const LASTIK_B := 13.0
const LASTIK_C := 1.45
const TEPE_ACI := 0.115         # lastiğin en çok tuttuğu kayma açısı (rad)
const U_ALT := 5.0
const DIR_HIZ := 1.5            # direksiyonun dönebildiği en büyük hız (rad/sn)
const YARI_BOY := 2.65
const YARI_EN := 0.95

# --- aracın özellikleri
var kutle := 800.0
var atalet := 1150.0
var on_aks := 1.84             # ağırlık merkezinden ön aksa uzaklık
var arka_aks := 1.56
var am_yuk := 0.28             # ağırlık merkezi yüksekliği
var guc := 720000.0            # watt (yaklaşık 965 beygir)
var cda := 1.45                # hava direnci
var cla := 3.7                 # yere basma kuvveti
var aero_on := 0.43            # yere basma kuvvetinin öne düşen payı
var mu := 1.78                 # lastik tutuşu
var tutus := 1.0               # sürücüye/zorluğa göre tutuş çarpanı
var fren_g := 5.8
var fren_on := 0.58
var denge := 1.0               # denge yardımının gücü (oyuncuda daha yüksek: araç zor spin atar)
var vites_tepe := PackedFloat32Array([27.0, 36.5, 46.0, 55.5, 65.0, 75.0, 85.5, 97.0])  # m/sn, devir sınırında
var devir_ust := 12000.0
var devir_rolanti := 4200.0

# --- durum
var x := 0.0
var z := 0.0
var yon := 0.0                 # rotation.y; ileri yön (-sin, -cos)
var u := 0.0                   # ileri hız
var v := 0.0                   # sola kayma hızı
var r := 0.0                   # dönme hızı (sola artı)
var dir_aci := 0.0
var vites := 1
var devir := 4200.0
var vites_bekleme := 0.0
var ax := 0.0                  # son ivmeler (gövdeye göre), gösterge ve kamera için
var ay := 0.0
var teker_acisi := 0.0         # tekerleklerin toplam dönüşü (görüntü için)

# --- girdiler (her kare dışarıdan yazılır)
var gaz := 0.0
var fren := 0.0
var dir_hedef := 0.0           # istenen ön teker açısı (rad, sola artı)
var geri := false
var takviye := false           # geçiş gücü düğmesi
var tutuluyor := false         # start ışıkları sönmeden araç kıpırdamaz
var golge := 0.0               # öndeki aracın rüzgâr gölgesi 0..1 (hava direnci azalır)

# --- geçiş gücü (batarya)
var batarya := 1.0
var takviye_acik := false

# --- pistle ilişki
var pist: Pist
var pi := -1                   # en yakın pist örneği
var pb := 0.0                  # o örnekten ileri uzaklık
var pd := 0.0                  # merkezden sağa uzaklık
var bagil := 0.0               # pist yönüne göre aracın açısı
var y := 0.0
var egim_boy := 0.0            # aracın baktığı yöndeki eğim
var zemin_on := 1.0
var zemin_arka := 1.0
var zemin_direnc := 0.0
var zemin_tur := PackedInt32Array([0, 0, 0, 0])
var kerbde := false
var pist_disi := false
var carpma := 0.0              # bu karedeki duvar/araç darbesi (m/sn)
var kayma := 0.0               # lastik kayması 0..1 (ses ve duman için)

func kur(p: Pist) -> void:
	pist = p

func yerlestir(s: float, d: float, hiz := 0.0) -> void:
	var i := pist.ornek(s)
	var q := pist.nokta(s, d)
	x = q.x
	z = q.z
	yon = pist.yon_acisi(i)
	u = hiz
	v = 0.0
	r = 0.0
	dir_aci = 0.0
	dir_hedef = 0.0
	ax = 0.0
	ay = 0.0
	pi = -1
	vites = 1
	_vites_sec()
	_pist_guncelle()

func aks_arasi() -> float:
	return on_aks + arka_aks

func hiz_kmh() -> float:
	return absf(u) * 3.6

func s_konum() -> float:
	return pi * pist.adim + pb

## Bu hızda lastiklerin verebileceği en büyük yan ivme.
func yanal_kapasite(hiz: float) -> float:
	return mu * tutus * (G + 0.5 * HAVA * cla * hiz * hiz / kutle)

## Klavye için: bu hızda işe yarayan en büyük ön teker açısı.
func azami_dir(hiz: float) -> float:
	var h := maxf(absf(hiz), 6.0)
	return clampf(aks_arasi() * yanal_kapasite(h) / (h * h) + TEPE_ACI * 1.05, 0.03, 0.40)

func _lastik(aci: float) -> float:
	return sin(LASTIK_C * atan(LASTIK_B * aci))

func _guc_egrisi(dv: float) -> float:
	var k := dv / devir_ust
	if k < 0.55:
		return lerpf(0.42, 0.72, k / 0.55)
	if k < 0.86:
		return lerpf(0.72, 1.0, (k - 0.55) / 0.31)
	if k <= 1.0:
		return 1.0
	return maxf(1.0 - (k - 1.0) * 8.0, 0.0)

func _vites_sec() -> void:
	var h := absf(u)
	vites = 1
	while vites < vites_tepe.size() and h > vites_tepe[vites - 1] * 0.965:
		vites += 1
	devir = clampf(h / vites_tepe[vites - 1] * devir_ust, devir_rolanti, devir_ust * 1.02)

func adim(dt: float) -> void:
	dir_aci = move_toward(dir_aci, dir_hedef, DIR_HIZ * dt)
	carpma = 0.0
	# Geçiş gücü: basılıyken batarya boşalır, frenlerken ve gaz kesikken dolar.
	takviye_acik = takviye and batarya > 0.02 and gaz > 0.5 and not tutuluyor
	if takviye_acik:
		batarya = maxf(batarya - dt / 9.0, 0.0)
	else:
		batarya = minf(batarya + dt * (0.03 + 0.10 * fren + (0.02 if gaz < 0.1 else 0.0)), 1.0)
	const ALT := 4
	var h := dt / ALT
	for _k in ALT:
		_alt_adim(h)
	teker_acisi += u * dt
	_vites(dt)
	_pist_guncelle()
	_duvar()

func _vites(dt: float) -> void:
	vites_bekleme = maxf(vites_bekleme - dt, 0.0)
	var h := absf(u)
	if u < -0.5:
		vites = 0
		devir = clampf(h / 12.0 * devir_ust * 0.6, devir_rolanti, devir_ust)
		return
	if vites < 1:
		vites = 1
	var hedef := h / vites_tepe[vites - 1] * devir_ust
	if vites_bekleme <= 0.0:
		if hedef > devir_ust * 0.975 and vites < vites_tepe.size():
			vites += 1
			vites_bekleme = 0.05
		elif vites > 1 and h < vites_tepe[vites - 2] * 0.80:
			vites -= 1
			vites_bekleme = 0.05
		hedef = h / vites_tepe[vites - 1] * devir_ust
	# Kalkışta debriyaj: devir gazla yükselir.
	if vites == 1:
		hedef = maxf(hedef, devir_rolanti + gaz * 4500.0)
	devir = lerpf(devir, clampf(hedef, devir_rolanti, devir_ust * 1.01), minf(dt * 22.0, 1.0))

func _alt_adim(h: float) -> void:
	var boy := on_aks + arka_aks
	var kanat := 0.5 * HAVA * cla * u * u
	var aktarim := kutle * ax * am_yuk / boy
	var fz_on := maxf(kutle * G * arka_aks / boy + kanat * aero_on - aktarim, 300.0)
	var fz_arka := maxf(kutle * G * on_aks / boy + kanat * (1.0 - aero_on) + aktarim, 300.0)
	var mu_on := mu * tutus * zemin_on
	var mu_arka := mu * tutus * zemin_arka * 1.05      # arka biraz daha tutar: araç dengeli kalır

	var cd := cos(dir_aci)
	var sd := sin(dir_aci)
	var vy_on := v + on_aks * r
	var u_teker := u * cd + vy_on * sd
	var v_teker := vy_on * cd - u * sd
	var aci_on := atan2(-v_teker, maxf(absf(u_teker), U_ALT))
	var aci_arka := atan2(-(v - arka_aks * r), maxf(absf(u), U_ALT))
	var kat_on := _lastik(aci_on)
	var kat_arka := _lastik(aci_arka)
	var fy_on := mu_on * fz_on * kat_on
	var fy_arka := mu_arka * fz_arka * kat_arka

	# Boyuna kuvvetler: önce yan tutuş, kalan tutuş gaza ve frene (patinaj ve kilitlenme olmaz).
	var kalan_on := sqrt(maxf(1.0 - kat_on * kat_on, 0.06))
	var kalan_arka := sqrt(maxf(1.0 - kat_arka * kat_arka, 0.06))
	var yon_isaret := 1.0 if u >= 0.0 else -1.0
	var fx := 0.0
	var motor := 0.0
	if not tutuluyor:
		if geri:
			if u > -11.0:
				motor = -gaz * 5200.0
		elif vites_bekleme <= 0.0:
			var p := guc * _guc_egrisi(devir) * (1.16 if takviye_acik else 1.0)
			motor = gaz * p / maxf(absf(u), 7.0)
			if u > vites_tepe[vites_tepe.size() - 1] * 1.01:
				motor = 0.0
		var sinir := mu_arka * fz_arka * kalan_arka * 0.97
		motor = clampf(motor, -sinir, sinir)
	fx += motor
	var fren_istek := fren * fren_g * kutle * G
	if tutuluyor:
		fren_istek = fren_g * kutle * G
	# Ön lastik: fren ve yan kuvvet aynı tutuşu paylaşır (sert frende araç daha az döner).
	var fb_on := minf(fren_istek * fren_on, mu_on * fz_on * 0.98)
	var fren_pay := fb_on / (mu_on * fz_on)
	var toplam := sqrt(kat_on * kat_on + fren_pay * fren_pay)
	if toplam > 1.0:
		fy_on /= toplam
		fb_on /= toplam
	# Arka lastik: önce yan tutuş, kalanı frene (arka kaymasın).
	var fb_arka := minf(fren_istek * (1.0 - fren_on), maxf(mu_arka * fz_arka * kalan_arka * 0.98 - absf(motor), 0.0))
	var fb := fb_on + fb_arka
	var direnc := 0.5 * HAVA * cda * (1.0 - 0.30 * golge) * u * absf(u) + yon_isaret * (kutle * G * 0.013 + zemin_direnc * kutle)
	if gaz < 0.05 and not geri:
		direnc += yon_isaret * 900.0 * devir / devir_ust     # motor freni
	var egim_kuvvet := -kutle * G * egim_boy
	var net := fx - direnc + egim_kuvvet - fy_on * sd
	# Fren dururken aracı geriye itmesin.
	if absf(u) < 0.25 and absf(net) <= fb and (fren > 0.05 or tutuluyor):
		u = 0.0
		net = 0.0
		fb = 0.0
		v *= 0.8
		r *= 0.8
	else:
		net -= yon_isaret * fb
	var ax_anlik := net / kutle
	var ay_anlik := (fy_on * cd + fy_arka) / kutle
	var onceki_u := u
	u += (ax_anlik + v * r) * h
	if fb > 0.0 and onceki_u * u < 0.0:
		u = 0.0           # fren hız işaretini çevirmesin
	v += (ay_anlik - u * r) * h
	r += (on_aks * fy_on * cd - arka_aks * fy_arka) / atalet * h
	r -= r * 0.25 * h
	# Denge yardımı: arka fazla kaymaya başlarsa araç kendini toplar.
	var fazla := absf(aci_arka) - TEPE_ACI * 1.15
	if fazla > 0.0 and absf(u) > 8.0:
		r -= signf(aci_arka) * minf(fazla * 9.0, 2.2) * denge * h
	ax = lerpf(ax, ax_anlik, 0.2)
	ay = lerpf(ay, ay_anlik, 0.2)
	kayma = lerpf(kayma, clampf((maxf(absf(aci_on), absf(aci_arka)) - TEPE_ACI * 0.8) / 0.12, 0.0, 1.0) * clampf(absf(u) / 15.0, 0.0, 1.0), 0.1)
	yon += r * h
	var sn := sin(yon)
	var cs := cos(yon)
	# ileri (-sin, -cos), sol (-cos, sin)
	x += (-sn * u - cs * v) * h
	z += (-cs * u + sn * v) * h

func _pist_guncelle() -> void:
	var k := pist.konum(x, z, pi)
	pi = int(k.x)
	pb = k.y
	pd = k.z
	bagil = wrapf(yon - pist.yon_acisi(pi), -PI, PI)
	y = pist.yukseklik(pi, pb)
	egim_boy = pist.egim[pi] * cos(bagil)
	# Dört tekerin bastığı zemin.
	var sg := pist.sag[pi]
	var sn := sin(yon)
	var cs := cos(yon)
	var ileri_yan := -sn * sg.x - cs * sg.y       # ileri yönün pistin sağına izdüşümü
	var sol_yan := -cs * sg.x + sn * sg.y
	var mu_top := [0.0, 0.0]
	var direnc := 0.0
	kerbde = false
	var dis := 0
	for t in 4:
		var boyuna := on_aks if t < 2 else -arka_aks
		var yana := 0.8 if t % 2 == 0 else -0.8        # sol tekerler artı
		var d := pd + boyuna * ileri_yan + yana * sol_yan
		var tur := pist.zemin(pi, d)
		zemin_tur[t] = tur
		var m := 1.0
		match tur:
			Pist.KERB:
				m = 0.93
				kerbde = true
			Pist.CIM:
				m = 0.50
				direnc += 0.55
				dis += 1
			Pist.CAKIL:
				m = 0.46
				direnc += minf(0.5 + absf(u) * 0.11, 3.4)
				dis += 1
		mu_top[t / 2] += m * 0.5
	zemin_on = mu_top[0]
	zemin_arka = mu_top[1]
	zemin_direnc = direnc
	pist_disi = dis >= 3

func _duvar() -> void:
	var uzanti := YARI_EN * absf(cos(bagil)) + YARI_BOY * absf(sin(bagil))
	var sg := pist.sag[pi]
	var tasma_sag := pd + uzanti - pist.duvar_sag[pi]
	var tasma_sol := -pd + uzanti - pist.duvar_sol[pi]
	var tasma := 0.0
	var icyon := Vector2.ZERO          # duvardan piste doğru
	if tasma_sag > 0.0:
		tasma = tasma_sag
		icyon = -sg
	elif tasma_sol > 0.0:
		tasma = tasma_sol
		icyon = sg
	else:
		return
	x += icyon.x * tasma
	z += icyon.y * tasma
	var sn := sin(yon)
	var cs := cos(yon)
	var vx := -sn * u - cs * v
	var vz := -cs * u + sn * v
	var vn := vx * icyon.x + vz * icyon.y
	if vn < 0.0:
		var teget := Vector2(-icyon.y, icyon.x)
		var vt := vx * teget.x + vz * teget.y
		var surtunme := clampf(-vn * 0.05, 0.02, 0.35)
		vt *= 1.0 - surtunme
		var yeni_n := -vn * 0.12
		vx = teget.x * vt + icyon.x * yeni_n
		vz = teget.y * vt + icyon.y * yeni_n
		u = -sn * vx - cs * vz
		v = -cs * vx + sn * vz
		carpma = maxf(carpma, -vn)
		# Araç duvar boyunca hizalanır.
		var hedef := 0.0 if absf(bagil) < PI * 0.5 else PI * signf(bagil)
		r = r * 0.4 + clampf(wrapf(hedef - bagil, -PI, PI) * 2.0, -2.0, 2.0) * clampf(-vn / 6.0, 0.15, 1.0)
	pd -= tasma * (1.0 if tasma_sag > 0.0 else -1.0)

## Başka bir araçla çarpışma: iki araç üçer daire olarak düşünülür.
static func carpis(a: Fizik, b: Fizik) -> float:
	var dx := b.x - a.x
	var dz := b.z - a.z
	if dx * dx + dz * dz > 49.0:
		return 0.0
	const KAYDIR := [1.75, 0.0, -1.6]
	const YARICAP := 0.93
	var darbe := 0.0
	for ka: float in KAYDIR:
		var axp := a.x - sin(a.yon) * ka
		var azp := a.z - cos(a.yon) * ka
		for kb: float in KAYDIR:
			var bxp := b.x - sin(b.yon) * kb
			var bzp := b.z - cos(b.yon) * kb
			var nx := bxp - axp
			var nz := bzp - azp
			var u2 := nx * nx + nz * nz
			if u2 >= 4.0 * YARICAP * YARICAP or u2 < 1e-6:
				continue
			var uz := sqrt(u2)
			nx /= uz
			nz /= uz
			var gir := (2.0 * YARICAP - uz) * 0.5
			a.x -= nx * gir
			a.z -= nz * gir
			b.x += nx * gir
			b.z += nz * gir
			var av := a.dunya_hizi()
			var bv := b.dunya_hizi()
			var vn := (bv.x - av.x) * nx + (bv.y - av.y) * nz
			if vn < 0.0:
				var j := -(1.0 + 0.15) * vn * 0.5
				a.dunya_hizi_yaz(av - Vector2(nx, nz) * j)
				b.dunya_hizi_yaz(bv + Vector2(nx, nz) * j)
				# Darbe merkezden uzaksa araçları biraz döndürür.
				var tork_a := (-sin(a.yon) * ka) * (-nz * j) - (-cos(a.yon) * ka) * (-nx * j)
				var tork_b := (-sin(b.yon) * kb) * (nz * j) - (-cos(b.yon) * kb) * (nx * j)
				a.r -= clampf(tork_a * a.kutle / a.atalet * 0.25, -0.6, 0.6)
				b.r -= clampf(tork_b * b.kutle / b.atalet * 0.25, -0.6, 0.6)
				darbe = maxf(darbe, -vn)
	if darbe > 0.0:
		a.carpma = maxf(a.carpma, darbe)
		b.carpma = maxf(b.carpma, darbe)
	return darbe

func dunya_hizi() -> Vector2:
	var sn := sin(yon)
	var cs := cos(yon)
	return Vector2(-sn * u - cs * v, -cs * u + sn * v)

func dunya_hizi_yaz(h: Vector2) -> void:
	var sn := sin(yon)
	var cs := cos(yon)
	u = -sn * h.x - cs * h.y
	v = -cs * h.x + sn * h.y
