# Graph Report - etk800_ev  (2026-11-28)

## Corpus Check
- 72 files · ~138,561 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 61 file(s) not represented in the graph (top: .jbeam 19, .dae 10, .pc 10)
- WARNING: 61 of 225 files seen (27%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 818 nodes · 1635 edges · 49 communities (40 shown, 9 thin omitted)
- Extraction: 97% EXTRACTED · 3% INFERRED · 0% AMBIGUOUS · INFERRED: 45 edges (avg confidence: 0.93)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `fcf4d0f1`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- build_track_aero_dae.py
- main
- build_active_rear_aero_hq.py
- build_rear_eaxle_hq.py
- etk800EvAirSuspension.lua
- validate_mod.mjs
- etk800EvRegenBrake.lua
- etk800EvActiveAero.lua
- generate_feature_excel.mjs
- etk800EvDriveModes.lua
- etk800EvTractionTV.lua
- etk800EvDrive.lua
- os
- etk800EvThermals.lua
- main
- package.json
- capture_ingame_screenshots.ps1
- etk800EvSound.lua
- capture_config_thumbnails.ps1
- etk800_ev_gauges.js
- build_ev_3d_assets.py
- load_vanilla_meshes
- bm_add_box
- bm_add_prism_x
- ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`)
- SurfacePredictor
- 2. Locked Technical Specifications (Workstreams 1–8)
- Kilitlenmiş Mimari Kararlar (`D01` – `D13`)
- Key Features
- 3. Tüm Maddelerin ID Bazlı Nihai Listesi
- ETK 800 Şasi Ölçümü, Master Yuva Haritası & İzolasyon Tasarımı (`ETK800_CHASSIS_AND_SLOTS.md`)
- ETK 800-Series EV Modu — 20 Aşamalı Geliştirme Yol Haritası (`ROADMAP.md`)
- Güvenli Kurulum ve Geri Alma Prosedürü (`INSTALL_PROCEDURE.md`)
- ETK 800 EV — Front E-Axle External Modeling Handoff & Prompt
- ETK 800 EV — Batarya Kapasiteleri, Kütle Dağıtımı ve Enerji Referansı (`ETK800_BATTERY_RATINGS.md`)
- Kurulacaklar Kuyruğu (`KURULACAKLAR.md` — Kural 11)
- build_active_front_aero_hq.py
- fix_front_eaxle_hq.py
- export_front_axle_handoff.py
- _add_bumper_corner_extensions
- create_mesh_object
- build_std_closed_grille

## God Nodes (most connected - your core abstractions)
1. `bm_add_box()` - 34 edges
2. `main()` - 31 edges
3. `main()` - 23 edges
4. `main()` - 23 edges
5. `main()` - 22 edges
6. `main()` - 21 edges
7. `3. Lua Kontrolcüleri (`lua/vehicle/controller/`)` - 19 edges
8. `finalize_mesh_obj()` - 18 edges
9. `runValidation()` - 18 edges
10. `main()` - 16 edges

## Surprising Connections (you probably didn't know these)
- `Workstream 3 — Street Air Suspension Overhaul` --references--> `discoverBeams()`  [INFERRED]
  docs/V1_RELEASE_PLAN.md → src/lua/vehicle/controller/etk800EvAirSuspension.lua
- `Changed` --references--> `applyDistributedForce()`  [INFERRED]
  CHANGELOG.md → src/lua/vehicle/controller/etk800EvActiveAero.lua
- `3. Lua Kontrolcüleri (`lua/vehicle/controller/`)` --references--> `cycleTvProfile()`  [INFERRED]
  docs/INTERFACES.md → src/lua/vehicle/controller/etk800EvTractionTV.lua
- `3. Lua Kontrolcüleri (`lua/vehicle/controller/`)` --references--> `togglePointTurn()`  [INFERRED]
  docs/INTERFACES.md → src/lua/vehicle/controller/etk800EvTractionTV.lua
- `2. `src/lua/vehicle/controller/etk800EvAirSuspension.lua`` --references--> `computeAxleCornerForcesN()`  [INFERRED]
  docs/IMPLEMENTATION_PLAN_v1.1.0.md → src/lua/vehicle/controller/etk800EvAirSuspension.lua

## Import Cycles
- None detected.

## Communities (49 total, 9 thin omitted)

### Community 0 - "build_track_aero_dae.py"
Cohesion: 0.15
Nodes (14): add_hydraulic_cylinder(), _interp_curve(), _add_canard_winglet(), add_lofted_grid_solid(), _build_track_diffuser(), build_track_splitter(), build_track_wing_base(), wing_span_coords() (+6 more)

### Community 1 - "main"
Cohesion: 0.23
Nodes (9): generate_base_ev_dae(), render_drivetrain_previews(), clear_scene(), ensure_materials(), import_vanilla_preview_meshes(), load_vanilla_meshes(), main(), render_preview() (+1 more)

### Community 2 - "build_active_rear_aero_hq.py"
Cohesion: 0.09
Nodes (33): build_rear_4bar_arm_pair(), add_beam_strut(), add_hex_bolt(), add_rounded_bay_polygon(), _barycentric_uv(), blade_airfoil_section(), build_4bar_arms_mesh(), build_rear_car_context() (+25 more)

### Community 3 - "build_rear_eaxle_hq.py"
Cohesion: 0.08
Nodes (30): write_png_rgba(), write_png_rgba(), add_rear_diff_and_inverter(), bm_add_chamfered_box_z(), bm_add_cv_stub(), ring_x(), bm_add_finned_motor_barrel(), bm_add_hex_bolt() (+22 more)

### Community 4 - "etk800EvAirSuspension.lua"
Cohesion: 0.08
Nodes (54): Changed, 1. Adlandırma ve İzolasyon Kuralları (`PWR-13`, `BRK-01`), 2. Kesinleşmiş Yuva (Slot) & Düğüm Sözleşmesi, 3. Lua Kontrolcüleri (`lua/vehicle/controller/`), 4. Kokpit Ekranları & Girdi Sözleşmesi, ETK 800 EV — Teknik Arayüz ve Sözleşme Kaydı (`INTERFACES.md`), activePresetOrder(), activePresetTable() (+46 more)

### Community 5 - "validate_mod.mjs"
Cohesion: 0.07
Nodes (44): Devir ve Oturum Durumu (`HANDOFF.md`), Faz C Teslimatı (Aşama 06–09 + Oyun İçi Test Hotfix'i), Faz D Teslimatı (Aşama 10–13 + Revizyon 2), Faz E Teslimatı (Aşama 14 & 15), v1.0.0 Yayın Teslimatı (Aşama 1–6 / Workstream 1–8), Aşama 4 — Final `kurzschluss_500.pc`, Kapsamlı Doğrulama & Oyun İçi Kurulum *(Tamamlandı)*, Doğrulama ve Kanıt Kaydı, Mevcut Aşama Özeti (+36 more)

### Community 6 - "etk800EvRegenBrake.lua"
Cohesion: 0.06
Nodes (48): Fixed, ETK 800 Geliştirme Arızaları, Hata Takibi ve Önleyici Çözümler (`BUG_TRACKER_AND_SOLUTIONS.md`), Önleyici Kayıt (Percheron Ders #1–#8 → ETK 800 Kontrolleri), 1. Onaylanan Tasarım Kararları Özeti, 1. `src/lua/vehicle/controller/etk800EvActiveAero.lua`, 1. `src/vehicles/etk800/etk800_ev_airsuspension.jbeam`, 1. `src/vehicles/etk800/etk800_ev_motors.jbeam` (+40 more)

### Community 7 - "etk800EvActiveAero.lua"
Cohesion: 0.15
Nodes (28): 1. `scripts/build_active_rear_aero_hq.py` & `scripts/assemble_active_aero_dae.py`, 2. `src/vehicles/etk800/etk800_ev_active_aero_R.jbeam` & `src/lua/vehicle/controller/etk800EvActiveAero.lua`, D. 848xe / Sokak Aktif Arka Kanat 3D Geometri ve Kinematik Düzeltmesi, applyDistributedForce(), applyFrontProps(), applyRearProps(), computeAdaptiveTargets(), cycleAeroMode() (+20 more)

### Community 8 - "generate_feature_excel.mjs"
Cohesion: 0.09
Nodes (19): addDecisionConditionalFormatting(), buildWorkbook(), calcRowHeight(), CATEGORIES, COLORS, CONFIG_IDEAS, DECISION_VALIDATION, EFFORT_STYLES (+11 more)

### Community 9 - "etk800EvDriveModes.lua"
Cohesion: 0.15
Nodes (24): applyAdaptiveEpsScale(), applyFrontDecouple(), buildEnabledModes(), cancelLaunchControl(), deserialize(), init(), initLastStage(), nextDriveMode() (+16 more)

### Community 10 - "etk800EvTractionTV.lua"
Cohesion: 0.16
Nodes (21): cycleTvProfile(), deserialize(), disengagePointTurn(), findCmu(), getVehicleMotion(), init(), initSecondStage(), isTvProfileSupported() (+13 more)

### Community 11 - "etk800EvDrive.lua"
Cohesion: 0.08
Nodes (19): 4 Aşamalı Uygulama Yol Haritası, Aşama 1 — 500 kW Pist Aktarma Organları, Batarya, Termal & Saf Pist DSE *(Tamamlandı)*, Aşama 2 — Saf Pist Ayarlanabilir Havalı Süspansiyon, Blade Swaybar & Pist Karbon-Seramik Frenler *(Tamamlandı)*, Aşama 3 — Blender 5.2 Özel 3D Pist Aerodinamiği & Pist Kokpiti *(Tamamlandı)*, ETK 800 Kurzschluss 500 — 500 kW Pist Prototipi Mühendislik Planı (`KURZSCHLUSS_500_PLAN.md`), Mimari Kararlar, classifyMotor(), clearRuntimeControls() (+11 more)

### Community 12 - "os"
Cohesion: 0.21
Nodes (8): build_vanilla_trees(), canon_mat_name(), extract_source_entries(), _import_dae_for_preview(), main(), merge_collada_141(), parse_dae_bvhs(), verify_assembled_drivetrain()

### Community 13 - "etk800EvThermals.lua"
Cohesion: 0.28
Nodes (14): checkRadiatorDamaged(), computeThermalStress(), findNodeIndex(), findPrimaryBattery(), init(), initSounds(), mapHudWaterTemp(), mapTempNeedleGauge() (+6 more)

### Community 14 - "main"
Cohesion: 0.12
Nodes (14): build_front_louver_prop(), build_front_rods_prop(), copy_carbon_textures_to_src(), main(), recenter_obj_to_pivot(), build_front_upper_wing_flap(), build_splitter_blade(), build_splitter_corner_fin() (+6 more)

### Community 15 - "package.json"
Cohesion: 0.15
Nodes (13): exceljs, author, dependencies, exceljs@^4.4.0, description, keywords, license, main (+5 more)

### Community 16 - "capture_ingame_screenshots.ps1"
Cohesion: 0.33
Nodes (5): Find-CompatibleCounterpart(), Find-PresetMatch(), Get-MissingSubsystems(), Normalize-Key(), Strip-PcExtension()

### Community 17 - "etk800EvSound.lua"
Cohesion: 0.31
Nodes (8): findNodeIndex(), initSounds(), reset(), resetSounds(), stopAvas(), updateAvas(), updateGFX(), updateSystemTones()

### Community 18 - "capture_config_thumbnails.ps1"
Cohesion: 0.36
Nodes (6): Find-ConfigMatch(), Find-ExistingThumbnail(), Get-DiscoveredConfigs(), Normalize-Key(), Resolve-TargetConfigs(), Strip-PcExtension()

### Community 24 - "build_ev_3d_assets.py"
Cohesion: 0.14
Nodes (8): bm_add_cylinder_x(), bm_add_cylinder_z(), build_eaxle(), build_motor_mesh(), build_motor_unit(), build_wide_closed_grille(), wide_grille_y_surface(), wide_kidney_z_bounds()

### Community 25 - "load_vanilla_meshes"
Cohesion: 0.25
Nodes (4): _add_lofted_solid(), build_battery_pack(), build_floor_clearance_bvhs(), sample_floor_ceiling_z()

### Community 26 - "bm_add_box"
Cohesion: 0.13
Nodes (10): build_active_rear_diffuser_suite(), _build_std_diffuser_mesh(), _build_wide_diffuser_mesh(), build_wing_fin_obj(), bm_add_box(), bm_add_prism_x(), bm_add_tube(), build_front_inverter() (+2 more)

### Community 27 - "bm_add_prism_x"
Cohesion: 0.24
Nodes (5): bm_add_swept_ribbon(), build_std_diffuser(), y_rear(), z_profile(), build_tt_diffuser()

### Community 28 - "ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`)"
Cohesion: 0.22
Nodes (8): 1. Dosya, Kodlama ve Sürüm Güvenliği, 2. Sürüş ve Kişisel Ayar Kuralları (`P08`, `P09`, `P15`), 3. ETK 800 Teknik Koruma Kuralları (Percheron Dersleri #1–#8), 4. Kurulum ve Doğrulama Kuralları (`Kural 11`), 5. Oyun İçi Ekran Görüntüsü ve Remote Kuralları (`QA-12`), ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`), Graphify (kod haritası), Otomatik commit

### Community 30 - "2. Locked Technical Specifications (Workstreams 1–8)"
Cohesion: 0.06
Nodes (30): [0.1.0-dev] - 2026-11-20, [0.2.0-dev] - 2026-11-20, [0.3.0-dev] - 2026-11-20, [0.4.0-dev] - 2026-11-23, [0.5.0-dev] - 2026-11-23, [1.0.0] - 2026-11-28, Added, Added (+22 more)

### Community 31 - "Kilitlenmiş Mimari Kararlar (`D01` – `D13`)"
Cohesion: 0.11
Nodes (18): `D01` — Yalnızca Elektrikli Aks (E-Axle) Mimarisi, `D02` — 2 Motorlu Sade Güç Ailesi (`PWR-10` + `PWR-11` Birleşik), `D03` — Tek Vites Redüksiyon & Sade Ön Ayırıcı (`EAX-01/03/04/05/06/08/09/10`), `D04` — Vanilla Uyumlu Batarya Güvenliği & Park Torku (`BAT-10/11` Yok, `REG-06` Basit), `D05` — Çift DSE Mimarisi & Sürüş Modları (`etk800_ev_DSE` vs `etk800_ev_DSE_track`), `D06` — Launch Control (`DRV-10`), `D07` — Point Turn (`DRV-09`) & Tek Özel Kokpit Tetikleyicisi, `D08` — Rejenerasyon, Tek Pedal & Pedal Kuralı (`REG-01/02/03/04/08`) (+10 more)

### Community 32 - "Key Features"
Cohesion: 0.17
Nodes (11): 1. Modular EV Powertrain & Batteries (`100 / 150 / 250 kW`), 2. Dual ESP / DSE Architecture (`etk800_ev_DSE` vs `etk800_ev_DSE_track`), 3. Adaptive Street & Track Air Suspension + Tire Fitment Offset, 4. Deceleration-Calibrated Regenerative Braking, 5. Active Front/Rear Aero & Track Cup Aero, 6. 3D Digital EV Cockpit, AVAS & Thermal Management, Controls & Usage Notes, Credits (+3 more)

### Community 33 - "3. Tüm Maddelerin ID Bazlı Nihai Listesi"
Cohesion: 0.17
Nodes (11): 1.1 Özellik Matrisi (`136 / 136` Madde), 1.2 Hazır Araç `.pc` Kataloğu (`10` Resmî v1.0.0 Katalog + `1` v2 + `2` Kapsam Dışı), 1. Güncel Karar Özeti (Mutabakat Sayıları), 2. Kategori Bazlı Kilit Durumu, 3.1 `Olsun` — Kilitli v1 Kapsamı (`91` Madde), 3.2 `Tartışalım` — Açık Kararlar (`0` Madde), 3.3 `Şu an değil` — v2 Havuzu / Aşama 20 (`14` Madde + `1` `.pc`), 3.4 `Olmasın` — Kapsam Dışı (`31` Madde + `2` `.pc`) (+3 more)

### Community 34 - "ETK 800 Şasi Ölçümü, Master Yuva Haritası & İzolasyon Tasarımı (`ETK800_CHASSIS_AND_SLOTS.md`)"
Cohesion: 0.18
Nodes (10): 1. Oyun & Orijinal Arşiv Referansı, 2. Sedan (`84x`) vs Wagon (`85x`) Düğüm Eşitliği & Ölçülü Referanslar, 3. Standart vs Widebody (`ttSport`/`Rennspecht`) vs Cross-Country (`xc`) Süspansiyon Matrisi, 4. Master ETK 800 EV Yuva Ağacı (`Slot Tree`), 5. `PWR-13` Araçlar Arası İzolasyon Kanıtı, 6. `EAX-08` Kullanılmayan Şaft & Egzoz Temizliği, 7. `BRK-01` Porya Bütünlüğü & Zorunlu `rdiff` / `fdiff` Düğüm Sözleşmesi, 8. `BAT-12` Tam Sıkışma & Tam Direksiyon Boşluk Zarfları (+2 more)

### Community 35 - "ETK 800-Series EV Modu — 20 Aşamalı Geliştirme Yol Haritası (`ROADMAP.md`)"
Cohesion: 0.22
Nodes (8): ETK 800-Series EV Modu — 20 Aşamalı Geliştirme Yol Haritası (`ROADMAP.md`), Faz A — Temel Kurulum, Karar Kilitleme & Mimari Keşif, Faz B — Enerji & Temel E-Aks Yürür Aksam (İlk Çalışan EV), Faz C — Rejenerasyon, Sürüş Modları, Çekiş & Tork Yönlendirme, Faz D — Havalı Süspansiyon, Termal Sistem & Ses, Faz E — 3D Modelleme (Blender → DAE), Faz F — v1.0.0 Yayın Hazırlığı (`docs/V1_RELEASE_PLAN.md` Aşama 1–6), İleri Sürüm Havuzu (`Şu an değil`)

### Community 36 - "Güvenli Kurulum ve Geri Alma Prosedürü (`INSTALL_PROCEDURE.md`)"
Cohesion: 0.33
Nodes (5): 1. Ön Koşullar, 2. Komutlar, 3. Betiğin Yaptığı Güvenlik Adımları (`QA-11`), 4. Geri Alma (Rollback), Güvenli Kurulum ve Geri Alma Prosedürü (`INSTALL_PROCEDURE.md`)

### Community 37 - "ETK 800 EV — Front E-Axle External Modeling Handoff & Prompt"
Cohesion: 0.40
Nodes (4): Copy-Paste Ready Prompt (İngilizce — 3D Sanatçı / AI 3D / Blender Pipeline İçin), ETK 800 EV — Front E-Axle External Modeling Handoff & Prompt, Handoff Dosya Listesi, Referans Sahnedeki Renk Kodları & Koleksiyonlar

### Community 38 - "ETK 800 EV — Batarya Kapasiteleri, Kütle Dağıtımı ve Enerji Referansı (`ETK800_BATTERY_RATINGS.md`)"
Cohesion: 0.40
Nodes (4): 1. Kapasite, Kapalı Hacim ve Kimya Tablosu, 2. Fizik Düğümleri & `BAT-12` Zarf Uyumu, 3. Başlangıç Şarjı, Harita Şarjı ve Yardımcı Sistemler, ETK 800 EV — Batarya Kapasiteleri, Kütle Dağıtımı ve Enerji Referansı (`ETK800_BATTERY_RATINGS.md`)

### Community 39 - "Kurulacaklar Kuyruğu (`KURULACAKLAR.md` — Kural 11)"
Cohesion: 0.50
Nodes (3): Bekleyen Kurulumlar, Kurulacaklar Kuyruğu (`KURULACAKLAR.md` — Kural 11), Tamamlanan Kurulumlar

### Community 42 - "build_active_front_aero_hq.py"
Cohesion: 0.21
Nodes (19): add_beam_strut(), _add_curved_louver_blade(), add_hex_bolt(), build_bumper_bvh(), build_front_aero_tray(), build_front_car_context(), build_front_flaps_C_obj(), build_front_flaps_side_obj() (+11 more)

### Community 43 - "fix_front_eaxle_hq.py"
Cohesion: 0.19
Nodes (8): export_objects_collada_141(), _build_vanilla_front_trees(), _clamp_dual_eaxle(), _clamp_single_eaxle(), main(), _obj_bvh(), render_front_preview(), verify_front_clearances()

### Community 44 - "export_front_axle_handoff.py"
Cohesion: 0.24
Nodes (8): build_vanilla_obj(), get_or_create_collection(), main(), make_cv_anchor_object(), make_principled_material(), make_wire_box_object(), render_view(), setup_handoff_studio()

### Community 45 - "_add_bumper_corner_extensions"
Cohesion: 0.20
Nodes (7): _add_bumper_corner_extensions(), _add_grid_slab(), _bumper_ax_envelope(), _bumper_y_envelope(), _push_pt_clear_of_bumper(), _ray_bumper_ax_out(), _ray_bumper_y()

### Community 46 - "create_mesh_object"
Cohesion: 0.29
Nodes (4): build_undertray_C(), build_undertray_F(), build_wide_diffuser(), create_mesh_object()

### Community 47 - "build_std_closed_grille"
Cohesion: 0.40
Nodes (3): build_std_closed_grille(), std_grille_y_surface(), std_kidney_z_bounds()

## Knowledge Gaps
- **9 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `3. Lua Kontrolcüleri (`lua/vehicle/controller/`)` connect `etk800EvAirSuspension.lua` to `etk800EvDriveModes.lua`, `etk800EvTractionTV.lua`, `etk800EvRegenBrake.lua`?**
  _High betweenness centrality (0.111) - this node is a cross-community bridge._
- **Should `build_active_rear_aero_hq.py` be split into smaller, more focused modules?**
  _Cohesion score 0.08776595744680851 - nodes in this community are weakly interconnected._
- **Why does `4 Aşamalı Uygulama Yol Haritası` connect `etk800EvDrive.lua` to `validate_mod.mjs`?**
  _High betweenness centrality (0.062) - this node is a cross-community bridge._
- **Should `build_rear_eaxle_hq.py` be split into smaller, more focused modules?**
  _Cohesion score 0.08313725490196078 - nodes in this community are weakly interconnected._
- **Should `etk800EvAirSuspension.lua` be split into smaller, more focused modules?**
  _Cohesion score 0.0750151240169389 - nodes in this community are weakly interconnected._
- **Should `validate_mod.mjs` be split into smaller, more focused modules?**
  _Cohesion score 0.07123034227567067 - nodes in this community are weakly interconnected._
- **Should `etk800EvRegenBrake.lua` be split into smaller, more focused modules?**
  _Cohesion score 0.05656565656565657 - nodes in this community are weakly interconnected._