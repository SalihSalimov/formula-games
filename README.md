# İstanbul Park’ta iki Formula oyunu

Godot ve GDScript ile aynı pistte iki farklı sürüş deneyimi. **BilKod GP** sekiz araçlı bir yarış sunuyor. **F1 Dersi** ise dört araçlı bir yarışın nasıl kurulduğunu küçük, bağımsız dosyalarda gösteriyor.

| [BilKod GP](bilkod-gp/) | [F1 Dersi](f1-dersi/) |
| --- | --- |
| ![İstanbul Park başlangıç düzlüğünde sekiz araç](docs/bilkod-gp.jpg) | ![Dört araçlı yarışın başlangıç ışıkları](docs/f1-dersi.jpg) |
| Menüden pilotu, tur sayısını ve zorluğu seç. Fren noktalarını öğrenmek için yarış çizgisini aç. | Işıklar sönünce üç rakibe karşı yarış. Kamera açısını değiştirip aynı virajı kokpitten dene. |

## İlk sürüş

1. [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) ile çalıştırabilirsin. İki oyun da standart Godot sürümüyle test edildi.
2. [ZIP dosyasını indir](https://github.com/SalihSalimov/formula-games/archive/refs/heads/main.zip) ve çıkar.
3. Godot proje yöneticisinde **İçe Aktar** ile seçtiğin klasörün içindeki `project.godot` dosyasını aç. BilKod GP ilk açılışta araçları ve dokuları içe aktarır. Bu işlem birkaç dakika sürebilir. Tarama tamamlanınca **F5** ile oyna. Diğer oyun için aynı işlemi kendi klasöründe tekrarla.

| İşlem | BilKod GP | F1 Dersi |
| --- | --- | --- |
| Gaz, fren, direksiyon | W, S, A/D veya oklar | W, S, A/D veya oklar |
| Kamera / tam ekran | C / F | C / F |
| Sıfırla | R | R |
| Ek kontroller | Boşluk veya Shift ile takviye, B ile arkaya bak | X ile geri git, 1–8 ile pilot seç |
| Menü | Enter ile onayla, P veya Esc ile duraklat | Esc ile çık |

## Kodda nereden başlamalı?

- **BilKod GP** için [fizik.gd](bilkod-gp/kod/fizik.gd) lastik kuvvetlerini ve araç hareketini hesaplar. [surucu.gd](bilkod-gp/kod/surucu.gd) rakipleri yönetir.
- **F1 Dersi** için [oyun.gd](f1-dersi/oyun.gd) parçaları birleştirir. [surus.gd](f1-dersi/surus.gd) tuşları okur ve [arac.gd](f1-dersi/arac.gd) bu girdileri Godot’un VehicleBody3D fiziğine uygular.

### Terminalden test

Depo kökünde, Godot komutu sistem yolundayken çalıştır.

```sh
godot --headless --path bilkod-gp --import
godot --headless --path bilkod-gp --script testler/test_fizik.gd
godot --headless --path bilkod-gp --script testler/test_yaris.gd
godot --headless --path f1-dersi --fixed-fps 60 --script testler/test_tuslar.gd -- tohum=42
godot --headless --path f1-dersi --fixed-fps 60 --script testler/test_oyun.gd -- 120 0.95 tohum=42
```

## Araçlar ve lisans

Sekiz pilot seçeneği için Ferrari SF-26, McLaren MCL40, Mercedes W17, Red Bull RB22 ve 2008 McLaren MP4-23 araçlarının oyun modelleri depoya dahildir. [BilKod GP modellerinde](bilkod-gp/modeller/) her aracın üç ayrıntı düzeyi bulunur. [F1 Dersi](f1-dersi/modeller/) bunların ilk ikisini kullanır. En ayrıntılı dosyaları açmak için adında `_LOD` bulunmayan GLB dosyalarını seç.

Oyun kodunu ve bu proje için oluşturulan araç modellerini [MIT lisansı](LICENSE) kapsamında kullanabilir, değiştirebilir ve paylaşabilirsin. Yeniden dağıtırken lisans ve telif bildirimini koru. Üçüncü taraf logoları, marka ve isimleri bu iznin dışındadır. Proje bağımsızdır ve resmî bir Formula 1 ürünü değildir.

- [Araçlar için görsel referanslar](docs/model-referanslari.md)
- [Zemin dokuları ve ağaçların kaynakları](bilkod-gp/dogal/KAYNAKLAR.txt)
- İstanbul Park’ın oyun içindeki yaklaşık yerleşimi için [FIA pist krokisi](https://www.fia.com/sites/default/files/2021_turkish_grand_prix_-_preview_0.pdf) ve [TOSFED pist bilgileri](https://tosfedistanbulpark.com/yaris-pisti/)
