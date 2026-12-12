class_name Pilotlar
extends RefCounted
## Pilotlar ve araçları. Modeller modeller/ klasöründedir (üç ayrıntı düzeyi).

const LISTE := [
	{"kod": "VER", "ad": "Max Verstappen", "no": 3, "takim": "Red Bull", "arac": "RB22", "model": "RB22_Verstappen3", "renk": Color("#2b4cff"), "beceri": 0.012},
	{"kod": "NOR", "ad": "Lando Norris", "no": 1, "takim": "McLaren", "arac": "MCL40", "model": "MCL40_Norris1", "renk": Color("#ff8a1e"), "beceri": 0.008},
	{"kod": "LEC", "ad": "Charles Leclerc", "no": 16, "takim": "Ferrari", "arac": "SF-26", "model": "SF26_Game", "renk": Color("#e8122d"), "beceri": 0.006},
	{"kod": "PIA", "ad": "Oscar Piastri", "no": 81, "takim": "McLaren", "arac": "MCL40", "model": "MCL40_Piastri81", "renk": Color("#ff8a1e"), "beceri": 0.005},
	{"kod": "HAM", "ad": "Lewis Hamilton", "no": 44, "takim": "Ferrari", "arac": "SF-26", "model": "SF26_Hamilton44", "renk": Color("#e8122d"), "beceri": 0.004},
	{"kod": "RUS", "ad": "George Russell", "no": 63, "takim": "Mercedes", "arac": "W17", "model": "W17_Russell63", "renk": Color("#2ee6c8"), "beceri": 0.002},
	{"kod": "ANT", "ad": "Kimi Antonelli", "no": 12, "takim": "Mercedes", "arac": "W17", "model": "W17_Antonelli12", "renk": Color("#2ee6c8"), "beceri": -0.004},
	{"kod": "H08", "ad": "Lewis Hamilton · 2008", "no": 22, "takim": "McLaren 2008", "arac": "MP4-23", "model": "MP423_Hamilton22", "renk": Color("#c9ced6"), "beceri": -0.008, "klasik": true},
]

## Araca özel fizik ayarı. 2008 aracı daha hafif, daha kısa ve daha az güçlüdür.
static func arac_ayari(f: Fizik, pilot: Dictionary) -> void:
	if pilot.get("klasik", false):
		f.kutle = 640.0
		f.atalet = 900.0
		f.on_aks = 1.70
		f.arka_aks = 1.44
		f.guc = 575000.0
		f.cla = 3.3
		f.cda = 1.28
		f.devir_ust = 18000.0
		f.devir_rolanti = 6000.0
		f.vites_tepe = PackedFloat32Array([30.0, 42.0, 53.0, 64.0, 75.0, 86.0, 96.0])

static func bul(kod: String) -> int:
	for i in LISTE.size():
		if LISTE[i]["kod"] == kod:
			return i
	return 0
