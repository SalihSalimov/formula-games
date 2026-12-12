extends Node
## Garaj: pilotları ve araçlarını tanır, seçilen aracı ızgaraya koyar.
## 1-8 tuşları oyun içinde araç değiştirir.

const ARAC := preload("arac.tscn")
const PILOTLAR := [
	{"kod": "Hamilton44", "ad": "Hamilton #44", "takim": "Ferrari", "model": "SF26_Hamilton44"},
	{"kod": "Leclerc16", "ad": "Leclerc #16", "takim": "Ferrari", "model": "SF26_Game"},
	{"kod": "Piastri81", "ad": "Piastri #81", "takim": "McLaren", "model": "MCL40_Piastri81"},
	{"kod": "Hamilton2008", "ad": "Hamilton #22 · 2008", "takim": "McLaren 2008", "model": "MP423_Hamilton22"},
	{"kod": "Norris1", "ad": "Norris #1", "takim": "McLaren", "model": "MCL40_Norris1"},
	{"kod": "Russell63", "ad": "Russell #63", "takim": "Mercedes", "model": "W17_Russell63"},
	{"kod": "Antonelli12", "ad": "Antonelli #12", "takim": "Mercedes", "model": "W17_Antonelli12"},
	{"kod": "Verstappen3", "ad": "Verstappen #3", "takim": "Red Bull", "model": "RB22_Verstappen3"},
]

var oyun: Node3D
var secili := 0

func _ready() -> void:
	var istenen: String = oyun.ayar.get_value("oyun", "pilot", "Hamilton44")
	for i in PILOTLAR.size():
		if PILOTLAR[i]["kod"] == istenen:
			secili = i
	var a := olustur(secili)
	oyun.arac_ekle(a, true)
	oyun.bastan()

## Bir pilotun aracını kurar. detay: "" en ayrıntılı, "_LOD1" orta, "_LOD2" hafif.
func olustur(pilot: int, detay := "") -> VehicleBody3D:
	var a: VehicleBody3D = ARAC.instantiate()
	var bilgi: Dictionary = PILOTLAR[pilot]
	a.model_path = "res://modeller/%s%s.glb" % [bilgi["model"], detay]
	a.set_meta("pilot", pilot)
	a.set_meta("ad", bilgi["ad"])
	if bilgi["kod"] == "Hamilton2008":
		_eski_arac(a)
	return a

func ad(a: VehicleBody3D) -> String:
	return a.get_meta("ad", "")

# 2008 aracı daha kısa, daha hafif ve tekerlekleri daha küçük.
func _eski_arac(a: VehicleBody3D) -> void:
	a.mass = 605.0
	a.drive_force = 3300.0
	a.braking_force = 50.0
	a.motor_gucu = 540000.0    # 2008 V8 motoru, yaklaşık 750 beygir
	var govde := ConvexPolygonShape3D.new()
	govde.points = PackedVector3Array([Vector3(-0.16,0.18,2.42), Vector3(0.16,0.18,2.42), Vector3(0.16,0.36,2.42), Vector3(-0.16,0.36,2.42), Vector3(-0.65,0.09,0.4), Vector3(0.65,0.09,0.4), Vector3(-0.62,0.5,0.3), Vector3(0.62,0.5,0.3), Vector3(-0.20,0.90,-0.25), Vector3(0.20,0.90,-0.25), Vector3(-0.52,0.12,-1.74), Vector3(0.52,0.12,-1.74), Vector3(-0.25,0.45,-1.95), Vector3(0.25,0.45,-1.95)])
	(a.get_node("CollisionShape3D") as CollisionShape3D).shape = govde
	var yerler := {"FL": Vector3(0.765, 0.41, 1.57), "FR": Vector3(-0.765, 0.41, 1.57), "RL": Vector3(0.735, 0.41, -1.57), "RR": Vector3(-0.735, 0.41, -1.57)}
	for ad_: String in yerler:
		var teker := a.get_node(ad_) as VehicleWheel3D
		teker.position = yerler[ad_]
		teker.wheel_radius = 0.33

func sec(pilot: int) -> void:
	if pilot == secili or oyun.var_mi("yaris") and oyun.parcalar["yaris"].suruyor():
		return
	var yeni := olustur(pilot)
	var eski: VehicleBody3D = oyun.arac
	var yer: int = oyun.araclar.find(eski)
	oyun.add_child(yeni)
	if not yeni.graphics_ready:
		yeni.queue_free()
		return
	oyun.araclar[yer] = yeni
	oyun.takipler.erase(eski)
	oyun.remove_child(eski)
	eski.queue_free()
	oyun.arac = yeni
	secili = pilot
	oyun.bastan()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var tus: int = event.physical_keycode
		if tus >= KEY_1 and tus <= KEY_8:
			sec(tus - KEY_1)
