extends Node
## Rakipler: üç yapay zekâ sürücüsü.
## Her biri yarış çizgisini izler (viraja dıştan girer, içten döner, dıştan çıkar),
## virajın kaldıracağı hıza göre önceden fren yapar, öndeki yavaş aracı boş taraftan geçer
## ve yanındaki araca yer bırakır.

const CIZGI := preload("cizgi.json")      # her pist noktası için yarış çizgisinin orta çizgiden kayması (m)
const TERCIH := [7, 4, 5, 0, 2, 6, 1]     # Verstappen, Norris, Russell, Hamilton, Piastri, Antonelli, Leclerc
const BECERI := [0.97, 0.94, 0.91]        # 1.0 = aracın kaldırdığı en yüksek viraj hızı
const TUTUS_PAYI := 0.70                  # sürücü lastik tutuşunun ne kadarını kullanır
const FREN_IVMESI := 14.0                 # fren mesafesini hesaplarken düşük hızdaki yavaşlama (m/sn²)
const FREN_HIZLA := 0.0028                # hız arttıkça kanatlar frene güç katar: yavaşlama += FREN_HIZLA × hız²
const KANAT_PAYI := 3.0 / 780.0           # kanatların hızla artan bastırması, kilogram başına (aracın KANAT / kütle)
const EN_HIZ := 95.0
const TAKIP_FRENI := 10.0                 # öndeki aracın arkasında kalırken güvendiği yavaşlama (m/sn²)
const KENAR_PAYI := 1.4                   # pist kenarına en çok bu kadar yaklaşır (m)
const BOY_PAYI := 6.5                     # iki araç bu kadar yakınsa (m) yan yana sayılır
const YAN_ARALIK := 3.0                   # yan yana giderken iki araç arasındaki açıklık (m)

## Bir sürücünün o anki kararı.
class Surucu:
	var kayma := 0.0       # yarış çizgisinden şu anki sapma (m, sağ artı)
	var taraf := 0         # geçiş yaptığı taraf: -1 sol, 1 sağ, 0 geçmiyor
	var yeni := true

var oyun: Node3D
var rakipler: Array[VehicleBody3D] = []
var kayma := PackedFloat32Array()         # yarış çizgisi
var hiz := PackedFloat32Array()           # yarış çizgisinde her nokta için en yüksek hız (m/sn)
var ozel_tempo := {}                      # araç -> tempo; denemelerde bir aracı yavaşlatmak için
var _suruculer := {}
var _takili := PackedFloat32Array()
var _tepki := PackedFloat32Array()        # start ışıkları sönünce tepki süresi

func _ready() -> void:
	if oyun.pist == null or not oyun.var_mi("garaj"):
		return
	_cizgiyi_hazirla()
	var garaj: Node = oyun.parcalar["garaj"]
	var takimlar := [garaj.PILOTLAR[garaj.secili]["takim"]]
	for pilot: int in TERCIH:
		var takim: String = garaj.PILOTLAR[pilot]["takim"]
		if takim in takimlar or rakipler.size() >= BECERI.size():
			continue
		takimlar.append(takim)
		var a: VehicleBody3D = garaj.olustur(pilot, "_LOD1")
		oyun.arac_ekle(a)
		rakipler.append(a)
		_takili.append(0.0)
		_tepki.append(0.0)
	oyun.yeniden_basladi.connect(_sifirla)
	oyun.bastan()

func _sifirla() -> void:
	_suruculer.clear()
	for k in _tepki.size():
		_tepki[k] = 0.12 + 0.11 * k + randf() * 0.12

## Yarış çizgisi boyunca hız haritası: önce her noktada virajın kaldırdığı hız,
## sonra geriye doğru yürüyüp "buraya bu hızla girebilmek için nerede frene basmalıyım" hesabı.
func _cizgiyi_hazirla() -> void:
	var p: Node3D = oyun.pist
	var n: int = p.points.size()
	var veri: Array = CIZGI.data
	for i in n:
		kayma.append(veri[i] if veri.size() == n else 0.0)
	var mu := TUTUS_PAYI * 2.85
	var basma := KANAT_PAYI               # hız arttıkça aracı yere bastıran kuvvetin payı
	for i in n:
		var a := nokta(i) - nokta(posmod(i - 3, n))
		var b := nokta((i + 3) % n) - nokta(i)
		a.y = 0.0
		b.y = 0.0
		var egrilik := absf(a.angle_to(b)) / ((a.length() + b.length()) * 0.5)
		hiz.append(EN_HIZ if egrilik <= mu * basma + 0.0002 else minf(EN_HIZ, sqrt(mu * 9.8 / (egrilik - mu * basma))))
	for tekrar in 2:
		for geri in n:
			var i := n - 1 - geri
			var j := (i + 1) % n
			hiz[i] = minf(hiz[i], sqrt(hiz[j] * hiz[j] + 2.0 * (FREN_IVMESI + FREN_HIZLA * hiz[j] * hiz[j]) * nokta(i).distance_to(nokta(j))))

## Yarış çizgisinin i. noktası; ek: çizgiden sapma (m).
func nokta(i: int, ek := 0.0) -> Vector3:
	var p: Node3D = oyun.pist
	var sinir: float = p.widths[i] - KENAR_PAYI
	return p.points[i] + p.right[i] * clampf(kayma[i] + ek, -sinir, sinir)

func _physics_process(delta: float) -> void:
	var p: Node3D = oyun.pist
	if p == null:
		return
	var oyuncu: RefCounted = oyun.takip(oyun.arac) if oyun.arac else null
	for k in rakipler.size():
		var a := rakipler[k]
		var t: RefCounted = oyun.takip(a)
		if oyun.kilit or t == null:
			a.set_controls(0.0, 1.0, 0.0)
			continue
		if _tepki[k] > 0.0:
			_tepki[k] -= delta
			a.set_controls(0.0, 0.0, 0.0)
			continue
		# Oyuncunun çok önüne geçen rakip yarışı koparmamak için temposunu biraz düşürür.
		var carpan: float = BECERI[k]
		if oyuncu:
			carpan *= 1.0 - 0.10 * clampf((t.mesafe - oyuncu.mesafe - 60.0) / 240.0, 0.0, 1.0)
		sur(a, t, 0.0, ozel_tempo.get(a, minf(carpan, 0.97)))
		# Takılıp kalan ya da pistten çok uzaklaşan rakip yarış çizgisine geri konur.
		var disarida: bool = absf(p.yanal(t.idx, a.global_position)) > p.widths[t.idx] + 9.0
		_takili[k] = _takili[k] + delta if a.linear_velocity.length() < 2.0 or disarida else 0.0
		if _takili[k] > 3.0:
			_takili[k] = 0.0
			_suruculer.erase(a)
			a.reset_at(p._pose(t.idx, kayma[t.idx], 0.15))

## Bir aracı sürer. serit: yarış çizgisinden istenen sabit sapma (m), carpan: tempo (en çok 1.0).
func sur(a: VehicleBody3D, t: RefCounted, serit: float, carpan: float) -> void:
	var p: Node3D = oyun.pist
	var n: int = p.points.size()
	var s: Surucu = _suruculer.get(a)
	if s == null:
		s = Surucu.new()
		_suruculer[a] = s
	var surat := a.linear_velocity.length()
	var gen: float = p.widths[t.idx] - KENAR_PAYI
	var yanal: float = p.yanal(t.idx, a.global_position)
	if s.yeni:
		s.yeni = false
		s.kayma = yanal - kayma[t.idx]
	# Hedef hız: biraz ilerideki noktanın kaldırdığı hız.
	var hedef_hiz: float = hiz[(t.idx + 1 + int(surat * 0.15 / 4.63)) % n] * carpan
	var serbest_hiz := hedef_hiz                               # önü boşken gideceği hız
	var istenen := clampf(kayma[t.idx] + serit, -gen, gen)     # pistte olmak istediği yanal konum
	var geciyor := false
	var teget: Vector3 = (p.points[(t.idx + 1) % n] - p.points[t.idx]).normalized()
	var yan_hiz: float = a.linear_velocity.dot(p.right[t.idx])
	for diger: VehicleBody3D in oyun.araclar:
		if diger == a:
			continue
		var td: RefCounted = oyun.takip(diger)
		if td == null:
			continue
		var ara: float = fposmod(td.mesafe - t.mesafe + p.lap_length * 0.5, p.lap_length) - p.lap_length * 0.5
		if absf(ara) < 40.0:
			# Yakındaki araçla aradaki boşluğu konumlardan ölç (pist noktaları 4,6 m aralıklı, bu daha hassas).
			ara = (diger.global_position - a.global_position).dot(teget)
		var yan_d: float = p.yanal(td.idx, diger.global_position)
		var surat_d := diger.linear_velocity.length()
		# İki aracın yolu kesişiyor mu: şimdi aynı hizadalar mı ya da 0,7 sn sonra aynı hizaya mı geliyorlar
		# (öndeki viraja kırarken içerideki araca doğru gelir).
		var acik := yan_d - yanal
		var acik_sonra: float = acik + (diger.linear_velocity.dot(p.right[td.idx]) - yan_hiz) * 0.7
		var kesisiyor := absf(acik) < 2.6 or absf(acik_sonra) < 2.6 or acik * acik_sonra < 0.0
		if ara > BOY_PAYI and ara < 14.0 + surat * 1.2:
			# Öndeki araç yavaş ve yolumun üstünde: boş olan taraftan geç.
			if surat_d < serbest_hiz - 1.0 and absf(yan_d - istenen) < YAN_ARALIK:
				var gen_d: float = p.widths[td.idx] - KENAR_PAYI
				var sol := yan_d - YAN_ARALIK - 0.4
				var sag := yan_d + YAN_ARALIK + 0.4
				var sol_bos := sol > -gen_d
				var sag_bos := sag < gen_d
				if s.taraf == 0 or (s.taraf < 0 and not sol_bos) or (s.taraf > 0 and not sag_bos):
					if sol_bos and sag_bos:
						s.taraf = -1 if absf(sol - kayma[td.idx]) < absf(sag - kayma[td.idx]) else 1
					else:
						s.taraf = -1 if sol_bos else (1 if sag_bos else 0)
				if s.taraf != 0:
					istenen = sol if s.taraf < 0 else sag
					geciyor = true
			# Henüz yanına çıkamadıysa arkasında kalır: aradaki boşlukta onun hızına inebileceği hızı aşmaz.
			# (Öndeki yavaş olmasa da geçerli: önüne kıran araca arkadan çarpmaz.)
			if kesisiyor:
				hedef_hiz = minf(hedef_hiz, sqrt(surat_d * surat_d + 2.0 * TAKIP_FRENI * maxf(ara - 8.5, 0.0)))
		elif absf(ara) <= BOY_PAYI:
			# Yan yana: araya bir araç genişliği bırak.
			if absf(istenen - yan_d) < YAN_ARALIK:
				istenen = yan_d + (YAN_ARALIK if yanal >= yan_d else -YAN_ARALIK)
				geciyor = true
			if ara > 0.0 and kesisiyor:
				hedef_hiz = minf(hedef_hiz, surat_d - 3.0)
	if not geciyor:
		s.taraf = 0
	istenen = clampf(istenen, -gen, gen)
	s.kayma = move_toward(s.kayma, istenen - kayma[t.idx], get_physics_process_delta_time() * 3.2)
	# Direksiyon: ilerideki hedef noktadan geçen yayın gerektirdiği teker açısı.
	var bak := 6.5 + surat * 0.30
	var j: int = (t.idx + int(bak / 4.63) + 1) % n
	var yerel: Vector3 = a.global_transform.affine_inverse() * nokta(j, s.kayma)
	var uzaklik := maxf(Vector2(yerel.x, yerel.z).length(), 1.0)
	var teker_acisi := atan(2.0 * a.DINGIL_ARASI * sin(atan2(yerel.x, yerel.z)) / uzaklik)
	var direksiyon := clampf(teker_acisi / maxf(a.direksiyon_siniri(surat), 0.01), -1.0, 1.0)
	# Gaz ve fren: hedef hıza yaklaş; sert dönerken fren yumuşar.
	var fark := hedef_hiz - surat
	var gaz := clampf(fark * 0.7 + 0.2, 0.0, 1.0)
	var fren := clampf(-fark * 0.3 - 0.15, 0.0, 1.0) * (1.0 - 0.5 * absf(direksiyon))
	if hedef_hiz < serbest_hiz:
		# Önündeki araç yüzünden yavaşlıyorsa frene daha kararlı basar.
		fren = maxf(fren, clampf(-fark * 0.6, 0.0, 1.0) * (1.0 - 0.3 * absf(direksiyon)))
	a.set_controls(gaz if fren <= 0.0 else 0.0, fren, direksiyon)
