# Graph Report - etk800_ev  (2026-11-28)

## Corpus Check
- 66 files · ~126,845 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 61 file(s) not represented in the graph (top: .jbeam 19, .dae 10, .pc 10)
- WARNING: 61 of 191 files seen (32%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 633 nodes · 1439 edges · 30 communities (24 shown, 6 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 10 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `a72875d7`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- build_active_front_aero_hq.py
- bm_add_box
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
- export_front_axle_handoff.py
- etk800EvThermals.lua
- assemble_drivetrain_dae.py
- package.json
- capture_ingame_screenshots.ps1
- etk800EvSound.lua
- capture_config_thumbnails.ps1
- etk800_ev_gauges.js
- build_ev_3d_assets.py
- load_vanilla_meshes
- render_drivetrain_previews
- bm_add_prism_x
- ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`)
- SurfacePredictor

## God Nodes (most connected - your core abstractions)
1. `bm_add_box()` - 33 edges
2. `main()` - 32 edges
3. `main()` - 23 edges
4. `main()` - 23 edges
5. `main()` - 22 edges
6. `main()` - 21 edges
7. `finalize_mesh_obj()` - 18 edges
8. `runValidation()` - 18 edges
9. `main()` - 16 edges
10. `create_mesh_object()` - 15 edges

## Surprising Connections (you probably didn't know these)
- `build_front_louver_prop()` --calls--> `add_beam_strut()`  [EXTRACTED]
  scripts/assemble_active_aero_dae.py → scripts/build_active_rear_aero_hq.py
- `build_front_louver_prop()` --calls--> `bm_add_box()`  [EXTRACTED]
  scripts/assemble_active_aero_dae.py → scripts/build_ev_3d_assets.py
- `build_rear_4bar_arm_pair()` --calls--> `add_beam_strut()`  [EXTRACTED]
  scripts/assemble_active_aero_dae.py → scripts/build_active_rear_aero_hq.py
- `build_rear_4bar_arm_pair()` --calls--> `finalize_mesh_obj()`  [EXTRACTED]
  scripts/assemble_active_aero_dae.py → scripts/build_active_rear_aero_hq.py
- `build_rear_4bar_arm_pair()` --calls--> `get_rear_4bar_kinematics()`  [EXTRACTED]
  scripts/assemble_active_aero_dae.py → scripts/build_active_rear_aero_hq.py

## Import Cycles
- None detected.

## Communities (30 total, 6 thin omitted)

### Community 0 - "build_active_front_aero_hq.py"
Cohesion: 0.06
Nodes (57): build_front_louver_prop(), build_front_rods_prop(), build_rear_4bar_arm_pair(), copy_carbon_textures_to_src(), main(), recenter_obj_to_pivot(), add_beam_strut(), _add_bumper_corner_extensions() (+49 more)

### Community 1 - "bm_add_box"
Cohesion: 0.16
Nodes (12): bm_add_box(), bm_add_cylinder_x(), build_eaxle(), build_front_inverter(), build_frunk_tub(), build_motor_mesh(), build_motor_unit(), build_undertray_C() (+4 more)

### Community 2 - "build_active_rear_aero_hq.py"
Cohesion: 0.08
Nodes (33): add_beam_strut(), add_hex_bolt(), add_rounded_bay_polygon(), _barycentric_uv(), blade_airfoil_section(), build_4bar_arms_mesh(), build_active_rear_diffuser_suite(), build_rear_car_context() (+25 more)

### Community 3 - "build_rear_eaxle_hq.py"
Cohesion: 0.08
Nodes (30): write_png_rgba(), write_png_rgba(), add_rear_diff_and_inverter(), bm_add_chamfered_box_z(), bm_add_cv_stub(), ring_x(), bm_add_finned_motor_barrel(), bm_add_hex_bolt() (+22 more)

### Community 4 - "etk800EvAirSuspension.lua"
Cohesion: 0.10
Nodes (42): activePresetOrder(), activePresetTable(), adjustManualHeight(), applyAdaptiveSwaybars(), applyAllBladeArbs(), applyBladeArb(), applyLaunchRearDampers(), applyShockDamperIfChanged() (+34 more)

### Community 5 - "validate_mod.mjs"
Cohesion: 0.10
Nodes (35): BATTERY_TARGETS, checkUtf8NoBom(), computeNodesMass(), DOCS_DIR, extractArrayBlock(), extractJbeamParts(), FORBIDDEN_VANILLA_BASENAMES, inspectDaeFile() (+27 more)

### Community 6 - "etk800EvRegenBrake.lua"
Cohesion: 0.13
Nodes (24): computeAutoAdaptiveDecel(), computeDrivenWheelRadiusM(), computeRearRegenSlip(), computeSocRegenCoef(), computeTotalFrictionBrakeTorque(), computeVehicleMassKg(), cycleRegenDown(), cycleRegenUp() (+16 more)

### Community 7 - "etk800EvActiveAero.lua"
Cohesion: 0.17
Nodes (25): applyDistributedForce(), applyFrontProps(), applyRearProps(), computeAdaptiveTargets(), cycleAeroMode(), discoverHardware(), filterAsymmetric(), findNodeCid() (+17 more)

### Community 8 - "generate_feature_excel.mjs"
Cohesion: 0.09
Nodes (19): addDecisionConditionalFormatting(), buildWorkbook(), calcRowHeight(), CATEGORIES, COLORS, CONFIG_IDEAS, DECISION_VALIDATION, EFFORT_STYLES (+11 more)

### Community 9 - "etk800EvDriveModes.lua"
Cohesion: 0.15
Nodes (23): applyAdaptiveEpsScale(), applyFrontDecouple(), buildEnabledModes(), cancelLaunchControl(), deserialize(), init(), initLastStage(), nextDriveMode() (+15 more)

### Community 10 - "etk800EvTractionTV.lua"
Cohesion: 0.16
Nodes (21): cycleTvProfile(), deserialize(), disengagePointTurn(), findCmu(), getVehicleMotion(), init(), initSecondStage(), isTvProfileSupported() (+13 more)

### Community 11 - "etk800EvDrive.lua"
Cohesion: 0.12
Nodes (12): classifyMotor(), clearRuntimeControls(), computeSpeedLimitCoef(), discoverMotors(), estimatePeakPowerKw(), findPrimaryBattery(), init(), reset() (+4 more)

### Community 12 - "export_front_axle_handoff.py"
Cohesion: 0.11
Nodes (16): export_objects_collada_141(), build_vanilla_obj(), get_or_create_collection(), main(), make_cv_anchor_object(), make_principled_material(), make_wire_box_object(), render_view() (+8 more)

### Community 13 - "etk800EvThermals.lua"
Cohesion: 0.28
Nodes (14): checkRadiatorDamaged(), computeThermalStress(), findNodeIndex(), findPrimaryBattery(), init(), initSounds(), mapHudWaterTemp(), mapTempNeedleGauge() (+6 more)

### Community 14 - "assemble_drivetrain_dae.py"
Cohesion: 0.23
Nodes (8): build_vanilla_trees(), canon_mat_name(), extract_source_entries(), _import_dae_for_preview(), main(), merge_collada_141(), parse_dae_bvhs(), verify_assembled_drivetrain()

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
Cohesion: 0.15
Nodes (8): bm_add_cylinder_z(), bm_add_swept_ribbon(), build_std_closed_grille(), build_wide_closed_grille(), std_grille_y_surface(), std_kidney_z_bounds(), wide_grille_y_surface(), wide_kidney_z_bounds()

### Community 25 - "load_vanilla_meshes"
Cohesion: 0.17
Nodes (6): _add_lofted_solid(), bm_add_tube(), build_battery_pack(), build_floor_clearance_bvhs(), load_vanilla_meshes(), sample_floor_ceiling_z()

### Community 26 - "render_drivetrain_previews"
Cohesion: 0.22
Nodes (7): generate_base_ev_dae(), render_drivetrain_previews(), clear_scene(), ensure_materials(), import_vanilla_preview_meshes(), render_preview(), setup_render_studio()

### Community 27 - "bm_add_prism_x"
Cohesion: 0.24
Nodes (5): bm_add_prism_x(), build_std_diffuser(), y_rear(), z_profile(), build_tt_diffuser()

### Community 28 - "ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`)"
Cohesion: 0.22
Nodes (8): 1. Dosya, Kodlama ve Sürüm Güvenliği, 2. Sürüş ve Kişisel Ayar Kuralları (`P08`, `P09`, `P15`), 3. ETK 800 Teknik Koruma Kuralları (Percheron Dersleri #1–#8), 4. Kurulum ve Doğrulama Kuralları (`Kural 11`), 5. Oyun İçi Ekran Görüntüsü ve Remote Kuralları (`QA-12`), ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`), Graphify (kod haritası), Otomatik commit

## Knowledge Gaps
- **6 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `bm_add_box()` connect `bm_add_box` to `build_active_front_aero_hq.py`, `build_active_rear_aero_hq.py`, `build_ev_3d_assets.py`, `load_vanilla_meshes`, `render_drivetrain_previews`?**
  _High betweenness centrality (0.015) - this node is a cross-community bridge._
- **Should `build_active_front_aero_hq.py` be split into smaller, more focused modules?**
  _Cohesion score 0.05873340143003064 - nodes in this community are weakly interconnected._
- **Why does `main()` connect `build_active_front_aero_hq.py` to `bm_add_box`, `build_active_rear_aero_hq.py`, `build_rear_eaxle_hq.py`, `export_front_axle_handoff.py`, `assemble_drivetrain_dae.py`, `load_vanilla_meshes`, `render_drivetrain_previews`?**
  _High betweenness centrality (0.012) - this node is a cross-community bridge._
- **Should `build_active_rear_aero_hq.py` be split into smaller, more focused modules?**
  _Cohesion score 0.08470588235294117 - nodes in this community are weakly interconnected._
- **Why does `make_trunk_surface_and_uv_samplers()` connect `build_active_rear_aero_hq.py` to `build_active_front_aero_hq.py`?**
  _High betweenness centrality (0.007) - this node is a cross-community bridge._
- **Should `build_rear_eaxle_hq.py` be split into smaller, more focused modules?**
  _Cohesion score 0.08489795918367347 - nodes in this community are weakly interconnected._
- **Should `etk800EvAirSuspension.lua` be split into smaller, more focused modules?**
  _Cohesion score 0.09805735430157261 - nodes in this community are weakly interconnected._