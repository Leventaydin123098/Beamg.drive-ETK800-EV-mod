# ETK 800 EV — Kapsamlı Düzeltme ve İyileştirme Uygulama Planı (v1.1.0)

Bu plan, test oturumunda bildirilen **7 maddenin tamamı** için kod tabanı, Blender 3D modelleri ve `beamng.log` kayıtları üzerinden doğrulanmış kök nedenleri ve uygulanacak kesin değişiklikleri kapsar.

> **Önemli Kural:** Tüm düzenlemeler yalnızca kaynak mod deposu (`src/` ve `scripts/`) üzerinde yapılır; vanilla BeamNG dosyalarına (`etk800.zip`, `common.zip`, vb.) ve mevcut vanilla lastiklere **kesinlikle dokunulmaz**. Tüm kod, JBeam parça adları, Lua değişkenleri ve yorumlar İngilizce ve UTF-8 (BOM'suz) olarak yazılır (`RULES.md`).

---

## 1. Onaylanan Tasarım Kararları Özeti

| # | Konu | Kök Neden & Onaylanan Hedef |
|---|---|---|
| **1** | **Sokak Hava Süspansiyonu Yüksekliği** | Sokak hava süspansiyonu statik `precompressionRange` (Ön `0.088` / Arka `0.112`), araçlar +250–450 kg daha ağır olmasına rağmen stok benzinli ETK 800'den (`0.110` / `0.121`) düşük; `Comfort` yay çarpanı `0.62×` ve aks bazlı çökme hesabı eksik. **Hedef:** Stok ETK 800 yüksekliği referans alınır — `Comfort/Auto`'da lastik üst yanağı + çamurluk boşluğu net görünür; `Low`/`Race`/`Park` minimumu (`minMm = -15`) lastiği asla çamurluğa gömmez; `High` belirgin yükseltir. `kurzschluss_500` Track Air yüksekliği **korunur**. |
| **2** | **Kontrol Kilidi (`850e`/`840xe`/`850xe`)** | `beamng.log` doğrulandı: Modda sıfır Lua hatası var. `485s` anında kamera/koltuk arka sol yolcu koltuğuna (`occupant.RL`) geçmiş ve sonraki araç değişimlerinde (`506s`, `546s`, `611s`) oyun koltuğu `occupant.RL`'de tuttuğu için sürücü girdileri/FFB bağlanmamış; `614.98s`'de araçtan inilip (`unicycle`) `617.80s`'de tekrar şoför koltuğuna (`occupant.FL`) binince düzelmiş. **Hedef:** Tüm 10 konfigürasyonda otomatik spawn + `P→D` + direksiyon + gaz tepkisi doğrulama testi eklenir. |
| **3** | **Motor Freni / Rejenerasyon (`-20 PS`)** | (a) `getMotorWheelGearRatio(dev)` ters oran hesaplıyor (`wheelCum / devCum` = `0.1176` / `1.0` yerine `8.5` / `8.0` olmalı), (b) `Race` modunda `126 km/h` üzerinde `speedAttn = 0.18` rejenerasyonu **%82 kesiyor** (`0.18 × 75 kW ≈ -18.4 PS`, sürtünmeyle tam `-20 PS`), (c) `isAbsOrEscIntervening()` Lua sayısal `0` doğruluk tuzağına açık. **Hedef:** Tüm sürüş modlarında (`Race` dahil) tam rejenerasyon çalışır (`Level 4 Max: 2.65 m/s²`, `One-Pedal: 2.95 m/s²`, RWD sınır `0.24 g`, Race pedal regen payı `0.60` AWD / `0.38` RWD); yalnızca gerçek ABS/ESC/teker kayması korur. |
| **4** | **848xe Arka Kanat İç İçe Geçme** | 3 geometrik/kinematik hata doğrulandı: (a) Taşıyıcı ray (`evAeroWingCar`) frenlemede `0°` sabit kalırken kanat `46°` yatıp rayı deliyor, (b) orta kanat (`evAeroWingC`) DAE'ye gömülü `-CENTER_STOW_DROP` nedeniyle rotasyon sonrası `46°`'de yan kanatlarla kayıp (`18.7 mm` Y / `7.9 mm` Z) kesişiyor, (c) yan kanatçıklar (`evAeroWingFinL/R`) alttan içe katlıyken `90°→0°` açılışta `wing_L/R` gövdesinin içinden geçiyor. **Hedef:** Blender + Lua tarafında **0.000 mm** çakışma ile düzeltilir ve tam animasyon taramalı BVH öz-çakışma testi eklenir. |
| **5** | **Launch Control Aktif Kanat** | `etk800EvActiveAero.lua` şu an `evLaunchControl` durumunu hiç okumuyor. **Hedef:** Hazırlıkta (`evLaunchControl >= 1`) ve kalkışta (`3`) sokak aktif kanadı anında **Stage 3 tam geniş** açılır, maksimum hızlanma için düşük sürüklemeli açıya (`rPitchDeg = 7°`, difüzör `10°`, ön üst flapler düz `2°`) geçer; `kurzschluss_500` Track kanadı `DRS 0°` açar. Kalkış bitince Auto aeroya kesintisiz devreder. |
| **6** | **250 km/s Viraj Tutuşu** | Mevcut **vanilla lastikler korunur**. Şasi, aero dengesi (`~47–48%` Ön / `52–53%` Arka), weathervane yumuşatma, sokak aero-heave + bumpstop boşluğu, viraj demirleri (ARB), kamber/toe ve yüksek hız ESP/TV eşikleri optimize edilir. **Hedef:** 250 km/s'de **Sokak ~1.35–1.55 G**, **Yarış ~1.70–2.00 G**. |
| **7** | **Ön Motor %50 Güç Balansı** | Ön motorlar **%50 zayıflatılır** (`100 kW → 50 kW`, `250 → 125`, `200 → 100`, `500 → 250`; arka motorlara dokunulmaz → doğal **33/67** arka ağırlıklı balans). Mevcut tam güç motorlar uyumluluk için korunur; 6 sokak AWD konfigürasyonu yeni %50 ön motorlara geçirilir + Radial menüye canlı **EV Front Power Balance** eklenir. `kurzschluss_500`'ün `500 kW` düz hızlanması korunur, viraj içi ön aks balans desteği yazılım üzerinden uygulanır. |

---

## 2. Detaylı Dosya Bazlı Değişiklik Planı

### A. Ön Motor %50 Güç Balansı (Donanım + Yazılım)

#### 1. `src/vehicles/etk800/etk800_ev_motors.jbeam`
- Mevcut `etk800_ev_motor_F_100`, `etk800_ev_motor_F_250`, `etk800_ev_motor_F_dual_200`, `etk800_ev_motor_F_dual_500` ve `etk800_ev_motor_F_dual_track200` parçaları geriye dönük uyumluluk için korunur.
- Mevcut ön motor 3D meshlerini yeniden kullanan, tork eğrileri tam `0.50×` ölçekli ve `maxRPM`'de `0 Nm` kapanışlı 5 yeni parça eklenir:
  - `etk800_ev_motor_F_50` (`slotType: "etk800_ev_motor_F"`, `50 kW`, `106 Nm`, `maxRegenPower: 50`, `maxRegenTorque: 106`)
  - `etk800_ev_motor_F_125` (`slotType: "etk800_ev_motor_F"`, `125 kW`, `215 Nm`, `maxRegenPower: 110`, `maxRegenTorque: 195`)
  - `etk800_ev_motor_F_dual_100` (`slotType: "etk800_ev_motor_F_dual"`, `2×50 = 100 kW`, `2×106 Nm`, `maxRegenPower: 50`/motor)
  - `etk800_ev_motor_F_dual_250` (`slotType: "etk800_ev_motor_F_dual"`, `2×125 = 250 kW`, `2×215 Nm`, `maxRegenPower: 110`/motor)
  - `etk800_ev_motor_F_dual_track100` (`slotType: "etk800_ev_motor_F_dual"`, `2×50 = 100 kW`, `26,000 RPM`, `2×106 Nm`, garaj opsiyonu)

#### 2. Sokak AWD Konfigürasyonları (`.pc` + `info_*.json`) & `scripts/validate_mod.mjs`
6 sokak AWD konfigürasyonu yeni %50 ön motorlara geçirilir ve `info_*.json` `Power` / `Torque` alanları ile `scripts/validate_mod.mjs` içindeki `V1_CATALOG_SPECS` tablosu eşitlenir:
- `840xe_sedan_AWD.pc` / `info_840xe_sedan_AWD.json`: `etk800_ev_motor_F_50` + `R_100` (`204 PS`, `318 Nm`)
- `850xe_wagon_AWD.pc` / `info_850xe_wagon_AWD.json`: `etk800_ev_motor_F_50` + `R_100` (`204 PS`, `318 Nm`)
- `850xce_cross.pc` / `info_850xce_cross.json`: `etk800_ev_motor_F_50` + `R_100` (`204 PS`, `318 Nm`)
- `848xe_quad_400.pc` / `info_848xe_quad_400.json`: `etk800_ev_motor_F_dual_100` + `R_dual_200` (`408 PS`, `636 Nm`)
- `854e_police_eu.pc` / `info_854e_police_eu.json`: `etk800_ev_motor_F_125` + `R_250` (`510 PS`, `645 Nm`)
- `rennspecht_8eR_quad.pc` / `info_rennspecht_8eR_quad.json`: `etk800_ev_motor_F_dual_250` + `R_dual_500` (`1020 PS`, `1290 Nm`)
- `kurzschluss_500.pc`: `F_dual_track200 + R_dual_track300` (`500 kW` sınıf limiti) korunarak düz hızlanması bozulmaz; viraj içi ön aks güç dengelemesi yazılım üzerinden uygulanır.

#### 3. `src/lua/vehicle/controller/etk800EvDrive.lua` & `etk800EvDriveModes.lua`
- `etk800EvDrive.lua`: Ön aks için `frontPowerBalanceScale` (`0.0..1.0`, `Ctrl+R` üzerinde `serialize/deserialize` ile korunur) desteği eklenir; yalnızca `entry.axle == "F"` motorlarının `propCoef`'ini çarpar (arka motorlara ve rejenerasyona dokunmaz).
- `etk800EvDriveModes.lua`: AWD araçlarda QuickAccess Radial Menüsüne **"EV Front Power Balance"** alt menüsü (`100% Full`, `75% Sport`, `50% Rear-Bias`, `25% Drift-Bias`) eklenir. `kurzschluss_500` (`trackOnly`) üzerinde direksiyon açısı/yanal G arttıkça ön aks çekişini yumuşakça `%50–65` bandına çekip düz yolda tam `500 kW` veren akıllı viraj-ön-balans desteği uygulanır.

---

### B. Sokak Hava Süspansiyonu Yükseklik ve Çökme Kalibrasyonu

#### 1. `src/vehicles/etk800/etk800_ev_airsuspension.jbeam`
- Ağır EV bataryası ve arka motor yükünü stok ETK 800 yüksekliğinde taşımak için statik yay sertlikleri ve `precompressionRange` tabanları yükseltilir:
  - `etk800_ev_air_strut_F`: `beamSpring: 42000`, `precompressionRange: "$=0.132 + $airHeightOffset_F"`, `frontMinMm: -15`, `frontMaxMm: 55`
  - `etk800_ev_air_strut_F_xc`: `beamSpring: 38000`, `precompressionRange: "$=0.168 + $airHeightOffset_F"`, `frontMinMm: -15`, `frontMaxMm: 65`
  - `etk800_ev_air_strut_F_wide`: `beamSpring: 48000`, `precompressionRange: "$=0.118 + $airHeightOffset_F"`, `frontMinMm: -15`, `frontMaxMm: 55`
  - `etk800_ev_air_spring_R`: `beamSpring: 48000`, `precompressionRange: "$=0.152 + ($airHeightOffset_R * 0.92)"`, `rearMinMm: -15`, `rearMaxMm: 55`
  - `etk800_ev_air_spring_R_xc`: `beamSpring: 44000`, `precompressionRange: "$=0.178 + ($airHeightOffset_R * 0.92)"`, `rearMinMm: -15`, `rearMaxMm: 65`
  - `etk800_ev_air_spring_R_wide`: `beamSpring: 54000`, `precompressionRange: "$=0.138 + ($airHeightOffset_R * 0.92)"`, `rearMinMm: -15`, `rearMaxMm: 55`
- Ön strut ve arka amortisör `shortBoundRange` bumpstop eşikleri `0.068–0.072 m` (kademeli) ve `0.095–0.100 m` (sert stop) aralığına çekilir (`QA-07` kaldırım iniş testini koruyarak 250 km/s aero yükünde bumpstop'a vurma önlenir).

#### 2. `src/lua/vehicle/controller/etk800EvAirSuspension.lua`
- **Gerçek Aks Bazlı Ağırlık Hesabı (`computeAxleCornerForcesN`):** `50/50` varsayımı kaldırılır; tüm düğümlerin `nodeWeight` ve `posY` koordinatlarından ön/arka aks köşe yükleri tam hesaplanır.
- **Otomatik Yük Dengeleme (Self-Leveling):** Farklı gövde ve batarya ağırlıklarına sahip tüm sokak EV'leri (`840e` 1815 kg → `850xe` 2025 kg) için referans yük farkı (`axleLoadDeltaM`) otomatik dengelenir.
- **Güvenli Minimum Yükseklik Tabanı (Lastik Asla Gömülmez):**
  - `PRESETS.low.offsetMm = -15`, `PRESETS.high.offsetMm = +45` (`xcOffsetMm = +55`)
  - `PARK_KNEEL_MM = -12`
  - `MODE_HEIGHT_MM`: `comfort = +6`, `eco = 0`, `sport = -8`, `race = -12`, `gravel = +32`, `off = -10`
  - `MODE_HIGHWAY_DROP`: `comfort = -6`, `eco = -8`, `sport = -4`, `race = -3` (hepsi `minMm = -15` ile sınırlı)
  - `MODE_SPRING_MULT.comfort = 0.78` (eski `0.62` kaldırılır), `race = 2.05`
- **Sokak Aktif Aero-Heave Desteği:** `Sport`/`Race` modlarında `evAeroFrontForceKg` / `evAeroRearForceKg` değerine orantılı aktif yükseklik telafisi (en fazla `+22 mm`) ve yay sertleştirmesi (`+0.35×`) eklenir.
- `etk800_ev_track_suspension.jbeam` (`kurzschluss_500`) yüksekliğine **dokunulmaz**.
- Eski yama niteliğindeki `$airHeightOffset_R` değerleri (`850e`, `850xe`, `854e`, `850xce` `.pc` dosyalarında) self-leveling ile uyumlu olacak şekilde temizlenip oyun içi görsellerle ince ayarlanır.

---

### C. Motor Freni / Rejenerasyon Düzeltmesi (`-20 PS` Hatası)

#### `src/lua/vehicle/controller/etk800EvRegenBrake.lua`
1. **`getMotorWheelGearRatio(dev)` düzeltmesi:** Ters `wheelCum / devCum` (`0.1176` / `1.0`) hesabı kaldırılır; doğrudan BeamNG'nin doğru motor-tekerlek toplam oranı (`dev.cumulativeGearRatio`, örn. `8.5` / `8.0` / `9.6`) döndürülür.
2. **`Race` modu `%82` hız kısıtlamasının ve `%75` direksiyon kısıtlamasının kaldırılması:** `speedAttn` (`0.18`) ve `steerAttn` (`0.25`) satırları tamamen silinir; tüm sürüş modlarında (`Eco`..`Race`..`Track`) seçili regen seviyesi tam kapasiteyle çalışır.
3. **Güvenli ABS/ESC kontrolü:** `isAbsOrEscIntervening()` fonksiyonunda Lua sayısal `0`'ın `true` sayılmasına karşı tip güvenli kontrol (`val == true or (type(val) == "number" and val > 0.5)`) uygulanır.
4. **Kademe kalibrasyonu:**
   - `Off (0.00)` / `Auto (0.50..1.75)` / `Level 1 (0.70)` / `Level 2 (1.35)` / `Level 3 (2.05)` / `Level 4 Max (2.65 m/s² ≈ 0.27 g)` / `One-Pedal (2.95 m/s² ≈ 0.30 g)`.
   - RWD coast üst limiti `0.18 g → 0.24 g` (`2.35 m/s²`), `slipGuard` aralığı `0.06..0.14`.
   - Race modu fren pedalı regen payı `0.24 → 0.60` (AWD) / `0.38` (RWD).
5. `REG-06` (P/N'de sıfır tork/sürtünme) ve `100% SoC` kuralları korunur.

---

### D. 848xe / Sokak Aktif Arka Kanat 3D Geometri ve Kinematik Düzeltmesi

#### 1. `scripts/build_active_rear_aero_hq.py` & `scripts/assemble_active_aero_dae.py`
1. **Taşıyıcı Ray (`etk800_ev_wing_carriage_mesh`):** İkiz krom raylar (`Y = 2.015, 2.095`), CNC kirişi ve yan hidrolik silindirler kanat alt yüzeyinden net payla (`z_rail = zb_c - 0.015`) konumlandırılır; hem kapalı hem `46°` airbrake pozisyonunda kanat üst yüzeyinden **0.000 mm** taşma garantilenir.
2. **Orta Kanat (`etk800_ev_wing_C_mesh`):** `assemble_active_aero_dae.py` içinde `wing_C` tepe noktalarına önceden `-CENTER_STOW_DROP` gömülmesi kaldırılır; `wing_C`, `wing_L` ve `wing_R` ile **tam aynı düzlem ve `REAR_WING_PIVOT`** etrafında export edilir.
3. **Yan Kanatçıklar (`etk800_ev_wing_fin_L/R_mesh`):** Menteşe ekseni kanat ucunun dış-alt köşesine (`X = ±0.5435, Z = 0.9920`) taşınır; kanatçık kalınlığı (`7 mm`, yükseklik `≤ 145 mm` — `validate_mod.mjs` kapısı korunur) tamamen menteşe ekseninin dış tarafında kalır ve kanat altından dışarı doğru dolaşarak (`270° → 180° → 90° → 0°`) açılır → tüm animasyon boyunca `wing_L/R` ile **0.000 mm** temas.
4. **Tam Animasyon Taramalı BVH Öz-Çakışma Kapısı:** `assemble_active_aero_dae.py` içine kapalı + `Stage 1` + `Stage 2` + **Fin açılış taraması (`270°, 225°, 180°, 135°, 90°, 45°, 0°`)** + `Stage 3 (22°)` + `Stage 4 Airbrake (46°)` pozisyonlarının tamamında bileşenler arası BVH 0-çakışma kontrolü eklenir ve `src/vehicles/etk800/etk800_ev_active_aero.dae` Blender ile yeniden üretilir.

#### 2. `src/vehicles/etk800/etk800_ev_active_aero_R.jbeam` & `src/lua/vehicle/controller/etk800EvActiveAero.lua`
- Yeni `evAeroWingFinL/R` `baseTranslationGlobal` pivot koordinatları (`±0.5435, 2.05535, 0.9920`) JBeam ve Lua sabitlerinde eşitlenir.
- `applyRearProps()` içinde `evAeroWingCar` kanatla birlikte `pitchDeg` açısında döndürülür; `evAeroWingC` için `dzRear - (1.0 - state.rCenter) * REAR_CENTER_ELEV` uygulanır (`pitchDeg = 0°` kilitliyken).
- `rFinFoldDeg` başlangıç/kapalı açısı `270.0°` yapılır; `updateRearSequencing()` açılışta `270° → 0°` (`340°/s`) ve kapanışta `0° → 270°` dıştan-alta yönünde döndürülür.

---

### E. Launch Control Aktif Kanat Açılışı

#### `src/lua/vehicle/controller/etk800EvActiveAero.lua`
- `computeAdaptiveTargets(dt)` (Sokak Aktif Aero): `local launchState = electrics.values.evLaunchControl or 0` okunur; `Auto` aero modunda `launchState >= 1` iken düşük hız kapama kuralı (`speedKmh < 1.0`) devre dışı bırakılır, `state.autoMechStage = 3` ve `state.stageHoldTimer = 2.5` kilitlenir. Hedef pozisyon: arka kanat tam geniş + dik kanatçık (`rArmDeg = 86°`, `rSpread = 1`, `rCenter = 1`, `rFinUpright = true`), düşük sürüklemeli kalkış açısı (`rPitchDeg = 7.0°`, `rDiffDeg = 10°`), ön splitter tam açık (`fFwd = 1`, `fSpread = 1`, `fCenter = 1`, `fFinUpright = true`, üst flapler düz `2.0°`).
- `updateTrackAero(dt)` (`kurzschluss_500` Track Cup Wing): `Auto` modunda `launchState >= 1` iken düşük hız kuralı (`speedKmh < 5.0`) geçersiz kılınır; **DRS Tam Açık (`targetFlapDeg = 0.0°`, `drsActive = true`, `stageOut = 1`)** uygulanır ve kalkış sonrası Auto aeroya kesintisiz devreder.

---

### F. 250 km/s Yüksek Hız Viraj Tutuşu Optimizasyonu (Vanilla Lastikler Korunarak)

#### 1. `src/lua/vehicle/controller/etk800EvActiveAero.lua`
- **Ön/Arka Aero Dengesi (~47–48% Ön / 52–53% Arka):** Sokak `rearMinRatio` `1.20–1.24 → 1.04–1.08`; ön splitter + üst flap `claFront` verimi artırılır (tavan `~2.75`); ön flap `stabDump` eşiği yükseltilerek temiz virajda ön downforce kaybı önlenir. Track Aero (`kurzschluss_500`): `claFront = 3.25` (`2.95 + 0.30`), `claRearWing = 2.45`, `claRearDiff = 1.25`.
- **Weathervane Direnci Yumuşatması:** `finAlignCoef` (`0.42/0.58 → 0.18/0.24`) ve `vLatRear = vLat - yawAV * 1.15` (eski `2.0` yerine).

#### 2. `src/vehicles/etk800/etk800_ev_swaybars.jbeam`, `kurzschluss_500.pc`, `rennspecht_8eR_quad.pc`, `848xe_quad_400.pc`
- Sokak arka adaptif viraj demirleri sertleştirilir (`1101 → 1650` std, `1101 → 1850` wide; `race_agile` arka çarpanı `1.70`), ön geniş viraj demiri yumuşatılır (`5420 → 4900`).
- `kurzschluss_500.pc` (yüksekliğe dokunmadan): `$arb_spring_F: 52000`, `$arb_spring_R: 46000`, `$camber_FR: 0.972`, `$camber_RR: 0.984`, `$toe_FR: 0.9985`, `$toe_RR: 1.0005`.
- `rennspecht_8eR_quad.pc` & `848xe_quad_400.pc`: Sportif kamber/toe (`$camber_FR: 0.980`, `$camber_RR: 0.988`, `$toe_FR: 0.9990`, `$toe_RR: 1.0005`, `$caster_FR: 1.004`); `848xe_quad_400.pc` üzerinde **%100 vanilla** `tire_F/R_245_35_19_sport_plus` (`fullLoadCoef: 0.75`) kullanılır.

#### 3. `src/lua/vehicle/controller/etk800EvTractionTV.lua` & `src/lua/vehicle/controller/etk800EvDriveModes.lua`
- Bisiklet modeli yüksek hız parametreleri: `charSq = isRace and 0.00075 or 0.0012`, `maxLatG` tavanı Race `24.0 m/s²`, Street `18.5 m/s²`.
- Yüksek hız ESP eşiği tabanı: `effYawThresh` çarpan alt sınırı `0.25 → 0.55`, `effSlipThresh` alt sınırı `0.55 → 0.75`.
- Yüksek hız Torque Vectoring sürekliliği: `tvHighSpeedMin` artırılır (`sport: 0.32`, `race: 0.42`, `track_balanced: 0.46`, `track_corner: 0.54`), `tcsCornerTrimF` yumuşatılır (`0.045 → 0.020`).

---

### G. Dokümantasyon
- `CHANGELOG.md`: `[Unreleased]` bölümü altında tüm düzeltmeler ve doğrulama metrikleri özetlenir (`[1.0.0]` release formatı korunarak).

---

## 3. Doğrulama ve Kabul Planı

1. **Blender 3D Yeniden Üretim & Tam Animasyon BVH Kapısı:**
   - `blender.exe --background --python-exit-code 1 --python scripts/assemble_active_aero_dae.py` → `ACTIVE_AERO_DAE_OK`, `totalOverlaps=0` (Stowed + Stage 1/2/3 + Airbrake 46° + Fin Unfold `270°..0°` taraması dahil), `finHeightM <= 0.146`.
2. **Statik Mod Doğrulama & Kurulum:**
   - `node scripts/validate_mod.mjs` → **0 hata**.
   - `powershell -File scripts/install_mod.ps1 -Apply` (BeamNG kapalıyken).
3. **Mevcut QA Kabul Paketi:**
   - `powershell -File scripts/run_qa_acceptance.ps1` → `QA-05..QA-09` tümü `PASSED`, sıfır `beamng.log` Lua hatası.
4. **Oyun İçi Telemetri Doğrulaması (`smallgrid`):**
   - **Test A (10/10 Konfigürasyon Spawn + Kontrol + Yükseklik):** Tüm 10 konfigürasyonda `P→D`, direksiyon, gaz tepkisi, 0 hata ve `Auto/Low/High` aks yükseklikleri.
   - **Test B (180 km/s Motor Freni):** `840e` / `850e` / `850xe` (`Sport` & `Race`) `Level 4` / `One-Pedal` teker gücü (`-90` ile `-210 PS` bandı) ve yavaşlama (`m/s²`).
   - **Test C (Launch Control Aero):** `848xe_quad_400` Stage 3 (`rPitchDeg ≈ 7°`) ve `kurzschluss_500` DRS (`0°`) doğrulaması.
   - **Test D (250 km/s Yanal G):** `848xe_quad_400`, `rennspecht_8eR_quad` (`~1.35–1.55+ G`) ve `kurzschluss_500` (`~1.70–2.00+ G`).
5. **Görsel Kanıtlar (`< 2 MB`):**
   - `scripts/capture_ingame_screenshots.ps1` + kanat ara açılış kareleri (`225°, 180°, 90°, 0°`) + `46°` tam fren yakın çekimi + sokak süspansiyon (`840e`/`850e`/`850xe` `Auto`/`Low`/`High`) yan profil görselleri doğrudan incelenir; gerekiyorsa `scripts/capture_config_thumbnails.ps1` ile showroom kapak fotoğrafları güncellenir.
