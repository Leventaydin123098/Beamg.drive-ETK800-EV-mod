# ETK 800-Series EV Modu — Mühendislik Karar Kaydı (`DECISIONS.md`)

**Tarih:** 20 Kasım 2026  
**Amaç:** Excel değerlendirmesi ve Aşama 00 mutabakatında alınan tüm mimari kuralları tek yerde sabitlemek. Kodlama sırasında hiçbir modül bu kararların dışına çıkmayacaktır.

---

## Kilitlenmiş Mimari Kararlar (`D01` – `D13`)

### `D01` — Yalnızca Elektrikli Aks (E-Axle) Mimarisi
- **Karar:** `PWR-01` (Merkezi motor) ve `840e_central_retrofit` kapsam dışındadır. Tüm EV tahriki ön ve/veya arka aksa yerleşen e-akslarla sağlanır.
- **Desteklenen Düzenler:**
  - `1R`: Arkadan Tek Motorlu RWD (`PWR-02`)
  - `2R`: Arkadan Çift Motorlu Dual E-Aks RWD (bağımsız sol/sağ motor)
  - `1F + 1R`: Ön Tek + Arka Tek Dual AWD (`PWR-04`)
  - `2F + 2R`: Ön Çift + Arka Çift Quad-Motor AWD (`PWR-06`)
  - Doğal kombinasyonlar: `1F` (FWD Tek Motor, `PWR-03`) ve `1F + 2R` (Tri-Motor, `PWR-05`, `846e_ttsport_tri`).
- **İzolasyon (`PWR-13`):** `etk800.zip` incelemesinde `etk_engine` yuvasının `vehicles/common/etk` ile diğer ETK araçlarınca paylaşıldığı doğrulandı. ETK 800 EV motor/aks parçaları diğer ETK araçlarına sızmayacak şekilde yalnız `etk800` yuvalarına izole edilecektir.

### `D02` — 2 Motorlu Sade Güç Ailesi (`PWR-10` + `PWR-11` Birleşik)
- **Karar:** Çok sayıda ayrı güç katmanı yerine **2 temel yol motoru modülü** (`100 kW` & `250 kW`) + `Kurzschluss 500` pist motorları (`26.000 RPM`) tanımlanır:
  - **100 kW Standart Motor Modülü:** Tekli aksta `100 kW`, çiftli aksta `200 kW`, `1F+1R` düzende `200 kW`, `4×100 kW` Quad düzende `400 kW` (`848xe_quad_400`).
  - **250 kW Performans Motor Modülü:** Tekli aksta `250 kW`, çiftli aksta `500 kW`, `4×250 kW` Quad düzende **`1.000 kW`** (`rennspecht_8eR_quad`).
  - **Pist Aksiyel-Akılı Motorlar (`Kurzschluss 500`):** Ön `2×100 kW` + Arka `2×150 kW` (`26.000 RPM`, `etk800_ev_dse_power_limiter` ile opsiyonel `500 kW` sınıf sınırı).
  - Karma kombinasyonlar parça menüsünden doğal olarak oluşur.
- **Voltaj Mimarisi (`PWR-12`):** Kapsam dışı (400V/800V ayrımı yapılmaz).

### `D03` — Tek Vites Redüksiyon & Sade Ön Ayırıcı (`EAX-01/03/04/05/06/08/09/10`)
- **Karar:** `EAX-02` (2-kademeli şanzıman) kapsam dışıdır; yalnızca tek kademeli sabit redüksiyon (`EAX-01`) ve ayarlanabilir son dişli oranı (`EAX-03`) kullanılır.
- **Ön Aks Ayırıcı (`EAX-04`):** 3D/mekanik karmaşıklık olmadan yalnız powertrain/Lua düzeyinde sade bir kavrama/serbest dönme ayarı olarak uygulanır.
- **Diferansiyeller & Şaftlar:** Tek motorlu aksta mevcut ETK `Open / LSD / Active-LSD / Welded` davranışı (`EAX-05`), çift motorlu aksta bağımsız sol/sağ yarım şaft yolu (`EAX-06`), kullanılmayan merkez şaft/egzozun temiz bırakılması (`EAX-08`), güçlendirilmiş yarım şaft/takozlar (`EAX-10`) ve stok araçtan elle dönüşüm için dinamik motor keşfi (`EAX-09`) zorunludur.

### `D04` — Vanilla Uyumlu Batarya Güvenliği & Park Torku (`BAT-10/11` Yok, `REG-06` Basit)
- **Karar:** `BAT-10` (HV pyrofuse) ve `BAT-11` (termal kaçak/yangın) kapsam dışıdır. Batarya güvenlik ve hasar fiziği BeamNG'nin kendi EV'leri (`vivace_electric_battery.jbeam`, `sbr_electric_battery.jbeam`) seviyesinde sade tutulur.
- **Park Sıfır Tork (`REG-06`):** Karmaşık yapay çözümler yerine vanilla BeamNG `electricMotor` kontrol mantığı referans alınır; üzerine `QA-05` kabul testi ile P/N konumunda sıfır artık tork ve sıfır gövde titreşimi doğrulanır.

### `D05` — Çift DSE Mimarisi & Sürüş Modları (`etk800_ev_DSE` vs `etk800_ev_DSE_track`)
- **Karar:** Street EV DSE (`etk800_ev_DSE`) 6 modlu (`Eco` `%40 / 110 km/s`, `Comfort` `%75 / 110 km/s`, `Sport` `%90`, `Race` `%100`, `Gravel` `%60 / 110 km/s`, `Off` `%100` — manuel Front Decoupler ile RWD drift) olarak sadeleştirilir; Track EV DSE (`etk800_ev_DSE_track`) 4 modlu (`Race: Balanced`, `Race: Corner`, `Race: Straight`, `Off` + `80 km/h` Pit Limiter) olarak ayrılır.
- **Kapsam Dışı:** `DRV-04` (Individual), `DRV-11` (Overboost), `DRV-14` (Valet), `DRV-15` (AWD Bias Slider).

### `D06` — Launch Control (`DRV-10`)
- **Karar:** Ayrı bir sürüş modu değildir. `Sport` / `Sport+` / `Race` modlarında fren + gaza birlikte **2 saniye** basılı tutulduğunda devreye girer.

### `D07` — Point Turn (`DRV-09`) & Tek Özel Kokpit Tetikleyicisi
- **Karar:** Ayrı bir sürüş modu değildir. `UI-06` (genel kokpit tetikleyicileri) kapsam dışı kalmaya devam eder; **yalnızca Point Turn için** kabin içinde orta konsol/uygun düğme konumuna 1 adet tıklanabilir kokpit tetikleyicisi yerleştirilir (ayrıca `UI-10` klavye kısayolu da desteklenir).
- **Güvenlik Kapısı:** Yalnız 4 tekerlekte bağımsız motor (`Quad-Motor`) varken ve araç dururken aktif olur; **30 saniye** hareket/komut olmadığında otomatik kapanır.

### `D08` — Rejenerasyon, Tek Pedal & Pedal Kuralı (`REG-01/02/03/04/08`)
- **Karar:** Ayrı bir vites/direksiyon kolu modeli yerine tüm rejen seçimi **BeamNG Radial Menü** içinde tek noktada yer alır: `Off → Auto → Kademe 1..4 → Tek Pedal Sürüş (0 km/s + Auto-Hold)`.
- **Blended Braking (`REG-03`):** Fren pedalında önce elektrik motoru rejenerasyonu, yetmediğinde hidrolik fren kullanılır; ABS tetiklenince rejen kesilir.
- **Pedal Politikası (`REG-04` / Kural P09):** Gaz pedalına mod bazlı doğrusal olmayan eğri (`REG-05`) eklenmez. Düşük hız / Eco modları için yalnızca ivme/güç çarpanı tavanı uygulanabilir.
- **Rejen Fren Lambası (`REG-08`):** Güçlü rejeneratif yavaşlamada (`electrics.brakelights`) fren lambaları otomatik yanar.

### `D09` — EV Adaptif Havalı Süspansiyon (`SUS-01..08`, `SUS-10..12`; `SUS-09` Yok)
- **Karar:** Standart, Widebody ve XC için 3 ön ayarlı (`Auto`, `Low -25 mm`, `High +40/+55 mm`) havalı süspansiyon (`SUS-01`), sol/sağ ölçüm & seviyeleme (`SUS-02`), otoyol alçaltma (`SUS-03`: `>85 / >120 km/s`), park kneel (`SUS-05`: `>=1.5 s` duruş sonrası `-22 mm`, trafik ışığında devreye girmez), manuel Nose Lift (`SUS-04`: `etk800_ev_nose_lift_toggle`, `+45 mm <40 km/h`), Tuning menüsü lastik ofseti (`$airHeightOffset_F/R`, `-25..+35 mm`) ve pist araçları için Track Air (`etk800_ev_track_suspension.jbeam`).
- **Mod Bağlı Özellikler:** Aktif anti-squat / anti-dive (`SUS-11`) `Sport` (`0.55`) ve `Race` (`1.00`) modlarında çalışır.
- **Yerleşik DSE Yeniden Kullanımı:** Mevcut `adaptiveFrontDamper`/`RearDamper` (`SUS-07`), `adaptiveSwayBar` (`SUS-08`) ve `etk800_power_steering_adaptive` (`SUS-10`) genişletilir.
- **Reset & Rampa Dayanıklılığı:** `Ctrl+R` reset son ön/arka yüksekliği korur, yeni araç spawn'ı fabrika yüksekliğiyle başlar (`SUS-06`). Rampa inişi sönümlemesi hedefli ayarlanır (`SUS-12`). `4WS` (`SUS-09`) v2'ye ertelenmiştir.

### `D10` — Stok Jant/Lastik & Mevcut Fren Mesh'leri (`BRK-01`, `BRK-06`)
- **Karar:** Özel EV lastik/jant (`BRK-02..05`) ve TPMS (`BRK-08`) kapsam dışıdır. Orijinal `wheel_F_5` / `wheel_R_5` geometrisi asla ezilmez (`BRK-01`). Mevcut ETK 800 fren disk/kaliper 3D modelleri kullanılarak EV fren balatası ayarı ve renkli kaliper seçenekleri eklenir (`BRK-06`). `EPB` (`BRK-07`) v2'ye bırakılmıştır.

### `D11` — Kokpit Ekranları & Kontroller (`UI-01`, `UI-02`, `UI-10`; `UI-03/07/09` Yok)
- **Karar:** Mevcut ETK 800 `gauges_screen` dijital kadranına EV verileri (`kW`/rejen, `% SoC`, menzil, `P/R/N/D/B`) eklenir (`UI-01`) ve sürüş moduna göre tema/renk değişimi (`UI-02`) uygulanır.
- **Orta Ekran & Vites Kolu:** `navi_screen` canlı tork/enerji ekranı (`UI-03`) **Olmasın**; aracın mevcut otomatik vites kolu korunur (`UI-07` **Olmasın**). `UI-04/05/08` v2'dedir.

### `D12` — Dış 3D Modeller, Termal, Ses & Katalog
- **Dış & 3D DAE (`EXT-01/02/03/08/09/10`):** Kapalı EV ön ızgara, egzozsuz arka difüzörler, düz alt batarya koruması, e-aks/motor/batarya/turuncu HV kablo 3D modelleri ve Kariyer `cargoBox` uyumlu 3D Frunk v1'dedir. Aktif spoiler/panjur/şarj kapağı/rozet/kaplamalar v2'dedir.
- **Termal & Yardımcılar (`THM-01/02/04/07/08`):** Motor/invertör termal güç kısıtlaması, `etk800_radiator` üzerinden sıvı batarya soğutma, harita şarj istasyonları, elektrikli EPS/fren/polis barı yükü ve römork çekme uyumu v1'dedir.
- **Ses (`SND-01/02/05/06`):** Ön/arka EV motor sesi, <30 km/s AVAS + geri vites uyarısı, HV kontaktor tonu ve sessiz kabin NVH v1'dedir.
- **Katalog (`CFG-01..09`):** Sedan, Wagon, Widebody, XC, Kariyer fiyatları/kargo kutusu, otomatik `.pc` senkronizasyonu ve **10 kilitli v1.0.0 resmî `.pc`** teslim edilir.

### `D13` — Doğrulama, Test & Kurulum (`QA-01..09`, `QA-11`, `QA-12`)
- **Karar:** UTF-8 (BOM'suz) ve İngilizce kod (`QA-01`), salt okunur orijinal oyun dosyaları (`QA-02`), yerel doğrulayıcı (`QA-03`), eş zamanlı oyun içi telemetri (`QA-04`), saha kabul testleri (`QA-05..09`), güvenli yedekli/SHA-256 kurulum (`QA-11`) ve proje dokümanları (`QA-12`) zorunludur. `QA-10` (menzil/0–100 benchmark dosyaları) kapsam dışıdır.

---

## Kilitlenmiş Batarya & Ortam Kararları (`D14` – `D15`)

### `D14` — Batarya Mimarisi Kilitli (`Seçenek A + 2 Kimya + 250 Wh/L` — `BAT-01..08`)
- **Yerleşim (`BAT-01`, `BAT-02`, `BAT-06`):** Yalnızca **`etk800_fueltank`** yuvası üzerinde çalışan, tek `mainBattery` (`electricBattery` / `electricEnergy`) mimarisi. Bu sayede benzin deposuyla asla çakışmaz, enerji çift sayımı (`BAT-06`) imkânsızdır, stok araçtan tek tıkla dönüşür (`CFG-06`) ve BeamNG harita şarj istasyonlarıyla (`THM-04`) doğrudan çalışır.
  - **`BAT-03` (Orta Tünel), `BAT-04` (Ön Kaput Bataryası), `BAT-05` (Bagaj Altı):** **Olmasın** — ön kaput altı her zaman kullanılabilir **Frunk (`EXT-09`)** olarak ayrılır.
- **2 Kimya Seçeneği (`BAT-07`) & Kapalı Hacim Hesabı (`BAT-08` — `250 Wh/L`):**
  - **Li-Ion (`160 Wh/kg`)** ve **ETK Solid-State (`350 Wh/kg`, `_solidstate`)** olmak üzere 4 kapasite × 2 yol kimyası = **8 temiz batarya parçası** + `55 kWh` Track Silicon (`148 kg`) tanımlanır; kütleler alt şasi (`f1..f4`) / arka koltuk altı (`ft1..ft3r`) fizik düğümlerine dengeli dağıtılır:

| Kapasite | Yerleşim | Kapalı Hacim (`250 Wh/L`) | Li-Ion (`160 Wh/kg`) | ETK Solid-State (`350 Wh/kg`) |
|---|---|---:|---:|---:|
| **40 kWh** | Kompakt Arka Koltuk Altı (`BAT-02`) | ~160 L | 250 kg | 115 kg |
| **65 kWh** | Alt Taban Kaykay (`BAT-01`) | ~260 L | 406 kg | 186 kg |
| **85 kWh** | Alt Taban Kaykay (`BAT-01`) | ~340 L | 531 kg | 243 kg |
| **105 kWh** | Alt Taban Kaykay Uzatılmış (`BAT-01`) | ~420 L | 656 kg | 300 kg |

### `D15` — Ortam Tabanı, Adlandırma & Resmi Repo Uyumluluğu
- **Yazar & Resmi Repo Politikası:** Tüm JBeam/DAE meta verileri `"authors": "Lev00"` olarak sabitlenir; gerçek dünya marka adları (`CATL`, `Panamera`, `FIA`, `GT3`, `Porsche`, `BMW`, `Tesla`) lore-friendly ETK adlarıyla değiştirilir.
- **Oyun Sürümü:** `BeamNG.drive 0.40.6.0.312033` (Steam kurulumu salt okunur).
- **Yetkili Mod Kurulum Hedefi:** `C:\Users\Levent\AppData\Local\BeamNG\BeamNG.drive\current\mods\unpacked\etk800_ev` (yalnız oyun kapalıyken ve `-Apply` doğrulamasıyla yazılır).
- **Adlandırma Standardı:** JBeam/parça/dosya ön eki `etk800_ev_`, Lua kontrolcü ön eki `etk800Ev`.
- **Çakışma Önleme:** Orijinal `etk800.zip` çekirdek dosyalarının (`etk800.jbeam`, `etk800_body_sedan.jbeam`, `etk800_body_wagon.jbeam`, `etk800_suspension_F/R.jbeam`, `etk800_fueltank.jbeam`, `etk800_differential_F/R.jbeam`) üzerine yazılmaz; `ModConflictResolver` veya diğer kurulu modlarla çakışmasız çalışır.
