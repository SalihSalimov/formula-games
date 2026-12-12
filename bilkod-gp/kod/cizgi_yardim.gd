class_name CizgiYardim
extends MeshInstance3D
## Yarış çizgisi yardımı: oyuncunun önündeki ideal çizgiyi pistin üstüne çizer.
## Yeşil: bu hızla girilebilir. Sarı: sınırda. Kırmızı: oraya varmadan yavaşlamak gerek.

var pist: Pist
var _im := ImmediateMesh.new()

func kur(p: Pist) -> void:
	pist = p
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m

func temizle() -> void:
	_im.clear_surfaces()

func guncelle(f: Fizik, profil: PackedFloat32Array) -> void:
	_im.clear_surfaces()
	if f.pi < 0 or profil.is_empty():
		return
	var n := pist.n
	const UZUN := 120          # örnek (yaklaşık 240 m)
	var bas := (f.pi + 5) - ((f.pi + 5) % 3)      # kesikler pistte sabit dursun
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, UZUN, 3):
		var i := posmod(bas + k, n)
		var j := (i + 2) % n
		var fazla := f.u - profil[i]
		var renk := Color(0.15, 0.95, 0.35)
		if fazla > 7.0:
			renk = Color(1.0, 0.16, 0.12)
		elif fazla > 1.0:
			renk = Color(0.15, 0.95, 0.35).lerp(Color(1.0, 0.85, 0.1), clampf((fazla - 1.0) / 2.5, 0.0, 1.0)).lerp(Color(1.0, 0.16, 0.12), clampf((fazla - 4.0) / 3.0, 0.0, 1.0))
		var uzaklik := float(k) / UZUN
		renk.a = 0.66 * clampf(uzaklik * 14.0, 0.0, 1.0) * clampf((1.0 - uzaklik) * 3.0, 0.0, 1.0)
		var a := _nok(i, pist.cizgi[i] - 0.36)
		var b := _nok(j, pist.cizgi[j] - 0.36)
		var c := _nok(i, pist.cizgi[i] + 0.36)
		var d := _nok(j, pist.cizgi[j] + 0.36)
		_im.surface_set_color(renk)
		for v: Vector3 in [a, b, c, c, b, d]:
			_im.surface_add_vertex(v)
	_im.surface_end()

func _nok(i: int, d: float) -> Vector3:
	var q := pist.p[i]
	var s := pist.sag[i]
	return Vector3(q.x + s.x * d, q.y + 0.035, q.z + s.y * d)
