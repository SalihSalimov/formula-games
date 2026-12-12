class_name Girdi
extends RefCounted
## Oyuncunun tuşlarını araca çevirir. Klavye aç-kapa çalıştığı için direksiyon
## yumuşatılır: hız arttıkça daha ağır döner, bırakınca çabuk toplar.

var dir := 0.0      # -1..1 yumuşatılmış direksiyon (sola artı)

func sifirla() -> void:
	dir = 0.0

## istek: sol(+1) / sağ(-1). yaris_var: ışıklar söndü mü.
func uygula(f: Fizik, gaz: float, fren: float, istek: float, takviye: bool, dt: float, yaris_var: bool) -> void:
	var hiz := absf(f.u)
	var oran := lerpf(3.6, 2.0, clampf(hiz / 85.0, 0.0, 1.0))
	if istek == 0.0 or (dir != 0.0 and signf(istek) != signf(dir)):
		oran = 5.0
	dir = move_toward(dir, istek, oran * dt)
	f.dir_hedef = dir * f.azami_dir(f.u)
	# Araç durduktan sonra fren tuşu geri vites olur.
	if fren > 0.1 and gaz < 0.1 and f.u < 0.6 and yaris_var:
		f.geri = true
		f.gaz = fren
		f.fren = 0.0
	else:
		f.geri = false
		f.gaz = gaz
		f.fren = fren
	f.takviye = takviye
