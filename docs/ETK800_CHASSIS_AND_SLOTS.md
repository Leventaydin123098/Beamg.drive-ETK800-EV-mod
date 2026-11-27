# ETK 800 Şasi Ölçümü, Master Yuva Haritası & İzolasyon Tasarımı (`ETK800_CHASSIS_AND_SLOTS.md`)

**Tarih:** 20 Kasım 2026  
**Aşama:** Aşama 02 Teslimatı  
**Kanıt Anlık Görüntüsü:** `docs/validation/etk800_reference_snapshot.json` (otomatik üretim: `scripts/extract_etk800_reference.ps1`)

---

## 1. Oyun & Orijinal Arşiv Referansı
- **BeamNG.drive Sürümü:** `0.40.6.0.312033`
- **Kaynak Arşiv (`Salt Okunur`):** `C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\content\vehicles\etk800.zip`
- **Arşiv SHA-256:** `30aca360e14fae3e67a6d7d8e7e4118fb003aeafee8c853d76a86c9f0ceb93a5` (`306` dosya)

---

## 2. Sedan (`84x`) vs Wagon (`85x`) Düğüm Eşitliği & Ölçülü Referanslar

`etk800_body_sedan.jbeam` ile `etk800_body_wagon.jbeam` arasında taban (`f1..f4`), tünel/ateş duvarı (`f5`, `f7..f9`), ön şasi rayları (`f10..f13`) ve arka alt şasi (`r1..r3`) olmak üzere **40/40 yapısal montaj düğümü birebir aynı koordinatlardadır (`0` fark)**.  
*(Not: Yalnız üst radyatör destek köşeleri `f15r/f15l` `0,81 m` [Sedan] vs `0,82 m` [Wagon] olarak 1 cm farklıdır; ön bagaj/Frunk Z zarfı `0,46–0,74 m` ile bunun tamamen altında kalır.)*

| Bölge | Düğüm Grubu | X Aralığı (m) | Y Aralığı (m) | Z Aralığı (m) | Kullanım Amacı |
|---|---|---:|---:|---:|---|
| Taban Altı | `f1rr..f4rr` / `f1ll..f4ll` | `±0,83 .. ±0,84` | `-0,84 .. +0,99` | `0,21` | Dış marşpiyel / kaykay sınırı |
| İç Taban Rayları | `f1r..f4r` / `f1l..f4l` | `±0,33` | `-0,84 .. +0,99` | `0,23` | Ana batarya (`BAT-01`) taşıyıcı bağları |
| Tünel Üstü | `f5r/l`, `f7r/l`, `f8r/l`, `f9r/l` | `±0,33 .. ±0,40` | `-0,90 .. +0,99` | `0,43 .. 0,62` | Üst rijitlik & kabin geçiş sınırları |
| Ön Motor Rayları | `f10rr/ll .. f13rr/ll` | `±0,42 .. ±0,45` | `-1,92 .. -1,42` | `0,41 .. 0,62` | Ön e-aks (`fdiff`), HV invertör & Frunk (`EXT-09`) |
| Stok Yakıt Deposu | `ft1 .. ft3r` | `-0,30 .. +0,30` | `+0,80 .. +1,00` | `0,27 .. 0,29` | Kompakt batarya (`BAT-02`, `40 kWh`) bölgesi |
| Alt Koruma | `ut1 .. ut3` | `-0,442 .. +0,442` | `-1,904 .. -1,166` | `0,185 .. 0,23` | EV düz alt taban koruma (`EXT-03`) yüksekliği |
| Ön/Arka Diferansiyel | `fdiff` / `rdiff` | `0,00` | `-1,40` / `+1,41` | `0,36` / `0,26` | Tekerlek/aks referans düğümleri (`BRK-01`) |
| Kokpit Konsol | `dsh3`, `dsh4`, `dsh2` | `-0,667 .. +0,667` | `-0,476 .. +0,352` | `0,60 .. 0,793` | Point Turn kokpit tetikleyici çerçevesi |

---

## 3. Standart vs Widebody (`ttSport`/`Rennspecht`) vs Cross-Country (`xc`) Süspansiyon Matrisi

**Dingil Mesafesi:** **`2,81 m`** (Ön teker merkezi `y = -1,40 m`, Arka teker merkezi `y = +1,41 m`, `z = 0,33 m`)

| Bileşen | Standart / `xc` | Widebody (`_wide`) | Ortaklık & Etkisi |
|---|---|---|---|
| **Ön Diferansiyel Yuvası** | `etk800_differential_F` | `etk800_differential_F` | **ORTAK** — Ön Single/Dual E-Aks tüm gövdelere tek parçadan uyar |
| **Arka Diferansiyel Yuvası** | `etk800_differential_R` | `etk800_differential_R` | **ORTAK** — Arka Single/Dual E-Aks tüm gövdelere tek parçadan uyar |
| **Ön Tekerlek İz Ofseti** | `$trackoffset_F + 0,26` | `$trackoffset_F + 0,29` | Teker/porya seçili janttan gelir (`BRK-01`) |
| **Arka Tekerlek İz Ofseti** | `$trackoffset_R + 0,275` | `$trackoffset_R + 0,30` | Teker/porya seçili janttan gelir (`BRK-01`) |
| **Fren Ofseti (`Wide`)** | `x = 0,00` | `x = +0,04` | `etk800_brake_F/R` stok mesh'i otomatik kaydırır (`BRK-06`) |
| **Ön Amortisör / Yay Yuvası** | `etk800_strut_F` | `etk800_strut_F_wide` | **AYRI** — Havalı süspansiyon (`SUS-01`) her ikisini hedeflemeli |
| **Arka Yay & Amortisör Yuvası** | `etk800_spring_R` & `etk800_shock_R` | `etk800_spring_R_wide` & `etk800_shock_R_wide` | **AYRI** — Havalı yay & adaptif damper her ikisini hedeflemeli |
| **Ön/Arka Hareket & Bumpstop** | `precomp 0,11` (`xc: 0,152`), hard bump `0,075 + 0,05` (~125 mm) | `spring_R_wide_tt precomp 0,097`, hard bump `0,08 + 0,05` | `BAT-12` sıkışma zarfı ve `SUS-12` rampa sönümleme sınırı |

---

## 4. Master ETK 800 EV Yuva Ağacı (`Slot Tree`)

```text
etk800 (main)
 └── etk800_body (etk800_body_sedan | etk800_body_wagon)
      ├── etk800_fueltank (KİLİTLİ D14 TEK ENERJİ YUVASI)
      │    ├── etk800_ev_battery_40_{liion|solidstate}       [BAT-02: 40 kWh Kompakt]
      │    ├── etk800_ev_battery_{65|85|105}_{liion|solidstate} [BAT-01: Alt Taban Kaykay]
      │    └── etk800_ev_battery_55_track                   [Kurzschluss 500: 55 kWh Track Silicon]
      ├── etk_engine (İSTEĞE BAĞLI / PWR-13 İZOLASYONLU — BOŞ BIRAKILABİLİR)
      │    ├── etk800_ev_frontbay        [İçten yanmalı + egzoz/şaft temizliği + HV İnvertör + Frunk EXT-09]
      │    └── etk800_ev_track_frontbay  [Kurzschluss 500: Frunk-iptalli Karbon S-Duct]
      ├── etk800_suspension_F / etk800_suspension_F_wide
      │    ├── etk800_differential_F
      │    │    ├── etk800_ev_eaxle_F_single (100/250 kW + Open/LSD/Active-LSD/Welded + EAX-04 Decoupler)
      │    │    └── etk800_ev_eaxle_F_dual   (2x100/2x250 kW veya Track 2x100 kW bağımsız L/R tahrik)
      │    ├── etk800_wheeldata_F  [KORUMALI: ASLA EZİLMEZ — BRK-01]
      │    ├── etk800_strut_F / etk800_strut_F_wide  -> etk800_ev_air_strut_F[_wide|_track] [SUS-01/07]
      │    ├── etk800_brake_F -> etk800_ev_brake_F_* [BRK-06: stok mesh + EV balata + renkli kaliper / Track CCM-R]
      │    └── etk800_undertray -> etk800_ev_undertray [EXT-03: düz alt koruma]
      ├── etk800_suspension_R / etk800_suspension_R_wide
      │    ├── etk800_differential_R
      │    │    ├── etk800_ev_eaxle_R_single (100/250 kW + Open/LSD/Active-LSD/Welded)
      │    │    └── etk800_ev_eaxle_R_dual   (2x100/2x250 kW veya Track 2x150 kW bağımsız L/R tahrik)
      │    ├── etk800_wheeldata_R  [KORUMALI: ASLA EZİLMEZ — BRK-01]
      │    ├── etk800_spring_R / _wide -> etk800_ev_air_spring_R[_wide|_track] [SUS-01/02]
      │    ├── etk800_shock_R / _wide  -> etk800_ev_air_shock_R[_wide|_track]  [SUS-07/12]
      │    └── etk800_brake_R -> etk800_ev_brake_R_* [BRK-06]
      ├── etk_DSE -> etk800_ev_DSE (Street EV) | etk800_ev_DSE_track (Track EV)
      ├── etk800_dash[_wagon] -> skin_gauges -> etk800_ev_gauges_{metric|imperial} [UI-01/02]
      ├── etk800_radiator -> etk800_ev_radiator_* [THM-02 Sıvı Batarya/İnvertör Eşanjörü]
      ├── etk800_bumper_F -> etk800_ev_grille_F [EXT-01 Kapalı Aero Izgara]
      └── etk800_bumper_R[_tt] -> etk800_diffuser_R[_tt] -> etk800_ev_diffuser_R* [EXT-02 Egzozsuz]
```

---

## 5. `PWR-13` Araçlar Arası İzolasyon Kanıtı
- Yapılan taramada `etk_engine` ve `etk_DSE` slotlarının yalnızca `etk800.zip`, `etkc.zip` (`etkc_body.jbeam` — ETK K-Series) ve `common.zip` (`vehicles/common/etk/`) tarafından kullanıldığı doğrulandı.
- **İzolasyon Garantisi:** BeamNG `vehicles/etk800/` klasöründeki JBeam dosyalarını **yalnızca `etk800`** için yükler; `etkc` asla `vehicles/etk800/` altını görmez.
  1. `src/vehicles/common/` altında **hiçbir dosya bulunmayacaktır** (`validate_mod.mjs` bunu `PWR13_COMMON_FORBIDDEN` ile engeller).
  2. Tüm `etk800_ev_*` JBeam dosyaları yalnız `src/vehicles/etk800/` altında yaşar.
  3. İsteğe bağlı `etk800_ev_frontbay` (`slotType: "etk_engine"`) yalnız `etk800` düğümlerine (`f10..f13`) bağlanır ve `etk_engine_isolated_allowlist` işareti taşır; ayrıca tüm EV çekiş ve kontrolcü mantığı `etk_engine` yuvası tamamen boş (`""`) bırakılsa bile çalışacak şekilde tasarlanır.

---

## 6. `EAX-08` Kullanılmayan Şaft & Egzoz Temizliği
- `etk800_ev_frontbay` (`etk_engine` yuvasında) kullanıldığında alt motor, şanzıman, transfer kutusu ve egzoz alt yuvaları hiç açılmaz — araçta gereksiz ağırlık ve görünür egzoz borusu kalmaz.
- Ön ve arka e-aks parçalarımız (`etk800_ev_eaxle_F_*`, `etk800_ev_eaxle_R_*`) mekanik `etk800_driveshaft_F` ve `etk800_driveshaft_R` yuvalarını **eklemez** (boş bırakır); yalnızca kendi sol/sağ yarım şaftlarını (`halfshaft_FL/FR`, `halfshaft_RL/RR`) tanımlar.
- Stok araçtan elle dönüşümde (`CFG-06`) kullanıcı `etk_engine`'i boşaltmasa bile e-akslar merkez şaft yuvası içermediği için fiziksel çakışma oluşmaz.

---

## 7. `BRK-01` Porya Bütünlüğü & Zorunlu `rdiff` / `fdiff` Düğüm Sözleşmesi
- Orijinal `etk800_wheeldata_F` ve `etk800_wheeldata_R` (`coreSlot: true`) dosyalarının üzerine yazılmaz; jantların `numRays` ve ölçüsü doğrudan seçili `wheel_F_5` / `wheel_R_5` parçasından devralınır (`validate_mod.mjs` bunu `BRK01_WHEELDATA_FORBIDDEN` / `BRK01_NUMRAYS_OVERRIDE_FORBIDDEN` ile korur).
- **Kritik Bağlantı Sözleşmesi:**
  - `etk800_wheeldata_R` içinde her iki arka tekerlek doğrudan **`"torqueCoupling:": "rdiff"`** (ve `torqueArm: rx2r/l`, `torqueArm2: rx6r/l`) düğümünü referans alır!
  - Bu nedenle **hem Single hem Dual** arka e-akslar (`etk800_ev_eaxle_R_single` ve `etk800_ev_eaxle_R_dual`) **mutlaka `(0, 1.41, 0.26)` koordinatında `rdiff` düğümünü** ve `rx1r/l`, `rx2r/l`, `rx4r/l`, `rx5r/l` kirişlerini tanımlamalıdır.
  - Ön e-akslar aynı şekilde `(0.0, -1.40, 0.36)` koordinatında `fdiff` düğümünü (`fx2r/l`, `fx5r/l`, `f10ll`, `f12ll`) tanımlamalıdır.
  - Çıkış mil adları her düzende `wheelaxleFL`, `wheelaxleFR`, `wheelaxleRL`, `wheelaxleRR` (`breakTriggerBeam: halfshaft_FL/FR/RL/RR`) olarak sabitlenir.

---

## 8. `BAT-12` Tam Sıkışma & Tam Direksiyon Boşluk Zarfları
- **Alt Taban Kaykay (`BAT-01` — `65 / 85 / 105 kWh`):**
  - `X ∈ [-0,62, +0,62] m`, `Y ∈ [-0,84, +0,99] m`, `Z ∈ [+0,20, +0,32] m`
  - Ön teker tam sağ/sol kırılmada arka tarama çizgisi (`~y = -0,95`), arka çamurluk içi (`~y = +1,06`), marşpiyel (`±0,84`) ve alt taban koruma çizgisi (`ut3 z = 0,185`) ile tam sıkışmada (~`125 mm` dikey gezinme) çakışmaz.
- **Kompakt Arka Koltuk Altı (`BAT-02` — `40 kWh`):**
  - `X ∈ [-0,52, +0,52] m`, `Y ∈ [+0,72, +1,05] m`, `Z ∈ [+0,26, +0,44] m`
  - Stok yakıt deposu (`ft1..ft3r`) bölgesine oturur; arka e-aks `rdiff` (`y = 1,41`) düğümünden `>350 mm` önde kalarak şaft ve süspansiyon salıncaklarından uzak durur.
- **Ön Bagaj / Frunk (`EXT-09`):**
  - `X ∈ [-0,38, +0,38] m`, `Y ∈ [-1,82, -1,00] m`, `Z ∈ [+0,46, +0,74] m`
  - Altındaki ön e-aks (`fdiff z = 0,36`) ile üstündeki kaput/radyatör desteği (`f15 z = 0,81–0,835`) arasında güvenli boşluk bırakır.

---

## 9. Kokpit Ekran & Tek Point Turn Tetikleyici Kancaları
- **EV Dijital Gösterge (`UI-01`, `UI-02`):** `etk800_dash` / `etk800_dash_wagon` içindeki `skin_gauges` yuvasına `etk800_ev_gauges_metric` / `etk800_ev_gauges_imperial` parçaları bağlanır; `gauges` kontrolcüsünün `htmlPath` değeri `local://local/vehicles/etk800/gauges_screen/etk800_ev_gauges.html` adresine yönlendirilir (stok `gauges_screen.html` dosyasına dokunulmaz).
- **Point Turn Tek Kokpit Tetikleyicisi (`DRV-09`):** `etk800_ev_DSE` içinde `dsh3`, `dsh4`, `dsh2` orta konsol referans çerçevesi kullanılarak `parkingBrake` tetikleyicisinin (`x: 0.180, y: 0.000, z: -0.063`) hemen önüne tek tıklanabilir `pointTurn` düğmesi yerleştirilir (önerilen başlangıç ofseti: `x: 0.115, y: -0.045, z: -0.063`, Aşama 09 oyun içi doğrulamasında görsel konumu hassaslaştırılacaktır).
