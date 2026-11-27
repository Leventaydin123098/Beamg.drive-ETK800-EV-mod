# ETK 800-Series EV Modu — Kapsam Kilidi (`SCOPE_LOCK.md`)

**Tarih:** 27 Kasım 2026 (v1.0.0 Güncellemesi — Yazar: `Lev00`)  
**Durum:** KİLİTLENDİ (`docs/V1_RELEASE_PLAN.md` ile uyumlu — `91` v1 özelliği ve **10 resmî hazır araç** kataloğu)  
**Hedef Araç:** BeamNG.drive `etk800` (Sedan `84x`, Wagon `85x`, Widebody `ttSport`/`Rennspecht`, Cross-Country `xc`)

---

## 1. Güncel Karar Özeti (Mutabakat Sayıları)

### 1.1 Özellik Matrisi (`136 / 136` Madde)

| Durum | Adet | Oran | Açıklama |
|---|---:|---:|---|
| **Olsun (Kilitli v1 Kapsamı)** | **91** | %66,9 | Excel'deki 79 + Aşama 00 mutabakatı 7 (`PWR-10/11`, `DRV-02/09`, `REG-06/08`, `UI-01`) + Batarya kilidi 5 (`BAT-01`, `BAT-02`, `BAT-06`, `BAT-07`, `BAT-08`) |
| **Tartışalım (Açık)** | **0** | %0,0 | Tüm açık maddeler Aşama 00 sonunda kapatıldı |
| **Şu an değil (v2 Havuzu)** | **14** | %10,3 | İleri sürüm (Aşama 20) için ayrılanlar |
| **Olmasın (Kapsam Dışı)** | **31** | %22,8 | Excel'deki 26 + Aşama 00 elemesi 2 (`DRV-15`, `UI-03`) + Batarya Seçenek A elemesi 3 (`BAT-03`, `BAT-04`, `BAT-05`) |
| **Boş** | **0** | %0,0 | Tüm boş satırlar (`REG-08`, `UI-03`) kapatıldı |
| **TOPLAM** | **136** | **%100,0** | |

### 1.2 Hazır Araç `.pc` Kataloğu (`10` Resmî v1.0.0 Katalog + `1` v2 + `2` Kapsam Dışı)

| Durum | Adet | Araçlar |
|---|---:|---|
| **Olsun (v1.0.0 Resmî Katalog)** | **10** | `840e_sedan_RWD`, `850e_wagon_RWD`, `840xe_sedan_AWD`, `850xe_wagon_AWD`, `850xce_cross`, `848xe_quad_400`, `rennspecht_8eR_quad`, `858e_drift_EV`, `854e_police_eu`, `kurzschluss_500` |
| **Şu an değil (v2)** | **1** | `850e_drag_ludicrous` |
| **Olmasın (Kapsam Dışı)** | **2** | `844e_phev_concept`, `840e_central_retrofit` |

---

## 2. Kategori Bazlı Kilit Durumu

| Kategori | Toplam | Olsun | Tartışalım | Şu an değil | Olmasın |
|---|---:|---:|---:|---:|---:|
| 01. Mimari & Güç Aktarma (`PWR`) | 13 | 8 | 0 | 1 | 4 |
| 02. Elektrikli Akslar, Şanzıman & Dif. (`EAX`) | 10 | 8 | 0 | 1 | 1 |
| 03. Batarya, Kimya & Enerji Yerleşimi (`BAT`) | 12 | 7 | 0 | 0 | 5 |
| 04. Sürüş Modları, Çekiş & TV (`DRV`) | 15 | 11 | 0 | 0 | 4 |
| 05. Rejenerasyon, Frenleme & Pedal (`REG`) | 8 | 6 | 0 | 1 | 1 |
| 06. Süspansiyon, Yükseklik & Direksiyon (`SUS`) | 12 | 11 | 0 | 1 | 0 |
| 07. Jant, Lastik & Fren Donanımı (`BRK`) | 8 | 2 | 0 | 1 | 5 |
| 08. Kokpit, Dijital Gösterge & Ekranlar (`UI`) | 10 | 3 | 0 | 3 | 4 |
| 09. Ses Tasarımı (`SND`) | 6 | 4 | 0 | 1 | 1 |
| 10. Dış Tasarım, Aero & 3D Modeller (`EXT`) | 12 | 6 | 0 | 5 | 1 |
| 11. Termal Yönetim, Şarj & Yardımcılar (`THM`) | 9 | 5 | 0 | 0 | 4 |
| 12. Hazır Araçlar, Gövde Tipleri & Kariyer (`CFG`) | 9 | 9 | 0 | 0 | 0 |
| 13. Mühendislik Kuralları, Test & Kurulum (`QA`) | 12 | 11 | 0 | 0 | 1 |
| **TOPLAM** | **136** | **91** | **0** | **14** | **31** |

---

## 3. Tüm Maddelerin ID Bazlı Nihai Listesi

### 3.1 `Olsun` — Kilitli v1 Kapsamı (`91` Madde)
- **01. Mimari (`8`):** `PWR-02` (RWD Tek E-Aks), `PWR-03` (FWD Tek E-Aks), `PWR-04` (Dual AWD 1F+1R), `PWR-05` (Tri-Motor 1F+2R), `PWR-06` (Quad-Motor 2F+2R), `PWR-10` (100 kW + 250 kW yol motoru ailesi + `Kurzschluss 500` `2×100F+2×150R` 26.000 RPM pist motorları), `PWR-11` (`PWR-10` ile birleşik; 4×250 kW = 1.000 kW üst güç), `PWR-13` (`etk_engine` izolasyonu).
- **02. E-Aks & Aktarma (`8`):** `EAX-01` (1-kademeli sabit redüksiyon), `EAX-03` (ayarlanabilir son dişli), `EAX-04` (sade yazılım/powertrain ön motor ayırıcı — 3D karmaşası yok), `EAX-05` (Tek aksta Open/LSD/Active-LSD/Welded), `EAX-06` (Çift motorlu aksta bağımsız sağ/sol yol), `EAX-08` (boş şaft/egzoz temizliği), `EAX-09` (dinamik motor keşfi), `EAX-10` (güçlendirilmiş yarım şaft ve takozlar).
- **03. Batarya (`7` kilitli):** `BAT-01` (Şasi altı kaykay `65 / 85 / 105 kWh` + `55 kWh` Track Silicon), `BAT-02` (`etk800_fueltank` yuvasında `40 kWh` kompakt paket), `BAT-06` (Tek `etk800_fueltank` yuvası mimarisiyle tekil `mainBattery` garantisi — çift sayım önleme), `BAT-07` (2 yol kimyası: Li-Ion `160 Wh/kg` ve ETK Solid-State `350 Wh/kg`, ek olarak `55 kWh` Track Silicon `148 kg`), `BAT-08` (Kapalı hacim `250 Wh/L` hesabı ve şasi fizik düğümlerine dengeli kütle dağıtımı), `BAT-09` (Tuning menüsü başlangıç `% SoC` kaydırıcısı), `BAT-12` (Tam süspansiyon sıkışması & tam direksiyon boşluk doğrulaması).
- **04. Sürüş Modları, Çekiş & TV (`11`):** `DRV-01` (Çift DSE mimarisi: Street `etk800_ev_DSE` 6 mod + Track `etk800_ev_DSE_track` 4 mod), `DRV-02` (`Gravel` modunun yerel `etk800_ev_DSE` döngüsüne dahil edilmesi), `DRV-03` (Manuel Front Decoupler + `Off` modu ile RWD drift), `DRV-05` (Motor bazlı EV TCS), `DRV-06` (DSE uyumlu EV ESP), `DRV-07` (Seçilebilir TV profilleri), `DRV-08` (Merkez direksiyonda sıfır TV farkı), `DRV-09` (Kabin içi tek tıklamalı Point Turn tetikleyicisi, 30 sn hareketsizlikte otomatik kapanma), `DRV-10` (Spor/Yarış modlarında fren+gaz 2 sn ile Launch Control), `DRV-12` (Kural P08 başlangıç & reset mod hafızası), `DRV-13` (`Eco`/`Comfort`/`Gravel` `110 km/s` hız limiti; Track DSE sınırsız + `80 km/h` Pit Limiter).
- **05. Rejenerasyon & Pedal (`6`):** `REG-01` (Radial menü çok kademeli rejen), `REG-02` (Radial menü son kademesi Tek Pedal Sürüş + Auto-Hold), `REG-03` (ABS kesintili harmanlanmış fren), `REG-04` (Kural P09 eğrisiz ortak pedal + mod ivme çarpanı), `REG-06` (Oyun içi vanilla EV yaklaşımıyla park/boşta sıfır tork + `QA-05` testi), `REG-08` (Güçlü rejende otomatik fren lambası).
- **06. Süspansiyon & Direksiyon (`11`):** `SUS-01` (EV Adaptif Havalı Süspansiyon), `SUS-02` (Sol/sağ ayrı ölçüm & arka seviyeleme), `SUS-03` (Otoyol otomatik alçaltma), `SUS-04` (Moda bağlı ön burun kaldırma), `SUS-05` (Park kneel / iniş-biniş alçaltma), `SUS-06` (`Ctrl+R` yükseklik hafızası vs. yeni araç fabrika yüksekliği), `SUS-07` (Yerleşik `adaptiveFront/RearDamper`), `SUS-08` (Yerleşik `adaptiveSwayBar`), `SUS-10` (Yerleşik `etk800_power_steering_adaptive`), `SUS-11` (Yarış/Spor modlarında aktif anti-squat/anti-dive), `SUS-12` (Rampa inişi sönümleme & dayanıklılık).
- **07. Jant, Lastik & Fren (`2`):** `BRK-01` (Jant/porya geometri bütünlüğü), `BRK-06` (Stok ETK fren mesh'leriyle EV balata uyumu & renkli kaliperler).
- **08. Kokpit & UI (`3`):** `UI-01` (`gauges_screen` EV dijital kadran), `UI-02` (Moda göre renk/tema değiştiren gösterge), `UI-10` (`input_actions.json` tuş atamaları + Radial Menü).
- **09. Ses (`4`):** `SND-01` (Ön/arka EV motor & invertör sesi), `SND-02` (<30 km/s AVAS & geri vites uyarısı), `SND-05` (HV kontaktor & sistem tonları), `SND-06` (Sessiz EV kabin NVH dengesi).
- **10. Dış Tasarım & 3D DAE (`6`):** `EXT-01` (Kapalı EV ön ızgara), `EXT-02` (Egzozsuz EV arka difüzörler), `EXT-03` (Düz batarya alt koruma), `EXT-08` (E-aks, motor, batarya kutusu, invertör & turuncu HV kablolar 3D DAE), `EXT-09` (Kullanılabilir 3D Frunk), `EXT-10` (Çok düğümlü flexbody & DAE zincir doğrulama).
- **11. Termal, Şarj & Yardımcılar (`5`):** `THM-01` (Motor/invertör termal derating), `THM-02` (`etk800_radiator` üzerinden batarya sıvı soğutma), `THM-04` (Harita EV şarj istasyonları), `THM-07` (Elektrikli EPS/fren/ışık/polis yükü), `THM-08` (`etk800_towhitch` çekme uyumu).
- **12. Gövde & Katalog (`9`):** `CFG-01` (Sedan), `CFG-02` (Wagon), `CFG-03` (Widebody), `CFG-04` (Cross-Country `xc`), `CFG-05` (Resmî `.pc` + `info_*.json`), `CFG-06` (Stok araçtan elle EV dönüşümü), `CFG-07` (Kariyer fiyatları & `cargoBox`), `CFG-08` (Kural P15 izolasyonu), `CFG-09` (Otomatik `.pc` senkronizasyon betiği).
- **13. Mühendislik, Test & Kurulum (`11`):** `QA-01`..`QA-09`, `QA-11`, `QA-12`.

### 3.2 `Tartışalım` — Açık Kararlar (`0` Madde)
- Yok — tüm `BAT-01..08` kararları `DECISIONS.md` (`D14`) içinde kilitlenmiştir.

### 3.3 `Şu an değil` — v2 Havuzu / Aşama 20 (`14` Madde + `1` `.pc`)
- `PWR-07`, `EAX-07`, `REG-07`, `SUS-09`, `BRK-07`, `UI-04`, `UI-05`, `UI-08`, `SND-03`, `EXT-04`, `EXT-05`, `EXT-06`, `EXT-07`, `EXT-11`
- Hazır Araç (v2): `850e_drag_ludicrous`

### 3.4 `Olmasın` — Kapsam Dışı (`31` Madde + `2` `.pc`)
- `PWR-01`, `PWR-08`, `PWR-09`, `PWR-12`
- `EAX-02`
- `BAT-03`, `BAT-04`, `BAT-05`, `BAT-10`, `BAT-11`
- `DRV-04`, `DRV-11`, `DRV-14`, `DRV-15`
- `REG-05`
- `BRK-02`, `BRK-03`, `BRK-04`, `BRK-05`, `BRK-08`
- `UI-03`, `UI-06` (genel kokpit tetikleyicileri kapsam dışı; yalnız Point Turn için 1 adet tetikleyici `DRV-09` kapsamında yapılır), `UI-07`, `UI-09`
- `SND-04`
- `EXT-12`
- `THM-03`, `THM-05`, `THM-06`, `THM-09`
- `QA-10`
- Hazır Araç (Kapsam Dışı): `844e_phev_concept`, `840e_central_retrofit`

---

## 4. Kilitli 10 Resmî Hazır Araç (`.pc`) Kataloğu (`v1.0.0`)

| # | Kod (`.pc`) | Gövde | Çekiş & Motor | V1.0.0 Rolü |
|---:|---|---|---|---|
| 1 | `840e_sedan_RWD` | Sedan (`84x`) | RWD Tek E-Aks (`1 × 100 kW` / `136 PS`) | `65 kWh` Li-Ion baz günlük EV sedan |
| 2 | `850e_wagon_RWD` | Wagon (`85x`) | RWD Tek E-Aks (`1 × 250 kW` / `340 PS`) | `85 kWh` Li-Ion uzun menzil Touring |
| 3 | `840xe_sedan_AWD` | Sedan (`84x`) | Dual AWD (`100 F + 100 R = 200 kW` / `272 PS`) | `85 kWh` Li-Ion 4 mevsim dengeli sedan |
| 4 | `850xe_wagon_AWD` | Wagon (`85x`) | Dual AWD (`100 F + 100 R = 200 kW` / `272 PS`) | Çeki demiri + `_cut` difüzörlü yük uyumlu Touring |
| 5 | `850xce_cross` | Wagon XC (`85xc`) | Dual AWD (`100 F + 100 R = 200 kW` / `272 PS`) | XC Air (`+55 mm` High), XC kaplama & `Gravel` uyumlu |
| 6 | `848xe_quad_400` | Sedan (`84x`) | Quad (`4 × 100 kW = 400 kW` / `544 PS`) | `85 kWh` ETK Solid-State, Aktif Aero, TV + Point Turn |
| 7 | `rennspecht_8eR_quad` | Sedan Widebody | Quad (`4 × 250 kW = 1.000 kW` / `1.360 PS`) | `105 kWh` ETK Solid-State, Wide Air, Aktif Aero, CCM fren |
| 8 | `858e_drift_EV` | Wagon Widebody | RWD Dual (`2 × 250 kW = 500 kW` / `680 PS`) | `65 kWh` ETK Solid-State, `etk800_steering_wide_drift`, Rear Dual TV |
| 9 | `854e_police_eu` | Wagon (`85x`) | Dual AWD (`250 F + 250 R = 500 kW` / `680 PS`) | `105 kWh` ETK Solid-State, EU Polis ışık barı (`350 W` yük) |
| 10 | `kurzschluss_500` | Sedan Widebody Track | Track Quad (`2×100 F + 2×150 R = 500 kW` cap) | `55 kWh` Track Silicon, Track DSE, Track Air, Track Cup aero |
