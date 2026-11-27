# ETK 800 Kurzschluss 500 — 500 kW Pist Prototipi Mühendislik Planı (`KURZSCHLUSS_500_PLAN.md`)

**Proje:** `etk800_ev` (BeamNG.drive ETK 800-Series EV Modu)  
**Hedef Konfigürasyon:** `ETK 800 Kurzschluss 500` (*"Kısa Devre 500"*) — `kurzschluss_500.pc` / `info_kurzschluss_500.json`  
**Sınıf Limiti:** Sadece Pist — Kombine `500 kW` (`680 PS`) Regülasyon Sınırlı Quad-Motor AWD Prototip  
**Tarih:** 23 Kasım 2026

---

## Mimari Kararlar
1. **Özgün Pist Kimliği (`ETK 800 Kurzschluss 500`):** Mevcut sokak/turismo EV konfigürasyonlarından tamamen ayrı, yalnızca pist odaklı bir yarış şubesi olarak tasarlanır (`src/` içindeki tüm sokak parçaları, bataryalar ve `.pc` dosyaları %100 korunur).
2. **40/60 Aksiyel-Akılı Quad Motorlar + Analitik `500 kW` Sınırlayıcı:**
   - Ön aks: `2 × 100 kW` (`200 kW`, `26.000 RPM`, yüksek frenleme rejenerasyonu `135 kW / 230 Nm` per motor).
   - Arka aks: `2 × 150 kW` (`300 kW`, `26.000 RPM`, düşük ataletli aksiyel-akılı karakter).
   - Fizik adımı (2000 Hz `updateFixedStep`): Tüm aktif motorların anlık RPM ve tork eğrisinden ileri-beslemeli (`feed-forward`) kombine çıkış gücü hesaplanır; toplam güç `500.0 kW` sınırını aşacağı anda tüm motorlar orantılı ölçeklenerek regülasyon tavanına kilitlenir.
3. **Saf Pist DSE (`etk800_ev_DSE_track`):**
   - `Eco`, `Comfort`, `Wet/Snow`, `Sport`, `Drift`, `Gravel/Off-Road`, `ESC/TCS Off` sokak modları ve `Point Turn` / `Front Decouple` **yoktur**.
   - Yalnızca 3 pist haritası bulunur: **`TRACK: ATTACK`**, **`TRACK: QUALI`**, **`TRACK: RAW`** (ek olarak `80 km/h` **Pit Hız Limitleyici**).
4. **Pist Süspansiyon Mimarisi (Aşama 2):**
   - Garajdan yüksekliği, rake'i, yay oranını ve yavaş/hızlı sıkışma-geri sekme sönümlemesini ayarlanabilir pist havalı süspansiyonu (`Auto Nose Lift` ve `Park Kneel` kapalı).
   - 4 pist pnömatik ön ayarı (`TRACK`, `AERO DROP`, `KERB`, `PIT JACK`) ve canlı seçilebilir `PURE PNEUMATIC` vs `ACTIVE TRACK PLATFORM` (aero-heave / anti-dive / anti-squat).
5. **Özel 3D Pist Aerodinamiği & Kokpit (Aşama 3):**
   - Blender 5.2 COLLADA `1.4.1` ile swan-neck Track Cup aktif DRS+Airbrake arka kanat, çift katmanlı canard'lı uzatılmış pist splitter, 5 kanallı Ground-Effect Venturi difüzör + Race Rain Light merkezi arka ışık, frunk iptalli karbon S-Duct ön bölme ve pist dijital kokpiti.
6. **Final Pist Aracı & Kurulum (Aşama 4):**
   - Çıplak yarış kabini, tam takla kafesi (rollcage), tek yarış koltuğu, karbon tavan, yarış kaputu, quick-ratio widebody direksiyon ve `19×10` yarış slick lastiklerle kalibre edilmiş `kurzschluss_500.pc` + `install_mod.ps1 -Apply` SHA-256 doğrulamalı kurulum ve oyun içi `smallgrid` görsel test.

---

## 4 Aşamalı Uygulama Yol Haritası

### Aşama 1 — 500 kW Pist Aktarma Organları, Batarya, Termal & Saf Pist DSE *(Tamamlandı)*
- [x] `docs/KURZSCHLUSS_500_PLAN.md` mühendislik planının oluşturulması
- [x] `etk800_ev_motors.jbeam`: `etk800_ev_motor_F_dual_track200` (`2×100 kW`, `26.000 RPM`) ve `etk800_ev_motor_R_dual_track300` (`2×150 kW`, `26.000 RPM`) aksiyel-akılı pist motorları
- [x] `etk800_ev_eaxle_F.jbeam` & `etk800_ev_eaxle_R.jbeam`: `etk800_ev_eaxle_F_dual_track`, `etk800_ev_eaxle_R_dual_track` magnezyum çift e-akslar + `9.60:1` redüksiyon + `etk800_ev_halfshafts_{F,R}_dual_track` billet yarım şaftlar
- [x] `etk800_ev_batteries.jbeam`: `etk800_ev_battery_55_track` (`55 kWh`, `148 kg` silikon-anot alt taban batarya)
- [x] `etk800_ev_radiators.jbeam` & `etk800EvThermals.lua`: `etk800_ev_radiator_track` (`Cryo-Chiller` çift geçişli radyatör) + `track_silicon` düşük iç direnç ve pist motor termal ölçeklemesi
- [x] `etk800EvDrive.lua`: 2000 Hz ileri-beslemeli analitik `500 kW` kombine güç sınırlayıcı (`setCombinedPowerLimitKw`) + telemetri yayını (`evPowerLimitKw`, `evPowerLimited`)
- [x] `etk800_ev_dse.jbeam` (`etk800_ev_DSE_track` — tek kabin tetikleyici kuralı gereği `triggers2` olmadan) + `etk800EvDriveModes.lua` (`trackOnly`, yalnızca `TRACK: ATTACK` / `TRACK: QUALI` / `TRACK: RAW`, `80 km/h` Pit Limitleyici) + `etk800EvTractionTV.lua` / `etk800EvRegenBrake.lua` / `etk800EvActiveAero.lua` / `etk800EvAirSuspension.lua` / `input_actions_etk800_ev.json` uyumu
- [x] `validate_mod.mjs` doğrulaması ve `install_mod.ps1` Dry-Run kontrolü

### Aşama 2 — Saf Pist Ayarlanabilir Havalı Süspansiyon, Blade Swaybar & Pist Karbon-Seramik Frenler *(Tamamlandı)*
- [x] `etk800_ev_track_suspension.jbeam` (`etk800_ev_air_strut_F_wide_track`, `etk800_ev_air_strut_F_track`, `etk800_ev_air_spring_R_wide_track`, `etk800_ev_air_spring_R_track`, `etk800_ev_air_shock_R_wide_track`, `etk800_ev_air_shock_R_track`) & `etk800EvAirSuspension.lua` Track-Air modu (`Park Kneel` ve `Auto Nose Lift` kapalı; garajdan yükseklik/rake/yay/4-yönlü yavaş-hızlı sönümleme; `TRACK / AERO DROP / KERB / PIT JACK` pnömatik ön ayarları; canlı değiştirilebilir `PURE PNEUMATIC` vs `ACTIVE TRACK PLATFORM`) + `input_actions_etk800_ev.json` (`etk800_ev_air_preset_cycle`, `etk800_ev_track_platform_toggle`) & `etk800_ev_gauges.js` gösterge etiketi
- [x] `etk800_ev_swaybars.jbeam`: Ayarlanabilir 1–5 kademeli blade viraj demirleri (`etk800_ev_swaybar_F_wide_blade`, `etk800_ev_swaybar_R_wide_blade`, `etk800_ev_swaybar_F_blade`, `etk800_ev_swaybar_R_blade`) ve canlı kokpit/QuickAccess kliker kontrolü
- [x] `etk800_ev_brakes.jbeam`: `400/380 mm` ayarlanabilir `$brakebias` denge çubuklu pist karbon-seramik frenleri (`etk800_ev_brake_F_track`, `etk800_ev_brake_R_track`, `etk800_ev_brakepad_F_track`, `etk800_ev_brakepad_R_track`)

### Aşama 3 — Blender 5.2 Özel 3D Pist Aerodinamiği & Pist Kokpiti *(Tamamlandı)*
- [x] `scripts/build_track_aero_dae.py` & `etk800_ev_track_aero.dae` + `etk800_ev_track_aero.jbeam`: Swan-neck Track Cup aktif DRS+Airbrake arka kanat (`etk800_ev_wing_R_track_cup`), 4 turnbuckle çubuklu ve çift katmanlı canard'lı ön pist splitter (`etk800_ev_splitter_F_track`), 5 kanallı Ground-Effect Venturi difüzör + Race Rain Light merkezi arka ışık (`etk800_ev_diffuser_R_wide_track`, `etk800_ev_diffuser_R_track`, `etk800_ev_rain_light`/`_on` PBR) ve `etk800EvActiveAero.lua` 2000 Hz track aero kinematik/kuvvet kontrolü
- [x] `etk800_ev_frontbay.jbeam` (`etk800_ev_track_frontbay`): Frunk iptalli karbon S-Duct ön ısı tahliye bölmesi ve karbon korumalı HV PDU (`etk800_ev_track_sduct_mesh`)
- [x] `etk800_ev_gauges.jbeam` (`etk800_ev_gauges_track_metric`) & `gauges_screen/etk800_ev_gauges.{html,css,js}`: Pist dijital kokpit modu (`0–500 kW` limit barı + cap uyarısı, canlı downforce kg, `DRS`/`BRK`/`FLAP`, `80 km/h` Pit Limiter uyarısı, F/R yükseklik/rake mm & Blade ARB göstergesi)

### Aşama 4 — Final `kurzschluss_500.pc`, Kapsamlı Doğrulama & Oyun İçi Kurulum *(Tamamlandı)*
- [x] `kurzschluss_500.pc` & `info_kurzschluss_500.json` (çıplak kabin, rollcage, tek yarış koltuğu, karbon tavan, race hood, quick-ratio widebody direksiyon, `19×10` yarış slick lastikler, tam pist geometri/rake/bias kalibrasyonu)
- [x] `validate_mod.mjs` pist kuralları (`validateTrackPrototypeContracts`) ile güncelleme
- [x] `install_mod.ps1 -Apply` ile `64` dosya SHA-256 doğrulamalı kurulum, `kurzschluss_500.jpg` (`showroom_v2_lighting_simple`) oyun içi spawn & önizleme doğrulaması ve `KURULACAKLAR.md` / `PROJECT_STATE.md` güncellemesi (`smallgrid` otomatik çoklu kare çekim görevi kullanıcı isteğiyle iptal edilip temizlendi)
