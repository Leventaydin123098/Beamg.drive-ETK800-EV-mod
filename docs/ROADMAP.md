# ETK 800-Series EV Modu — 20 Aşamalı Geliştirme Yol Haritası (`ROADMAP.md`)

**Tarih:** 28 Kasım 2026 (`v1.0.0` Yayın Hazır)  
**Güncel Konum:** **`V1_RELEASE_PLAN.md` Aşama 1–6 Tamamlandı** — `v1.0.0` paketi (`dist/etk800_ev_v1.0.0.zip`) ve `QA-05..09` doğrulandı. Sıradaki havuz: **Aşama 20 (v2 Genişleme Paketi)**.

---

## Faz A — Temel Kurulum, Karar Kilitleme & Mimari Keşif

- **Aşama 00 — Kapsam Kilitleme, Çelişki Çözümü & Açık Kararlar** `[TAMAMLANDI]`
  - Çelişkilerin çözümü (`840e_central_retrofit` iptali, `UI-01/02` kadran kilidi, `UI-03` iptali, Point Turn tek kokpit tetikleyicisi, `REG-08` onayı).
  - `100 kW` + `250 kW` yol motoru ailesi, 10 `.pc` araç, asfalt odaklı sürüş modları ve **`BAT-01..08`** (Seçenek A: `etk800_fueltank` tek yuvada `40/65/85/105 kWh` × 2 kimya `Li-Ion` / `ETK Solid-State`, `250 Wh/L` + düğüm kütle dağıtımı) kilitlendi.
- **Aşama 01 — Proje İskeleti, Mühendislik Kuralları & Kurulum/Doğrulama Altyapısı** `[TAMAMLANDI]`
  - Salt okunur vanilla kuralı (`QA-02`), UTF-8 BOM'suz standart (`QA-01`), `RULES.md`, `KURULACAKLAR.md` ve `docs/` dokümantasyon seti (`QA-12`), Kural P15 kişisel ayar izolasyonu (`CFG-08`), otomatik yerel doğrulayıcı (`scripts/validate_mod.mjs`, `QA-03`) ve yedekli/SHA-256 kurulum betiği (`scripts/install_mod.ps1`, `QA-11`).
- **Aşama 02 — ETK 800 Şasi Ölçümü, Yuva Haritası & İzolasyon Tasarımı** `[TAMAMLANDI]`
  - Sedan (`CFG-01`), Wagon (`CFG-02`), Widebody (`CFG-03`) ve XC (`CFG-04`) düğüm/yuva haritalama (`0 / 40` yapısal montaj farkı, `etk800_reference_snapshot.json`); `etk_engine` ortak yuva izolasyonu (`PWR-13`), boş şaft/egzoz temizliği (`EAX-08`), `wheel_5lug` porya & `rdiff`/`fdiff` sözleşmesi (`BRK-01`) ve tam süspansiyon sıkışmasında boşluk zarfı (`BAT-12`) `docs/ETK800_CHASSIS_AND_SLOTS.md` içinde belgelendi, `validate_mod.mjs` otomatik korumaları eklendi.

## Faz B — Enerji & Temel E-Aks Yürür Aksam (İlk Çalışan EV)

- **Aşama 03 — Batarya Paketleri, Kütle Dağıtımı, Harita Şarjı & Yardımcı Sistemler** `[TAMAMLANDI]`
  - Seçenek A (`40/65/85/105 kWh` × `Li-Ion`/`ETK Solid-State` = 8 batarya parçası `etk800_ev_batteries.jbeam`), `BAT-08` düğüm kütleleri, Tuning `% SoC` kaydırıcısı (`BAT-09`), harita EV şarj uyumu (`THM-04`), elektrikli yardımcı yük (`THM-07`) ve `docs/ETK800_BATTERY_RATINGS.md` oluşturuldu.
- **Aşama 04 — Temel E-Aks Çekirdeği: Arka Tek Motor RWD (MVP Yürüyen Araç)** `[TAMAMLANDI]`
  - `100 kW` & `250 kW` motorlar (`etk800_ev_motors.jbeam`), 1-vites redüksiyon (`EAX-01`), ayarlanabilir son dişli (`EAX-03`), arka tek e-aks (`etk800_ev_eaxle_R.jbeam` + Open/LSD/Active-LSD/Welded diff `EAX-05` + güçlendirilmiş yarım şaftlar `EAX-10`), `etk800_ev_frontbay.jbeam` (`EAX-08`/`PWR-13`), dinamik motor keşfi + park sıfır tork (`etk800EvDrive.lua`).
- **Aşama 05 — Çoklu E-Aks Mimarisi (Ön E-Aks, Dual AWD, Arka Çift, Tri-Motor & Quad-Motor)** `[TAMAMLANDI]`
  - Ön Single & Dual e-akslar (`etk800_ev_eaxle_F.jbeam`), arka bağımsız L/R Dual e-aks (`EAX-06`), Tri & Quad (`PWR-05/06`), yazılımsal ön ayırıcı (`EAX-04`), Widebody şaft/slot uyumu (`CFG-03`) ve 4 referans `.pc` + `info_*.json` (`840e_sedan_RWD`, `850e_wagon_RWD`, `840xe_sedan_AWD`, `rennspecht_8eR_quad`) eklendi.

## Faz C — Rejenerasyon, Sürüş Modları, Çekiş & Tork Yönlendirme

- **Aşama 06 — Rejenerasyon, Tek Pedal Sürüş, Harmanlanmış Fren & Radial Menü** `[TAMAMLANDI]`
  - Radial Menü'de tek kontrol (`Off → Auto → 1..4 → Tek Pedal 0 km/s + Auto-Hold`, `REG-01`, `REG-02`), ABS kesintili harmanlanmış fren (`REG-03`), P09 eğrisiz pedal + mod ivme çarpanı (`REG-04`), güçlü rejende fren lambası (`REG-08`), stok mesh'li EV fren balatası & renkli kaliper (`BRK-06` — `etk800_ev_brakes.jbeam`) ve tuş atamaları (`UI-10` — `input_actions_etk800_ev.json`) tamamlandı.
- **Aşama 07 — Sürüş Modları, ETK DSE Entegrasyonu, Launch Control & Kural P08** `[TAMAMLANDI]`
  - Asfalt/kötü hava odaklı `Eco (130 km/s)` (`DRV-13`), `Comfort`, `Wet/Snow`, `Sport`, `Sport+/Race`, `Drift` (`DRV-03`), `Off` (+ XC `Gravel/Off-Road`, `DRV-01/02`); seçili spor modlarda fren+gaz 2 sn Launch Control (`DRV-10`); adaptif amortisör (`SUS-07`), adaptif swaybar (`SUS-08` — `etk800_ev_swaybars.jbeam`), adaptif EPS (`SUS-10`) ve `P08` reset mod hafızası (`DRV-12` — `etk800_ev_dse.jbeam`, `etk800EvDriveModes.lua`) tamamlandı.
- **Aşama 08 — Motor Bazlı Patinaj Kontrolü (Per-Motor EV TCS) & EV ESP / Yaw Kontrolü** `[TAMAMLANDI]`
  - Motor-teker eşleştirme ile milisaniye hızında (`updateFixedStep` 100 Hz) kayan motoru kısan EV TCS (`DRV-05`) ve EV DSE uyumlu yaw/stabilite & teker fren müdahaleli EV ESP (`DRV-06` — `etk800EvTractionTV.lua`) tamamlandı.
- **Aşama 09 — Aktif Torque Vectoring (TV), Merkez Direksiyon Koruması & Point Turn** `[TAMAMLANDI]`
  - Dual/Tri/Quad düzenlerde seçilebilir TV profilleri (`Off / Street / Sport / Race / Drift`, `DRV-07`), `|steer| <= 0.035` merkez direksiyonda sıfır sağ/sol tork farkı garantisi (`DRV-08`), 4 motorlu araçta dururken açılıp 30 sn hareketsizlikte kapanan tek kabin içi tetikleyicili Point Turn (`DRV-09`) ve `848xe_quad_400` (`4×100 kW`, eski adıyla `848xe_quad_800`) eklendi.

## Faz D — Havalı Süspansiyon, Termal Sistem & Ses

- **Aşama 10 — EV Adaptif Havalı Süspansiyon, Seviyeleme & Rampa Dayanıklılığı** `[TAMAMLANDI]`
  - Std/Wide/XC kabin yükseklik kontrolü (`SUS-01`), sol/sağ devre & arka yük seviyeleme (`SUS-02`, `THM-08`), otoyol alçaltma (`SUS-03`), moda bağlı burun kaldırma (`SUS-04`), park alçaltma (`SUS-05`), Spor/Yarış anti-squat/anti-dive (`SUS-11`), `Ctrl+R` vs. yeni araç yükseklik hafızası (`SUS-06`) ve rampa inişi dayanıklılığı (`SUS-12` — `etk800_ev_airsuspension.jbeam`, `etk800EvAirSuspension.lua`) tamamlandı.
- **Aşama 11 — Termal Yönetim (Motor/İnvertör Derating & Radyatörlü Batarya Soğutma)** `[TAMAMLANDI]`
  - Motor/invertör/batarya termal güç kısıtlaması (`THM-01`), `etk800_radiator` seçeneklerine bağlı 3 kademeli EV batarya sıvı soğutma döngüsü (`THM-02` — `etk800_ev_radiators.jbeam`) ve römork çekme termal/menzil/arka seviyeleme eşgüdümü (`THM-08` — `etk800EvThermals.lua`) tamamlandı.
- **Aşama 12 — Ses Tasarımı & Kabin Akustiği (EV Whine, AVAS & Sistem Sesleri)** `[TAMAMLANDI]`
  - Ön/arka EV motor & invertör harmonik ayrımı (`SND-01`, `etk800_ev_motors.jbeam`), `<30 km/s` AVAS & geri vites uyarısı (`SND-02`), HV kontaktor açılış/kapanış + onay tonları (`SND-05` — `etk800EvSound.lua`) ve sessiz EV kabin NVH dengesi (`SND-06`) tamamlandı.
- **Aşama 13 — Kokpit Ekranları & Gösterge Temaları** `[TAMAMLANDI]`
  - `gauges_screen` dijital kadranının EV verilerine (`kW`/rejen dairesel yay, `% SoC`, canlı menzil, `P/R/N/D/B`, rozetler) uyarlanması (`UI-01` — `etk800_ev_gauges.jbeam`, `gauges_screen/etk800_ev_gauges.*`) ve sürüş moduna göre tema/renk değişimi (`UI-02`) tamamlandı; stok otomatik vites kolu ve `gauges_screen.html` korundu.

## Faz E — 3D Modelleme (Blender → DAE)

- **Aşama 14 — 3D Modelleme I: Dış Aerodinamik Parçalar (Ön Izgara, Difüzörler & Alt Koruma)** `[TAMAMLANDI]`
  - Kapalı EV ön ızgara (`EXT-01` — `etk800_ev_grille_F.jbeam`), egzozsuz Standart/ttSport/Widebody arka difüzörler (`EXT-02` — `etk800_ev_diffuser_R.jbeam`), düz batarya alt koruması (`EXT-03` — `etk800_ev_undertray.jbeam`), custom PBR malzemeler (`etk800_ev_parts.materials.json`), `etk800_ev_exterior.dae` (`21` mesh) ve çok düğümlü flexbody + DAE XML zincir doğrulaması (`EXT-10`).
- **Aşama 15 — 3D Modelleme II: E-Aks, Batarya, HV Kablolar & Kullanılabilir Ön Bagaj (Frunk)** `[TAMAMLANDI]`
  - E-aks (`F/R` Single/Dual), `200/450 kW` motorlar, `40/65/85/105 kWh` batarya kasaları, ön HV PDU/invertör ve turuncu HV kabloları (`EXT-08` — `etk800_ev_drivetrain.dae`, `18` mesh); Kariyer `cargo_load_box_S_frunk` uyumlu 3D Frunk (`EXT-09` — `etk800_ev_frunk.jbeam`); DAE malzeme/doku ve sıkışma boşluk kontrolü (`EXT-10`, `BAT-12`).

## Faz F — v1.0.0 Yayın Hazırlığı (`docs/V1_RELEASE_PLAN.md` Aşama 1–6)

- **Aşama 1 — Yazar (`Lev00`), Lore Uyumlu Adlandırma, `[TEST]` Slider Temizliği & Doküman Senkronu** `[TAMAMLANDI]`
  - Tüm JBeam/DAE dosyalarında `"authors": "Lev00"`, `CATL`/`Panamera`/`FIA`/`GT3` → `ETK Solid-State`/`ETK 3-Stage Flush Active Wing`/`Race Rain Light`/`Track Cup` dönüşümü, `[TEST]` aero ölçek sliderlarının kaldırılması, `848xe_quad_800` → `848xe_quad_400` yeniden adlandırması, `docs/*` senkronizasyonu ve `validate_mod.mjs` Aşama 1 kuralları.
- **Aşama 2 — Çift DSE, Havalı Süspansiyon, Rejen & Kokpit Güncellemesi** `[TAMAMLANDI]`
  - 6 modlu Street DSE (`etk800_ev_DSE`) + 4 modlu Track DSE (`etk800_ev_DSE_track` + `etk800_ev_dse_power_limiter`), 3 ön ayarlı Street Air + manuel Nose Lift + lastik yüksekliği ofseti (`$airHeightOffset_F/R`) + `staticCompM` düzeltmesi, ivme-kalibreli rejen (`etk800EvRegenBrake.lua`), aktif aero osilasyon düzeltmesi ve `LIMIT` kokpit göstergesi.
- **Aşama 3 — 3D Geometri & Malzeme Cilası (Blender BVHTree Sıfır Çakışma)** `[TAMAMLANDI]`
  - Bataryalar, e-aks/motor flanşları, ön invertör, frunk, Track S-Duct, aktif arka kanat `1.2 mm` kapak boşluğu / `145 mm` endplate ve Kurzschluss splitter parlaması düzeltmeleri + otomatik `BVHTree` sıfır çakışma kapısı.
- **Aşama 4 — 10 Resmî Konfigürasyon Kataloğu & `info_*.json` Tamamlama** `[TAMAMLANDI]`
  - `850xe_wagon_AWD`, `850xce_cross`, `858e_drift_EV` (Widebody Wagon), `854e_police_eu` oluşturuldu; mevcut 6 konfigürasyon EU plaka/stop politikası ve tam Official Repo `info_*.json` meta verileriyle cilalandı; `validate_mod.mjs` 10-konfig parite kontrolleri eklendi.
- **Aşama 5 — Tam Doğrulama, Kurulum & Showroom Önizleme Çekimleri** `[TAMAMLANDI]`
  - `node scripts/validate_mod.mjs`, `scripts/install_mod.ps1 -Apply` SHA-256 kurulumu ve 10 adet `800×448` resmi önizleme fotoğrafı + görsel denetim.
- **Aşama 6 — Saha Kabul Testleri (`QA-05..09`), `CHANGELOG.md` & `dist/etk800_ev_v1.0.0.zip` Paketleme** `[TAMAMLANDI]`
  - `scripts/run_qa_acceptance.ps1` (`QA-05..09` `5/5` geçer), `docs/RELEASE_NOTES_v1.0.0.md`, `CHANGELOG.md` `[1.0.0]`, `validate_mod.mjs --release` ve `scripts/package_release_zip.ps1` (`dist/etk800_ev_v1.0.0.zip`).

## İleri Sürüm Havuzu (`Şu an değil`)

- **Aşama 20 — v2 Genişleme Paketi (`14` Özellik + `850e_drag_ludicrous`)**
  - `SUS-09` (4WS), `BRK-07` (EPB), `REG-07` (Creep), `EAX-07` (e-Shift), `UI-04/05/08` (UI App/uyarılar/ambiyans), `SND-03` (IconicSounds), `EXT-04/05/06/07/11` (aktif kanat/panjur/şarj kapağı/rozet/kaplamalar), `PWR-07` (hub motor) ve `850e_drag_ludicrous`.
